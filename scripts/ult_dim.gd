extends CanvasLayer
## Layar menggelap + garis kilat kuning (dipakai ultimate Minato). Bukan kode jurus, hanya efek layar.

var canvas: Control
var alpha := 0.0
var target_alpha := 0.0
var streaks: Array = []   # {a, b, life}
var closing := false


func _ready() -> void:
	layer = 15
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.size = Vector2(1280, 720)
	canvas.draw.connect(_on_draw)
	add_child(canvas)


func streak(a: Vector2, b: Vector2) -> void:
	streaks.append({"a": a, "b": b, "life": 0.18})


func close() -> void:
	closing = true
	target_alpha = 0.0


func _process(delta: float) -> void:
	alpha = move_toward(alpha, target_alpha, delta * 5.0)
	for s in streaks:
		s.life -= delta
	streaks = streaks.filter(func(s): return s.life > 0.0)
	if closing and alpha <= 0.01 and streaks.is_empty():
		queue_free()
		return
	canvas.queue_redraw()


func _on_draw() -> void:
	canvas.draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, alpha))
	for s in streaks:
		var k: float = clampf(s.life / 0.18, 0.0, 1.0)
		canvas.draw_line(s.a, s.b, Color(1.0, 0.95, 0.4, k), 10.0 * k + 2.0)
		canvas.draw_line(s.a, s.b, Color(1, 1, 1, k), 3.0)
