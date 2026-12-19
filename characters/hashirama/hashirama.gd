extends "res://scripts/moveset.gd"
## Jurus Hashirama (semua kode jurusnya ada di folder ini; angka di stats pada hashirama.json).
##  S1 : tusukan kayu jarak jauh ke depan
##  S2 : cengkeram musuh, tahan sebentar, lalu banting
##  S3 : panggil gerbang kayu (Mon) yang mengikat musuh sehingga tidak bisa bergerak
##  ULT: pukulan raksasa yang membunuh musuh di jangkauan

const RootSummon = preload("res://scripts/root_summon.gd")

var _stage := 0
var _victim = null
var _tick_t := 0.0
var _ticks_left := 0
var _per_hit := 0.0


func skill_cost(kind: int) -> float:
	return float(f.stat("skill%d_cost" % kind, [0, 25.0, 40.0, 45.0][kind]))


func skill_cooldown(kind: int) -> float:
	return [0.0, 2.0, 5.0, 8.0][kind]


func skill_duration(kind: int) -> float:
	return float(f.stat("skill%d_duration" % kind, [0.0, 1.2, 1.9, 0.9][kind]))


func skill_ai_range(kind: int) -> Vector2:
	return [Vector2.ZERO, Vector2(80.0, 330.0), Vector2(100.0, 380.0), Vector2(150.0, 700.0)][kind]


func skill_start(_kind: int) -> void:
	_stage = 0
	_victim = null
	f.holding = false


func skill_update(kind: int, t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	var dur := skill_duration(kind)
	match kind:
		1: _update_thrust(t, dur)
		2: _update_grab(t, dur)
		3: _update_gate(t, dur)
	if t >= dur:
		f.holding = false
		return true
	return false


# ---- S1: tusukan kayu ---------------------------------------------------
func _update_thrust(t: float, dur: float) -> void:
	if _stage == 0 and t >= dur * 0.55:
		_stage = 1
		f.do_hit(float(f.stat("skill1_damage", 60.0)), float(f.stat("skill1_reach", 330.0)), false)
		for i in range(3):
			fx_later(i * 0.08, f.position + Vector2(f.facing * (140.0 + i * 140.0), -40.0), "smk_", {"fps": 14.0, "scale": 2.0})


# ---- S2: cengkeram + banting ----------------------------------------------
func _update_grab(t: float, dur: float) -> void:
	if _stage == 0 and t >= dur * 0.35:
		_stage = 1
		_victim = try_grab(float(f.stat("skill2_reach", 380.0)))
		f.holding = _victim != null
		if _victim != null:
			fx_play(_victim.position + Vector2(0, -80), "Kagura_", {"fps": 14.0, "scale": 3.0})
	elif _stage == 1 and t >= dur * 0.85:
		_stage = 2
		if _victim != null and is_instance_valid(_victim) and _victim.is_grabbed():
			fx_play(_victim.position + Vector2(0, -20), "bottom_damage_", {"fps": 18.0, "scale": 2.4})
			fx_play(_victim.position + Vector2(0, -30), "smk_", {"fps": 14.0, "scale": 2.2})
			_victim._drain(float(f.stat("skill2_slam_damage", 40.0)) * f.dmg_mult)
			if not _victim.is_dead():
				_victim.release_grab()
				_victim.launch(Vector2(f.facing * 320.0, -300.0))
		f.holding = false


func grab_hold_position() -> Vector2:
	if f.state == f.S.ULT:
		return _ult_hold()
	return f.position + Vector2(f.facing * float(f.stat("skill2_hold_distance", 230.0)), -float(f.stat("skill2_lift", 30.0)))


func grab_drain() -> float:
	return 0.0


# ---- S3: gerbang pengikat ---------------------------------------------------
func _update_gate(t: float, dur: float) -> void:
	if _stage == 0 and t >= dur * 0.55:
		_stage = 1
		var e = nearest_enemy(float(f.stat("skill3_range", 700.0)))
		var x: float = e.position.x if e != null else f.position.x + f.facing * 300.0
		var y: float = e.position.y if e != null else f.position.y
		var g := RootSummon.new()
		g.team = f.team
		g.owner_f = f
		g.textures = fx_prefix("Hashirama_Mon_")
		g.sprite_scale = float(f.stat("gate_scale", 1.2))
		g.width = float(f.stat("skill3_width", 260.0))
		g.fps = float(f.stat("gate_fps", 14.0))
		g.hit_frame = 4  # musuh terikat saat gerbang mendarat
		g.sink = float(f.stat("gate_sink", 30.0))
		g.root_time = float(f.stat("skill3_root", 3.0))
		g.position = Vector2(clampf(x, 80.0, 1200.0), y)
		f.get_parent().add_child(g)
		fx_later(0.3, g.position + Vector2(0, -50), "smk_", {"fps": 12.0, "scale": 3.4})


# ---- ULTIMATE: pukulan maut ---------------------------------------------------
func ult_cost() -> float:
	return float(f.stat("ultimate_cost", 100.0))


func ult_duration() -> float:
	return float(f.stat("ultimate_duration", 2.4))


func ult_ai_range() -> Vector2:
	return Vector2(100.0, float(f.stat("ultimate_reach", 550.0)))


func ult_start() -> void:
	_stage = 0
	_victim = null
	_tick_t = 0.0
	_ticks_left = 0
	f.holding = false
	fx_play(f.position + Vector2(0, -20), "Bagua", {"duration": ult_duration() * 0.8, "scale": 2.6})


## Fase: summon (0-38%) -> musuh dicengkeram -> pukulan bertubi (42-78%) -> pukulan terakhir mematikan.
func ult_update(t: float, delta: float) -> bool:
	f.velocity.x = 0.0
	var dur := ult_duration()
	var k := t / dur
	if _stage == 0 and k >= 0.38:
		_stage = 1
		_victim = try_grab(float(f.stat("ultimate_reach", 550.0)))
		f.holding = _victim != null
		if _victim == null:
			# tidak ada yang bisa dicengkeram: pukulan biasa di jangkauan
			f.do_hit(float(f.stat("ultimate_damage", 9999.0)), float(f.stat("ultimate_reach", 550.0)), true)
			_stage = 3
		else:
			var n := int(f.stat("ultimate_hits", 12))
			_ticks_left = n
			_per_hit = maxf(_victim.hp, 1.0) / float(maxi(n - 1, 1))
	if _stage == 1 and k >= 0.42:
		if _victim == null or not is_instance_valid(_victim) or _victim.is_dead():
			_stage = 3
		else:
			_tick_t -= delta
			if _tick_t <= 0.0 and _ticks_left > 0:
				_tick_t = (0.78 - 0.42) * dur / float(maxi(int(f.stat("ultimate_hits", 12)), 1))
				_ticks_left -= 1
				hit_fx(_victim.position + Vector2(randf_range(-30.0, 30.0), randf_range(-100.0, -20.0)), "red_damge_", 2.6)
				# pukulan terakhir selalu mematikan
				_victim._drain(9999.0 if _ticks_left == 0 else _per_hit)
				if _ticks_left == 0:
					_stage = 3
	if k >= 1.0:
		if _victim != null and is_instance_valid(_victim) and not _victim.is_dead() and _victim.is_grabbed():
			_victim._drain(9999.0)
		f.holding = false
	return k >= 1.0


## Selama ultimate korban ditahan di depan Hashirama (jarak kepalan raksasa).
func _ult_hold() -> Vector2:
	return f.position + Vector2(f.facing * float(f.stat("ultimate_hold_distance", 280.0)), -float(f.stat("ultimate_lift", 20.0)))
