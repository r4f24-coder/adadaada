extends "res://scripts/moveset.gd"
## Jurus Minato (semua kode jurusnya ada di folder ini; angka di stats pada minato.json).
##  S1 : ranjau kunai Hiraishin di sekitar musuh; musuh mendekat -> Minato teleportasi & menyerang
##  S2 : kunai memburu musuh, Minato berteleportasi ke kunai, lalu rasengan melempar
##       musuh ke depan (masih bisa dipukul)
##  S3 : Hiraishin beruntun: tebas dari belakang, tebas dari depan, tendang dari atas
##  ULT: layar gelap, musuh dicengkeram melayang, serangan kilat dari banyak arah, ditutup Rasengan

const Homing = preload("res://scripts/homing_projectile.gd")
const KunaiScript = preload("res://scripts/teleport_kunai.gd")
const TrapScript = preload("res://scripts/kunai_trap.gd")
const DimScript = preload("res://scripts/ult_dim.gd")

var _stage := 0
var _victim = null
var _hits := 0
var _kunai = null
var _anchor := Vector2.ZERO   # posisi korban yang melayang saat ultimate
var _dim = null
var _next_hit := 0


func skill_cost(kind: int) -> float:
	return float(f.stat("skill%d_cost" % kind, [0, 20.0, 40.0, 50.0][kind]))


func skill_cooldown(kind: int) -> float:
	return [0.0, 3.0, 5.0, 6.0][kind]


func skill_duration(kind: int) -> float:
	return float(f.stat("skill%d_duration" % kind, [0.0, 0.7, 1.1, 2.0][kind]))


func skill_ai_range(kind: int) -> Vector2:
	return [Vector2.ZERO, Vector2(0.0, 500.0), Vector2(60.0, 220.0), Vector2(150.0, 600.0)][kind]


func skill_start(_kind: int) -> void:
	_stage = 0
	_victim = null
	_kunai = null


func skill_update(kind: int, t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	var dur := skill_duration(kind)
	match kind:
		1: _update_throw(t, dur)
		2: _update_rasengan(t, dur)
		3: _update_slash(t, dur)
	return t >= dur


# ---- S1: ranjau kunai ---------------------------------------------------
func _update_throw(t: float, dur: float) -> void:
	if _stage == 0 and t >= dur * 0.45:
		_stage = 1
		# ranjau lama milik Minato dihapus (maksimal satu set)
		for old in f.get_tree().get_nodes_in_group("kunai_traps"):
			if old.owner_f == f:
				old.queue_free()
		var e = nearest_enemy()
		var cx: float = e.position.x if e != null else f.position.x + f.facing * 300.0
		var offs := [-260.0, 140.0, 300.0]
		var n := mini(int(f.stat("skill1_count", 3)), offs.size())
		for i in range(n):
			var tr := TrapScript.new()
			tr.owner_f = f
			tr.team = f.team
			tr.textures = fx_prefix("HiraishinKunai_Move_")
			tr.sprite_scale = float(f.stat("kunai_scale", 2.0))
			tr.damage = float(f.stat("skill1_damage", 60.0))
			tr.trigger_radius = float(f.stat("skill1_trigger", 100.0))
			tr.life = float(f.stat("skill1_life", 8.0))
			tr.start = f.position + Vector2(f.facing * 30.0, -60.0)
			var x := clampf(cx + offs[i], 60.0, 1220.0)
			tr.land = Vector2(x, f.position.y - 6.0)
			f.get_parent().add_child(tr)


# ---- S2: kunai pemburu -> teleportasi ke kunai -> rasengan ----------------
func _update_rasengan(t: float, dur: float) -> void:
	if _stage == 0 and t >= dur * 0.12:
		_stage = 1
		_victim = nearest_enemy(float(f.stat("skill2_range", 800.0)))
		if _victim != null:
			_kunai = _spawn_chasing_kunai(_victim)  # saat kena, Minato teleportasi ke kunai
	elif _stage == 1 and t >= dur * 0.72:
		_stage = 2
		# kunai belum sampai: batalkan dan susul musuh langsung
		if _kunai != null and is_instance_valid(_kunai):
			_kunai.queue_free()
			if _victim != null and is_instance_valid(_victim) and not _victim.is_dead():
				var side := 1.0 if _victim.position.x >= f.position.x else -1.0
				fx_flash(f.position)
				f.teleport_to(Vector2(_victim.position.x - side * 70.0, _victim.position.y), int(side))
		_kunai = null
		# rasengan: musuh terlempar ke depan dan masih bisa dipukul
		f.do_hit_radius(float(f.stat("skill2_damage", 70.0)), float(f.stat("skill2_aoe", 260.0)), true,
				float(f.stat("skill2_launch_x", 520.0)), float(f.stat("skill2_launch_y", -380.0)))


func _spawn_chasing_kunai(victim):
	var p := Homing.new()
	p.team = f.team
	p.owner_f = f
	p.target = victim
	p.damage = float(f.stat("skill2_kunai_damage", 25.0)) * f.dmg_mult
	p.aoe_radius = float(f.stat("skill2_aoe", 260.0))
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
	return p


# ---- S3: Hiraishin beruntun --------------------------------------------
func _live_victim():
	if _victim == null or not is_instance_valid(_victim) or _victim.is_dead():
		return null
	return _victim


func _blink(pos: Vector2, face: int) -> void:
	fx_flash(f.position)
	f.teleport_to(pos, face)
	fx_flash(f.position, "Hiraishin2Effect_")


func _update_slash(t: float, dur: float) -> void:
	var k := t / dur
	if _stage == 0 and k >= 0.2:
		_stage = 1
		_victim = nearest_enemy(float(f.stat("skill3_range", 600.0)))
		var e = _live_victim()
		if e != null:
			# 1) muncul di belakang musuh lalu tebas
			var behind: float = e.position.x - e.facing * 80.0
			_blink(Vector2(behind, e.position.y), int(e.facing))
			f.do_hit_radius(float(f.stat("skill3_damage", 70.0)) * 0.5, float(f.stat("skill3_aoe", 260.0)), false)
	elif _stage == 1 and k >= 0.42:
		_stage = 2
		var e2 = _live_victim()
		if e2 != null:
			# 2) menghilang, muncul dari depan, tebas kedua
			var front: float = e2.position.x + e2.facing * 80.0
			_blink(Vector2(front, e2.position.y), int(-e2.facing))
			f.do_hit_radius(float(f.stat("skill3_damage", 70.0)) * 0.5, float(f.stat("skill3_aoe", 260.0)), false)
	elif _stage == 2 and k >= 0.62:
		_stage = 3
		var e3 = _live_victim()
		if e3 != null:
			# 3a) muncul di atas musuh
			_blink(Vector2(e3.position.x - 20.0, maxf(e3.position.y - 220.0, 80.0)), int(1.0 if e3.position.x >= f.position.x else -1.0))
	elif _stage == 3 and k >= 0.8:
		_stage = 4
		var e4 = _live_victim()
		if e4 != null:
			# 3b) tendang dari atas: mendarat di samping musuh, musuh terlempar
			var side := 1.0 if e4.position.x >= f.position.x else -1.0
			_blink(Vector2(e4.position.x - side * 70.0, e4.position.y), int(side))
			f.do_hit_radius(float(f.stat("skill3_damage", 70.0)), float(f.stat("skill3_aoe", 260.0)), true, 420.0, -380.0)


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
	_next_hit = 0
	_victim = null
	f.holding = false
	f.play_cutin("ultimate")


func on_kill(_victim_unit) -> void:
	f.play_cutin("kill")


func grab_hold_position() -> Vector2:
	return _anchor if _stage >= 1 else f.position


func grab_drain() -> float:
	return 0.0


func _ult_cleanup() -> void:
	if _dim != null and is_instance_valid(_dim):
		_dim.close()
	_dim = null


func ult_update(t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	var dur := ult_duration()
	var k := t / dur
	# 1) layar gelap, teleportasi ke musuh, musuh dicengkeram dan terangkat
	if _stage == 0 and k >= 0.1:
		_stage = 1
		_dim = DimScript.new()
		f.get_parent().add_child(_dim)
		_dim.target_alpha = float(f.stat("ultimate_dark", 0.0))
		_victim = nearest_enemy(float(f.stat("ultimate_range", 700.0)))
		var e = _live_victim()
		if e != null:
			var side := 1.0 if e.position.x >= f.position.x else -1.0
			fx_flash(f.position)
			f.teleport_to(Vector2(e.position.x - side * 90.0, e.position.y), int(side))
			if e.can_be_grabbed():
				e.grab(f)
				f.holding = true
				_anchor = Vector2(e.position.x, e.position.y - float(f.stat("ultimate_lift", 150.0)))
			else:
				_victim = null
	# 2) serangan kilat dari banyak arah (korban tetap melayang)
	var n := int(f.stat("ultimate_hits", 8))
	if _stage == 1:
		var e2 = _live_victim()
		if e2 == null:
			_stage = 3
		else:
			while _next_hit < n and k >= 0.2 + 0.45 * float(_next_hit) / float(maxi(n, 1)):
				var i := _next_hit
				_next_hit += 1
				var from: Vector2 = f.position
				var ang: float = [PI, 0.0, -PI / 2.0, PI * 0.75, PI * 0.25, -PI * 0.25, -PI * 0.75, PI / 2.0][i % 8]
				var pos := Vector2(_anchor.x, _anchor.y) + Vector2(cos(ang), sin(ang)) * 120.0
				pos.y = minf(pos.y, f.ground_y)
				pos.x = clampf(pos.x, 50.0, 1230.0)
				f.teleport_to(pos, int(1.0 if _anchor.x >= pos.x else -1.0))
				if _dim != null:
					_dim.streak(from + Vector2(0, -40), pos + Vector2(0, -40))
				fx_flash(pos, "Hiraishin2Effect_")
				hit_fx(_anchor + Vector2(randf_range(-20.0, 20.0), 30.0), "blue_damge_", 2.2)
				for ev in f.enemies_around(_anchor.x, e2.ground_y, float(f.stat("ultimate_aoe", 320.0))):
					ev._drain(float(f.stat("ultimate_hit_damage", 20.0)) * f.dmg_mult)
				if e2.is_dead():
					_stage = 3
					break
			if _stage == 1 and _next_hit >= n and k >= 0.72:
				_stage = 2
	# 3) Rasengan penutup: korban diturunkan, Minato muncul di sisinya, melempar jauh
	if _stage == 2:
		_stage = 3
		var e3 = _live_victim()
		if e3 != null:
			e3.position = Vector2(_anchor.x, f.ground_y)
			e3.release_grab()
			f.holding = false
			var side3 := 1.0 if e3.position.x >= f.position.x else -1.0
			fx_flash(f.position)
			f.teleport_to(Vector2(e3.position.x - side3 * 80.0, e3.position.y), int(side3))
			e3.state_t = 0.0
			f.do_hit_radius(float(f.stat("ultimate_final_damage", 120.0)), float(f.stat("ultimate_aoe", 320.0)), true, 650.0, -450.0)
	if k >= 1.0:
		f.holding = false
		var e5 = _live_victim()
		if e5 != null and e5.is_grabbed():
			e5.position.y = f.ground_y
			e5.release_grab()
		_ult_cleanup()
	return k >= 1.0
