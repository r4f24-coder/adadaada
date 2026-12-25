extends "res://scripts/moveset.gd"
## Jurus Madara (bos). Angka di stats pada madara.json.
##  S1 : Katon, bola api besar di depan (efeknya sudah ada di animasi badan)
##  S2 : tendangan beruntun maju (dua pukulan, yang kedua menjatuhkan)
##  S3 : Mokuton, kayu tumbuh di depan, melukai dan mengikat musuh
##  ULT: kubah chakra, lalu berganti-ganti: gelombang Susanoo / meteor jatuh

var _stage := 0
var _spot := Vector2.ZERO
var _alt := false   # ultimate berganti-ganti Susanoo / meteor


## Daftar nama frame prefix + nomor 2 digit (a..b). fx_tex menambahkan ".png".
func _seq2(prefix: String, a: int, b: int) -> Array:
	var names: Array = []
	for i in range(a, b + 1):
		names.append("%s%02d" % [prefix, i])
	return fx_tex(names)


func skill_cost(kind: int) -> float:
	return float(f.stat("skill%d_cost" % kind, [0, 25.0, 30.0, 40.0][kind]))


func skill_cooldown(kind: int) -> float:
	return [0.0, 3.0, 4.0, 7.0][kind]


func skill_duration(kind: int) -> float:
	return float(f.stat("skill%d_duration" % kind, [0.0, 1.0, 1.2, 1.4][kind]))


func skill_ai_range(kind: int) -> Vector2:
	return [Vector2.ZERO, Vector2(80.0, 320.0), Vector2(120.0, 420.0), Vector2(60.0, 340.0)][kind]


func skill_start(_kind: int) -> void:
	_stage = 0


func skill_update(kind: int, t: float, _delta: float) -> bool:
	var dur := skill_duration(kind)
	var k := t / dur
	match kind:
		1:
			f.velocity.x = 0.0
			if _stage == 0 and k >= 0.45:
				_stage = 1
				f.do_hit(float(f.stat("skill1_damage", 70.0)), float(f.stat("skill1_range", 330.0)), true)
		2:
			# maju sambil menendang: dorong cepat di tengah jurus
			if k >= 0.15 and k < 0.7:
				f.velocity.x = f.facing * float(f.stat("skill2_dash", 380.0))
			else:
				f.velocity.x = 0.0
			if _stage == 0 and k >= 0.35:
				_stage = 1
				f.do_hit(float(f.stat("skill2_damage", 60.0)) * 0.6, 150.0, false)
			elif _stage == 1 and k >= 0.65:
				_stage = 2
				f.do_hit(float(f.stat("skill2_damage", 60.0)), 170.0, true)
		3:
			f.velocity.x = 0.0
			if _stage == 0 and k >= 0.5:
				_stage = 1
				_wood()
	return t >= dur


func _wood() -> void:
	var sc := 2.0
	fx_play_tex(f.position + Vector2(0.0, -60.0 * sc), _seq2("muketon_", 1, 10),
			{"fps": 12.0, "scale": sc, "flip": float(f.facing)})
	var victims: Array = f.do_hit(float(f.stat("skill3_damage", 80.0)), float(f.stat("skill3_range", 340.0)), false)
	for e in victims:
		if not e.is_dead():
			e.root(float(f.stat("skill3_root", 2.0)))


# ---- ULTIMATE ----------------------------------------------------------------
func ult_cost() -> float:
	return float(f.stat("ultimate_cost", 100.0))


func ult_duration() -> float:
	return float(f.stat("ultimate_duration", 3.0))


func ult_ai_range() -> Vector2:
	return Vector2(0.0, float(f.stat("ultimate_range", 700.0)))


func ult_start() -> void:
	_stage = 0
	_alt = not _alt
	var e = nearest_enemy(float(f.stat("ultimate_range", 700.0)))
	if e != null:
		_spot = e.position
	else:
		_spot = Vector2(clampf(f.position.x + f.facing * 350.0, 80.0, 1200.0), f.position.y)


func ult_update(t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	var k := t / ult_duration()
	var dmg := float(f.stat("ultimate_damage", 160.0))
	var radius := float(f.stat("ultimate_radius", 320.0))
	if _alt:
		# gelombang Susanoo dari depan Madara
		if _stage == 0 and k >= 0.35:
			_stage = 1
			var sc := 1.2
			fx_play_tex(f.position + Vector2(0.0, -59.0 * sc), _seq2("Madara_Skill05_", 1, 13),
					{"fps": 14.0, "scale": sc, "flip": float(f.facing)})
		elif _stage == 1 and k >= 0.65:
			_stage = 2
			f.do_hit_radius(dmg, radius + 120.0, true, 220.0, -320.0, f.position.x + f.facing * 300.0)
	else:
		# meteor: cincin tanda di langit, lalu batu jatuh di tempat musuh berdiri
		if _stage == 0 and k >= 0.3:
			_stage = 1
			fx_play_tex(_spot + Vector2(0.0, -300.0), _seq2("Jibaku_0", 1, 3), {"fps": 8.0, "scale": 3.0})
		elif _stage == 1 and k >= 0.5:
			_stage = 2
			var sc2 := 3.0
			fx_play_tex(_spot + Vector2(0.0, -90.0 * sc2), _seq2("Jibaku_", 1, 15), {"fps": 14.0, "scale": sc2})
		elif _stage == 2 and k >= 0.75:
			_stage = 3
			f.do_hit_radius(dmg, radius, true, 200.0, -340.0, _spot.x)
	return k >= 1.0
