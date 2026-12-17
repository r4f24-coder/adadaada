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

## Menambah karakter baru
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
  Nama yang dipakai game: `idle walk jump attack1 attack2 attack3 skill1 skill2 ultimate grabbed hurt down dead`.
  Yang tidak ada diganti animasi pengganti (mis. `grabbed` memakai `hurt`).
- `stats`: `hp`, `speed`, `nattack_damage` (pukulan 1-2; pukulan 3 dua kali lipat), ditambah
  angka bebas yang dibaca skrip jurus lewat `f.stat("kunci", bawaan)`.

## Skrip jurus (`<id>.gd`)
Mulai dengan `extends "res://scripts/moveset.gd"`. Override hanya yang dibutuhkan;
jurus yang tidak di-override dianggap tidak ada. Daftar fungsi lengkap ada di `scripts/moveset.gd`:

- Jurus S1/S2 (parameter `kind` 1 atau 2): `skill_cost` (INF = tidak ada), `skill_cooldown`,
  `skill_duration`, `skill_ai_range` (Vector2 jarak min/maks untuk CPU), `skill_start`,
  `skill_update(kind, t, delta)` (kembalikan true bila selesai).
- Ultimate: `ult_cost`, `ult_duration`, `ult_ai_range`, `ult_start`, `ult_update(t, delta)`, `ult_end`.
- Korban cengkeram: `grab_hold_position`, `grab_drain`.

Di dalam skrip, `f` adalah petarung: `f.do_hit(damage, jarak, knockdown)`, `f.stat(...)`,
`f.facing`, `f.position`, `f.velocity`, `f.team`, `f.dmg_mult`, `f.get_parent()`.
Contoh lengkap: `hiruzen/hiruzen.gd` (tembakan energi, dash, cengkeram).
Contoh minimal: `_template/template.gd`.
