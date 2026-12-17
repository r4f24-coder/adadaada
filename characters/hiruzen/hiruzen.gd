extends "res://scripts/moveset.gd"
## Jurus karakter ini. Semua kode jurusnya ada di folder ini.
## S1 = memanggil shuriken pengejar, S2 = dash, ULT = cengkeram, kunci musuh, kuras HP sampai mati.
## Angka-angka diatur di bagian "stats" pada hiruzen.json.

const Homing = preload("res://scripts/homing_projectile.gd")
const AtlasScript = preload("res://scripts/atlas.gd")

static var _fx_atlas = null      # atlas efek (dimuat sekali)
static var _fx_path := ""

var _hit_done := false
var _target = null  # korban ultimate


func _fx_textures() -> Array:
	var path := str(f.stat("shuriken_plist", "res://characters/hiruzen/Hiruzen_Skill.plist"))
	if _fx_atlas == null or _fx_path != path:
		_fx_atlas = AtlasScript.new()
		_fx_path = path
		if not _fx_atlas.load_sheet(path):
			push_warning("Efek shuriken: " + _fx_atlas.error)
	var out: Array = []
	for n in f.stat("shuriken_frames", ["HugeSRK_Move_001.png"]):
		var tex = _fx_atlas.get_texture(str(n))
		if tex != null:
			out.append(tex)
	return out


# ---------------------------------------------------------------- S1 dan S2

func skill_cost(kind: int) -> float:
	if kind == 1:
		return float(f.stat("skill1_cost", 30.0))
	return float(f.stat("skill2_cost", 40.0))


func skill_cooldown(kind: int) -> float:
	return 2.5 if kind == 1 else 3.0


func skill_duration(kind: int) -> float:
	return float(f.stat("skill1_duration", 1.0)) if kind == 1 else 0.3


func skill_ai_range(kind: int) -> Vector2:
	return Vector2(150.0, 700.0) if kind == 1 else Vector2(150.0, 350.0)


func skill_start(_kind: int) -> void:
	_hit_done = false


func skill_update(kind: int, t: float, _delta: float) -> bool:
	if kind == 1:  # panggil shuriken pengejar
		f.velocity.x = 0.0
		if not _hit_done and t >= skill_duration(1) * float(f.stat("skill1_summon_at", 0.5)):
			_hit_done = true
			_summon_shuriken()
		return t >= skill_duration(1)
	# dash
	f.velocity.x = f.facing * 750.0
	if not _hit_done and t >= 0.12:
		_hit_done = true
		f.do_hit(float(f.stat("skill2_damage", 20.0)), 120.0, true)
	return t >= 0.3


func _summon_shuriken() -> void:
	var tex := _fx_textures()
	var n := int(f.stat("skill1_count", 3))
	for i in n:
		var p := Homing.new()
		p.team = f.team
		p.damage = float(f.stat("skill1_damage", 30.0)) * f.dmg_mult
		p.textures = tex
		p.sprite_scale = float(f.stat("shuriken_scale", 1.0))
		p.spin = float(f.stat("shuriken_spin", 14.0))
		p.speed = float(f.stat("skill1_speed", 620.0))
		p.hover_time = float(f.stat("skill1_hover", 0.45)) + i * 0.15
		var spread := float(i) - float(n - 1) / 2.0
		p.position = f.position + Vector2(f.facing * 30.0 + spread * 45.0, -120.0 - absf(spread) * 10.0)
		p.hover_vel = Vector2(spread * 30.0, -50.0)
		f.get_parent().add_child(p)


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


func ult_update(t: float, _delta: float) -> bool:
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
	for e in f.get_tree().get_nodes_in_group("fighters"):
		if e.team == f.team or e.is_dead() or e.is_grabbed():
			continue
		var dx: float = (e.position.x - f.position.x) * f.facing
		if dx > -20.0 and dx < reach and absf(e.position.y - f.position.y) < 120.0 and dx < best_d:
			best = e
			best_d = dx
	if best != null:
		_target = best
		best.grab(f)


func grab_hold_position() -> Vector2:
	var dist := float(f.stat("ultimate_hold_distance", 520.0))
	var lift := float(f.stat("ultimate_lift", 60.0))
	return f.position + Vector2(f.facing * dist, -lift)


func grab_drain() -> float:
	return float(f.stat("ultimate_drain", 80.0))
