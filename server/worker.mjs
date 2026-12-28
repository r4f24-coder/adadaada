// Shadow Brawl: server akun + validasi ekonomi (Cloudflare Worker + D1). Satu berkas, tanpa dependensi.
// Pasang: lihat server/README.md. Binding yang dibutuhkan: D1 bernama DB. Rahasia opsional: MIGRATE_KEY.
//
// Prinsip: klien tetap menjalankan game, tetapi SERVER memegang data resmi. Tiap sinkron, server membandingkan data baru
// dengan data tersimpan dan menolak lonjakan yang tidak masuk akal (koin, XP, kartu, level tanpa bayar, dst).
// Gacha diundi di server. Ini bukan antipalsu mutlak (server tidak melihat pertarungan), tetapi membatasi kecurangan.

// ---------------------------------------------------------------- konfigurasi (samakan dengan scripts/game.gd)
export const CFG = {
  // Batas kenaikan antar sinkron = RATE x detik + cadangan (SLACK, terisi penuh lagi dalam *_REFILL detik).
  // Diset sekitar 2x atau lebih di atas perolehan normal maksimal (spawn tercepat); tes simulasi ada di test.mjs.
  XP_RATE: 100, XP_SLACK: 3000, XP_REFILL: 600,
  KILL_RATE: 1.5, KILL_SLACK: 60, KILL_REFILL: 300,
  SHADOW_RATE: 1200, SHADOW_SLACK: 150000, SHADOW_REFILL: 600, // ShadowCoin dari drop monster/bos (maks ~5 juta/jam)
  KAGE_PRICE_MAX: 3e9, KAGE_PRICE_MIN: 2e8, // harga 1 KageCoin (rupiah BTC) batas atas / bawah untuk jual / beli
  JOUNIN_RATE: 0.12, JOUNIN_SLACK: 80, JOUNIN_REFILL: 900,  // JouninCoin dari drop (maks ~750/jam; bos menjatuhkan 5-10 tiap 30-150 detik)
  JOUNIN_PRICE_MAX: 1e8, JOUNIN_PRICE_MIN: 1.5e7, // harga 1 JouninCoin (rupiah ETH); JouninCoin hanya bisa DIBELI, tidak bisa dijual
  KAGE_DROP_RATE: 1 / 1200, KAGE_DROP_SLACK: 3, KAGE_REFILL_SEC: 3600,  // Kage: jatah maks 3 sekaligus, total ~6 per jam
  CARD_RATE: 1 / 60, CARD_SLACK: 6, CARD_REFILL: 600,        // kartu baru dari drop (maks ~96/jam)
  LEGEND_RATE: 1 / 1800, LEGEND_SLACK: 4, LEGEND_REFILL: 3600,  // Legenda (maks ~6/jam, 4 sekaligus)
  MAX_DT: 6 * 3600,                        // selang waktu maks yang dihitung untuk jatah
  CARD_MAX: 100,
  NINJA_MAX: 150, UP_MAX: 10, STAR_MAX: 5, LEVEL_XP_MAX: 5e8,
  POTION_PRICE: 1000,
  UP_BASE: { hp: 1000, regen: 1500, armor: 2000 },
  STAR_COST: [50, 100, 150, 200, 250],
  CARD_SELL: [500, 3000, 15000],
  CARD_LEGEND_MAX_MULT: 1.5,
  RANK_LIMIT: 100,
  CARD_STATS: ["hp", "atk", "ch", "crit", "cdmg"],
  CARD_VAL: { hp: [5, 10, 100], atk: [4, 8, 100], ch: [5, 10, 100], crit: [2, 4, 100], cdmg: [10, 20, 100] },
  MARKET_PRICE_MIN: 1, MARKET_PRICE_MAX: 99999, MARKET_MAX_LISTINGS: 10,   // pasar kartu Legenda: harga dalam KageCoin
  PBKDF2_ITER: 10000,
};

// Banner LIMITED bergiliran tiap 3 hari (00.00 WIB). Samakan dengan scripts/game.gd.
export const LIMITED_ROTATION = ["hashirama", "hiruzen", "madara", "tatsumaki"];
export const ROTATION_SEC = 3 * 86400;
export const ROTATION_START = 1798304400;
export function activeLimited(now) {
  const n = Math.floor((now - ROTATION_START) / ROTATION_SEC), len = LIMITED_ROTATION.length;
  return LIMITED_ROTATION[((n % len) + len) % len];
}
export const bannerOpen = (id, now) => !LIMITED_ROTATION.includes(id) || activeLimited(now) === id;

export const BANNERS = [
  { id: "standard", coin: "shadow", cost: 10000, rates: { naruto: 0.03, minato: 0.03 }, frag_chars: ["naruto", "minato"], frag_min: 1, frag_max: 10, dupe: 50, pity: 50 },
  { id: "hashirama", coin: "jounin", cost: 1, rates: { hashirama: 0.002 }, frag_chars: ["hashirama"], frag_min: 1, frag_max: 5, dupe: 50, pity: 80 },
  { id: "hiruzen", coin: "jounin", cost: 1, rates: { hiruzen: 0.002 }, frag_chars: ["hiruzen"], frag_min: 1, frag_max: 5, dupe: 50, pity: 80 },
  { id: "madara", coin: "jounin", cost: 1, rates: { madara: 0.002 }, frag_chars: ["madara"], frag_min: 1, frag_max: 5, dupe: 50, pity: 80 },
  { id: "tatsumaki", coin: "jounin", cost: 1, rates: { tatsumaki: 0.002 }, frag_chars: ["tatsumaki"], frag_min: 1, frag_max: 5, dupe: 50, pity: 80 },
];

// ---------------------------------------------------------------- utilitas murni (diuji di server/test.mjs)
const isObj = (v) => v !== null && typeof v === "object" && !Array.isArray(v);
const toInt = (v, lo, hi) => {
  let n = Math.floor(Number(v));
  if (!Number.isFinite(n)) n = 0;
  return Math.min(hi, Math.max(lo, n));
};
const intMap = (v, hi) => {
  const out = {};
  if (isObj(v)) for (const k of Object.keys(v).slice(0, 200)) out[String(k).slice(0, 40)] = toInt(v[k], 0, hi);
  return out;
};
const strList = (v, n) => (Array.isArray(v) ? v.slice(0, n).map((x) => String(x).slice(0, 40)) : []);

/** Bentuk data pemain yang diizinkan; membuang kunci asing dan menjepit angka. */
export function sanitize(p) {
  const q = isObj(p) ? p : {};
  const cards = [];
  if (Array.isArray(q.cards)) {
    for (const c of q.cards.slice(0, CFG.CARD_MAX)) {
      if (!isObj(c)) continue;
      cards.push({
        id: toInt(c.id, 0, 1e9), r: toInt(c.r, 0, 2),
        s: strList(c.s, 3), v: Array.isArray(c.v) ? c.v.slice(0, 3).map((x) => toInt(x, 0, 1000)) : [],
        a: String(c.a ?? "").slice(0, 80).replace(/[\/\\]/g, ""),
      });
    }
  }
  const equip = {};
  if (isObj(q.equip)) {
    for (const k of Object.keys(q.equip).slice(0, 100)) {
      const arr = Array.isArray(q.equip[k]) ? q.equip[k].slice(0, 2).map((x) => toInt(x, -1, 1e9)) : [];
      equip[String(k).slice(0, 40)] = arr;
    }
  }
  return {
    nickname: String(q.nickname ?? "").slice(0, 16),
    shadow: toInt(q.shadow, 0, Number.MAX_SAFE_INTEGER), jounin: toInt(q.jounin, 0, 1e9), kage: toInt(q.kage, 0, 1e9),
    kills: toInt(q.kills, 0, 1e9), xp: toInt(q.xp, 0, CFG.LEVEL_XP_MAX), char: String(q.char ?? "").slice(0, 40),
    up_hp: toInt(q.up_hp, 0, CFG.UP_MAX), up_regen: toInt(q.up_regen, 0, CFG.UP_MAX), up_armor: toInt(q.up_armor, 0, CFG.UP_MAX),
    up2_hp: toInt(q.up2_hp, 0, CFG.UP_MAX), up2_regen: toInt(q.up2_regen, 0, CFG.UP_MAX), up2_armor: toInt(q.up2_armor, 0, CFG.UP_MAX),
    cards, equip, cseq: toInt(q.cseq, 1, 1e9),
    guards: strList(q.guards, 3), guards2: strList(q.guards2, 3), owned: strList(q.owned, 200),
    border: String(q.border ?? "green").slice(0, 20), pot_hp: toInt(q.pot_hp, 0, 1e9), pot_ch: toInt(q.pot_ch, 0, 1e9),
    nlv: intMap(q.nlv, CFG.NINJA_MAX), stars: intMap(q.stars, CFG.STAR_MAX), frags: intMap(q.frags, 1e9), pity: intMap(q.pity, 100000),
  };
}

/** Ninja yang belum dirilis, hanya diberikan ke akun penguji. */
export const TEST_OWNED = { admin: ["kurotsuchi"] };
export function grantTest(profile, nick) {
  for (const id of TEST_OWNED[String(nick).toLowerCase()] ?? [])
    if (!profile.owned.includes(id)) profile.owned.push(id);
  return profile;
}

export function freshProfile(nick) {
  return sanitize({ nickname: nick, char: "naruto", guards: ["naruto", "", ""], guards2: ["", "", ""], owned: ["naruto"], cseq: 1, border: "green" });
}

/** Biaya naik level ninja dari level `lv` ke lv+1 (sama dengan Game.ninja_cost). */
export const ninjaStep = (lv) => 800 + Math.floor(120 * Math.pow(lv, 1.5));
export function ninjaSpent(oldMap, newMap) {
  let total = 0;
  for (const id of Object.keys(newMap)) {
    const from = Math.max(1, oldMap[id] ?? 1);
    for (let lv = from; lv < (newMap[id] ?? 1); lv++) total += ninjaStep(lv);
  }
  return total;
}
export function towerSpent(o, n) {
  let total = 0;
  for (const m of ["", "2"]) {
    for (const k of ["hp", "regen", "armor"]) {
      const key = `up${m}_${k}`;
      for (let lv = o[key] ?? 0; lv < (n[key] ?? 0); lv++) total += CFG.UP_BASE[k] * (lv + 1);
    }
  }
  return total;
}
export function fragValue(p) {
  let f = 0;
  for (const id of Object.keys(p.frags)) f += p.frags[id];
  for (const id of Object.keys(p.stars)) for (let i = 0; i < p.stars[id]; i++) f += CFG.STAR_COST[i] ?? 0;
  return f;
}
// Kartu Epik (r=1) sudah dihapus dari game: data lama diubah jadi Biasa dengan stat pertamanya (sama dengan yang dilakukan klien).
export function normCards(p) {
  return { ...p, cards: p.cards.map((c) => {
    if (c.r === 2) {   // Legenda lama (nilai kecil) naik ke minimum baru (100)
      return { ...c, v: c.v.map((x, k) => { const t = CFG.CARD_VAL[c.s[k]]; return t ? Math.max(x, t[2]) : x; }) };
    }
    if (c.r !== 1) return c;
    const st = c.s[0], t = CFG.CARD_VAL[st];
    return t ? { ...c, r: 0, s: [st], v: [t[0]] } : { ...c, r: 0, s: [], v: [] };
  }) };
}
function cardValid(c) {
  if (c.r < 0 || c.r > 2 || c.r === 1 || c.s.length !== c.r + 1 || c.v.length !== c.r + 1) return false;
  if (new Set(c.s).size !== c.s.length) return false;
  for (let k = 0; k < c.s.length; k++) {
    const t = CFG.CARD_VAL[c.s[k]];
    const mx = c.r === 2 ? Math.floor(t[2] * CFG.CARD_LEGEND_MAX_MULT) : t[c.r];   // Legenda: 100%-150% dari nilai dasar
    if (!t || !Number.isInteger(c.v[k]) || c.v[k] < t[c.r] || c.v[k] > mx) return false;
  }
  return true;
}

/**
 * Bandingkan data baru dengan data tersimpan. Mengembalikan {ok, reason, profile}.
 * `profile` = data yang disimpan server (kolom yang dikendalikan server: owned, pity tidak diambil dari klien).
 */
export function validate(oldP, newPIn, dtSec) {
  const o = normCards(oldP);
  const n = normCards(sanitize(newPIn));
  const dt = Math.min(Math.max(dtSec, 1), CFG.MAX_DT);
  const bad = (reason) => ({ ok: false, reason, profile: o });

  // Cadangan (SLACK) berupa jatah yang terisi pelan-pelan, bukan hadiah tiap permintaan: sinkron berulang tidak menambah jatah.
  const bank = { ...(o.bank ?? {}) };
  const refill = (key, slack, sec) => Math.min(slack, (bank[key] ?? slack) + (slack * dt) / sec);
  const take = (key, gain, rate, slack, sec) => {
    const cur = refill(key, slack, sec);
    if (gain > rate * dt + cur) return false;
    bank[key] = Math.min(slack, cur + rate * dt - Math.max(0, gain));   // jatah yang tidak terpakai disimpan (sampai SLACK)
    return true;
  };

  // kolom milik server
  n.nickname = o.nickname;
  n.owned = o.owned.slice();
  n.pity = { ...o.pity };

  if (n.xp < o.xp) return bad("xp turun");
  if (!take("xp", n.xp - o.xp, CFG.XP_RATE, CFG.XP_SLACK, CFG.XP_REFILL)) return bad("xp naik terlalu cepat");
  if (n.kills < o.kills || !take("kills", n.kills - o.kills, CFG.KILL_RATE, CFG.KILL_SLACK, CFG.KILL_REFILL)) return bad("kills tidak wajar");

  // kartu: kartu baru harus sah dan jumlahnya wajar; kartu yang hilang (dijual/dihapus) memberi jatah ShadowCoin
  const oldIds = new Set(o.cards.map((c) => c.id));
  const newIds = new Set(n.cards.map((c) => c.id));
  if (newIds.size !== n.cards.length) return bad("id kartu ganda");
  let added = 0, addedLegend = 0, sold = 0;
  const oldById = new Map(o.cards.map((c) => [c.id, c]));
  for (const c of n.cards) {
    if (oldIds.has(c.id)) {
      // kartu yang sudah ada tidak boleh berubah kelangkaan atau stat-nya
      const oc = oldById.get(c.id);
      if (oc.r !== c.r || oc.s.join() !== c.s.join() || oc.v.join() !== c.v.join()) return bad("kartu diubah");
      continue;
    }
    if (!cardValid(c)) return bad("kartu tidak sah");
    added++;
    if (c.r === 2) addedLegend++;
  }
  for (const c of o.cards) if (!newIds.has(c.id)) sold += CFG.CARD_SELL[c.r] ?? 0;
  if (!take("card", added, CFG.CARD_RATE, CFG.CARD_SLACK, CFG.CARD_REFILL)) return bad("kartu baru terlalu banyak");
  if (!take("legend", addedLegend, CFG.LEGEND_RATE, CFG.LEGEND_SLACK, CFG.LEGEND_REFILL)) return bad("kartu legenda terlalu banyak");

  // koin langka
  // Jounin: kenaikan di dalam jatah drop dianggap drop, kelebihannya dianggap dibeli (harus ada ShadowCoin keluar). Jounin tidak bisa dijual: penurunan tidak memberi ShadowCoin.
  const jcur = refill("jounin", CFG.JOUNIN_SLACK, CFG.JOUNIN_REFILL);
  const jAllow = Math.floor(CFG.JOUNIN_RATE * dt + jcur);
  const dJ = n.jounin - o.jounin;
  const keptJ = Math.max(0, dJ);
  const jDrops = Math.min(keptJ, jAllow);
  const jBought = keptJ - jDrops;
  const dKage = n.kage - o.kage;
  const kcur = refill("kage", CFG.KAGE_DROP_SLACK, CFG.KAGE_REFILL_SEC);
  const kageAllow = Math.floor(CFG.KAGE_DROP_RATE * dt + kcur);   // Kage dari drop yang boleh muncul di selang ini
  const kept = Math.max(0, dKage);
  const kageDrops = Math.min(kept, kageAllow);                  // kenaikan Kage yang dianggap drop
  const kageSold = Math.max(0, -dKage);
  const kageBought = kept - kageDrops;                          // sisanya harus dibeli (harus ada ShadowCoin keluar)

  // pecahan: nilai (fragmen + biaya bintang) tidak boleh naik; fragmen baru hanya dari gacha di server
  if (fragValue(n) > fragValue(o)) return bad("fragmen naik tanpa gacha");
  // tukar fragmen sudah dihapus: nilai tiap ninja juga tidak boleh naik (fragmen tidak bisa pindah antar ninja)
  const one = (p, id) => fragValue({ frags: { [id]: p.frags[id] ?? 0 }, stars: { [id]: p.stars[id] ?? 0 } });
  for (const id of Object.keys({ ...n.frags, ...n.stars })) if (one(n, id) > one(o, id)) return bad("fragmen pindah antar ninja");
  for (const id of Object.keys(n.stars)) if ((n.stars[id] ?? 0) > CFG.STAR_MAX) return bad("bintang terlalu tinggi");

  // ShadowCoin: tidak boleh melebihi (saldo lama + pemasukan maksimal + hasil jual) dikurangi pengeluaran yang terbukti
  const potBought = Math.max(0, n.pot_hp - o.pot_hp) + Math.max(0, n.pot_ch - o.pot_ch);
  const spent = ninjaSpent(o.nlv, n.nlv) + towerSpent(o, n) + potBought * CFG.POTION_PRICE + kageBought * CFG.KAGE_PRICE_MIN + jBought * CFG.JOUNIN_PRICE_MIN;
  const scur = refill("shadow", CFG.SHADOW_SLACK, CFG.SHADOW_REFILL);
  const base = o.shadow + CFG.SHADOW_RATE * dt + kageSold * CFG.KAGE_PRICE_MAX + sold;
  const need = n.shadow + spent - (base + scur);
  // Kage atau Jounin yang jatuh LALU DIJUAL di selang sinkron yang sama tidak terlihat di jumlah koinnya; kelebihan ShadowCoin
  // dijelaskan oleh jual koin hasil drop, selama jumlahnya dalam jatah drop dan harganya dalam batas harga.
  let hiddenK = 0;
  if (need > 0) {
    const availK = Math.max(0, kageAllow - kageDrops);
    if (availK < 1 || n.shadow + spent - base < CFG.KAGE_PRICE_MIN) return bad("shadowCoin tidak wajar");   // hanya Kage hasil drop yang dijual yang bisa menjelaskan selisih
    hiddenK = Math.ceil(need / CFG.KAGE_PRICE_MAX);
    if (hiddenK > availK) return bad("shadowCoin tidak wajar");
  }
  const excess = Math.max(0, n.shadow + spent - base);
  bank.shadow = Math.max(0, scur - Math.min(scur, excess));
  bank.kage = Math.max(0, Math.min(CFG.KAGE_DROP_SLACK, kcur + CFG.KAGE_DROP_RATE * dt - kageDrops - hiddenK));
  bank.jounin = Math.max(0, Math.min(CFG.JOUNIN_SLACK, jcur + CFG.JOUNIN_RATE * dt - jDrops));
  n.bank = bank;
  return { ok: true, reason: "", profile: n };
}

// ---------------------------------------------------------------- gacha di server
export function randFloat(rng) { return rng() }
export function pullGacha(profile, bannerId, count, rng) {
  const b = BANNERS.find((x) => x.id === bannerId);
  if (!b || ![1, 10].includes(count)) return { ok: false, reason: "banner atau jumlah tidak sah" };
  const total = b.cost * count;
  if (profile[b.coin] < total) return { ok: false, reason: "koin tidak cukup" };
  const p = JSON.parse(JSON.stringify(profile));
  p[b.coin] -= total;
  const results = [];
  const weighted = () => {
    let sum = 0; for (const k of Object.keys(b.rates)) sum += b.rates[k];
    let r = rng() * sum, acc = 0;
    for (const k of Object.keys(b.rates)) { acc += b.rates[k]; if (r < acc) return k; }
    return Object.keys(b.rates)[0];
  };
  for (let i = 0; i < count; i++) {
    const cnt = (p.pity[b.id] ?? 0) + 1;
    let cid = "";
    let r = rng(), acc = 0;
    for (const k of Object.keys(b.rates)) { acc += b.rates[k]; if (r < acc) { cid = k; break; } }
    if (cid === "" && cnt >= b.pity) cid = weighted();
    const res = { char: "", hit: false, new: false, frags: 0 };
    if (cid !== "") {
      p.pity[b.id] = 0;
      res.char = cid; res.hit = true;
      if (!p.owned.includes(cid)) { p.owned.push(cid); res.new = true; } else res.frags = b.dupe;
    } else {
      p.pity[b.id] = cnt;
      res.char = b.frag_chars[Math.floor(rng() * b.frag_chars.length)];
      res.frags = b.frag_min + Math.floor(rng() * (b.frag_max - b.frag_min + 1));
    }
    if (res.frags > 0) p.frags[res.char] = (p.frags[res.char] ?? 0) + res.frags;
    results.push(res);
  }
  return { ok: true, profile: p, results };
}

// ---------------------------------------------------------------- trade koin (harga pasar dipegang server)
export const COINS = {
  kage: { ind: "btcidr", gecko: "bitcoin", cb: "BTC", min: "KAGE_PRICE_MIN", max: "KAGE_PRICE_MAX" },
  jounin: { ind: "ethidr", gecko: "ethereum", cb: "ETH", min: "JOUNIN_PRICE_MIN", max: "JOUNIN_PRICE_MAX" },
};
const PRICE_TTL = 30;        // harga server dianggap segar selama ini (detik)
const PRICE_STALE = 900;     // bila pengambilan baru gagal, harga setua ini masih boleh dipakai
const BUCKET = 900;          // grafik: satu titik per 15 menit
const CHART_SEC = 86400;     // grafik 24 jam terakhir

/** Ambil harga (rupiah) dari balasan Indodax {"ticker":{"last":"..."}} atau CoinGecko {"bitcoin":{"idr":...}}. 0 bila tidak terbaca. */
export function parsePrice(coin, data) {
  const c = COINS[coin];
  if (!c || !isObj(data)) return 0;
  if (isObj(data.data)) {   // Coinbase: spot {"data":{"amount":"..","currency":"IDR"}} atau exchange-rates {"data":{"rates":{"IDR":".."}}}
    const cb = isObj(data.data.rates) ? Number(data.data.rates.IDR) : Number(data.data.amount);
    return Number.isFinite(cb) && cb > 0 ? cb : 0;
  }
  const a = isObj(data.ticker) ? Number(data.ticker.last) : NaN;
  if (Number.isFinite(a) && a > 0) return a;
  const g = isObj(data[c.gecko]) ? Number(data[c.gecko].idr) : NaN;
  return Number.isFinite(g) && g > 0 ? g : 0;
}

/** Riwayat CoinGecko market_chart: {"prices":[[ms, harga], ...]} -> [[detik, harga], ...] satu titik per BUCKET. */
export function parseChart(data) {
  if (!isObj(data) || !Array.isArray(data.prices)) return [];
  const out = new Map();
  for (const r of data.prices) {
    if (!Array.isArray(r)) continue;
    const t = Math.floor(Number(r[0]) / 1000), p = Number(r[1]);
    if (Number.isFinite(t) && Number.isFinite(p) && p > 0) out.set(Math.floor(t / BUCKET) * BUCKET, p);
  }
  return [...out.entries()];
}

/** Boleh dijual di pasar? Mengembalikan pesan galat atau "" bila boleh: hanya kartu Legenda yang sah dan sedang tidak dipakai. */
export function sellCheck(p, cid) {
  const c = p.cards.find((x) => x.id === cid);
  if (!c) return "kartu tidak ditemukan";
  if (c.r !== 2 || !cardValid(c)) return "hanya kartu Legenda yang bisa dijual";
  for (const k of Object.keys(p.equip ?? {})) if ((p.equip[k] ?? []).includes(cid)) return "kartu sedang dipakai ninja, lepas dulu";
  return "";
}

/** Beli/jual 1 koin pada harga `price` (rupiah = ShadowCoin). */
export function applyTrade(profile, coin, side, price) {
  if (!COINS[coin] || !["buy", "sell"].includes(side)) return { ok: false, reason: "trade tidak sah" };
  if (coin === "jounin" && side === "sell") return { ok: false, reason: "JouninCoin tidak bisa dijual" };
  const pr = Math.round(price);
  if (!(pr > 0)) return { ok: false, reason: "harga tidak tersedia" };
  const q = JSON.parse(JSON.stringify(profile));
  if (side === "buy") {
    if (q.shadow < pr) return { ok: false, reason: "ShadowCoin tidak cukup" };
    q.shadow -= pr; q[coin] += 1;
  } else {
    if (q[coin] < 1) return { ok: false, reason: "koin tidak cukup" };
    q[coin] -= 1; q.shadow += pr;
  }
  return { ok: true, profile: q, price: pr };
}

let fetchErrs = [];   // alasan gagal pengambilan harga terakhir (untuk diagnosis, dikirim ke klien bila server tidak punya harga)
async function fetchJson(url) {
  const host = new URL(url).hostname;
  try {
    const r = await fetch(url, { signal: AbortSignal.timeout(4000), headers: { "user-agent": "Mozilla/5.0 (compatible; shadowbrawl-server)", accept: "application/json" } });
    if (!r.ok) { fetchErrs.push(`${host}:${r.status}`); return null; }
    return await r.json();
  } catch { fetchErrs.push(`${host}:galat`); return null; }
}
async function fetchPrice(coin) {
  const c = COINS[coin];
  fetchErrs = [];
  // Indodax dan CoinGecko sering menolak server (403 / 429), jadi Coinbase dicoba lebih dulu
  const urls = [
    `https://api.coinbase.com/v2/prices/${c.cb}-IDR/spot`,
    `https://api.coinbase.com/v2/exchange-rates?currency=${c.cb}`,
    `https://indodax.com/api/ticker/${c.ind}`,
    `https://api.coingecko.com/api/v3/simple/price?ids=${c.gecko}&vs_currencies=idr`,
  ];
  for (const u of urls) {
    const p = parsePrice(coin, await fetchJson(u));
    if (p > 0) return p;
  }
  return 0;
}

/** Harga koin dari server: pakai yang segar, ambil baru bila perlu. `hint` (harga dari klien) hanya cadangan bila server tidak bisa mengambil, dan harus dalam batas harga. */
async function marketPrice(env, coin, now, hint = 0) {
  const last = await env.DB.prepare("SELECT t, p FROM prices WHERE coin = ? ORDER BY t DESC LIMIT 1").bind(coin).first();
  if (last && now - last.t <= PRICE_TTL) return { price: last.p, src: "server" };
  const p = await fetchPrice(coin);
  if (p > 0) {
    await env.DB.prepare("INSERT OR IGNORE INTO prices (coin, t, p) VALUES (?,?,?)").bind(coin, now, p).run();
    return { price: p, src: "server" };
  }
  if (last && now - last.t <= PRICE_STALE) return { price: last.p, src: "server" };
  const h = Number(hint);
  if (h >= CFG[COINS[coin].min] && h <= CFG[COINS[coin].max]) return { price: h, src: "klien" };
  return { price: 0, src: "" };
}

const lastBackfill = {};
/** Grafik masih kosong (server baru dipasang): isi dari riwayat 24 jam CoinGecko, sekali per 10 menit per koin. */
async function ensureHistory(env, coin, now) {
  if (lastBackfill[coin] && now - lastBackfill[coin] < 600) return;
  const have = await env.DB.prepare("SELECT COUNT(*) AS c FROM prices WHERE coin = ? AND t >= ?").bind(coin, now - CHART_SEC).first();
  if (have && have.c >= 12) return;
  lastBackfill[coin] = now;
  const pts = parseChart(await fetchJson(`https://api.coingecko.com/api/v3/coins/${COINS[coin].gecko}/market_chart?vs_currency=idr&days=1`));
  const stmts = pts.filter(([t]) => t >= now - CHART_SEC && t < now).map(([t, p]) => env.DB.prepare("INSERT OR IGNORE INTO prices (coin, t, p) VALUES (?,?,?)").bind(coin, t, p));
  if (typeof env.DB.batch === "function") { if (stmts.length) await env.DB.batch(stmts); }
  else for (const st of stmts) await st.run();
}

/** Dipanggil cron tiap 5 menit: catat harga walau tidak ada yang main, dan buang data lama. */
async function recordPrices(env) {
  await init(env);
  const now = Math.floor(Date.now() / 1000);
  for (const coin of Object.keys(COINS)) {
    const p = await fetchPrice(coin);
    if (p > 0) await env.DB.prepare("INSERT OR IGNORE INTO prices (coin, t, p) VALUES (?,?,?)").bind(coin, now, p).run();
  }
  await env.DB.prepare("DELETE FROM prices WHERE t < ?").bind(now - 3 * 86400).run();
  await env.DB.prepare("DELETE FROM trades WHERE t < ?").bind(now - 30 * 86400).run();
  await env.DB.prepare("DELETE FROM market WHERE status IN ('sold','cancelled') AND t < ?").bind(now - 30 * 86400).run();
}

// ---------------------------------------------------------------- akun dan HTTP (hanya jalan di Cloudflare)
const enc = new TextEncoder();
const hex = (buf) => [...new Uint8Array(buf)].map((x) => x.toString(16).padStart(2, "0")).join("");
const rnd = (n) => hex(crypto.getRandomValues(new Uint8Array(n)));
const sha = async (s) => hex(await crypto.subtle.digest("SHA-256", enc.encode(s)));
async function hashPass(pass, salt) {
  const key = await crypto.subtle.importKey("raw", enc.encode(pass), "PBKDF2", false, ["deriveBits"]);
  const bits = await crypto.subtle.deriveBits({ name: "PBKDF2", hash: "SHA-256", salt: enc.encode(salt), iterations: CFG.PBKDF2_ITER }, key, 256);
  return hex(bits);
}
const rngReal = () => crypto.getRandomValues(new Uint32Array(1))[0] / 4294967296;
const json = (obj, status = 200) => new Response(JSON.stringify(obj), { status, headers: { "content-type": "application/json" } });
const nickOk = (n) => typeof n === "string" && /^[A-Za-z0-9_]{3,16}$/.test(n);
let ready = false;

async function init(env) {
  if (ready) return;
  await env.DB.exec("CREATE TABLE IF NOT EXISTS accounts (nick TEXT PRIMARY KEY, salt TEXT NOT NULL, pass TEXT NOT NULL, token TEXT, profile TEXT NOT NULL, updated INTEGER NOT NULL, strikes INTEGER NOT NULL DEFAULT 0)");
  await env.DB.exec("CREATE TABLE IF NOT EXISTS prices (coin TEXT NOT NULL, t INTEGER NOT NULL, p REAL NOT NULL, PRIMARY KEY (coin, t))");
  await env.DB.exec("CREATE TABLE IF NOT EXISTS trades (id INTEGER PRIMARY KEY AUTOINCREMENT, t INTEGER NOT NULL, nick TEXT NOT NULL, coin TEXT NOT NULL, side TEXT NOT NULL, price INTEGER NOT NULL)");
  await env.DB.exec("CREATE TABLE IF NOT EXISTS market (id INTEGER PRIMARY KEY AUTOINCREMENT, seller TEXT NOT NULL, seller_name TEXT NOT NULL, card TEXT NOT NULL, price INTEGER NOT NULL, t INTEGER NOT NULL, status TEXT NOT NULL, buyer TEXT, sold_t INTEGER)");
  try { await env.DB.exec("ALTER TABLE market ADD COLUMN buyer_name TEXT"); } catch { /* sudah ada */ }
  // kolom tambahan (aman dijalankan berulang: kolom yang sudah ada diabaikan)
  for (const col of ["ver INTEGER NOT NULL DEFAULT 0", "bad INTEGER NOT NULL DEFAULT 0", "lock_until INTEGER NOT NULL DEFAULT 0", "token_exp INTEGER NOT NULL DEFAULT 0", "credit INTEGER NOT NULL DEFAULT 0"]) {
    try { await env.DB.exec("ALTER TABLE accounts ADD COLUMN " + col); } catch { /* sudah ada */ }
  }
  ready = true;
}

const TOKEN_TTL = 30 * 86400;   // sesi berlaku 30 hari sejak masuk
const LOGIN_FREE_TRIES = 5;     // salah password sebanyak ini dulu, setelah itu akun dikunci sementara

// perbandingan waktu-tetap (lewat hash supaya panjang sama)
async function safeEq(a, b) {
  const [x, y] = await Promise.all([sha(String(a)), sha(String(b))]);
  let d = 0;
  for (let i = 0; i < x.length; i++) d |= x.charCodeAt(i) ^ y.charCodeAt(i);
  return d === 0;
}

async function byToken(env, token) {
  if (typeof token !== "string" || token.length < 20) return null;
  const row = await env.DB.prepare("SELECT * FROM accounts WHERE token = ?").bind(await sha(token)).first();
  if (!row) return null;
  const exp = row.token_exp || (row.updated + TOKEN_TTL);   // sesi lama tanpa batas: hitung dari waktu terakhir aktif
  if (Math.floor(Date.now() / 1000) > exp) return null;
  return row;
}

// Simpan hanya bila data belum diubah permintaan lain sejak dibaca (kolom ver). false = kalah balapan, jangan dianggap berhasil.
async function save(env, row, profile, strikes, credit = 0) {
  const r = await env.DB.prepare("UPDATE accounts SET profile = ?, updated = ?, strikes = ?, ver = ver + 1, credit = credit - ? WHERE nick = ? AND ver = ?")
    .bind(JSON.stringify(profile), Math.floor(Date.now() / 1000), strikes, credit, row.nick, row.ver ?? 0).run();
  return r.meta.changes === 1;
}
const RETRY = { ok: false, reason: "coba lagi" };
// Hasil jual kartu di pasar disimpan di kolom `credit` (KageCoin) dan dimasukkan ke profil penjual pada permintaan berikutnya.
function applyCredit(profile, row) {
  const c = Math.max(0, Math.floor(row.credit ?? 0));
  if (c > 0) profile.kage = Math.min(1e9, profile.kage + c);
  return c;
}
const creditOf = (c) => (c > 0 ? { kage: c } : undefined);

// Versi browser (GitHub Pages) berada di alamat lain, jadi butuh izin CORS. APK Android tidak mengirim Origin.
const WEB_ORIGINS = ["https://r4f24-coder.github.io"];

export default {
  async fetch(req, env) {
    const origin = req.headers.get("origin");
    const cors = WEB_ORIGINS.includes(origin)
      ? { "access-control-allow-origin": origin, "access-control-allow-methods": "POST", "access-control-allow-headers": "content-type", "access-control-max-age": "86400", vary: "origin" }
      : null;
    if (req.method === "OPTIONS") return new Response(null, { status: cors ? 204 : 403, headers: cors || {} });
    const res = await handle(req, env);
    if (cors) for (const [k, v] of Object.entries(cors)) res.headers.set(k, v);
    return res;
  },
  async scheduled(_event, env, ctx) {
    ctx.waitUntil(recordPrices(env));
  },
};

async function handle(req, env) {
    if (req.method !== "POST") return json({ ok: false, reason: "pakai POST" }, 405);
    await init(env);
    const path = new URL(req.url).pathname;
    let b;
    try { b = await req.json(); } catch { return json({ ok: false, reason: "json tidak valid" }, 400); }
    const now = Math.floor(Date.now() / 1000);

    if (path === "/ping") return json({ ok: true, t: now });

    if (path === "/register") {
      const nick = String(b.nick ?? "").toLowerCase();
      if (!nickOk(b.nick) || typeof b.pass !== "string" || b.pass.length < 6 || b.pass.length > 64) return json({ ok: false, reason: "nickname 3-16 huruf/angka/_, password 6-64 karakter" }, 400);
      if (await env.DB.prepare("SELECT nick FROM accounts WHERE nick = ?").bind(nick).first()) return json({ ok: false, reason: "nickname sudah dipakai" }, 409);
      // migrasi data lama hanya dengan kunci rahasia pemilik (supaya pemain tidak bisa mendaftar dengan data palsu)
      let profile = freshProfile(String(b.nick));
      if (b.profile && env.MIGRATE_KEY && typeof b.migrate === "string" && await safeEq(b.migrate, env.MIGRATE_KEY)) { profile = sanitize(b.profile); profile.nickname = String(b.nick); if (!profile.owned.includes("naruto")) profile.owned.push("naruto"); }
      const salt = rnd(16), token = rnd(32);
      await env.DB.prepare("INSERT INTO accounts (nick, salt, pass, token, profile, updated, strikes, token_exp) VALUES (?,?,?,?,?,?,0,?)")
        .bind(nick, salt, await hashPass(b.pass, salt), await sha(token), JSON.stringify(profile), now, now + TOKEN_TTL).run();
      return json({ ok: true, token, profile, now });
    }

    if (path === "/login") {
      const nick = String(b.nick ?? "").toLowerCase();
      const row = await env.DB.prepare("SELECT * FROM accounts WHERE nick = ?").bind(nick).first();
      if (!row) return json({ ok: false, reason: "nickname atau password salah" }, 401);
      if ((row.lock_until ?? 0) > now) return json({ ok: false, reason: `terlalu banyak salah password, coba lagi ${row.lock_until - now} detik lagi` }, 429);
      if (typeof b.pass !== "string" || (await hashPass(b.pass, row.salt)) !== row.pass) {
        const bad = (row.bad ?? 0) + 1;
        const lock = bad >= LOGIN_FREE_TRIES ? now + Math.min(900, 30 * 2 ** (bad - LOGIN_FREE_TRIES)) : 0;
        await env.DB.prepare("UPDATE accounts SET bad = ?, lock_until = ? WHERE nick = ?").bind(bad, lock, nick).run();
        return json({ ok: false, reason: "nickname atau password salah" }, 401);
      }
      const token = rnd(32);
      await env.DB.prepare("UPDATE accounts SET token = ?, updated = ?, token_exp = ?, bad = 0, lock_until = 0 WHERE nick = ?").bind(await sha(token), now, now + TOKEN_TTL, nick).run();
      return json({ ok: true, token, now, profile: grantTest(JSON.parse(row.profile), nick) });
    }

    const row = await byToken(env, b.token);
    if (!row) return json({ ok: false, reason: "sesi tidak sah, masuk lagi", relogin: true }, 401);
    const stored = grantTest(JSON.parse(row.profile), row.nick);

    if (path === "/sync") {
      const v = validate(stored, b.profile, now - row.updated);
      if (!v.ok) { await save(env, row, stored, row.strikes + 1); return json({ ok: false, reason: v.reason, profile: stored }); }
      const cr = applyCredit(v.profile, row);
      if (!(await save(env, row, v.profile, row.strikes, cr))) return json(RETRY);
      return json({ ok: true, now, owned: v.profile.owned, pity: v.profile.pity, credit: creditOf(cr) });
    }

    if (path === "/gacha") {
      // tanpa "profile" di balasan supaya klien tidak mengembalikan data
      if (!bannerOpen(String(b.banner), now)) return json({ ok: false, reason: "banner limited sudah berganti", now });
      const v = validate(stored, b.profile, now - row.updated);
      if (!v.ok) { await save(env, row, stored, row.strikes + 1); return json({ ok: false, reason: v.reason, profile: stored }); }
      const g = pullGacha(v.profile, String(b.banner), Number(b.count), rngReal);
      if (!g.ok) { await save(env, row, v.profile, row.strikes); return json({ ok: false, reason: g.reason, profile: v.profile }); }
      const cr = applyCredit(g.profile, row);
      if (!(await save(env, row, g.profile, row.strikes, cr))) return json(RETRY);
      return json({ ok: true, results: g.results, profile: g.profile, credit: creditOf(cr) });
    }

    if (path === "/market") {
      // harga, grafik 24 jam, dan riwayat trade SEMUA pemain
      const coin = b.coin === "jounin" ? "jounin" : "kage";
      const cur = await marketPrice(env, coin, now, b.hint);
      await ensureHistory(env, coin, now);
      const pts = await env.DB.prepare("SELECT (t / ?) * ? AS tb, AVG(p) AS p FROM prices WHERE coin = ? AND t >= ? GROUP BY tb ORDER BY tb").bind(BUCKET, BUCKET, coin, now - CHART_SEC).all();
      const tr = await env.DB.prepare("SELECT t, nick, coin, side, price FROM trades ORDER BY id DESC LIMIT 60").all();
      const points = (pts.results ?? []).map((r) => [r.tb, Math.round(r.p)]);
      if (cur.src === "server" && cur.price > 0) points.push([now, Math.round(cur.price)]);
      return json({ ok: true, coin, price: cur.price, src: cur.src, points, trades: tr.results ?? [], diag: cur.src === "server" ? "" : fetchErrs.join(", ") });
    }

    if (path === "/trade") {
      const v = validate(stored, b.profile, now - row.updated);
      if (!v.ok) { await save(env, row, stored, row.strikes + 1); return json({ ok: false, reason: v.reason, profile: stored }); }
      const coin = String(b.coin), side = String(b.side);
      if (!COINS[coin]) return json({ ok: false, reason: "koin tidak dikenal" });
      const cur = await marketPrice(env, coin, now);   // trade HANYA memakai harga server (harga dari klien tidak dipercaya)
      if (!(cur.price > 0)) { await save(env, row, v.profile, row.strikes); return json({ ok: false, reason: "harga server belum tersedia, coba lagi sebentar" }); }
      const r = applyTrade(v.profile, coin, side, cur.price);
      if (!r.ok) { await save(env, row, v.profile, row.strikes); return json({ ok: false, reason: r.reason }); }
      const cr = applyCredit(r.profile, row);
      if (!(await save(env, row, r.profile, row.strikes, cr))) return json(RETRY);
      await env.DB.prepare("INSERT INTO trades (t, nick, coin, side, price) VALUES (?,?,?,?,?)").bind(now, String(stored.nickname ?? row.nick), coin, side, r.price).run();
      return json({ ok: true, price: r.price, profile: r.profile, credit: creditOf(cr) });
    }

    if (path === "/market_list") {
      const fmt = (r) => ({ id: r.id, seller: r.seller_name, price: r.price, t: r.t, card: JSON.parse(r.card) });
      const rs = await env.DB.prepare("SELECT id, seller_name, card, price, t FROM market WHERE status = 'open' AND seller <> ? ORDER BY id DESC LIMIT 60").bind(row.nick).all();
      const ms = await env.DB.prepare("SELECT id, seller_name, card, price, t FROM market WHERE status = 'open' AND seller = ? ORDER BY id DESC").bind(row.nick).all();
      const ss = await env.DB.prepare("SELECT seller_name, buyer_name, price, sold_t FROM market WHERE status = 'sold' ORDER BY sold_t DESC, id DESC LIMIT 30").all();
      return json({ ok: true, list: (rs.results ?? []).map(fmt), mine: (ms.results ?? []).map(fmt), sold: (ss.results ?? []).map((r) => ({ seller: r.seller_name, buyer: r.buyer_name ?? "?", price: r.price, t: r.sold_t })) });
    }

    if (path === "/rank") {
      // peringkat KageCoin: hanya pemain yang PUNYA KageCoin (>= 1, termasuk hasil jual kartu yang belum diambil); saldo 0 otomatis keluar
      const KS = "(COALESCE(json_extract(profile, '$.kage'), 0) + COALESCE(credit, 0))";
      const rs = await env.DB.prepare(`SELECT nick, json_extract(profile, '$.nickname') AS name, ${KS} AS k FROM accounts WHERE ${KS} >= 1 ORDER BY k DESC, nick LIMIT ?`).bind(CFG.RANK_LIMIT).all();
      const list = (rs.results ?? []).map((r, i) => ({ rank: i + 1, id: r.nick, name: String(r.name || r.nick), kage: Math.floor(r.k) }));
      const mine = Math.floor((stored.kage ?? 0) + (row.credit ?? 0));
      let me = null;
      if (mine >= 1) {
        const c = await env.DB.prepare(`SELECT COUNT(*) AS n FROM accounts WHERE ${KS} > ?`).bind(mine).first();
        me = { rank: (c?.n ?? 0) + 1, kage: mine };
      }
      return json({ ok: true, list, me });
    }

    if (path === "/rank_player") {
      const id = String(b.id ?? "").toLowerCase().slice(0, 40);
      const t = await env.DB.prepare("SELECT nick, profile, credit FROM accounts WHERE nick = ?").bind(id).first();
      if (!t) return json({ ok: false, reason: "pemain tidak ditemukan" });
      const p = JSON.parse(t.profile);
      const kage = Math.floor((p.kage ?? 0) + (t.credit ?? 0));
      if (kage < 1) return json({ ok: false, reason: "pemain ini sudah tidak punya KageCoin, tidak masuk rank" });
      const name = String(p.nickname || t.nick);
      const cur = await marketPrice(env, "kage", now);
      const price = cur.price > 0 ? Math.round(cur.price) : 0;
      // riwayat: trade koin + jual/beli kartu di pasar
      const tr = await env.DB.prepare("SELECT t, coin, side, price FROM trades WHERE nick = ? ORDER BY id DESC LIMIT 30").bind(name).all();
      const ms = await env.DB.prepare("SELECT seller, seller_name, buyer_name, price, sold_t FROM market WHERE status = 'sold' AND (seller = ? OR buyer = ?) ORDER BY sold_t DESC, id DESC LIMIT 30").bind(id, id).all();
      const hist = [];
      for (const r of tr.results ?? []) hist.push({ t: r.t, kind: r.coin, side: r.side, price: r.price });
      for (const r of ms.results ?? []) hist.push({ t: r.sold_t, kind: "card", side: r.seller === id ? "sell" : "buy", price: r.price, who: r.seller === id ? (r.buyer_name ?? "?") : r.seller_name });
      hist.sort((a, b2) => b2.t - a.t);
      // kartu: yang di tas (Legenda lengkap, Biasa hanya jumlah) + yang sedang dijual di pasar
      const eqOf = {};
      for (const k of Object.keys(p.equip ?? {})) for (const cid of p.equip[k] ?? []) if (cid >= 0) eqOf[cid] = k;
      const cards = (p.cards ?? []).filter((c) => c.r === 2).map((c) => ({ ...c, eq: eqOf[c.id] ?? "" }));
      const ls = await env.DB.prepare("SELECT card FROM market WHERE status = 'open' AND seller = ? ORDER BY id DESC LIMIT 10").bind(id).all();
      const listed = (ls.results ?? []).map((r) => ({ ...JSON.parse(r.card), eq: "", listed: true }));
      const g1 = String((p.guards ?? [])[0] || "naruto");
      return json({
        ok: true, id, name, xp: p.xp ?? 0, char: g1, nlv: (p.nlv ?? {})[g1] ?? 1, stars: (p.stars ?? {})[g1] ?? 0,
        kage, price, shadow_total: kage * price, cards: cards.concat(listed), common: (p.cards ?? []).filter((c) => c.r === 0).length,
        history: hist.slice(0, 40),
      });
    }

    if (path === "/market_sell" || path === "/market_buy" || path === "/market_cancel") {
      const v = validate(stored, b.profile, now - row.updated);
      if (!v.ok) { await save(env, row, stored, row.strikes + 1); return json({ ok: false, reason: v.reason, profile: stored }); }
      const p = v.profile;
      const cr = applyCredit(p, row);
      const fail = async (reason) => { await save(env, row, p, row.strikes, cr); return json({ ok: false, reason }); };
      const done = async () => { if (!(await save(env, row, p, row.strikes, cr))) return null; return json({ ok: true, profile: p, credit: creditOf(cr) }); };

      if (path === "/market_sell") {
        const price = Math.floor(Number(b.price));
        if (!(price >= CFG.MARKET_PRICE_MIN && price <= CFG.MARKET_PRICE_MAX)) return fail(`harga minimal ${CFG.MARKET_PRICE_MIN} KageCoin`);
        const cid = Math.floor(Number(b.card));
        const err = sellCheck(p, cid);
        if (err) return fail(err);
        const mine = await env.DB.prepare("SELECT COUNT(*) AS c FROM market WHERE seller = ? AND status IN ('open','new')").bind(row.nick).first();
        if (mine && mine.c >= CFG.MARKET_MAX_LISTINGS) return fail(`maksimal ${CFG.MARKET_MAX_LISTINGS} kartu dijual sekaligus`);
        const card = p.cards.find((c) => c.id === cid);
        // 'new' = belum bisa dibeli sampai kartu benar-benar keluar dari profil penjual
        const ins = await env.DB.prepare("INSERT INTO market (seller, seller_name, card, price, t, status) VALUES (?,?,?,?,?, 'new')")
          .bind(row.nick, String(stored.nickname || row.nick), JSON.stringify(card), price, now).run();
        const lid = ins.meta.last_row_id;
        p.cards = p.cards.filter((c) => c.id !== cid);
        const res = await done();
        if (!res) { await env.DB.prepare("DELETE FROM market WHERE id = ?").bind(lid).run(); return json(RETRY); }
        await env.DB.prepare("UPDATE market SET status = 'open' WHERE id = ?").bind(lid).run();
        return res;
      }

      const lid = Math.floor(Number(b.id));
      const L = await env.DB.prepare("SELECT * FROM market WHERE id = ? AND status = 'open'").bind(lid).first();
      if (!L) return fail("kartu sudah terjual atau ditarik");
      if (p.cards.length >= CFG.CARD_MAX) return fail("tas kartu penuh");
      const card = JSON.parse(L.card);
      const newCard = () => {
        const nid = Math.max(p.cseq, ...p.cards.map((c) => c.id + 1), 1);
        p.cseq = nid + 1;
        return { ...card, id: nid };
      };

      if (path === "/market_buy") {
        if (L.seller === row.nick) return fail("tidak bisa membeli kartu sendiri");
        if (p.kage < L.price) return fail("KageCoin tidak cukup");
        const got = await env.DB.prepare("UPDATE market SET status = 'sold', buyer = ?, buyer_name = ?, sold_t = ? WHERE id = ? AND status = 'open'").bind(row.nick, String(stored.nickname || row.nick), now, lid).run();
        if (got.meta.changes !== 1) return fail("kartu sudah terjual atau ditarik");
        p.kage -= L.price;
        p.cards.push(newCard());
        const res = await done();
        if (!res) { await env.DB.prepare("UPDATE market SET status = 'open', buyer = NULL, sold_t = NULL WHERE id = ? AND buyer = ?").bind(lid, row.nick).run(); return json(RETRY); }
        await env.DB.prepare("UPDATE accounts SET credit = credit + ? WHERE nick = ?").bind(L.price, L.seller).run();
        return res;
      }

      // /market_cancel: tarik kartu sendiri
      if (L.seller !== row.nick) return fail("itu bukan kartumu");
      const got = await env.DB.prepare("UPDATE market SET status = 'cancelled' WHERE id = ? AND status = 'open'").bind(lid).run();
      if (got.meta.changes !== 1) return fail("kartu sudah terjual atau ditarik");
      p.cards.push(newCard());
      const res = await done();
      if (!res) { await env.DB.prepare("UPDATE market SET status = 'open' WHERE id = ? AND status = 'cancelled'").bind(lid).run(); return json(RETRY); }
      return res;
    }

    return json({ ok: false, reason: "alamat tidak dikenal" }, 404);
}
