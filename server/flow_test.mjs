// Tes alur HTTP Worker dengan SQLite tiruan D1: node --experimental-sqlite server/flow_test.mjs (butuh Node 22+)
import { DatabaseSync } from "node:sqlite";
import worker from "./worker.mjs";
const db = new DatabaseSync(":memory:");
const env = { DB: {
  exec: async (q) => { db.exec(q); },
  prepare: (q) => { let args = []; const st = db.prepare(q); const o = {
    bind: (...a) => { args = a; return o; },
    first: async () => { const v = st.get(...args) ?? null; if (q.includes("WHERE token") && globalThis.__barrier) await globalThis.__barrier(); return v; },
    run: async () => { const r = st.run(...args); return { meta: { changes: Number(r.changes) } }; } }; return o; } } };
const call = async (path, body) => { const r = await worker.fetch(new Request("https://x" + path, { method: "POST", body: JSON.stringify(body) }), env); return { s: r.status, ...(await r.json()) }; };
let fail = 0; const t = (n, c) => { console.log((c ? "ok - " : "GAGAL - ") + n); if (!c) fail++; };

const reg = await call("/register", { nick: "Tester", pass: "rahasia1" });
t("daftar ok", reg.ok && reg.token);
const prof = reg.profile;
// balapan: dua sync paralel dengan token sama; keduanya dipaksa membaca dulu sebelum ada yang menyimpan
let waiting = 0, release; const gate = new Promise((r) => (release = r));
globalThis.__barrier = async () => { waiting++; if (waiting >= 2) release(); await gate; };
const rs = await Promise.all([call("/sync", { token: reg.token, profile: prof }), call("/sync", { token: reg.token, profile: prof })]);
globalThis.__barrier = null;
const okc = rs.filter((r) => r.ok).length, retry = rs.filter((r) => r.reason === "coba lagi").length;
console.log(JSON.stringify(rs.map((r) => r.ok ? "ok" : r.reason)));
t("paralel: tepat satu lolos, satu disuruh coba lagi", okc === 1 && retry === 1);
// sync berurutan harus tetap berhasil
const seq = await call("/sync", { token: reg.token, profile: prof });
t("sync berurutan berhasil", seq.ok);
// salah password berulang -> kunci
let last;
for (let i = 0; i < 5; i++) last = await call("/login", { nick: "Tester", pass: "salah" + i });
t("5x salah masih 401", last.s === 401);
const locked = await call("/login", { nick: "Tester", pass: "rahasia1" });
t("setelah 5x salah akun terkunci (429) walau password benar", locked.s === 429);
db.exec("UPDATE accounts SET lock_until = 0");
const good = await call("/login", { nick: "Tester", pass: "rahasia1" });
t("login benar setelah kunci habis berhasil", good.ok);
t("hitungan salah direset", db.prepare("SELECT bad FROM accounts").get().bad === 0);
// kedaluwarsa token
db.exec("UPDATE accounts SET token_exp = 1");
const exp = await call("/sync", { token: good.token, profile: prof });
t("token kedaluwarsa ditolak", exp.relogin === true);
console.log(fail ? fail + " GAGAL" : "semua lulus");
process.exit(fail ? 1 : 0);
