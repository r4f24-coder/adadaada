extends "res://scripts/hud.gd"
## HUD mode 1 vs 1: bar HP/energi kedua petarung, timer, penanda ronde, pesan.

func _exit_tree() -> void:
	for a in pressed:
		Input.action_release(a)


func _bar(x: float, w: float, frac: float, col: Color, from_right: bool, y: float, h: float) -> void:
	draw_rect(Rect2(x - 2, y - 2, w + 4, h + 4), Color(0, 0, 0, 0.7))
	var fw := w * clampf(frac, 0.0, 1.0)
	if from_right:
		draw_rect(Rect2(x + w - fw, y, fw, h), col)
	else:
		draw_rect(Rect2(x, y, fw, h), col)


func _draw() -> void:
	if main == null or main.p1 == null or main.p2 == null:
		return
	var font := ThemeDB.fallback_font
	var a = main.p1
	var b = main.p2
	if Game.skin_error != "":
		draw_string(font, Vector2(20, 126), Game.skin_error, HORIZONTAL_ALIGNMENT_LEFT, 1240, 20, Color("ffd166"))

	draw_string(font, Vector2(20, 706), _dbg(a, "P1") + "   " + _dbg(b, "P2") + "   build " + str(_build()), HORIZONTAL_ALIGNMENT_LEFT, 1240, 16, Color(1, 1, 1, 0.55))

	if is_instance_valid(a):
		_bar(40, 520, a.hp / a.max_hp, Color("e63946"), false, 24, 28)
		_bar(40, 380, a.energy / a.max_energy, Color("3fa7ff"), false, 60, 12)
	if is_instance_valid(b):
		_bar(720, 520, b.hp / b.max_hp, Color("e63946"), true, 24, 28)
		_bar(860, 380, b.energy / b.max_energy, Color("3fa7ff"), true, 60, 12)

	draw_string(font, Vector2(40, 100), _nm(a, main.p1_team[0]) + "  (KAMU)", HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	draw_string(font, Vector2(840, 100), _nm(b, main.p2_team[0]) + "  (CPU)", HORIZONTAL_ALIGNMENT_RIGHT, 400, 22)

	if is_instance_valid(a):
		_draw_team(a, 40.0, 108.0, false)
	if is_instance_valid(b):
		_draw_team(b, 1240.0, 108.0, true)

	# timer dan penanda kemenangan ronde
	draw_string(font, Vector2(540, 62), str(ceili(main.timer)), HORIZONTAL_ALIGNMENT_CENTER, 200, 44)
	for i in 2:
		var on1: bool = main.wins[0] > i
		var on2: bool = main.wins[1] > i
		draw_circle(Vector2(585 - i * 28, 84), 9.0, Color("f2c14e") if on1 else Color(0, 0, 0, 0.55))
		draw_circle(Vector2(695 + i * 28, 84), 9.0, Color("f2c14e") if on2 else Color(0, 0, 0, 0.55))

	if show_touch:
		_draw_buttons()

	if main.state == "match_over":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
	if main.message != "":
		draw_string(font, Vector2(0, 340), main.message, HORIZONTAL_ALIGNMENT_CENTER, 1280, 72)
	if main.sub_message != "":
		draw_string(font, Vector2(0, 400), main.sub_message, HORIZONTAL_ALIGNMENT_CENTER, 1280, 24)


## Nama petarung untuk HUD (label_name bila ada, kalau tidak nama karakter).
func _nm(f, fallback_idx: int) -> String:
	if is_instance_valid(f):
		if f.label_name != "":
			return f.label_name
		return str(Game.chars()[f.char_idx].name)
	return str(Game.chars()[fallback_idx].name)


## Baris diagnosis: karakter, sprite terpasang atau tidak, dan peringatan pemuatan.
func _dbg(f, tag: String) -> String:
	if f == null or not is_instance_valid(f):
		return tag + ": -"
	var nm: String = f.label_name if f.label_name != "" else str(Game.chars()[f.char_idx].id)
	var ok: String = "sprite ok" if f.skin != null else "TANPA SPRITE"
	var msg: String = str(f.skin_msg)
	return "%s: %s (%s)%s" % [tag, nm, ok, (" [" + msg + "]") if msg != "" else ""]


func _build() -> int:
	if FileAccess.file_exists("res://build_info.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://build_info.json"))
		if typeof(d) == TYPE_DICTIONARY:
			return int(d.get("build", 0))
	return 0
