extends RefCounted
## Data bersama: daftar karakter (dibaca dari folder characters/), pilihan menu, input.

const MovesetScript = preload("res://scripts/moveset.gd")
const CHAR_DIR := "res://characters"

static var p1_char := 0
static var team: Array = []   # tim pemain (indeks karakter, maks. TEAM_SIZE)
const TEAM_SIZE := 3
static var difficulty := 1   # 0 mudah, 1 normal, 2 sulit
static var skin_error := ""  # ditampilkan di layar bila karakter/skin gagal dimuat

static var _chars: Array = []


## Daftar karakter. Tiap folder characters/<id>/ berisi <id>.json (data, stats, skin)
## dan <id>.gd (jurus). Folder yang namanya diawali "_" diabaikan.
static func chars() -> Array:
	if _chars.is_empty():
		_chars = _scan()
	return _chars


static func _scan() -> Array:
	var out: Array = []
	var ids: Array = []
	for d in DirAccess.get_directories_at(CHAR_DIR):
		ids.append(String(d))
	ids.sort()
	for id in ids:
		if id.begins_with("_") or id.begins_with("."):
			continue
		var dir: String = "%s/%s" % [CHAR_DIR, id]
		var jp: String = "%s/%s.json" % [dir, id]
		var gp: String = "%s/%s.gd" % [dir, id]
		if FileAccess.file_exists(jp) or ResourceLoader.exists(gp):
			out.append(_make_entry(id, jp, gp))
	if out.is_empty():
		out.append(_make_entry("hero", "", ""))  # cadangan bila folder characters/ kosong
	return out


static func _make_entry(id: String, jp: String, gp: String) -> Dictionary:
	var cfg: Dictionary = {}
	var has_json := jp != "" and FileAccess.file_exists(jp)
	if has_json:
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(jp))
		if typeof(parsed) == TYPE_DICTIONARY:
			cfg = parsed
	var st: Dictionary = {}
	if typeof(cfg.get("stats", null)) == TYPE_DICTIONARY:
		st = cfg["stats"]
	var script_path := ""
	if gp != "" and ResourceLoader.exists(gp):
		script_path = gp
	return {
		"id": id,
		"name": str(cfg.get("name", id)).to_upper(),
		"desc": str(cfg.get("desc", "")),
		"color": Color(str(cfg.get("color", "#3b6ea5"))),
		"accent": Color(str(cfg.get("accent", "#f2c14e"))),
		"json": jp if has_json else "",
		"script": script_path,
		"stats": st,
	}


## Tim pemain. Bila belum dipilih: semua karakter yang ada (maks. TEAM_SIZE).
static func player_team() -> Array:
	var n := chars().size()
	var out: Array = []
	for i in team:
		if i is int and i >= 0 and i < n and not out.has(i):
			out.append(i)
	if out.is_empty():
		for i in mini(TEAM_SIZE, n):
			out.append(i)
	return out.slice(0, TEAM_SIZE)


## Tim lawan: karakter acak berbeda-beda (maks. TEAM_SIZE).
static func enemy_team() -> Array:
	var ids: Array = []
	for i in chars().size():
		ids.append(i)
	ids.shuffle()
	return ids.slice(0, TEAM_SIZE)


static func apply(f, idx: int) -> void:
	var list := chars()
	var c: Dictionary = list[clampi(idx, 0, list.size() - 1)]
	f.char_idx = clampi(idx, 0, list.size() - 1)
	apply_entry(f, c)


## Muat satu karakter dari folder mana pun (mis. monster/bos yang tidak ada di menu pilih karakter).
## json_path: file .json; gd_path: file jurus (kosong = tanpa jurus).
static func load_entry(id: String, json_path: String, gd_path: String = "") -> Dictionary:
	return _make_entry(id, json_path, gd_path)


static func apply_entry(f, c: Dictionary) -> void:
	f.body_color = c.color
	f.accent = c.accent
	f.apply_stats(c.stats)
	if f.is_player:
		skin_error = ""

	# jurus karakter
	var ms = null
	if c.script != "":
		var scr = load(c.script)
		if scr != null and scr.can_instantiate():
			ms = scr.new()
		else:
			skin_error = "JURUS %s: skrip gagal dimuat (cek galat penulisan): %s" % [c.name, c.script]
	f.set_moveset(ms if ms != null else MovesetScript.new())

	# tampilan sprite
	if c.json == "":
		if f.is_player:
			skin_error = "Karakter %s: file .json tidak ditemukan di characters/%s/" % [c.name, c.id]
		return
	var ok: bool = f.set_skin(c.json)
	if not ok or (f.is_player and f.skin_msg != ""):
		skin_error = "SKIN %s %s: %s" % [c.name, "GAGAL" if not ok else "peringatan", f.skin_msg]


# ---------------------------------------------------------------- koin (disimpan di HP)

const PLAYER_DIR := "user://players"
const LAST_NICK := "user://last_nick.txt"
static var nick := ""
static var coins := {"shadow": 0, "jounin": 0, "kage": 0}
static var kills := 0
const UP_MAX := 10
const UP_BASE := {"hp": 1000, "regen": 1500, "armor": 2000}   # biaya dasar ShadowCoin; naik per level
# ---- kartu equip (4 slot per ninja) dan critical
const CARD_MAX := 100
const CARD_SLOTS := 2                     # slot kartu per ninja
const CARD_STATS := ["hp", "atk", "ch", "crit", "cdmg"]
const CARD_VAL := {"hp": [5, 10, 100], "atk": [4, 8, 100], "ch": [5, 10, 100], "crit": [2, 4, 100], "cdmg": [10, 20, 100]}   # bonus (%) per kelangkaan
const CARD_NAME := {"hp": "HP", "atk": "ATK", "ch": "CHAKRA", "crit": "CRIT", "cdmg": "CRIT DMG"}
const CARD_RARITY := ["BIASA", "EPIK", "LEGENDA"]   # indeks 1 (EPIK) sudah DIHAPUS dan tidak pernah jatuh lagi; hanya Biasa (1 stat, biru) dan Legenda (3 stat, emas)
const CARD_COL := [Color("4aa3ff"), Color("b45cff"), Color("ffcc33")]
const CARD_SELL := [500, 3000, 15000]
const CARD_DROP_MONSTER := 1.2            # peluang drop kartu (%) dari monster kecil
const CARD_DROP_BOSS := 20.0              # dari bos
const CARD_RARITY_MONSTER := [100, 0, 0]  # bobot Biasa/(Epik dihapus)/Legenda (Legenda diundi terpisah)
const CARD_RARITY_BOSS := [100, 0, 0]
const CARD_LEGEND_MAX_MULT := 1.5         # stat Legenda diundi 100%-150% (nilai dasar Legenda di CARD_VAL = 100)
const CARD_LEGEND_MONSTER := 0.03         # peluang (%) kartu Legenda per kill monster kecil
const CARD_LEGEND_BOSS := 0.5             # per kill bos
const CRIT_BASE := 0.05                   # peluang crit dasar ninja
const CRIT_DMG_BASE := 1.5                # pengali damage crit dasar
static var cards: Array = []              # [{"id": int, "r": kelangkaan, "s": [stat], "v": [nilai]}]
static var equip := {}                    # id ninja -> [id kartu x4] (-1 = kosong)
static var card_seq := 1
static var tower_up2 := {"hp": 0, "regen": 0, "armor": 0}     # upgrade tower peta 2 (terpisah)
static var tower_up := {"hp": 0, "regen": 0, "armor": 0}      # level upgrade tower (disimpan di profil)
const GUARD_UNLOCK := [0, 20, 30]     # level pemain untuk membuka penjaga ke-1, ke-2, ke-3
const LEVEL_MAX := 150                 # level akun maksimal (dari XP)
const NINJA_MAX := 150                 # level ninja maksimal (dibeli dengan ShadowCoin)
const NINJA_STEP := {"hp": 0.05, "atk": 0.04, "ch": 0.004}   # bonus stat per level ninja di atas level 1
const STAR_MAX := 5
const STAR_COST := [50, 100, 150, 200, 250]                        # fragmen untuk naik ke bintang berikutnya
const STAR_BONUS := [0, 10, 25, 45, 70, 100]                       # HP dan ATK +% TOTAL di bintang 0..5 (pengali di atas level + kartu)
const STAR_CHAKRA := 5                                             # chakra +% tiap bintang
const STAR_CRIT := 2                                               # peluang crit +% tiap bintang
static var ninja_lv := {}     # id karakter -> level ninja (1..150), terpisah dari level akun
static var stars := {}        # id karakter -> jumlah bintang
static var fragments := {}    # id karakter -> fragmen (dari gacha)
const POTION_PRICE := 1000              # ShadowCoin per potion
static var potions := {"hp": 0, "chakra": 0}   # stok potion (tersimpan di profil)
const BORDERS := ["green", "pink", "none"]
static var border := "green"           # bingkai profil terpilih (tersimpan di profil)
## Alamat server akun (Cloudflare Worker, lihat server/README.md), contoh "https://shadowbrawl.NAMAKAMU.workers.dev".
## KOSONG = mode offline lama (tanpa password, tanpa server). Isi hanya setelah server terpasang dan dites.
const SERVER_URL := "https://shadowbrawl.sb-56674d396f.workers.dev"


static func server_on() -> bool:
	return SERVER_URL != ""


static var _api = null


## Node penghubung server (dibuat sekali di akar pohon adegan).
static func api():
	if _api == null or not is_instance_valid(_api):
		_api = load("res://scripts/server_api.gd").new()
		_api.process_mode = Node.PROCESS_MODE_ALWAYS
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_api)
	return _api


const MAP2_ENABLED := false               # peta 2 dimatikan sementara (berat di HP); ubah ke true untuk menyalakan lagi
const MAP2_LEVEL := 25                 # level akun untuk membuka peta 2 (dan 3 slot penjaganya)
static var guards2 := ["", "", ""]    # penjaga peta 2 (3 slot, semuanya CPU)
static var guards := ["", "", ""]     # id karakter penjaga per slot (tersimpan di profil)
static var pity := {}                  # banner id -> jumlah tarikan sejak karakter terakhir (jaminan)
static var owned: Array = []          # karakter milik pemain dari gacha (diisi fitur gacha nanti)
static var gacha_on := true           # true = hanya karakter hasil gacha (owned) yang bisa jadi penjaga
static var xp := 0              # XP total pemain mode survival (kurva di xp_needed)
static var char_id := ""        # karakter yang dipilih pemain di mode survival
static var auto_attack := true      # serang otomatis di survival (bisa dimatikan lewat tombol AUTO)
static var cutins_enabled := true   # GIF cut-in (ultimate/kill); dimatikan di survival

## XP yang dibutuhkan untuk naik dari level akun `lv` ke berikutnya: 100 + 20 x lv + 0,35 x lv^2.
## Level 0->1 = 100 XP, 50->51 = 1975 XP, 100->101 = 5600 XP, 149->150 = 10.850 XP; total sampai level 150 sekitar 635.000 XP.
static func xp_needed(lv: int) -> int:
	return 100 + 20 * lv + int(0.35 * float(lv) * float(lv))


## Level akun dari total XP (maksimal LEVEL_MAX).
static func level_of(total: int) -> int:
	var lv := 0
	var left := total
	while lv < LEVEL_MAX and left >= xp_needed(lv):
		left -= xp_needed(lv)
		lv += 1
	return lv


static func level() -> int:
	return level_of(xp)


## XP yang sudah terkumpul di level sekarang.
static func xp_in_level() -> int:
	var left := xp
	for lv in level():
		left -= xp_needed(lv)
	return left


## XP total yang dibutuhkan untuk naik dari level sekarang.
static func xp_to_next() -> int:
	return xp_needed(level())


static func char_index_by_id(id: String) -> int:
	var list := chars()
	for i in list.size():
		if list[i].id == id:
			return i
	return -1


## Nama file aman dari nickname (huruf/angka/_/-).
static func _safe(n: String) -> String:
	var out := ""
	for ch in n.strip_edges().to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-":
			out += ch
		elif ch == " ":
			out += "_"
	return out


## Folder savedata tiap pemain: user://players/<nickname>/
static func profile_dir(n: String) -> String:
	return "%s/%s" % [PLAYER_DIR, _safe(n)]


static func profile_path(n: String) -> String:
	return "%s/save.json" % profile_dir(n)


## Lokasi lama (versi sebelumnya): user://players/<nickname>.json
static func _old_path(n: String) -> String:
	return "%s/%s.json" % [PLAYER_DIR, _safe(n)]


static func last_nick() -> String:
	if FileAccess.file_exists(LAST_NICK):
		return FileAccess.get_file_as_string(LAST_NICK).strip_edges()
	return ""


## Baca profil tersimpan (koin) tanpa masuk. Kosong bila belum ada.
static func peek_profile(n: String) -> Dictionary:
	if _safe(n) == "":
		return {}
	var path := profile_path(n)
	if not FileAccess.file_exists(path):
		path = _old_path(n)  # data dari versi lama tetap terbaca
	if FileAccess.file_exists(path):
		var r: Dictionary = _read_save(path)
		if bool(r["ok"]):
			return r["d"]
		# file utama rusak atau diubah: pakai cadangan terakhir yang sah
		var rb: Dictionary = _read_save(path + ".bak")
		if bool(rb["ok"]):
			save_warning = "DATA SIMPANAN RUSAK/DIUBAH. DIPULIHKAN DARI CADANGAN."
			return rb["d"]
		save_warning = "DATA SIMPANAN TIDAK SAH, PROFIL DIMULAI ULANG."
	return {}


## Masuk dengan nickname: muat koin milik nickname itu (atau mulai dari 0).
static func login(n: String) -> void:
	nick = n.strip_edges()
	var d := peek_profile(nick)
	for k in coins:
		coins[k] = int(d.get(k, 0))
	kills = int(d.get("kills", 0))
	xp = int(d.get("xp", 0))
	char_id = str(d.get("char", ""))
	for k in tower_up:
		tower_up[k] = clampi(int(d.get("up_" + k, 0)), 0, UP_MAX)
		tower_up2[k] = clampi(int(d.get("up2_" + k, 0)), 0, UP_MAX)
	ninja_lv = _int_map(d.get("nlv", {}), NINJA_MAX)
	_migrate_cup(d.get("cup", {}))
	stars = _int_map(d.get("stars", {}), STAR_MAX)
	fragments = _int_map(d.get("frags", {}), 1000000)
	potions["hp"] = maxi(0, int(d.get("pot_hp", 0)))
	potions["chakra"] = maxi(0, int(d.get("pot_ch", 0)))
	border = str(d.get("border", "green"))
	if not BORDERS.has(border):
		border = "green"
	guards = ["", "", ""]
	var gl = d.get("guards", [])
	if typeof(gl) == TYPE_ARRAY:
		for i in mini(3, gl.size()):
			guards[i] = str(gl[i])
	_load_cards(d)
	guards2 = ["", "", ""]
	var gl2 = d.get("guards2", [])
	if typeof(gl2) == TYPE_ARRAY:
		for i in mini(3, gl2.size()):
			guards2[i] = str(gl2[i])
	var seen2 := {}
	for i2 in 3:
		var g2: String = str(guards2[i2])
		if g2 != "" and seen2.has(g2):
			guards2[i2] = ""
		elif g2 != "":
			seen2[g2] = true
	owned = []
	var ol = d.get("owned", [])
	if typeof(ol) == TYPE_ARRAY:
		for o in ol:
			owned.append(str(o))
	pity = _int_map(d.get("pity", {}), 100000)
	# slot 1 = karakter yang dikendalikan (otomatis Naruto bila kosong); satu tower tidak boleh berisi ninja yang sama
	if str(guards[0]) == "":
		guards[0] = "naruto"
	var seen := {}
	for gi in 3:
		var gid: String = str(guards[gi])
		if gid != "" and seen.has(gid):
			guards[gi] = ""
		elif gid != "":
			seen[gid] = true
	for gj in 3:   # penjaga peta 2 juga tidak boleh ganda dengan peta 1 (satu ninja hanya di satu slot)
		var gid2: String = str(guards2[gj])
		if gid2 != "" and seen.has(gid2):
			guards2[gj] = ""
		elif gid2 != "":
			seen[gid2] = true
	if gacha_on:
		# pemain lama: karakter yang sudah dipasang sebagai penjaga tetap dimiliki; Naruto (pahlawan) selalu dimiliki
		for gid in ["naruto"] + guards + guards2:
			if str(gid) != "" and not owned.has(str(gid)):
				owned.append(str(gid))
	var f := FileAccess.open(LAST_NICK, FileAccess.WRITE)
	if f != null:
		f.store_string(nick)
	save_profile()


static func _profile_dict() -> Dictionary:
	return {"nickname": nick, "shadow": coins["shadow"], "jounin": coins["jounin"], "kage": coins["kage"], "kills": kills, "xp": xp, "char": char_id,
		"up_hp": tower_up["hp"], "up_regen": tower_up["regen"], "up_armor": tower_up["armor"],
		"up2_hp": tower_up2["hp"], "up2_regen": tower_up2["regen"], "up2_armor": tower_up2["armor"],
		"cards": cards, "equip": equip, "cseq": card_seq, "guards": guards, "guards2": guards2, "owned": owned, "border": border, "pot_hp": potions["hp"], "pot_ch": potions["chakra"],
		"nlv": ninja_lv, "stars": stars, "frags": fragments, "pity": pity}


# ---------------------------------------------------------------- tanda tangan data simpanan
# Penghalang untuk edit file save (bukan keamanan mutlak: kunci ada di dalam game, jadi hanya menyulitkan).
const SAVE_KEY_FILE := "res://save_key.json"   # dibuat oleh workflow dari rahasia SAVE_KEY (tidak ada di repo)
static var _skey := ""
static var _skey_loaded := false


## Kunci tanda tangan data. Kosong (mis. build lokal tanpa rahasia) = penandatanganan nonaktif.
static func _save_key() -> String:
	if not _skey_loaded:
		_skey_loaded = true
		if FileAccess.file_exists(SAVE_KEY_FILE):
			var j = JSON.parse_string(FileAccess.get_file_as_string(SAVE_KEY_FILE))
			if typeof(j) == TYPE_DICTIONARY:
				_skey = str(j.get("k", ""))
	return _skey
static var save_warning := ""     # pesan bila data simpanan rusak/diubah (ditampilkan di game)
static var _bak_ms := -100000


static func _hmac(text: String) -> String:
	var c := Crypto.new()
	return c.hmac_digest(HashingContext.HASH_SHA256, _save_key().to_utf8_buffer(), text.to_utf8_buffer()).hex_encode()


## Baca satu berkas save. ok=false bila rusak atau tanda tangan tidak cocok. Berkas lama (tanpa tanda tangan) diterima sekali
## lalu ditandatangani pada penyimpanan berikutnya.
static func _read_save(path: String) -> Dictionary:
	var bad := {"ok": false, "d": {}}
	if not FileAccess.file_exists(path):
		return bad
	var raw = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(raw) != TYPE_DICTIONARY:
		return bad
	if raw.has("data") and raw.has("sig"):
		var data: String = str(raw["data"])
		if _hmac(data) != str(raw["sig"]):
			return bad
		var inner = JSON.parse_string(data)
		if typeof(inner) != TYPE_DICTIONARY:
			return bad
		return {"ok": true, "d": inner}
	# berkas tanpa tanda tangan: hanya diterima bila profil ini belum pernah menyimpan versi bertanda tangan
	if _save_key() != "" and FileAccess.file_exists(path.get_base_dir().path_join("signed")):
		return bad
	return {"ok": true, "d": raw}


static func _write_profile(n: String, d: Dictionary) -> void:
	if _safe(n) == "":
		return
	DirAccess.make_dir_recursive_absolute(profile_dir(n))
	var path: String = profile_path(n)
	# cadangan: salin berkas lama yang sah (paling sering 1x per menit)
	if Time.get_ticks_msec() - _bak_ms > 60000 and FileAccess.file_exists(path):
		_bak_ms = Time.get_ticks_msec()
		if bool(_read_save(path)["ok"]):
			DirAccess.copy_absolute(path, path + ".bak")
	var data: String = JSON.stringify(d)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		if _save_key() == "":
			f.store_string(data)   # tanpa kunci: format lama (tidak bertanda tangan)
		else:
			f.store_string(JSON.stringify({"v": 2, "data": data, "sig": _hmac(data)}))
			var mk := FileAccess.open(path.get_base_dir().path_join("signed"), FileAccess.WRITE)
			if mk != null:
				mk.store_string("1")


static func save_profile() -> void:
	_write_profile(nick, _profile_dict())


# ---------------------------------------------------------------- kode save (cadangan manual)

## Ubah data profil jadi satu teks: "SB1-<base64>-<cek>". Bisa disalin dan dipulihkan di HP mana pun.
static func make_code(d: Dictionary) -> String:
	var clean := {
		"nickname": str(d.get("nickname", "")),
		"shadow": int(d.get("shadow", 0)), "jounin": int(d.get("jounin", 0)), "kage": int(d.get("kage", 0)),
		"kills": int(d.get("kills", 0)), "xp": int(d.get("xp", 0)), "char": str(d.get("char", "")),
		"up_hp": int(d.get("up_hp", 0)), "up_regen": int(d.get("up_regen", 0)), "up_armor": int(d.get("up_armor", 0)),
		"up2_hp": int(d.get("up2_hp", 0)), "up2_regen": int(d.get("up2_regen", 0)), "up2_armor": int(d.get("up2_armor", 0)),
		"cards": d.get("cards", []), "equip": d.get("equip", {}), "cseq": d.get("cseq", 1), "guards": d.get("guards", []), "guards2": d.get("guards2", []), "owned": d.get("owned", []), "border": str(d.get("border", "green")), "pot_hp": int(d.get("pot_hp", 0)), "pot_ch": int(d.get("pot_ch", 0)),
		"pity": d.get("pity", {}), "nlv": d.get("nlv", {}), "cup": d.get("cup", {}), "stars": d.get("stars", {}), "frags": d.get("frags", {}),
	}
	var json: String = JSON.stringify(clean)
	if _save_key() == "":
		return "SB1-%s-%s" % [Marshalls.utf8_to_base64(json), json.sha256_text().substr(0, 6)]
	return "SB2-%s-%s" % [Marshalls.utf8_to_base64(json), _hmac(json).substr(0, 16)]


## Kode save profil yang sedang dimainkan.
static func export_code() -> String:
	return make_code(_profile_dict())


## Baca kode save. Mengembalikan {} bila kode salah/rusak (salah ketik, terpotong).
static func decode_code(code: String) -> Dictionary:
	var t: String = code.strip_edges().replace("\n", "").replace("\r", "").replace(" ", "")
	var parts: PackedStringArray = t.split("-")
	if parts.size() != 3 or (parts[0] != "SB1" and parts[0] != "SB2"):
		return {}
	var json: String = Marshalls.base64_to_utf8(parts[1])
	if json == "":
		return {}
	if parts[0] == "SB2":
		if _save_key() == "" or _hmac(json).substr(0, 16) != parts[2]:
			return {}
	elif json.sha256_text().substr(0, 6) != parts[2]:   # kode lama SB1 tetap bisa dipulihkan
		return {}
	var d = JSON.parse_string(json)
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	var n: String = str(d.get("nickname", "")).strip_edges().substr(0, 16)
	if _safe(n) == "":
		return {}
	return {
		"nickname": n,
		"shadow": maxi(0, int(d.get("shadow", 0))), "jounin": maxi(0, int(d.get("jounin", 0))), "kage": maxi(0, int(d.get("kage", 0))),
		"kills": maxi(0, int(d.get("kills", 0))), "xp": maxi(0, int(d.get("xp", 0))), "char": str(d.get("char", "")),
		"up_hp": clampi(int(d.get("up_hp", 0)), 0, UP_MAX), "up_regen": clampi(int(d.get("up_regen", 0)), 0, UP_MAX), "up_armor": clampi(int(d.get("up_armor", 0)), 0, UP_MAX),
		"up2_hp": clampi(int(d.get("up2_hp", 0)), 0, UP_MAX), "up2_regen": clampi(int(d.get("up2_regen", 0)), 0, UP_MAX), "up2_armor": clampi(int(d.get("up2_armor", 0)), 0, UP_MAX),
		"cards": d.get("cards", []), "equip": d.get("equip", {}), "cseq": maxi(1, int(d.get("cseq", 1))), "guards": _str_list(d.get("guards", []), 3), "guards2": _str_list(d.get("guards2", []), 3), "owned": _str_list(d.get("owned", []), 200),
		"pity": _int_map(d.get("pity", {}), 100000), "nlv": _merge_nlv(_int_map(d.get("nlv", {}), NINJA_MAX), d.get("cup", {})), "stars": _int_map(d.get("stars", {}), STAR_MAX), "frags": _int_map(d.get("frags", {}), 1000000),
		"pot_hp": maxi(0, int(d.get("pot_hp", 0))), "pot_ch": maxi(0, int(d.get("pot_ch", 0))),
		"border": str(d.get("border", "green")) if BORDERS.has(str(d.get("border", "green"))) else "green",
	}


## Tulis data dari kode ke profil nickname-nya (menimpa data lokal nickname itu).
static func import_profile(d: Dictionary) -> void:
	_write_profile(str(d.get("nickname", "")), d)


static func wallet() -> Dictionary:
	return coins


static func add_coin(kind: String, amount: int) -> void:
	coins[kind] = int(coins.get(kind, 0)) + amount
	save_profile()


static func setup_input() -> void:
	var map := {
		"left": [KEY_A, KEY_LEFT],
		"right": [KEY_D, KEY_RIGHT],
		"up": [KEY_W, KEY_UP],
		"down": [KEY_S, KEY_DOWN],
		"attack": [KEY_J, KEY_Z],
		"skill1": [KEY_K, KEY_X],
		"skill2": [KEY_L, KEY_C],
		"skill3": [KEY_SEMICOLON, KEY_B],
		"ult": [KEY_I, KEY_V],
		"swap": [KEY_E, KEY_TAB],
	}
	for a in map:
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a)
		for k in map[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)


# ---------------------------------------------------------------- upgrade tower

static func up_level(kind: String, m: int = 0) -> int:
	return int((tower_up if m == 0 else tower_up2).get(kind, 0))


## Biaya ShadowCoin upgrade berikutnya untuk tower peta `m`; -1 bila sudah maksimal.
static func up_cost(kind: String, m: int = 0) -> int:
	if up_level(kind, m) >= UP_MAX:
		return -1
	return int(UP_BASE[kind]) * (up_level(kind, m) + 1)


static func buy_up(kind: String, m: int = 0) -> bool:
	var c: int = up_cost(kind, m)
	if c < 0 or int(coins["shadow"]) < c:
		return false
	coins["shadow"] = int(coins["shadow"]) - c
	if m == 0:
		tower_up[kind] = up_level(kind, 0) + 1
	else:
		tower_up2[kind] = up_level(kind, 1) + 1
	save_profile()
	return true


# ---------------------------------------------------------------- kartu equip

const CARD_ART_DIR := "res://modes/tower/cards"
const CARD_ART_SUB := ["biasa", "epik", "legenda"]
static var _art_files := {}


## Daftar gambar kartu di folder modes/tower/cards/<biasa|epik|legenda>/ (png/jpg/webp, jumlahnya bebas).
static func card_arts(r: int) -> Array:
	if not _art_files.has(r):
		var out: Array = []
		var dir: String = "%s/%s" % [CARD_ART_DIR, CARD_ART_SUB[r]]
		for f in DirAccess.get_files_at(dir):
			var nm: String = String(f)
			if nm.ends_with(".import") or nm.ends_with(".remap"):
				nm = nm.get_basename()   # build ekspor hanya menyimpan "x.png.import"
			var ext: String = nm.get_extension().to_lower()
			if (ext == "png" or ext == "jpg" or ext == "jpeg" or ext == "webp") and not out.has(nm):
				out.append(nm)
		out.sort()
		_art_files[r] = out
	return _art_files[r]


static func _pick_art(r: int) -> String:
	var arts: Array = card_arts(r)
	return "" if arts.is_empty() else str(arts[randi() % arts.size()])


## Nilai maksimum stat kartu: Legenda bisa sampai 150% dari nilai dasar, kelangkaan lain tetap.
static func card_val_max(stat: String, r: int) -> int:
	var base: int = int(CARD_VAL[stat][r])
	return int(floor(base * CARD_LEGEND_MAX_MULT)) if r == 2 else base


## Undi nilai stat kartu. Legenda: acak 100%-150% dari nilai dasar (dibulatkan ke bawah).
static func roll_card_value(stat: String, r: int) -> int:
	var base: int = int(CARD_VAL[stat][r])
	var mx: int = card_val_max(stat, r)
	return base + randi() % (mx - base + 1)


static func new_card(r: int) -> Dictionary:
	var pool: Array = CARD_STATS.duplicate()
	pool.shuffle()
	var n: int = r + 1
	var s: Array = []
	var v: Array = []
	for k in n:
		s.append(str(pool[k]))
		v.append(roll_card_value(str(pool[k]), r))
	var c := {"id": card_seq, "r": r, "s": s, "v": v, "a": _pick_art(r)}
	card_seq += 1
	return c


static func _roll_rarity(w: Array) -> int:
	var sum := 0
	for x in w:
		sum += int(x)
	var r: int = randi() % maxi(sum, 1)
	for i in w.size():
		r -= int(w[i])
		if r < 0:
			return i
	return 0


## Undi drop kartu. Mengembalikan kartu baru ({} bila tidak jatuh atau inventaris penuh).
static func roll_card_drop(is_boss: bool) -> Dictionary:
	if cards.size() >= CARD_MAX:
		return {}
	var c: Dictionary
	if randf() * 100.0 < (CARD_LEGEND_BOSS if is_boss else CARD_LEGEND_MONSTER):
		c = new_card(2)
	elif randf() * 100.0 < (CARD_DROP_BOSS if is_boss else CARD_DROP_MONSTER):
		c = new_card(_roll_rarity(CARD_RARITY_BOSS if is_boss else CARD_RARITY_MONSTER))
	else:
		return {}
	cards.append(c)
	save_profile()
	return c


## Apakah ninja memakai kartu yang gambarnya mengandung kata `key` (mis. "naruto" memberi efek khusus).
static func card_has_art(nid: String, key: String) -> bool:
	if not equip.has(nid):
		return false
	for cid in equip[nid]:
		var c: Dictionary = card_by_id(int(cid))
		if not c.is_empty() and str(c.get("a", "")).to_lower().contains(key):
			return true
	return false


## Pasangan set: kedua kartu (gambar bernama demikian) harus terpasang pada ninja yang sama.
## Bonus stat dan petir sama untuk semua set; efek tampilannya beda (set_orbs.gd / set_seal.gd).
const CARD_SETS := [["naruto", "sasuke"], ["hashirama", "madara"]]


## Set yang aktif pada ninja ("naruto_sasuke", "hashirama_madara", atau "").
static func card_set_of(nid: String) -> String:
	for pair in CARD_SETS:
		if card_has_art(nid, str(pair[0])) and card_has_art(nid, str(pair[1])):
			return "%s_%s" % [pair[0], pair[1]]
	return ""


static func card_set_complete(nid: String) -> bool:
	return card_set_of(nid) != ""


## Keterangan untuk menu profil: set yang aktif, atau pasangan kartu yang masih kurang.
static func card_set_text(nid: String) -> String:
	for pair in CARD_SETS:
		var a := str(pair[0])
		var b := str(pair[1])
		if card_set_of(nid) == "%s_%s" % [a, b]:
			return "SET %s & %s AKTIF: ATK +15%%, CRIT +10%%, petir" % [a.to_upper(), b.to_upper()]
		if card_has_art(nid, a) or card_has_art(nid, b):
			return "Pasang kartu %s + %s untuk efek set" % [a.capitalize(), b.capitalize()]
	return ""


const SET_ATK := 15.0        # bonus ATK (%) set kartu
const SET_CRIT := 10.0       # bonus crit (poin %)
const SET_CHAIN_CHANCE := 0.2
const SET_CHAIN_DMG := 0.5   # damage petir susulan = 50% damage serangan


static func card_by_id(cid: int) -> Dictionary:
	for c in cards:
		if int(c["id"]) == cid:
			return c
	return {}


static func equip_slots(nid: String) -> Array:
	if not equip.has(nid) or typeof(equip[nid]) != TYPE_ARRAY or equip[nid].size() != CARD_SLOTS:
		var old: Array = equip[nid] if (equip.has(nid) and typeof(equip[nid]) == TYPE_ARRAY) else []
		var fresh: Array = []
		for k in CARD_SLOTS:
			fresh.append(int(old[k]) if k < old.size() else -1)
		equip[nid] = fresh
	return equip[nid]


## Pemilik kartu (id ninja yang memakainya, "" bila belum dipakai).
static func card_owner(cid: int) -> String:
	for nid in equip:
		if equip[nid].has(cid):
			return str(nid)
	return ""


## Pasang kartu ke slot ninja. Kartu yang sedang dipakai ninja lain dipindahkan.
static func equip_card(nid: String, slot: int, cid: int) -> void:
	for other in equip:
		var arr: Array = equip[other]
		for k in arr.size():
			if int(arr[k]) == cid:
				arr[k] = -1
	equip_slots(nid)[slot] = cid
	save_profile()


static func unequip_card(nid: String, slot: int) -> void:
	equip_slots(nid)[slot] = -1
	save_profile()


## Hapus satu kartu (ditolak bila sedang dipakai ninja).
static func delete_card(cid: int) -> bool:
	if card_owner(cid) != "":
		return false
	for k in cards.size():
		if int(cards[k]["id"]) == cid:
			cards.remove_at(k)
			save_profile()
			return true
	return false


## Jual semua kartu kelangkaan `r` yang tidak sedang dipakai. Mengembalikan jumlah ShadowCoin yang didapat.
static func sell_unequipped(r: int) -> int:
	var keep: Array = []
	var got := 0
	for c in cards:
		if int(c["r"]) == r and card_owner(int(c["id"])) == "":
			got += int(CARD_SELL[r])
		else:
			keep.append(c)
	cards = keep
	if got > 0:
		coins["shadow"] = int(coins["shadow"]) + got
		save_profile()
	return got


## Total bonus (%) dari kartu yang dipasang ninja untuk satu jenis stat.
static func card_bonus(nid: String, stat: String) -> float:
	if not equip.has(nid):
		return 0.0
	var total := 0.0
	if card_set_complete(nid):
		if stat == "atk":
			total += SET_ATK
		elif stat == "crit":
			total += SET_CRIT
	for cid in equip[nid]:
		var c: Dictionary = card_by_id(int(cid))
		if c.is_empty():
			continue
		for k in c["s"].size():
			if str(c["s"][k]) == stat:
				total += float(c["v"][k])
	return total


## [peluang crit, pengali damage crit] ninja.
static func char_crit(nid: String) -> Vector2:
	return Vector2(CRIT_BASE + (card_bonus(nid, "crit") + float(star_of(nid) * STAR_CRIT)) / 100.0, CRIT_DMG_BASE + card_bonus(nid, "cdmg") / 100.0)


static func card_text(c: Dictionary) -> String:
	var parts: Array = []
	for k in c["s"].size():
		parts.append("%s +%d%%" % [str(CARD_NAME[str(c["s"][k])]), int(c["v"][k])])
	return "\n".join(PackedStringArray(parts))


static func _load_cards(d: Dictionary) -> void:
	cards = []
	var cl = d.get("cards", [])
	if typeof(cl) == TYPE_ARRAY:
		for c in cl:
			if typeof(c) != TYPE_DICTIONARY or cards.size() >= CARD_MAX:
				continue
			var r: int = clampi(int(c.get("r", 0)), 0, 2)
			var was_epic: bool = (r == 1)
			if was_epic:
				r = 0   # kartu Epik dihapus dari game: kartu lama diubah jadi Biasa (stat pertamanya saja)
			var s: Array = []
			var v: Array = []
			var sl = c.get("s", [])
			var vl = c.get("v", [])
			if typeof(sl) == TYPE_ARRAY and typeof(vl) == TYPE_ARRAY:
				for k in mini(sl.size(), vl.size()):
					if CARD_STATS.has(str(sl[k])):
						s.append(str(sl[k]))
						v.append(int(vl[k]))
			# kartu lama: samakan jumlah stat dengan kelangkaan (r+1)
			while s.size() > r + 1:
				s.pop_back()
				v.pop_back()
			if r == 2:
				for k in v.size():
					v[k] = clampi(int(v[k]), int(CARD_VAL[str(s[k])][2]), card_val_max(str(s[k]), 2))   # Legenda lama (nilai kecil) naik ke minimum baru
			if was_epic and not s.is_empty():
				v[0] = int(CARD_VAL[str(s[0])][0])
			var pool: Array = CARD_STATS.duplicate()
			pool.shuffle()
			for ps in pool:
				if s.size() >= r + 1 or s.is_empty():
					break
				if not s.has(str(ps)):
					s.append(str(ps))
					v.append(int(CARD_VAL[str(ps)][r]))
			if not s.is_empty():
				var art: String = str(c.get("a", "")).get_file()
				if art == "" or not card_arts(r).has(art):
					art = _pick_art(r)   # kartu lama / gambar belum ada: pilih acak bila folder sudah berisi gambar
				cards.append({"id": int(c.get("id", 0)), "r": r, "s": s, "v": v, "a": art})
	card_seq = maxi(1, int(d.get("cseq", 1)))
	for c in cards:
		card_seq = maxi(card_seq, int(c["id"]) + 1)
	equip = {}
	var ed = d.get("equip", {})
	if typeof(ed) == TYPE_DICTIONARY:
		for nid in ed:
			var arr = ed[nid]
			if typeof(arr) == TYPE_ARRAY:
				var out: Array = []
				for k in CARD_SLOTS:
					out.append(-1)
				for k in mini(CARD_SLOTS, arr.size()):
					var cid: int = int(arr[k])
					if not card_by_id(cid).is_empty() and card_owner(cid) == "":
						out[k] = cid
				equip[str(nid)] = out


# ---------------------------------------------------------------- penjaga tower

static func _str_list(v, max_n: int) -> Array:
	var out: Array = []
	if typeof(v) == TYPE_ARRAY:
		for x in v:
			if out.size() < max_n:
				out.append(str(x).substr(0, 40))
	return out


## Karakter yang boleh dipasang sebagai penjaga. Sampai gacha aktif, semua karakter dianggap dimiliki.
static func owned_chars() -> Array:
	var out: Array = []
	for c in chars():
		if gacha_on and not owned.has(str(c.id)):
			continue
		out.append(str(c.id))
	return out


static func add_owned(id: String) -> void:
	if not owned.has(id):
		owned.append(id)
		save_profile()


## Daftar penjaga peta `m` (0 = peta 1, 1 = peta 2).
static func guards_of(m: int) -> Array:
	return guards if m == 0 else guards2


static func guard_unlocked_in(m: int, slot: int) -> bool:
	if m == 0:
		return guard_unlocked(slot)
	return MAP2_ENABLED and level() >= MAP2_LEVEL


static func guard_unlocked(slot: int) -> bool:
	return level() >= int(GUARD_UNLOCK[slot])


# ---------------------------------------------------------------- trade KageCoin dan JouninCoin (harga real-time)
# 1 KageCoin = harga 1 BTC dalam rupiah, 1 JouninCoin = harga 1 ETH dalam rupiah; dibayar dengan ShadowCoin (1 ShadowCoin = Rp 1).

static var prices := {
	"kage": {"price": 0.0, "prev": 0.0, "time": 0, "src": ""},
	"jounin": {"price": 0.0, "prev": 0.0, "time": 0, "src": ""},
}
static var price_hist := {"kage": [], "jounin": []}   # titik harga sesi ini [[waktu, harga], ...] (grafik mode offline)
const PRICE_FRESH_SEC := 180       # trade hanya boleh bila harga diambil < 3 menit lalu
const COIN_TITLE := {"kage": "KAGE", "jounin": "JOUNIN"}


static func set_price(kind: String, price: float, src: String) -> void:
	if price <= 0.0 or not prices.has(kind):
		return
	var d: Dictionary = prices[kind]
	d["prev"] = d["price"]
	d["price"] = price
	d["src"] = src
	d["time"] = int(Time.get_unix_time_from_system())
	var h: Array = price_hist[kind]
	h.append([int(d["time"]), int(round(price))])
	if h.size() > 200:
		h.pop_front()


static func price_fresh(kind: String = "kage") -> bool:
	var d: Dictionary = prices[kind]
	return float(d["price"]) > 0.0 and int(Time.get_unix_time_from_system()) - int(d["time"]) <= PRICE_FRESH_SEC


## Harga 1 koin dalam ShadowCoin (dibulatkan); 0 bila harga belum ada.
static func coin_price(kind: String) -> int:
	return int(round(float(prices[kind]["price"])))


## Beli 1 koin (kind: "kage" atau "jounin") dengan ShadowCoin. Mengembalikan "" bila berhasil, selain itu pesan galat.
static func buy_coin(kind: String) -> String:
	if not price_fresh(kind):
		return "Harga belum terbaru. Tekan REFRESH."
	var c: int = coin_price(kind)
	if int(coins["shadow"]) < c:
		return "ShadowCoin tidak cukup"
	coins["shadow"] = int(coins["shadow"]) - c
	coins[kind] = int(coins[kind]) + 1
	save_profile()
	return ""


## Jual 1 koin, dapat ShadowCoin sebesar harganya.
static func sell_coin(kind: String) -> String:
	if not price_fresh(kind):
		return "Harga belum terbaru. Tekan REFRESH."
	if int(coins[kind]) < 1:
		return "Kamu tidak punya %sCoin" % str(COIN_TITLE[kind]).capitalize()
	coins[kind] = int(coins[kind]) - 1
	coins["shadow"] = int(coins["shadow"]) + coin_price(kind)
	save_profile()
	return ""


# ---------------------------------------------------------------- potion

static func buy_potion(kind: String) -> bool:
	if int(coins["shadow"]) < POTION_PRICE:
		return false
	coins["shadow"] = int(coins["shadow"]) - POTION_PRICE
	potions[kind] = int(potions[kind]) + 1
	save_profile()
	return true


static func use_potion(kind: String) -> bool:
	if int(potions[kind]) < 1:
		return false
	potions[kind] = int(potions[kind]) - 1
	save_profile()
	return true


# ---------------------------------------------------------------- upgrade karakter & bintang

static func _int_map(v, maxv: int) -> Dictionary:
	var out := {}
	if typeof(v) == TYPE_DICTIONARY:
		for k in v:
			out[str(k)] = clampi(int(v[k]), 0, maxv)
	return out


## Data lama (upgrade HP/ATK/chakra per karakter): jumlah levelnya diubah jadi level ninja.
static func _merge_nlv(base: Dictionary, cup) -> Dictionary:
	var out: Dictionary = base.duplicate()
	if typeof(cup) == TYPE_DICTIONARY:
		for k in cup:
			var row = cup[k]
			if typeof(row) == TYPE_DICTIONARY:
				var add: int = clampi(int(row.get("hp", 0)), 0, 10) + clampi(int(row.get("atk", 0)), 0, 10) + clampi(int(row.get("ch", 0)), 0, 10)
				if add > 0:
					out[str(k)] = clampi(maxi(int(out.get(str(k), 1)), 1 + add), 1, NINJA_MAX)
	return out


static func _migrate_cup(cup) -> void:
	ninja_lv = _merge_nlv(ninja_lv, cup)


## Level ninja (mulai dari 1).
static func ninja_level(id: String) -> int:
	return clampi(int(ninja_lv.get(id, 1)), 1, NINJA_MAX)


## Pengali stat ninja: (1 + bonus level + kartu), lalu bintang: HP/ATK dikali (1 + STAR_BONUS), chakra ditambah.
static func char_up_mult(id: String, kind: String) -> float:
	var m: float = 1.0 + float(NINJA_STEP[kind]) * float(ninja_level(id) - 1) + card_bonus(id, kind) / 100.0
	var st: int = clampi(star_of(id), 0, STAR_MAX)
	if kind == "ch":
		return m + float(st * STAR_CHAKRA) / 100.0
	return m * (1.0 + float(STAR_BONUS[st]) / 100.0)


## Teks bonus total pada bintang `st` (untuk menu).
static func star_text(st: int) -> String:
	return "HP/ATK +%d%%  CHAKRA +%d%%  CRIT +%d%%" % [int(STAR_BONUS[st]), st * STAR_CHAKRA, st * STAR_CRIT]


## Biaya ShadowCoin untuk naik dari level L ke L+1: 800 + 120 x L^1,5 (L=1: 920, L=50: 43.000, L=100: 120.800).
static func ninja_cost(id: String) -> int:
	var lv: int = ninja_level(id)
	if lv >= NINJA_MAX:
		return -1
	return 800 + int(120.0 * pow(float(lv), 1.5))


## Total biaya naik `n` level sekaligus (dipotong sampai level maksimal).
static func ninja_cost_n(id: String, n: int) -> int:
	var total := 0
	var lv: int = ninja_level(id)
	for k in n:
		if lv + k >= NINJA_MAX:
			break
		total += 800 + int(120.0 * pow(float(lv + k), 1.5))
	return total


## Naikkan level ninja sebanyak yang mampu dibeli (maksimal n). Mengembalikan jumlah level yang naik.
static func buy_ninja(id: String, n: int = 1) -> int:
	var bought := 0
	for k in n:
		var c: int = ninja_cost(id)
		if c < 0 or int(coins["shadow"]) < c:
			break
		coins["shadow"] = int(coins["shadow"]) - c
		ninja_lv[id] = ninja_level(id) + 1
		bought += 1
	if bought > 0:
		save_profile()
	return bought


static func star_of(id: String) -> int:
	return int(stars.get(id, 0))


static func fragments_of(id: String) -> int:
	return int(fragments.get(id, 0))


## Fragmen yang dibutuhkan untuk bintang berikutnya; -1 bila sudah bintang maksimal.
static func star_cost(id: String) -> int:
	var st: int = star_of(id)
	if st >= STAR_MAX:
		return -1
	return int(STAR_COST[st])


## Dipanggil gacha nanti untuk memberi fragmen karakter.
static func add_fragments(id: String, n: int) -> void:
	fragments[id] = fragments_of(id) + n
	save_profile()


static func buy_star(id: String) -> bool:
	var c: int = star_cost(id)
	if c < 0 or fragments_of(id) < c:
		return false
	fragments[id] = fragments_of(id) - c
	stars[id] = star_of(id) + 1
	save_profile()
	return true


# ---------------------------------------------------------------- gacha

## Banner: coin = jenis koin, cost = harga 1 tarikan, chars = karakter di banner, rates = peluang tiap karakter per tarikan,
## frag_chars = karakter penerima fragmen bila tidak dapat karakter (pasti dapat), frag_min/frag_max = jumlah fragmen,
## dupe = fragmen bila karakter yang didapat sudah dimiliki, pity = jaminan karakter.
const BANNERS := [
	{"id": "standard", "name": "BANNER STANDAR", "tag": "STANDAR", "coin": "shadow", "cost": 10000, "chars": ["naruto", "minato"], "rates": {"naruto": 0.03, "minato": 0.03}, "frag_chars": ["naruto", "minato"], "frag_min": 1, "frag_max": 10, "dupe": 50, "pity": 50, "art": ["naruto", "minato"]},
	{"id": "hashirama", "name": "LIMITED HASHIRAMA", "tag": "LIMITED", "coin": "jounin", "cost": 1, "chars": ["hashirama"], "rates": {"hashirama": 0.002}, "frag_chars": ["hashirama"], "frag_min": 1, "frag_max": 5, "dupe": 50, "pity": 80, "art": ["hashirama"]},
	{"id": "hiruzen", "name": "LIMITED HIRUZEN", "tag": "LIMITED", "coin": "jounin", "cost": 1, "chars": ["hiruzen"], "rates": {"hiruzen": 0.002}, "frag_chars": ["hiruzen"], "frag_min": 1, "frag_max": 5, "dupe": 50, "pity": 80, "art": ["hiruzen"]},
	{"id": "madara", "name": "LIMITED MADARA", "tag": "LIMITED", "coin": "jounin", "cost": 1, "chars": ["madara"], "rates": {"madara": 0.002}, "frag_chars": ["madara"], "frag_min": 1, "frag_max": 5, "dupe": 50, "pity": 80, "art": ["madara"]},
	{"id": "tatsumaki", "name": "LIMITED TATSUMAKI", "tag": "LIMITED", "coin": "jounin", "cost": 1, "chars": ["tatsumaki"], "rates": {"tatsumaki": 0.002}, "frag_chars": ["tatsumaki"], "frag_min": 1, "frag_max": 5, "dupe": 50, "pity": 80, "art": ["tatsumaki"]},
]


# Banner LIMITED bergiliran: hanya SATU yang aktif, ganti tiap 3 hari (jam 00.00 WIB) menurut urutan ini.
# Samakan dengan server/worker.mjs.
const LIMITED_ROTATION := ["hashirama", "hiruzen", "madara", "tatsumaki"]
const ROTATION_SEC := 3 * 86400
const ROTATION_START := 1798304400   # 27 Des 2026 00.00 WIB

static var time_offset := 0   # jam server - jam HP (detik), diisi dari balasan server


static func now_unix() -> int:
	return int(Time.get_unix_time_from_system()) + time_offset


static func active_limited() -> String:
	var n: int = int(floor(float(now_unix() - ROTATION_START) / float(ROTATION_SEC)))
	return str(LIMITED_ROTATION[posmod(n, LIMITED_ROTATION.size())])


## Detik sampai banner limited berganti.
static func rotation_left() -> int:
	return ROTATION_SEC - posmod(now_unix() - ROTATION_START, ROTATION_SEC)


static func next_limited() -> String:
	var i: int = LIMITED_ROTATION.find(active_limited())
	return str(LIMITED_ROTATION[(i + 1) % LIMITED_ROTATION.size()])


## Banner yang bisa ditarik sekarang: banner tetap + satu limited yang aktif.
static func active_banners() -> Array:
	var out: Array = []
	var act := active_limited()
	for b in BANNERS:
		if not LIMITED_ROTATION.has(str(b["id"])) or str(b["id"]) == act:
			out.append(b)
	return out


static func banner_by_id(id: String) -> Dictionary:
	for b in BANNERS:
		if str(b["id"]) == id:
			return b
	return {}


static func pity_of(id: String) -> int:
	return int(pity.get(id, 0))


## Tarik `n` kali di banner. Hasil: [{"char": id, "hit": dapat karakter, "new": karakter baru, "frags": fragmen}]; kosong bila koin kurang.
static func gacha_pull(banner_id: String, n: int) -> Array:
	var out: Array = []
	var b: Dictionary = banner_by_id(banner_id)
	if b.is_empty() or (LIMITED_ROTATION.has(banner_id) and banner_id != active_limited()):
		return out
	var total: int = int(b["cost"]) * n
	if int(coins[str(b["coin"])]) < total:
		return out
	coins[str(b["coin"])] = int(coins[str(b["coin"])]) - total
	var rates: Dictionary = b["rates"]
	for k in n:
		var cnt: int = pity_of(banner_id) + 1
		var cid := ""
		var r: float = randf()
		var acc := 0.0
		for rid in rates:
			acc += float(rates[rid])
			if r < acc:
				cid = str(rid)
				break
		if cid == "" and cnt >= int(b["pity"]):
			cid = _weighted_pick(rates)   # jaminan karakter
		var res := {"char": "", "hit": false, "new": false, "frags": 0}
		if cid != "":
			pity[banner_id] = 0
			res["char"] = cid
			res["hit"] = true
			if not owned.has(cid):
				owned.append(cid)
				res["new"] = true
			else:
				res["frags"] = int(b["dupe"])   # karakter ganda otomatis jadi fragmen
		else:
			pity[banner_id] = cnt
			var pool: Array = b["frag_chars"]
			res["char"] = str(pool[randi() % pool.size()])
			res["frags"] = randi_range(int(b["frag_min"]), int(b["frag_max"]))
		if int(res["frags"]) > 0:
			var fid: String = str(res["char"])
			fragments[fid] = fragments_of(fid) + int(res["frags"])
		out.append(res)
	save_profile()
	return out


static func _weighted_pick(rates: Dictionary) -> String:
	var sum := 0.0
	for rid in rates:
		sum += float(rates[rid])
	var r: float = randf() * sum
	var acc := 0.0
	for rid in rates:
		acc += float(rates[rid])
		if r < acc:
			return str(rid)
	return str(rates.keys()[0])
