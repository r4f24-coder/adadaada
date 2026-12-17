# Shadow Brawl

Game fighting 2D orisinal untuk Android, dibuat dengan Godot 4.2.
Semua visual digambar lewat kode, jadi tidak butuh aset gambar.

## Mode
- **1 vs 1**: gaya MUGEN, ronde terbaik dari 3, timer 60 detik, lawan CPU
  (3 tingkat kesulitan).
- **Survival**: lawan musuh per wave, bos tiap 5 wave.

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
`skins/README.md` dan contoh konfigurasi di `skins/example_skin.json`.
