# Tatsumaki (karakter pemain)

Sprite dari pengguna (atlas `LongJuan_*.plist/png`, dipakai apa adanya). `tatsumaki.json` dibuat oleh `python3 tools/make_tatsumaki_json.py` (ubah skrip itu, jangan json-nya). Semua frame memakai kanvas bawaan; titik pijak = tengah-bawah kanvas, jadi tidak ada `frame_anchors`. Skala 3,4 (sprite asli sekitar 50 px).

Banner gacha: LIMITED TATSUMAKI (1 JouninCoin, 0,2%, jaminan 80, sama seperti limited lain). Statistik: HP 410, kecepatan 235, serangan dasar 20.

Jurus (kode di `tatsumaki.gd`, angka di `stats`):
- Serangan biasa: Stage1, Stage2, Stage4 (penutup mendorong).
- S1 sinar psikis: ring hijau di tangan, sinar pengejar (`homing_projectile.gd`), damage 60.
- S2 serbuan kombo: melesat ke musuh terdekat (jarak 750), tiga pukulan 14, penutup 40 yang menjatuhkan; korban terkena pusaran angin (Fx_Kong_Zhong_3a) dan badannya berputar (`vortex.gd`).
- S3 bola hijau (Dragon_Juan_Hu_Dun) muncul otomatis di badan musuh terdekat (dan yang dekat dengannya), musuh terangkat dan berputar (`vortex.gd`), lalu tiga ledakan LongJuan_Fx_Hit (damage 0,6 x `skill3_damage`) dan ledakan besar penutup (`skill3_damage`, menjatuhkan). Jangkauan `skill3_range` 500.
- ULT meteor api: jatuh di posisi musuh (`ult_fx.gd`), ledakan AOE radius 380, damage 160.

Frame yang belum dipakai: Intro, Scroll_Summon, Substitute, Idle_Fly dan Stage*_Fly (salinan alias), Dragon_Juan_Hu_Dun_Guan/Kai/Zha (varian bola), Fx_SubSkill_*, SubSkill_Yi/Er, Fx_Combo_Background (persegi buram penuh, tidak cocok sebagai efek), Skill1_Stage2_010-014 (percikan putih), Skill1_Hit_2.
- Serangan dasar: lingkaran angin Fx_SubSkill_Yan (14 frame) sekitar 290 px di depan tiap pukulan, lebih besar di pukulan ke-3 (`on_attack_hit`); lingkaran juga melukai musuh di dalamnya (10, x1,6 dan menjatuhkan di pukulan ke-3, stat `wind_damage`).
