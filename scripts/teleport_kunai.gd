extends Node2D
## Kunai penanda: terbang lurus ke titik tujuan, lalu pemiliknya berteleportasi ke sana.
## Juga dipakai sebagai kilatan teleportasi saja (flash_only = true).

var textures: Array = []
var sprite_scale := 2.0
var start := Vector2.ZERO
var target := Vector2.ZERO      # titik kunai mendarat
var land_pos := Vector2.ZERO    # posisi pemilik setelah teleportasi
var speed := 1800.0
var owner_f = null
var flash_only := false
var skip_circle := false       # efek gambar sudah tampil, jangan gambar lingkaran bawaan
var mark_time := 0.3            # lama tanda tetap terlihat setelah mendarat

var t := 0.0
var landed := false
var land_t := 0.0
var dir := 1.0


func _ready() -> void:
	position = start
	if flash_only:
		landed = true
		return
	dir = 1.0 if target.x >= start.x else -1.0


func _process(delta: float) -> void:
	t += delta
	if landed:
		land_t += delta
		if land_t >= (0.25 if flash_only else mark_time):
			queue_free()
			return
	else:
		position = position.move_toward(target, speed * delta)
		if position.distance_to(target) < 1.0:
			landed = true
			if owner_f != null and is_instance_valid(owner_f) and not owner_f.is_dead():
				# kilatan di tempat asal, lalu pindah ke kunai
				var origin: Vector2 = owner_f.position
				owner_f.teleport_to(land_pos)
				_spawn_flash(origin)
	queue_redraw()


func _spawn_flash(pos: Vector2) -> void:
	var fl = get_script().new()
	fl.flash_only = true
	fl.start = pos + Vector2(0, -40)
	get_parent().add_child(fl)


func _draw() -> void:
	if flash_only or landed:
		var k := clampf(land_t / 0.25, 0.0, 1.0) if flash_only else 0.0
		if flash_only:
			if skip_circle:
				return
			draw_circle(Vector2.ZERO, 14.0 + 40.0 * k, Color(1, 0.95, 0.5, 0.55 * (1.0 - k)))
			draw_arc(Vector2.ZERO, 20.0 + 50.0 * k, 0.0, TAU, 28, Color(1, 1, 1, 0.8 * (1.0 - k)), 3.0)
			return
	if textures.is_empty():
		draw_circle(Vector2.ZERO, 6.0, Color("ffd54f"))
		return
	var tex: Texture2D = textures[0]
	var sz: Vector2 = tex.get_size() * sprite_scale
	var a := 0.0 if landed else (0.0 if dir > 0.0 else PI)
	draw_set_transform(Vector2.ZERO, a + (t * 6.0 if landed else 0.0), Vector2.ONE)
	draw_texture_rect(tex, Rect2(-sz / 2.0, sz), false, Color(1, 1, 1, 1.0 - (land_t / mark_time if landed else 0.0)))
