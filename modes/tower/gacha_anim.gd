extends Control
## Animasi tarikan gacha: duel 1 lawan 1 memakai petarung sungguhan (jurus dan efek aslinya).
##  VS -> kombo -> balasan jurus -> jurus -> ... -> pukulan penentu, lawan terpental -> kilatan
## Bila dapat karakter (`hit`): pemenang duel = karakter yang didapat, dan sebelum jurus pamungkasnya
## layar menggelap dengan sinar emas dan namanya. Ketuk layar untuk melewati.
## Jurus ULT sengaja tidak dipakai (cut-in-nya menghentikan game).

signal finished

const Game = preload("res://scripts/game.gd")
const FighterScript = preload("res://scripts/fighter.gd")
const FxScript = preload("res://scripts/fx.gd")
const StageScript = preload("res://modes/tower/gacha_stage.gd")

const GROUND := 560.0
const ARENA := 9
const CHARGE_LEN := 1.3
const MOVE_LEN := 0.3
const MAX_LEN := 25.0      # pengaman: animasi pasti selesai

var hit := false           # ada karakter di hasil tarikan
var hero_id := ""          # karakter yang didapat (pemenang duel)
var done := false
var t := 0.0
var _stage: Node2D
var _top: Node2D
var _a = null              # pemenang (kiri)
var _b = null              # lawan (kanan)
var _a_name := ""
var _steps: Array = []     # [jenis, pelaku, sasaran, angka]
var _i := 0
var _st := 0.0             # waktu dalam langkah sekarang
var _phase := 0
var _left := 0             # sisa pukulan kombo
var _from := [0.0, 0.0]
var _to := [0.0, 0.0]
var _skill := 0
var _used := {}            # jurus yang sudah dipakai tiap petarung
var _last_hp := {}
var _shake := 0.0
var _dark := false
var _skip_t := -1.0
var _flash := 0.0


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_stage = StageScript.new()
	_stage.z_index = 5      # efek ber-z negatif tetap di depan latar
	add_child(_stage)
	_top = Node2D.new()
	_top.z_index = 60
	_top.draw.connect(_draw_top)
	add_child(_top)
	var pool := _released()
	pool.shuffle()
	var first: String = hero_id if hit and hero_id != "" else (str(pool[0]) if not pool.is_empty() else "")
	pool.erase(first)
	var second: String = str(pool[0]) if not pool.is_empty() else first
	_a = _fighter(first, 0, 420.0)
	_b = _fighter(second, 1, 860.0)
	if _a == null or _b == null:
		return
	_a_name = str(Game.chars()[_a.char_idx].name).to_upper()
	_steps = [["wait", null, null, 0.8], ["combo", _a, _b, 3], ["skill", _b, _a, 0], ["skill", _a, _b, 0]]
	if hit:
		_steps += [["combo", _b, _a, 3], ["charge", _a, _b, CHARGE_LEN], ["skill", _a, _b, 3]]
	else:
		_steps += [["combo", _b, _a, 2], ["skill", _a, _b, 0]]
	_steps += [["finish", _a, _b, 0], ["end", null, null, 0.7]]


## Karakter yang sudah dirilis (ada di salah satu banner).
func _released() -> Array:
	var out: Array = []
	for b in Game.BANNERS:
		for id in b["chars"]:
			if not out.has(str(id)):
				out.append(str(id))
	return out


func _fighter(id: String, team: int, x: float):
	var ci: int = Game.char_index_by_id(id)
	if ci < 0:
		return null
	var f = FighterScript.new()
	f.team = team
	f.arena = ARENA
	f.is_dummy = true        # tanpa AI/input: semua gerakan diatur di sini
	f.no_regen = true
	f.hide_bar = true
	f.position = Vector2(x, GROUND)
	f.ground_y = GROUND
	f.lane_min = GROUND
	f.lane_max = GROUND
	f.facing = 1 if team == 0 else -1
	_stage.add_child(f)
	Game.apply(f, ci)
	f.max_hp = 1000000.0     # tidak ada yang mati di tengah duel
	f.hp = f.max_hp
	_last_hp[f] = f.hp
	return f


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and t > 0.35 and _skip_t < 0.0:
		_skip_t = 0.0


func _finish() -> void:
	if not done:
		done = true
		finished.emit()


func _process(delta: float) -> void:
	t += delta
	if _skip_t >= 0.0:
		_skip_t += delta
		_flash = clampf(_skip_t / 0.2, 0.0, 1.0)
		if _skip_t >= 0.25:
			_finish()
	elif _i >= _steps.size() or t > MAX_LEN or not is_instance_valid(_a) or not is_instance_valid(_b):
		_finish()
	else:
		_st += delta
		_run(_steps[_i])
	_watch_hits()
	_shake = maxf(0.0, _shake - delta * 45.0)
	_stage.position = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
	queue_redraw()
	_top.queue_redraw()


func _next() -> void:
	_i += 1
	_st = 0.0
	_phase = 0


## Siapkan petarung untuk giliran baru (berdiri, bebas dari cengkeraman/terkapar).
func _reset(f) -> void:
	f.holding = false
	if f.is_grabbed():
		f.release_grab()
	f._set_state(f.S.IDLE)
	f.velocity = Vector2.ZERO
	f.position.y = GROUND
	f.invuln = 0.0
	f.root_t = 0.0
	f.queued = false
	f.prev_left = 0.0
	f.hp = f.max_hp
	f.energy = f.max_energy
	_last_hp[f] = f.hp


## Jalan ke jarak `dist` (pelaku/sasaran tetap di sisi masing-masing). true bila sudah sampai.
func _approach(dist: float) -> bool:
	if _phase == 0:
		_phase = 1
		_st = 0.0
		var pair := [_a, _b]
		for n in 2:
			_reset(pair[n])
			pair[n].facing = 1 if n == 0 else -1
			_from[n] = pair[n].position.x
			_to[n] = 640.0 + (-0.5 if n == 0 else 0.5) * dist
			pair[n].play_preview("walk", MOVE_LEN)
	var k := clampf(_st / MOVE_LEN, 0.0, 1.0)
	_a.position.x = lerpf(_from[0], _to[0], k)
	_b.position.x = lerpf(_from[1], _to[1], k)
	return k >= 1.0


func _pick_skill(f, wanted: int) -> int:
	var usable: Array = []
	for k in [1, 2, 3]:
		if f.moveset.skill_cost(k) < INF:
			usable.append(k)
	if usable.is_empty():
		return 0
	if usable.has(wanted):
		return wanted
	var used: Array = _used.get(f, [])
	var fresh: Array = usable.filter(func(k): return not used.has(k) and k != 3)
	if fresh.is_empty():
		fresh = usable
	return int(fresh[randi() % fresh.size()])


## Jarak yang pas untuk jurus terpilih (tengah-tengah jangkauan CPU-nya).
func _skill_dist(f) -> float:
	var r: Vector2 = f.moveset.skill_ai_range(_skill)
	return clampf((r.x + r.y) * 0.5, 130.0, 520.0)


func _run(step: Array) -> void:
	var kind: String = step[0]
	var who = step[1]
	match kind:
		"wait":
			if _st >= float(step[3]):
				_next()
		"combo":
			if _phase < 2:
				if _approach(120.0):
					_phase = 2
					_left = int(step[3])
					_st = 0.0
			else:
				if who.state == who.S.IDLE:
					if _left > 0:
						_left -= 1
						step[2].invuln = 0.0
						who.prev_left = 0.0
						who._start_attack()
					else:
						_next()
				if _st > 3.0:
					_next()
		"skill":
			if _phase == 0:
				_skill = _pick_skill(who, int(step[3]))
				if _skill == 0:
					_steps[_i] = ["combo", who, step[2], 3]
					return
				_approach(_skill_dist(who))
			elif _phase == 1:
				if _approach(_skill_dist(who)):
					_phase = 2
					_st = 0.0
					var used: Array = _used.get(who, [])
					used.append(_skill)
					_used[who] = used
					who.prev_left = 0.0
					who._start_skill(_skill)
			else:
				var dur: float = who.moveset.skill_duration(_skill)
				# tunggu jurus selesai, beri sedikit jeda supaya efek susulan terlihat
				if (who.state != who.S.SKILL and _st > dur + 0.3) or _st > dur + 0.8:
					_next()
		"charge":
			if _phase == 0:
				_phase = 1
				_reset(_a)
				_reset(_b)
				_dark = true
				_stage.process_mode = Node.PROCESS_MODE_DISABLED   # semua diam sejenak
			elif _st >= float(step[3]):
				_dark = false
				_stage.process_mode = Node.PROCESS_MODE_INHERIT
				_next()
		"finish":
			if _phase < 2:
				if _approach(120.0):
					_phase = 2
					_st = 0.0
					who.prev_left = 0.0
					who.combo = 0
					who._start_attack()
			elif _phase == 2 and _st >= 0.3:
				_phase = 3
				var foe = step[2]
				foe.invuln = 0.0
				foe.launch(Vector2(420.0, -650.0))
				_shake = 22.0
				FxScript.play(_stage, foe.position + Vector2(0, -80), "red_damge_", {"fps": 20.0, "scale": 4.5})
			elif _phase == 3 and _st >= 1.1:
				var foe = step[2]
				foe._set_state(foe.S.DEAD)
				_shake = 18.0
				FxScript.play(_stage, Vector2(foe.position.x, GROUND - 30.0), "bottom_damage_", {"fps": 18.0, "scale": 4.0})
				_next()
		"end":
			_flash = clampf((_st - 0.35) / 0.3, 0.0, 1.0)
			if _st >= float(step[3]):
				_next()


## Guncangan setiap kali ada yang terkena.
func _watch_hits() -> void:
	for f in [_a, _b]:
		if f != null and is_instance_valid(f):
			if f.hp < float(_last_hp.get(f, f.hp)) - 1.0:
				_shake = maxf(_shake, 8.0)
			_last_hp[f] = f.hp


## Latar: langit malam dan lantai; saat bersiap menggelap dengan sinar emas.
func _draw() -> void:
	var sky := Color(0.03, 0.02, 0.05) if _dark else Color(0.08, 0.11, 0.22)
	draw_rect(Rect2(0, 0, 1280, 720), sky)
	if not _dark:
		for i in 4:
			draw_rect(Rect2(0, 300.0 + 65.0 * float(i), 1280, 65), Color(0.35, 0.22, 0.35, 0.10 * float(i + 1)))
		draw_rect(Rect2(0, GROUND, 1280, 720.0 - GROUND), Color(0.14, 0.10, 0.09))
		draw_line(Vector2(0, GROUND), Vector2(1280, GROUND), Color(0.55, 0.42, 0.32), 4.0)
	elif is_instance_valid(_a):
		var c: Vector2 = _a.position + Vector2(0, -100)
		var p := _st / CHARGE_LEN
		for i in 28:
			var ang := float(i) / 28.0 * TAU + t * 1.3
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(c + dir * 110.0, c + dir * (300.0 + 700.0 * p), Color(1.0, 0.8, 0.25, 0.55), 6.0)
		for k in 4:
			var r := 70.0 + 45.0 * float(k) + 14.0 * sin(t * 16.0 + float(k))
			draw_circle(c, r, Color(1.0, 0.75, 0.2, 0.16))


## Lapisan atas: tulisan VS, nama karakter, dan kilatan.
func _draw_top() -> void:
	var font := ThemeDB.fallback_font
	if t < 0.8:
		var a := clampf(t * 3.0, 0.0, 1.0) * clampf((0.8 - t) * 4.0, 0.0, 1.0)
		_top.draw_string_outline(font, Vector2(0, 240), "VS", HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 110, 16, Color(0.3, 0.05, 0.05, a))
		_top.draw_string(font, Vector2(0, 240), "VS", HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 110, Color(1.0, 0.82, 0.3, a))
	if _dark:
		var p := clampf(_st / 0.25, 0.0, 1.0)
		var y := 150.0 - 40.0 * (1.0 - p)
		_top.draw_string_outline(font, Vector2(0, y), _a_name, HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 76, 14, Color(0.35, 0.15, 0.0, p))
		_top.draw_string(font, Vector2(0, y), _a_name, HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 76, Color(1.0, 0.85, 0.35, p))
	_top.draw_string(font, Vector2(0, 700), "Ketuk untuk melewati", HORIZONTAL_ALIGNMENT_CENTER, 1280.0, 18, Color(1, 1, 1, 0.4))
	if _flash > 0.0:
		var col := Color(1.0, 0.9, 0.55) if hit else Color(1, 1, 1)
		_top.draw_rect(Rect2(0, 0, 1280, 720), Color(col, _flash))
