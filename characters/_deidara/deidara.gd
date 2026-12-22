extends "res://scripts/moveset.gd"
const ArenaUtil = preload("res://scripts/arena_util.gd")
## Jurus Deidara (semua kode jurusnya ada di folder ini; angka di stats pada deidara.json).
##  S1 : tiga burung tanah liat mengejar musuh dan meledak
##  S2 : ranjau ledak beruntun di depan (meledak satu per satu)
##  S3 : naga tanah liat terbang mengejar musuh lalu meledak besar
##  ULT: ledakan raksasa AOE (tidak langsung mematikan)

const Homing = preload("res://scripts/homing_projectile.gd")
const PillarScript = preload("res://scripts/pillar.gd")

var _stage := 0
var _spot := Vector2.ZERO


func skill_cost(kind: int) -> float:
	return float(f.stat("skill%d_cost" % kind, [0, 25.0, 35.0, 45.0][kind]))


func skill_cooldown(kind: int) -> float:
	return [0.0, 2.5, 5.0, 8.0][kind]


func skill_duration(kind: int) -> float:
	return float(f.stat("skill%d_duration" % kind, [0.0, 1.0, 1.1, 1.4][kind]))


func skill_ai_range(kind: int) -> Vector2:
	return [Vector2.ZERO, Vector2(0.0, 600.0), Vector2(60.0, 520.0), Vector2(100.0, 800.0)][kind]


func skill_start(_kind: int) -> void:
	_stage = 0


func skill_update(kind: int, t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	var dur := skill_duration(kind)
	if _stage == 0 and t >= dur * 0.5:
		_stage = 1
		match kind:
			1: _birds()
			2: _mines()
			3: _dragon()
	return t >= dur


# ---- S1: burung tanah liat -------------------------------------------------
func _birds() -> void:
	var tex := fx_seq("Deidara_Ultimate03_", 9, 11)
	var boom := fx_seq("Deidara_Ultimate02_", 45, 50)
	var n := int(f.stat("skill1_count", 3))
	for i in n:
		var p := Homing.new()
		p.team = f.team
		p.owner_f = f
		p.damage = float(f.stat("skill1_damage", 32.0)) * f.dmg_mult
		p.textures = tex
		p.sprite_scale = 0.9
		p.spin = 0.0
		p.fps = 10.0
		p.flip_by_dir = true
		p.speed = 720.0
		p.hit_tex = boom
		p.hit_fx_scale = 0.6
		var spread := float(i) - float(n - 1) / 2.0
		p.hover_time = 0.3 + i * 0.12
		p.hover_vel = Vector2(spread * 40.0, -40.0)
		p.position = f.position + Vector2(f.facing * 40.0 + spread * 40.0, -110.0 - absf(spread) * 14.0)
		f.get_parent().add_child(p)


# ---- S2: ranjau ledak beruntun ----------------------------------------------
func _mines() -> void:
	var tex := fx_seq("Deidara_Ultimate02_", 46, 51)
	var n := int(f.stat("skill2_count", 5))
	var gap := float(f.stat("skill2_gap", 120.0))
	for i in n:
		var p := PillarScript.new()
		p.team = f.team
		p.owner_f = f
		p.facing = f.facing
		p.damage = float(f.stat("skill2_damage", 40.0)) * f.dmg_mult
		p.textures = tex
		p.sprite_scale = 0.7
		p.fps = 14.0
		p.hit_frame = 1
		p.hold_last = 0.1
		p.delay = i * 0.12
		p.hit_width = gap
		p.position = Vector2(clampf(f.position.x + f.facing * (130.0 + i * gap), 40.0, 1240.0), f.position.y)
		f.get_parent().add_child(p)


# ---- S3: naga tanah liat ------------------------------------------------------
func _dragon() -> void:
	var tex := fx_tex(["Deidara_Ultimate02_008", "Deidara_Ultimate02_009", "Deidara_Ultimate02_010",
			"Deidara_Ultimate02_013", "Deidara_Ultimate02_014", "Deidara_Ultimate02_015"])
	var p := Homing.new()
	p.team = f.team
	p.owner_f = f
	p.damage = float(f.stat("skill3_damage", 85.0)) * f.dmg_mult
	p.textures = tex
	p.sprite_scale = 0.55
	p.spin = 0.0
	p.fps = 10.0
	p.flip_by_dir = true
	p.speed = 800.0
	p.hit_radius = 70.0
	p.knockdown = true
	p.life = 2.5
	p.hover_time = 0.25
	p.hover_vel = Vector2(f.facing * 120.0, -40.0)
	p.hit_tex = fx_seq("Deidara_Ultimate02_", 60, 71)
	p.hit_fx_scale = 1.0
	p.position = f.position + Vector2(f.facing * 50.0, -150.0)
	f.get_parent().add_child(p)


# ---- ULTIMATE: ledakan raksasa -----------------------------------------------------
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
		_spot = Vector2(clampf(f.position.x + f.facing * 400.0, 80.0, 1200.0), f.position.y)


func ult_update(t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	var k := t / ult_duration()
	if _stage == 0 and k >= 0.3:
		_stage = 1
		# tanda awal: kilatan kecil di titik ledakan
		fx_play_tex(_spot + Vector2(0, -80), fx_seq("Deidara_Ultimate02_", 45, 50), {"fps": 14.0, "scale": 1.0})
	elif _stage == 1 and k >= 0.55:
		_stage = 2
		fx_play_tex(_spot + Vector2(0, -200), fx_seq("Deidara_Ultimate02_", 60, 78), {"fps": 18.0, "scale": 1.8})
		var radius := float(f.stat("ultimate_radius", 520.0))
		for e in ArenaUtil.fighters(f):
			if e.team == f.team or e.is_dead():
				continue
			var dx: float = e.position.x - _spot.x
			if absf(dx) <= radius and absf(e.position.y - _spot.y) < 200.0:
				e.take_hit(float(f.stat("ultimate_damage", 110.0)) * f.dmg_mult, 1 if dx >= 0.0 else -1, true, f)
	return k >= 1.0
