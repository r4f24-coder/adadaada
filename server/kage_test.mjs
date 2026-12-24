// Tes jual Kage hasil drop dan sinkron berulang: node --experimental-sqlite server/kage_test.mjs (Node 22+)
import { DatabaseSync } from "node:sqlite";
import worker from "./worker.mjs";
const db = new DatabaseSync(":memory:");
const env = { DB: { exec: async (q) => { db.exec(q); }, prepare: (q) => { let args = []; const st = db.prepare(q); const o = { bind: (...a) => { args = a; return o; }, first: async () => st.get(...args) ?? null, run: async () => { const r = st.run(...args); return { meta: { changes: Number(r.changes) } }; } }; return o; } } };
const call = async (path, body) => { const r = await worker.fetch(new Request("https://x" + path, { method: "POST", body: JSON.stringify(body) }), env); return { s: r.status, ...(await r.json()) }; };
const reg = await call("/register", { nick: "Kage1", pass: "rahasia1" });
const age = (s) => db.exec(`UPDATE accounts SET updated = updated - ${s}`);
age(20);
const r1 = await call("/sync", { token: reg.token, profile: { ...reg.profile, shadow: 908519901 } });
console.log("A. dapat 1 Kage lalu jual dalam satu jendela sinkron (+908jt shadow, kage tetap 0):", r1.ok ? "DITERIMA" : "DITOLAK: " + r1.reason);
age(20);
const base = reg.profile;
const r2 = await call("/sync", { token: reg.token, profile: { ...base, kage: 1 } });
age(20);
const r3 = await call("/sync", { token: reg.token, profile: { ...base, kage: 0, shadow: 908519901 } });
console.log("B. Kage tersinkron dulu (0->1), lalu dijual:", r2.ok ? "sync kage diterima" : "ditolak " + r2.reason, "|", r3.ok ? "jual DITERIMA" : "jual DITOLAK: " + r3.reason);

// --- uji penyalahgunaan: sinkron berulang cepat, tiap kali minta kelonggaran
const reg2 = await call("/register", { nick: "Spam1", pass: "rahasia1" });
let cur = reg2.profile, okn = 0;
for (let i = 0; i < 10; i++) {
  db.exec("UPDATE accounts SET updated = updated - 1 WHERE nick='spam1'");
  const next = { ...cur, kage: cur.kage + 3, shadow: cur.shadow + 150000 };
  const r = await call("/sync", { token: reg2.token, profile: next });
  if (r.ok) { okn++; cur = next; }
}
console.log(`C. 10 sinkron beruntun (tiap 1 detik) masing-masing +3 Kage +150.000 shadow: diterima ${okn}/10 -> Kage ${cur.kage}, shadow ${cur.shadow}`);
