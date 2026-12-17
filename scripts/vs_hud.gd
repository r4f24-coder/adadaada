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

	if is_instance_valid(a):
		_bar(40, 520, a.hp / a.max_hp, Color("e63946"), false, 24, 28)
		_bar(40, 380, a.energy / a.max_energy, Color("3fa7ff"), false, 60, 12)
	if is_instance_valid(b):
		_bar(720, 520, b.hp / b.max_hp, Color("e63946"), true, 24, 28)
		_bar(860, 380, b.energy / b.max_energy, Color("3fa7ff"), true, 60, 12)

	draw_string(font, Vector2(40, 100), Game.chars()[main.p1_idx].name + "  (KAMU)", HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	draw_string(font, Vector2(840, 100), Game.chars()[main.p2_idx].name + "  (CPU)", HORIZONTAL_ALIGNMENT_RIGHT, 400, 22)

	# timer dan penanda kemenangan ronde
	draw_string(font, Vector2(540, 62), str(ceili(main.timer)), HORIZONTAL_ALIGNMENT_CENTER, 200, 44)
	for i in 2:
		var on1: bool = main.wins[0] > i
		var on2: bool = main.wins[1] > i
		draw_circle(Vector2(585 - i * 28, 84), 9.0, Color("f2c14e") if on1 else Color(0, 0, 0, 0.55))
		draw_circle(Vector2(695 + i * 28, 84), 9.0, Color("f2c14e") if on2 else Color(0, 0, 0, 0.55))

	if show_touch:
		for k in buttons:
			var bt: Array = buttons[k]
			var on: bool = pressed.get(k, 0) > 0
			draw_circle(bt[0], bt[1], Color(1, 1, 1, 0.35 if on else 0.15))
			draw_arc(bt[0], bt[1], 0.0, TAU, 32, Color(1, 1, 1, 0.5), 3.0)
			draw_string(font, bt[0] + Vector2(-bt[1], 8), bt[2], HORIZONTAL_ALIGNMENT_CENTER, bt[1] * 2.0, 22)

	if main.state == "match_over":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
	if main.message != "":
		draw_string(font, Vector2(0, 340), main.message, HORIZONTAL_ALIGNMENT_CENTER, 1280, 72)
	if main.sub_message != "":
		draw_string(font, Vector2(0, 400), main.sub_message, HORIZONTAL_ALIGNMENT_CENTER, 1280, 24)
