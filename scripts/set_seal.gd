extends Node2D
## Efek set kartu Hashirama & Madara: lingkaran segel dua warna berputar di kaki karakter.
## Tiap BURST_EVERY detik, bila ada musuh dekat, segel menyala dan pilar energi menyembur (damage area).
## Dipasang sebagai anak petarung (di belakang sprite); digambar lewat kode.

const BURST_EVERY := 5.0
const CHARGE_LEN := 0.3     # segel membesar sebelum menyembur
const BURST_LEN := 0.5
const SIZE := 58.0          # jari-jari segel saat biasa
const RADIUS := 130.0       # jangkauan semburan
const DAMAGE_MULT := 2.0    # x damage serangan dasar

const WOOD := Color(0.36, 0.86, 0.42)    # Hashirama
const RED := Color(0.95, 0.26, 0.30)     # Madara
const FLAT := Transform2D(Vector2(1, 0), Vector2(0, 0.3), Vector2.ZERO)

var f = null               # petarung pemilik
var skin = null            # dipakai di menu (tanpa petarung): hanya animasi diam, tanpa semburan
var _t := 0.0
var _wait := 0.0
var _burst := -1.0         # waktu sejak segel menyala; < 0 = biasa


func _init() -> void:
	show_behind_parent = true


func _process(delta: float) -> void:
	_t += delta
	if f == null or not visible:
		_burst = -1.0
		queue_redraw()
		return
	if _burst < 0.0:
		_wait += delta
		if _wait >= BURST_EVERY and not f.enemies_around(f.position.x, f.ground_y, RADIUS).is_empty():
			_wait = 0.0
			_burst = 0.0
	else:
		var before := _burst
		_burst += delta
		if before < CHARGE_LEN and _burst >= CHARGE_LEN:
			var base: float = f.atk_base if f.atk_base > 0.0 else 10.0
			f.do_hit_radius(base * DAMAGE_MULT, RADIUS, false)
		if _burst >= CHARGE_LEN + BURST_LEN:
			_burst = -1.0
	queue_redraw()


func _draw() -> void:
	if f == null and skin == null:
		return
	var grow := clampf(_burst / CHARGE_LEN, 0.0, 1.0) if _burst >= 0.0 else 0.0
	var r := lerpf(SIZE, RADIUS * 0.8, grow)
	var alpha := 0.65 + 0.35 * grow
	draw_set_transform_matrix(FLAT)
	draw_circle(Vector2.ZERO, r, Color(WOOD, 0.08 + 0.12 * grow))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(RED, alpha), 4.0)
	draw_arc(Vector2.ZERO, r * 0.72, 0.0, TAU, 48, Color(WOOD, alpha), 3.0)
	for i in 8:
		var a := _t * 1.5 + TAU * float(i) / 8.0
		var dir := Vector2(cos(a), sin(a))
		var col := WOOD if i % 2 == 0 else RED
		draw_line(dir * r * 0.72, dir * r, Color(col, alpha), 4.0)
		draw_circle(dir * r * 0.46, 4.0, Color(col, alpha))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if _burst < CHARGE_LEN:
		return
	var k := (_burst - CHARGE_LEN) / BURST_LEN
	var fade := 1.0 - k
	for i in 8:
		var a := _t * 1.5 + TAU * float(i) / 8.0
		var foot := Vector2(cos(a) * r, sin(a) * r * 0.3)
		var h := (60.0 + 25.0 * float(i % 3)) * sin(minf(k * 1.6, 1.0) * PI * 0.5)
		var col := WOOD if i % 2 == 0 else RED
		draw_colored_polygon(PackedVector2Array([foot + Vector2(-7, 0), foot + Vector2(0, -h - 14.0), foot + Vector2(7, 0)]), Color(col, 0.85 * fade))
		draw_line(foot, foot + Vector2(0, -h), Color(1, 1, 1, 0.7 * fade), 2.0)
	draw_set_transform_matrix(FLAT)
	draw_arc(Vector2.ZERO, r + 60.0 * k, 0.0, TAU, 48, Color(1.0, 0.95, 0.85, fade), 5.0 * fade + 1.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)
