extends Node2D
const ArenaUtil = preload("res://scripts/arena_util.gd")
## Pilar yang muncul dari tanah (bagian dari dinding). Gambar diisi pemanggil dari atlas.
## Mulai tersembunyi selama `delay`, lalu memutar frame sekali. Memberi damage satu kali
## pada tiap musuh di dalam lebar pilar saat mencapai frame `hit_frame`.

var team := 0
var damage := 40.0
var textures: Array = []
var fps := 10.0
var sprite_scale := 1.5
var delay := 0.0
var hit_frame := 2
var hit_width := 90.0
var hold_last := 0.35     # lama frame terakhir ditahan sebelum menghilang
var facing := 1
var owner_f = null       # petarung pemilik (untuk kredit kill)

var t := 0.0
var hit_done := false


func _process(delta: float) -> void:
	t += delta
	var lt := t - delay
	if lt < 0.0:
		return
	var n := maxi(textures.size(), 1)
	var idx := int(lt * fps)
	if not hit_done and idx >= hit_frame:
		hit_done = true
		_do_damage()
	if lt >= float(n) / fps + hold_last:
		queue_free()
		return
	queue_redraw()


func _do_damage() -> void:
	for f in ArenaUtil.fighters(self):
		if f.team == team or f.is_dead():
			continue
		if absf(f.position.x - position.x) <= hit_width / 2.0 and absf(f.position.y - position.y) < 90.0:
			f.take_hit(damage, facing, true, owner_f)


func _draw() -> void:
	if t < delay:
		return
	if textures.is_empty():
		draw_rect(Rect2(-20, -90, 40, 90), Color("8d6e63"))
		return
	var idx := mini(int((t - delay) * fps), textures.size() - 1)
	var tex: Texture2D = textures[idx]
	var sz: Vector2 = tex.get_size() * sprite_scale
	# titik pijak = tengah-bawah kanvas frame (semua frame sudah satu ukuran kanvas)
	draw_texture_rect(tex, Rect2(Vector2(-sz.x / 2.0, -sz.y), sz), false)
