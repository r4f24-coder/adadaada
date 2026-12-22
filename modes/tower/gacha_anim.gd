extends Control
## Animasi tarikan gacha (digambar dengan kode): sinar berkumpul ke tengah, bola energi membesar, lalu kilatan putih.
## Ketuk layar untuk melewati.

signal finished

const DUR := 2.3
const C := Vector2(640, 330)

var hit := false          # ada karakter di hasil tarikan: warna emas
var t := 0.0
var done := false


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed and t > 0.35 and t < DUR - 0.5:
		t = DUR - 0.5


func _process(delta: float) -> void:
	t += delta
	queue_redraw()
	if t >= DUR and not done:
		done = true
		finished.emit()


func _col(a: float) -> Color:
	return Color(1.0, 0.82, 0.3, a) if hit else Color(0.45, 0.75, 1.0, a)


func _draw() -> void:
	var p: float = clampf(t / 1.6, 0.0, 1.0)
	var e: float = p * p * (3.0 - 2.0 * p)
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.02, 0.03, 0.08, 0.93))
	# sinar yang berkumpul ke pusat
	for i in 36:
		var s: float = fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)
		var ang: float = float(i) / 36.0 * TAU + t * 0.9
		var dir := Vector2(cos(ang), sin(ang))
		var r0: float = lerpf(820.0, 70.0, e) * (0.55 + 0.45 * s)
		var ln: float = 30.0 + 120.0 * (1.0 - e) * (0.4 + s)
		draw_line(C + dir * r0, C + dir * (r0 + ln), _col(0.15 + 0.75 * p), 3.0)
	# cincin berputar
	for k in 3:
		var rr: float = lerpf(300.0, 60.0 + 26.0 * float(k), e)
		var a0: float = t * (1.6 + 0.7 * float(k)) * (1.0 if k % 2 == 0 else -1.0)
		draw_arc(C, rr, a0, a0 + TAU * 0.72, 48, _col(0.25 + 0.6 * p), 4.0 - float(k))
	# bola energi
	var orb: float = 16.0 + 92.0 * e * e + 6.0 * sin(t * 18.0)
	for k in 5:
		var f: float = 1.0 + 0.55 * float(k)
		draw_circle(C, orb * f, _col(0.5 / (f * f) * (0.4 + p)))
	draw_circle(C, orb * 0.55, Color(1, 1, 1, 0.55 + 0.4 * p))
	# kilatan putih menutup animasi
	var fl := 0.0
	if t < 1.6:
		fl = clampf((t - 1.3) / 0.3, 0.0, 1.0)
	else:
		fl = clampf(1.0 - (t - 1.6) / 0.7, 0.0, 1.0)
	if fl > 0.0:
		draw_rect(Rect2(0, 0, 1280, 720), Color(1, 1, 1, fl))
