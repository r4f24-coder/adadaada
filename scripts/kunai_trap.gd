extends Node2D
const ArenaUtil = preload("res://scripts/arena_util.gd")
## Ranjau kunai Hiraishin: dilempar ke tanah dan menancap. Saat musuh mendekat, pemiliknya
## berteleportasi ke kunai dan menyerang.

var owner_f = null
var team := 0
var textures: Array = []
var sprite_scale := 2.0
var start := Vector2.ZERO
var land := Vector2.ZERO
var damage := 60.0
var trigger_radius := 100.0
var arm_time := 0.5      # setelah menancap, ranjau baru aktif setelah waktu ini
var life := 8.0
var fly_speed := 1500.0

var t := 0.0
var landed := false
var land_t := 0.0
var _dir := 1.0


func _ready() -> void:
	position = start
	_dir = 1.0 if land.x >= start.x else -1.0
	add_to_group("kunai_traps")


func _process(delta: float) -> void:
	t += delta
	if owner_f == null or not is_instance_valid(owner_f) or owner_f.is_dead():
		queue_free()
		return
	if not landed:
		position = position.move_toward(land, fly_speed * delta)
		if position.distance_to(land) < 1.0:
			landed = true
	else:
		land_t += delta
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		if land_t >= arm_time:
			_check_trigger()
	queue_redraw()


func _check_trigger() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if owner_f.has_meta("trap_lock") and now < float(owner_f.get_meta("trap_lock")):
		return
	# pemilik hanya bisa berteleportasi saat bebas (tidak sedang terpukul/memakai jurus)
	var st: int = owner_f.state
	if st != owner_f.S.IDLE and st != owner_f.S.WALK and st != owner_f.S.ATTACK:
		return
	for e in ArenaUtil.fighters(self):
		if e.team == team or e.is_dead():
			continue
		if absf(e.position.x - position.x) <= trigger_radius and absf(e.position.y - position.y) < 120.0:
			_spring(e, now)
			return


func _spring(e, now: float) -> void:
	owner_f.set_meta("trap_lock", now + 0.7)
	var side := 1.0 if e.position.x >= position.x else -1.0
	_flash(owner_f.position)
	owner_f.teleport_to(Vector2(position.x - side * 60.0, position.y), int(side))
	_flash(owner_f.position)
	owner_f.do_hit(damage * owner_f.dmg_mult, 150.0, true)
	queue_free()


func _flash(pos: Vector2) -> void:
	var fl = load("res://scripts/teleport_kunai.gd").new()
	fl.flash_only = true
	fl.start = pos + Vector2(0, -40)
	get_parent().add_child(fl)
	var fx = load("res://scripts/fx.gd")
	if fx.play_exists("HiraishinEffect_"):
		fl.skip_circle = true
		fx.play(get_parent(), pos + Vector2(0, -50), "HiraishinEffect_", {"fps": 18.0, "scale": 2.4})


func _draw() -> void:
	var ang := 0.0 if _dir > 0.0 else PI
	if landed:
		# menancap miring ke tanah; berdenyut kuning (siap melompat)
		var pulse := 0.5 + 0.5 * sin(t * 8.0)
		var armed := land_t >= arm_time
		draw_arc(Vector2(0, -6), 18.0 + 8.0 * pulse, 0.0, TAU, 24,
				Color(1.0, 0.9, 0.3, (0.7 if armed else 0.25) * (1.0 - 0.4 * pulse)), 2.5)
		ang = _dir * 1.1 + (0.0 if _dir > 0.0 else 0.0)
		draw_set_transform(Vector2(0, -10), ang if _dir > 0.0 else PI - 1.1, Vector2.ONE)
	else:
		draw_set_transform(Vector2.ZERO, ang + t * 20.0 * _dir, Vector2.ONE)
	if textures.is_empty():
		draw_circle(Vector2.ZERO, 6.0, Color("ffd54f"))
		return
	var tex: Texture2D = textures[int(t * 8.0) % mini(2, textures.size()) if landed else 0]
	var sz: Vector2 = tex.get_size() * sprite_scale
	draw_texture_rect(tex, Rect2(-sz / 2.0, sz), false)
