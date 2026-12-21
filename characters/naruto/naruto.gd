extends "res://scripts/moveset.gd"
## Jurus dasar (angka di stats pada naruto.json).
##  S1 (animasi Skill01): meluncur ke depan dan menghantam
##  S2 (animasi Skill03): serangan beruntun AOE
##  S3 (animasi Skill05): hantaman AOE di dekat musuh terdekat
##  ULT (animasi Skill04): sinar merah (efek Jiuwei) menyembur saat badan merunduk, AOE

var _stage := 0


func skill_cost(kind: int) -> float:
	return float(f.stat("skill%d_cost" % kind, [0, 25.0, 40.0, 50.0][kind]))


func skill_cooldown(kind: int) -> float:
	return [0.0, 3.0, 6.0, 8.0][kind]


func skill_duration(kind: int) -> float:
	return float(f.stat("skill%d_duration" % kind, [0.0, 0.9, 1.9, 1.8][kind]))


func skill_ai_range(kind: int) -> Vector2:
	return [Vector2.ZERO, Vector2(80.0, 520.0), Vector2(0.0, 240.0), Vector2(100.0, 650.0)][kind]


func skill_start(_kind: int) -> void:
	_stage = 0


func skill_update(kind: int, t: float, _delta: float) -> bool:
	var dur := skill_duration(kind)
	match kind:
		1: _update_dash(t, dur)
		2: _update_combo(t, dur)
		3: _update_smash(t, dur)
	return t >= dur


# ---- S1: meluncur; kena musuh sepanjang jalur (3 denyut, yang terakhir melempar) ----
func _update_dash(t: float, dur: float) -> void:
	var k := t / dur
	if k < 0.35:
		f.velocity.x = 0.0
		return
	if k >= 0.8:
		f.velocity.x = 0.0
		return
	f.velocity.x = f.facing * float(f.stat("skill1_dash", 900.0))
	var want: int = clampi(int((k - 0.35) / 0.45 * 3.0) + 1, 1, 3)
	while _stage < want:
		_stage += 1
		var last: bool = _stage == 3
		f.do_hit_radius(float(f.stat("skill1_damage", 55.0)) / 3.0 * (1.5 if last else 1.0), float(f.stat("skill1_aoe", 220.0)), last,
				f.facing * 360.0 if last else 0.0, -300.0 if last else 0.0, f.position.x + f.facing * 110.0)


# ---- S2: serangan beruntun ---------------------------------------------------
func _update_combo(t: float, dur: float) -> void:
	f.velocity.x = 0.0
	var n := int(f.stat("skill2_hits", 4))
	var k := t / dur
	var want := clampi(int((k - 0.3) / 0.6 * float(n)) + 1, 0, n) if k >= 0.3 else 0
	while _stage < want:
		_stage += 1
		var last := _stage == n
		f.do_hit_radius(float(f.stat("skill2_damage", 22.0)) * (2.0 if last else 1.0), float(f.stat("skill2_aoe", 260.0)), last,
				f.facing * (420.0 if last else 0.0), -320.0 if last else 0.0)
		hit_fx(f.position + Vector2(f.facing * 90.0, -80.0), "red_damge_", 2.2)


# ---- S3: hantaman di dekat musuh terdekat -------------------------------------
func _update_smash(t: float, dur: float) -> void:
	f.velocity.x = 0.0
	if _stage == 0 and t >= dur * 0.72:
		_stage = 1
		var e = nearest_enemy(float(f.stat("skill3_range", 650.0)))
		var cx: float = e.position.x if e != null else f.position.x + f.facing * 300.0
		f.do_hit_radius(float(f.stat("skill3_damage", 85.0)), float(f.stat("skill3_aoe", 300.0)), true,
				f.facing * 200.0, -380.0, cx)
		hit_fx(Vector2(cx, f.position.y - 80.0), "red_damge_", 3.0)


# ---- ULTIMATE: sinar merah (Jiuwei) -----------------------------------------------
func ult_cost() -> float:
	return float(f.stat("ultimate_cost", 100.0))


func ult_duration() -> float:
	return float(f.stat("ultimate_duration", 3.6))


func ult_ai_range() -> Vector2:
	return Vector2(0.0, float(f.stat("ultimate_range", 700.0)))


func ult_start() -> void:
	_stage = 0


## Sinar (pangkalnya tepat di mulut: beam_x, beam_y, beam_scale di json) keluar di frame merunduk (>= 86% animasi), lalu 3 denyut AOE; hit terakhir melempar.
func ult_update(t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	var k := t / ult_duration()
	if _stage == 0 and k >= 0.86:
		_stage = 1
		fx_play_tex(f.position + Vector2(f.facing * float(f.stat("beam_x", 385.0)), -float(f.stat("beam_y", 40.0))), fx_prefix("Jiuwei_"),
				{"duration": ult_duration() * 0.14, "scale": float(f.stat("beam_scale", 2.0)), "flip": float(f.facing)})
	if _stage >= 1 and _stage <= 3 and k >= 0.86:
		var want: int = clampi(int((k - 0.86) / 0.13 * 3.0) + 1, 0, 3)
		while _stage <= want and _stage <= 3:
			var last: bool = _stage == 3
			var cx: float = f.position.x + f.facing * 420.0
			f.do_hit_radius(float(f.stat("ultimate_damage", 150.0)) / 3.0 * (1.5 if last else 1.0), float(f.stat("ultimate_aoe", 460.0)), last,
					f.facing * 380.0 if last else 0.0, -360.0 if last else 0.0, cx)
			_stage += 1
	return k >= 1.0
