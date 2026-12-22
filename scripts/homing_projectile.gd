extends Node2D
const ArenaUtil = preload("res://scripts/arena_util.gd")
## Proyektil pengejar generik (mis. shuriken). Muncul di sekitar penembak, melayang sebentar,
## lalu mengejar musuh terdekat sampai kena atau waktunya habis.
## Tekstur diisi pemanggil (dari atlas sprite karakter), tidak ada gambar yang ditanam di sini.

var team := 0
var aoe_radius := 0.0   # > 0: ledakan, semua musuh dalam radius dari sasaran ikut terkena
var damage := 20.0
var textures: Array = []   # Texture2D tiap frame
var fps := 12.0
var sprite_scale := 1.0
var spin := 12.0           # putaran gambar (radian/detik); 0 = tidak berputar
var hover_time := 0.4      # lama melayang sebelum mengejar
var speed := 620.0
var turn_rate := 7.0       # seberapa tajam berbelok (lebih besar = lebih gesit)
var life := 3.5
var hit_radius := 42.0
var knockdown := false
var face_velocity := false   # gambar searah arah terbang (mis. kunai)
var teleport_owner := false # pemilik berteleportasi ke posisi proyektil saat mengenai musuh
var owner_f = null       # petarung pemilik (untuk kredit kill)
var hover_vel := Vector2(0.0, -60.0)
var flip_by_dir := false     # cermikan gambar mengikuti arah terbang kiri/kanan (tanpa memutar)
var hit_tex: Array = []      # efek yang diputar saat mengenai musuh (opsional)
var hit_fx_scale := 1.0
var hit_fx_fps := 18.0

var t := 0.0
var vel := Vector2.ZERO
var target = null


func _ready() -> void:
	vel = hover_vel
	scale = Vector2.ZERO  # membesar saat muncul


func _process(delta: float) -> void:
	t += delta
	life -= delta
	scale = scale.move_toward(Vector2.ONE, 6.0 * delta)
	if life <= 0.0:
		queue_free()
		return

	if t < hover_time:
		position += vel * delta
	else:
		_acquire()
		if target != null:
			var aim: Vector2 = _aim_point(target)
			var want: Vector2 = (aim - position).normalized() * speed
			vel = vel.lerp(want, clampf(turn_rate * delta, 0.0, 1.0))
			position += vel * delta
			if position.distance_to(aim) <= hit_radius:
				var d := 1 if vel.x >= 0.0 else -1
				if aoe_radius > 0.0:
					for e in ArenaUtil.fighters(self):
						if e.team != team and not e.is_dead() and (e == target or (absf(e.position.x - target.position.x) <= aoe_radius and absf(e.ground_y - target.ground_y) <= 140.0)):
							e.take_hit(damage, d, knockdown, owner_f)
				else:
					target.take_hit(damage, d, knockdown, owner_f)
				if not hit_tex.is_empty():
					load("res://scripts/fx.gd").play_tex(get_parent(), position, hit_tex, {"fps": hit_fx_fps, "scale": hit_fx_scale})
				if teleport_owner and owner_f != null and is_instance_valid(owner_f) and not owner_f.is_dead():
					owner_f.teleport_to(position + Vector2(-d * 40.0, 0.0), d)
				queue_free()
				return
		else:
			position += vel * delta  # tidak ada musuh: terus meluncur
			if position.x < -80.0 or position.x > 1360.0:
				queue_free()
				return
	queue_redraw()


func _aim_point(f) -> Vector2:
	return f.position + Vector2(0.0, -50.0)


func _acquire() -> void:
	if target != null and is_instance_valid(target) and not target.is_dead():
		return
	target = null
	var best := 1.0e9
	for f in ArenaUtil.fighters(self):
		if f.team == team or f.is_dead():
			continue
		var d: float = position.distance_to(_aim_point(f))
		if d < best:
			best = d
			target = f


func _draw() -> void:
	if textures.is_empty():
		draw_circle(Vector2.ZERO, 10.0, Color("dddddd"))  # cadangan bila gambar tidak ada
		return
	var tex: Texture2D = textures[int(t * fps) % textures.size()]
	var sz: Vector2 = tex.get_size() * sprite_scale
	var ang := vel.angle() if face_velocity else t * spin
	var fl := 1.0
	if flip_by_dir:
		ang = 0.0
		fl = 1.0 if vel.x >= 0.0 else -1.0
	draw_set_transform(Vector2.ZERO, ang, Vector2(fl, 1.0))
	draw_texture_rect(tex, Rect2(-sz / 2.0, sz), false)
