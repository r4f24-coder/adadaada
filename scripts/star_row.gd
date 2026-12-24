extends Control
## Baris ikon bintang: bintang yang sudah di-up emas, yang belum abu-abu gelap (digambar dengan kode).

var count := 0
var maxv := 5


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(c: int, m: int) -> void:
	count = c
	maxv = maxi(1, m)
	queue_redraw()


func _draw() -> void:
	var s: float = size.y
	var gap: float = maxf(2.0, s * 0.15)
	var total: float = maxv * s + (maxv - 1) * gap
	var x0: float = (size.x - total) * 0.5
	for i in maxv:
		var c := Vector2(x0 + i * (s + gap) + s * 0.5, s * 0.5 + s * 0.04)
		var pts := PackedVector2Array()
		for k in 10:
			var a: float = -PI * 0.5 + PI * 0.2 * k
			var rr: float = s * 0.5 if k % 2 == 0 else s * 0.22
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		var on: bool = i < count
		draw_colored_polygon(pts, Color("ffd23f") if on else Color(0.18, 0.2, 0.26, 1.0))
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, Color("b8860b") if on else Color(0.45, 0.48, 0.55, 1.0), 2.0 if on else 1.5)
