extends Control
## Animasi tarikan gacha: duel 1 lawan 1 memakai sprite karakter game (tanpa gambar baru).
##  ancang-ancang -> saling menerjang -> adu pukul -> lawan terlempar -> dikejar ke udara -> dibanting -> kilatan
## Bila dapat karakter (`hit`): pemenang duel = karakter yang didapat. Setelah adu pukul latar menggelap, aura emas dan
## namanya muncul, lalu dia memakai ULTIMATE-nya (petarung sungguhan, efek asli) sebagai penutup.
## Tanpa karakter: duel biasa dengan petarung acak. Ketuk layar untuk melewati.

signal finished

const Game = preload("res://scripts/game.gd")
const SkinScript = preload("res://scripts/skin_sprite.gd")
const FxScript = preload("res://scripts/fx.gd")
const FighterScript = preload("res://scripts/fighter.gd")
const StageScript = preload("res://modes/tower/gacha_stage.gd")

const GROUND := 560.0
const LEFT_X := 330.0
const RIGHT_X := 950.0
const HEIGHT := 210.0      # tinggi petarung di layar
const EX_START := 1.3      # awal adu pukul
const EX_STEP := 0.36
const EX_HITS := 5
const CHARGE_AT := 2.38   # setelah tiga pukulan: ultimate disiapkan (hanya bila dapat karakter)
# lama ultimate di layar (detik) bila tidak mengikuti ult_duration()
const ULT_WINDOW := {"hiruzen": 3.2, "madara": 3.2}
const CHARGE_LEN := 0.8
const END := 5.7

var hit := false           # ada karakter di hasil tarikan
var hero_id := ""          # karakter yang didapat (pemenang duel)
var t := 0.0
var done := false
var _stage: Node2D
var _top: Node2D
var _a := {}               # pemenang (kiri): {"holder", "skin", "name"}
var _b := {}               # lawan (kanan)
var _events := 0           # jumlah kejadian (percikan) yang sudah diputar
var _shake := 0.0
var _sig_stage: Node2D = null   # panggung ultimate
var _sig_a = null
var _sig_b = null
var _sig_len := 2.8             # lama ultimate (diisi sesuai karakter)
var _sig_followup := false      # pukulan susulan setelah ultimate berubah wujud (Susanoo)
var _cutins_before := false
var _sig_done := false          # lawan sudah terpental
var _skipped := false


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_stage = Node2D.new()
	add_child(_stage)
	_top = Node2D.new()
	_top.z_index = 30   # di atas percikan (z 20)
	_top.draw.connect(_draw_top)
	add_child(_top)
	var pool := _released()
	pool.shuffle()
	var first: String = hero_id if hit and hero_id != "" else (pool[0] if not pool.is_empty() else "")
	pool.erase(first)
	var second: String = pool[0] if not pool.is_empty() else first
	_a = _fighter(first)
	_b = _fighter(second)


## Karakter yang sudah dirilis (ada di salah satu banner).
func _released() -> Array:
	var out: Array = []
	for b in Game.BANNERS:
		for id in b["chars"]:
			if not out.has(str(id)):
				out.append(str(id))
	return out


func _fighter(id: String) -> Dictionary:
	var ci: int = Game.char_index_by_id(id)
	if ci < 0 or str(Game.chars()[ci].json) == "":
		return {}
	var sk = SkinScript.new()
	if not sk.setup(str(Game.chars()[ci].json)):
		sk.free()
		return {}
	var holder := Node2D.new()
	holder.add_child(sk)
	_stage.add_child(holder)
	sk.pose("idle", 0.0, -1.0, 1, false)
	var k: float = clampf(HEIGHT / maxf(float(sk.display_height), 1.0), 0.3, 3.0)
	holder.scale = Vector2(k, k)
	return {"holder": holder, "skin": sk, "id": id, "name": str(Game.chars()[ci].name).to_upper()}


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	var last := _end() - 0.35
	if mb != null and mb.pressed and t > 0.35 and t < last:
		t = last
		_skipped = true
		_events = 99   # percikan yang dilewati tidak diputar


func _end() -> float:
	if hit:
		return CHARGE_AT + CHARGE_LEN + _sig_len + 0.35
	return END


## Waktu koreografi: berhenti sejenak di CHARGE_AT selama jurus disiapkan.
func _u() -> float:
	if not hit:
		return t
	return minf(t, CHARGE_AT)   # setelah itu diambil alih ultimate


func _charging() -> bool:
	return hit and t >= CHARGE_AT and t < CHARGE_AT + CHARGE_LEN


func _ease(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


func _pose(f: Dictionary, pos: Vector2, anim: String, at: float, dur: float, facing: int) -> void:
	if f.is_empty():
		return
	f["holder"].position = pos
	f["skin"].pose(anim, maxf(at, 0.0), dur, facing, false)


func _process(delta: float) -> void:
	t += delta
	var u := _u()
	_move(u)
	_sparks(u)
	_signature()
	_shake = maxf(0.0, _shake - delta * 45.0)
	_stage.position = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	if _sig_stage != null:
		_sig_stage.position = _stage.position
	queue_redraw()
	_top.queue_redraw()
	if t >= _end() and not done:
		done = true
		finished.emit()


## Setelah layar gelap: ganti dua sprite duel dengan petarung sungguhan, jalankan ULTIMATE, lalu lawan terpental.
func _signature() -> void:
	if not hit or _skipped or t < CHARGE_AT + CHARGE_LEN:
		return
	if _sig_stage == null:
		_start_signature()
		return
	if _sig_followup and is_instance_valid(_sig_a) and _sig_a.state == _sig_a.S.IDLE:
		_sig_followup = false
		_sig_a._start_attack()   # memunculkan tebasan Susanoo
	if not _sig_done and t >= _end() - 0.6:
		_sig_done = true
		if is_instance_valid(_sig_a) and _sig_a.state == _sig_a.S.ULT:
			_sig_a._end_ult()    # lepas cengkeraman bila ultimate masih berjalan
		if is_instance_valid(_sig_b) and not _sig_b.is_dead():
			_sig_b.holding = false
			_sig_b.invuln = 0.0
			_sig_b.launch(Vector2(420.0, -650.0))
			_shake = 22.0
			FxScript.play(_sig_stage, _sig_b.position + Vector2(0, -80), "red_damge_", {"fps": 20.0, "scale": 4.5})


func _start_signature() -> void:
	_cutins_before = Game.cutins_enabled
	Game.cutins_enabled = false   # cut-in bisa menjeda game
	_sig_stage = StageScript.new()
	_sig_stage.z_index = 5
	add_child(_sig_stage)
	_sig_a = _real_fighter(hero_id, 0)
	_sig_b = _real_fighter(str(_b.get("id", "naruto")), 1)
	if _sig_a == null or _sig_b == null:
		_skipped = true
		t = _end() - 0.35
		return
	_stage.visible = false
	var r: Vector2 = _sig_a.moveset.ult_ai_range()
	var dist := clampf((r.x + r.y) * 0.5, 180.0, 450.0)
	_sig_a.position.x = 640.0 - dist * 0.5
	_sig_b.position.x = 640.0 + dist * 0.5
	if _sig_a.moveset.ult_cost() < INF:
		_sig_len = float(ULT_WINDOW.get(hero_id, clampf(float(_sig_a.moveset.ult_duration()) + 0.4, 2.0, 4.0)))
		_sig_followup = hero_id == "madara"
		_sig_a._start_ult()


func _exit_tree() -> void:
	if _sig_stage != null:
		Game.cutins_enabled = _cutins_before


func _real_fighter(id: String, team: int):
	var ci: int = Game.char_index_by_id(id)
	if ci < 0:
		return null
	var f = FighterScript.new()
	f.team = team
	f.arena = 9
	f.is_dummy = true        # tanpa AI/input
	f.no_regen = true
	f.hide_bar = true
	f.position = Vector2(640.0, GROUND)
	f.ground_y = GROUND
	f.lane_min = GROUND
	f.lane_max = GROUND
	f.facing = 1 if team == 0 else -1
	_sig_stage.add_child(f)
	Game.apply(f, ci)
	f.max_hp = 1000000.0     # tidak boleh mati (mati memicu cut-in)
	f.hp = f.max_hp
	f.energy = f.max_energy
	return f


## Posisi dan animasi kedua petarung pada waktu koreografi `u`.
func _move(u: float) -> void:
	var a_near := 565.0
	var b_near := 715.0
	if u < 0.9:
		_pose(_a, Vector2(LEFT_X, GROUND), "idle", t, -1.0, 1)
		_pose(_b, Vector2(RIGHT_X, GROUND), "idle", t, -1.0, -1)
	elif u < EX_START:
		var k := _ease(0.9, EX_START, u)
		_pose(_a, Vector2(lerpf(LEFT_X, a_near, k), GROUND), "walk", t, -1.0, 1)
		_pose(_b, Vector2(lerpf(RIGHT_X, b_near, k), GROUND), "walk", t, -1.0, -1)
	elif u < EX_START + EX_STEP * EX_HITS:
		var i := int((u - EX_START) / EX_STEP)
		var lt := u - EX_START - float(i) * EX_STEP
		var push := float(i) * 14.0     # pemenang makin mendesak lawan
		var a_turn := i % 2 == 0
		_pose(_a, Vector2(a_near + push, GROUND), "attack1" if a_turn else "hurt", lt, EX_STEP, 1)
		_pose(_b, Vector2(b_near + push, GROUND), "hurt" if a_turn else "attack1", lt, EX_STEP, -1)
	elif u < 3.55:
		var k := _ease(3.1, 3.55, u)
		_pose(_a, Vector2(635.0, GROUND), "attack1", u - 3.1, 0.45, 1)
		_pose(_b, Vector2(lerpf(785.0, 880.0, k), lerpf(GROUND, 250.0, k)), "down", u - 3.1, 0.9, -1)
	elif u < 4.0:
		var k := _ease(3.55, 4.0, u)
		var arc := Vector2(lerpf(635.0, 790.0, k), lerpf(GROUND, 260.0, k) - sin(k * PI) * 70.0)
		_pose(_a, arc, "jump", u - 3.55, -1.0, 1)
		_pose(_b, Vector2(880.0, 250.0), "down", 0.5, 0.9, -1)
	elif u < 4.4:
		_pose(_a, Vector2(790.0, 260.0), "skill1" if hit else "attack1", u - 4.0, 0.4, 1)
		_pose(_b, Vector2(880.0, 250.0), "hurt", u - 4.0, 0.4, -1)
	elif u < 4.7:
		var k := (u - 4.4) / 0.3
		_pose(_a, Vector2(790.0, lerpf(260.0, 330.0, k)), "jump", u, -1.0, 1)
		_pose(_b, Vector2(lerpf(880.0, 990.0, k), lerpf(250.0, GROUND, k * k)), "down", u - 4.4, 0.6, -1)
	else:
		var k := _ease(4.7, 5.05, u)
		_pose(_a, Vector2(lerpf(790.0, 560.0, k), lerpf(330.0, GROUND, k)), "jump" if k < 1.0 else "idle", t, -1.0, 1)
		_pose(_b, Vector2(990.0, GROUND), "dead", u - 4.7, 0.5, -1)


## Percikan dan guncangan pada saat pukulan mengenai.
func _sparks(u: float) -> void:
	var list: Array = []
	for i in EX_HITS:
		var side := 1.0 if i % 2 == 0 else -1.0
		list.append([EX_START + EX_STEP * (float(i) + 0.5), Vector2(640.0 + side * 45.0 + float(i) * 14.0, GROUND - 110.0),
				"red_damge_" if side > 0.0 else "blue_damge_", 2.6, 7.0])
	list.append([3.2, Vector2(735.0, GROUND - 100.0), "red_damge_", 3.4, 14.0])
	list.append([4.15, Vector2(850.0, 170.0), "red_damge_", 4.0, 18.0])
	list.append([4.7, Vector2(990.0, GROUND - 30.0), "bottom_damage_", 4.2, 26.0])
	while _events < list.size() and u >= float(list[_events][0]):
		var e: Array = list[_events]
		_events += 1
		_shake = float(e[4])
		FxScript.play(_stage, e[1], str(e[2]), {"fps": 20.0, "scale": float(e[3])})


## Latar: langit malam, lantai, dan garis kecepatan; saat jurus pamungkas menggelap dengan sinar emas.
func _draw() -> void:
	var dark := _charging()
	var sky := Color(0.03, 0.02, 0.05) if dark else Color(0.08, 0.11, 0.22)
	draw_rect(Rect2(0, 0, 1280, 720), sky)
	if not dark:
		for i in 4:
			draw_rect(Rect2(0, 300.0 + 65.0 * float(i), 1280, 65), Color(0.35, 0.22, 0.35, 0.10 * float(i + 1)))
		draw_rect(Rect2(0, GROUND, 1280, 720.0 - GROUND), Color(0.14, 0.10, 0.09))
		draw_line(Vector2(0, GROUND), Vector2(1280, GROUND), Color(0.55, 0.42, 0.32), 4.0)
	var u := _u()
	if u >= EX_START and u < 3.1 and not (hit and t >= CHARGE_AT):
		for i in 14:
			var y := 90.0 + fposmod(float(i) * 97.0, 440.0)
			var x := fposmod(float(i) * 311.0 + t * 2400.0, 1700.0) - 300.0
			draw_line(Vector2(x, y), Vector2(x + 160.0, y), Color(1, 1, 1, 0.12), 3.0)
	if dark and not _a.is_empty():
		var c: Vector2 = _a["holder"].position + Vector2(0, -HEIGHT * 0.5)
		var p := (t - CHARGE_AT) / CHARGE_LEN
		for i in 28:
			var ang := float(i) / 28.0 * TAU + t * 1.3
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(c + dir * 110.0, c + dir * (300.0 + 700.0 * p), Color(1.0, 0.8, 0.25, 0.55), 6.0)
		for k in 4:
			var r := 70.0 + 45.0 * float(k) + 14.0 * sin(t * 16.0 + float(k))
			draw_circle(c, r, Color(1.0, 0.75, 0.2, 0.16))


## Lapisan atas: tulisan VS, nama karakter, dan kilatan putih.
func _draw_top() -> void:
	var font := ThemeDB.fallback_font
	var u := _u()
	if u < 0.9:
		var a := clampf(u * 3.0, 0.0, 1.0) * clampf((0.9 - u) * 4.0, 0.0, 1.0)
		_top.draw_string_outline(font, Vector2(0, 240), "VS", HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 110, 16, Color(0.3, 0.05, 0.05, a))
		_top.draw_string(font, Vector2(0, 240), "VS", HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 110, Color(1.0, 0.82, 0.3, a))
	if _charging() and not _a.is_empty():
		var p := clampf((t - CHARGE_AT) / 0.25, 0.0, 1.0)
		var y := 150.0 - 40.0 * (1.0 - p)
		_top.draw_string_outline(font, Vector2(0, y), str(_a["name"]), HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 76, 14, Color(0.35, 0.15, 0.0, p))
		_top.draw_string(font, Vector2(0, y), str(_a["name"]), HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 76, Color(1.0, 0.85, 0.35, p))
	_top.draw_string(font, Vector2(0, 700), "Ketuk untuk melewati", HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 18, Color(1, 1, 1, 0.4))
	# kilatan: kecil saat hantaman, penuh di akhir
	var flash := 0.0
	if u >= 4.7 and u < 4.95:
		flash = (4.95 - u) * 3.0
	if hit and not _skipped:   # kilatan singkat saat berganti ke ultimate
		var since := t - (CHARGE_AT + CHARGE_LEN)
		if since >= 0.0 and since < 0.2:
			flash = maxf(flash, 1.0 - since * 5.0)
	flash = maxf(flash, clampf((t - (_end() - 0.35)) / 0.3, 0.0, 1.0))
	if flash > 0.0:
		var col := Color(1.0, 0.9, 0.55) if hit else Color(1, 1, 1)
		_top.draw_rect(Rect2(0, 0, 1280, 720), Color(col, flash))
