// Tes endpoint /market dan /trade (harga dari server, riwayat semua pemain): node --experimental-sqlite server/market_test.mjs
import { DatabaseSync } from "node:sqlite";
import assert from "node:assert/strict";
import worker from "./worker.mjs";

const db = new DatabaseSync(":memory:");
const env = { DB: {
  exec: async (q) => { db.exec(q); },
  prepare: (q) => { let args = []; const st = db.prepare(q); const o = { bind: (...a) => { args = a; return o; },
    first: async () => st.get(...args) ?? null, all: async () => ({ results: st.all(...args) }),
    run: async () => { const r = st.run(...args); return { meta: { changes: Number(r.changes) } }; } }; return o; },
} };
// harga palsu dari "internet"
let btc = 907719986, eth = 27400000, netOk = true, cbOk = true;
globalThis.fetch = async (url) => {
  if (!netOk) throw new Error("offline");
  const u = String(url);
  if (u.includes("coinbase.com")) { if (!cbOk) return new Response("{}", { status: 404 }); return new Response(JSON.stringify(u.includes("BTC") ? { data: { amount: String(btc), currency: "IDR" } } : { data: { currency: "ETH", rates: { IDR: String(eth) } } })); }
  if (u.includes("btcidr")) return new Response(JSON.stringify({ ticker: { last: String(btc) } }));
  if (u.includes("ethidr")) return new Response(JSON.stringify({ ticker: { last: String(eth) } }));
  if (u.includes("market_chart")) { const n = Math.floor(Date.now() / 1000); return new Response(JSON.stringify({ prices: Array.from({ length: 30 }, (_, i) => [(n - 86000 + i * 2800) * 1000, 1e7 + i * 1e5]) })); }
  return new Response("{}", { status: 404 });
};
const call = async (path, body) => { const r = await worker.fetch(new Request("https://x" + path, { method: "POST", body: JSON.stringify(body) }), env); return { s: r.status, ...(await r.json()) }; };
const age = (s) => db.exec(`UPDATE accounts SET updated = updated - ${s}`);
const prof = (nick) => JSON.parse(db.prepare("SELECT profile FROM accounts WHERE nick = ?").get(nick).profile);

const a = await call("/register", { nick: "Pemain1", pass: "rahasia1" });
const b = await call("/register", { nick: "Pemain2", pass: "rahasia1" });
db.exec("UPDATE accounts SET profile = json_set(profile, '$.shadow', 2000000000, '$.jounin', 3) WHERE nick = 'pemain1'");

const m = await call("/market", { token: a.token, coin: "jounin" });
assert.equal(m.ok, true); assert.equal(m.price, eth); assert.equal(m.src, "server");
assert.ok(m.points.length >= 10, "grafik terisi dari riwayat");
console.log("ok - /market: harga server", m.price, "titik grafik", m.points.length);

age(40);
let r = await call("/trade", { token: a.token, profile: prof("pemain1"), coin: "jounin", side: "buy" });
assert.equal(r.ok, true); assert.equal(r.profile.jounin, 4); assert.equal(r.profile.shadow, 2000000000 - eth);
console.log("ok - beli 1 Jounin di harga server");
age(40);
r = await call("/trade", { token: a.token, profile: prof("pemain1"), coin: "jounin", side: "sell" });
assert.equal(r.ok, false);
console.log("ok - jual Jounin ditolak:", r.reason);
age(40);
r = await call("/trade", { token: a.token, profile: prof("pemain1"), coin: "kage", side: "buy" });
assert.equal(r.ok, true);
console.log("ok - beli 1 Kage");
age(40);
r = await call("/trade", { token: a.token, profile: prof("pemain1"), coin: "kage", side: "sell" });
assert.equal(r.ok, true);
console.log("ok - jual 1 Kage");
age(40);
r = await call("/trade", { token: a.token, profile: prof("pemain1"), coin: "kage", side: "sell" });
assert.equal(r.ok, false); assert.equal(r.profile, undefined);
console.log("ok - jual Kage tanpa punya: ditolak dengan alasan", r.reason);

const mk = await call("/market", { token: b.token, coin: "jounin" });
assert.equal(mk.trades.length, 3); assert.equal(mk.trades[0].side, "sell"); assert.equal(mk.trades[0].coin, "kage"); assert.equal(mk.trades[0].nick, "Pemain1");
console.log("ok - pemain lain melihat riwayat semua pemain:", mk.trades.map((x) => `${x.nick} ${x.side} ${x.coin} ${x.price}`).join(" | "));

// server tidak bisa ambil harga: pakai harga cadangan dari klien hanya bila dalam batas
netOk = false;
db.exec("DELETE FROM prices");
age(40);
const tr0 = await call("/trade", { token: a.token, profile: prof("pemain1"), coin: "kage", side: "buy", hint: 9e8 });
assert.equal(tr0.ok, false);
console.log("ok - trade tanpa harga server ditolak walau klien mengirim harga:", tr0.reason);
const bad = await call("/market", { token: a.token, coin: "kage", hint: 5 });
assert.equal(bad.price, 0);
const good = await call("/market", { token: a.token, coin: "kage", hint: 9e8 });
assert.equal(good.price, 9e8); assert.equal(good.src, "klien");
console.log("ok - cadangan harga klien hanya dalam batas (5 ditolak, 9e8 diterima, tidak masuk grafik)");
assert.equal(db.prepare("SELECT COUNT(*) c FROM prices WHERE coin='kage'").get().c, 0);

// cron
netOk = true;
let job; await worker.scheduled({}, env, { waitUntil: (p) => { job = p; } });
await job;
assert.equal(db.prepare("SELECT COUNT(*) c FROM prices WHERE coin='kage'").get().c, 1);
console.log("ok - cron mencatat harga");
console.log("tes market lulus");
