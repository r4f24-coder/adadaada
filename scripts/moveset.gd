extends RefCounted
const ArenaUtil = preload("res://scripts/arena_util.gd")
## Kelas dasar jurus karakter.
## Setiap karakter punya satu skrip turunan di characters/<id>/<id>.gd yang meng-override
## fungsi di bawah. Jurus yang tidak di-override dianggap tidak tersedia.
## `f` adalah petarung pemilik jurus (scripts/fighter.gd). Fungsi bantu yang boleh dipakai:
##   f.do_hit(damage, jarak, knockdown)   serang musuh di depan
##   f.stat("kunci", bawaan)              baca angka dari blok "stats" di JSON karakter
##   f.facing, f.position, f.velocity, f.team, f.dmg_mult, f.get_parent()
##   musuh.grab(f) / musuh.release_grab() / musuh.is_grabbed() / musuh.grabber

const _AtlasBase = preload("res://scripts/atlas.gd")

static var _atlas_cache := {}  # path plist -> atlas (efek jurus, dimuat sekali)

var f = null  # petarung pemilik (diisi otomatis)


## Atlas efek jurus. Path plist dibaca dari stats.fx_plist (JSON karakter).
func fx_atlas():
	var path := str(f.stat("fx_plist", ""))
	if path == "":
		return null
	if not _atlas_cache.has(path):
		var at = _AtlasBase.new()
		if not at.load_sheet(path):
			push_warning("Efek jurus: " + at.error)
		_atlas_cache[path] = at
	return _atlas_cache[path]


## Semua tekstur efek yang namanya berawalan `prefix`, urut nomor.
func fx_prefix(prefix: String) -> Array:
	var out: Array = []
	var at = fx_atlas()
	if at == null:
		return out
	for n in at.names_with_prefix(prefix):
		var tex = at.get_texture(n)
		if tex != null:
			out.append(tex)
	return out


## Musuh hidup terdekat (jarak horizontal) dalam `max_dist`, atau null.
func nearest_enemy(max_dist: float = 1.0e9):
	var best = null
	var best_d := max_dist
	for e in ArenaUtil.fighters(f):
		if e.team == f.team or e.is_dead():
			continue
		var d: float = absf(e.position.x - f.position.x)
		if d <= best_d:
			best = e
			best_d = d
	return best


## Cengkeram musuh terdekat di depan dalam `reach` (yang boleh dicengkeram). Mengembalikan korbannya atau null.
## Untuk menahannya lewat jurus: set f.holding = true, override grab_hold_position(); lepas dengan f.holding = false.
func try_grab(reach: float):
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
		best.grab(f)
	return best


## Kilatan teleportasi di posisi `pos`.
func fx_flash(pos: Vector2, prefix: String = "HiraishinEffect_") -> void:
	var fl = load("res://scripts/teleport_kunai.gd").new()
	fl.flash_only = true
	fl.start = pos + Vector2(0, -40)
	f.get_parent().add_child(fl)
	# efek kilat teleportasi dari atlas bersama (res://fx/); lingkaran bawaan tetap tampil bila gambar tidak ada
	if load("res://scripts/fx.gd").play_exists(prefix):
		fl.skip_circle = true
		load("res://scripts/fx.gd").play(f.get_parent(), pos + Vector2(0, -50), prefix, {"fps": 18.0, "scale": 2.4})


## Semua atlas efek karakter: stats.fx_plist (satu) dan/atau stats.fx_plists (daftar).
func _all_atlases() -> Array:
	var paths: Array = []
	var one := str(f.stat("fx_plist", ""))
	if one != "":
		paths.append(one)
	for p in f.stat("fx_plists", []):
		paths.append(str(p))
	var out: Array = []
	for path in paths:
		if not _atlas_cache.has(path):
			var at = _AtlasBase.new()
			if not at.load_sheet(path):
				push_warning("Efek jurus: " + at.error)
			_atlas_cache[path] = at
		out.append(_atlas_cache[path])
	return out


## Tekstur dari daftar nama frame (dicari di semua atlas efek). ".png" boleh dihilangkan.
func fx_tex(names: Array) -> Array:
	var out: Array = []
	var ats := _all_atlases()
	for n in names:
		var key := str(n)
		if not key.ends_with(".png"):
			key += ".png"
		for at in ats:
			if at.has_frame(key):
				var t = at.get_texture(key)
				if t != null:
					out.append(t)
				break
	return out


## Tekstur berurutan: prefix + nomor 3 digit dari a sampai b, mis. fx_seq("Deidara_Skill01_", 1, 5).
func fx_seq(prefix: String, a: int, b: int) -> Array:
	var names: Array = []
	for i in range(a, b + 1):
		names.append("%s%03d" % [prefix, i])
	return fx_tex(names)


## Putar efek dari daftar tekstur di `pos` (opts: fps, scale, duration, flip, tint).
func fx_play_tex(pos: Vector2, tex: Array, opts: Dictionary = {}) -> void:
	load("res://scripts/fx.gd").play_tex(f.get_parent(), pos, tex, opts)


## Putar efek dari atlas fx di `pos` (opts: fps, scale, duration, flip, tint).
func fx_play(pos: Vector2, prefix: String, opts: Dictionary = {}) -> void:
	load("res://scripts/fx.gd").play(f.get_parent(), pos, prefix, opts)


## Sama seperti fx_play tetapi setelah `delay` detik.
func fx_later(delay: float, pos: Vector2, prefix: String, opts: Dictionary = {}) -> void:
	f.get_tree().create_timer(delay).timeout.connect(_fx_later_do.bind(pos, prefix, opts))


func _fx_later_do(pos: Vector2, prefix: String, opts: Dictionary) -> void:
	if f != null and is_instance_valid(f):
		fx_play(pos, prefix, opts)


## Percikan saat memukul di posisi `pos` (prefix: "red_damge_", "blue_damge_", "bottom_damage_").
func hit_fx(pos: Vector2, prefix: String = "red_damge_", sc: float = 2.0) -> void:
	load("res://scripts/fx.gd").play(f.get_parent(), pos, prefix, {"fps": 24.0, "scale": sc})


# ---------------------------------------------------------------- jurus S1 dan S2
# kind: 1 = tombol S1, 2 = tombol S2

## Energi yang dipakai. INF = jurus tidak tersedia.
func skill_cost(_kind: int) -> float:
	return INF


func skill_cooldown(_kind: int) -> float:
	return 0.0


## Lama animasi jurus (detik). Frame animasi "skill1"/"skill2" diputar pas selama ini.
func skill_duration(_kind: int) -> float:
	return 0.4


## Jarak (min, maks) antara petarung dan lawan saat CPU boleh memakai jurus ini.
func skill_ai_range(_kind: int) -> Vector2:
	return Vector2.ZERO


func skill_start(_kind: int) -> void:
	pass


## Dipanggil tiap frame selama jurus. t = detik sejak mulai. Kembalikan true bila selesai.
func skill_update(_kind: int, _t: float, _delta: float) -> bool:
	return true


# ---------------------------------------------------------------- ultimate (tombol ULT)

func ult_cost() -> float:
	return INF


## Lama animasi "ultimate" sebelum frame terakhir ditahan (detik).
func ult_duration() -> float:
	return 1.0


func ult_ai_range() -> Vector2:
	return Vector2.ZERO


func ult_start() -> void:
	pass


## Kembalikan true bila ultimate selesai.
func ult_update(_t: float, _delta: float) -> bool:
	return true


## Dipanggil saat ultimate berakhir atau terputus (terkena pukulan).
func ult_end() -> void:
	pass


## Dipanggil sekali saat jurus dipasang ke petarung (untuk menambah node efek).
func attached() -> void:
	pass


## Dipanggil tepat setelah serangan biasa ke-`idx` (0..2) mengenai (untuk efek tambahan, mis. mode transformasi).
func on_attack_hit(_idx: int) -> void:
	pass


## Dipanggil saat petarung ini berhasil membunuh `victim` (serangan apa pun).
func on_kill(_victim) -> void:
	pass


# ---------------------------------------------------------------- korban cengkeraman
# Dipanggil pada moveset penyerang saat musuh berstatus dicengkeram (f.grab).

## Posisi dunia tempat korban ditahan.
func grab_hold_position() -> Vector2:
	return f.position


## HP korban berkurang per detik.
func grab_drain() -> float:
	return 0.0
