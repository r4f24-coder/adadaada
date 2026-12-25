extends Node2D
## Susanoo besar di belakang Madara selama mode Susanoo (menggantikan aura bintang).
## Frame 1000x600, titik kaki Madara di (500, 359). Digambar di belakang badan, mengikuti arah hadap.

var owner_f = null
var textures: Array = []
var scale_f := 1.8
var fps := 6.0
var _t := 0.0


func _ready() -> void:
	z_index = -1
	modulate = Color(1, 1, 1, 0.7)


func _process(delta: float) -> void:
	_t += delta
	if owner_f == null or not is_instance_valid(owner_f):
		queue_free()
		return
	visible = not owner_f.is_dead()
	scale.x = float(owner_f.facing)
	queue_redraw()


func _draw() -> void:
	if textures.is_empty():
		return
	var tex: Texture2D = textures[int(_t * fps) % textures.size()]
	var s := Vector2(1000.0, 600.0) * scale_f
	draw_texture_rect(tex, Rect2(Vector2(-500.0, -359.0) * scale_f, s), false)
