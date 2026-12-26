// Tes pasar kartu Legenda antar pemain (harga KageCoin): node --experimental-sqlite server/cards_test.mjs
import { DatabaseSync } from "node:sqlite";
import assert from "node:assert/strict";
import worker from "./worker.mjs";

const db = new DatabaseSync(":memory:");
const env = { DB: {
  exec: async (q) => { db.exec(q); },
  prepare: (q) => { let args = []; const st = db.prepare(q); const o = { bind: (...a) => { args = a; return o; },
    first: async () => st.get(...args) ?? null, all: async () => ({ results: st.all(...args) }),
    run: async () => { const r = st.run(...args); return { meta: { changes: Number(r.changes), last_row_id: Number(r.lastInsertRowid) } }; } }; return o; },
} };
globalThis.fetch = async () => new Response("{}", { status: 404 });
const call = async (path, body) => { const r = await worker.fetch(new Request("https://x" + path, { method: "POST", body: JSON.stringify(body) }), env); return { s: r.status, ...(await r.json()) }; };
const age = (s) => db.exec(`UPDATE accounts SET updated = updated - ${s}`);
const prof = (nick) => JSON.parse(db.prepare("SELECT profile FROM accounts WHERE nick = ?").get(nick).profile);
const setProf = (nick, f) => { const p = prof(nick); f(p); db.prepare("UPDATE accounts SET profile = ? WHERE nick = ?").run(JSON.stringify(p), nick); };

const A = await call("/register", { nick: "Penjual", pass: "rahasia1" });
const B = await call("/register", { nick: "Pembeli", pass: "rahasia1" });
const legend = { id: 7, r: 2, s: ["hp", "atk", "crit"], v: [100, 100, 100], a: "x.png" };
const biasa = { id: 8, r: 0, s: ["hp"], v: [5], a: "" };
setProf("penjual", (p) => { p.cards = [legend, biasa, { ...legend, id: 9 }]; p.cseq = 10; p.equip = { naruto: [9, -1] }; });
setProf("pembeli", (p) => { p.kage = 5; p.cards = [{ id: 3, r: 0, s: ["atk"], v: [4], a: "" }]; p.cseq = 4; });

const sell = async (cid, price) => { age(30); return call("/market_sell", { token: A.token, profile: prof("penjual"), card: cid, price }); };
let r = await sell(8, 2); assert.equal(r.ok, false); console.log("ok - kartu Biasa ditolak:", r.reason);
r = await sell(9, 2); assert.equal(r.ok, false); console.log("ok - kartu yang sedang dipakai ditolak:", r.reason);
r = await sell(7, 0); assert.equal(r.ok, false); console.log("ok - harga di bawah 1 ditolak:", r.reason);
r = await sell(7, 2); assert.equal(r.ok, true); assert.ok(!r.profile.cards.some((c) => c.id === 7));
console.log("ok - jual kartu Legenda seharga 2 KageCoin; kartu keluar dari tas penjual");

const list = await call("/market_list", { token: B.token });
assert.equal(list.list.length, 1); assert.equal(list.list[0].price, 2); assert.equal(list.mine.length, 0);
const la = await call("/market_list", { token: A.token });
assert.equal(la.list.length, 0); assert.equal(la.mine.length, 1);
console.log("ok - daftar pasar terlihat pemain lain");

const buy = async (tok, nick, id) => { age(30); return call("/market_buy", { token: tok, profile: prof(nick), id }); };
r = await buy(A.token, "penjual", list.list[0].id); assert.equal(r.ok, false); console.log("ok - beli kartu sendiri ditolak:", r.reason);
setProf("pembeli", (p) => { p.kage = 1; });
r = await buy(B.token, "pembeli", list.list[0].id); assert.equal(r.ok, false); console.log("ok - KageCoin kurang ditolak:", r.reason);
setProf("pembeli", (p) => { p.kage = 5; });
r = await buy(B.token, "pembeli", list.list[0].id); assert.equal(r.ok, true);
assert.equal(r.profile.kage, 3); assert.equal(r.profile.cards.length, 2);
const got = r.profile.cards.find((c) => c.r === 2); assert.deepEqual(got.v, [100, 100, 100]); assert.ok(got.id >= 4);
console.log("ok - beli: KageCoin 5 -> 3, kartu Legenda pindah ke pembeli (id", got.id + ")");
r = await buy(B.token, "pembeli", list.list[0].id); assert.equal(r.ok, false); console.log("ok - beli dua kali ditolak:", r.reason);

// hasil penjualan masuk ke penjual pada permintaan berikutnya, tepat sekali
age(30);
let sy = await call("/sync", { token: A.token, profile: prof("penjual") });
assert.equal(sy.ok, true); assert.deepEqual(sy.credit, { kage: 2 }); assert.equal(prof("penjual").kage, 2);
age(30);
sy = await call("/sync", { token: A.token, profile: prof("penjual") });
assert.equal(sy.credit, undefined); assert.equal(prof("penjual").kage, 2);
console.log("ok - penjual menerima 2 KageCoin tepat sekali");

// tarik kembali kartu sendiri
r = await sell(9 === 9 ? 7 : 7, 3);   // kartu 7 sudah dijual: tidak ada lagi di tas
assert.equal(r.ok, false);
setProf("penjual", (p) => { p.equip = {}; });
r = await sell(9, 3); assert.equal(r.ok, true);
const mine = (await call("/market_list", { token: A.token })).mine[0];
age(30);
r = await call("/market_cancel", { token: B.token, profile: prof("pembeli"), id: mine.id }); assert.equal(r.ok, false);
console.log("ok - menarik kartu orang lain ditolak:", r.reason);
age(30);
r = await call("/market_cancel", { token: A.token, profile: prof("penjual"), id: mine.id });
assert.equal(r.ok, true); assert.ok(r.profile.cards.some((c) => c.r === 2));
assert.equal((await call("/market_list", { token: A.token })).mine.length, 0);
const hist = (await call("/market_list", { token: B.token })).sold;
assert.equal(hist.length, 1); assert.equal(hist[0].seller, "Penjual"); assert.equal(hist[0].buyer, "Pembeli"); assert.equal(hist[0].price, 2);
console.log("ok - riwayat penjualan kartu:", JSON.stringify(hist[0]));
console.log("ok - tarik kartu sendiri: kartu kembali ke tas, daftar kosong");
console.log("tes pasar kartu lulus");
