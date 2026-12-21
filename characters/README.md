# Karakter

Satu folder = satu karakter. Semua yang dimiliki karakter itu (jurus, stats, skin) ada di foldernya.

```
characters/
  hiruzen/
    hiruzen.json    data, stats, dan konfigurasi skin
    hiruzen.gd      kode jurus (S1, S2, ultimate)
    Hiruzen.plist   atlas sprite (taruh sendiri)
    Hiruzen.png
  _template/        contoh untuk disalin (diawali "_" = tidak dimuat)
```

Aturan nama: `characters/<id>/<id>.json` dan `characters/<id>/<id>.gd`. Nama file harus sama dengan
nama folder. Menu otomatis membuat satu kartu per folder; tidak ada yang perlu didaftarkan di kode.

## Menambah karakter baru (cara cepat)
Semua karakter permanen di `characters/<id>/` (satu folder per karakter). Cukup:
`python3 tools/add_char.py <id> Atlas.plist Atlas.png [Skill.plist Skill.png] --name NAMA`
Skrip menyalin atlas, memastikan gambar cocok dengan plist, mendeteksi animasi, lalu menulis `<id>.json`
dan kerangka `<id>.gd`. Setelah itu tinggal menulis jurus di `<id>.gd` dan push.

## Menambah karakter baru (manual)
1. Salin `characters/_template/` menjadi `characters/<id>/`.
2. Ganti nama `template.json` jadi `<id>.json` dan `template.gd` jadi `<id>.gd`.
3. Taruh `.plist` dan `.png` di folder itu, lalu perbaiki path `plist` dan prefix animasi di JSON.
4. Tulis jurusnya di `<id>.gd`.
5. Push ke GitHub. Di 1 vs 1, lawan dipilih acak dari karakter lain.

## JSON
- `name`, `desc`, `color`, `accent`: tampilan kartu menu dan warna bawaan.
- `sheets`: daftar atlas `{ "plist": "res://characters/<id>/X.plist" }`.
- `scale`, `anchor` ([0.5, 1.0] = tengah-bawah), `offset`, `faces_right`,
  `rotate_back` ("ccw" atau "cw"; ganti jika sprite terlihat miring).
- `animations`: nama -> `{ "prefix": "...", "fps": 8, "loop": true }` atau `{ "frames": [...] }`.
  Nama yang dipakai game: `idle walk attack1 attack2 attack3 skill1 skill2 skill3 ultimate grabbed hurt down dead`.
  Yang tidak ada diganti animasi pengganti (mis. `grabbed` memakai `hurt`).
- `stats`: `hp`, `speed`, `nattack_damage` (pukulan 1-2; pukulan 3 dua kali lipat), ditambah
  angka bebas yang dibaca skrip jurus lewat `f.stat("kunci", bawaan)`.

## Skrip jurus (`<id>.gd`)
Mulai dengan `extends "res://scripts/moveset.gd"`. Override hanya yang dibutuhkan;
jurus yang tidak di-override dianggap tidak ada. Daftar fungsi lengkap ada di `scripts/moveset.gd`:

- Jurus S1/S2/S3 (parameter `kind` 1-3): `skill_cost` (INF = tidak ada), `skill_cooldown`,
  `skill_duration`, `skill_ai_range` (Vector2 jarak min/maks untuk CPU), `skill_start`,
  `skill_update(kind, t, delta)` (kembalikan true bila selesai).
- Ultimate: `ult_cost`, `ult_duration`, `ult_ai_range`, `ult_start`, `ult_update(t, delta)`, `ult_end`.
- Korban cengkeram: `grab_hold_position`, `grab_drain`.

Di dalam skrip, `f` adalah petarung: `f.do_hit(damage, jarak, knockdown)`, `f.stat(...)`,
`f.facing`, `f.position`, `f.velocity`, `f.team`, `f.dmg_mult`, `f.get_parent()`.
Contoh lengkap: `hiruzen/hiruzen.gd` (tembakan energi, dash, cengkeram).
Contoh minimal: `_template/template.gd`.

## Catatan
- Selama memakai jurus (S1-S3) atau ultimate, petarung kebal dan tidak bisa dibatalkan.
- Petarung yang sedang memakai jurus/ultimate tidak bisa dicengkeram.
- Penahan cengkeraman bisa berupa petarung (ultimate) atau node lain (mis. `scripts/chaser.gd`).
  Penahan harus punya `grab_active()`, `grab_hold_position()`, `grab_drain_rate()`, `grab_facing()`.
- Efek jurus yang bisa dipakai ulang: `scripts/homing_projectile.gd` (pengejar), `scripts/pillar.gd`
  (pilar dari tanah), `scripts/chaser.gd` (makhluk pemanggil yang mencengkeram). Gambarnya diisi
  dari atlas oleh skrip jurus (lihat `characters/hiruzen/hiruzen.gd`).
- Keyboard: J serang, K/L/; = S1/S2/S3, I = ULT.

## Cut-in (pengganti GIF)
Godot tidak memutar .gif. Ubah GIF jadi urutan PNG dengan `python3 tools/gif_to_frames.py file.gif <folder>`
(butuh Pillow), taruh di folder karakter, lalu atur di `stats.cutins` pada JSON:
`{"dir": "res://characters/<id>/fx/ultimate/", "prefix": "f_", "fps": 12, "height": 720, "align": "center", "dim": 0}`.
Panggil dari skrip jurus dengan `f.play_cutin("nama")`. Hook `on_kill(victim)` dipanggil saat karakter
membunuh lawan dengan serangan apa pun (kombo, jurus, ultimate).

## Tim 3 karakter
- Menu: geser kartu (atau panah `<` `>`) untuk melihat karakter, tekan BAWA KE TIM untuk memasukkannya
  (maks. 3). Tekan slot tim untuk melepas. Karakter pertama di tim dimainkan lebih dulu.
- Lawan membawa tim acak sampai 3 karakter berbeda. Bila karakter yang ada kurang dari 3, tim memakai semuanya.
- Ronde (1 vs 1) baru berakhir bila seluruh anggota satu tim gugur. Saat karakter aktif gugur,
  anggota tim berikutnya otomatis masuk. Pemain juga bisa menukar manual lewat tombol GANTI
  (keyboard E/Tab, jeda 1,5 detik, hanya saat tidak memakai jurus). CPU menukar karakter yang HP-nya rendah.
- Tiap anggota menyimpan HP sendiri; energi dipakai bersama. Bila waktu habis, pemenang ditentukan
  dari sisa kesehatan seluruh tim. Ikon tim (kotak warna) tampil di bawah nama; bingkai putih = aktif, X = gugur.
- Lindungi Tower: pemain memakai tim yang sama, musuh tetap petarung tunggal.

## Contoh karakter kedua: Minato
`characters/minato/` memakai mesin yang sama dengan jurus berbeda: teleportasi (`f.teleport_to`),
pelempar (`f.do_hit_launch`, korban masih bisa dipukul), dan kunai pemburu (`scripts/homing_projectile.gd`
dengan `teleport_owner`). Taruh `Minato.plist`, `Minato.png`, `Minato_Skill.plist`, `Minato_Skill.png` di folder itu.

## Contoh karakter ketiga: Hashirama
`characters/hashirama/`: tusukan jarak jauh, cengkeram + banting (`try_grab`, `f.holding`), gerbang pengikat
(`scripts/root_summon.gd`, `musuh.root(detik)` = tidak bisa berjalan), dan pukulan maut. Taruh `Hashirama.plist`,
`Hashirama.png`, `Hashirama_Skill.plist`, `Hashirama_Skill.png` di folder itu.

## Skill AOE
Skill karakter kini mengenai semua musuh di sekitar sasaran. Helper: `f.enemies_around(x, lane_y, radius)` dan `f.do_hit_radius(damage, radius, knockdown, vx, vy)`. Radius diatur lewat stats (`skill1_aoe`, `skill2_aoe`, `skill3_aoe`, `ultimate_aoe`, ...).
