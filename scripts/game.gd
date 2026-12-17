extends RefCounted
## Data bersama: karakter, pilihan menu, pencarian skin, setup input.

static var p1_char := 0
static var difficulty := 1   # 0 mudah, 1 normal, 2 sulit
static var skin_error := ""  # ditampilkan di layar bila skin gagal dimuat

# Hanya satu karakter uji coba. Skin-nya dicari otomatis di folder skins/.
const CHARS := [
	{
		"name": "HERO", "desc": "Karakter uji coba",
		"color": Color("3b6ea5"), "accent": Color("f2c14e"),
		"hp": 140.0, "speed": 220.0, "dmg": 1.0, "jump": -540.0,
		"skin": "",  # kosong = cari otomatis
	},
]


## Cari file konfigurasi skin: .json pertama di skins/ selain example_skin.json,
## lalu hero.json, terakhir example_skin.json. Hasil kosong bila tidak ada.
static func find_skin() -> String:
	var names: Array = []
	for n in DirAccess.get_files_at("res://skins"):
		names.append(String(n))
	names.append("hero.json")
	for n in names:
		if n.ends_with(".json") and n != "example_skin.json" and FileAccess.file_exists("res://skins/" + n):
			return "res://skins/" + n
	if FileAccess.file_exists("res://skins/example_skin.json"):
		return "res://skins/example_skin.json"
	return ""


static func apply(f, idx: int) -> void:
	var c: Dictionary = CHARS[idx]
	f.body_color = c.color
	f.accent = c.accent
	f.max_hp = c.hp
	f.hp = f.max_hp
	f.speed = c.speed
	f.dmg_mult = c.dmg
	f.jump_vel = c.jump

	if f.is_player:
		skin_error = ""
	var sp: String = c.get("skin", "")
	if sp == "":
		sp = find_skin()
	if sp == "":
		if f.is_player:
			skin_error = "Skin tidak ditemukan: taruh file .json, .plist, .png di folder skins/"
		return
	var ok: bool = f.set_skin(sp)
	if f.is_player and (not ok or f.skin_msg != ""):
		skin_error = "SKIN (%s) %s: %s" % [sp.get_file(), "GAGAL" if not ok else "peringatan", f.skin_msg]


static func setup_input() -> void:
	var map := {
		"left": [KEY_A, KEY_LEFT],
		"right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_W, KEY_UP, KEY_SPACE],
		"attack": [KEY_J, KEY_Z],
		"skill1": [KEY_K, KEY_X],
		"skill2": [KEY_L, KEY_C],
		"ult": [KEY_I, KEY_V],
	}
	for a in map:
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a)
		for k in map[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
