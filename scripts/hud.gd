extends Control
## HUD + tombol sentuh multitouch (digambar manual, tanpa tekstur).

const Game = preload("res://scripts/game.gd")

var main = null
var buttons := {}
var fingers := {}
var pressed := {}
var show_touch := true
var coin_tex := {}
var avatar_tex: Texture2D = null
var avatar_for := "__none__"
var kage_anim: Texture2D = null   # kagecoin_anim.png (kilau + aura)
var kage_frames := 0
var ring_cache := {}              # nama bingkai -> Texture2D (strip animasi, 80 ms/frame)
var avatar_frames := 1          # >1 bila memakai avatar_<id>_anim.png (strip kotak berjajar ke kanan)
var stick_on := false         # mode tower: joystick analog 4 arah menggantikan tombol < >
var stick_idx := -1
var stick_vec := Vector2.ZERO
const STICK_C := Vector2(180, 590)
const STICK_R := 100.0
const PAUSE_C := Vector2(1236, 40)
const AUTO_C := Vector2(1236, 110)
const RESUME_RECT := Rect2(490, 290, 300, 70)
const COPY_RECT := Rect2(490, 385, 300, 70)
const EXIT_RECT := Rect2(490, 480, 300, 70)
var copy_msg_t := 0.0


func _ready() -> void:
	size = Vector2(1280, 720)
	process_mode = Node.PROCESS_MODE_ALWAYS  # tombol tetap terbaca saat game dijeda cut-in
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_touch = DisplayServer.is_touchscreen_available()
	# action -> [pusat, radius, label]. Jurus tersusun melengkung mengelilingi tombol ATK.
	buttons = {
		"left": [Vector2(110, 620), 70.0, "<"],
		"right": [Vector2(290, 620), 70.0, ">"],
		"attack": [Vector2(1150, 600), 82.0, "ATK"],
		"skill1": [Vector2(968, 632), 42.0, "S1"],
		"skill2": [Vector2(990, 508), 42.0, "S2"],
		"skill3": [Vector2(1087, 426), 42.0, "S3"],
		"ult": [Vector2(815, 625), 42.0, "ULT"],
		"swap": [Vector2(815, 500), 46.0, "GANTI"],
	}
	stick_on = main != null and "tower" in main
	if stick_on:
		buttons.erase("left")
		buttons.erase("right")
		buttons["ult"] = [Vector2(1190, 426), 42.0, "ULT"]     # di samping S3
		buttons.erase("swap")
		# ganti hero: satu tombol per penjaga (ikon karakternya), tersusun di atas ULT
		buttons["pov0"] = [Vector2(1236, 190), 30.0, ""]
		buttons["pov1"] = [Vector2(1236, 190), 30.0, ""]
		buttons["pov2"] = [Vector2(1236, 255), 30.0, ""]


func _exit_tree() -> void:
	for a in ["left", "right", "up", "down"]:
		Input.action_release(a)
	for a in pressed:
		Input.action_release(a)


func _stick_update(pos: Vector2) -> void:
	var v := (pos - STICK_C) / STICK_R
	if v.length() > 1.0:
		v = v.normalized()
	stick_vec = v
	_stick_apply()


func _stick_apply() -> void:
	var dirs := {"left": maxf(-stick_vec.x, 0.0), "right": maxf(stick_vec.x, 0.0), "up": maxf(-stick_vec.y, 0.0), "down": maxf(stick_vec.y, 0.0)}
	for a in dirs:
		var st: float = dirs[a]
		if st > 0.25:
			Input.action_press(a, st)
		else:
			Input.action_release(a)


## Posisi tombol ganti-hero: peta 1 = slot 2 dan 3; peta 2 = slot 1, 2, dan 3.
func _place_pov() -> void:
	if not buttons.has("pov0") or main == null or not ("view" in main):
		return
	var ys: Array = [190.0, 255.0, 320.0]
	if int(main.view) == 0:
		buttons["pov1"][0] = Vector2(1236, ys[0])
		buttons["pov2"][0] = Vector2(1236, ys[1])
	else:
		buttons["pov0"][0] = Vector2(1236, ys[0])
		buttons["pov1"][0] = Vector2(1236, ys[1])
		buttons["pov2"][0] = Vector2(1236, ys[2])


func _process(delta: float) -> void:
	_place_pov()
	copy_msg_t = maxf(0.0, copy_msg_t - delta)
	queue_redraw()


func _hit(pos: Vector2) -> String:
	var best := ""
	var best_d := 1.0e9
	for a in buttons:
		if not _visible(a):
			continue
		var b: Array = buttons[a]
		var d: float = pos.distance_to(b[0])
		if d <= b[1] + 12.0 and d < best_d:
			best = a
			best_d = d
	return best


## Pemain yang dikendalikan (mode Tower: player, mode 1 vs 1: p1).
func _me():
	if "player" in main:
		return main.player
	return main.p1


## Tombol jurus disembunyikan bila karakter tidak punya jurus itu.
func _auto_on() -> bool:
	return stick_on and Game.auto_attack


func _release_all() -> void:
	for idx in fingers.keys():
		_release(idx)
	_release_stick()


func _visible(a: String) -> bool:
	if a.begins_with("pov"):
		return main.pov_node(int(a.substr(3))) != null
	if _auto_on():
		return false  # mode AUTO: tombol serang/skill disembunyikan
	var p = _me()
	if p == null or not is_instance_valid(p) or p.moveset == null:
		return true
	if a.begins_with("skill"):
		return p.moveset.skill_cost(int(a.substr(5))) < 1.0e8
	if a == "ult":
		return p.moveset.ult_cost() < 1.0e8
	if a == "swap":
		return p.team_idx.size() > 1
	return true


## Ikon tim: kotak warna tiap anggota (aktif = bingkai putih, gugur = gelap dengan X).
func _draw_team(p, x: float, y: float, from_right: bool) -> void:
	var members: Array = p.team_idx
	if members.size() < 2:
		return
	var sz := 22.0
	for k in members.size():
		var i: int = members[k]
		var px := x + k * (sz + 6.0) if not from_right else x - sz - k * (sz + 6.0)
		var hp_now: float = p.hp if i == p.char_idx else float(p.team_hp.get(i, 0.0))
		var col: Color = Game.chars()[i].color
		var rect := Rect2(px, y, sz, sz)
		if hp_now <= 0.0:
			draw_rect(rect, Color(0.1, 0.1, 0.1, 0.8))
			draw_line(rect.position, rect.end, Color(1, 0.3, 0.3, 0.9), 2.0)
			draw_line(Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), Color(1, 0.3, 0.3, 0.9), 2.0)
		else:
			draw_rect(rect, col)
			var mx: float = p.max_hp if i == p.char_idx else float(Game.chars()[i].stats.get("hp", 100.0))
			draw_rect(Rect2(px, y + sz + 2.0, sz * clampf(hp_now / maxf(mx, 1.0), 0.0, 1.0), 3.0), Color("e63946"))
		if i == p.char_idx:
			draw_rect(rect.grow(2.0), Color.WHITE, false, 2.0)


## Gambar semua tombol sentuh dengan penanda siap/cooldown/energi kurang.
func _draw_buttons() -> void:
	var font := ThemeDB.fallback_font
	var p = _me()
	var colors := {"skill1": Color("4fc3f7"), "skill2": Color("81c784"), "skill3": Color("ffb74d"), "ult": Color("ffd54f"), "swap": Color("ce93d8")}
	for a in buttons:
		if not _visible(a):
			continue
		var b: Array = buttons[a]
		var c: Vector2 = b[0]
		var r: float = b[1]
		if a.begins_with("pov"):
			_draw_pov(int(a.substr(3)), c, r)
			continue
		var on: bool = pressed.get(a, 0) > 0
		var tint: Color = colors.get(a, Color.WHITE)
		var is_ready := true
		var cd := 0.0
		var cost := 0.0
		if p != null and is_instance_valid(p) and p.moveset != null:
			if a.begins_with("skill"):
				var k := int(a.substr(5))
				cost = p.moveset.skill_cost(k)
				var cdt: float = p.moveset.skill_cooldown(k)
				if cdt > 0.0:
					cd = clampf(p.skill_cds[k] / cdt, 0.0, 1.0)
				is_ready = p.energy >= cost and cd <= 0.0
			elif a == "ult":
				cost = p.moveset.ult_cost()
				is_ready = p.energy >= cost
			elif a == "swap":
				if stick_on and main.has_method("has_guards"):
					is_ready = main.pov_cd <= 0.0
					cd = clampf(main.pov_cd / 1.0, 0.0, 1.0)
				else:
					is_ready = p.swap_cd <= 0.0 and p._next_alive() >= 0
					cd = clampf(p.swap_cd / 1.5, 0.0, 1.0)
		draw_circle(c, r, Color(0, 0, 0, 0.30))
		draw_circle(c, r, Color(tint.r, tint.g, tint.b, 0.40 if on else (0.22 if is_ready else 0.06)))
		draw_arc(c, r, 0.0, TAU, 40, Color(tint.r, tint.g, tint.b, 0.95 if is_ready else 0.35), 4.0 if a == "ult" and is_ready else 3.0)
		if cd > 0.0:
			draw_arc(c, r - 7.0, -PI / 2.0, -PI / 2.0 + TAU * cd, 40, Color(1, 1, 1, 0.7), 5.0)
		var label_col := Color(1, 1, 1, 0.95 if is_ready else 0.45)
		if a == "swap" and stick_on:
			_draw_swap_icon(c, r * 0.5, label_col)
		else:
			draw_string(font, c + Vector2(-r, 8), b[2], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 24 if a != "swap" else 16, label_col)
		if cost > 0.0 and a != "ult":
			draw_string(font, c + Vector2(-r, r - 8.0), str(int(cost)), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 14, Color(0.6, 0.85, 1.0, 0.8))


func _press(idx: int, action: String) -> void:
	fingers[idx] = action
	if action.begins_with("pov"):
		main.pov_to(int(action.substr(3)))
		return
	pressed[action] = pressed.get(action, 0) + 1
	Input.action_press(action)


func _release(idx: int) -> void:
	if not fingers.has(idx):
		return
	var a: String = fingers[idx]
	fingers.erase(idx)
	if a.begins_with("pov"):
		return
	pressed[a] = maxi(0, pressed.get(a, 1) - 1)
	if pressed[a] == 0:
		Input.action_release(a)


## Mode tower: ketuk ikon profil (bingkai) atau tombol GACHA / SHOP / PROFILE di bawah koin.
const MENU_ICONS := [
	["gacha", Rect2(850, 54, 100, 72), "gacha"],
	["shop", Rect2(962, 54, 100, 72), "shop"],
	["profile", Rect2(1074, 54, 100, 72), "profile"],
]


const MAP_PREVIEW := Rect2(24, 136, 208, 117)   # pratinjau kecil peta lain (ketuk untuk pindah)
const MAP_ARROW_L := Vector2(40, 350)
const MAP_ARROW_R := Vector2(1240, 350)


## Tombol pindah peta di tepi layar: ke peta 2 (kanan) saat di peta 1, ke peta 1 (kiri) saat di peta 2.
func _draw_map_arrows() -> void:
	if main == null or not main.has_method("slide_to") or main.upgrade_open:
		return
	var font := ThemeDB.fallback_font
	var to_right: bool = int(main.view) == 0
	var c: Vector2 = MAP_ARROW_R if to_right else MAP_ARROW_L
	var locked: bool = to_right and not main.map2_open
	draw_circle(c, 34.0, Color(0, 0, 0, 0.45))
	draw_arc(c, 34.0, 0.0, TAU, 32, Color(1, 1, 1, 0.5), 2.0)
	draw_string(font, c + Vector2(-34, 12), ">" if to_right else "<", HORIZONTAL_ALIGNMENT_CENTER, 68, 34, Color(1, 1, 1, 0.55 if locked else 0.95))
	var lab: String = ("PETA 2" if to_right else "PETA 1")
	if locked:
		lab = "LV %d" % int(main.MAP2_MIN_LEVEL)
	draw_string(font, c + Vector2(-40, 56), lab, HORIZONTAL_ALIGNMENT_CENTER, 80, 15, Color("ffd166") if not locked else Color("ff9f9f"))


## Pratinjau kecil peta lain: gambar peta, HP tower-nya, tanda BOS, dan kilatan merah saat tower diserang.
func _draw_map_preview() -> void:
	if main == null or not main.has_method("slide_to") or main.upgrade_open:
		return
	var other: int = 1 - int(main.view)
	var locked: bool = other == 1 and not main.map2_open
	var r: Rect2 = MAP_PREVIEW
	var font := ThemeDB.fallback_font
	var tex = main.arena_roots[other].map_tex
	if tex != null:
		var ts: Vector2 = tex.get_size()
		var w: float = ts.x * 720.0 / ts.y
		var crop: float = maxf(0.0, (w - 1280.0) * 0.5) * ts.y / 720.0
		draw_texture_rect_region(tex, r, Rect2(crop, 0.0, ts.x - 2.0 * crop, ts.y), Color(0.45, 0.45, 0.45) if locked else Color.WHITE)
	else:
		draw_rect(r, Color(0.2, 0.2, 0.25))
	var tw = main.towers_arr[other]
	var hit: bool = tw != null and not locked and float(tw.flash) > 0.0
	draw_rect(r, Color("ff4d4d") if hit else Color(1, 1, 1, 0.85), false, 3.0 if hit else 2.0)
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 22), Color(0, 0, 0, 0.6))
	draw_string(font, r.position + Vector2(6, 17), "PETA %d  %s" % [other + 1, ">" if other == 1 else "<"], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 12, 16, Color("ffd166"))
	if locked:
		draw_string(font, r.position + Vector2(0, r.size.y * 0.5 + 8), "LV %d" % int(main.MAP2_MIN_LEVEL), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 26, Color("ff9f9f"))
		return
	# HP tower peta itu
	if tw != null:
		var by: float = r.end.y - 14.0
		draw_rect(Rect2(r.position.x, by, r.size.x, 14), Color(0, 0, 0, 0.7))
		if tw.is_dead():
			draw_string(font, Vector2(r.position.x, by + 12), "TOWER HANCUR", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 12, Color("ff6b6b"))
		else:
			var frac: float = clampf(float(tw.hp) / maxf(float(tw.max_hp), 1.0), 0.0, 1.0)
			draw_rect(Rect2(r.position.x + 1, by + 1, (r.size.x - 2.0) * frac, 12), Color("f2a33a") if frac > 0.3 else Color("e63946"))
	var bs = main.bosses[other]
	if bs != null and is_instance_valid(bs) and not bs.is_dead():
		draw_rect(Rect2(r.end.x - 50, r.position.y + 26, 46, 20), Color(0.7, 0.1, 0.3, 0.9))
		draw_string(font, Vector2(r.end.x - 50, r.position.y + 41), "BOS!", HORIZONTAL_ALIGNMENT_CENTER, 46, 15, Color.WHITE)


func _menu_tap(pos: Vector2) -> bool:
	if not stick_on or main == null or not main.has_method("open_menu"):
		return false
	if main.game_over or main.paused_menu or main.upgrade_open:
		return false
	if pos.distance_to(Vector2(52, 56)) <= 48.0:
		main.open_menu("border")
		return true
	if main.has_method("slide_to"):
		if MAP_PREVIEW.has_point(pos):
			main.slide_to(1 - int(main.view))
			return true
		if pos.distance_to(MAP_ARROW_L) <= 44.0 and int(main.view) == 1:
			main.slide_to(0)
			return true
		if pos.distance_to(MAP_ARROW_R) <= 44.0 and int(main.view) == 0:
			main.slide_to(1)
			return true
	for it in MENU_ICONS:
		var r: Rect2 = it[1]
		if r.has_point(pos):
			main.open_menu(str(it[2]))
			return true
	return false


func _draw_menu_icons() -> void:
	for it in MENU_ICONS:
		var key := "menu_" + str(it[0])
		if not coin_tex.has(key):
			var path := "res://modes/tower/images/%s.png" % key
			coin_tex[key] = load(path) if ResourceLoader.exists(path) else null
		var t = coin_tex[key]
		var r: Rect2 = it[1]
		if t != null:
			var ts: Vector2 = t.get_size()
			var sc: float = minf(r.size.x / ts.x, r.size.y / ts.y)
			var sz: Vector2 = ts * sc
			draw_texture_rect(t, Rect2(r.position + (r.size - sz) * 0.5, sz), false)


func _pause_tap(pos: Vector2) -> bool:
	if main == null or not ("paused_menu" in main):
		return false
	if main.paused_menu:
		if RESUME_RECT.has_point(pos):
			main.set_pause(false)
		elif COPY_RECT.has_point(pos):
			DisplayServer.clipboard_set(Game.export_code())
			copy_msg_t = 3.0
		elif EXIT_RECT.has_point(pos):
			main.exit_to_menu()
		return true
	if not main.game_over and main.has_method("toggle_auto") and pos.distance_to(AUTO_C) <= 36.0:
		_release_all()
		main.toggle_auto()
		return true
	if not main.game_over and pos.distance_to(PAUSE_C) <= 40.0:
		_release_stick()
		main.set_pause(true)
		return true
	return false


func _release_stick() -> void:
	stick_idx = -1
	stick_vec = Vector2.ZERO
	_stick_apply()


func _input(e: InputEvent) -> void:
	if main != null and "upgrade_open" in main and main.upgrade_open and "position" in e and main.upgrade_rect.has_point(e.position):
		if (e is InputEventScreenTouch and e.pressed) or (e is InputEventMouseButton and e.pressed):
			return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE and main != null and "paused_menu" in main and not main.game_over:
		_release_stick()
		main.set_pause(not main.paused_menu)
		return
	if e is InputEventScreenTouch and e.pressed and (_pause_tap(e.position) or _menu_tap(e.position)):
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not show_touch and (_pause_tap(e.position) or _menu_tap(e.position)):
		return
	if main != null and "paused_menu" in main and main.paused_menu:
		return
	if _auto_on():
		return
	if stick_on:
		if e is InputEventScreenTouch:
			if e.pressed and stick_idx < 0 and e.position.x < 520.0 and e.position.y > 300.0:
				stick_idx = e.index
				_stick_update(e.position)
				return
			if not e.pressed and e.index == stick_idx:
				stick_idx = -1
				stick_vec = Vector2.ZERO
				_stick_apply()
				return
		elif e is InputEventScreenDrag and e.index == stick_idx:
			_stick_update(e.position)
			return
	if e is InputEventScreenTouch:
		if e.pressed:
			var a := _hit(e.position)
			if a != "":
				_press(e.index, a)
		else:
			_release(e.index)
	elif e is InputEventScreenDrag:
		var a2 := _hit(e.position)
		var cur: String = fingers.get(e.index, "")
		if a2 != cur:
			_release(e.index)
			if a2 != "":
				_press(e.index, a2)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	if main == null or main.player == null:
		return
	var p = main.player

	var tower_ui: bool = "kills" in main
	if not tower_ui:
		draw_rect(Rect2(20, 20, 304, 26), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(22, 22, 300.0 * p.hp / p.max_hp, 22), Color("e63946"))
		draw_rect(Rect2(20, 52, 304, 18), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(22, 54, 300.0 * p.energy / p.max_energy, 14), Color("3fa7ff"))
		draw_string(font, Vector2(30, 40), "HP", HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
	if Game.skin_error != "":
		draw_string(font, Vector2(20, 150), Game.skin_error, HORIZONTAL_ALIGNMENT_LEFT, 1240, 20, Color("ffd166"))

	if not tower_ui:
		_draw_team(p, 20.0, 78.0, false)
	if tower_ui:
		_draw_tower_hud(p, font)
		draw_circle(PAUSE_C, 26.0, Color(0, 0, 0, 0.45))
		draw_arc(PAUSE_C, 26.0, 0.0, TAU, 24, Color(1, 1, 1, 0.8), 3.0)
		draw_rect(Rect2(PAUSE_C.x - 9, PAUSE_C.y - 10, 6, 20), Color.WHITE)
		draw_rect(Rect2(PAUSE_C.x + 3, PAUSE_C.y - 10, 6, 20), Color.WHITE)
		var au: bool = Game.auto_attack
		draw_circle(AUTO_C, 30.0, Color(0.2, 0.7, 0.3, 0.55) if au else Color(0, 0, 0, 0.45))
		draw_arc(AUTO_C, 30.0, 0.0, TAU, 24, Color(1, 1, 1, 0.8 if au else 0.4), 3.0)
		draw_string(font, Vector2(AUTO_C.x - 30, AUTO_C.y + 6), "AUTO", HORIZONTAL_ALIGNMENT_CENTER, 60, 17, Color(1, 1, 1, 1.0 if au else 0.5))
	else:
		draw_string(font, Vector2(1060, 40), "WAVE %d" % main.wave, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
		draw_string(font, Vector2(1060, 72), "SKOR %d" % main.score, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)

	if show_touch:
		_draw_buttons()
		if stick_on and not Game.auto_attack:
			draw_circle(STICK_C, STICK_R, Color(0, 0, 0, 0.28))
			draw_arc(STICK_C, STICK_R, 0.0, TAU, 48, Color(1, 1, 1, 0.55), 3.0)
			draw_circle(STICK_C + stick_vec * STICK_R * 0.7, 42.0, Color(1, 1, 1, 0.45 if stick_idx >= 0 else 0.25))

	if "boss" in main and main.boss != null and is_instance_valid(main.boss) and not main.boss.is_dead():
		var bb = main.boss
		draw_rect(Rect2(448, 62, 384, 20), Color(0, 0, 0, 0.65))
		draw_rect(Rect2(450, 64, 380.0 * clampf(bb.hp / bb.max_hp, 0.0, 1.0), 16), Color("b23a8e"))
		draw_string_outline(font, Vector2(448, 100), "BOS %s" % main.boss_name, HORIZONTAL_ALIGNMENT_CENTER, 384, 18, 5, Color.BLACK)
		draw_string(font, Vector2(448, 100), "BOS %s" % main.boss_name, HORIZONTAL_ALIGNMENT_CENTER, 384, 18)

	if "tower" in main and main.tower != null:
		_draw_wallet(font)
		_draw_menu_icons()
		_draw_map_arrows()
		_draw_map_preview()

	if "paused_menu" in main and main.paused_menu:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.65))
		draw_string(font, Vector2(0, 250), "JEDA", HORIZONTAL_ALIGNMENT_CENTER, 1280, 52)
		for pair in [[RESUME_RECT, "LANJUT"], [COPY_RECT, "SALIN KODE SAVE"], [EXIT_RECT, "SIMPAN & KELUAR"]]:
			var r: Rect2 = pair[0]
			draw_rect(r, Color(0.15, 0.15, 0.2, 0.95))
			draw_rect(r, Color(1, 1, 1, 0.8), false, 3.0)
			draw_string(font, Vector2(r.position.x, r.position.y + 46), pair[1], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 28)
		draw_string(font, Vector2(0, 590), "Kode save disalin! Simpan di catatan / chat." if copy_msg_t > 0.0 else "Data & koin sudah tersimpan otomatis", HORIZONTAL_ALIGNMENT_CENTER, 1280, 20, Color("7bd88f") if copy_msg_t > 0.0 else Color(1, 1, 1, 0.7))
	elif main.game_over:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
		draw_string(font, Vector2(0, 340), main.over_msg if "over_msg" in main and main.over_msg != "" else "GAME OVER", HORIZONTAL_ALIGNMENT_CENTER, 1280, 64)
		draw_string(font, Vector2(0, 400), ("Kill %d" % main.kills) if "kills" in main else ("Skor %d  |  Wave %d" % [main.score, main.wave]), HORIZONTAL_ALIGNMENT_CENTER, 1280, 28)
		draw_string(font, Vector2(0, 450), "Sentuh layar / tekan tombol apa saja untuk main lagi", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22)
	elif main.banner_t > 0.0:
		var msg: String = "" if "kills" in main else "WAVE %d" % main.wave
		if "banner_msg" in main and main.banner_msg != "":
			msg = main.banner_msg
		draw_string(font, Vector2(0, 300), msg, HORIZONTAL_ALIGNMENT_CENTER, 1280, 56)


## Angka dengan pemisah ribuan: 87798 -> 87,798
func _fmt(n: int) -> String:
	var t := str(absi(n))
	var out := ""
	for i in t.length():
		if i > 0 and (t.length() - i) % 3 == 0:
			out += ","
		out += t[i]
	return out


## Teks dengan garis tepi hitam supaya terbaca di atas peta.
func _text(font, pos: Vector2, text: String, size: int, col: Color, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string_outline(font, pos, text, align, width, size, 5, Color(0, 0, 0, 0.9))
	draw_string(font, pos, text, align, width, size, col)


## Jumlah koin (tersimpan di HP) di kanan atas, dengan latar gelap supaya angkanya terlihat.
func _draw_potions(font) -> void:
	var items := [["potion_hp", "hp", 100.0], ["potion_chakra", "chakra", 230.0]]
	for it in items:
		var key: String = it[0]
		var x: float = it[2]
		draw_rect(Rect2(x, 100, 120, 36), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(x, 100, 120, 36), Color(1, 1, 1, 0.3), false, 2.0)
		if not coin_tex.has(key):
			var path := "res://modes/tower/images/%s.png" % key
			coin_tex[key] = load(path) if ResourceLoader.exists(path) else null
		var t = coin_tex[key]
		if t != null:
			draw_texture_rect(t, Rect2(x + 2.0, 102.0, 32, 32), false)
		_text(font, Vector2(x + 40.0, 126.0), "x%d" % int(Game.potions[it[1]]), 22, Color("ffe27a"), 76.0)


## Tombol ganti hero: ikon penjaga di slot itu (avatar bila ada, kalau tidak warna + inisial) dengan cincin HP.
func _draw_pov(slot: int, c: Vector2, r: float) -> void:
	var g = main.pov_node(slot)
	if g == null:
		return
	var info: Dictionary = Game.chars()[g.char_idx]
	var id: String = str(info.id)
	var key := "pov_" + id
	if not coin_tex.has(key):
		var path := "res://modes/tower/images/avatar_%s.png" % id
		coin_tex[key] = load(path) if ResourceLoader.exists(path) else null
	var tex = coin_tex[key]
	var dead: bool = g.is_dead()
	var shade := Color(1, 1, 1, 0.4 if dead else 1.0)
	draw_circle(c, r + 3.0, Color(0, 0, 0, 0.65))
	if tex != null:
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		for i in 32:
			var an: float = TAU * float(i) / 32.0
			pts.append(c + Vector2(cos(an), sin(an)) * r)
			uvs.append(Vector2(0.5 + cos(an) * 0.5, 0.5 + sin(an) * 0.5))
		draw_polygon(pts, PackedColorArray([shade]), uvs, tex)
	else:
		var col: Color = info.color
		draw_circle(c, r, Color(col.r, col.g, col.b, shade.a))
		_text(ThemeDB.fallback_font, c + Vector2(-r, 11.0), id.substr(0, 1).to_upper(), 30, Color(1, 1, 1, shade.a), r * 2.0, HORIZONTAL_ALIGNMENT_CENTER)
	var frac: float = clampf(g.hp / maxf(g.max_hp, 1.0), 0.0, 1.0)
	draw_arc(c, r + 1.0, -PI / 2.0, -PI / 2.0 + TAU * frac, 32, Color("7bd88f") if frac > 0.35 else Color("e63946"), 4.0)
	if main.pov_cd > 0.0:
		draw_arc(c, r - 5.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(main.pov_cd, 0.0, 1.0), 32, Color(1, 1, 1, 0.7), 3.0)


## Ikon ganti hero: dua panah melingkar saling mengejar.
func _draw_swap_icon(c: Vector2, rad: float, col: Color) -> void:
	for k in 2:
		var a0: float = float(k) * PI + 0.35
		var a1: float = a0 + PI - 0.7
		draw_arc(c, rad, a0, a1, 20, col, 4.0)
		var tip: Vector2 = c + Vector2(cos(a1), sin(a1)) * rad
		var dir: Vector2 = Vector2(-sin(a1), cos(a1))   # arah singgung
		var nrm: Vector2 = Vector2(cos(a1), sin(a1))
		draw_colored_polygon(PackedVector2Array([tip + dir * 9.0, tip - nrm * 7.0, tip + nrm * 7.0]), col)


func _draw_wallet(font) -> void:
	_draw_potions(font)
	var w: Dictionary = Game.wallet()
	var kinds := ["shadow", "jounin", "kage"]
	var xs := [370.0, 630.0, 890.0]   # tiga kotak koin terpisah di bagian atas
	if kage_anim == null and kage_frames == 0:
		kage_frames = 1
		var kp := "res://modes/tower/images/kagecoin_anim.png"
		if ResourceLoader.exists(kp):
			kage_anim = load(kp)
			kage_frames = maxi(1, int(kage_anim.get_width() / maxi(1, kage_anim.get_height() * 8 / 9)))
	for i in kinds.size():
		var k: String = kinds[i]
		var x: float = xs[i]
		draw_rect(Rect2(x, 8, 210, 42), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(x, 8, 210, 42), Color(1, 1, 1, 0.35), false, 2.0)
		if not coin_tex.has(k):
			var path := "res://modes/tower/images/%scoin.png" % k
			coin_tex[k] = load(path) if ResourceLoader.exists(path) else null
		var t = coin_tex[k]
		if k == "kage" and kage_anim != null:
			# bingkai 128x144 per frame, 80 ms/frame (kilau + aura)
			var fw: float = float(kage_anim.get_width()) / float(kage_frames)
			var fh: float = float(kage_anim.get_height())
			var fr: int = int(Time.get_ticks_msec() / 80) % kage_frames
			draw_texture_rect_region(kage_anim, Rect2(x + 2.0, 1.0, 54.0, 54.0 * fh / fw), Rect2(float(fr) * fw, 0.0, fw, fh))
		elif t != null:
			var ts: Vector2 = t.get_size()
			var sc: float = minf(34.0 / ts.x, 34.0 / ts.y)
			draw_texture_rect(t, Rect2(x + 22.0 - ts.x * sc * 0.5, 29.0 - ts.y * sc * 0.5, ts.x * sc, ts.y * sc), false)
		_text(font, Vector2(x + 56.0, 38.0), _fmt(int(w.get(k, 0))), 22, Color("ffe27a"), 148.0)


## Panel kiri atas mode tower: bulatan ikon, HP, chakra, nama, level + XP.
func _draw_tower_hud(p, font) -> void:
	var c := Vector2(52, 56)
	_draw_avatar(c, 40.0, p)
	var hp_frac := clampf(p.hp / maxf(p.max_hp, 1.0), 0.0, 1.0)
	var en_frac := clampf(p.energy / maxf(p.max_energy, 1.0), 0.0, 1.0)
	# HP (merah)
	draw_rect(Rect2(100, 16, 260, 26), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(102, 18, 256.0 * hp_frac, 22), Color("e63946"))
	draw_rect(Rect2(102, 18, 256.0 * hp_frac, 8), Color(1, 1, 1, 0.18))
	draw_rect(Rect2(100, 16, 260, 26), Color(1, 1, 1, 0.5), false, 2.0)
	_text(font, Vector2(100, 36), "%d / %d" % [int(p.hp), int(p.max_hp)], 16, Color.WHITE, 260.0, HORIZONTAL_ALIGNMENT_CENTER)
	# Chakra (biru muda)
	draw_rect(Rect2(100, 48, 220, 18), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(102, 50, 216.0 * en_frac, 14), Color("5fd0ff"))
	draw_rect(Rect2(102, 50, 216.0 * en_frac, 5), Color(1, 1, 1, 0.25))
	draw_rect(Rect2(100, 48, 220, 18), Color(1, 1, 1, 0.5), false, 2.0)
	# Level + XP (hijau), tepat di bawah chakra
	var maxed: bool = Game.level() >= Game.LEVEL_MAX
	var xp_in: int = 1 if maxed else Game.xp_in_level()
	var xp_need: int = 1 if maxed else Game.xp_to_next()
	_text(font, Vector2(100, 88), "LV %d" % Game.level(), 17, Color("ffd166"), 52.0)
	draw_rect(Rect2(150, 72, 170, 18), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(152, 74, 166.0 * float(xp_in) / float(xp_need), 14), Color("43d94a"))
	draw_rect(Rect2(150, 72, 170, 18), Color(1, 1, 1, 0.5), false, 2.0)
	_text(font, Vector2(150, 87), "MAKS" if maxed else "%d/%d XP" % [xp_in, xp_need], 13, Color.WHITE, 170.0, HORIZONTAL_ALIGNMENT_CENTER)
	# Nama di bawah ikon (diperkecil otomatis bila panjang)
	var nm: String = main.nick_label()
	var fs := 20
	while fs > 12 and font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 170.0:
		fs -= 1
	var tw: float = font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_text(font, Vector2(maxf(52.0 - tw * 0.5, 4.0), 124.0), nm, fs, Color.WHITE)


## Bulatan ikon pemain. Taruh gambar di modes/tower/images/avatar_<id karakter>.png
## (mis. avatar_hiruzen.png) atau avatar.png untuk semua karakter. Tanpa gambar: warna karakter + inisial.
func _draw_avatar(c: Vector2, r: float, p) -> void:
	if avatar_for != Game.char_id:
		avatar_for = Game.char_id
		avatar_tex = null
		avatar_frames = 1
		for path in ["res://modes/tower/images/avatar_%s_anim.png" % Game.char_id, "res://modes/tower/images/avatar_%s.png" % Game.char_id, "res://modes/tower/images/avatar.png"]:
			if ResourceLoader.exists(path):
				avatar_tex = load(path)
				if path.ends_with("_anim.png"):
					avatar_frames = maxi(1, int(avatar_tex.get_width() / maxi(1, avatar_tex.get_height())))
				break
	draw_circle(c, r + 4.0, Color(0, 0, 0, 0.7))
	if avatar_tex != null:
		var pts := PackedVector2Array()
		var uvs := PackedVector2Array()
		var fr: int = int(Time.get_ticks_msec() / 100) % avatar_frames   # 10 fps
		for i in 48:
			var a := TAU * float(i) / 48.0
			pts.append(c + Vector2(cos(a), sin(a)) * r)
			uvs.append(Vector2((float(fr) + 0.5 + cos(a) * 0.5) / float(avatar_frames), 0.5 + sin(a) * 0.5))
		draw_polygon(pts, PackedColorArray([Color.WHITE]), uvs, avatar_tex)
	else:
		draw_circle(c, r, p.body_color)
		var ini: String = Game.char_id.substr(0, 1).to_upper() if Game.char_id != "" else "?"
		_text(ThemeDB.fallback_font, c + Vector2(-r, 14.0), ini, 40, Color.WHITE, r * 2.0, HORIZONTAL_ALIGNMENT_CENTER)
	var bname: String = Game.border
	if bname == "green" or bname == "pink":
		if not ring_cache.has(bname):
			var rp := "res://modes/tower/images/avatar_ring%s_anim.png" % ("2" if bname == "green" else "")
			ring_cache[bname] = load(rp) if ResourceLoader.exists(rp) else null
		var rt = ring_cache[bname]
		if rt != null:
			var fh: float = float(rt.get_height())
			var n: int = maxi(1, int(rt.get_width() / maxi(1, rt.get_height())))
			var fr2: int = int(Time.get_ticks_msec() / 80) % n
			# hijau: frame 200 px, jari-jari ~75; pink: frame 144 px, lubang ~59 px (titik tengah 75,75)
			var sc: float = (r + 10.0) / 75.0 if bname == "green" else (r + 3.0) / 59.0
			var mid: float = 100.0 if bname == "green" else 75.0
			draw_texture_rect_region(rt, Rect2(c.x - mid * sc, c.y - mid * sc, fh * sc, fh * sc), Rect2(float(fr2) * fh, 0.0, fh, fh))
		else:
			draw_arc(c, r + 2.0, 0.0, TAU, 48, Color("ffd166"), 4.0)
	else:
		draw_arc(c, r + 2.0, 0.0, TAU, 48, Color("ffd166"), 4.0)
