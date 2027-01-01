extends Node2D
## Bola api skill 1: mengejar musuh (frame 1-4), lalu meledak di tempat kena (frame 6-22).

const ArenaUtil = preload("res://scripts/arena_util.gd")
const SPEED := 560.0
const BLAST_RADIUS := 170.0
const BALL_SCALE := 2.2   # seukuran di TES NINJA: lebih besar dari badan ninja
const BOOM_SCALE := 1.6

var owner_f = null
var target = null
var dmg := 45.0
var dir := 1
var floor_y := 620.0
var fly: Array = []
var boom: Array = []
var t := 0.0
var travelled := 0.0
var exploded := -1.0


func _ready() -> void:
	z_index = 20


func _process(delta: float) -> void:
	t += delta
	if exploded >= 0.0:
		if (t - exploded) * 18.0 >= float(boom.size()):
			queue_free()
		queue_redraw()
		return
	var step := SPEED * delta
	if target != null and is_instance_valid(target) and not target.is_dead():
		var goal: Vector2 = target.position + Vector2(0.0, -90.0)
		floor_y = target.ground_y
		position = position.move_toward(goal, step)
		if position.distance_to(goal) < 100.0:   # ujung bola sudah mengenai badan
			position.x = target.position.x
			_explode()
	else:
		position.x += dir * step
		travelled += step
		if travelled > 420.0:
			_explode()
	if t > 2.0 and exploded < 0.0:
		_explode()
	queue_redraw()


func _explode() -> void:
	exploded = t
	position.y = floor_y
	if owner_f == null or not is_instance_valid(owner_f):
		return
	for e in ArenaUtil.fighters(owner_f):
		if e.team != owner_f.team and not e.is_dead() and absf(e.position.x - position.x) <= BLAST_RADIUS and absf(e.ground_y - floor_y) <= 90.0:
			e.take_hit(dmg * owner_f.dmg_mult, 1 if e.position.x >= position.x else -1, true, owner_f)


func _draw() -> void:
	if exploded < 0.0:
		if fly.is_empty():
			return
		var tex: Texture2D = fly[int(t * 16.0) % fly.size()]
		var sz := tex.get_size() * BALL_SCALE
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(dir, 1.0))
		draw_texture_rect(tex, Rect2(-sz / 2.0, sz), false)
	elif not boom.is_empty():
		var i := mini(int((t - exploded) * 18.0), boom.size() - 1)
		var tex: Texture2D = boom[i]
		var sz := tex.get_size() * BOOM_SCALE
		# frame pertama = kawah di tanah; ledakan dan apinya berdiri di atas tanah
		var y := -sz.y / 2.0 if i == 0 else -sz.y * 0.82
		draw_texture_rect(tex, Rect2(Vector2(-sz.x / 2.0, y), sz), false)
