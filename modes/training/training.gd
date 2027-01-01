extends Node2D
## Mode LATIHAN: musuh boneka berdiri diam (HP dipulihkan otomatis), energi tak habis.
## Panel di kiri atas: ganti karakter, pratinjau tiap animasi karakter, dan pratinjau efek jurus.

const FighterScript = preload("res://scripts/fighter.gd")
const HudScript = preload("res://scripts/vs_hud.gd")
const Game = preload("res://scripts/game.gd")

# bidang yang dibaca vs_hud.gd
var p1 = null
var p2 = null
var p1_team: Array = []
var p2_team: Array = []
var timer := 99.0
var wins := [0, 0]
var state := "fight"
var message := ""
var sub_message := ""

# bos yang bisa dipratinjau di Latihan (urutan setelah karakter biasa)
const BOSSES := [
	{"name": "DEIDARA (BOS)", "json": "res://characters/_deidara/deidara.json", "gd": "res://characters/_deidara/deidara.gd"},
]

var sel := 0
var extras: Array = BOSSES.duplicate()   # bos + ninja uji
var anim_keys: Array = []
var anim_i := 0
var fx_keys: Array = []
var fx_i := 0
var name_label: Label
var anim_label: Label
var fx_label: Label
var aura_label: Label
var aura_prev := false
var respawn_t := 0.0
var hp_label: Label
var last_hp := -1.0
var last_dmg := 0.0


func _ready() -> void:
	Game.cutins_enabled = true
	Game.setup_input()
	# Game.nick baru terisi setelah masuk survival; Latihan bisa dibuka langsung dari menu awal
	var who: String = Game.nick if Game.nick != "" else Game.last_nick()
	if who.strip_edges().to_lower() == "admin":
		extras.append({"name": "SASUKE AKATSUKI (UJI)", "pro": true,
			"json": "res://characters/_sasuke_akatsuki/sasuke_akatsuki.json",
			"gd": "res://characters/_sasuke_akatsuki/sasuke_akatsuki.gd"})
	var team: Array = Game.player_team()
	sel = int(team[0]) if not team.is_empty() else 0
	p2_team = [0]
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := HudScript.new()
	hud.main = self
	layer.add_child(hud)
	_build_panel(layer)
	_spawn_all()


func _spawn(team: int, pos: Vector2, is_player: bool, members: Array):
	var f = FighterScript.new()
	f.team = team
	f.is_player = is_player
	f.position = pos
	f.facing = 1 if team == 0 else -1
	add_child(f)
	f.set_team(members)
	return f


func _spawn_all() -> void:
	for f in [p1, p2]:
		if f != null and is_instance_valid(f):
			f.remove_from_group("fighters")
			f.queue_free()
	if sel >= Game.chars().size():
		# bos: dipasang langsung tanpa tim
		p1_team = [0]
		var b: Dictionary = extras[sel - Game.chars().size()]
		p1 = _spawn(0, Vector2(380, 600), true, [])
		Game.apply_entry(p1, Game.load_entry("boss", str(b.json), str(b.gd)))
		p1.label_name = str(b.name)
		p1.pro = bool(b.get("pro", false))   # rasa serang seperti 1 vs 1
	else:
		p1_team = [sel]
		p1 = _spawn(0, Vector2(380, 600), true, p1_team)
	p2 = _spawn(1, Vector2(900, 600), false, p2_team)
	p2.is_dummy = true
	p1.aura_on = aura_prev
	_refresh_lists()


func _refresh_lists() -> void:
	anim_keys = []
	if p1.skin != null:
		for k in p1.skin.anims.keys():
			if not (str(k) in ["idle", "walk"]):
				anim_keys.append(str(k))
	anim_i = 0
	fx_keys = []
	var at = p1.moveset.fx_atlas() if p1.moveset != null else null
	if at != null:
		var seen := {}
		for n in at.frames.keys():
			var pre: String = str(n)
			var cut: int = pre.rfind("_")
			if cut > 0:
				pre = pre.substr(0, cut + 1)
			if not seen.has(pre):
				seen[pre] = true
				fx_keys.append(pre)
		fx_keys.sort()
	fx_i = 0
	_update_labels()


func _update_labels() -> void:
	name_label.text = _sel_name()
	anim_label.text = anim_keys[anim_i] if not anim_keys.is_empty() else "(tidak ada)"
	fx_label.text = fx_keys[fx_i] if not fx_keys.is_empty() else "(tidak ada)"


func _process(delta: float) -> void:
	if p2 != null and is_instance_valid(p2):
		if last_hp >= 0.0 and p2.hp < last_hp - 0.01:
			last_dmg = last_hp - p2.hp
		last_hp = p2.hp
		hp_label.text = "HP boneka: %d / %d    DMG terakhir: %d" % [int(p2.hp), int(p2.max_hp), int(last_dmg)]
	if p1 != null and is_instance_valid(p1):
		p1.energy = p1.max_energy
		for i in p1.skill_cds.size():
			p1.skill_cds[i] = 0.0
		if p1.hp < p1.max_hp * 0.3:
			p1.hp = p1.max_hp
	if p2 != null and is_instance_valid(p2) and p2.is_dead():
		respawn_t += delta
		if respawn_t > 0.8:
			respawn_t = 0.0
			p2.remove_from_group("fighters")
			p2.queue_free()
			p2 = _spawn(1, Vector2(900, 600), false, p2_team)
			p2.is_dummy = true


# ---------------------------------------------------------------- panel

func _row(layer: CanvasLayer, y: float, title: String, left_cb: Callable, right_cb: Callable, play_cb) -> Label:
	var t := Label.new()
	t.text = title
	t.position = Vector2(20, y + 10)
	t.add_theme_font_size_override("font_size", 20)
	layer.add_child(t)
	_btn(layer, "<", Vector2(120, y), Vector2(56, 48), left_cb)
	var l := Label.new()
	l.position = Vector2(182, y + 8)
	l.size = Vector2(260, 36)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color("ffe27a"))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	layer.add_child(l)
	_btn(layer, ">", Vector2(448, y), Vector2(56, 48), right_cb)
	if play_cb != null:
		_btn(layer, "MAIN", Vector2(510, y), Vector2(100, 48), play_cb)
	return l


func _btn(layer: CanvasLayer, text: String, pos: Vector2, sz: Vector2, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(cb)
	layer.add_child(b)


func _build_panel(layer: CanvasLayer) -> void:
	name_label = _row(layer, 170, "KARAKTER", _prev_char, _next_char, null)
	anim_label = _row(layer, 228, "ANIMASI", _prev_anim, _next_anim, _play_anim)
	fx_label = _row(layer, 286, "EFEK", _prev_fx, _next_fx, _play_fx)
	aura_label = _row(layer, 344, "AURA", _toggle_aura, _toggle_aura, null)
	aura_label.text = "MATI"
	hp_label = Label.new()
	hp_label.position = Vector2(20, 408)
	hp_label.add_theme_font_size_override("font_size", 24)
	hp_label.add_theme_color_override("font_color", Color("ff9f9f"))
	hp_label.add_theme_color_override("font_outline_color", Color.BLACK)
	hp_label.add_theme_constant_override("outline_size", 5)
	layer.add_child(hp_label)
	_btn(layer, "KELUAR", Vector2(1110, 150), Vector2(150, 56), _exit)


func _toggle_aura() -> void:
	aura_prev = not aura_prev
	aura_label.text = "MENYALA (bintang maks)" if aura_prev else "MATI"
	if p1 != null and is_instance_valid(p1):
		p1.aura_on = aura_prev


func _total() -> int:
	return Game.chars().size() + extras.size()


func _sel_name() -> String:
	if sel >= Game.chars().size():
		return str(extras[sel - Game.chars().size()].name)
	return str(Game.chars()[sel].name)


func _prev_char() -> void:
	sel = (sel - 1 + _total()) % _total()
	_spawn_all()


func _next_char() -> void:
	sel = (sel + 1) % _total()
	_spawn_all()


func _prev_anim() -> void:
	if not anim_keys.is_empty():
		anim_i = (anim_i - 1 + anim_keys.size()) % anim_keys.size()
		_update_labels()


func _next_anim() -> void:
	if not anim_keys.is_empty():
		anim_i = (anim_i + 1) % anim_keys.size()
		_update_labels()


func _play_anim() -> void:
	if anim_keys.is_empty() or p1.skin == null:
		return
	var key: String = anim_keys[anim_i]
	var info: Dictionary = p1.skin.anims[key]
	var n: int = int(info["frames"].size())
	p1.play_preview(key, maxf(0.6, float(n) / 12.0))


func _prev_fx() -> void:
	if not fx_keys.is_empty():
		fx_i = (fx_i - 1 + fx_keys.size()) % fx_keys.size()
		_update_labels()


func _next_fx() -> void:
	if not fx_keys.is_empty():
		fx_i = (fx_i + 1) % fx_keys.size()
		_update_labels()


func _play_fx() -> void:
	if fx_keys.is_empty() or p1.moveset == null:
		return
	var tex: Array = p1.moveset.fx_prefix(fx_keys[fx_i])
	var pos: Vector2 = p1.position + Vector2(p1.facing * 220.0, -90.0)
	p1.moveset.fx_play_tex(pos, tex, {"fps": 14.0, "scale": 2.6, "flip": float(p1.facing)})


func _exit() -> void:
	get_tree().change_scene_to_file("res://mode_select.tscn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_exit()
