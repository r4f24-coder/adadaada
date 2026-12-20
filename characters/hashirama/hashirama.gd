extends "res://scripts/moveset.gd"
## Jurus Hashirama (semua kode jurusnya ada di folder ini; angka di stats pada hashirama.json).
##  S1 : naga kayu melingkar mengunci musuh beberapa detik
##  S2 : panggil golem kayu; ia mengejar musuh terdekat lalu menghantamnya ke tanah
##  S3 : panggil gerbang kayu (Mon) yang mengikat musuh sehingga tidak bisa bergerak
##  ULT: patung raksasa muncul, petir cabang oranye menyambar musuh bertubi-tubi sampai mati

const RootSummon = preload("res://scripts/root_summon.gd")
const HoldFx = preload("res://scripts/hold_fx.gd")
const GolemSummon = preload("res://scripts/golem_summon.gd")

var _stage := 0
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
	return [Vector2.ZERO, Vector2(80.0, 330.0), Vector2(100.0, 800.0), Vector2(150.0, 700.0)][kind]


func skill_start(_kind: int) -> void:
	_stage = 0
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


# ---- S1: lingkaran naga mengunci musuh ------------------------------------------
func _update_thrust(t: float, dur: float) -> void:
	if _stage == 0 and t >= dur * 0.45:
		_stage = 1
		# AOE: semua musuh dalam jangkauan (di kedua sisi) dikunci cincin naga
		var lock := float(f.stat("skill1_lock", 3.0))
		var coil := fx_seq("HashiramaEdo_Fx_Skill1_WoodStyle_Hold_", 18, 25)
		var foes: Array = f.enemies_around(f.position.x, f.ground_y, float(f.stat("skill1_reach", 480.0)) + 120.0)
		if foes.is_empty():
			var h0 := HoldFx.new()
			h0.frames = coil
			h0.fps = 12.0
			h0.sprite_scale = 1.5
			h0.life = lock
			h0.position = f.position + Vector2(f.facing * 300.0, -110.0)
			f.get_parent().add_child(h0)
			h0.z_index = 20
		for e in foes:
			var h := HoldFx.new()
			h.frames = coil
			h.fps = 12.0
			h.sprite_scale = 1.5
			h.life = lock  # frame terakhir cincin ditahan selama musuh terkunci
			e._drain(float(f.stat("skill1_damage", 35.0)) * f.dmg_mult)
			e.root(lock)
			h.target = e
			h.offset = Vector2(0, -110.0)
			h.position = e.position + h.offset
			f.get_parent().add_child(h)
			h.z_index = 20


# ---- S2: golem kayu panggilan ---------------------------------------------------
func _update_grab(t: float, dur: float) -> void:
	if _stage == 0 and t >= dur * 0.45:
		_stage = 1
		var g := GolemSummon.new()
		g.team = f.team
		g.owner_f = f
		g.idle_frames = fx_seq("HashiramaFounding_Idle_Golem_", 1, 4)
		g.walk_frames = fx_seq("HashiramaFounding_Walk_Golem_", 1, 8)
		g.attack_frames = fx_seq("HashiramaFounding_Skill2_Stage1_Golem_", 3, 11)
		g.hit_index = 5
		g.sprite_scale = float(f.stat("golem_scale", 1.7))
		g.damage = float(f.stat("skill2_damage", 70.0)) * f.dmg_mult
		g.face = f.facing
		g.position = Vector2(clampf(f.position.x + f.facing * 160.0, 60.0, 1220.0), f.position.y)
		g.on_hit = _golem_hit
		f.get_parent().add_child(g)
		g.z_index = 6
		fx_play_tex(g.position + Vector2(0, -40.0), fx_seq("Hashirama_Fx_SmallHand_Dust_", 1, 8), {"fps": 14.0, "scale": 2.4})


func _golem_hit(p: Vector2) -> void:
	if f == null or not is_instance_valid(f):
		return
	fx_play_tex(p + Vector2(0, -90), fx_seq("Hashirama_Fx_MiniUltimate_Slam_", 11, 16), {"fps": 20.0, "scale": 3.0})
	fx_play_tex(p + Vector2(0, -70), fx_seq("Hashirama_Fx_SmallHand_Dust_", 1, 8), {"fps": 14.0, "scale": 3.2})


func grab_hold_position() -> Vector2:
	if f.state == f.S.ULT:
		return _ult_hold()
	return f.position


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
				# AOE: musuh lain di sekitar korban ikut tersambar
				for ev in f.enemies_around(_victim.position.x, _victim.ground_y, float(f.stat("ultimate_aoe", 300.0))):
					if ev != _victim:
						ev._drain(9999.0 if _ticks_left == 0 else _per_hit * f.dmg_mult)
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
