extends Node2D
## Game loop: arena, wave musuh, skor, game over.

const FighterScript = preload("res://scripts/fighter.gd")
const HudScript = preload("res://scripts/hud.gd")
const Game = preload("res://scripts/game.gd")

const ENEMY_COLORS := [Color("a23b3b"), Color("3ba25a"), Color("7b3ba2"), Color("a27b3b"), Color("3b8fa2")]

var player = null
var wave := 0
var score := 0
var game_over := false
var banner_t := 0.0


func _ready() -> void:
	Game.setup_input()
	player = _spawn(0, Vector2(300, 600), true, Color("3b6ea5"), Color("f2c14e"))
	player.set_team(Game.player_team())

	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := HudScript.new()
	hud.main = self
	layer.add_child(hud)

	_next_wave()


func _process(delta: float) -> void:
	banner_t = maxf(0.0, banner_t - delta)


func _input(e: InputEvent) -> void:
	if game_over and ((e is InputEventScreenTouch and e.pressed) or (e is InputEventKey and e.pressed)):
		get_tree().reload_current_scene()


func _setup_input() -> void:
	var map := {
		"left": [KEY_A, KEY_LEFT],
		"right": [KEY_D, KEY_RIGHT],
		"attack": [KEY_J, KEY_Z],
		"skill1": [KEY_K, KEY_X],
		"skill2": [KEY_L, KEY_C],
		"skill3": [KEY_SEMICOLON, KEY_B],
	}
	for a in map:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in map[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)


func _spawn(team: int, pos: Vector2, is_player: bool, col: Color, acc: Color):
	var f = FighterScript.new()
	f.team = team
	f.is_player = is_player
	f.body_color = col
	f.accent = acc
	f.position = pos
	add_child(f)
	f.died.connect(_on_died)
	return f


func _next_wave() -> void:
	if game_over:
		return
	wave += 1
	banner_t = 1.5
	if player and not player.is_dead():
		player.hp = minf(player.max_hp, player.hp + 25.0)
		player.energy = player.max_energy

	if wave % 5 == 0:
		var boss = _spawn(1, Vector2(1100, 300), false, Color("2b2b2b"), Color("e63946"))
		boss.max_hp = 350.0 + wave * 20.0
		boss.hp = boss.max_hp
		boss.dmg_mult = 1.0
		boss.speed = 170.0
		boss.scale = Vector2(1.4, 1.4)
	else:
		var n := mini(1 + wave, 5)
		for i in n:
			var x := 1100.0 if i % 2 == 0 else 160.0
			var e = _spawn(1, Vector2(x + randf_range(-40, 40), 300), false, ENEMY_COLORS[randi() % ENEMY_COLORS.size()], Color("dddddd"))
			e.max_hp = 45.0 + wave * 8.0
			e.hp = e.max_hp
			e.speed = minf(130.0 + wave * 8.0, 230.0)
			e.dmg_mult = minf(0.5 + wave * 0.05, 1.0)


func _alive_enemies() -> int:
	var n := 0
	for f in get_tree().get_nodes_in_group("fighters"):
		if f.team == 1 and not f.is_dead():
			n += 1
	return n


func _on_died(f) -> void:
	if f == player:
		game_over = true
		return
	score += 100 * (5 if f.scale.x > 1.0 else 1)
	if _alive_enemies() == 0:
		await get_tree().create_timer(1.5).timeout
		_next_wave()


func _draw() -> void:
	# langit bergradasi sederhana
	for i in 12:
		var c := Color("1b1f3b").lerp(Color("e07a5f"), float(i) / 11.0)
		draw_rect(Rect2(0, i * 50, 1280, 51), c)
	draw_circle(Vector2(980, 170), 60.0, Color("f4f1de"))
	# siluet gunung
	draw_colored_polygon(PackedVector2Array([Vector2(0, 600), Vector2(160, 420), Vector2(320, 560), Vector2(520, 380), Vector2(760, 580), Vector2(980, 440), Vector2(1280, 600)]), Color("2d2a4a"))
	# tanah
	draw_rect(Rect2(0, 600, 1280, 120), Color("3d2c2e"))
	draw_rect(Rect2(0, 600, 1280, 8), Color("6b4f4f"))
