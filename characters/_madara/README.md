# Madara (bos, belum dipasang di survival)

Folder berawalan `_` tidak tampil di menu karakter. Madara bisa dipratinjau di mode **Latihan** (pilih "MADARA (BOS)" di baris KARAKTER).

- `Madara.plist/png`: animasi badan. `MadaraSkl.plist/png`: Skill06 (frame berputar/rotated). `Madara_Skill.plist/png`: efek jurus.
- `madara.json` dibuat oleh `python3 tools/make_madara_json.py` (titik pijak kaki per frame dihitung dari piksel). Ubah skrip itu, bukan JSON, lalu jalankan ulang.
- Koreksi `Madara_Skill.plist`: `sourceSize` frame `Madara_Skill05_*` (13 frame) dibetulkan ke {1000,600} dan `muketon_*` (10 frame) ke {350,120}; nilai aslinya tidak cocok dengan `offset`/`sourceColorRect`.
- Jurus: S1 Katon, S2 melesat menendang musuh terdekat lalu Mokuton (kayu, mengikat 2 detik), S3 penyedot + meteor, ULT mode Susanoo (lihat madara.gd).
- Belum ada di spawn bos survival (tetap Deidara). Frame `mBuff_Effect_*` dan `mu_01` tidak dipakai.
