# Skin sprite (atlas TexturePacker)

Pakai hanya sprite yang Anda buat sendiri atau yang Anda punya hak/lisensinya.

## Cara pasang
1. Salin file `.plist` dan `.png` atlas ke folder `skins/`.
2. Salin `example_skin.json` jadi `skins/karakterku.json`, lalu sesuaikan.
3. Tidak ada yang perlu diisi di `game.gd`. Game otomatis memakai file `.json` pertama
   di folder `skins/` (selain `example_skin.json`). Jika gagal, alasannya tampil kuning
   di menu dan di dalam game.
4. Push ke GitHub. Workflow akan meng-import gambar dan menyertakan `.plist`/`.json` ke APK.

## Format JSON
- `sheets`: daftar atlas. Tiap item `{ "plist": "...", "png": "..." }`.
  `png` boleh dikosongkan, nama gambar diambil dari `textureFileName` di plist.
  Boleh lebih dari satu sheet (mis. sheet badan dan sheet jurus).
- `scale`: pembesaran sprite (pixel art biasanya 2.0).
- `anchor`: titik pijak di kanvas frame, pecahan lebar/tinggi. `[0.5, 1.0]` = tengah-bawah.
- `offset`: geser tambahan dalam piksel layar `[x, y]`.
- `faces_right`: `true` jika sprite aslinya menghadap kanan, `false` jika menghadap kiri.
- `rotate_back`: arah mengembalikan frame yang diputar di sheet. Default `"ccw"`.
  Jika sebagian sprite terlihat miring/terbalik, ganti `"cw"`.
- `animations`: nama animasi -> `{ "prefix": "...", "fps": 8, "loop": true }`
  atau `{ "frames": ["a.png", "b.png"] }` untuk daftar eksplisit.
  Frame dengan prefix yang sama diurutkan menurut nama (natural sort).

## Nama animasi yang dipakai game
`idle`, `walk`, `jump`, `attack1`, `attack2`, `attack3`, `skill1`, `skill2`, `hurt`, `down`.
Animasi serangan, jurus, dan terluka diputar pas selama durasi aksinya.
Yang tidak ada akan memakai pengganti (mis. `attack3` -> `attack2` -> `attack1`, atau `idle`).

## Penyetelan
- Sprite melayang/tenggelam: ubah `anchor` y atau `offset`.
- Kaki tidak sejajar antar animasi: kanvas frame berbeda ukuran, atur `anchor` per skin.
- Jika konfigurasi gagal dimuat, karakter kembali memakai gambar bawaan dan peringatan
  muncul di log Godot.

## Statistik karakter (blok "stats" di JSON)
```json
"stats": { "hp": 400, "speed": 220, "nattack_damage": 20, "skill1_damage": 80, "skill2_damage": 80 }
```
- `hp`: darah karakter. `speed`: kecepatan jalan.
- `nattack_damage`: damage serangan dasar. Pukulan 1 dan 2 memakai nilai ini, pukulan 3 dua kali lipat.
- `skill1_damage`: tembakan energi. `skill2_damage`: dash.
- Semua kunci boleh dihapus. Yang tidak ada memakai nilai bawaan game.
- Angka di sini memakai skala game ini. Rasio HP terhadap damage menentukan jumlah pukulan
  untuk mengalahkan lawan (400 HP dan 20 damage = sekitar 20 pukulan). Jika Anda menyalin
  angka dari game lain, mis. HP 5000 dan damage 60 (83 pukulan), pertandingan jadi sangat lama.

## Ultimate (cengkeram dan kuras HP)
Tombol: keyboard I atau V, di HP tombol "ULT". Butuh energi penuh (`ultimate_cost`).
Jalannya: animasi `ultimate` memanjangkan lengan. Pada frame akhir, musuh terdekat di depan
(dalam `ultimate_reach`) dicengkeram, terkunci (stun), terangkat, lalu HP-nya berkurang
`ultimate_drain` per detik sampai mati atau sampai `ultimate_hold` detik habis.
Jika penyerang terkena pukulan dari luar, cengkeraman terputus.

Kunci "stats" untuk ultimate (semua boleh dihapus, ada nilai bawaan):
- `ultimate_cost`: energi yang dipakai. `ultimate_windup`: lama animasi lengan memanjang (detik).
- `ultimate_reach`: jarak maksimum cengkeraman (piksel layar).
- `ultimate_hold_distance`: jarak musuh ditahan di depan karakter. `ultimate_lift`: tinggi angkat.
- `ultimate_drain`: HP musuh berkurang per detik. `ultimate_hold`: lama cengkeraman maksimum.

Animasi di JSON: `"ultimate"` (animasi penyerang, mis. 9 frame) dan `"grabbed"` (animasi korban;
jika tidak ada, memakai `hurt`). Frame terakhir `ultimate` ditahan selama cengkeraman.
