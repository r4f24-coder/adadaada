extends Node2D
## Mode Lindungi Tower: satu tower ber-HP di tengah, musuh datang bergelombang
## menuju tower. Pemain bergerak bebas kiri/kanan/atas/bawah (analog) di lantai arena.

const FighterScript = preload("res://scripts/fighter.gd")
const HudScript = preload("res://scripts/hud.gd")
const Game = preload("res://scripts/game.gd")
const TowerScript = preload("res://modes/tower/tower.gd")

const MAP_PATH := "res://modes/tower/images/map.png"
const LANE_MIN := 590.0
const LANE_MAX := 700.0

const ENEMY_COLORS := [Color("a23b3b"), Color("3ba25a"), Color("7b3ba2"), Color("a27b3b"), Color("3b8fa2")]

var player = null
var wave := 0
var score := 0
var game_over := false
var banner_t := 0.0
var tower = null
var over_msg := ""
var map_tex: Texture2D = null


func _ready() -> void:
	Game.setup_input()
	if ResourceLoader.exists(MAP_PATH):
		map_tex = load(MAP_PATH)
	tower = TowerScript.new()
	tower.destroyed.connect(_on_tower_destroyed)
	add_child(tower)
	player = _spawn(0, Vector2(430, 650), true, Color("3b6ea5"), Color("f2c14e"))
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


func _spawn(team: int, pos: Vector2, is_player: bool, col: Color, acc: Color):
	var f = FighterScript.new()
	f.team = team
	f.is_player = is_player
	f.body_color = col
	f.accent = acc
	f.position = pos
	f.lane_min = LANE_MIN
	f.lane_max = LANE_MAX
	f.ground_y = clampf(pos.y, LANE_MIN, LANE_MAX)
	f.position.y = f.ground_y
	if team == 1:
		f.objective = tower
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

	if tower and not tower.is_dead():
		tower.hp = minf(tower.max_hp, tower.hp + tower.max_hp * 0.08)

	if wave % 5 == 0:
		var boss = _spawn(1, Vector2(1200, randf_range(LANE_MIN, LANE_MAX)), false, Color("2b2b2b"), Color("e63946"))
		boss.max_hp = 350.0 + wave * 20.0
		boss.hp = boss.max_hp
		boss.dmg_mult = 1.0
		boss.speed = 170.0
		boss.scale = Vector2(1.4, 1.4)
	else:
		var n := mini(2 + wave, 7)
		for i in n:
			var x := 1230.0 if i % 2 == 0 else 50.0
			var e = _spawn(1, Vector2(x + randf_range(-30, 30), randf_range(LANE_MIN, LANE_MAX)), false, ENEMY_COLORS[randi() % ENEMY_COLORS.size()], Color("dddddd"))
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


func _on_tower_destroyed() -> void:
	if not game_over:
		game_over = true
		over_msg = "TOWER HANCUR"


func _on_died(f) -> void:
	if f == player:
		if not game_over:
			game_over = true
			over_msg = "PAHLAWAN GUGUR"
		return
	score += 100 * (5 if f.scale.x > 1.0 else 1)
	if _alive_enemies() == 0 and not game_over:
		await get_tree().create_timer(1.5).timeout
		_next_wave()


func _draw() -> void:
	if map_tex != null:
		# gambar peta menutupi layar 1280x720 (dipotong sedikit di kiri-kanan)
		var h := 720.0
		var w := map_tex.get_size().x * h / map_tex.get_size().y
		draw_texture_rect(map_tex, Rect2((1280.0 - w) * 0.5, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, 1280, 720), Color("3d2c2e"))
