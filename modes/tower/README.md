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
- `nickname.tscn`: layar nickname sebelum masuk. Data tiap nickname ada di `user://players/<nickname>/save.json` (koin, kill, level/XP, karakter).
- Musuh muncul terus di lapangan (maks. 7 monster). Tombol II / Esc = menu jeda (Lanjut, Simpan & Keluar).
- Auto-save tiap 10 detik, tiap ambil koin, saat jeda, saat gugur, dan saat aplikasi ditutup.

## Level dan XP (survival)
- Survival hanya memakai satu karakter (`HERO_ID` di `nickname.gd`, sekarang naruto). Layar nickname menampilkan karakternya. Tidak ada ganti karakter dan tidak ada GIF cut-in.
- Level naik otomatis (lihat tabel). Monster kecil 5 XP (+ bonus level monster), bos 50 XP. Naik level: HP terisi penuh.
- Bos hanya muncul setelah level 10.
- Layar awal (`mode_select.tscn`): 1 vs 1 atau Survival.

## Area pemulihan tower
- Elips hijau di lantai sekitar tower. Pemain di dalamnya pulih 4% HP/detik, dan tower pulih 1,5% HP/detik.
- Mode AUTO: melawan musuh, mengambil koin, mundur ke area ini bila HP di bawah 35% (sampai di atas 85%), dan berjaga di sana bila tidak ada kerjaan.

## Prioritas AUTO (melindungi tower)
1. HP di bawah 35%: pulih di area tower. 2. Musuh yang menempel dihadapi dulu. 3. Musuh yang paling dekat ke tower (dalam 480 px) dikejar lebih dulu. 4. Koin hanya diambil di sekitar tower saat aman. 5. Selain itu berjaga di sisi tower tempat musuh datang.

## Tampilan (HUD)
- Kiri atas: bulatan ikon, bar HP (merah), chakra (biru muda), nama, lalu level + XP (hijau).
- Ikon pemain: taruh gambar di `images/avatar_<id karakter>.png` (mis. `avatar_hiruzen.png`) atau `images/avatar.png` untuk semua. Tanpa gambar: warna karakter + huruf awal.
- Aset dari GIF/PNG kiriman dibuat lewat `tools/make_profile_assets.py` (avatar strip 10 fps + gambar diam, banner 6x5 + thumb, fragmen). Sudah ada untuk naruto, minato, hiruzen, hashirama, madara, tatsumaki.
- Bintang ninja (maks 5): biaya fragmen 50/100/150/200/250 (`Game.STAR_COST`, total 750; samakan di `worker.mjs`). Bonus total: HP/ATK +10/25/45/70/100% (dikalikan di atas level + kartu), chakra +5% dan crit +2% tiap bintang (`Game.STAR_BONUS`, `STAR_CHAKRA`, `STAR_CRIT`). Bintang 5 tetap menyalakan aura.
- Kanan atas: jumlah koin dengan latar gelap. HP tower: bar kecil oranye di bawah tower.

## Tabel XP per level
Mulai LV 1. Naik satu level butuh: LV 1-10 = 100 XP, LV 11-20 = 200, LV 21-30 = 300, dan seterusnya (+100 tiap 10 level), maksimal LV 150.
XP menumpuk dan tidak kembali ke 0: LV 1 tampil 0/100, LV 2 100/200, LV 3 200/300, LV 11 1000/1200.
Total XP sampai level 10 = 900, sampai level 150 = 118.500. Fungsinya ada di `scripts/game.gd` (`xp_needed`, `level_of`, `xp_total_for`).

## Kode save (cadangan manual)
Layar nickname: **SALIN KODE SAVE** menyalin profil nickname yang diketik; **MASUKKAN KODE SAVE** memulihkannya
(juga setelah hapus data / ganti HP). Menu jeda punya tombol salin juga. Format: `SB1-<base64 json>-<cek 6 hex>`.
Bukan anti-curang (kode bisa diedit); ini hanya cadangan.

## Upgrade tower dan ATK monster
- Ketuk tower: menu tower terbuka (`upgrade_panel.gd`); game TIDAK berhenti. Tab UPGRADE dan tab PENJAGA. Dibayar dengan ShadowCoin, tersimpan di profil (`up_hp`, `up_regen`, `up_armor`).
  HP Tower +250 maks/level, Regenerasi +0,4% HP/detik/level, Armor -5% damage diterima/level; maksimal level 10.
  Biaya = dasar (1.000 / 1.500 / 2.000) x (level + 1). Konstanta di `Game.UP_BASE`, `tower.gd`.
- ATK monster kecil = 0,7 x (1 + 0,08 x level pemain); monster yang sudah ada ikut naik saat pemain naik level (bos tidak).

## Penjaga tower
- Maksimal 3 penjaga per tower (CPU, tim pemain). Slot 1 terbuka dari awal, slot 2 di LV 20, slot 3 di LV 30 (`Game.GUARD_UNLOCK`).
- Dipilih di menu tower > tab PENJAGA, dari karakter yang dimiliki (`Game.owned_chars()`). Sementara semua karakter dianggap dimiliki;
  saat gacha dibuat: set `Game.gacha_on = true` dan panggil `Game.add_owned(id)` tiap karakter hasil gacha (tersimpan di profil dan kode save).
- Penjaga menghadapi musuh terdekat dari tower (radius 520), kalau aman berdiri di pos sisi tower. Gugur: muncul lagi setelah 15 detik.

## Tab TRADE (KageCoin dan JouninCoin)
Di menu tower ada tab TRADE dengan dua tombol berikon di atas: KAGECOIN dan JOUNINCOIN. Dibayar dengan ShadowCoin (1 ShadowCoin = Rp 1).
- 1 KageCoin = harga 1 BTC dalam rupiah. 1 JouninCoin = harga 1 ETH dalam rupiah.
- Harga diambil real-time lewat internet (CoinGecko, cadangan Indodax; ethereum / `ethidr` untuk Jounin) saat tab dibuka, saat ganti koin, tiap 30 detik, dan lewat REFRESH.
- JouninCoin HANYA bisa dibeli (tombol JUAL disembunyikan, server menolak jual Jounin dan tidak memberi ShadowCoin untuk Jounin yang berkurang). KageCoin bisa dibeli dan dijual.
- Beli/jual 1 koin hanya bisa bila harga koin itu diambil kurang dari 3 menit lalu (`Game.PRICE_FRESH_SEC`). Logika: `Game.buy_coin(kind)` / `Game.sell_coin(kind)`, harga di `Game.prices`.
- Saat online (server aktif), harga, grafik, dan trade ditangani server: `/market` memberi harga (diambil server dari Indodax, cadangan CoinGecko), grafik 24 jam (satu titik per 15 menit, dicatat cron tiap 5 menit dan diisi awal dari riwayat CoinGecko), dan 60 trade terakhir SEMUA pemain; `/trade` memproses beli/jual 1 koin di harga server dan mencatatnya. Bila server gagal mengambil harga, klien hanya menampilkan harga dari internet HP; beli/jual ditolak sampai server punya harga (harga klien tidak dipercaya). Mode offline memakai harga internet klien dan grafik sesi ini.
- Panel tab TRADE dipanjangkan ke bawah untuk tabel riwayat yang bisa digulir (`price_chart.gd` menggambar grafik).
- Server memeriksa harga lewat batas `KAGE_PRICE_MIN/MAX` dan `JOUNIN_PRICE_MIN/MAX` di `worker.mjs`; sesuaikan bila harga ETH atau BTC keluar dari batas itu.

### Pasar kartu Legenda (tombol KARTU di tab TRADE)
Pemain menjual kartu **Legenda** (yang tidak sedang dipakai ninja) ke pemain lain dengan harga dalam **KageCoin**: minimal 1, penjual boleh pasang lebih tinggi (maks 99.999), tanpa pajak. Hanya saat online; semuanya diproses server (`/market_list`, `/market_sell`, `/market_buy`, `/market_cancel`). UI: `card_market.gd`.
- Atas: kartu yang dijual pemain lain berjajar (`card_view.gd`, gambar kartu bergerak seperti di tas), bisa digeser; di bawah tiap kartu nama penjual kecil, harga, dan tombol BELI.
- Bawah kiri: riwayat penjualan kartu semua pemain (waktu, penjual, pembeli, harga). Bawah kanan: tombol JUAL KARTU membuka jendela: pilih kartu Legenda dari tas, isi harga, PASANG JUAL; di bawahnya kartu yang kamu jual (maks 10) dengan tombol TARIK.
- Kartu yang dijual keluar dari tas penjual dan bisa ditarik selama belum terjual. Pembeli membayar KageCoin dan kartunya masuk ke tasnya (id kartu baru). KageCoin hasil penjualan masuk ke penjual pada permintaan server berikutnya (kolom `credit`, dikembalikan lewat field `credit` dan ditambahkan oleh `ServerApi.post`).

## Potion & SHOP
Pemain tidak lagi pulih HP di dekat tower dan chakra tidak pulih sendiri (chakra tetap naik saat memukul / terkena). Pemulihan lewat potion:
potion HP (+40% HP) dipakai otomatis saat HP < 40%, potion chakra (+50%) saat chakra < 20% (`tower_mode._auto_potions`). Beli di tab SHOP menu tower,
1 potion = 1000 ShadowCoin (`Game.POTION_PRICE`). Stok tersimpan di profil (`pot_hp`, `pot_ch`) dan ikut kode save.

## Level monster, bos, dan tower terbakar
Monster kecil muncul dengan level acak 1 sampai level akun (label "Lv N" di atas bar HP). ATK naik 8% per level monster, HP +5% per level, XP = 5 + 0,6 x (level monster - 1). Drop koin tidak berubah.
Bos acak: Deidara (HP 1500) atau Madara (HP 2400, lebih berat), keduanya HP dan serangan TETAP (`BOSS_TYPES` di `tower_mode.gd`; pengali serangan Deidara 0,55, Madara 0,5 dari angka dasar jurusnya). Dengan peluang `BOSS_DUO_CHANCE` (4%) keduanya muncul bersamaan dari sisi berlawanan (bar HP kedua di bawah bar pertama). Drop koin/kartu sama untuk semua bos (`DROP_BOSS`, lihat atas). Bos punya area damage di sekelilingnya (`boss_aura.gd`, kuras HP musuh bos yang berdiri di dalamnya), dan selama bos hidup tower terbakar (0,6% HP maks per detik, dikurangi armor).

## Ganti sudut pandang (POV)
Bila ada penjaga, tombol GANTI (atau tombol keyboard swap) memindahkan kendali ke penjaga berikutnya; karakter yang tadi dimainkan menjadi penjaga di slot itu (`tower_mode.cycle_control`).
Menekan lagi berputar ke penjaga lain. Mengubah susunan penjaga lewat menu mengembalikan kendali ke karakter utama.

## Upgrade karakter, bintang, aura
Tab HERO: tiap karakter punya upgrade sendiri (HP +8%, ATK +6%, chakra +10% per level, maks 10, biaya ShadowCoin dasar x (level+1)).
Upgrade ikut karakternya (dipakai saat jadi penjaga maupun dimainkan). Bintang 0-5 naik dengan fragmen (`Game.add_fragments(id, n)` dipanggil gacha nanti; biaya `Game.STAR_COST`).
Bintang maksimal (5) menyalakan aura api biru beranimasi (`aura_anim.png`, `scripts/aura_fx.gd`, dipasang di petarung, menu tower, dan menu profil). Mode LATIHAN punya baris AURA untuk melihat pratinjaunya. Data tersimpan di profil (`cup`, `stars`, `frags`) dan ikut kode save.

## Menu
- Ketuk tower: UPGRADE tower + PENJAGA (`open_menu("tower")`).
- Ketuk ikon profil (kiri atas): BINGKAI profil. Tiga tombol di bawah koin: GACHA (segera), SHOP (TRADE + POTION), PROFILE (NINJA: daftar karakter + upgrade + bintang).
- Gambar tombol: `modes/tower/images/menu_gacha.png`, `menu_shop.png`, `menu_profile.png`.

## Menu tower (satu layar)
Ketuk tower membuka `tower_menu.gd`: tiga kartu upgrade tower di atas, tiga kotak penjaga di bawah (tampilan idle karakter, tombol < > untuk ganti). Menu lain (SHOP, PROFILE, bingkai, GACHA) tetap memakai `upgrade_panel.gd`.

## Level akun vs level ninja
- **Level akun** (maks 150) hanya dari XP dan tidak lagi menambah kekuatan ninja. Dipakai untuk membuka slot penjaga (LV 20/30), bos (LV 10), dan batas level monster. XP naik level: lihat "Tabel XP per level".
- **Level ninja** (maks 150, per karakter) dibeli dengan ShadowCoin di menu PROFILE > NINJA. Tiap level: HP +5%, ATK +4%, chakra +0,4%. Biaya level L ke L+1: 800 + 120 x L^1,5 (`Game.ninja_cost`). Data lama upgrade HP/ATK/chakra diubah jadi level ninja otomatis.

## Gacha
Tombol GACHA membuka `gacha_menu.gd` (layar penuh): daftar banner di kiri, banner besar beranimasi di tengah (GIF dijadikan lembar frame `images/gacha/banner_<id>.jpg`, 30 frame 6 x 5, 75 ms), tombol tarik x1 / x10 di kanan bawah.
- **Banner standar** (ShadowCoin, 10.000 per tarikan, 100.000 untuk 10): Naruto 3% dan Minato 3%, jaminan karakter di tarikan ke-50; tarikan tanpa karakter pasti memberi 1-10 fragmen Naruto atau Minato. **Limited Hashirama** dan **Limited Hiruzen** (JouninCoin, 1 per tarikan, 10 untuk 10; peluang 0,2%, jaminan di tarikan ke-80). Karakter ganda otomatis menjadi 50 fragmen.
- Animasi tarikan: `gacha_anim.gd` (sinar, bola energi, kilatan; ketuk untuk melewati), lalu kartu hasil muncul satu per satu. Ikon fragmen: `images/fragment_<id>.png`.
- Tiap tarikan: peluang karakter 12% (standar) / 6% (limited), dijamin dalam 30 / 50 tarikan. Karakter baru masuk daftar milik (`Game.owned`); karakter ganda atau tarikan biasa menghasilkan fragmen untuk bintang.
- Harga, peluang, dan isi banner ada di `Game.BANNERS`. `Game.gacha_on = true`: hanya karakter milik yang bisa jadi penjaga (Naruto dan penjaga yang sudah terpasang otomatis dimiliki).

## Pahlawan = Penjaga 1
Tidak ada pilihan karakter di layar nickname. Karakter yang dikendalikan adalah isi **Penjaga 1** (otomatis Naruto bila kosong); slot 2 dan 3 menjadi penjaga CPU. Satu tower tidak boleh berisi ninja yang sama (menu menyembunyikan karakter yang sudah dipakai, dan data ganda dibersihkan saat masuk). Mengganti Penjaga 1 di menu tower langsung mengganti karakter yang dikendalikan.

## Menu profil ninja
`profile_menu.gd` (ukuran sama dengan menu tower): kiri upgrade bintang, kanan upgrade level ninja, bawah daftar ninja milik dengan idle bergerak (3 terlihat; tombol < > atau geser untuk melihat sisanya). Ketuk kartu untuk memilih ninja yang di-upgrade.

## Gacha: gambar dan ikon koin
Banner kini 800x404 per frame (sheet 4800x2020). Dompet dan harga memakai ikon koin. Fitur tukar fragmen sudah DIHAPUS: fragmen hanya dipakai untuk bintang ninja itu sendiri (server menolak fragmen yang pindah antar ninja).

## Potion untuk penjaga
Satu stok potion dipakai bersama: pahlawan dan ninja penjaga memakai potion otomatis (HP di bawah 40%, chakra di bawah 20%, jeda 2 detik per karakter).

## Peta 2 (dua medan terpisah)
Mode survival punya dua medan: peta 1 (tower lama) dan peta 2 (gerbang torii, tower kuil `tower2.png`). Tiap medan punya tower, HP, monster, dan bos sendiri, dan **keduanya berjalan bersamaan**. Penjaga hanya menjaga peta 1; pahlawan berpindah dengan menggeser layar (geser horizontal di area kosong) atau tombol panah di tepi layar. Peta 2 terbuka di level akun `MAP2_MIN_LEVEL` (25, di `tower_mode.gd`).
Teknis: tiap medan adalah node `arena_root.gd` (menggambar peta, menampung petarung/tower/koin/proyektil); pencarian musuh/tower/koin lewat `scripts/arena_util.gd` (grup `fighters_N`, `towers_N`, `coins_N`), jadi hanya melihat isi medan yang sama. Upgrade tower berlaku untuk kedua tower.

Penjaga per peta: menu tower mengikuti peta tempat kamu berada (ketuk tower peta 1 atau peta 2; tombol PETA 1/2 sudah dihapus). Peta 1: slot 1 = pahlawan yang dikendalikan, slot 2-3 penjaga (LV 20/30). Peta 2: tiga slot penjaga CPU, terbuka bersama peta 2 (`Game.MAP2_LEVEL`, 25). Satu ninja hanya boleh terpasang di satu slot di peta mana pun; memilih ninja yang sudah terpasang di tempat lain menukar posisinya (`Game.guards`, `Game.guards2`, tersimpan di profil dan kode save).

Tower tiap peta punya upgrade sendiri (`Game.tower_up`, `Game.tower_up2`; menu tower mengikuti tab PETA 1/2). Meninggalkan peta 1 butuh minimal satu penjaga hidup di peta itu. Ganti hero (POV) berlaku di peta tempat pahlawan berada, termasuk tiga penjaga peta 2.

## Kartu equip dan critical
- Tiap ninja punya 2 slot kartu (`Game.CARD_SLOTS`, menu profil, tengah atas, kartu tegak 136x190). Kartu = stat bonus dari HP, ATK, Chakra, Crit%, CritDMG%. Kelangkaan Biasa (border biru, 1 stat) / Legenda (emas, 3 stat, berkilau) menentukan besar bonus (`Game.CARD_VAL`). Kelangkaan Epik sudah dihapus: kartu Epik lama otomatis menjadi Biasa (stat pertamanya), indeks r=1 tidak dipakai lagi. Nilai stat Legenda diundi acak 100%-150% dari nilai dasar (`Game.CARD_LEGEND_MAX_MULT`, dibulatkan ke bawah; Legenda: tiap stat +100% sampai +150%, mis. ATK +100% sampai +150%; Legenda lama otomatis naik ke minimum 100%); server mengecek rentang yang sama. Drop Legenda: monster 0,03%, bos 0,5%.
- Satu kartu hanya untuk satu ninja; memasang kartu yang dipakai ninja lain memindahkannya. Kartu bisa dipasang ke ninja mana pun.
- Kartu jatuh dari monster (`CARD_DROP_MONSTER` 1,2%) dan bos (`CARD_DROP_BOSS` 20%); inventaris maks `CARD_MAX` 100. Kartu yang tidak dipakai bisa dijual (Biasa 500 ShadowCoin; tombol JUAL SEMUA BIASA di pemilih kartu).
- Crit: dasar 5% peluang, damage x1,5 (hanya pahlawan/penjaga). Kartu menambah peluang (poin %) dan pengali. Diterapkan di `Fighter.take_hit` (label "CRIT!").
- Disimpan di profil/kode ekspor: `cards`, `equip`, `cseq`.

## Tas
Tombol TAS di menu profil (menggantikan tulisan koin) membuka `bag_menu.gd` sebagai lapisan: tab FRAGMEN (jumlah fragmen per ninja) dan tab KARTU (semua kartu, ketuk lalu HAPUS; kartu yang sedang dipakai ditolak).

Tampilan kartu digambar oleh `scripts/card_view.gd` (dipakai slot profil, pemilih kartu, dan tas). Kartu simpanan lama otomatis disesuaikan jumlah statnya (r+1) saat dimuat.
- Koin diambil otomatis oleh pahlawan ATAU penjaga tower terdekat di peta yang sama (`coin_drop.gd` `_collector`), jadi kill penjaga peta 2 tetap menambah koin.
Gambar kartu: taruh sebanyak apa pun di `modes/tower/cards/biasa/`, `legenda/` (folder `epik/` tidak dipakai lagi) (png/jpg/webp, disarankan 600x840 px, rasio 5:7). Tiap kartu yang jatuh diberi satu gambar acak dari folder kelangkaannya (nama file disimpan di kartu, field `a`) dan stat ditulis di panel gelap ~44% bagian bawah. Kartu tanpa gambar memakai gaya gambar kode. Jangan ubah/hapus nama file gambar yang sudah dipakai kartu pemain.
Kartu animasi: gambar berupa strip frame mendatar dengan akhiran `_f<jumlah frame>` pada nama file (mis. `legenda_naruto_f21.png`, tiap frame 240x336), diputar 14 fps oleh `card_view.gd`. GIF harus diubah dulu jadi strip (Godot tidak bisa memutar GIF). Sudah ada: `legenda_naruto_f21.png` dan `legenda_sasuke_f12.png` (dipotong dari GIF kiriman pemain).

## Peta 2 dimatikan sementara
`Game.MAP2_ENABLED := false`: arena peta 2 disembunyikan dan tidak diproses, gambar peta 2 tidak dimuat, tombol panah/geser peta mati, slot penjaga peta 2 terkunci. Ubah ke `true` untuk menyalakan lagi (tidak ada data yang dihapus).
Kartu Legenda diundi terpisah: `CARD_LEGEND_MONSTER` 0,1% dan `CARD_LEGEND_BOSS` 1% per kill; Biasa memakai `CARD_DROP_*` (bobot `CARD_RARITY_*` kini 100% Biasa). Pemberitahuan dan popup "dapat kartu" hanya muncul untuk Legenda. Bos selalu menjatuhkan 5-10 JouninCoin (`DROP_BOSS`).

## Kartu: tampilan, popup, efek khusus
- Stat kartu ditulis kecil berjalan di strip bawah (`card_view.gd`), gambar kartu penuh di atasnya.
- Kartu Legenda yang jatuh memunculkan popup (`tower_mode.show_card_popup`) dengan kartu bergerak.
- Efek khusus hanya untuk SET LENGKAP: kartu Naruto DAN kartu Sasuke (gambar bernama `*naruto*` dan `*sasuke*`) terpasang pada ninja yang sama. Efek: ATK +15%, crit +10 poin, dan 20% tiap serangan memicu petir ke sampai 2 musuh di sekitar korban (50% damage). Di battle, dua bola energi mengorbit karakter dan tiap 5 detik bertabrakan lalu meledak bila ada musuh dekat (damage 2x serangan dasar, `scripts/set_orbs.gd`). Kartu satu per satu tidak memberi efek khusus. Set kedua: Hashirama + Madara (`legenda_hashirama_f15.png`, `legenda_madara_f15.png`), bonus sama, tampilannya lingkaran segel hijau-merah yang tiap 5 detik menyemburkan pilar (`scripts/set_seal.gd`). Efek set juga tampil (tanpa semburan) di kartu ninja menu profil dan kotak penjaga menu tower, seperti aura bintang maksimal. Daftar pasangan: `Game.CARD_SETS`. Peluang drop Legenda total tidak berubah; gambar kartunya diundi rata dari semua gambar di `cards/legenda/`. Lihat `Game.card_set_complete`, `Fighter._chain_lightning`.
- Menu tower menampilkan ikon bintang tiap penjaga.
- Menu profil: kiri atas upgrade bintang (ikon bintang), kiri bawah upgrade level, kanan info semua stat (termasuk bonus kartu), bintang juga tampil di kartu ninja. Naik bintang langsung memperbarui aura di battle (`ninja_changed`).

## Kecepatan spawn monster kecil
Tingkat = (level akun - 1) / 10: LV 1-10 = tingkat 0 (jeda 3,0-5,5 dtk seperti dasar), LV 11-20 = 1, dst. Jeda dikali 0,88 per tingkat (batas bawah 0,4); batas monster di lapangan 5 + 1 tiap 3 tingkat (maks 8). Contoh jeda: LV 11-20 sekitar 2,6-4,8 dtk, LV 41-50 sekitar 1,8-3,3 dtk, LV 91+ sekitar 1,2-2,2 dtk.

## Rank KageCoin (tombol piala RANK di samping GACHA)
- `rank_menu.gd` (dibuka lewat `open_menu("rank")`, ikon `images/menu_rank.png` dibuat `tools/make_rank_icon.py`, posisi di `MENU_ICONS` pada `hud.gd`). Tabel sederhana: nomor, nickname, jumlah KageCoin + ikon. Hanya pemain dengan KageCoin >= 1 yang masuk (saldo jadi 0 = keluar otomatis; hasil jual kartu yang belum diambil ikut dihitung). Menampilkan posisi sendiri di bawah.
- Ketuk satu baris = popup detail: profil (level akun + nama), ninja penjaga 1 (idle, bintang, level), KageCoin besar di tengah dengan total ShadowCoin kecil (KageCoin x harga server), kartu Legenda miliknya (tag "dipakai"/"dijual"), dan riwayat transaksi (trade koin + jual/beli kartu).
- Server: `/rank` (maks `CFG.RANK_LIMIT` = 100) dan `/rank_player` (id = kunci akun); tes `server/rank_test.mjs`. Semua pemain terlihat oleh semua pemain (belum ada opsi sembunyi).

## Ninja baru dalam uji: Kurotsuchi
- Semua sprite (34 aksi, 431 frame) ada di `characters/kurotsuchi/` (belum ada di gacha; di server hanya akun `admin` yang memilikinya, lewat `TEST_OWNED` di `server/worker.mjs`). JSON dibuat `tools/make_kurotsuchi_json.py` (titik kaki = tengah kanvas + 39 px).
- Uji di game: PROFILE > **TES NINJA** (tombol hanya tampil untuk nickname `admin`), `char_lab.gd`: daftar aksi bernomor, putar/pause, frame per frame, cepat/lambat, zoom, balik arah.
- Setelah aksi untuk basic/skill/ulti dipilih: buat `kurotsuchi.gd`, petakan animasi standar, ganti nama folder jadi `kurotsuchi`, tambah banner di `Game.BANNERS` dan `worker.mjs`.
- Pemetaan jurus (nomor TES NINJA): basic 4 pukulan = 6, 7, 8, 10; S1 = 17, 18, 22, 23, 27 (cengkeram lalu banting di 23 dan 27); S2 = 13-16; S3 = 21, 19; ULT = 28 (frame 1-22 badan sambil melayang; frame hitam 23-43 dihapus, semburan lumpur, batu, dan duri digambar `wave_spray.gd` dengan aset `fx/` dari `tools/make_kurotsuchi_fx.py`). Walk memutar frame 3,1,2,5,1,6. Logika di `characters/kurotsuchi/kurotsuchi.gd`, angka di `tools/make_kurotsuchi_json.py`.
- Kombo dasar bisa lebih dari 3 pukulan lewat `stats.combo_hits` + `atk_dur/atk_hit/atk_mult/atk_reach` (bawaan tetap 3).

## Animasi gacha (duel 1v1)
`modes/tower/gacha_anim.gd`: dua sprite karakter rilis (yang ada di `Game.BANNERS`) berduel lalu hasil muncul. Dapat karakter = pemenangnya karakter itu, latar gelap, sinar emas, nama, lalu ULTIMATE-nya (petarung sungguhan di arena 9, `gacha_stage.gd`; lama tiap ultimate diatur `ULT_WINDOW`; cut-in dimatikan selama animasi). Bisa dilewati dengan ketukan. Semua waktu/posisi ada di `_move` dan `_sparks`.

## Banner limited bergiliran
Hanya satu LIMITED aktif, ganti tiap 3 hari pukul 00.00 WIB: Hashirama (mulai 27 Des 2026) -> Hiruzen -> Madara -> Tatsumaki -> ulang. Diatur `LIMITED_ROTATION`, `ROTATION_SEC`, `ROTATION_START` di `scripts/game.gd` DAN `server/worker.mjs` (harus sama; server menolak banner yang tidak aktif). Jaminan (pity) tiap banner tersimpan dan berlanjut saat gilirannya kembali.

## Ninja baru dalam uji: Sasuke Akatsuki
- Sprite di `characters/_sasuke_akatsuki/` (atlas `YingZuo_*`), JSON dibuat `tools/make_sasuke_akatsuki_json.py`. Uji lewat PROFILE > TES NINJA (nickname `admin`). Basic attack (aksi 6, 7, 8, 10 + tebasan asli + petir; pukulan 4 mengunci musuh terdekat (260 px depan, 80 px belakang), menusuk dan menahannya terbaring sampai pedang dicabut, plus kawah biru efek 16; `sasuke_akatsuki.gd` dan `lightning_fx.gd`) bisa dicoba di LATIHAN > KARAKTER > SASUKE AKATSUKI (UJI), khusus nickname `admin`. 
- S1: salto mundur (aksi 14) + bola api (aksi 15 frame 1-4) yang mengejar lalu meledak (`fireball.gd`). S2: aksi 13 frame 1-16 lalu frame 18-48 (tanpa 25; 21-24 diganti `Fx_Skill2_Stage3_Shan_Dian_Fx2` 9 frame) di badan musuh (`thunder.gd`; musuh tersetrum dan tertahan sampai efek habis, `shock_hold.gd`; latar hitam dibuang dengan `tools/make_sasuke_thunder_alpha.py`). S3: aksi 31 (Ultimate) frame 1-9, sorotan sharingan transparan (gambar pemain, `sharingan_cutin.gd`), lalu Amaterasu: api hitam di tanah 60 detik (`amaterasu.gd`, maks 2), musuh yang lewat terbakar 30 detik, 5 damage/detik (`burn.gd`).
- ULT: memanggil elang (`Ying.plist`) dan menungganginya 60 detik (`eagle_mount.gd`); gaya Scroll_Summon frame 2, elang samping frame 8,12,9,10 (terbang dan diam), S1-S3 tetap bisa dipakai, ATK memanggil tornado Kong Zhong milik Tatsumaki (20 damage, jeda 0,7 detik), tidak bisa dijatuhkan atau dicengkeram (HP tetap bisa berkurang). Di `fighter.gd`: `mount`, `mounted_on`, `dismount`. Ingat APK memakai Godot 4.2.2: jangan pakai `match ... when`.
