// Tes endpoint /rank: node --experimental-sqlite server/rank_test.mjs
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

const a = await call("/register", { nick: "Kaya", pass: "rahasia1" });
const b = await call("/register", { nick: "Miskin", pass: "rahasia1" });
const c = await call("/register", { nick: "Sedang", pass: "rahasia1" });
const cardL = { id: 1, r: 2, s: ["hp", "atk", "crit"], v: [100, 120, 150], a: "x.png" };
db.exec(`UPDATE accounts SET profile = json_set(profile, '$.kage', 50, '$.shadow', 2000000000, '$.cards', json('[${JSON.stringify(cardL)}]'), '$.equip', json('{"naruto":[1,-1]}')) WHERE nick = 'kaya'`);
db.exec("UPDATE accounts SET profile = json_set(profile, '$.kage', 7) WHERE nick = 'sedang'");

let r = await call("/rank", { token: b.token });
assert.equal(r.ok, true); assert.deepEqual(r.list.map((x) => [x.rank, x.name, x.kage]), [[1, "Kaya", 50], [2, "Sedang", 7]]); assert.equal(r.me, null);
console.log("ok - rank hanya berisi yang punya KageCoin:", r.list.map((x) => `${x.rank}.${x.name}=${x.kage}`).join(" "));

db.exec("UPDATE accounts SET profile = json_set(profile, '$.kage', 1) WHERE nick = 'miskin'");
r = await call("/rank", { token: b.token });
assert.equal(r.list.length, 3); assert.deepEqual(r.me, { rank: 3, kage: 1 });
console.log("ok - punya 1 KageCoin masuk rank, posisi sendiri", JSON.stringify(r.me));

// dijual semua -> keluar dari rank
age(40);
r = await call("/trade", { token: b.token, profile: prof("miskin"), coin: "kage", side: "sell" });
assert.equal(r.ok, true);
r = await call("/rank", { token: a.token });
assert.deepEqual(r.list.map((x) => x.name), ["Kaya", "Sedang"]); assert.equal(r.list.every((x) => x.kage >= 1), true);
console.log("ok - jual semua KageCoin -> keluar rank");

// hasil jual kartu yang belum diambil ikut dihitung
db.exec("UPDATE accounts SET credit = 5 WHERE nick = 'sedang'");
r = await call("/rank", { token: a.token });
assert.equal(r.list[1].kage, 12);
db.exec("UPDATE accounts SET credit = 0 WHERE nick = 'sedang'");

// detail pemain
r = await call("/rank_player", { token: b.token, id: "kaya" });
assert.equal(r.ok, true); assert.equal(r.name, "Kaya"); assert.equal(r.kage, 50); assert.equal(r.char, "naruto");
assert.equal(r.price, btc); assert.equal(r.shadow_total, 50 * btc);
assert.equal(r.cards.length, 1); assert.equal(r.cards[0].eq, "naruto");
console.log("ok - detail pemain: kage", r.kage, "total shadow", r.shadow_total, "kartu", r.cards.length);
r = await call("/rank_player", { token: b.token, id: "miskin" });
assert.equal(r.ok, false);
console.log("ok - pemain tanpa KageCoin ditolak:", r.reason);

// riwayat: trade koin + jual kartu
await call("/market_sell", { token: a.token, profile: prof("kaya"), card: 1, price: 3 }).catch(() => {});
console.log("tes rank lulus");
