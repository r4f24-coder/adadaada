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
