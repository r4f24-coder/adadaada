extends CanvasLayer
## Sorotan mata sharingan (gambar transparan kiriman pemain): iris berputar, cahaya merah, lalu kilat.

const EYE = preload("res://characters/_sasuke_akatsuki/sharingan_eye.png")
const IRIS = preload("res://characters/_sasuke_akatsuki/sharingan_iris.png")
const GLOW = preload("res://characters/_sasuke_akatsuki/sharingan_glow.png")
const LIFE := 1.3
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
	var pulse := 0.5 + 0.5 * sin(t * 16.0)
	_canvas.draw_rect(Rect2(Vector2.ZERO, view), Color(0.12, 0.0, 0.0, 0.6 * fade))
	var sc := view.y * 0.62 / float(EYE.get_height())
	var sz := Vector2(EYE.get_size()) * sc * Vector2(1.0, open)
	var origin := (view - sz) / 2.0
	var center := origin + IRIS_CENTER * sc * Vector2(1.0, open)
	# cahaya merah dari mata
	for k in 9:
		_canvas.draw_circle(center, (190.0 + float(k) * 55.0) * sc, Color(1.0, 0.05, 0.05, (0.075 + 0.025 * pulse) * fade))
	var gsz := Vector2(GLOW.get_size()) * sc * Vector2(1.0, open)
	_canvas.draw_texture_rect(GLOW, Rect2((view - gsz) / 2.0, gsz), false, Color(1, 1, 1, (0.75 + 0.25 * pulse) * fade))
	_canvas.draw_texture_rect(EYE, Rect2(origin, sz), false, Color(1, 1, 1, fade))
	var spin := 2.0 * t + 7.0 * t * t
	_canvas.draw_set_transform(center, spin, Vector2.ONE)
	var isz := Vector2(IRIS.get_size()) * sc * open
	_canvas.draw_texture_rect(IRIS, Rect2(-isz / 2.0, isz), false, Color(1, 1, 1, fade))
	_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if t > 0.95:   # kilat merah seluruh layar
		var flash := 1.0 - absf(t - 1.1) / 0.2
		_canvas.draw_rect(Rect2(Vector2.ZERO, view), Color(1.0, 0.0, 0.05, clampf(flash, 0.0, 1.0) * 0.8))
