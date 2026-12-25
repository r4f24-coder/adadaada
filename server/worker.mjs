// Shadow Brawl: server akun + validasi ekonomi (Cloudflare Worker + D1). Satu berkas, tanpa dependensi.
// Pasang: lihat server/README.md. Binding yang dibutuhkan: D1 bernama DB. Rahasia opsional: MIGRATE_KEY.
//
// Prinsip: klien tetap menjalankan game, tetapi SERVER memegang data resmi. Tiap sinkron, server membandingkan data baru
// dengan data tersimpan dan menolak lonjakan yang tidak masuk akal (koin, XP, kartu, level tanpa bayar, dst).
// Gacha diundi di server. Ini bukan antipalsu mutlak (server tidak melihat pertarungan), tetapi membatasi kecurangan.

// ---------------------------------------------------------------- konfigurasi (samakan dengan scripts/game.gd)
export const CFG = {
  XP_RATE: 300, XP_SLACK: 3000,            // XP maks per detik + cadangan
  KILL_RATE: 6, KILL_SLACK: 60,
  SHADOW_RATE: 4000, SHADOW_SLACK: 150000, // pemasukan ShadowCoin maks per detik + cadangan (drop monster/bos)
  KAGE_PRICE_MAX: 3e9, KAGE_PRICE_MIN: 2e8, // harga 1 KageCoin (rupiah BTC) batas atas / bawah untuk jual / beli
  JOUNIN_RATE: 0.3, JOUNIN_SLACK: 60,      // JouninCoin dari drop (bos selalu menjatuhkan 5-10, muncul tiap 30-150 detik)
  JOUNIN_PRICE_MAX: 1e8, JOUNIN_PRICE_MIN: 1.5e7, // harga 1 JouninCoin (rupiah ETH) batas atas / bawah untuk jual / beli
  JOUNIN_HID_SLACK: 10, JOUNIN_HID_SEC: 1800,     // Jounin hasil drop yang dijual sebelum sempat tersinkron: maks 10, isi ulang 10 per 30 menit
  KAGE_DROP_RATE: 1 / 300, KAGE_DROP_SLACK: 2, KAGE_REFILL_SEC: 3600,   // Kage: jatah maks 2 sekaligus, isi ulang 2 per jam
  BANK_REFILL_SEC: 60,                     // cadangan (SLACK) terisi penuh lagi dalam selang ini; tidak bisa diambil ulang dengan sinkron berulang
  CARD_RATE: 1 / 12, CARD_SLACK: 4,        // kartu baru dari drop
  LEGEND_RATE: 1 / 120, LEGEND_SLACK: 1,
  MAX_DT: 6 * 3600,                        // selang waktu maks yang dihitung untuk jatah
  CARD_MAX: 100,
  NINJA_MAX: 150, UP_MAX: 10, STAR_MAX: 5, LEVEL_XP_MAX: 5e8,
  POTION_PRICE: 1000,
  UP_BASE: { hp: 1000, regen: 1500, armor: 2000 },
  STAR_COST: [10, 20, 40, 80, 160],
  CARD_SELL: [500, 3000, 15000],
  CARD_STATS: ["hp", "atk", "ch", "crit", "cdmg"],
  CARD_VAL: { hp: [5, 10, 18], atk: [4, 8, 14], ch: [5, 10, 16], crit: [2, 4, 7], cdmg: [10, 20, 35] },
  PBKDF2_ITER: 10000,
};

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
    if (!t || c.v[k] !== t[c.r]) return false;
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
  const refill = (key, slack, sec = CFG.BANK_REFILL_SEC) => Math.min(slack, (bank[key] ?? slack) + (slack * dt) / sec);
  const take = (key, gain, rate, slack, sec) => {
    const cur = refill(key, slack, sec);
    if (gain > rate * dt + cur) return false;
    bank[key] = Math.max(0, cur - Math.max(0, gain - rate * dt));
    return true;
  };

  // kolom milik server
  n.nickname = o.nickname;
  n.owned = o.owned.slice();
  n.pity = { ...o.pity };

  if (n.xp < o.xp) return bad("xp turun");
  if (!take("xp", n.xp - o.xp, CFG.XP_RATE, CFG.XP_SLACK)) return bad("xp naik terlalu cepat");
  if (n.kills < o.kills || !take("kills", n.kills - o.kills, CFG.KILL_RATE, CFG.KILL_SLACK)) return bad("kills tidak wajar");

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
  if (!take("card", added, CFG.CARD_RATE, CFG.CARD_SLACK, 600)) return bad("kartu baru terlalu banyak");
  if (!take("legend", addedLegend, CFG.LEGEND_RATE, CFG.LEGEND_SLACK, 1800)) return bad("kartu legenda terlalu banyak");

  // koin langka
  // Jounin: kenaikan di dalam jatah drop dianggap drop, kelebihannya dianggap dibeli (harus ada ShadowCoin keluar); penurunan = dijual.
  const jcur = refill("jounin", CFG.JOUNIN_SLACK);
  const jAllow = Math.floor(CFG.JOUNIN_RATE * dt + jcur);
  const dJ = n.jounin - o.jounin;
  const keptJ = Math.max(0, dJ);
  const jDrops = Math.min(keptJ, jAllow);
  const jBought = keptJ - jDrops;
  const jSold = Math.max(0, -dJ);
  const dKage = n.kage - o.kage;
  const kcur = refill("kage", CFG.KAGE_DROP_SLACK, CFG.KAGE_REFILL_SEC);
  const kageAllow = Math.floor(CFG.KAGE_DROP_RATE * dt + kcur);   // Kage dari drop yang boleh muncul di selang ini
  const kept = Math.max(0, dKage);
  const kageDrops = Math.min(kept, kageAllow);                  // kenaikan Kage yang dianggap drop
  const kageSold = Math.max(0, -dKage);
  const kageBought = kept - kageDrops;                          // sisanya harus dibeli (harus ada ShadowCoin keluar)

  // pecahan: nilai (fragmen + biaya bintang) tidak boleh naik; fragmen baru hanya dari gacha di server
  if (fragValue(n) > fragValue(o)) return bad("fragmen naik tanpa gacha");
  for (const id of Object.keys(n.stars)) if ((n.stars[id] ?? 0) > CFG.STAR_MAX) return bad("bintang terlalu tinggi");

  // ShadowCoin: tidak boleh melebihi (saldo lama + pemasukan maksimal + hasil jual) dikurangi pengeluaran yang terbukti
  const potBought = Math.max(0, n.pot_hp - o.pot_hp) + Math.max(0, n.pot_ch - o.pot_ch);
  const spent = ninjaSpent(o.nlv, n.nlv) + towerSpent(o, n) + potBought * CFG.POTION_PRICE + kageBought * CFG.KAGE_PRICE_MIN + jBought * CFG.JOUNIN_PRICE_MIN;
  const scur = refill("shadow", CFG.SHADOW_SLACK);
  const base = o.shadow + CFG.SHADOW_RATE * dt + kageSold * CFG.KAGE_PRICE_MAX + jSold * CFG.JOUNIN_PRICE_MAX + sold;
  const need = n.shadow + spent - (base + scur);
  // Kage atau Jounin yang jatuh LALU DIJUAL di selang sinkron yang sama tidak terlihat di jumlah koinnya; kelebihan ShadowCoin
  // dijelaskan oleh jual koin hasil drop, selama jumlahnya dalam jatah drop dan harganya dalam batas harga.
  let hiddenK = 0, hiddenJ = 0;
  const hcur = refill("jhid", CFG.JOUNIN_HID_SLACK, CFG.JOUNIN_HID_SEC);
  if (need > 0) {
    const availK = Math.max(0, kageAllow - kageDrops);
    const availJ = Math.max(0, Math.min(jAllow - jDrops, Math.floor(hcur)));
    const minUnit = Math.min(availK > 0 ? CFG.KAGE_PRICE_MIN : Infinity, availJ > 0 ? CFG.JOUNIN_PRICE_MIN : Infinity);
    if (n.shadow + spent - base < minUnit) return bad("shadowCoin tidak wajar");   // lebih kecil dari harga 1 koin: bukan hasil jual koin
    const kOk = n.shadow + spent - base >= CFG.KAGE_PRICE_MIN;   // selisih sekecil itu tidak mungkin hasil jual Kage
    hiddenK = kOk ? Math.min(availK, Math.ceil(need / CFG.KAGE_PRICE_MAX)) : 0;
    const rest = need - hiddenK * CFG.KAGE_PRICE_MAX;
    if (rest > 0) {
      hiddenJ = Math.ceil(rest / CFG.JOUNIN_PRICE_MAX);
      if (hiddenJ > availJ) return bad("shadowCoin tidak wajar");
    }
  }
  const excess = Math.max(0, n.shadow + spent - base);
  bank.shadow = Math.max(0, scur - Math.min(scur, excess));
  bank.kage = Math.max(0, kcur - Math.max(0, kageDrops + hiddenK - CFG.KAGE_DROP_RATE * dt));
  bank.jounin = Math.max(0, jcur - Math.max(0, jDrops + hiddenJ - CFG.JOUNIN_RATE * dt));
  bank.jhid = Math.max(0, hcur - hiddenJ);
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
  // kolom tambahan (aman dijalankan berulang: kolom yang sudah ada diabaikan)
  for (const col of ["ver INTEGER NOT NULL DEFAULT 0", "bad INTEGER NOT NULL DEFAULT 0", "lock_until INTEGER NOT NULL DEFAULT 0", "token_exp INTEGER NOT NULL DEFAULT 0"]) {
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
async function save(env, row, profile, strikes) {
  const r = await env.DB.prepare("UPDATE accounts SET profile = ?, updated = ?, strikes = ?, ver = ver + 1 WHERE nick = ? AND ver = ?")
    .bind(JSON.stringify(profile), Math.floor(Date.now() / 1000), strikes, row.nick, row.ver ?? 0).run();
  return r.meta.changes === 1;
}
const RETRY = { ok: false, reason: "coba lagi" };

export default {
  async fetch(req, env) {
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
      return json({ ok: true, token, profile });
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
      return json({ ok: true, token, profile: JSON.parse(row.profile) });
    }

    const row = await byToken(env, b.token);
    if (!row) return json({ ok: false, reason: "sesi tidak sah, masuk lagi", relogin: true }, 401);
    const stored = JSON.parse(row.profile);

    if (path === "/sync") {
      const v = validate(stored, b.profile, now - row.updated);
      if (!v.ok) { await save(env, row, stored, row.strikes + 1); return json({ ok: false, reason: v.reason, profile: stored }); }
      if (!(await save(env, row, v.profile, row.strikes))) return json(RETRY);
      return json({ ok: true, owned: v.profile.owned, pity: v.profile.pity });
    }

    if (path === "/gacha") {
      const v = validate(stored, b.profile, now - row.updated);
      if (!v.ok) { await save(env, row, stored, row.strikes + 1); return json({ ok: false, reason: v.reason, profile: stored }); }
      const g = pullGacha(v.profile, String(b.banner), Number(b.count), rngReal);
      if (!g.ok) { await save(env, row, v.profile, row.strikes); return json({ ok: false, reason: g.reason, profile: v.profile }); }
      if (!(await save(env, row, g.profile, row.strikes))) return json(RETRY);
      return json({ ok: true, results: g.results, profile: g.profile });
    }

    return json({ ok: false, reason: "alamat tidak dikenal" }, 404);
  },
};
