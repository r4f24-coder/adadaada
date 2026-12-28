// Tes logika server: node server/test.mjs
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { validate, pullGacha, freshProfile, sanitize, CFG, BANNERS, applyTrade, parsePrice, parseChart, LIMITED_ROTATION, ROTATION_SEC, ROTATION_START, activeLimited, bannerOpen } from "./worker.mjs";

let n = 0;
const t = (name, fn) => { fn(); n++; console.log("ok -", name); };
const base = () => { const p = freshProfile("Tes"); p.shadow = 50000; p.xp = 1000; return p; };
const clone = (p) => JSON.parse(JSON.stringify(p));

t("sinkron normal diterima", () => {
  const o = base(), x = clone(o); x.shadow += 3000; x.xp += 50; x.kills += 5;
  assert.equal(validate(o, x, 30).ok, true);
});
t("shadowCoin dipalsukan ditolak", () => {
  const o = base(), x = clone(o); x.shadow = 5000000;
  assert.equal(validate(o, x, 30).ok, false);
});
t("jual Kage hasil drop dalam satu jendela sinkron diterima, tapi menghabiskan jatah Kage", () => {
  const o = base(), x = clone(o); x.shadow += 908519901;   // 1 Kage jatuh lalu dijual sebelum sinkron
  const v = validate(o, x, 20);
  assert.equal(v.ok, true);
  assert.ok(v.profile.bank.kage < 3);
  const again = clone(v.profile); again.shadow += 9e9;
  assert.equal(validate(v.profile, again, 1).ok, false);   // jatah Kage habis, lonjakan berikutnya ditolak
});
t("sinkron berulang tidak menambah jatah cadangan", () => {
  let cur = base(), okn = 0;
  for (let i = 0; i < 10; i++) {
    const x = clone(cur); x.shadow += 150000; x.xp += 3000;
    const v = validate(cur, x, 1);
    if (v.ok) { okn++; cur = v.profile; }
  }
  assert.ok(okn <= 2, "lolos " + okn);
});
t("xp melonjak ditolak", () => {
  const o = base(), x = clone(o); x.xp += 1e6;
  assert.match(validate(o, x, 30).reason, /xp/);
});
t("level ninja tanpa bayar ditolak", () => {
  const o = base(), x = clone(o); o.shadow = 0; x.shadow = 0; x.nlv.naruto = 150;
  assert.equal(validate(o, x, 30).ok, false);
});
t("level ninja dengan bayar diterima", () => {
  const o = base(), x = clone(o); o.shadow = 100000; x.shadow = 100000 - 920 - 1 ; x.nlv.naruto = 2;
  assert.equal(validate(o, x, 30).ok, true);
});
t("upgrade tower tanpa bayar ditolak", () => {
  const o = base(), x = clone(o); o.shadow = 0; x.shadow = 0; x.up_hp = 10; x.up_regen = 10; x.up_armor = 10; x.up2_hp = 10;
  assert.equal(validate(o, x, 30).ok, false);
});
t("fragmen naik tanpa gacha ditolak", () => {
  const o = base(), x = clone(o); x.frags.naruto = 500;
  assert.match(validate(o, x, 30).reason, /fragmen/);
});
t("tukar fragmen antar ninja ditolak", () => {
  const o = base(); o.frags.naruto = 30;
  const x = clone(o); x.frags.naruto = 0; x.frags.minato = 10;
  assert.match(validate(o, x, 30).reason, /pindah/);
});
t("naik bintang dengan fragmen diterima, tanpa fragmen ditolak", () => {
  const o = base(); o.frags.naruto = 50;
  const ok = clone(o); ok.frags.naruto = 0; ok.stars.naruto = 1;
  assert.equal(validate(o, ok, 30).ok, true);
  const cheat = clone(o); cheat.stars.naruto = 5;
  assert.equal(validate(o, cheat, 30).ok, false);
});
t("owned dan pity milik server", () => {
  const o = base(), x = clone(o); x.owned.push("hashirama"); x.pity.standard = 999;
  const v = validate(o, x, 30);
  assert.equal(v.ok, true);
  assert.equal(v.profile.owned.includes("hashirama"), false);
  assert.equal(v.profile.pity.standard ?? 0, 0);
});
t("kartu sah diterima, kartu palsu ditolak", () => {
  const o = base(), good = clone(o), bad = clone(o);
  good.cards.push({ id: 1, r: 2, s: ["hp", "atk", "crit"], v: [100, 100, 100], a: "x.png" });
  assert.equal(validate(o, good, 30).ok, true);
  bad.cards.push({ id: 1, r: 2, s: ["hp", "atk", "crit"], v: [151, 100, 100], a: "x.png" });
  assert.equal(validate(o, bad, 30).ok, false);
  const bad2 = clone(o); bad2.cards.push({ id: 2, r: 0, s: ["hp", "atk"], v: [5, 4] });
  assert.equal(validate(o, bad2, 30).ok, false);
});
t("banjir kartu legenda ditolak", () => {
  const o = base(), x = clone(o);
  for (let i = 1; i <= 5; i++) x.cards.push({ id: i, r: 2, s: ["hp", "atk", "crit"], v: [100, 100, 100], a: "" });
  assert.match(validate(o, x, 30).reason, /legenda/);
});
t("jual kartu memberi jatah shadowCoin", () => {
  const o = base(); o.cards.push({ id: 1, r: 1, s: ["hp", "atk"], v: [10, 8], a: "" }); o.shadow = 0;
  const x = clone(o); x.cards = []; x.shadow = 3000;
  assert.equal(validate(o, x, 5).ok, true);
});
t("jual kage memberi jatah, kage dibeli dihitung", () => {
  const o = base(); o.kage = 2; o.shadow = 0;
  const sell = clone(o); sell.kage = 1; sell.shadow = 1.6e9;
  assert.equal(validate(o, sell, 5).ok, true);
  const o2 = base(); o2.shadow = 3e9;
  const buy = clone(o2); buy.kage = 1; buy.shadow = 3e9 - 1.6e9;
  assert.equal(validate(o2, buy, 5).ok, true);
});
t("beli Jounin diterima, tanpa bayar atau di bawah harga minimum ditolak, jual Jounin tidak memberi ShadowCoin", () => {
  const o2 = base(); o2.shadow = 1e8;
  const buy = clone(o2); buy.jounin = 2; buy.shadow = 1e8 - 2 * 3e7;
  assert.equal(validate(o2, buy, 5).ok, true);
  const nobank = () => Object.assign(clone(o2), { bank: { jounin: 0, kage: 0 } });
  const free = clone(o2); free.jounin = 10;
  assert.equal(validate(nobank(), free, 1).ok, false);
  const cheap = clone(o2); cheap.jounin = 20; cheap.shadow = 1e8 - 20 * 1e6;
  assert.equal(validate(nobank(), cheap, 1).ok, false);
  const o = base(); o.jounin = 5; o.shadow = 0; o.bank = { kage: 0 };
  const sell = clone(o); sell.jounin = 3; sell.shadow = 6e7;
  assert.equal(validate(o, sell, 5).ok, false);
});
t("trade di server: beli, jual, saldo kurang", () => {
  const p = base(); p.shadow = 1e8; p.jounin = 1;
  const b = applyTrade(p, "jounin", "buy", 2.7e7);
  assert.equal(b.ok, true); assert.equal(b.profile.jounin, 2); assert.equal(b.profile.shadow, 1e8 - 2.7e7);
  const s2 = applyTrade(p, "kage", "sell", 9e8);
  assert.equal(s2.ok, false);   // tidak punya kage
  assert.equal(applyTrade(p, "jounin", "sell", 2.7e7).ok, false);   // Jounin hanya bisa dibeli
  assert.equal(applyTrade(p, "kage", "buy", 9e8).ok, false);   // ShadowCoin kurang
  assert.equal(applyTrade(p, "emas", "buy", 1).ok, false);
  assert.equal(applyTrade(p, "jounin", "buy", 0).ok, false);
});
t("membaca harga Indodax / CoinGecko dan riwayat", () => {
  assert.equal(parsePrice("kage", { ticker: { last: "907719986" } }), 907719986);
  assert.equal(parsePrice("jounin", { ethereum: { idr: 27400000 } }), 27400000);
  assert.equal(parsePrice("jounin", { bitcoin: { idr: 1 } }), 0);
  assert.equal(parsePrice("kage", null), 0);
  assert.equal(parsePrice("kage", { data: { amount: "905000000.5", currency: "IDR" } }), 905000000.5);
  assert.equal(parsePrice("jounin", { data: { currency: "ETH", rates: { IDR: "27400000" } } }), 27400000);
  assert.equal(parsePrice("jounin", { data: { rates: {} } }), 0);
  const c = parseChart({ prices: [[1000000000000, 5], [1000000000500, 6], [1000000900000, 7], ["x", 1]] });
  assert.deepEqual(c.map((r) => r[1]), [6, 7]);
});
t("kage palsu ditolak", () => {
  const o = base(), x = clone(o); x.kage = 50;
  assert.equal(validate(o, x, 30).ok, false);
});
t("pemain jujur di tempo tercepat tidak pernah ditolak (simulasi 200 sesi x 2 jam)", () => {
  let seed = 12345;
  const rnd = () => {   // mulberry32: acak yang tetap (hasil tes selalu sama)
    seed = (seed + 0x6D2B79F5) | 0;
    let z = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    z = (z + Math.imul(z ^ (z >>> 7), 61 | z)) ^ z;
    return ((z ^ (z >>> 14)) >>> 0) / 4294967296;
  };
  const range = (a, b) => a + rnd() * (b - a);
  const int = (a, b) => a + Math.floor(rnd() * (b - a + 1));
  for (let s = 0; s < 200; s++) {
    let cur = base(), x = clone(cur), nextKill = 1, boss = range(30, 150), id = 0;
    const card = (r) => x.cards.push(r === 2 ? { id: ++id, r, s: ["hp", "atk", "crit"], v: [100, 100, 100], a: "" } : { id: ++id, r, s: ["hp"], v: [5], a: "" });
    const kill = (isBoss) => {
      x.kills++; x.xp += isBoss ? 50 : 5 + Math.round(0.6 * int(0, 149));
      if (isBoss) x.shadow += 10000; else if (rnd() < 0.943) x.shadow += int(100, 1000);
      if (isBoss) x.jounin += int(5, 10); else if (rnd() < 0.022) x.jounin++;
      if (rnd() < (isBoss ? 0.005 : 0.0003)) x.kage++;
      if (rnd() < (isBoss ? 0.005 : 0.0003)) card(2);
      else if (rnd() < (isBoss ? 0.2 : 0.012)) card(0);
    };
    for (let now = 1; now <= 7200; now++) {
      if (now >= nextKill) { kill(false); nextKill += range(1.2, 2.2); }
      if (now >= boss) { kill(true); if (rnd() < 0.04) kill(true); boss = now + 10 + range(30, 150); }
      if (now % 20 === 0) {
        const v = validate(cur, x, 20);
        assert.equal(v.ok, true, `sesi ${s} detik ${now}: ${v.reason}`);
        cur = v.profile; x = clone(cur);
        if (x.cards.length > 80) { x.cards = []; cur.cards = []; }   // tas dikosongkan (tidak diuji di sini)
      }
    }
  }
});
t("kenaikan beruntun di atas batas ditolak", () => {
  // tiap sinkron 20 detik mencoba menambah jauh di atas perolehan normal; hanya cadangan awal yang lolos
  const gain = (field, per) => {
    let cur = base(), total = 0;
    for (let i = 0; i < 180; i++) {          // 1 jam
      const x = clone(cur); x[field] += per;
      const v = validate(cur, x, 20);
      if (v.ok) { cur = v.profile; total += per; }
    }
    return total;
  };
  assert.ok(gain("jounin", 5) <= 800, "jounin " + gain("jounin", 5));
  assert.ok(gain("kage", 1) <= 7, "kage " + gain("kage", 1));
  assert.ok(gain("shadow", 50000) <= 5.5e6, "shadow " + gain("shadow", 50000));
});
t("banner limited bergiliran tiap 3 hari, sama dengan game.gd", () => {
  const gd = readFileSync(new URL("../scripts/game.gd", import.meta.url), "utf8");
  assert.ok(gd.includes(`const ROTATION_START := ${ROTATION_START}`));
  assert.ok(gd.includes(`const LIMITED_ROTATION := ${JSON.stringify(LIMITED_ROTATION).replaceAll(",", ", ")}`));
  assert.equal(activeLimited(ROTATION_START), "hashirama");
  assert.equal(activeLimited(ROTATION_START + ROTATION_SEC - 1), "hashirama");
  assert.equal(activeLimited(ROTATION_START + ROTATION_SEC), "hiruzen");
  assert.equal(activeLimited(ROTATION_START + 4 * ROTATION_SEC), "hashirama");
  assert.ok(bannerOpen("standard", ROTATION_START) && !bannerOpen("madara", ROTATION_START));
});

t("gacha: biaya, pity, dan fragmen", () => {
  const p = base(); p.shadow = 100000;
  let seq = 0.99; const rng = () => seq;   // tidak pernah kena karakter
  const g = pullGacha(p, "standard", 10, rng);
  assert.equal(g.ok, true);
  assert.equal(g.profile.shadow, 0);
  assert.equal(g.results.length, 10);
  assert.ok(g.results.every((r) => r.frags >= 1 && r.frags <= 10));
  assert.equal(g.profile.pity.standard, 10);
});
t("gacha: jaminan karakter di tarikan ke-50", () => {
  const p = base(); p.shadow = 1e6; p.pity.standard = 49;
  const g = pullGacha(p, "standard", 1, () => 0.99);
  assert.equal(g.results[0].hit, true);
  assert.equal(g.profile.pity.standard, 0);
});
t("gacha: karakter ganda jadi 50 fragmen", () => {
  const p = base(); p.shadow = 1e6; p.owned.push("minato");
  const g = pullGacha(p, "standard", 1, () => 0.04);   // 0.03 <= r < 0.06 -> minato
  assert.equal(g.results[0].char, "minato");
  assert.equal(g.results[0].frags, 50);
  assert.equal(g.results[0].new, false);
});
t("gacha: koin kurang atau jumlah aneh ditolak", () => {
  const p = base(); p.shadow = 5;
  assert.equal(pullGacha(p, "standard", 1, Math.random).ok, false);
  p.shadow = 1e9;
  assert.equal(pullGacha(p, "standard", 1000, Math.random).ok, false);
  assert.equal(pullGacha(p, "tidakada", 1, Math.random).ok, false);
});
t("gacha: peluang sesuai (simulasi 200000 tarikan standar)", () => {
  const p = base(); p.shadow = 1e12;
  let hits = 0, total = 0;
  for (let i = 0; i < 20000; i++) { p.pity.standard = 0; const g = pullGacha(p, "standard", 10, Math.random); for (const r of g.results) { total++; if (r.hit) hits++; } }
  const rate = hits / total;
  assert.ok(rate > 0.055 && rate < 0.075, "rate " + rate);   // 6% + sedikit jaminan
});
t("sanitize membuang kunci asing dan menjepit angka", () => {
  const s = sanitize({ shadow: -5, xp: "abc", evil: 1, nlv: { naruto: 99999 } });
  assert.equal(s.shadow, 0); assert.equal(s.xp, 0); assert.equal(s.evil, undefined); assert.equal(s.nlv.naruto, 150);
});
console.log(`\n${n} tes lulus`);
