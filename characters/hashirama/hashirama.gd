extends "res://scripts/moveset.gd"
## Jurus Hashirama (semua kode jurusnya ada di folder ini; angka di stats pada hashirama.json).
##  S1 : tusukan kayu jarak jauh ke depan
##  S2 : cengkeram musuh, tahan sebentar, lalu banting
##  S3 : panggil gerbang kayu (Mon) yang mengikat musuh sehingga tidak bisa bergerak
##  ULT: pukulan raksasa yang membunuh musuh di jangkauan

const RootSummon = preload("res://scripts/root_summon.gd")

var _stage := 0
var _victim = null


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


# ---- S2: cengkeram + banting ----------------------------------------------
func _update_grab(t: float, dur: float) -> void:
	if _stage == 0 and t >= dur * 0.35:
		_stage = 1
		_victim = try_grab(float(f.stat("skill2_reach", 380.0)))
		f.holding = _victim != null
	elif _stage == 1 and t >= dur * 0.85:
		_stage = 2
		if _victim != null and is_instance_valid(_victim) and _victim.is_grabbed():
			_victim._drain(float(f.stat("skill2_slam_damage", 40.0)) * f.dmg_mult)
			if not _victim.is_dead():
				_victim.release_grab()
				_victim.launch(Vector2(f.facing * 320.0, -300.0))
		f.holding = false


func grab_hold_position() -> Vector2:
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
		g.root_time = float(f.stat("skill3_root", 3.0))
		g.position = Vector2(clampf(x, 80.0, 1200.0), y)
		f.get_parent().add_child(g)


# ---- ULTIMATE: pukulan maut ---------------------------------------------------
func ult_cost() -> float:
	return float(f.stat("ultimate_cost", 100.0))


func ult_duration() -> float:
	return float(f.stat("ultimate_duration", 2.4))


func ult_ai_range() -> Vector2:
	return Vector2(100.0, float(f.stat("ultimate_reach", 550.0)))


func ult_start() -> void:
	_stage = 0


func ult_update(t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	if _stage == 0 and t >= ult_duration() * 0.6:
		_stage = 1
		f.do_hit(float(f.stat("ultimate_damage", 9999.0)), float(f.stat("ultimate_reach", 550.0)), true)
	return t >= ult_duration()
