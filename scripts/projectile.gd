extends Node2D
const ArenaUtil = preload("res://scripts/arena_util.gd")
## Bola energi yang ditembakkan lewat skill 1.

var dir := 1
var team := 0
var damage := 15.0
var speed := 520.0
var life := 1.6
var t := 0.0


func _process(delta: float) -> void:
	t += delta
	life -= delta
	position.x += dir * speed * delta
	if life <= 0.0 or position.x < -50.0 or position.x > 1330.0:
		queue_free()
		return
	for f in ArenaUtil.fighters(self):
		if f.team == team or f.is_dead():
			continue
		if absf(f.position.x - position.x) < 35.0 and absf((f.position.y - 45.0) - position.y) < 55.0:
			f.take_hit(damage, dir, true)
			queue_free()
			return
	queue_redraw()


func _draw() -> void:
	var pulse := 1.0 + sin(t * 30.0) * 0.1
	draw_circle(Vector2.ZERO, 26.0 * pulse, Color(0.3, 0.8, 1.0, 0.25))
	draw_circle(Vector2.ZERO, 17.0 * pulse, Color(0.4, 0.9, 1.0, 0.6))
	draw_circle(Vector2.ZERO, 9.0, Color(1, 1, 1, 0.95))
	for i in 4:
		draw_line(Vector2(-dir * (24 + i * 10), (i - 1.5) * 6.0), Vector2(-dir * (50 + i * 10), (i - 1.5) * 6.0), Color(0.5, 0.9, 1.0, 0.4), 3.0)
