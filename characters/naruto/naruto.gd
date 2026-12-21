extends "res://scripts/moveset.gd"
## Jurus karakter ini (semua kode jurusnya ada di folder ini; angka di stats pada naruto.json).
##  S1 : meluncur ke depan, menghantam musuh di jalur dengan bola energi (AOE kecil)
##  S2 : serangan beruntun bayangan; beberapa gelombang AOE di sekitar
##  S3 : lempar bilah angin besar; ledakan kubah AOE di titik sasaran
##  ULT: wujud merah raksasa menembakkan sinar merah; beberapa denyut AOE (tidak langsung membunuh)

var _stage := 0
var _spot := Vector2.ZERO
var _dash_end := 0.0


func skill_cost(kind: int) -> float:
	return float(f.stat("skill%d_cost" % kind, [0, 25.0, 40.0, 50.0][kind]))


func skill_cooldown(kind: int) -> float:
	return [0.0, 3.0, 6.0, 8.0][kind]


func skill_duration(kind: int) -> float:
	return float(f.stat("skill%d_duration" % kind, [0.0, 0.9, 1.9, 1.5][kind]))


func skill_ai_range(kind: int) -> Vector2:
	return [Vector2.ZERO, Vector2(80.0, 520.0), Vector2(0.0, 240.0), Vector2(100.0, 650.0)][kind]


func skill_start(_kind: int) -> void:
	_stage = 0


func skill_update(kind: int, t: float, _delta: float) -> bool:
	var dur := skill_duration(kind)
	match kind:
		1: _update_dash(t, dur)
		2: _update_combo(t, dur)
		3: _update_blade(t, dur)
	return t >= dur


func _dome(pos: Vector2, sc: float) -> void:
	fx_play_tex(pos + Vector2(0, -20), fx_prefix("FudonSRK_Dead_"), {"fps": 16.0, "scale": sc})


# ---- S1: meluncur dengan bola energi -------------------------------------
func _update_dash(t: float, dur: float) -> void:
	var k := t / dur
	if k < 0.35:
		f.velocity.x = 0.0
	elif k < 0.8:
		f.velocity.x = f.facing * float(f.stat("skill1_dash", 900.0))
		if _stage == 0:
			_stage = 1
			f.do_hit_radius(float(f.stat("skill1_damage", 55.0)), float(f.stat("skill1_aoe", 220.0)), true,
					f.facing * 360.0, -300.0, f.position.x + f.facing * 120.0)
	else:
		f.velocity.x = 0.0
		if _stage == 1:
			_stage = 2
			_dome(f.position + Vector2(f.facing * 110.0, 0.0), 1.6)


# ---- S2: serangan beruntun -------------------------------------------------
func _update_combo(t: float, dur: float) -> void:
	f.velocity.x = 0.0
	var n := int(f.stat("skill2_hits", 4))
	var k := t / dur
	# gelombang pukulan di 30% - 90% durasi
	var want := clampi(int((k - 0.3) / 0.6 * float(n)) + 1, 0, n) if k >= 0.3 else 0
	while _stage < want:
		_stage += 1
		var last := _stage == n
		f.do_hit_radius(float(f.stat("skill2_damage", 22.0)) * (2.0 if last else 1.0), float(f.stat("skill2_aoe", 260.0)), last,
				f.facing * (420.0 if last else 0.0), -320.0 if last else 0.0)
		hit_fx(f.position + Vector2(f.facing * 90.0, -80.0), "red_damge_", 2.2)


# ---- S3: bilah angin besar -------------------------------------------------
func _update_blade(t: float, dur: float) -> void:
	f.velocity.x = 0.0
	if _stage == 0 and t >= dur * 0.72:
		_stage = 1
		var e = nearest_enemy(float(f.stat("skill3_range", 650.0)))
		_spot = e.position if e != null else Vector2(clampf(f.position.x + f.facing * 300.0, 80.0, 1200.0), f.position.y)
		_dome(_spot, 3.0)
		f.do_hit_radius(float(f.stat("skill3_damage", 85.0)), float(f.stat("skill3_aoe", 300.0)), true,
				f.facing * 200.0, -380.0, _spot.x)


# ---- ULTIMATE: gelombang energi -------------------------------------------
func ult_cost() -> float:
	return float(f.stat("ultimate_cost", 100.0))


func ult_duration() -> float:
	return float(f.stat("ultimate_duration", 3.0))


func ult_ai_range() -> Vector2:
	return Vector2(0.0, float(f.stat("ultimate_range", 700.0)))


func ult_start() -> void:
	_stage = 0
	_dash_end = 0.0


## Denyut AOE di 55% - 95% durasi; hanya hit terakhir melempar. Tidak ada kematian otomatis.
func ult_update(t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	var k := t / ult_duration()
	if _stage == 0 and k >= 0.55:
		_stage = 1
		var beam := fx_prefix("Jiuwei_")
		fx_play_tex(f.position + Vector2(f.facing * 380.0, -110.0), beam, {"duration": ult_duration() * 0.4, "scale": 3.4, "flip": float(f.facing)})
	var pulses := 4
	var want := clampi(int((k - 0.55) / 0.4 * float(pulses)) + 1, 0, pulses) if k >= 0.55 else 0
	while _stage - 1 < want and _stage >= 1 and _stage - 1 < pulses:
		_stage += 1
		var last := _stage - 1 == pulses
		var cx: float = f.position.x + f.facing * 340.0
		f.do_hit_radius(float(f.stat("ultimate_damage", 140.0)) / float(pulses) * (1.5 if last else 1.0), float(f.stat("ultimate_aoe", 420.0)), last,
				f.facing * 380.0 if last else 0.0, -360.0 if last else 0.0, cx)
		_dome(Vector2(cx + randf_range(-160.0, 160.0), f.position.y), 2.6)
	return k >= 1.0
