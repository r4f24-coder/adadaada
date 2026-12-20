# Mode Lindungi Tower

- `tower_mode.tscn` / `tower_mode.gd`: loop game (wave, musuh, game over)
- `tower.gd`: tower ber-HP
- `images/map.png`: latar peta
- `images/tower.png`: gambar tower

Taruh gambar baru mode ini di `images/`.

## Musuh, bos, koin
- `monsters/monster_1..6/`: monster kecil (atlas .plist + .png + .json). Tiap musuh memilih salah satu secara acak.
- Bos: Deidara (folder `characters/_deidara/`, disembunyikan dari menu pilih karakter). Muncul di waktu acak.
- `coin_drop.gd`: koin yang jatuh. Jumlah koin tersimpan di HP (`user://wallet.json`).
- Peluang drop ada di konstanta `DROP_MONSTER` dan `DROP_BOSS` di `tower_mode.gd`.

## Mode MMO (tanpa wave)
- `nickname.tscn`: layar nickname sebelum masuk. Data tiap nickname ada di `user://players/<nickname>.json` (koin, kill).
- Musuh muncul terus di lapangan (maks. 7 monster). Tombol II / Esc = menu jeda (Lanjut, Simpan & Keluar).
- Auto-save tiap 10 detik, tiap ambil koin, saat jeda, saat gugur, dan saat aplikasi ditutup.
