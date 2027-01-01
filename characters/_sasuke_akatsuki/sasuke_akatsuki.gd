extends "res://scripts/moveset.gd"
## Sasuke Akatsuki (uji). Baru basic attack 4 pukulan:
##  1 tebasan (petir miring)   2 sapuan (petir mendatar)   3 tusukan (petir panjang)   4 tancap pedang (kunci musuh, tusuk, sambaran petir)
## Efek yang mengikuti gerakan ada di lightning_fx.gd; di sini efek saat serangan mengenai.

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
	var dmg: float = f._atk_damage() * f.dmg_mult
	var crit: bool = f.crit_chance > 0.0 and randf() < f.crit_chance
	if crit:
		dmg *= f.crit_mult
		e._crit_label()
	e.impact.emit(e, f, dmg, true, crit)
	e._drain(dmg)
	f.energy = minf(f.max_energy, f.energy + 4.0)
	f.landed = true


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
