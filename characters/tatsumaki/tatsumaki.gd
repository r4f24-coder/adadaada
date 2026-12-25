extends "res://scripts/moveset.gd"
## Jurus Tatsumaki (angka di stats pada tatsumaki.json).
##  S1 : sinar psikis, ring hijau di tangan lalu sinar mengejar musuh
##  S2 : serbuan kombo, melesat ke musuh terdekat, pukulan beruntun, ditutup gelombang yang menjatuhkan
##  S3 : perisai bola hijau dan tiga pusaran angin berurutan di depan
##  ULT: bersedekap, mengangkat tangan, meteor api jatuh di posisi musuh lalu meledak besar

const Homing = preload("res://scripts/homing_projectile.gd")
const PillarScript = preload("res://scripts/pillar.gd")
const UltFx = preload("res://characters/tatsumaki/ult_fx.gd")

var _stage := 0
var _target = null
var _spot := Vector2.ZERO


## Daftar tekstur: prefix tanpa "LongJuan_", nomor 3 digit a..b.
func _seq(prefix: String, a: int, b: int) -> Array:
	var names: Array = []
	for i in range(a, b + 1):
		names.append("LongJuan_%s%03d" % [prefix, i])
	return fx_tex(names)


func skill_cost(kind: int) -> float:
	return float(f.stat("skill%d_cost" % kind, [0, 25.0, 35.0, 45.0][kind]))


func skill_cooldown(kind: int) -> float:
	return [0.0, 3.0, 6.0, 8.0][kind]


func skill_duration(kind: int) -> float:
	return float(f.stat("skill%d_duration" % kind, [0.0, 1.4, 1.6, 1.3][kind]))


func skill_ai_range(kind: int) -> Vector2:
	return [Vector2.ZERO, Vector2(80.0, 700.0), Vector2(60.0, 750.0), Vector2(60.0, 450.0)][kind]


func skill_start(kind: int) -> void:
	_stage = 0
	_target = null
	if kind == 2:
		_target = nearest_enemy(float(f.stat("skill2_target_range", 750.0)))


func skill_update(kind: int, t: float, _delta: float) -> bool:
	var dur := skill_duration(kind)
	var k := t / dur
	match kind:
		1:
			f.velocity.x = 0.0
			_beam(k)
		2:
			_rush(k)
		3:
			f.velocity.x = 0.0
			_wind(k)
	return t >= dur


# ---- S1: sinar psikis --------------------------------------------------------------
func _beam(k: float) -> void:
	var hand: Vector2 = f.position + Vector2(f.facing * 60.0, -95.0)
	if _stage == 0 and k >= 0.12:
		_stage = 1
		fx_play_tex(hand, _seq("Fx_Skill1_Stage1_Fx_", 1, 3), {"fps": 8.0, "scale": 1.3, "flip": float(f.facing)})
	elif _stage == 1 and k >= 0.6:
		_stage = 2
		var p := Homing.new()
		p.team = f.team
		p.owner_f = f
		p.damage = float(f.stat("skill1_damage", 60.0)) * f.dmg_mult
		p.textures = _seq("Skill1_Stage2_", 6, 9)
		p.sprite_scale = 1.0
		p.spin = 0.0
		p.fps = 12.0
		p.flip_by_dir = true
		p.speed = float(f.stat("skill1_speed", 900.0))
		p.hover_time = 0.1
		p.hover_vel = Vector2(f.facing * 200.0, 0.0)
		p.hit_radius = 60.0
		p.knockdown = true
		p.life = 2.0
		p.hit_tex = _seq("Fx_Skill1_Hit_", 1, 6)
		p.hit_fx_scale = 0.9
		p.position = hand + Vector2(f.facing * 120.0, 0.0)
		f.get_parent().add_child(p)


# ---- S2: serbuan kombo ----------------------------------------------------------------
func _rush(k: float) -> void:
	# melesat ke musuh terdekat (berhenti di depan musuh)
	f.velocity.x = 0.0
	if _target != null and is_instance_valid(_target) and not _target.is_dead():
		var dx: float = _target.position.x - f.position.x
		f.facing = 1 if dx >= 0.0 else -1
		if k >= 0.1 and k < 0.45 and absf(dx) > 80.0:
			f.velocity.x = f.facing * float(f.stat("skill2_dash", 950.0))
	var front: Vector2 = f.position + Vector2(f.facing * 70.0, -90.0)
	var hit := float(f.stat("skill2_hit_damage", 14.0))
	if _stage == 0 and k >= 0.45:
		_stage = 1
		f.do_hit(hit, 160.0, false)
		fx_play_tex(front, _seq("Fx_Hit_", 1, 9), {"fps": 22.0, "scale": 0.8})
	elif _stage == 1 and k >= 0.57:
		_stage = 2
		f.do_hit(hit, 160.0, false)
		fx_play_tex(front + Vector2(0.0, -10.0), _seq("Fx_Hit_", 1, 9), {"fps": 22.0, "scale": 0.9})
	elif _stage == 2 and k >= 0.69:
		_stage = 3
		f.do_hit(hit, 160.0, false)
		fx_play_tex(front, _seq("Fx_Hit_", 1, 9), {"fps": 22.0, "scale": 1.0})
	elif _stage == 3 and k >= 0.82:
		_stage = 4
		# penutup: gelombang ke depan yang menjatuhkan
		fx_play_tex(f.position + Vector2(f.facing * 170.0, -95.0), _seq("Combo_", 18, 22), {"fps": 14.0, "scale": 1.4, "flip": float(f.facing)})
		fx_play_tex(front, _seq("Combo_", 13, 17), {"fps": 18.0, "scale": 1.6, "flip": float(f.facing)})
		f.do_hit(float(f.stat("skill2_finisher_damage", 40.0)), 300.0, true)


# ---- S3: perisai bola dan pusaran angin -------------------------------------------------
func _wind(k: float) -> void:
	if _stage == 0 and k >= 0.2:
		_stage = 1
		fx_play_tex(f.position + Vector2(0.0, -95.0), _seq("Dragon_Juan_Hu_Dun_", 1, 10), {"fps": 14.0, "scale": 1.1})
	elif _stage == 1 and k >= 0.5:
		_stage = 2
		var tex := _seq("Fx_Kong_Zhong_3a_Fx_", 1, 13)
		var n := int(f.stat("skill3_count", 3))
		var gap := float(f.stat("skill3_gap", 150.0))
		for i in n:
			var p := PillarScript.new()
			p.team = f.team
			p.owner_f = f
			p.facing = f.facing
			p.damage = float(f.stat("skill3_damage", 42.0)) * f.dmg_mult
			p.textures = tex
			p.sprite_scale = 2.4
			p.fps = 14.0
			p.hit_frame = 3
			p.hold_last = 0.1
			p.delay = i * 0.14
			p.hit_width = gap
			p.position = Vector2(clampf(f.position.x + f.facing * (150.0 + i * gap), 40.0, 1240.0), f.position.y)
			f.get_parent().add_child(p)


# ---- ULTIMATE: meteor --------------------------------------------------------------------
func ult_cost() -> float:
	return float(f.stat("ultimate_cost", 100.0))


func ult_duration() -> float:
	return float(f.stat("ultimate_duration", 2.8))


func ult_ai_range() -> Vector2:
	return Vector2(0.0, float(f.stat("ultimate_range", 900.0)))


func ult_start() -> void:
	_stage = 0
	var e = nearest_enemy(float(f.stat("ultimate_range", 900.0)))
	if e != null:
		_spot = e.position
	else:
		_spot = Vector2(clampf(f.position.x + f.facing * 420.0, 100.0, 1180.0), f.position.y)


func ult_update(t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	var k := t / ult_duration()
	var fall := float(f.stat("ultimate_fall_time", 0.8))
	if _stage == 0 and k >= 0.4:
		_stage = 1
		# meteor api jatuh dari langit ke titik musuh
		var m = UltFx.new()
		m.textures = _seq("Fx_Ultimate_Fx_", 1, 10)
		m.fps = 14.0
		m.scale_f = 1.6
		m.fall_from = 720.0
		m.fall_time = fall
		m.pad = 40.0
		m.position = _spot
		f.get_parent().add_child(m)
	elif _stage == 1 and k >= 0.4 + fall / ult_duration():
		_stage = 2
		var e = UltFx.new()
		e.textures = _seq("Fx_Ultimate_Fx_", 11, 30)
		e.fps = 16.0
		e.scale_f = 2.0
		e.pad = 50.0
		e.position = _spot
		f.get_parent().add_child(e)
		f.do_hit_radius(float(f.stat("ultimate_damage", 160.0)), float(f.stat("ultimate_radius", 380.0)), true, 240.0, -380.0, _spot.x)
	return k >= 1.0
