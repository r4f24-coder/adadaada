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

const CoinScript = preload("res://modes/tower/coin_drop.gd")
const MONSTER_DIR := "res://modes/tower/monsters"
const MONSTER_COUNT := 6
const MAX_MONSTERS := 7
const BOSS_JSON := "res://characters/_deidara/deidara.json"
const BOSS_GD := "res://characters/_deidara/deidara.gd"

# Peluang drop (persen). Tiap koin diundi sendiri-sendiri.
const DROP_MONSTER := {"shadow": 94.3, "jounin": 2.2, "kage": 0.2}
const DROP_BOSS := {"shadow": 100.0, "jounin": 10.0, "kage": 1.0}

var player = null
var kills := 0            # jumlah musuh dikalahkan di sesi ini
var spawn_t := 1.0
var save_t := 0.0
var paused_menu := false
var game_over := false
var banner_t := 0.0
var tower = null
var over_msg := ""
var map_tex: Texture2D = null
var boss = null
var boss_name := ""
var boss_timer := 0.0
var banner_msg := ""
var monster_entries: Array = []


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

	for i in range(1, MONSTER_COUNT + 1):
		var dir := "%s/monster_%d" % [MONSTER_DIR, i]
		monster_entries.append(Game.load_entry("monster_%d" % i, "%s/monster_%d.json" % [dir, i]))
	_reset_boss_timer()
	banner_msg = "SELAMAT DATANG, %s" % Game.nick.to_upper()
	banner_t = 2.5


## Bos muncul di waktu yang sangat acak (rata-rata sekitar 1,5 menit, bisa cepat bisa sangat lama).
func _reset_boss_timer() -> void:
	boss_timer = clampf(-log(maxf(randf(), 0.0001)) * 90.0, 12.0, 600.0)


func _process(delta: float) -> void:
	banner_t = maxf(0.0, banner_t - delta)
	if game_over:
		return
	# simpan otomatis tiap 10 detik
	save_t += delta
	if save_t >= 10.0:
		save_t = 0.0
		Game.save_profile()
	# musuh muncul terus-menerus (tanpa wave), jumlah di lapangan dibatasi
	spawn_t -= delta
	if spawn_t <= 0.0:
		spawn_t = randf_range(1.5, 3.5)
		if _alive_monsters() < MAX_MONSTERS:
			var x := 1230.0 if randf() < 0.5 else 50.0
			_spawn_monster(Vector2(x, randf_range(LANE_MIN, LANE_MAX)))
	if boss != null and not is_instance_valid(boss):
		boss = null
	if boss == null:
		boss_timer -= delta
		if boss_timer <= 0.0:
			_spawn_boss()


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


func _spawn_monster(pos: Vector2):
	var f = _spawn(1, pos, false, Color("a23b3b"), Color("dddddd"))
	var c: Dictionary = monster_entries[randi() % monster_entries.size()]
	Game.apply_entry(f, c)
	f.max_hp = 45.0
	f.hp = f.max_hp
	f.speed = randf_range(110.0, 160.0)
	f.dmg_mult = 0.7
	return f


func _spawn_boss() -> void:
	_reset_boss_timer()
	var e: Dictionary = Game.load_entry("boss", BOSS_JSON, BOSS_GD)
	var side := 1230.0 if randf() < 0.5 else 50.0
	var b = _spawn(1, Vector2(side, randf_range(LANE_MIN, LANE_MAX)), false, e.color, e.accent)
	Game.apply_entry(b, e)
	b.max_hp = 260.0
	b.hp = b.max_hp
	b.dmg_mult = 0.8
	b.ai_mult = 1.2
	b.set_meta("boss", true)
	boss = b
	boss_name = str(e.name)
	banner_msg = "BOS %s MUNCUL!" % boss_name
	banner_t = 2.5


func nick_label() -> String:
	return Game.nick


func _alive_monsters() -> int:
	var n := 0
	for f in get_tree().get_nodes_in_group("fighters"):
		if f.team == 1 and not f.is_dead() and not f.has_meta("boss"):
			n += 1
	return n


## Undi drop koin: tiap jenis diundi sendiri sesuai persentasenya.
func _drop_coins(f, is_boss: bool) -> void:
	var table: Dictionary = DROP_BOSS if is_boss else DROP_MONSTER
	for kind in table:
		if randf() * 100.0 >= float(table[kind]):
			continue
		var amount := 1
		if kind == "shadow":
			amount = 10000 if is_boss else randi_range(100, 1000)
		var c = CoinScript.new()
		c.kind = kind
		c.amount = amount
		c.picker = player
		c.ground_y = f.ground_y
		c.position = f.position + Vector2(0, -40)
		add_child(c)


func _on_tower_destroyed() -> void:
	if not game_over:
		game_over = true
		over_msg = "TOWER HANCUR"


func _on_died(f) -> void:
	if f == player or f.is_player:
		if not game_over:
			game_over = true
			over_msg = "PAHLAWAN GUGUR"
			Game.save_profile()
		return
	if f.team != 1 or game_over:
		return  # hanya musuh yang menjatuhkan koin
	var is_boss: bool = f.has_meta("boss")
	kills += 1
	Game.kills += 1
	_drop_coins(f, is_boss)
	if is_boss:
		banner_msg = "BOS %s TUMBANG!" % boss_name
		banner_t = 2.0


## Menu jeda: Esc / tombol II. Game dihentikan, data disimpan.
func set_pause(on: bool) -> void:
	paused_menu = on
	get_tree().paused = on
	if on:
		Game.save_profile()


func exit_to_menu() -> void:
	Game.save_profile()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://menu.tscn")


func _notification(what: int) -> void:
	# simpan otomatis saat aplikasi ditutup / dipindah ke latar belakang (Android)
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_PREDELETE:
		Game.save_profile()


func _draw() -> void:
	if map_tex != null:
		# gambar peta menutupi layar 1280x720 (dipotong sedikit di kiri-kanan)
		var h := 720.0
		var w := map_tex.get_size().x * h / map_tex.get_size().y
		draw_texture_rect(map_tex, Rect2((1280.0 - w) * 0.5, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, 1280, 720), Color("3d2c2e"))
