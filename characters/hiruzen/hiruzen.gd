extends "res://scripts/moveset.gd"
const ArenaUtil = preload("res://scripts/arena_util.gd")
## Jurus karakter ini. Semua kode jurusnya ada di folder ini.
## S1 = shuriken pengejar, S2 = dinding pilar, S3 = panggil monyet yang mencengkeram, ULT = cengkeram, kunci musuh, kuras HP sampai mati.
## Angka-angka diatur di bagian "stats" pada hiruzen.json.

const Homing = preload("res://scripts/homing_projectile.gd")
const PillarScript = preload("res://scripts/pillar.gd")
const ChaserScript = preload("res://scripts/chaser.gd")
const AtlasScript = preload("res://scripts/atlas.gd")

static var _fx_atlas = null      # atlas efek (dimuat sekali)
static var _fx_path := ""

var _hit_done := false
var _target = null  # korban ultimate
var _pulse := 0.0


func _fx_atlas_get():
	var path := str(f.stat("fx_plist", "res://characters/hiruzen/Hiruzen_Skill.plist"))
	if _fx_atlas == null or _fx_path != path:
		_fx_atlas = AtlasScript.new()
		_fx_path = path
		if not _fx_atlas.load_sheet(path):
			push_warning("Efek jurus: " + _fx_atlas.error)
	return _fx_atlas


## Tekstur efek dari atlas: daftar nama eksplisit atau semua frame berawalan `prefix`.
func _tex_prefix(prefix: String) -> Array:
	var at = _fx_atlas_get()
	var out: Array = []
	for n in at.names_with_prefix(prefix):
		var tex = at.get_texture(n)
		if tex != null:
			out.append(tex)
	return out


func _fx_textures() -> Array:
	var at = _fx_atlas_get()
	var out: Array = []
	for n in f.stat("shuriken_frames", ["HugeSRK_Move_001.png"]):
		var tex = at.get_texture(str(n))
		if tex != null:
			out.append(tex)
	return out


# ---------------------------------------------------------------- S1, S2, S3

func skill_cost(kind: int) -> float:
	return float(f.stat("skill%d_cost" % kind, [0, 30.0, 40.0, 50.0][kind]))


func skill_cooldown(kind: int) -> float:
	return [0.0, 2.5, 4.0, 8.0][kind]


func skill_duration(kind: int) -> float:
	return float(f.stat("skill%d_duration" % kind, [0.0, 1.0, 1.6, 0.9][kind]))


func skill_ai_range(kind: int) -> Vector2:
	return [Vector2.ZERO, Vector2(150.0, 700.0), Vector2(120.0, 420.0), Vector2(200.0, 700.0)][kind]


func skill_start(_kind: int) -> void:
	_hit_done = false


func skill_update(kind: int, t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	var dur := skill_duration(kind)
	if not _hit_done and t >= dur * float(f.stat("skill%d_summon_at" % kind, 0.5)):
		_hit_done = true
		match kind:
			1: _summon_shuriken()
			2: _summon_wall()
			3: _summon_monkey()
	return t >= dur


func _summon_shuriken() -> void:
	var tex := _fx_textures()
	var n := int(f.stat("skill1_count", 3))
	for i in n:
		var p := Homing.new()
		p.team = f.team
		p.owner_f = f
		p.damage = float(f.stat("skill1_damage", 30.0)) * f.dmg_mult
		p.textures = tex
		p.sprite_scale = float(f.stat("shuriken_scale", 1.0))
		p.spin = float(f.stat("shuriken_spin", 14.0))
		p.speed = float(f.stat("skill1_speed", 620.0))
		p.aoe_radius = float(f.stat("skill1_aoe", 220.0))
		p.hover_time = float(f.stat("skill1_hover", 0.45)) + i * 0.15
		var spread := float(i) - float(n - 1) / 2.0
		p.position = f.position + Vector2(f.facing * 30.0 + spread * 45.0, -120.0 - absf(spread) * 10.0)
		p.hover_vel = Vector2(spread * 30.0, -50.0)
		f.get_parent().add_child(p)
		fx_play(p.position, "smk_", {"fps": 18.0, "scale": 1.2})


## S2: dinding pilar muncul berurutan dari depan karakter.
func _summon_wall() -> void:
	var tex := _tex_prefix(str(f.stat("pillar_prefix", "TodonPillar_Move_")))
	var n := int(f.stat("skill2_count", 5))
	var gap := float(f.stat("skill2_gap", 95.0))
	for i in n:
		var p := PillarScript.new()
		p.team = f.team
		p.owner_f = f
		p.facing = f.facing
		p.damage = float(f.stat("skill2_damage", 40.0)) * f.dmg_mult
		p.textures = tex
		p.sprite_scale = float(f.stat("pillar_scale", 1.5))
		p.delay = i * 0.1
		p.hit_width = gap
		p.position = Vector2(f.position.x + f.facing * (110.0 + i * gap), f.position.y)
		f.get_parent().add_child(p)
		fx_later(i * 0.1, p.position + Vector2(0, -30), "smk_", {"fps": 14.0, "scale": 2.0})


## S3: panggil monyet yang mengejar lalu mencengkeram musuh (tanpa damage).
func _summon_monkey() -> void:
	# AOE: satu monyet untuk setiap musuh dalam jangkauan (maks. 4), semuanya mencengkeram
	var foes: Array = []
	for e in ArenaUtil.fighters(f):
		if e.team != f.team and not e.is_dead() and absf(e.position.x - f.position.x) <= float(f.stat("skill3_range", 800.0)):
			foes.append(e)
	foes.sort_custom(_by_dist)
	for i in maxi(mini(foes.size(), 4), 1):
		_summon_one_monkey(foes[i] if i < foes.size() else null, i)


func _by_dist(a, b) -> bool:
	return absf(a.position.x - f.position.x) < absf(b.position.x - f.position.x)


func _summon_one_monkey(foe, idx: int) -> void:
	var m := ChaserScript.new()
	m.fixed_target = foe
	m.team = f.team
	m.idle_tex = _tex_prefix("Monkey_Idle_")
	m.walk_tex = _tex_prefix("Monkey_Walk_")
	m.grab_tex = _tex_prefix("Monkey_Move_")
	m.sprite_scale = float(f.stat("monkey_scale", 1.5))
	m.faces_right = bool(f.stat("monkey_faces_right", true))
	m.speed = float(f.stat("monkey_speed", 380.0))
	m.hold_time = float(f.stat("skill3_hold", 3.0))
	m.dir = f.facing
	m.position = f.position + Vector2(f.facing * (60.0 + idx * 50.0), 0.0)
	f.get_parent().add_child(m)
	fx_play(m.position + Vector2(0, -4), "Kujiyose", {"duration": 0.9, "scale": 1.6})
	fx_play(m.position + Vector2(0, -50), "smk_", {"fps": 12.0, "scale": 2.6})


# ---------------------------------------------------------------- ultimate

func ult_cost() -> float:
	return float(f.stat("ultimate_cost", 100.0))


func ult_duration() -> float:
	return maxf(float(f.stat("ultimate_windup", 1.0)), 0.1)


func ult_ai_range() -> Vector2:
	return Vector2(150.0, float(f.stat("ultimate_reach", 600.0)))


func ult_start() -> void:
	_hit_done = false
	_target = null
	f.play_cutin("ultimate")


func on_kill(_victim) -> void:
	f.play_cutin("kill")


func ult_update(t: float, delta: float) -> bool:
	# AOE: selama korban utama ditahan, musuh lain di sekitar ikut terikat dan terkuras
	if _target != null and is_instance_valid(_target) and _target.is_grabbed():
		_pulse -= delta
		if _pulse <= 0.0:
			_pulse = 0.5
			for e in f.enemies_around(_target.position.x, _target.ground_y, float(f.stat("ultimate_aoe_radius", 320.0))):
				if e != _target:
					e._drain(float(f.stat("ultimate_aoe_damage", 18.0)) * f.dmg_mult)
					e.root(0.8)
	# Lengan sudah terjulur penuh: coba cengkeram musuh di depan.
	if not _hit_done and t >= ult_duration() * 0.95:
		_hit_done = true
		_try_grab()
	var held: bool = _target != null and is_instance_valid(_target) and _target.is_grabbed()
	if _target != null and not held:
		return true  # korban sudah mati atau lepas
	var hold := float(f.stat("ultimate_hold", 8.0))
	return t >= ult_duration() + (hold if held else 0.4)


func ult_end() -> void:
	if _target != null and is_instance_valid(_target) and _target.grabber == f:
		_target.release_grab()
	_target = null


## Cari musuh terdekat di depan dalam jangkauan, lalu cengkeram.
func _try_grab() -> void:
	var reach := float(f.stat("ultimate_reach", 600.0))
	var best = null
	var best_d := 1.0e9
	for e in ArenaUtil.fighters(f):
		if e.team == f.team or e.is_dead() or not e.can_be_grabbed():
			continue
		var dx: float = (e.position.x - f.position.x) * f.facing
		if dx > -20.0 and dx < reach and absf(e.position.y - f.position.y) < 120.0 and dx < best_d:
			best = e
			best_d = dx
	if best != null:
		_target = best
		best.grab(f)
		fx_play(best.position + Vector2(0, -80), "Kagura_", {"fps": 14.0, "scale": 3.0})


## Korban ditarik pelan-pelan dari jarak awal ke jarak dekat selama ultimate_pull_time detik.
func grab_hold_position() -> Vector2:
	var d0 := float(f.stat("ultimate_hold_distance", 520.0))
	var d1 := float(f.stat("ultimate_pull_distance", 110.0))
	var pull := maxf(float(f.stat("ultimate_pull_time", 2.5)), 0.01)
	var lift := float(f.stat("ultimate_lift", 60.0))
	var k := clampf((f.state_t - ult_duration()) / pull, 0.0, 1.0)
	return f.position + Vector2(f.facing * lerpf(d0, d1, k), -lift * (1.0 - k))


func grab_drain() -> float:
	return float(f.stat("ultimate_drain", 80.0))
