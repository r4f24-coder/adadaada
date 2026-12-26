# Server akun dan validasi ekonomi (Cloudflare Worker + D1)

Satu berkas `worker.mjs`, tanpa dependensi, gratis di paket gratis Cloudflare untuk skala game ini.
Tes logika: `node server/test.mjs` (20 tes: validasi koin/XP/kartu/level, gacha, peluang).

## Yang dilakukan server
- Akun: nickname + password (PBKDF2). Data pemain resmi disimpan di D1.
- Sinkron tiap 20 dtk: server menolak lonjakan tidak wajar (ShadowCoin, XP, kartu palsu/banyak, level tanpa bayar, fragmen tanpa gacha, dst) dan mengembalikan data ke versi server.
- Gacha diundi di server (karakter, fragmen, jaminan). `owned` dan `pity` hanya diubah server.
- Game wajib online setelah `Game.SERVER_URL` diisi.

## Batasan jujur
Server tidak melihat pertarungan, jadi tidak bisa membuktikan koin dari kill itu asli. Ia hanya membatasi laju (angka di `CFG` dalam `worker.mjs`). Pelaku yang sabar dan pelan-pelan masih bisa menggelembungkan data sedikit demi sedikit. Konfigurasi harga KageCoin (`KAGE_PRICE_MIN/MAX`) harus disesuaikan bila harga BTC berubah jauh; begitu juga `JOUNIN_PRICE_MIN/MAX` untuk harga ETH. Angka banner gacha di `BANNERS` harus sama dengan `Game.BANNERS`.

## Pasang (lewat dashboard, tanpa alat apa pun)
1. Daftar gratis di https://dash.cloudflare.com
2. **Storage & databases → D1 SQL database → Create database**, nama `shadowbrawl`.
3. **Compute (Workers) → Create application → Workers → Hello World**, nama `shadowbrawl`, **Deploy**, lalu **Edit code**: hapus isi bawaan, tempel seluruh isi `server/worker.mjs`, **Deploy**.
4. Worker itu → **Settings → Bindings → Add → D1 database**: *Variable name* `DB`, pilih `shadowbrawl`, simpan/deploy. (Tabel dibuat otomatis saat permintaan pertama.)
5. (Opsional, untuk migrasi data pemilik) **Settings → Variables and secrets → Add**: tipe *Secret*, nama `MIGRATE_KEY`, isi bebas rahasia. Isi yang sama dimasukkan sekali di kolom "kode migrasi" saat DAFTAR agar data lokal lama ikut dipindah.
6. Alamat Worker (mis. `https://shadowbrawl.NAMA.workers.dev`): `Game.SERVER_URL` diisi alamat ini lalu build.
7. Cek: buka alamat di browser, harus muncul `{"ok":false,"reason":"pakai POST"}`.

## Batas paket gratis
D1 100.000 tulis/hari dan Worker 100.000 permintaan/hari. Satu pemain aktif memakai ~180 tulis/jam (sinkron tiap 20 dtk). Bila muncul galat "CPU time exceeded" saat login, turunkan `PBKDF2_ITER` di `CFG`.

## Pasang otomatis lewat GitHub Actions (disarankan)
Workflow `.github/workflows/deploy-server.yml` membuat database D1 `shadowbrawl`, mengikatnya sebagai `DB`, dan men-deploy Worker. Rahasia repo yang dibutuhkan: `CLOUDFLARE_API_TOKEN` (izin Workers Scripts: Edit dan D1: Edit) dan `CLOUDFLARE_ACCOUNT_ID`; opsional `MIGRATE_KEY`. Jalankan lewat tab Actions: Deploy server: Run workflow. Alamat Worker tercetak di log langkah deploy.

## Perlindungan tambahan
- Penyimpanan memakai kunci optimistik (kolom `ver`): permintaan `/sync` atau `/gacha` yang berjalan paralel dengan token sama hanya satu yang lolos, sisanya dibalas "coba lagi".
- Login: 5 kali salah password mengunci akun sementara (30 detik, berlipat sampai 15 menit). Perlu diingat orang lain bisa mengunci akun yang bukan miliknya; Rate Limiting Rules Cloudflare di depan Worker menambah lapisan.
- Sesi (token) berlaku 30 hari. `MIGRATE_KEY` dibandingkan dengan waktu-tetap.
- Tes alur: `node --experimental-sqlite server/flow_test.mjs`.
- Belum ditutup: kartu rekaan dengan stat wajar masih bisa masuk pelan-pelan (dibatasi `CARD_RATE`/`CARD_SLACK`); menutupnya butuh endpoint drop di server.
- Cadangan (`*_SLACK`) kini berupa jatah yang terisi pelan (`BANK_REFILL_SEC`, disimpan server di `profile.bank`), bukan hadiah tiap sinkron: sebelumnya sinkron berulang cepat bisa mengambil cadangan berkali-kali.
- Kage yang jatuh lalu langsung dijual sebelum sinkron berikutnya diterima (jumlah Kage tidak berubah tapi ShadowCoin naik sebesar harga Kage). Syaratnya: lonjakan minimal `KAGE_PRICE_MIN`, tidak lebih dari `KAGE_PRICE_MAX` per Kage, dan jumlahnya dalam jatah drop Kage (`KAGE_DROP_SLACK` 2, isi ulang 2 per jam). Konsekuensinya: pemalsu bisa mengklaim penjualan Kage palsu sebanyak jatah itu; tidak bisa dibedakan dari penjualan asli tanpa bukti drop dari server.
- JouninCoin juga bisa dibeli/dijual (harga ETH rupiah): kenaikan Jounin di luar jatah drop dihitung dibeli (ShadowCoin keluar minimal `JOUNIN_PRICE_MIN` per koin), penurunan dihitung dijual (maksimal `JOUNIN_PRICE_MAX` per koin). JouninCoin tidak bisa dijual (hanya dibeli). Sesuaikan batas harga bila ETH keluar dari rentang Rp15 juta sampai Rp100 juta.
- Tes: `node --experimental-sqlite server/kage_test.mjs`.


## Trade, harga, dan riwayat (`/market`, `/trade`)
- Tabel `prices` (harga per koin, dicatat cron `*/5 * * * *` di `wrangler.toml` bentukan workflow dan saat ada yang membuka tab TRADE) dan `trades` (riwayat semua pemain, disimpan 30 hari). `prices` disimpan 3 hari.
- `/trade` memvalidasi data klien seperti `/sync`, lalu beli/jual 1 koin di harga server (Kage = BTC/IDR, Jounin = ETH/IDR). Sumber harga server berurutan: Coinbase (spot dan exchange-rates, IDR), Indodax, CoinGecko (Indodax sering 403 dan CoinGecko 429 dari Cloudflare). Trade HANYA memakai harga server; harga dari klien (`hint`) hanya untuk tampilan di `/market` bila server gagal, dalam `*_PRICE_MIN/MAX`.
- Jalur lama (klien mengubah jumlah koin lalu sinkron) masih diterima dengan batas harga di atas supaya klien lama tidak rusak; trade lewat `/trade` tercatat di riwayat, jalur lama tidak.
- Tes: `node --experimental-sqlite server/market_test.mjs`.

## Pasar kartu Legenda (`/market_*`)
- Tabel `market` (status new/open/sold/cancelled; kartu disimpan sebagai JSON). Hanya kartu Legenda sah dan tidak sedang dipakai (`sellCheck`), harga bulat `MARKET_PRICE_MIN`..`MARKET_PRICE_MAX` KageCoin, maksimal `MARKET_MAX_LISTINGS` per penjual.
- Beli: listing dipesan atomik (`UPDATE ... WHERE status='open'`), KageCoin pembeli berkurang dan kartunya masuk dengan id baru; bila penyimpanan kalah balapan, pesanan dikembalikan. Hasil jual masuk ke kolom `accounts.credit` penjual dan ditambahkan ke profilnya pada permintaan `/sync`, `/gacha`, `/trade` atau `/market_*` berikutnya (dikembalikan di field `credit`).
- Celah kecil yang diketahui: bila balasan yang membawa `credit` hilang di jaringan setelah server menyimpan, KageCoin itu bisa tidak tampil di klien (server tetap menyimpannya; sinkron berikutnya dengan jumlah lebih kecil menimpanya). Jarang terjadi.
- Tes: `node --experimental-sqlite server/cards_test.mjs`.
