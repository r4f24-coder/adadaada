extends Node2D
## Pemutar efek berkanvas besar untuk jurus Tatsumaki (meteor jatuh, ledakan).
## Titik pijak = tengah-bawah kanvas frame (digeser `pad` piksel gambar ke bawah).
## fall_from > 0: efek jatuh dari ketinggian itu (piksel layar) selama fall_time, lalu hilang (meteor).

var textures: Array = []
var fps := 14.0
var scale_f := 2.0
var delay := 0.0
var loop := false
var flip := 1.0
var pad := 0.0
var fall_from := 0.0
var fall_time := 0.8
var t := 0.0


func _process(delta: float) -> void:
	t += delta
	var lt := t - delay
	if lt >= 0.0:
		if fall_from > 0.0:
			if lt >= fall_time:
				queue_free()
				return
		elif not loop and int(lt * fps) >= textures.size():
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	var lt := t - delay
	if lt < 0.0 or textures.is_empty():
		return
	var idx := int(lt * fps)
	idx = idx % textures.size() if (loop or fall_from > 0.0) else mini(idx, textures.size() - 1)
	var tex: Texture2D = textures[idx]
	var sz: Vector2 = tex.get_size() * scale_f
	var yoff := 0.0
	if fall_from > 0.0:
		yoff = -fall_from * (1.0 - clampf(lt / fall_time, 0.0, 1.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(flip, 1.0))
	draw_texture_rect(tex, Rect2(Vector2(-sz.x / 2.0, -sz.y + pad * scale_f + yoff), sz), false)
