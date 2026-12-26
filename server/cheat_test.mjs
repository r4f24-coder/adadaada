// Simulasi pemalsuan data ke Worker (DB tiruan): node --experimental-sqlite server/cheat_test.mjs (Node 22+)
import { DatabaseSync } from "node:sqlite";
import worker from "./worker.mjs";
const db = new DatabaseSync(":memory:");
const env = { DB: {
  exec: async (q) => { db.exec(q); },
  prepare: (q) => { let args = []; const st = db.prepare(q); const o = {
    bind: (...a) => { args = a; return o; },
    first: async () => st.get(...args) ?? null,
    run: async () => { const r = st.run(...args); return { meta: { changes: Number(r.changes) } }; } }; return o; } } };
const call = async (path, body) => { const r = await worker.fetch(new Request("https://x" + path, { method: "POST", body: JSON.stringify(body) }), env); return { s: r.status, ...(await r.json()) }; };
const show = (n, r) => console.log(n.padEnd(48), "->", r.ok ? "DITERIMA" : "DITOLAK (" + r.reason + ")", r.profile ? `| koin dikembalikan: shadow=${r.profile.shadow} kage=${r.profile.kage}` : "");

const reg = await call("/register", { nick: "Pemain", pass: "rahasia1" });
const base = reg.profile;
const tok = reg.token;
console.log("Koin awal:", base.shadow, "| ninja dimiliki:", base.owned.join(","));
const age = (sec) => db.exec(`UPDATE accounts SET updated = updated - ${sec}`);   // simulasi waktu berlalu

show("1. koin shadow diubah jadi 999999", await call("/sync", { token: tok, profile: { ...base, shadow: 999999 } }));
show("2. koin kage 999999", await call("/sync", { token: tok, profile: { ...base, kage: 999999 } }));
show("3. xp naik ke 1.000.000", await call("/sync", { token: tok, profile: { ...base, xp: 1000000 } }));
show("4. menambah ninja minato tanpa gacha", await call("/sync", { token: tok, profile: { ...base, owned: ["naruto", "minato"] } }));
show("5. level ninja naruto 150 tanpa bayar", await call("/sync", { token: tok, profile: { ...base, nlv: { naruto: 150 } } }));
show("6. fragmen 999999", await call("/sync", { token: tok, profile: { ...base, frags: { naruto: 999999 } } }));
show("7. gacha dengan koin palsu (999999)", await call("/gacha", { token: tok, profile: { ...base, shadow: 999999 }, banner: "standard", count: 10 }));
show("8. gacha tanpa koin cukup (asli 0)", await call("/gacha", { token: tok, profile: base, banner: "standard", count: 10 }));
age(3600);
show("9. koin naik wajar setelah 1 jam main (+200)", await call("/sync", { token: tok, profile: { ...base, shadow: 200 } }));
age(60);
show("10. +5.000.000 koin dalam 1 menit", await call("/sync", { token: tok, profile: { ...base, shadow: 5000200 } }));
console.log("strikes tercatat:", db.prepare("SELECT strikes FROM accounts").get().strikes);
console.log("--- cek nomor 4 ---");
const r2 = await call("/register", { nick: "Pemain2", pass: "rahasia1" });
const t2 = r2.token;
const a = await call("/sync", { token: t2, profile: { ...r2.profile, owned: ["naruto", "minato", "kage_palsu"] } });
console.log("sync owned palsu:", a.ok ? "diterima" : "ditolak", "| owned yang dikembalikan server:", JSON.stringify(a.owned));
console.log("owned tersimpan di database:", JSON.parse(db.prepare("SELECT profile FROM accounts WHERE nick='pemain2'").get().profile).owned.join(","));

console.log("--- kartu ---");
let fail = 0; const chk = (n, c) => { console.log((c ? "ok - " : "GAGAL - ") + n); if (!c) fail++; };
const r3 = await call("/register", { nick: "Kartu", pass: "rahasia1" });
const row3 = db.prepare("SELECT profile FROM accounts WHERE nick='kartu'").get();
const p3 = JSON.parse(row3.profile);
p3.cards = [{ id: 1, r: 0, s: ["hp"], v: [5], a: "" }, { id: 2, r: 1, s: ["atk", "hp"], v: [8, 10], a: "" }];
p3.cseq = 3;
db.prepare("UPDATE accounts SET profile = ?, updated = updated - 600 WHERE nick='kartu'").run(JSON.stringify(p3));
const st = JSON.parse(db.prepare("SELECT profile FROM accounts WHERE nick='kartu'").get().profile);
const mig = { ...st, cards: [{ id: 1, r: 0, s: ["hp"], v: [5], a: "" }, { id: 2, r: 0, s: ["atk"], v: [4], a: "" }] };
const a1 = await call("/sync", { token: r3.token, profile: mig });
chk("migrasi kartu Epik lama jadi Biasa diterima", a1.ok);
db.exec("UPDATE accounts SET updated = updated - 600 WHERE nick='kartu'");
const up = { ...mig, cards: [{ id: 1, r: 2, s: ["hp", "atk", "ch"], v: [100, 100, 100], a: "" }, mig.cards[1]] };
const a2 = await call("/sync", { token: r3.token, profile: up });
chk("menaikkan kartu Biasa lama jadi Legenda ditolak (" + a2.reason + ")", !a2.ok && a2.reason === "kartu diubah");
db.exec("UPDATE accounts SET updated = updated - 600 WHERE nick='kartu'");
const epic = { ...mig, cards: [...mig.cards, { id: 9, r: 1, s: ["atk", "hp"], v: [8, 10], a: "" }] };
const a3 = await call("/sync", { token: r3.token, profile: epic });
const c9 = JSON.parse(db.prepare("SELECT profile FROM accounts WHERE nick='kartu'").get().profile).cards.find((c) => c.id === 9);
chk("kartu Epik baru tidak pernah tersimpan sebagai Epik (jadi Biasa 1 stat)", !a3.ok || (c9 && c9.r === 0 && c9.s.length === 1));
db.exec("UPDATE accounts SET updated = updated - 600 WHERE nick='kartu'");
const okc = { ...mig, cards: [...mig.cards, { id: 10, r: 0, s: ["crit"], v: [2], a: "" }] };
const a4 = await call("/sync", { token: r3.token, profile: okc });
chk("kartu Biasa baru yang sah diterima", a4.ok);
console.log(fail ? fail + " GAGAL" : "tes kartu lulus");
