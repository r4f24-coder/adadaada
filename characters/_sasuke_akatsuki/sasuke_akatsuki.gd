extends "res://scripts/moveset.gd"
## Sasuke Akatsuki (uji).
##  S1  : salto mundur, bola api mengejar musuh lalu meledak
##  S2  : acungan tangan, petir menyambar musuh
##  S3  : sorotan sharingan berputar, Amaterasu (api hitam 1 menit; yang lewat terbakar 30 detik)
##  ULT : memanggil elang dan menungganginya 1 menit (S1-S3 aktif; ATK memanggil angin)
## Basic attack 4 pukulan:
##  1 tebasan (petir miring)   2 sapuan (petir mendatar)   3 tusukan (petir panjang)   4 tancap pedang (kunci musuh, tusuk, sambaran petir)
## Efek yang mengikuti gerakan ada di lightning_fx.gd; di sini efek saat serangan mengenai.

const VortexScript = preload("res://characters/tatsumaki/vortex.gd")
const ShockScript = preload("res://characters/_sasuke_akatsuki/shock_hold.gd")
const ThunderScript = preload("res://characters/_sasuke_akatsuki/thunder.gd")
const FireballScript = preload("res://characters/_sasuke_akatsuki/fireball.gd")
const AmaterasuScript = preload("res://characters/_sasuke_akatsuki/amaterasu.gd")
const CutinScriptEye = preload("res://characters/_sasuke_akatsuki/sharingan_cutin.gd")
const EagleScript = preload("res://characters/_sasuke_akatsuki/eagle_mount.gd")
const LightningScript = preload("res://characters/_sasuke_akatsuki/lightning_fx.gd")


func attached() -> void:
	var l = LightningScript.new()
	l.f = f
	l.ms = self
	f.add_child.call_deferred(l)


# ---- pukulan 4: kunci musuh terdekat, tusuk, tahan sampai pedang dicabut -------

const LOCK_FRONT := 260.0
const LOCK_BACK := 80.0
const PLANT_AT := 0.11      # pedang menancap
const UNPIN_AT := 0.58      # pedang dicabut, musuh terpental

var _target = null
var _victim = null          # musuh yang sedang tertusuk
var _locking := false
var _from_x := 0.0
var _old_z := 0
var _old_victim_z := 0
var floor_z := 0           # lapisan kawah: selalu di bawah korban


## Dipanggil tiap frame fisika (dari lightning_fx.gd, setelah petarung bergerak).
func pin_update() -> void:
	if f.state != f.S.ATTACK or f.atk_idx != 3:
		_unpin()
		_locking = false
		_target = null
		return
	if not _locking:
		_locking = true
		_from_x = f.position.x
		floor_z = maxi(0, f.z_index - 1)
		_target = _lock_target()
		if _target != null:
			var side: float = _target.position.x - f.position.x
			if absf(side) > 1.0:
				f.facing = 1 if side > 0.0 else -1
	if _target != null and not is_instance_valid(_target):
		_target = null
		_victim = null
	if _target == null:
		return
	if f.state_t < PLANT_AT:
		f.position.x = lerpf(_from_x, _target.position.x, f.state_t / PLANT_AT)
	elif _victim == null and f.state_t < UNPIN_AT:
		if _target.can_be_grabbed() and _target.invuln <= 0.0:
			_victim = _target
			f.position.x = _victim.position.x
			f.ground_y = _victim.ground_y
			if f.on_ground():
				f.position.y = f.ground_y
			_old_z = f.z_index
			_old_victim_z = _victim.z_index
			floor_z = maxi(0, _victim.z_index - 1)
			f.holding = true
			_victim.grab(f)
			_victim.pinned = true
		else:
			_target = null
	elif f.state_t >= UNPIN_AT:
		_unpin()
		_target = null
	if _victim != null:
		f.velocity.x = 0.0
		_victim.z_index = floor_z + 1   # kawah < korban < Sasuke dan pedangnya
		f.z_index = floor_z + 2


func _lock_target():
	var best = null
	var best_d := 1.0e9
	for e in ArenaUtil.fighters(f):
		if e.team == f.team or e.is_dead() or not e.can_be_grabbed() or e.invuln > 0.0:
			continue
		var dx: float = (e.position.x - f.position.x) * f.facing
		if dx > -LOCK_BACK and dx < LOCK_FRONT and absf(e.ground_y - f.ground_y) < 90.0 and absf(dx) < best_d:
			best = e
			best_d = absf(dx)
	return best


func grab_hold_position() -> Vector2:
	return Vector2(f.position.x, f.ground_y)


func _unpin() -> void:
	if _victim == null:
		return
	f.holding = false
	f.z_index = _old_z
	if is_instance_valid(_victim):
		_victim.z_index = _old_victim_z
	if is_instance_valid(_victim) and _victim.is_grabbed() and _victim.grabber == f:
		_victim.release_grab()
		_victim.velocity = Vector2(f.facing * 220.0, -260.0)
	_victim = null


## Kerusakan tusukan (take_hit mengabaikan korban yang sedang dicengkeram).
func _stab(e) -> void:
	_direct(e, f._atk_damage() * f.dmg_mult)
	f.energy = minf(f.max_energy, f.energy + 4.0)
	f.landed = true


## Damage langsung (dengan peluang crit) ke korban yang sedang ditahan.
func _direct(e, dmg: float) -> void:
	var crit: bool = f.crit_chance > 0.0 and randf() < f.crit_chance
	if crit:
		dmg *= f.crit_mult
		e._crit_label()
	e.impact.emit(e, f, dmg, true, crit)
	e._drain(dmg)


func on_attack_hit(idx: int) -> void:
	if idx != 3:
		return
	var reach: float = f._atk("atk_reach", f.ATK_REACH)
	var hit := false
	if _victim != null and is_instance_valid(_victim) and _victim.is_grabbed():
		hit = true
		_strike(_victim.position.x, _victim.position.y, 0.85)   # kecil, supaya tusukannya tetap terlihat
		_stab(_victim)
	if f.landed:
		for e in ArenaUtil.fighters(f):
			if e.team == f.team:
				continue
			var dx: float = (e.position.x - f.position.x) * f.facing
			if dx > -60.0 and dx < reach + 40.0:
				hit = true
				_strike(e.position.x, e.position.y)
	if not hit:
		_strike(f.position.x + f.facing * 110.0, f.ground_y)   # pedang tetap memanggil petir walau meleset


## Sambaran petir dari atas ke titik tanah (x, y).
func _strike(x: float, y: float, sc: float = 1.7) -> void:
	var bolt: Array = fx_seq("YingZuo_Fx_Zha_Sword_Lightning_Fx_", 1, 7)
	fx_play_tex(Vector2(x, y - 106.0 * sc), bolt, {"fps": 22.0, "scale": sc})


# ---- skill dan ulti -----------------------------------------------------------

var _step := 0


func skill_cost(kind: int) -> float:
	return float(f.stat("skill%d_cost" % kind, [0.0, 25.0, 25.0, 45.0][kind]))


func skill_cooldown(kind: int) -> float:
	return [0.0, 6.0, 4.0, 20.0][kind]


func skill_duration(kind: int) -> float:
	return [0.0, 0.9, 1.0, 2.3][kind]


func skill_ai_range(kind: int) -> Vector2:
	return [Vector2.ZERO, Vector2(60.0, 450.0), Vector2(0.0, 430.0), Vector2(0.0, 360.0)][kind]


func skill_start(kind: int) -> void:
	_step = 0
	var e = nearest_enemy(620.0)
	if e != null and absf(e.position.x - f.position.x) > 1.0:
		f.facing = 1 if e.position.x > f.position.x else -1
	if kind == 1 and f.on_ground():
		f.velocity.y = -420.0   # melompat saat salto


func skill_update(kind: int, t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	match kind:
		1:
			if t < 0.4:
				f.velocity.x = -f.facing * 240.0   # salto mundur
			if _step == 0 and t >= 0.53:   # frame 8: badan diterangi api
				_step = 1
				_fireball()
		2:
			if _step == 0 and t >= 0.95:   # setelah pose frame 1-16 selesai
				_step = 1
				_thunder()
		3:
			if _step == 0 and t >= 0.85:   # setelah pose frame 1-9
				_step = 1
				f.get_parent().add_child(CutinScriptEye.new())
			elif _step == 1 and t >= 2.15:
				_step = 2
				_amaterasu()
	return t >= skill_duration(kind)


func _fireball() -> void:
	var b = FireballScript.new()
	b.owner_f = f
	b.target = nearest_enemy(700.0)
	b.dir = f.facing
	b.floor_y = f.ground_y
	b.dmg = float(f.stat("skill1_damage", 45.0))
	b.fly = fx_seq("YingZuo_Fx_Skill2_Slide_Tu_Fire_", 1, 4)
	b.boom = fx_seq("YingZuo_Fx_Skill2_Slide_Tu_Fire_", 6, 22)
	b.position = Vector2(f.position.x + f.facing * 110.0, f.position.y - 110.0)
	f.get_parent().add_child(b)


func _thunder() -> void:
	var e = nearest_enemy(620.0)
	var th = ThunderScript.new()
	for i in range(18, 49):
		if i != 25:
			var one: Array = fx_seq("YingZuo_Skill1_", i, i)
			if not one.is_empty():
				th.tex[i] = one[0]
	var bolt: Array = fx_seq("YingZuo_Fx_Skill2_Stage3_Shan_Dian_Fx2_", 1, 9)
	for i in bolt.size():
		th.tex[100 + i] = bolt[i]
	th.target = e
	th.ground = e.position if e != null else Vector2(f.position.x + f.facing * 220.0, f.ground_y)
	f.get_parent().add_child(th)
	if e == null:
		return
	var dmg: float = float(f.stat("skill2_damage", 50.0)) * f.dmg_mult
	for o in ArenaUtil.fighters(f):
		if o.team != f.team and not o.is_dead() and absf(o.position.x - e.position.x) <= 100.0 and absf(o.ground_y - e.ground_y) <= 80.0:
			if o.can_be_grabbed() and o.invuln <= 0.0:
				var h = ShockScript.new()
				h.victim = o
				h.spot = Vector2(o.position.x, o.ground_y)
				h.face = 1 if o.position.x >= f.position.x else -1
				th.add_child(h)
				th.holds.append(h)
				o.grab(h)
				_direct(o, dmg)
			else:
				o.take_hit(dmg, 1 if o.position.x >= f.position.x else -1, true, f)


func _amaterasu() -> void:
	var old: Array = f.get_tree().get_nodes_in_group("amaterasu")
	if old.size() >= 2:   # paling banyak dua kobaran di arena
		old[0].queue_free()
	var e = nearest_enemy(1200.0)
	var a = AmaterasuScript.new()
	a.owner_f = f
	a.tex = fx_seq("YingZuo_Fx_Ultimate_Can_Yu_Fire_", 1, 6)
	a.dps = float(f.stat("amaterasu_dps", 5.0))
	var x: float = e.position.x if e != null else f.position.x + f.facing * 200.0
	a.position = Vector2(clampf(x, 60.0, 1220.0), e.ground_y if e != null else f.ground_y)
	if f.lane_max > f.lane_min:
		a.z_index = clampi(int((a.position.y - 400.0) / 12.0) - 1, 0, 19)
	f.get_parent().add_child(a)


## ATK di atas elang: tornado (efek Kong Zhong milik Tatsumaki) di musuh terdekat; korbannya berputar.
func _wind_attack() -> void:
	var e = nearest_enemy(700.0)
	var x: float = f.position.x + f.facing * 260.0
	var y: float = f.ground_y
	if e != null:
		x = e.position.x
		y = e.ground_y
		if absf(x - f.position.x) > 1.0:
			f.facing = 1 if x > f.position.x else -1
	fx_play_tex(Vector2(x, y - 195.0), fx_seq("LongJuan_Fx_Kong_Zhong_3a_Fx_", 1, 13), {"fps": 16.0, "scale": 1.6})
	var dmg: float = float(f.stat("wind_damage", 20.0)) * f.dmg_mult
	for o in ArenaUtil.fighters(f):
		if o.team != f.team and not o.is_dead() and absf(o.position.x - x) <= 110.0 and absf(o.ground_y - y) <= 80.0:
			if o.is_grabbed():   # sedang tersetrum: tetap kena damage
				_direct(o, dmg)
				continue
			var before: float = o.hp
			o.take_hit(dmg, 1 if o.position.x >= f.position.x else -1, false, f)
			if not o.is_dead() and o.hp < before:   # hanya berputar kalau benar-benar kena
				var w = VortexScript.new()   # hanya memutar badan korban
				w.victim = o
				w.duration = 0.6
				w.turns = 1.0
				w.lift = 35.0
				f.get_parent().add_child(w)


func ult_cost() -> float:
	return float(f.stat("ult_cost", 80.0))


func ult_duration() -> float:
	return 1.2


func ult_ai_range() -> Vector2:
	return Vector2(0.0, 320.0)


func ult_start() -> void:
	_step = 0


func ult_update(t: float, _delta: float) -> bool:
	if _step == 0 and t >= 0.7:
		_step = 1
		var m = EagleScript.new()
		m.f = f
		var order: Array = []   # satu kepakan mulus (frame 7 dan 11 posenya lain, badan jadi loncat)
		for i in [8, 12, 9, 10, 9, 12]:
			order.append("Ying_Misc01_%03d" % i)
		m.fly = fx_tex(order)
		m.puff = fx_seq("Ying_Misc01_", 13, 20)
		m.ring = fx_seq("Ying_Misc01_", 21, 27)
		m.on_attack = _wind_attack
		f.mounted_on(m)
	return t >= ult_duration()
