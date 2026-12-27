extends Node2D
## Semburan lumpur gelap dari tangan Kurotsuchi (melayang) ke tanah. Digambar lewat kode:
## deretan lingkaran yang makin besar ke bawah, bergelombang, lalu memudar.

const DARK := Color(0.12, 0.11, 0.145)
const LIGHT := Color(0.24, 0.20, 0.27)
const STEPS := 40

var src := Vector2.ZERO    # ujung atas (tangan)
var dst := Vector2.ZERO    # titik jatuh di tanah
var life := 1.8
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	modulate.a = clampf((life - _t) / 0.3, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var reach := clampf(_t / 0.3, 0.0, 1.0)   # semburan memanjang dari atas ke bawah
	var mid := Vector2(lerpf(src.x, dst.x, 0.75), lerpf(src.y, dst.y, 0.2))
	for pass_i in 2:
		for i in STEPS:
			var k := float(i) / float(STEPS - 1)
			if k > reach:
				break
			var p := src.lerp(mid, k).lerp(mid.lerp(dst, k), k)
			var r := lerpf(12.0, 80.0, k * k)
			p.x += sin(_t * 18.0 - k * 14.0) * r * 0.18
			if pass_i == 0:
				draw_circle(p, r, DARK)
			else:
				draw_circle(p + Vector2(sin(_t * 25.0 + i) * r * 0.4, 0.0), r * 0.3, LIGHT)
	if reach >= 1.0:
		# cipratan di titik jatuh
		for i in 14:
			var ph := fposmod(_t * 1.8 + float(i) * 0.137, 1.0)
			var side := (float(i) - 6.5) / 6.5
			var q := dst + Vector2(side * (60.0 + ph * 170.0), -sin(ph * PI) * (50.0 + float(i % 3) * 30.0))
			draw_circle(q, 16.0 * (1.0 - ph) + 3.0, DARK)
