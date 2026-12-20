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
		if scr != null:
			ms = scr.new()
	f.set_moveset(ms if ms != null else MovesetScript.new())

	# tampilan sprite
	if c.json == "":
		if f.is_player:
			skin_error = "Karakter %s: file .json tidak ditemukan di characters/%s/" % [c.name, c.id]
		return
	var ok: bool = f.set_skin(c.json)
	if f.is_player and (not ok or f.skin_msg != ""):
		skin_error = "SKIN %s %s: %s" % [c.name, "GAGAL" if not ok else "peringatan", f.skin_msg]


# ---------------------------------------------------------------- koin (disimpan di HP)

const WALLET_PATH := "user://wallet.json"
static var coins := {"shadow": 0, "jounin": 0, "kage": 0}
static var _wallet_loaded := false


static func wallet() -> Dictionary:
	if not _wallet_loaded:
		_wallet_loaded = true
		if FileAccess.file_exists(WALLET_PATH):
			var d = JSON.parse_string(FileAccess.get_file_as_string(WALLET_PATH))
			if typeof(d) == TYPE_DICTIONARY:
				for k in coins:
					coins[k] = int(d.get(k, 0))
	return coins


static func add_coin(kind: String, amount: int) -> void:
	var w := wallet()
	w[kind] = int(w.get(kind, 0)) + amount
	var f := FileAccess.open(WALLET_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(w))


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
