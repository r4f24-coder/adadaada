# Shadow Brawl

Game fighting 2D orisinal untuk Android, dibuat dengan Godot 4.2.
Semua visual digambar lewat kode, jadi tidak butuh aset gambar.

## Mode
- **1 vs 1**: gaya MUGEN, ronde terbaik dari 3, timer 60 detik, lawan CPU
  (3 tingkat kesulitan).
- **Lindungi Tower**: satu tower ber-HP di tengah arena. Musuh muncul terus-menerus dari kiri dan kanan (tanpa wave, nickname + auto-save) menuju tower; pemain bergerak bebas (analog 4 arah, naik/turun di lantai) dan harus menjaganya. Musuh berupa monster kecil; bos Deidara muncul di waktu acak. Musuh menjatuhkan shadowcoin, jounincoin, kagecoin. Semua file mode ini ada di folder `modes/tower/` (gambar di `modes/tower/images/`).

## Karakter
- HERO: karakter uji coba (satu-satunya karakter)

## Kontrol
- Keyboard: A/D atau panah = gerak, W/Spasi = lompat, J/Z = serang (kombo 3 hit),
  K/X = tembakan energi, L/C = dash strike, Esc = kembali ke menu
- Layar sentuh: tombol virtual muncul otomatis di HP. Tombol Back = kembali.

## Build APK lewat GitHub (tanpa Android Studio)
1. Push folder ini ke repositori GitHub (branch `main`).
2. Buka tab Actions, jalankan workflow "Build APK" (juga otomatis tiap push).
3. Unduh artifact `ShadowBrawl-apk` setelah selesai.

## Pakai sprite sendiri (atlas .plist + .png)
Game bisa memakai atlas format TexturePacker untuk karakter. Pakai hanya sprite
yang Anda buat sendiri atau yang Anda punya hak/lisensinya. Panduan ada di
`characters/README.md` dan folder contoh `characters/_template/`.

## Pembaruan tanpa pasang ulang APK
Setiap build, GitHub Actions menerbitkan `update.pck` ke cabang `updates` (dibaca lewat raw.githubusercontent.com). Saat game dibuka, `boot.gd` mengecek
`build_info_remote.json`; bila nomor build lebih baru, game mengunduh `update.pck` (dicek sha256), memuatnya, lalu masuk menu.
Bila paket baru membuat game gagal sampai menu, di pembukaan berikutnya paket itu dibuang otomatis (mode aman).
Perubahan tingkat aplikasi (izin, ikon, versi Godot) tetap butuh APK baru.
