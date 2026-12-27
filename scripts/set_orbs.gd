extends Node2D
## Efek set kartu Naruto & Sasuke: dua bola energi (jingga berpusar, biru berlistrik) mengorbit karakter.
## Tiap BURST_EVERY detik, bila ada musuh dekat, keduanya bertabrakan di depan dan meledak (damage area kecil).
## Dipasang sebagai anak petarung; digambar lewat kode.

const BURST_EVERY := 5.0
const MEET_LEN := 0.3      # lama kedua bola melesat ke titik tabrak
const BURST_LEN := 0.4
const REACH := 90.0        # jarak titik tabrak di depan karakter
const RADIUS := 100.0      # jangkauan ledakan
const DAMAGE_MULT := 2.0   # x damage serangan dasar

const ORANGE := Color(1.0, 0.55, 0.12)
const BLUE := Color(0.35, 0.65, 1.0)

var f = null               # petarung pemilik
var skin = null            # dipakai di menu (tanpa petarung): hanya animasi diam, tanpa semburan
var _t := 0.0
var _wait := 0.0
var _burst := -1.0         # waktu sejak bola mulai melesat; < 0 = mengorbit


func _init() -> void:
	z_index = 1


func _process(delta: float) -> void:
	_t += delta
	if f == null or not visible:
		_burst = -1.0
		queue_redraw()
		return
	if _burst < 0.0:
		_wait += delta
		if _wait >= BURST_EVERY and not f.enemies_around(f.position.x + f.facing * REACH, f.ground_y, RADIUS).is_empty():
			_wait = 0.0
			_burst = 0.0
	else:
		var before := _burst
		_burst += delta
		if before < MEET_LEN and _burst >= MEET_LEN:
			var base: float = f.atk_base if f.atk_base > 0.0 else 10.0
			f.do_hit_radius(base * DAMAGE_MULT, RADIUS, false, 0.0, 0.0, f.position.x + f.facing * REACH)
		if _burst >= MEET_LEN + BURST_LEN:
			_burst = -1.0
	queue_redraw()


func _mid_height() -> float:
	var s = f.skin if f != null else skin
	return float(s.display_height) * 0.5 if s != null and is_instance_valid(s) else 70.0


## Posisi bola ke-i pada orbit (sepasang berseberangan); z = kedalaman (-1 belakang .. 1 depan).
func _orbit(i: int) -> Vector3:
	var a := _t * 3.2 + PI * float(i)
	var h := _mid_height()
	return Vector3(cos(a) * 62.0, -h + sin(a) * 20.0 + sin(_t * 2.0 + float(i) * PI) * 8.0, sin(a))


func _draw() -> void:
	if f == null and skin == null:
		return
	var face: float = float(f.facing) if f != null else 1.0
	var meet := Vector2(face * REACH, -_mid_height())
	if _burst >= MEET_LEN:
		_draw_burst(meet, (_burst - MEET_LEN) / BURST_LEN)
		return
	for i in 2:
		var o := _orbit(i)
		var p := Vector2(o.x, o.y)
		var depth := o.z
		if _burst >= 0.0:
			var k := _burst / MEET_LEN
			p = p.lerp(meet, k * k)
			depth = 1.0
		var r := 11.0 + 2.5 * depth
		var alpha := 0.75 + 0.25 * depth
		if i == 0:
			_draw_wind(p, r, alpha)
		else:
			_draw_spark(p, r, alpha)


func _draw_wind(p: Vector2, r: float, alpha: float) -> void:
	draw_circle(p, r * 1.7, Color(ORANGE, 0.22 * alpha))
	draw_circle(p, r, Color(ORANGE, alpha))
	draw_circle(p, r * 0.5, Color(1.0, 0.92, 0.6, alpha))
	for k in 3:
		var a := _t * 14.0 + TAU * float(k) / 3.0
		draw_arc(p, r * 1.35, a, a + 1.3, 10, Color(1.0, 0.8, 0.4, alpha), 2.5)


func _draw_spark(p: Vector2, r: float, alpha: float) -> void:
	draw_circle(p, r * 1.7, Color(BLUE, 0.22 * alpha))
	draw_circle(p, r, Color(BLUE, alpha))
	draw_circle(p, r * 0.5, Color(0.9, 0.97, 1.0, alpha))
	var step := int(_t * 18.0)
	for k in 5:
		var a := TAU * float(k) / 5.0 + float(step) * 1.7
		var dir := Vector2(cos(a), sin(a))
		var side := Vector2(-dir.y, dir.x) * (5.0 if (step + k) % 2 == 0 else -5.0)
		var mid := p + dir * r * 1.5 + side
		draw_line(p + dir * r * 0.8, mid, Color(0.75, 0.9, 1.0, alpha), 2.0)
		draw_line(mid, p + dir * r * 2.2, Color(0.75, 0.9, 1.0, alpha), 1.5)


func _draw_burst(c: Vector2, k: float) -> void:
	var a := 1.0 - k
	draw_circle(c, 18.0 + 50.0 * k, Color(1.0, 0.95, 0.85, 0.5 * a * a))
	draw_arc(c, 20.0 + 80.0 * k, 0.0, TAU, 40, Color(ORANGE, a), 8.0 * a + 1.0)
	draw_arc(c, 10.0 + 62.0 * k, 0.0, TAU, 40, Color(BLUE, a), 6.0 * a + 1.0)
	for i in 12:
		var ang := TAU * float(i) / 12.0 + 0.3
		var dir := Vector2(cos(ang), sin(ang))
		draw_line(c + dir * (20.0 + 55.0 * k), c + dir * (34.0 + 85.0 * k), Color(ORANGE if i % 2 == 0 else BLUE, a), 3.0)
