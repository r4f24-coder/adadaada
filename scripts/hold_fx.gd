extends Node2D
## Efek yang diputar sekali lalu frame terakhirnya ditahan selama `life` detik, mengikuti satu petarung
## (mis. lingkaran naga yang mengunci musuh). Menghilang perlahan di akhir.

var frames: Array = []
var fps := 12.0
var sprite_scale := 1.5
var life := 3.0
var target = null
var offset := Vector2.ZERO
var flip := 1.0
var t := 0.0


func _process(delta: float) -> void:
	t += delta
	if target != null and is_instance_valid(target):
		position = target.position + offset
	if t >= life or frames.is_empty():
		queue_free()
		return
	modulate.a = clampf((life - t) / 0.4, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	if frames.is_empty():
		return
	var tex: Texture2D = frames[mini(int(t * fps), frames.size() - 1)]
	var sz: Vector2 = tex.get_size() * sprite_scale
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(flip, 1.0))
	draw_texture_rect(tex, Rect2(-sz / 2.0, sz), false)
