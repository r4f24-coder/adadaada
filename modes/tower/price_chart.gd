extends Control
## Grafik garis harga sederhana (tab TRADE). Isi lewat set_points([[waktu, harga], ...]).

var pts: Array = []


func set_points(a: Array) -> void:
	if a.size() == pts.size() and (a.is_empty() or a[a.size() - 1] == pts[pts.size() - 1]):
		return
	pts = a
	queue_redraw()


static func short(v: float) -> String:
	if v >= 1.0e9:
		return "%.2fM" % (v / 1.0e9)
	if v >= 1.0e6:
		return "%.1fjt" % (v / 1.0e6)
	return str(int(v))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.3))
	var font := ThemeDB.fallback_font
	if pts.size() < 2:
		draw_string(font, Vector2(8, size.y * 0.5 + 5), "mengumpulkan data...", HORIZONTAL_ALIGNMENT_LEFT, size.x - 16, 13, Color(1, 1, 1, 0.55))
		return
	var lo := 1.0e30
	var hi := 0.0
	for p in pts:
		lo = minf(lo, float(p[1]))
		hi = maxf(hi, float(p[1]))
	if hi - lo < 1.0:
		hi = lo + 1.0
	var t0: float = float(pts[0][0])
	var t1: float = float(pts[pts.size() - 1][0])
	if t1 - t0 < 1.0:
		t1 = t0 + 1.0
	var top := 18.0
	var bot := size.y - 6.0
	var line := PackedVector2Array()
	for p in pts:
		var x: float = 4.0 + (float(p[0]) - t0) / (t1 - t0) * (size.x - 8.0)
		var y: float = bot - (float(p[1]) - lo) / (hi - lo) * (bot - top)
		line.append(Vector2(x, y))
	var up: bool = float(pts[pts.size() - 1][1]) >= float(pts[0][1])
	var col: Color = Color("5fd68a") if up else Color("ff6b6b")
	draw_polyline(line, col, 2.0, true)
	draw_circle(line[line.size() - 1], 3.5, col)
	draw_string(font, Vector2(5, 13), "H " + short(hi), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.6))
	draw_string(font, Vector2(0, 13), "L " + short(lo), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 5.0, 11, Color(1, 1, 1, 0.6))
