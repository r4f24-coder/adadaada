extends Node2D
const ArenaUtil = preload("res://scripts/arena_util.gd")
## Makhluk panggilan yang mengejar musuh di tanah lalu mencengkeramnya (tanpa damage).
## Muncul (idle) -> mengejar (walk) -> menahan musuh (grab) -> hilang.
## Gambar diisi pemanggil dari atlas. Memenuhi antarmuka penahan milik fighter.gd.

var team := 0
var idle_tex: Array = []
var walk_tex: Array = []
var grab_tex: Array = []
var sprite_scale := 1.5
var faces_right := true
var speed := 380.0
var appear_time := 0.45
var hold_time := 3.0
var chase_life := 6.0
var grab_range := 55.0
var fps := 10.0

var t := 0.0
var mode := "appear"  # appear, chase, hold
var mode_t := 0.0
var target = null
var fixed_target = null   # sasaran khusus (AOE: tiap monyet mengejar musuh berbeda)
var dir := 1


func _ready() -> void:
	scale = Vector2.ZERO


# --- antarmuka penahan -------------------------------------------------
func grab_active() -> bool:
	return mode == "hold"


func grab_hold_position() -> Vector2:
	return position + Vector2(dir * 55.0, 0.0)


func grab_drain_rate() -> float:
	return 0.0


func grab_facing() -> int:
	return dir
# ----------------------------------------------------------------------


func _process(delta: float) -> void:
	t += delta
	mode_t += delta
	scale = scale.move_toward(Vector2.ONE, 6.0 * delta)
	match mode:
		"appear":
			if mode_t >= appear_time:
				_set_mode("chase")
		"chase":
			chase_life -= delta
			_acquire()
			if target == null or chase_life <= 0.0:
				queue_free()
				return
			var dx: float = target.position.x - position.x
			dir = 1 if dx >= 0.0 else -1
			if absf(dx) <= grab_range and target.can_be_grabbed():
				target.grab(self)
				_set_mode("hold")
			else:
				position.x += dir * speed * delta
		"hold":
			if target == null or not is_instance_valid(target) or not target.is_grabbed() or mode_t >= hold_time:
				_release()
				return
	queue_redraw()


func _set_mode(m: String) -> void:
	mode = m
	mode_t = 0.0


func _release() -> void:
	if target != null and is_instance_valid(target) and target.grabber == self:
		target.release_grab()
	queue_free()


func _acquire() -> void:
	if fixed_target != null and is_instance_valid(fixed_target) and not fixed_target.is_dead():
		target = fixed_target
		return
	if target != null and is_instance_valid(target) and not target.is_dead():
		return
	target = null
	var best := 1.0e9
	for f in ArenaUtil.fighters(self):
		if f.team == team or f.is_dead():
			continue
		var d := absf(f.position.x - position.x)
		if d < best:
			best = d
			target = f


func _draw() -> void:
	var frames: Array = idle_tex
	if mode == "chase":
		frames = walk_tex
	elif mode == "hold":
		frames = grab_tex
	if frames.is_empty():
		draw_circle(Vector2(0, -20), 16.0, Color("8d6e63"))  # cadangan bila gambar tidak ada
		return
	var idx := int(mode_t * fps) % frames.size()
	var tex: Texture2D = frames[idx]
	var sz: Vector2 = tex.get_size() * sprite_scale
	var flip := 1.0 if (dir == 1) == faces_right else -1.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(flip, 1.0))
	draw_texture_rect(tex, Rect2(Vector2(-sz.x / 2.0, -sz.y), sz), false)
