extends CanvasLayer
## Sorotan mata sharingan (gambar kiriman pemain): iris berputar lalu kilat cahaya merah.

const EYE = preload("res://characters/_sasuke_akatsuki/sharingan_eye.png")
const IRIS = preload("res://characters/_sasuke_akatsuki/sharingan_iris.png")
const LIFE := 1.25
const IRIS_CENTER := Vector2(495.0, 248.0)

var t := 0.0
var _canvas: Node2D


func _ready() -> void:
	layer = 5
	_canvas = Node2D.new()
	_canvas.draw.connect(_paint)
	add_child(_canvas)


func _process(delta: float) -> void:
	t += delta
	if t >= LIFE:
		queue_free()
		return
	_canvas.queue_redraw()


func _paint() -> void:
	var view: Vector2 = _canvas.get_viewport_rect().size
	var open := minf(1.0, t / 0.18)
	var fade := minf(1.0, (LIFE - t) / 0.2)
	_canvas.draw_rect(Rect2(Vector2.ZERO, view), Color(0.08, 0.0, 0.0, 0.55 * fade))
	var h := view.y * 0.52
	var sc := h / float(EYE.get_height())
	var strip := Rect2(0.0, (view.y - h * open) / 2.0, view.x, h * open)
	_canvas.draw_rect(strip, Color(1, 1, 1, fade))
	var sz := Vector2(EYE.get_size()) * sc * Vector2(1.0, open)
	var origin := (view - sz) / 2.0
	_canvas.draw_texture_rect(EYE, Rect2(origin, sz), false, Color(1, 1, 1, fade))
	var center := origin + IRIS_CENTER * sc * Vector2(1.0, open)
	var spin := 2.0 * t + 7.0 * t * t
	_canvas.draw_set_transform(center, spin, Vector2.ONE)
	var isz := Vector2(IRIS.get_size()) * sc * open
	_canvas.draw_texture_rect(IRIS, Rect2(-isz / 2.0, isz), false, Color(1, 1, 1, fade))
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# pendar merah berdenyut dari mata, lalu kilat merah seluruh layar
	var pulse := 0.5 + 0.5 * sin(t * 18.0)
	for k in 5:
		_canvas.draw_circle(center, (215.0 + float(k) * 28.0) * sc, Color(1.0, 0.05, 0.05, (0.07 + 0.05 * pulse) * fade))
	if t > 0.9:
		var flash := 1.0 - absf(t - 1.05) / 0.2
		_canvas.draw_rect(Rect2(Vector2.ZERO, view), Color(1.0, 0.0, 0.05, clampf(flash, 0.0, 1.0) * 0.8))
	_canvas.draw_rect(Rect2(0.0, strip.position.y - 6.0, view.x, 6.0), Color(0.8, 0.0, 0.05, fade))
	_canvas.draw_rect(Rect2(0.0, strip.end.y, view.x, 6.0), Color(0.8, 0.0, 0.05, fade))
