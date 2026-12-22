extends Node2D
## Satu medan (peta) di mode tower: menggambar latar peta (+ peta bos) dan menampung semua petarung, tower, koin, dan proyektil medan itu.
## Dua medan berdampingan 1280 px; layar menggeser antar medan.

var arena_id := 0
var map_tex: Texture2D = null
var boss_tex: Texture2D = null
var blend := 0.0


func set_blend(b: float) -> void:
	if not is_equal_approx(b, blend):
		blend = b
		queue_redraw()


func _draw() -> void:
	if map_tex != null:
		# gambar peta menutupi layar 1280x720 (dipotong sedikit di kiri-kanan)
		var h := 720.0
		var w := map_tex.get_size().x * h / map_tex.get_size().y
		draw_texture_rect(map_tex, Rect2((1280.0 - w) * 0.5, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, 1280, 720), Color("3d2c2e"))
	if boss_tex != null and blend > 0.0:
		# ukuran & posisi sama dengan peta biasa (tinggi 720, lebar 1440, dipotong kiri-kanan)
		draw_texture_rect_region(boss_tex, Rect2(-80, 0, 1440, 720), Rect2(0, 45, 1440, 720), Color(1, 1, 1, blend))
