extends "res://scripts/moveset.gd"
## Jurus Minato (semua kode jurusnya ada di folder ini; angka di stats pada minato.json).
##  S1 : lempar kunai penanda jauh ke belakang, lalu berteleportasi ke sana (kabur)
##  S2 : rasengan, musuh terlempar ke depan (masih bisa dipukul), kunai memburu musuh
##       dan Minato berteleportasi ke kunai itu
##  S3 : teleportasi menebas musuh dari seberang
##  ULT: teleportasi ke musuh lalu rentetan serangan, ditutup pukulan pelempar

const Homing = preload("res://scripts/homing_projectile.gd")
const KunaiScript = preload("res://scripts/teleport_kunai.gd")

var _stage := 0
var _victim = null
var _hits := 0


func skill_cost(kind: int) -> float:
	return float(f.stat("skill%d_cost" % kind, [0, 20.0, 40.0, 50.0][kind]))


func skill_cooldown(kind: int) -> float:
	return [0.0, 3.0, 5.0, 6.0][kind]


func skill_duration(kind: int) -> float:
	return float(f.stat("skill%d_duration" % kind, [0.0, 0.7, 1.1, 1.6][kind]))


func skill_ai_range(kind: int) -> Vector2:
	return [Vector2.ZERO, Vector2(0.0, 220.0), Vector2(60.0, 220.0), Vector2(150.0, 600.0)][kind]


func skill_start(_kind: int) -> void:
	_stage = 0
	_victim = null


func skill_update(kind: int, t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	var dur := skill_duration(kind)
	match kind:
		1: _update_throw(t, dur)
		2: _update_rasengan(t, dur)
		3: _update_slash(t, dur)
	return t >= dur


# ---- S1: kunai penanda untuk kabur --------------------------------------
func _update_throw(t: float, dur: float) -> void:
	if _stage == 0 and t >= dur * 0.45:
		_stage = 1
		var e = nearest_enemy()
		var dir: int = -f.facing  # default: ke belakang
		if e != null:
			dir = -1 if e.position.x > f.position.x else 1  # menjauhi musuh
		var x := clampf(f.position.x + dir * float(f.stat("skill1_distance", 520.0)), 60.0, 1220.0)
		var k := KunaiScript.new()
		k.owner_f = f
		k.textures = fx_prefix("HiraishinMark_Move_01")
		k.sprite_scale = float(f.stat("kunai_scale", 2.0))
		k.start = f.position + Vector2(dir * 30.0, -50.0)
		k.target = Vector2(x, f.position.y - 50.0)
		k.land_pos = Vector2(x, f.position.y)
		k.speed = float(f.stat("skill1_speed", 1800.0))
		f.get_parent().add_child(k)


# ---- S2: rasengan + kunai pemburu ---------------------------------------
func _update_rasengan(t: float, dur: float) -> void:
	if _stage == 0 and t >= dur * 0.55:
		_stage = 1
		var hit: Array = f.do_hit_launch(float(f.stat("skill2_damage", 70.0)), 120.0,
				float(f.stat("skill2_launch_x", 520.0)), float(f.stat("skill2_launch_y", -380.0)))
		_victim = hit[0] if not hit.is_empty() else nearest_enemy(700.0)
	elif _stage == 1 and t >= dur * 0.75:
		_stage = 2
		if _victim != null and is_instance_valid(_victim) and not _victim.is_dead():
			_spawn_chasing_kunai(_victim)


func _spawn_chasing_kunai(victim) -> void:
	var p := Homing.new()
	p.team = f.team
	p.owner_f = f
	p.target = victim
	p.damage = float(f.stat("skill2_kunai_damage", 25.0)) * f.dmg_mult
	p.textures = fx_prefix("SpcKunai_Move_")
	p.sprite_scale = float(f.stat("kunai_scale", 2.0))
	p.face_velocity = true
	p.fps = 16.0
	p.speed = float(f.stat("skill2_kunai_speed", 1100.0))
	p.turn_rate = 12.0
	p.hover_time = 0.05
	p.hover_vel = Vector2(f.facing * 80.0, -40.0)
	p.knockdown = false
	p.teleport_owner = true
	p.position = f.position + Vector2(f.facing * 40.0, -60.0)
	f.get_parent().add_child(p)


# ---- S3: teleportasi menebas --------------------------------------------
func _update_slash(t: float, dur: float) -> void:
	if _stage == 0 and t >= dur * 0.4:
		_stage = 1
		var e = nearest_enemy(float(f.stat("skill3_range", 600.0)))
		if e != null:
			var side := 1.0 if e.position.x >= f.position.x else -1.0
			fx_flash(f.position)
			f.teleport_to(Vector2(e.position.x + side * 70.0, e.position.y), int(-side))
	elif _stage == 1 and t >= dur * 0.6:
		_stage = 2
		f.do_hit(float(f.stat("skill3_damage", 70.0)), 130.0, true)


# ---- ULTIMATE ------------------------------------------------------------
func ult_cost() -> float:
	return float(f.stat("ultimate_cost", 100.0))


func ult_duration() -> float:
	return float(f.stat("ultimate_duration", 1.8))


func ult_ai_range() -> Vector2:
	return Vector2(100.0, float(f.stat("ultimate_range", 700.0)))


func ult_start() -> void:
	_stage = 0
	_hits = 0


func ult_update(t: float, _delta: float) -> bool:
	var dur := ult_duration()
	if _stage == 0 and t >= dur * 0.25:
		_stage = 1
		var e = nearest_enemy(float(f.stat("ultimate_range", 700.0)))
		if e != null:
			var side := 1.0 if e.position.x >= f.position.x else -1.0
			fx_flash(f.position)
			f.teleport_to(Vector2(e.position.x - side * 80.0, e.position.y), int(side))
	if _stage == 1:
		var n := int(f.stat("ultimate_hits", 4))
		# rentetan pukulan merata antara 40% dan 70% animasi
		while _hits < n and t >= dur * (0.4 + 0.3 * float(_hits) / float(maxi(n, 1))):
			f.do_hit(float(f.stat("ultimate_hit_damage", 30.0)), 150.0, false)
			_hits += 1
		if _hits >= n and t >= dur * 0.85:
			_stage = 2
			f.do_hit_launch(float(f.stat("ultimate_final_damage", 90.0)), 170.0, 600.0, -450.0)
	return t >= dur
