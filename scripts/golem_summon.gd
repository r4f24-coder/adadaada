extends Node2D
const ArenaUtil = preload("res://scripts/arena_util.gd")
## Golem kayu panggilan: berdiri diam (idle), mengejar musuh terdekat, lalu menghantam musuh ke tanah.
## Gambar diisi pemanggil (dari atlas karakter). Titik pijak = position (dasar kaki).

var team := 0
var owner_f = null
var idle_frames: Array = []
var walk_frames: Array = []
var attack_frames: Array = []
var hit_index := 5          # frame serangan saat pukulan mendarat
var sprite_scale := 1.7
var damage := 60.0
var speed := 340.0
var reach := 170.0          # jarak mulai menyerang
var life := 8.0
var on_hit: Callable = Callable()   # dipanggil dengan posisi korban saat pukulan mendarat

var face := 1
var t := 0.0
var st_t := 0.0
var state := 0              # 0 idle/kejar, 1 serang, 2 pergi
var target = null
var hit_done := false
var attack_fps := 10.0
var aoe_radius := 260.0   # AOE: semua musuh sekitar sasaran ikut terhantam


func _nearest():
	var best = null
	var best_d := 1.0e9
	for e in ArenaUtil.fighters(self):
		if e.team == team or e.is_dead():
			continue
		var d: float = absf(e.position.x - position.x)
		if d < best_d:
			best = e
			best_d = d
	return best


func _process(delta: float) -> void:
	t += delta
	st_t += delta
	if state == 0:
		target = _nearest()
		if t >= life:
			state = 2
			st_t = 0.0
		elif target != null:
			var dx: float = target.position.x - position.x
			face = 1 if dx >= 0.0 else -1
			if absf(dx) <= reach:
				state = 1
				st_t = 0.0
				hit_done = false
			else:
				position.x = clampf(position.x + face * speed * delta, 40.0, 1240.0)
	elif state == 1:
		if not hit_done and int(st_t * attack_fps) >= hit_index:
			hit_done = true
			if target != null and is_instance_valid(target) and not target.is_dead():
				if absf(target.position.x - position.x) <= reach + 120.0:
					for e in ArenaUtil.fighters(self):
						if e.team == team or e.is_dead():
							continue
						if e == target or (absf(e.position.x - target.position.x) <= aoe_radius and absf(e.ground_y - target.ground_y) <= 140.0):
							e._drain(damage)
							if not e.is_dead():
								e.launch(Vector2(face * 140.0, -120.0))
					if on_hit.is_valid():
						on_hit.call(target.position)
		if st_t * attack_fps >= float(attack_frames.size()):
			state = 2
			st_t = 0.0
	else:
		if st_t >= 0.5:
			queue_free()
			return
		modulate.a = clampf(1.0 - st_t / 0.5, 0.0, 1.0)
	queue_redraw()


func _frame() -> Texture2D:
	var arr: Array = idle_frames
	var idx := 0
	if state == 1:
		arr = attack_frames
		idx = mini(int(st_t * attack_fps), arr.size() - 1)
	elif state == 0 and target != null and absf(target.position.x - position.x) > reach and not walk_frames.is_empty():
		arr = walk_frames
		idx = int(t * 10.0) % arr.size()
	elif state == 2 and not idle_frames.is_empty():
		idx = 0
	elif not arr.is_empty():
		idx = int(t * 6.0) % arr.size()
	if arr.is_empty():
		return null
	return arr[idx]


func _draw() -> void:
	var tex: Texture2D = _frame()
	if tex == null:
		return
	var sz: Vector2 = tex.get_size() * sprite_scale
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(float(face), 1.0))
	draw_texture_rect(tex, Rect2(Vector2(-sz.x / 2.0, -sz.y), sz), false)
