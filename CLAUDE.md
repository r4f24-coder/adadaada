# Shadow Brawl (Godot 4.2, game Android)

Panduan untuk sesi Claude berikutnya. Baca ini dulu, lalu `modes/tower/README.md` (dokumentasi fitur mode survival, selalu diperbarui).

## Cara kerja dengan pemilik repo
- Pengguna berbahasa Indonesia (zona waktu Asia/Jakarta). Balas dalam bahasa Indonesia, ringkas, kebanyakan prosa.
- Godot tidak terpasang, tetapi bisa diunduh dari GitHub Releases godotengine/godot (4.3-stable + export templates) untuk cek parse dan build web, lalu diuji di `google-chrome` headless. APK memakai 4.2.2; katakan terus terang apa yang sudah dan belum diuji.
- Versi browser: `tools/web_build.sh` + `.github/workflows/build-web.yml` (GitHub Pages, Godot 4.3). Server memberi izin CORS hanya untuk `WEB_ORIGINS` di `worker.mjs`.
- Pengguna menguji lewat build GitHub Actions dan pembaruan OTA. Setiap balasan perubahan diakhiri: tekan **CEK UPDATE**, lalu tutup dan buka lagi game-nya.
- Push langsung ke `main` (tanpa zip/unduh/unggah): `git pull -q --rebase origin main` lalu `git push -q origin HEAD:main`.
- Judul game tetap "Shadow Brawl". Jangan menggambar karakter yang sudah dikenal; gambar/sprite dari pengguna dipakai lewat pemuat generik.
- Gambar kiriman pengguna selalu diperiksa dulu sebelum dipakai (pernah salah sprite).

## Aturan commit
Setiap pesan commit diakhiri dua baris ini:

    Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>
    Claude-Session: https://claude.ai/code/session_01YJQgykHaXGd7fb58HaT8rA

Deskripsi pull request diakhiri `🤖 Generated with [Claude Code](https://claude.com/claude-code)` dan URL sesi yang sama.

## Aturan GDScript (sering jadi sumber bug)
- Indentasi HANYA tab. Cek: `grep -rnP "^ +\S" scripts modes characters --include=*.gd` (kosong = lulus).
- `:=` gagal untuk nilai Variant; pakai tipe eksplisit. `"nama" in obj` hanya cek properti (pakai `has_method` untuk metode).
- Error parse di satu skrip bisa membuat layar kosong atau menu tidak bisa diklik tanpa pesan. Skrip menu dimuat dengan `load()` saat dibuka (bukan `preload`) agar galat satu menu tidak merusak mode survival.
- JANGAN mengganti teks massal dengan pola pendek seperti `e.position` (pernah merusak `frame.position` jadi `frammb.position`). Periksa hasil penggantian dengan grep.
- Subkelas yang `extends moveset.gd` mewarisi konstanta `ArenaUtil`; jangan mendeklarasikannya lagi.
- Godot tidak bisa memutar GIF/MP4: ubah jadi strip frame PNG/JPG (lihat `scripts/anim_icon.gd`). Tekstur maks sekitar 16384 px.
- Bash tidak punya jaringan untuk instal paket; PIL, numpy, ffmpeg tersedia.

## Arsitektur singkat
- `scripts/game.gd`: data bersama (profil, koin, trade, potion, level ninja, bintang/fragmen, gacha `BANNERS`, penjaga `guards`/`guards2`, upgrade tower per peta).
- `modes/tower/tower_mode.gd`: logika survival. Dua medan (peta 1 dan 2) berupa node `arena_root.gd`; pencarian musuh lewat `scripts/arena_util.gd`.
- 1 vs 1: efek di `scripts/juice.gd` (hitstop, kamera, impact frame, kombo); aturan kombo di `fighter.gd` hanya aktif bila `pro = true` (diset `versus.gd`), survival tidak terpengaruh.
- Menu: `tower_menu.gd`, `profile_menu.gd`, `gacha_menu.gd`, `upgrade_panel.gd` (shop/border); dibuka lewat `tower_mode.open_menu(mode)`.
- Karakter: `characters/<id>/<id>.json` + `<id>.gd` (plug-in). OTA: `boot.gd` memuat `user://update.pck` dari cabang `updates`.
- Data simpanan per nickname di `user://players/<nama>/save.json`; kode ekspor `SB1-...`.

## Keputusan desain pengguna (jangan dibalik tanpa diminta)
- Satu ninja hanya boleh di satu slot penjaga di peta mana pun. Slot 1 peta 1 = karakter yang dikendalikan (otomatis Naruto bila kosong).
- Level akun (maks 150) terpisah dari level ninja (maks 150, dibeli dengan ShadowCoin); level akun tidak menambah kekuatan.
- Bos Deidara: HP dan ATK TETAP (tidak naik mengikuti level). Peta 2 terbuka di `Game.MAP2_LEVEL`.
- Drop koin: lihat `DROP_MONSTER` / `DROP_BOSS` di `tower_mode.gd`. Rate gacha di `Game.BANNERS`.
- Tas (`bag_menu.gd`, tombol TAS di menu profil) menyimpan fragmen dan kartu; kartu bisa dihapus (bukan yang sedang dipakai).
- Kartu equip: 2 slot per ninja (kartu berbentuk tegak), satu kartu hanya di satu ninja, drop dari monster/bos, 2 kelangkaan: Biasa biru 1 stat dan Legenda emas 3 stat (Epik DIHAPUS; kartu Epik lama otomatis jadi Biasa; indeks r=1 tidak dipakai). Info "dapat kartu" hanya muncul untuk Legenda. Bos selalu menjatuhkan 5-10 JouninCoin (detail di README tower). Crit dasar 5% x1,5 hanya untuk pahlawan/penjaga.
- Tidak ada layar game over: pahlawan bangkit setelah 8 detik, tower hancur dibangun ulang setelah 15 detik.
- Madara: karakter pemain (banner LIMITED MADARA, `characters/madara/`, dibuat lewat `tools/make_madara_json.py`) sekaligus bos acak. Bos survival acak Deidara atau Madara (`BOSS_TYPES`), dua bos bersamaan peluang 4% (`BOSS_DUO_CHANCE`); drop sama untuk semua bos. HP bos: Deidara 1500, Madara 2400, tetap.
- Tatsumaki: karakter pemain (banner LIMITED TATSUMAKI, `characters/tatsumaki/`, atlas `LongJuan_*`, dibuat lewat `tools/make_tatsumaki_json.py`; alat bantu lihat atlas: `tools/atlas_sheet.py`, `tools/atlas_groups.py`). Bukan bos.
- Peta 2 sedang dimatikan (`Game.MAP2_ENABLED := false`) karena berat di HP; jangan dinyalakan tanpa diminta.

- Tab TRADE: KageCoin (harga BTC/IDR, beli dan jual), JouninCoin (harga ETH/IDR, HANYA bisa dibeli), dan KARTU (pasar kartu Legenda antar pemain, harga KageCoin minimal 1, tanpa pajak, hanya online). Harga, grafik, riwayat semua pemain, dan semua transaksi diproses server (`/market`, `/trade`, `/market_*`); sumber harga server: Coinbase, Indodax, CoinGecko. Detail di `modes/tower/README.md` dan `server/README.md`.

## Keamanan update (OTA)
- `update.pck` ditandatangani RSA-SHA256 atas teks `<build>:<sha256>`. Kunci PUBLIK ada di `boot.gd` (`UPDATE_PUBLIC_KEY`); kunci PRIVAT hanya di rahasia GitHub Actions `UPDATE_SIGN_KEY`. JANGAN pernah menaruh kunci privat di repo atau di berkas proyek.
- `boot.gd` menolak paket tanpa tanda tangan sah (unduhan baru maupun paket tersimpan). Perubahan `boot.gd` hanya berlaku lewat APK baru, bukan OTA.
- Bila kunci diganti, semua pemain harus memasang APK baru.
- Batas GitHub 100 MB per berkas: workflow memecah `update.pck` jadi potongan 40 MB (`update.pck.part00`, ...; `parts` di `build_info_remote.json`) yang disambung `boot.gd`. Berkas utuh `update.pck` hanya ikut terbit selama < 95 MB, khusus untuk APK lama (tanpa dukungan potongan). Setelah melewati 95 MB, pemain APK lama tidak bisa lagi memperbarui sampai memasang APK baru. (Unduhan GitHub Releases pernah gagal 404 di Godot, jadi tidak dipakai.)
- APK ditandatangani keystore rilis dari rahasia `ANDROID_KEYSTORE_B64` + `ANDROID_KEYSTORE_PASSWORD` (alias `shadowbrawl`). Tanpa rahasia itu workflow jatuh ke sertifikat debug. JANGAN ganti keystore: pemain harus pasang ulang (data lokal hilang).
- Data simpanan ditandatangani HMAC (`Game._hmac`, kunci dari rahasia `SAVE_KEY` yang ditulis ke `save_key.json` saat build, tidak ada di repo). Hanya penghalang edit file save, bukan keamanan mutlak. JANGAN ganti `SAVE_KEY` (save dan kode SB2 lama jadi tidak sah). Cadangan otomatis `save.json.bak`. Kode save baru berawalan `SB2-`; `SB1-` lama tetap bisa dipulihkan.

## Server akun (AKTIF sejak build setelah 196)
- `server/worker.mjs` (Cloudflare Worker + D1) menyimpan data resmi, memvalidasi sinkron, dan mengundi gacha; tes `node server/test.mjs`. Klien: `scripts/server_api.gd`, `Game.SERVER_URL` (KOSONG = mode offline lama; isi hanya setelah server terpasang dan dites). Saat aktif: masuk dengan password, kode save lokal mati, game wajib online.
- Aturan `CFG` dan `BANNERS` di `worker.mjs` harus disamakan dengan `scripts/game.gd` bila angka berubah.
- Worker terpasang lewat `.github/workflows/deploy-server.yml` (Actions > Deploy server). Alamat: `https://shadowbrawl.sb-56674d396f.workers.dev` (sudah diisi di `Game.SERVER_URL`; belum diuji di game). Rahasia GitHub: `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID`, opsional `MIGRATE_KEY`. Untuk mematikan server kembali ke mode offline, kosongkan `SERVER_URL`.
