extends "res://scripts/moveset.gd"
## Jurus Kurotsuchi. Angka di stats pada kurotsuchi.json (dibuat tools/make_kurotsuchi_json.py).
##  Basic (4 pukulan): tebasan putar, sapuan, tendangan busur, tendangan tinggi (penutup)
##  S1 : pukulan batu -> ledakan tanah -> menerjang -> cengkeram, lompat, banting -> angkat dan hantam lagi
##  S2 : empat serangan kaki beruntun, yang terakhir melempar musuh
##  S3 : rentetan ledakan, lalu berputar di udara dan menghunjam ke tanah
##  ULT: melayang lalu menyemburkan gelombang tanah gelap dari atas ke area di depan

# Jumlah frame tiap potongan animasi (urut), sama dengan urutan di kurotsuchi.json
const S1_FRAMES := 54.0   # 16 + 10 + 8 + 11 + 9
const S2_FRAMES := 58.0   # 13 + 9 + 16 + 20
const S3_FRAMES := 97.0   # 45 + 52

var _step := 0
var _victim = null
var _next_tick := 0.0   # frame serangan putar S3 berikutnya


func skill_cost(kind: int) -> float:
	return float(f.stat("skill%d_cost" % kind, [0, 30.0, 30.0, 45.0][kind]))


func skill_cooldown(kind: int) -> float:
	return [0.0, 7.0, 5.0, 9.0][kind]


func skill_duration(kind: int) -> float:
	return float(f.stat("skill%d_duration" % kind, [0.0, 2.7, 2.4, 3.6][kind]))


func skill_ai_range(kind: int) -> Vector2:
	return [Vector2.ZERO, Vector2(0.0, 380.0), Vector2(0.0, 180.0), Vector2(0.0, 260.0)][kind]


func skill_start(_kind: int) -> void:
	_step = 0
	_next_tick = 48.0
	_release()


func skill_update(kind: int, t: float, _delta: float) -> bool:
	var dur := skill_duration(kind)
	f.velocity.x = 0.0
	match kind:
		1:
			_grab_slam(t / dur * S1_FRAMES)
		2:
			_kicks(t / dur * S2_FRAMES)
		3:
			_burst(t / dur * S3_FRAMES)
	if t >= dur:
		_release()
		return true
	return false


## true satu kali saat frame `fr` sudah melewati `at` (urutan langkah `step` mulai 0).
func _at(step: int, fr: float, at: float) -> bool:
	if _step != step or fr < at:
		return false
	_step += 1
	return true


func _dmg(key: String, def: float) -> float:
	return float(f.stat(key, def))


func _front(dist: float, up: float) -> Vector2:
	return Vector2(clampf(f.position.x + f.facing * dist, 40.0, 1240.0), f.ground_y - up)


# ---- S1: cengkeram dan banting ------------------------------------------------

func _grab_slam(fr: float) -> void:
	# frame 26-33: menerjang ke musuh terdekat
	if fr >= 26.0 and fr < 34.0:
		var e = nearest_enemy(420.0)
		if e != null:
			var dx: float = e.position.x - f.position.x
			f.facing = 1 if dx >= 0.0 else -1
			if absf(dx) > 70.0:
				f.velocity.x = f.facing * _dmg("skill1_dash", 700.0)
	if _at(0, fr, 5.0):
		f.do_hit(_dmg("skill1_punch", 20.0), 180.0, false)
	elif _at(1, fr, 19.0):
		f.do_hit(_dmg("skill1_blast", 25.0), 220.0, false)
	elif _at(2, fr, 34.0):
		_victim = try_grab(220.0)
		if _victim != null:
			f.holding = true
			_victim.ground_y = f.ground_y
	elif _at(3, fr, 39.0):
		_slam(_dmg("skill1_slam", 45.0), false)
	elif _at(4, fr, 49.0):
		_slam(_dmg("skill1_finish", 70.0), true)
	# korban mengikuti gerakan tangan
	if _victim != null:
		f.holding = true


## Hantaman ke tanah. Korban cengkeraman kena langsung; `finish` melepasnya. Musuh lain di titik jatuh ikut kena.
func _slam(dmg: float, finish: bool) -> void:
	var spot := _front(70.0, 0.0)
	hit_fx(spot, "bottom_damage_", 3.0)
	if _victim != null and is_instance_valid(_victim):
		_victim.position = spot
		_victim.grab_damage(dmg * f.dmg_mult)
		if finish:
			_release()
	else:
		f.do_hit_radius(dmg * 0.6, 120.0, finish, 160.0, -360.0, spot.x)


func _release() -> void:
	if f == null:
		return
	f.holding = false
	if _victim != null and is_instance_valid(_victim) and _victim.is_grabbed() and _victim.grabber == f:
		_victim.release_grab()
	_victim = null


## Posisi korban menurut frame animasi: diangkat saat melompat/mengangkat tinju, rata tanah saat dibanting.
func grab_hold_position() -> Vector2:
	var fr: float = f.state_t / skill_duration(1) * S1_FRAMES
	if fr < 38.0:
		return _front(55.0, 40.0 + (fr - 34.0) * 22.0)   # lompat sambil membawa korban
	if fr < 45.0:
		return _front(70.0, 0.0)                          # dibanting
	if fr < 49.0:
		return _front(60.0, (fr - 45.0) * 26.0)           # diangkat lagi
	return _front(70.0, 0.0)


# ---- S2: serangan kaki beruntun -----------------------------------------------

func _kicks(fr: float) -> void:
	if fr < 45.0 and nearest_enemy(90.0) == null:
		f.velocity.x = f.facing * 90.0
	if _at(0, fr, 3.0):
		f.do_hit(_dmg("skill2_damage", 25.0), 180.0, false)
	elif _at(1, fr, 15.0):
		f.do_hit(_dmg("skill2_damage", 25.0), 180.0, false)
	elif _at(2, fr, 27.0):
		f.do_hit_radius(_dmg("skill2_damage", 25.0), 190.0, false)
	elif _at(3, fr, 48.0):
		f.do_hit_launch(_dmg("skill2_finish", 55.0), 210.0, 220.0, -480.0)


# ---- S3: ledakan beruntun + hunjaman dari udara --------------------------------

func _burst(fr: float) -> void:
	# selama berputar di udara (frame 48-76) semua musuh di sekitar terkena berulang kali
	if fr >= _next_tick and _next_tick <= 76.0:
		_next_tick += 4.0
		f.do_hit_radius(_dmg("skill3_spin", 12.0), 300.0, false)
	if _at(0, fr, 5.0):
		f.do_hit_radius(_dmg("skill3_damage", 20.0), 180.0, false)
	elif _at(1, fr, 20.0):
		f.do_hit(_dmg("skill3_damage", 20.0), 230.0, false)
	elif _at(2, fr, 34.0):
		f.do_hit(_dmg("skill3_blast", 35.0), 250.0, false)
	elif _at(3, fr, 78.0):
		var spot := _front(0.0, 0.0)
		hit_fx(spot, "bottom_damage_", 3.5)
		f.do_hit_radius(_dmg("skill3_finish", 70.0), 260.0, true, 220.0, -420.0)


# ---- ULTIMATE: gelombang tanah gelap -------------------------------------------

func ult_cost() -> float:
	return float(f.stat("ultimate_cost", 100.0))


func ult_duration() -> float:
	return float(f.stat("ultimate_duration", 3.0))


func ult_ai_range() -> Vector2:
	return Vector2(0.0, float(f.stat("ultimate_range", 420.0)))


var _cx := 0.0   # titik jatuh semburan


func ult_start() -> void:
	_step = 0


## Naik melayang, menyemburkan gelombang dari atas ke tanah, lalu turun.
func ult_update(t: float, _delta: float) -> bool:
	var k := t / ult_duration()
	var up := smoothstep(0.04, 0.22, k) * (1.0 - smoothstep(0.86, 1.0, k))
	f.velocity = Vector2.ZERO
	f.position.y = f.ground_y - float(f.stat("ultimate_float", 220.0)) * up
	if _at(0, k, 0.26):
		# sasar musuh terdekat di depan, kalau tidak ada jatuh di jarak bawaan
		_cx = _front(float(f.stat("ultimate_offset", 260.0)), 0.0).x
		var e = nearest_enemy(520.0)
		if e != null and (e.position.x - f.position.x) * f.facing > 60.0:
			_cx = e.position.x
		var spray = load("res://characters/kurotsuchi/wave_spray.gd").new()
		spray.src = f.position + Vector2(f.facing * 45.0, -75.0)
		spray.dst = Vector2(_cx, f.ground_y)
		spray.life = ult_duration() * 0.6
		spray.z_index = f.z_index
		f.get_parent().add_child(spray)
	elif _at(1, k, 0.36):
		# semburan sampai di tanah: genangan lumpur gelap melebar
		var sc := float(f.stat("ultimate_fx_scale", 3.2))
		fx_play_tex(Vector2(_cx, f.ground_y - 39.0 * sc), fx_seq("HeiTuDaRen_Ultimate_", 35, 43),
				{"fps": 6.0, "scale": sc, "flip": float(f.facing)})
		_wave(_cx, 0.125)
	elif _at(2, k, 0.48):
		_wave(_cx, 0.125)
	elif _at(3, k, 0.60):
		_wave(_cx, 0.125)
	elif _at(4, k, 0.70):
		_wave(_cx, 0.125)
	elif _at(5, k, 0.80):
		_wave(_cx, 0.5)
	return k >= 1.0


## Bagian `part` dari total damage ultimate ke semua musuh di area gelombang (bagian terakhir menjatuhkan).
func _wave(cx: float, part: float) -> void:
	if f == null or not is_instance_valid(f) or f.is_dead():
		return
	var last := part >= 0.5
	var victims: Array = f.do_hit_radius(_dmg("ultimate_damage", 260.0) * part,
			float(f.stat("ultimate_radius", 300.0)), last, 200.0 if last else 0.0, -420.0 if last else 0.0, cx)
	if not last:
		for e in victims:
			if not e.is_dead():
				e.root(1.2)
