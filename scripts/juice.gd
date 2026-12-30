extends Node2D
## "Rasa pukulan" mode 1 vs 1: hitstop, getar, kamera dinamis, impact frame ala sakuga, percikan, angka kombo.
## Menerima kejadian dari fighter.gd (sinyal `impact`). Waktu efek dihitung dengan jam asli (tidak ikut melambat).

const Game = preload("res://scripts/game.gd")
const IMPACT_GAP := 1100        # jeda minimum antar impact frame (ms), supaya layar tidak berkedip terus
const CENTER := Vector2(640, 360)

var main = null                 # versus.gd
var cam: Camera2D
var screen: Node2D              # lapisan layar (garis kecepatan, angka kombo)
var shake := 0.0
var punch := 0.0                # zoom sentakan
var stop_until := 0
var slow_until := 0
var last_stop := 0
var last_impact := -100000
var imp_t0 := 0                 # awal impact frame yang sedang berjalan (0 = tidak ada)
var imp_pos := Vector2.ZERO     # titik benturan (koordinat dunia)
var imp_seed := 0
var sil: Array = []             # [petarung, warna asli] yang sedang dibuat siluet
var sparks: Array = []          # {p, t0, big, seed}
var combo := [0, 0]
var combo_dmg := [0.0, 0.0]
var combo_at := [0, 0]
var ult_seen := {}
var _last_ms := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cam = Camera2D.new()
	cam.position = CENTER
	add_child(cam)
	cam.make_current()
	var layer := CanvasLayer.new()
	layer.layer = 16
	add_child(layer)
	screen = Node2D.new()
	screen.draw.connect(_draw_screen)
	layer.add_child(screen)
	_last_ms = Time.get_ticks_msec()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func reset() -> void:
	stop_until = 0
	slow_until = 0
	imp_t0 = 0
	shake = 0.0
	punch = 0.0
	sparks.clear()
	ult_seen.clear()
	combo = [0, 0]
	combo_dmg = [0.0, 0.0]
	_restore()
	Engine.time_scale = 1.0
	if cam != null:
		cam.position = CENTER
		cam.zoom = Vector2.ONE


func hit(victim, by, dmg: float, heavy: bool, crit: bool) -> void:
	var now := Time.get_ticks_msec()
	var ko: bool = victim.hp <= 0.0
	var dir := 1.0
	if by != null and is_instance_valid(by) and by.position.x > victim.position.x:
		dir = -1.0
	var p: Vector2 = victim.position + Vector2(-dir * 14.0, -75.0)
	sparks.append({"p": p, "t0": now, "big": heavy or ko, "seed": randi()})

	var side: int = 1 - int(victim.team)
	if side >= 0 and side < 2:
		if now - int(combo_at[side]) > 1100:
			combo[side] = 0
			combo_dmg[side] = 0.0
		combo[side] += 1
		combo_dmg[side] += dmg
		combo_at[side] = now
		combo[1 - side] = 0

	# hitstop: pukulan beruntun sangat cepat (jurus multi-hit) tidak ditahan tiap kali
	if heavy or ko or now - last_stop > 110:
		var ms := 130 if (heavy or crit) else 65
		stop_until = maxi(stop_until, now + ms)
		last_stop = now
	shake = maxf(shake, 16.0 if (heavy or ko) else 6.0)
	if heavy or ko:
		punch = maxf(punch, 0.10)

	if ko:
		slow_until = now + 1100
		_impact(p, true)
	elif heavy or crit:
		_impact(p, false)


## Kilatan hitam-putih sekejap. `force` = abaikan jeda (dipakai saat KO).
func _impact(p: Vector2, force: bool) -> void:
	var now := Time.get_ticks_msec()
	if not Game.impact_fx or (not force and now - last_impact < IMPACT_GAP):
		return
	last_impact = now
	imp_t0 = now
	imp_pos = p
	imp_seed = randi()
	stop_until = maxi(stop_until, now + 170)


## Tahap impact frame: 0 = latar putih + siluet hitam, 1 = latar hitam + siluet terang, 2 = warna + garis, -1 = selesai.
func _phase() -> int:
	if imp_t0 == 0:
		return -1
	var e := Time.get_ticks_msec() - imp_t0
	if e < 75:
		return 0
	if e < 140:
		return 1
	if e < 300:
		return 2
	imp_t0 = 0
	return -1


func _fighters() -> Array:
	var out: Array = []
	for f in [main.p1, main.p2]:
		if f != null and is_instance_valid(f):
			out.append(f)
	return out


func _restore() -> void:
	for s in sil:
		if is_instance_valid(s[0]):
			s[0].modulate = s[1]
	sil.clear()


func _silhouette(col: Color) -> void:
	if sil.is_empty():
		for f in _fighters():
			sil.append([f, f.modulate])
	for s in sil:
		if is_instance_valid(s[0]):
			s[0].modulate = col


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var dt := clampf(float(now - _last_ms) / 1000.0, 0.0, 0.05)
	_last_ms = now
	if main == null:
		return

	Engine.time_scale = 0.03 if now < stop_until else (0.3 if now < slow_until else 1.0)

	var ph := _phase()
	if ph == 0:
		_silhouette(Color(0, 0, 0, 1))
	elif ph == 1:
		_silhouette(Color(6, 6, 6, 1))
	else:
		_restore()

	var fs := _fighters()
	var ulting := false
	for f in fs:
		var u: bool = f.state == f.S.ULT
		ulting = ulting or u
		if u and not ult_seen.get(f, false):   # awal ultimate: satu impact frame
			_impact(f.position + Vector2(0, -80), false)
		ult_seen[f] = u

	# kamera: mendekat bila kedua petarung berdekatan, tetap di dalam arena
	if fs.size() == 2:
		var a: Vector2 = fs[0].position
		var b: Vector2 = fs[1].position
		var z := clampf(remap(absf(a.x - b.x), 220.0, 800.0, 1.28, 1.04), 1.04, 1.28)
		var mid := Vector2((a.x + b.x) * 0.5, 720.0)
		if ulting:
			z = 1.0
		if now < slow_until:
			z = 1.35
			mid.x = imp_pos.x
		var k := 1.0 - exp(-6.0 * dt)
		var zz: float = lerpf(cam.zoom.x - punch, z, k)
		punch = move_toward(punch, 0.0, dt * 0.6)
		var total := zz + punch
		cam.zoom = Vector2(total, total)
		var half := CENTER / total
		var tx := clampf(mid.x, half.x, 1280.0 - half.x) if total > 1.0 else CENTER.x
		var ty := 720.0 - half.y      # lantai tetap menempel di bawah layar
		cam.position = Vector2(lerpf(cam.position.x, tx, k), ty)
		cam.position.x = clampf(cam.position.x, minf(half.x, CENTER.x), maxf(1280.0 - half.x, CENTER.x))
	shake = move_toward(shake, 0.0, dt * 70.0)
	cam.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))

	sparks = sparks.filter(func(s): return now - int(s.t0) < 220)
	queue_redraw()
	screen.queue_redraw()
	main.backdrop.queue_redraw()


## Latar pengganti saat impact frame (digambar di belakang petarung).
func draw_backdrop(node: Node2D) -> void:
	var ph := _phase()
	if ph == 0 or ph == 1:
		node.draw_rect(Rect2(-300, -300, 1880, 1320), Color(0.96, 0.94, 0.9) if ph == 0 else Color(0.03, 0.0, 0.02))
		# bintang benturan di BELAKANG petarung, supaya siluetnya tetap terbaca
		var r := RandomNumberGenerator.new()
		r.seed = imp_seed + ph * 977
		var star := PackedVector2Array()
		for i in 22:
			var ang := TAU * float(i) / 22.0
			var rad := r.randf_range(150.0, 310.0) if i % 2 == 0 else r.randf_range(65.0, 95.0)
			star.append(imp_pos + Vector2.from_angle(ang) * rad)
		node.draw_colored_polygon(star, Color(1.0, 0.12, 0.08))


func _draw() -> void:
	# percikan benturan (koordinat dunia)
	var now := Time.get_ticks_msec()
	var r := RandomNumberGenerator.new()
	var ph := _phase()
	if ph == 0 or ph == 1:
		return   # saat siluet, biarkan bentuk petarung bersih
	for s in sparks:
		var k := clampf(float(now - int(s.t0)) / 220.0, 0.0, 1.0)
		r.seed = s.seed
		var big: bool = s.big
		var p: Vector2 = s.p
		var n := 11 if big else 7
		for i in n:
			var ang := TAU * float(i) / float(n) + r.randf_range(-0.25, 0.25)
			var d := Vector2.from_angle(ang)
			var far := (150.0 if big else 75.0) * r.randf_range(0.6, 1.2)
			var from := p + d * far * k
			var to := p + d * far * minf(1.0, k * 1.8 + 0.25)
			draw_line(from, to, Color(1.0, 0.85, 0.3, 1.0 - k), (9.0 if big else 6.0) * (1.0 - k) + 1.0)
			draw_line(from, to, Color(1, 1, 1, 1.0 - k), 2.5)
		if big:
			draw_arc(p, 20.0 + 130.0 * k, 0.0, TAU, 40, Color(1, 1, 1, 0.8 * (1.0 - k)), 7.0 * (1.0 - k) + 1.0)
		if k < 0.35:
			draw_circle(p, (34.0 if big else 20.0) * (1.0 - k), Color(1, 1, 1, 0.9))


func _draw_screen() -> void:
	var ph := _phase()
	if ph >= 0:
		var c: Vector2 = get_viewport().get_canvas_transform() * imp_pos
		var col := Color(0.02, 0.0, 0.0) if ph == 0 else (Color(1.0, 0.12, 0.08) if ph == 1 else Color(1, 1, 1, 0.75))
		var r := RandomNumberGenerator.new()
		r.seed = imp_seed + ph * 977
		var inner := 220.0 if ph < 2 else 280.0
		for i in 70:
			var ang := r.randf() * TAU
			var d := Vector2.from_angle(ang)
			var side := d.orthogonal() * r.randf_range(5.0, 26.0 if ph < 2 else 12.0)
			var tip := c + d * r.randf_range(inner, inner + 260.0)
			var out := c + d * 1600.0
			screen.draw_colored_polygon(PackedVector2Array([tip, out + side * 1.6, out - side * 1.6]), col)

	# angka kombo
	var now := Time.get_ticks_msec()
	var font := ThemeDB.fallback_font
	for side in 2:
		var age := now - int(combo_at[side])
		if int(combo[side]) < 2 or age > 1100:
			continue
		var pop := 1.0 + 0.6 * clampf(1.0 - float(age) / 140.0, 0.0, 1.0)
		var alpha := clampf(float(1100 - age) / 300.0, 0.0, 1.0)
		var at := Vector2(150, 250) if side == 0 else Vector2(1130, 250)
		screen.draw_set_transform(at, -0.08 if side == 0 else 0.08, Vector2(pop, pop))
		var txt := "%d HIT!" % int(combo[side])
		var col := Color("ffd23f") if int(combo[side]) < 6 else Color("ff5a36")
		screen.draw_string_outline(font, Vector2(-150, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 64, 14, Color(0, 0, 0, alpha))
		screen.draw_string(font, Vector2(-150, 0), txt, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 64, Color(col.r, col.g, col.b, alpha))
		var sub := "%d DMG" % int(combo_dmg[side])
		screen.draw_string_outline(font, Vector2(-150, 34), sub, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 26, 8, Color(0, 0, 0, alpha))
		screen.draw_string(font, Vector2(-150, 34), sub, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 26, Color(1, 1, 1, alpha))
		screen.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
