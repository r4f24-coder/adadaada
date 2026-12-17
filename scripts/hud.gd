extends Control
## HUD + tombol sentuh multitouch (digambar manual, tanpa tekstur).

const Game = preload("res://scripts/game.gd")

var main = null
var buttons := {}
var fingers := {}
var pressed := {}
var show_touch := true


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_touch = DisplayServer.is_touchscreen_available()
	# action -> [pusat, radius, label]
	buttons = {
		"left": [Vector2(110, 610), 70.0, "<"],
		"right": [Vector2(290, 610), 70.0, ">"],
		"attack": [Vector2(1150, 600), 80.0, "ATK"],
		"skill1": [Vector2(1000, 640), 55.0, "S1"],
		"skill2": [Vector2(1010, 520), 55.0, "S2"],
		"jump": [Vector2(1150, 440), 55.0, "JUMP"],
		"ult": [Vector2(850, 600), 50.0, "ULT"],
	}


func _process(_delta: float) -> void:
	queue_redraw()


func _hit(pos: Vector2) -> String:
	for a in buttons:
		var b: Array = buttons[a]
		if pos.distance_to(b[0]) <= b[1] + 15.0:
			return a
	return ""


func _press(idx: int, action: String) -> void:
	fingers[idx] = action
	pressed[action] = pressed.get(action, 0) + 1
	Input.action_press(action)


func _release(idx: int) -> void:
	if not fingers.has(idx):
		return
	var a: String = fingers[idx]
	fingers.erase(idx)
	pressed[a] = maxi(0, pressed.get(a, 1) - 1)
	if pressed[a] == 0:
		Input.action_release(a)


func _input(e: InputEvent) -> void:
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

	# HP & energi
	draw_rect(Rect2(20, 20, 304, 26), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(22, 22, 300.0 * p.hp / p.max_hp, 22), Color("e63946"))
	draw_rect(Rect2(20, 52, 304, 18), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(22, 54, 300.0 * p.energy / p.max_energy, 14), Color("3fa7ff"))
	draw_string(font, Vector2(30, 40), "HP", HORIZONTAL_ALIGNMENT_LEFT, -1, 18)
	if Game.skin_error != "":
		draw_string(font, Vector2(20, 102), Game.skin_error, HORIZONTAL_ALIGNMENT_LEFT, 1240, 20, Color("ffd166"))

	draw_string(font, Vector2(1060, 40), "WAVE %d" % main.wave, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
	draw_string(font, Vector2(1060, 72), "SKOR %d" % main.score, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)

	if show_touch:
		for a in buttons:
			var b: Array = buttons[a]
			var on: bool = pressed.get(a, 0) > 0
			draw_circle(b[0], b[1], Color(1, 1, 1, 0.35 if on else 0.15))
			draw_arc(b[0], b[1], 0.0, TAU, 32, Color(1, 1, 1, 0.5), 3.0)
			draw_string(font, b[0] + Vector2(-b[1], 8), b[2], HORIZONTAL_ALIGNMENT_CENTER, b[1] * 2.0, 22)

	if main.game_over:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, 0.6))
		draw_string(font, Vector2(0, 340), "GAME OVER", HORIZONTAL_ALIGNMENT_CENTER, 1280, 64)
		draw_string(font, Vector2(0, 400), "Skor %d  |  Wave %d" % [main.score, main.wave], HORIZONTAL_ALIGNMENT_CENTER, 1280, 28)
		draw_string(font, Vector2(0, 450), "Sentuh layar / tekan tombol apa saja untuk main lagi", HORIZONTAL_ALIGNMENT_CENTER, 1280, 22)
	elif main.banner_t > 0.0:
		draw_string(font, Vector2(0, 300), "WAVE %d" % main.wave, HORIZONTAL_ALIGNMENT_CENTER, 1280, 56)
