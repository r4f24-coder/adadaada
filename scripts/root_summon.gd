extends Node2D
const ArenaUtil = preload("res://scripts/arena_util.gd")
## Bangunan/gerbang yang muncul dari tanah lalu mengikat musuh di sekitarnya (tidak bisa berjalan).
## Gambar diisi pemanggil dari atlas (urutan frame diputar sekali, frame terakhir ditahan).

var team := 0
var textures: Array = []
var fps := 12.0
var sprite_scale := 1.0
var hit_frame := 3        # frame saat musuh mulai terikat
var width := 260.0        # lebar jangkauan ikatan
var root_time := 3.0      # lama musuh terikat
var owner_f = null
var sink := 0.0           # turunkan gambar (px) supaya dasar gerbang menempel di tanah

var t := 0.0
var applied := false


func _process(delta: float) -> void:
	t += delta
	var n := maxi(textures.size(), 1)
	if not applied and int(t * fps) >= mini(hit_frame, n - 1):
		applied = true
		for f in ArenaUtil.fighters(self):
			if f.team == team or f.is_dead():
				continue
			if absf(f.position.x - position.x) <= width / 2.0 and absf(f.position.y - position.y) < 140.0:
				f.root(root_time)
	if t >= float(n) / fps + root_time:
		queue_free()
		return
	modulate.a = clampf((float(n) / fps + root_time - t) / 0.4, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	if textures.is_empty():
		draw_rect(Rect2(-60, -160, 120, 160), Color("6d4c41"))
		return
	var tex: Texture2D = textures[mini(int(t * fps), textures.size() - 1)]
	var sz: Vector2 = tex.get_size() * sprite_scale
	draw_texture_rect(tex, Rect2(Vector2(-sz.x / 2.0, -sz.y + sink), sz), false)
