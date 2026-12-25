extends Node2D
## Pusaran untuk korban jurus Tatsumaki: badan korban berputar (dan terangkat sedikit) selama
## `duration`, sambil memutar efek gambar yang mengikuti korban. Hanya visual; damage diatur skrip jurus.
## fx_center true = efek di tengah badan (bola), false = berpijak di kaki (pusaran angin).

var victim = null
var textures: Array = []
var fx_fps := 14.0
var fx_scale := 1.0
var fx_center := true
var duration := 1.0
var turns := 2.0
var lift := 45.0
var t := 0.0


func _process(delta: float) -> void:
	t += delta
	if victim == null or not is_instance_valid(victim) or victim.is_dead() or t >= duration:
		_reset()
		queue_free()
		return
	_spin()
	position = victim.position
	z_index = victim.z_index + 1
	queue_redraw()


func _body_h() -> float:
	if victim.skin != null:
		return float(victim.skin.display_height)
	return 120.0


func _spin() -> void:
	var s = victim.skin
	if s == null:
		return
	var k := clampf(t / duration, 0.0, 1.0)
	var r := k * turns * TAU
	var c := Vector2(0.0, -_body_h() * 0.5)
	s.rotation = r
	s.position = c - c.rotated(r) + Vector2(0.0, -sin(k * PI) * lift)


func _reset() -> void:
	if victim != null and is_instance_valid(victim) and victim.skin != null:
		victim.skin.rotation = 0.0
		victim.skin.position = Vector2.ZERO


func _exit_tree() -> void:
	_reset()


func _draw() -> void:
	if textures.is_empty() or victim == null or not is_instance_valid(victim):
		return
	var idx := int(t * fx_fps) % textures.size()
	var tex: Texture2D = textures[idx]
	var sz: Vector2 = tex.get_size() * fx_scale
	var y := -sz.y * 0.5 - _body_h() * 0.5 if fx_center else -sz.y
	draw_texture_rect(tex, Rect2(Vector2(-sz.x * 0.5, y), sz), false)
