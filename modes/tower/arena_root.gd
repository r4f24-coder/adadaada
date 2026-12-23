extends Node2D
## Satu medan (peta) di mode tower: menggambar latar peta (+ peta bos) dan menampung semua petarung, tower, koin, dan proyektil medan itu.
## Dua medan berdampingan 1280 px; layar menggeser antar medan.

var arena_id := 0
var map_tex: Texture2D = null
var boss_tex: Texture2D = null
var blend := 0.0
var boss_src_y := 45.0   # baris awal pemotongan gambar peta bos (gambar 1440 lebar)


func set_blend(b: float) -> void:
	if not is_equal_approx(b, blend):
		blend = b
		queue_redraw()


func _draw() -> void:
	if map_tex != null:
		# gambar peta menutupi layar 1280x720 (dipotong sedikit di kiri-kanan)
		# hanya bagian yang tampil di layar (0..1280); tepi yang terpotong tidak boleh bocor ke medan sebelah
		var ts: Vector2 = map_tex.get_size()
		var w: float = ts.x * 720.0 / ts.y
		var crop: float = maxf(0.0, (w - 1280.0) * 0.5) * ts.y / 720.0
		draw_texture_rect_region(map_tex, Rect2(0, 0, 1280, 720), Rect2(crop, 0.0, ts.x - 2.0 * crop, ts.y))
	else:
		draw_rect(Rect2(0, 0, 1280, 720), Color("3d2c2e"))
	if boss_tex != null and blend > 0.0:
		# ukuran & posisi sama dengan peta biasa (tinggi 720, lebar 1440, dipotong kiri-kanan)
		draw_texture_rect_region(boss_tex, Rect2(0, 0, 1280, 720), Rect2(80, boss_src_y, 1280, 720), Color(1, 1, 1, blend))
