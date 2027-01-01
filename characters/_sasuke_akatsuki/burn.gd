extends Node2D
## Api hitam kecil yang menempel di badan musuh: menguras HP tiap detik.

var victim = null
var source = null
var tex: Array = []
var dps := 5.0
var left := 30.0
var t := 0.0
var _tick := 1.0


## Bakar `e`; bila sudah terbakar, waktunya diulang.
static func ignite(e, by, frames: Array, damage: float, seconds: float) -> void:
	for c in e.get_children():
		if c.has_meta("amaterasu_burn") and not c.is_queued_for_deletion():
			c.left = seconds
			return
	var b = (load("res://characters/_sasuke_akatsuki/burn.gd") as GDScript).new()
	b.victim = e
	b.source = by
	b.tex = frames
	b.dps = damage
	b.left = seconds
	b.set_meta("amaterasu_burn", true)
	e.add_child(b)


func _process(delta: float) -> void:
	t += delta
	left -= delta
	if left <= 0.0 or victim == null or not is_instance_valid(victim) or victim.is_dead():
		queue_free()
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick += 1.0
		var by = source if source != null and is_instance_valid(source) else null
		var d: float = dps * (float(by.dmg_mult) if by != null else 1.0)
		victim.hp -= d
		if victim.hp <= 0.0:
			victim.hp = 0.0
			victim._die(Vector2(0.0, -150.0), by)
	queue_redraw()


func _draw() -> void:
	if tex.is_empty():
		return
	var lying: bool = victim.state == victim.S.DOWN
	var spots := [Vector2(-10.0, -18.0), Vector2(12.0, -52.0), Vector2(-4.0, -84.0)]
	for k in spots.size():
		var p: Vector2 = spots[k]
		if lying:
			p = Vector2(float(k - 1) * 34.0, -6.0)
		var fr: Texture2D = tex[(int(t * 10.0) + k * 2) % tex.size()]
		var sz := fr.get_size() * Vector2(0.28, 0.5)
		draw_circle(p + Vector2(0.0, -12.0), 15.0, Color(0.6, 0.0, 0.1, 0.45))
		draw_texture_rect(fr, Rect2(p + Vector2(-sz.x / 2.0, -sz.y), sz), false, Color(1.0, 0.9, 0.3, 0.95))
