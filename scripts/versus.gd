extends Node2D
## Mode 1 vs 1 gaya MUGEN: ronde terbaik dari 3, timer 60 detik, lawan CPU.

const FighterScript = preload("res://scripts/fighter.gd")
const ProjectileScript = preload("res://scripts/projectile.gd")
const HomingScript = preload("res://scripts/homing_projectile.gd")
const PillarScript = preload("res://scripts/pillar.gd")
const ChaserScript = preload("res://scripts/chaser.gd")
const HudScript = preload("res://scripts/vs_hud.gd")
const Game = preload("res://scripts/game.gd")
const JuiceScript = preload("res://scripts/juice.gd")

const ROUND_TIME := 60.0
const WINS_NEEDED := 2
const AI_LEVELS := [0.5, 1.0, 1.8]

var juice = null      # efek rasa pukulan
var backdrop: Node2D = null   # latar pengganti saat impact frame
var p1 = null
var p2 = null
var p1_team: Array = []
var p2_team: Array = []
var round_no := 1
var wins := [0, 0]
var timer := ROUND_TIME
var state := "intro"  # intro, fight, ko, match_over
var state_t := 0.0
var message := ""
var sub_message := ""
var msg_t := 0.0


func _ready() -> void:
	Game.cutins_enabled = true
	Game.setup_input()
	p1_team = Game.player_team()
	p2_team = Game.enemy_team()  # lawan membawa tim acak

	var layer := CanvasLayer.new()
	add_child(layer)
	backdrop = Node2D.new()
	backdrop.draw.connect(func(): juice.draw_backdrop(backdrop))
	add_child(backdrop)
	juice = JuiceScript.new()
	juice.main = self
	juice.z_index = 30
	add_child(juice)

	var hud := HudScript.new()
	hud.main = self
	layer.add_child(hud)

	_start_round()


func _spawn(team: int, pos: Vector2, is_player: bool, members: Array):
	var f = FighterScript.new()
	f.team = team
	f.is_player = is_player
	f.position = pos
	f.facing = 1 if team == 0 else -1
	f.pro = true
	add_child(f)
	f.impact.connect(juice.hit)
	f.set_team(members)
	f.died.connect(_on_died)
	return f


func _clear_round() -> void:
	for f in [p1, p2]:
		if f != null and is_instance_valid(f):
			f.remove_from_group("fighters")
			f.queue_free()
	for c in get_children():
		if c.get_script() in [ProjectileScript, HomingScript, PillarScript, ChaserScript]:
			c.queue_free()


func _start_round() -> void:
	juice.reset()
	_clear_round()
	p1 = _spawn(0, Vector2(380, 600), true, p1_team)
	p2 = _spawn(1, Vector2(900, 600), false, p2_team)
	p2.ai_mult = AI_LEVELS[Game.difficulty]
	if Game.chars().size() == 1:
		p2.modulate = Color("ffb3b3")  # hanya satu karakter: tint merah agar beda dari pemain
	p1.process_mode = Node.PROCESS_MODE_DISABLED
	p2.process_mode = Node.PROCESS_MODE_DISABLED
	timer = ROUND_TIME
	state = "intro"
	state_t = 0.0
	message = "RONDE %d" % round_no
	sub_message = ""


func _process(delta: float) -> void:
	state_t += delta
	match state:
		"intro":
			if state_t >= 1.6:
				p1.process_mode = Node.PROCESS_MODE_INHERIT
				p2.process_mode = Node.PROCESS_MODE_INHERIT
				state = "fight"
				state_t = 0.0
				message = "FIGHT!"
				msg_t = 0.8
		"fight":
			timer = maxf(0.0, timer - delta)
			msg_t -= delta
			if msg_t <= 0.0:
				message = ""
			if timer <= 0.0:
				_timeout()
		"ko":
			if state_t >= 2.4:
				_after_ko()


func _timeout() -> void:
	p1.process_mode = Node.PROCESS_MODE_DISABLED
	p2.process_mode = Node.PROCESS_MODE_DISABLED
	var r1: float = p1.team_frac()
	var r2: float = p2.team_frac()
	var w := -1
	if r1 > r2:
		w = 0
	elif r2 > r1:
		w = 1
	_end_round(w, "WAKTU HABIS" if w >= 0 else "SERI")


func _on_died(f) -> void:
	if state != "fight":
		return
	_end_round(1 if f == p1 else 0, "KO!")


func _end_round(w: int, msg: String) -> void:
	state = "ko"
	state_t = 0.0
	message = msg
	if w >= 0:
		wins[w] += 1
	else:
		wins[0] += 1
		wins[1] += 1
	for c in get_children():
		if c.get_script() in [ProjectileScript, HomingScript, PillarScript, ChaserScript]:
			c.queue_free()


func _after_ko() -> void:
	var a: bool = wins[0] >= WINS_NEEDED
	var b: bool = wins[1] >= WINS_NEEDED
	if a or b:
		state = "match_over"
		state_t = 0.0
		if a and b:
			message = "SERI"
		elif a:
			message = "KAMU MENANG"
		else:
			message = "KAMU KALAH"
		sub_message = "Sentuh layar / tekan tombol apa saja untuk kembali ke menu"
	else:
		round_no += 1
		_start_round()


func _back_to_menu() -> void:
	get_tree().change_scene_to_file("res://menu.tscn")


func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		_back_to_menu()
		return
	if state == "match_over" and state_t > 0.6:
		if (e is InputEventScreenTouch and e.pressed) or (e is InputEventKey and e.pressed):
			_back_to_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back_to_menu()


func _draw() -> void:
	for i in 12:
		var c := Color("1b1f3b").lerp(Color("e07a5f"), float(i) / 11.0)
		draw_rect(Rect2(0, i * 50, 1280, 51), c)
	draw_circle(Vector2(980, 170), 60.0, Color("f4f1de"))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 600), Vector2(160, 420), Vector2(320, 560), Vector2(520, 380), Vector2(760, 580), Vector2(980, 440), Vector2(1280, 600)]), Color("2d2a4a"))
	draw_rect(Rect2(0, 600, 1280, 120), Color("3d2c2e"))
	draw_rect(Rect2(0, 600, 1280, 8), Color("6b4f4f"))
