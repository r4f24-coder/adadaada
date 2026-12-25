extends "res://scripts/moveset.gd"
## Jurus Madara (bos). Angka di stats pada madara.json.
##  S1 : Katon, bola api besar di depan (efeknya sudah ada di animasi badan)
##  S2 : melesat ke musuh terdekat, menendang, lalu Mokuton: kayu tumbuh, melukai dan mengikat musuh
##  S3 : segel penyedot: musuh ditarik ke satu titik, lalu meteor jatuh menghantam
##  ULT: berubah ke mode Susanoo selama susanoo_time detik: damage naik (idle/lari tampil biasa),
##       tiap serangan biasa menyertakan gelombang api biru Susanoo. Tidak bisa dipakai lagi selama aktif.

var _stage := 0
var _target = null   # musuh yang dikejar S2
var _spot := Vector2.ZERO
var _susanoo_until := 0   # waktu (ms) mode Susanoo berakhir; 0 = tidak aktif
var _aura_node = null   # aura Susanoo (2 frame) saat idle/lari selama mode aktif
var _mult_added := 1.0


## Daftar nama frame prefix + nomor 2 digit (a..b). fx_tex menambahkan ".png".
func _seq2(prefix: String, a: int, b: int) -> Array:
	var names: Array = []
	for i in range(a, b + 1):
		names.append("%s%02d" % [prefix, i])
	return fx_tex(names)


func skill_cost(kind: int) -> float:
	return float(f.stat("skill%d_cost" % kind, [0, 25.0, 40.0, 45.0][kind]))


func skill_cooldown(kind: int) -> float:
	return [0.0, 3.0, 7.0, 8.0][kind]


func skill_duration(kind: int) -> float:
	return float(f.stat("skill%d_duration" % kind, [0.0, 1.0, 1.6, 2.2][kind]))


func skill_ai_range(kind: int) -> Vector2:
	return [Vector2.ZERO, Vector2(80.0, 320.0), Vector2(60.0, 700.0), Vector2(60.0, 450.0)][kind]


func skill_start(kind: int) -> void:
	_stage = 0
	_target = null
	if kind == 2:
		_target = nearest_enemy(float(f.stat("skill2_target_range", 750.0)))


func skill_update(kind: int, t: float, delta: float) -> bool:
	var dur := skill_duration(kind)
	var k := t / dur
	match kind:
		1:
			f.velocity.x = 0.0
			if _stage == 0 and k >= 0.45:
				_stage = 1
				f.do_hit(float(f.stat("skill1_damage", 70.0)), float(f.stat("skill1_range", 330.0)), true)
		2:
			_kick_wood(t, k)
		3:
			f.velocity.x = 0.0
			_meteor(t, delta)
	return t >= dur


## S2: dari frame animasi tendangan, Madara melesat ke musuh terdekat, menendang, lalu kayu Mokuton tumbuh dan mengikat.
func _kick_wood(t: float, k: float) -> void:
	if _target != null and is_instance_valid(_target) and not _target.is_dead():
		var dx: float = _target.position.x - f.position.x
		f.facing = 1 if dx >= 0.0 else -1
		if k >= 0.12 and k < 0.5 and absf(dx) > 90.0:
			f.velocity.x = f.facing * float(f.stat("skill2_dash", 760.0))
		else:
			f.velocity.x = 0.0
	else:
		f.velocity.x = 0.0
	if _stage == 0 and k >= 0.5:
		_stage = 1
		f.do_hit(float(f.stat("skill2_kick_damage", 50.0)), 170.0, false)
	elif _stage == 1 and k >= 0.7:
		_stage = 2
		var sc := 2.0
		fx_play_tex(f.position + Vector2(0.0, -60.0 * sc), _seq2("muketon_", 1, 10),
				{"fps": 12.0, "scale": sc, "flip": float(f.facing)})
		var victims: Array = f.do_hit(float(f.stat("skill2_damage", 80.0)), float(f.stat("skill2_range", 340.0)), false)
		for e in victims:
			if not e.is_dead():
				e.root(float(f.stat("skill2_root", 2.0)))


# ---- S3: penyedot + meteor ---------------------------------------------------
func _meteor(t: float, delta: float) -> void:
	if _stage == 0:
		_stage = 1
		_spot = Vector2(clampf(f.position.x + f.facing * 260.0, 100.0, 1180.0), f.position.y)
		# cincin tanda di langit
		fx_play_tex(_spot + Vector2(0.0, -300.0), _seq2("Jibaku_0", 1, 3), {"fps": 6.0, "scale": 3.0})
	# tarik musuh ke titik jatuh
	if t >= 0.2 and t < 1.5:
		var radius := float(f.stat("skill3_radius", 450.0))
		var pull := float(f.stat("skill3_pull", 380.0))
		for e in ArenaUtil.fighters(f):
			if e.team == f.team or e.is_dead() or e.is_grabbed():
				continue
			if absf(e.position.x - _spot.x) <= radius:
				e.position.x = move_toward(e.position.x, _spot.x, pull * delta)
				e.root(0.2)
	if _stage == 1 and t >= 0.6:
		_stage = 2
		var sc := 3.0
		fx_play_tex(_spot + Vector2(0.0, -90.0 * sc), _seq2("Jibaku_", 1, 15), {"fps": 14.0, "scale": sc})
	elif _stage == 2 and t >= 1.4:
		_stage = 3
		f.do_hit_radius(float(f.stat("skill3_damage", 90.0)), 230.0, true, 200.0, -340.0, _spot.x)


# ---- ULTIMATE: mode Susanoo -------------------------------------------------------
func susanoo_active() -> bool:
	return _susanoo_until > 0 and Time.get_ticks_msec() < _susanoo_until and not f.is_dead()


func ult_cost() -> float:
	if susanoo_active():
		return INF   # sudah aktif
	return float(f.stat("ultimate_cost", 100.0))


func ult_duration() -> float:
	return float(f.stat("ultimate_duration", 2.0))


func ult_ai_range() -> Vector2:
	return Vector2(0.0, float(f.stat("ultimate_range", 600.0)))


func ult_start() -> void:
	_stage = 0


func ult_update(t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	var k := t / ult_duration()
	if _stage == 0 and k >= 0.1:
		_stage = 1
		# kabut biru lalu Susanoo terbentuk di sekeliling Madara (frame 01-03), mulai dari kaki Madara
		var sc := _sus_scale()
		fx_play_tex(f.position + Vector2(f.facing * 4.0 * sc, -43.0 * sc), _seq2("Madara_Skill05_", 1, 3),
				{"fps": 3.0, "scale": sc, "flip": float(f.facing)})
	elif _stage == 1 and k >= 0.7:
		_stage = 2
		_susanoo_on()
	return k >= 1.0


func _sus_scale() -> float:
	return float(f.stat("susanoo_scale", 1.8))


func _susanoo_on() -> void:
	var sec := float(f.stat("susanoo_time", 60.0))
	_susanoo_until = Time.get_ticks_msec() + int(sec * 1000.0)
	if _aura_node != null and is_instance_valid(_aura_node):
		_aura_node.queue_free()
	_aura_node = load("res://characters/madara/susanoo_aura.gd").new()
	_aura_node.owner_f = f
	_aura_node.textures = _seq2("Madara_Skill05_", 2, 3)
	_aura_node.scale_f = _sus_scale()
	f.add_child(_aura_node)
	_mult_added = float(f.stat("susanoo_mult", 1.4))
	f.dmg_mult *= _mult_added
	f.get_tree().create_timer(sec).timeout.connect(_susanoo_off)


func _susanoo_off() -> void:
	if _mult_added == 1.0 or f == null or not is_instance_valid(f):
		return
	f.dmg_mult /= _mult_added
	_mult_added = 1.0
	_susanoo_until = 0
	if _aura_node != null and is_instance_valid(_aura_node):
		_aura_node.queue_free()
	_aura_node = null


## Mode Susanoo: tiap serangan biasa memanggil tebasan Susanoo penuh (frame 04-13: lengan terangkat,
## menghantam, gelombang menyebar) = "jedam". Hantaman kena di frame ke-3 (sekitar 0,17 detik setelah pukulan).
const SLASH_FPS := 12.0
const SLASH_HIT_DELAY := 0.17

func on_attack_hit(_idx: int) -> void:
	if not susanoo_active():
		return
	var sc := _sus_scale()
	var tex: Array = _seq2("Madara_Skill05_", 4, 13)
	if tex.is_empty():
		push_warning("Madara: frame Susanoo (Madara_Skill05_04..13) tidak ditemukan")
		return
	# titik kaki Madara di dalam gambar = (496, 343) dari kanvas 1000x600 (pusat 500,300)
	fx_play_tex(f.position + Vector2(f.facing * 4.0 * sc, -43.0 * sc), tex,
			{"fps": SLASH_FPS, "scale": sc, "flip": float(f.facing)})
	f.get_tree().create_timer(SLASH_HIT_DELAY).timeout.connect(_slash_hit.bind(f.facing))


func _slash_hit(dir: int) -> void:
	if f == null or not is_instance_valid(f) or f.is_dead():
		return
	var reach := float(f.stat("susanoo_slash_reach", 450.0))
	f.do_hit_radius(float(f.stat("susanoo_slash_damage", 30.0)), reach * 0.5, false, 0.0, 0.0, f.position.x + dir * reach * 0.5)
