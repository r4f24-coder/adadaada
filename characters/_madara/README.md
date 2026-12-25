# Madara (bos, belum dipasang di survival)

Folder berawalan `_` tidak tampil di menu karakter. Madara bisa dipratinjau di mode **Latihan** (pilih "MADARA (BOS)" di baris KARAKTER).

- `Madara.plist/png`: animasi badan. `MadaraSkl.plist/png`: Skill06 (frame berputar/rotated). `Madara_Skill.plist/png`: efek jurus.
- `madara.json` dibuat oleh `python3 tools/make_madara_json.py` (titik pijak kaki per frame dihitung dari piksel). Ubah skrip itu, bukan JSON, lalu jalankan ulang.
- Koreksi `Madara_Skill.plist`: `sourceSize` frame `Madara_Skill05_*` (13 frame) dibetulkan ke {1000,600} dan `muketon_*` (10 frame) ke {350,120}; nilai aslinya tidak cocok dengan `offset`/`sourceColorRect`.
- Jurus: S1 Katon (api), S2 penyedot lalu meteor jatuh (musuh ditarik ke titik jatuh), S3 Mokuton (kayu, mengikat musuh), ULT mode Susanoo 120 detik (Susanoo besar di belakang badan (skala `susanoo_scale`), damage x1,4, tiap serangan biasa + gelombang api biru; ULT terkunci selama aktif). Angka di `stats`.
- Belum ada di spawn bos survival (tetap Deidara). Frame `mBuff_Effect_*` dan `mu_01` tidak dipakai.
