extends "res://scripts/moveset.gd"
## Jurus Hashirama (semua kode jurusnya ada di folder ini; angka di stats pada hashirama.json).
##  S1 : naga kayu menukik ke musuh lalu meledak jadi batu dan debu
##  S2 : golem kayu raksasa muncul, mencengkeram musuh lalu menghantamnya ke tanah
##  S3 : panggil gerbang kayu (Mon) yang mengikat musuh sehingga tidak bisa bergerak
##  ULT: patung raksasa muncul, petir cabang oranye menyambar musuh bertubi-tubi sampai mati

const RootSummon = preload("res://scripts/root_summon.gd")

var _stage := 0
var _golem := false
var _victim = null
var _tick_t := 0.0
var _ticks_left := 0
var _per_hit := 0.0


func skill_cost(kind: int) -> float:
	return float(f.stat("skill%d_cost" % kind, [0, 25.0, 40.0, 45.0][kind]))


func skill_cooldown(kind: int) -> float:
	return [0.0, 2.0, 5.0, 8.0][kind]


func skill_duration(kind: int) -> float:
	return float(f.stat("skill%d_duration" % kind, [0.0, 1.2, 1.9, 0.9][kind]))


func skill_ai_range(kind: int) -> Vector2:
	return [Vector2.ZERO, Vector2(80.0, 330.0), Vector2(100.0, 380.0), Vector2(150.0, 700.0)][kind]


func skill_start(_kind: int) -> void:
	_stage = 0
	_golem = false
	_victim = null
	f.holding = false


func skill_update(kind: int, t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	var dur := skill_duration(kind)
	match kind:
		1: _update_thrust(t, dur)
		2: _update_grab(t, dur)
		3: _update_gate(t, dur)
	if t >= dur:
		f.holding = false
		return true
	return false


# ---- S1: naga kayu menukik ---------------------------------------------------
var _dragon_x := 0.0


func _fx_scale_y(h: float, sc: float) -> float:
	return f.position.y - h * sc * 0.5


func _update_thrust(t: float, dur: float) -> void:
	if _stage == 0 and t >= dur * 0.12:
		_stage = 1
		var e = nearest_enemy(float(f.stat("skill1_reach", 480.0)))
		var dist := 320.0
		if e != null:
			dist = clampf(absf(e.position.x - f.position.x), 120.0, float(f.stat("skill1_reach", 480.0)))
		_dragon_x = f.position.x + f.facing * dist
		var tex := fx_seq("Hashirama_Fx_Skill1_WoodDragon_", 1, 13)
		fx_play_tex(Vector2(_dragon_x - f.facing * 60.0, _fx_scale_y(265.0, 1.7)), tex, {"fps": 16.0, "scale": 1.7, "flip": float(f.facing)})
	elif _stage == 1 and t >= dur * 0.12 + 13.0 / 16.0 * 0.78:
		_stage = 2
		f.do_hit(float(f.stat("skill1_damage", 70.0)), float(f.stat("skill1_reach", 480.0)) + 60.0, true)
		var imp := fx_seq("Hashirama_Fx_Skill1_WoodDragon_", 14, 26)
		fx_play_tex(Vector2(_dragon_x, f.position.y - 150.0), imp, {"fps": 18.0, "scale": 3.0, "flip": float(f.facing)})


# ---- S2: cengkeram + banting ----------------------------------------------
func _update_grab(t: float, dur: float) -> void:
	if not _golem and t >= 0.08:
		_golem = true
		var gt := fx_seq("HashiramaFounding_Skill2_Stage1_Golem_", 1, 11)
		fx_play_tex(Vector2(f.position.x + f.facing * 50.0, f.position.y - 200.0 * 1.7 * 0.5 + 6.0), gt, {"fps": 9.0, "scale": 1.7, "flip": float(f.facing)})
		fx_play_tex(Vector2(f.position.x + f.facing * 50.0, f.position.y - 40.0), fx_seq("Hashirama_Fx_SmallHand_Dust_", 1, 8), {"fps": 14.0, "scale": 2.4})
	if _stage == 0 and t >= dur * 0.35:
		_stage = 1
		_victim = try_grab(float(f.stat("skill2_reach", 380.0)))
		f.holding = _victim != null
		if _victim != null:
			fx_play_tex(_victim.position + Vector2(0, -90), fx_seq("Hashirama_Fx_Skill2_SmallHand_Buddha_", 5, 7), {"fps": 7.0, "scale": 2.6})
	elif _stage == 1 and t >= dur * 0.62:
		_stage = 2
		if _victim != null and is_instance_valid(_victim) and _victim.is_grabbed():
			var vp: Vector2 = _victim.position
			fx_play_tex(vp + Vector2(0, -90), fx_seq("Hashirama_Fx_MiniUltimate_Slam_", 11, 16), {"fps": 20.0, "scale": 3.0})
			fx_play_tex(vp + Vector2(0, -70), fx_seq("Hashirama_Fx_SmallHand_Dust_", 1, 8), {"fps": 14.0, "scale": 3.2})
			fx_play_tex(vp + Vector2(0, -120), fx_seq("Hashirama_Fx_Skill2_SmallHand_Buddha_", 5, 7), {"fps": 9.0, "scale": 3.0})
			fx_play_tex(Vector2(vp.x, f.position.y - 100.0), fx_seq("HashiramaFounding_Fx_Skill2_WoodGolem_", 4, 22), {"fps": 16.0, "scale": 2.2})
			fx_play_tex(Vector2(vp.x, f.position.y - 25.0), fx_tex(["HashiramaFounding_Fx_Skill2_WoodGolem_024"]), {"duration": 1.0, "scale": 2.0})
			_victim._drain(float(f.stat("skill2_slam_damage", 40.0)) * f.dmg_mult)
			if not _victim.is_dead():
				_victim.release_grab()
				_victim.launch(Vector2(f.facing * 320.0, -300.0))
		f.holding = false


func grab_hold_position() -> Vector2:
	if f.state == f.S.ULT:
		return _ult_hold()
	return f.position + Vector2(f.facing * float(f.stat("skill2_hold_distance", 230.0)), -float(f.stat("skill2_lift", 30.0)))


func grab_drain() -> float:
	return 0.0


# ---- S3: gerbang pengikat ---------------------------------------------------
func _update_gate(t: float, dur: float) -> void:
	if _stage == 0 and t >= dur * 0.55:
		_stage = 1
		var e = nearest_enemy(float(f.stat("skill3_range", 700.0)))
		var x: float = e.position.x if e != null else f.position.x + f.facing * 300.0
		var y: float = e.position.y if e != null else f.position.y
		var g := RootSummon.new()
		g.team = f.team
		g.owner_f = f
		g.textures = fx_prefix("Hashirama_Mon_")
		g.sprite_scale = float(f.stat("gate_scale", 1.2))
		g.width = float(f.stat("skill3_width", 260.0))
		g.fps = float(f.stat("gate_fps", 14.0))
		g.hit_frame = 4  # musuh terikat saat gerbang mendarat
		g.sink = float(f.stat("gate_sink", 30.0))
		g.root_time = float(f.stat("skill3_root", 3.0))
		g.position = Vector2(clampf(x, 80.0, 1200.0), y)
		f.get_parent().add_child(g)
		fx_later(0.3, g.position + Vector2(0, -50), "smk_", {"fps": 12.0, "scale": 3.4})


# ---- ULTIMATE: patung raksasa + petir cabang ---------------------------------------------------
func ult_cost() -> float:
	return float(f.stat("ultimate_cost", 100.0))


func ult_duration() -> float:
	return float(f.stat("ultimate_duration", 2.4))


func ult_ai_range() -> Vector2:
	return Vector2(100.0, float(f.stat("ultimate_reach", 550.0)))


func ult_start() -> void:
	_stage = 0
	_victim = null
	_tick_t = 0.0
	_ticks_left = 0
	f.holding = false
	var statue := fx_seq("Hashirama_Skill1_Stage1_Ultimate_", 1, 8)
	fx_play_tex(Vector2(f.position.x + f.facing * 260.0, f.position.y - 460.0 * 1.5 * 0.5 + 70.0), statue,
		{"duration": ult_duration() * 0.6, "scale": 1.5, "flip": float(f.facing), "tint": Color(1, 1, 1, 0.6)})


## Fase: patung muncul (0-38%) -> musuh dicengkeram -> petir bertubi (42-78%) -> sambaran terakhir mematikan.
func ult_update(t: float, delta: float) -> bool:
	f.velocity.x = 0.0
	var dur := ult_duration()
	var k := t / dur
	if _stage == 0 and k >= 0.38:
		_stage = 1
		_victim = try_grab(float(f.stat("ultimate_reach", 550.0)))
		f.holding = _victim != null
		if _victim == null:
			# tidak ada yang bisa dicengkeram: pukulan biasa di jangkauan
			f.do_hit(float(f.stat("ultimate_damage", 9999.0)), float(f.stat("ultimate_reach", 550.0)), true)
			_stage = 3
		else:
			var n := int(f.stat("ultimate_hits", 12))
			_ticks_left = n
			_per_hit = maxf(_victim.hp, 1.0) / float(maxi(n - 1, 1))
	if _stage == 1 and k >= 0.42:
		if _victim == null or not is_instance_valid(_victim) or _victim.is_dead():
			_stage = 3
		else:
			_tick_t -= delta
			if _tick_t <= 0.0 and _ticks_left > 0:
				_tick_t = (0.78 - 0.42) * dur / float(maxi(int(f.stat("ultimate_hits", 12)), 1))
				_ticks_left -= 1
				var vp: Vector2 = _victim.position + Vector2(randf_range(-30.0, 30.0), randf_range(-110.0, -20.0))
				fx_play_tex(vp, fx_seq("Hashirama_Fx_Ultimate_Hit_", 1, 6), {"fps": 24.0, "scale": 3.0})
				if _ticks_left % 3 == 0:
					fx_play_tex(_victim.position + Vector2(0, -230.0), fx_seq("Hashirama_Fx_Ultimate_Fx_", 24, 27), {"fps": 14.0, "scale": 0.9, "tint": Color(1, 1, 1, 0.9)})
				# pukulan terakhir selalu mematikan
				_victim._drain(9999.0 if _ticks_left == 0 else _per_hit)
				if _ticks_left == 0:
					_stage = 3
					var dp: Vector2 = _victim.position
					fx_play_tex(dp + Vector2(0, -100), fx_seq("Hashirama_Fx_Buddha_Ultimate_End_", 4, 12), {"fps": 14.0, "scale": 3.0})
					fx_play_tex(dp + Vector2(0, -110), fx_seq("Hashirama_Fx_MiniUltimate_Slam_", 11, 16), {"fps": 18.0, "scale": 4.0})
	if k >= 1.0:
		if _victim != null and is_instance_valid(_victim) and not _victim.is_dead() and _victim.is_grabbed():
			_victim._drain(9999.0)
		f.holding = false
	return k >= 1.0


## Selama ultimate korban ditahan di depan Hashirama (jarak kepalan raksasa).
func _ult_hold() -> Vector2:
	return f.position + Vector2(f.facing * float(f.stat("ultimate_hold_distance", 280.0)), -float(f.stat("ultimate_lift", 20.0)))
