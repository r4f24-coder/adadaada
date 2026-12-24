extends Node2D
## Aura bintang maksimal: animasi api biru (aura_anim.png, frame 164x236, 100 ms/frame) + lingkaran biru di lantai.
## Dipasang sebagai anak (di belakang sprite) pada petarung di game, kartu ninja di menu profil, dan kotak penjaga di menu tower.

const TEX_PATH := "res://modes/tower/images/aura_anim.png"

static var _tex: Texture2D = null
static var _tried := false

var skin = null          # skin_sprite.gd (tinggi tampilan dibaca langsung); bila null pakai `height`
var height := 120.0
var gold := false        # mode Kurama: aura emas (tanpa api biru)
var k := 1.4             # ukuran aura terhadap tinggi sprite (ukuran awal)


func _init() -> void:
	z_index = -1


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not _tried:
		_tried = true
		if ResourceLoader.exists(TEX_PATH):
			_tex = load(TEX_PATH) as Texture2D
	var h: float = height
	if skin != null and is_instance_valid(skin):
		h = float(skin.display_height)
	var t: float = float(Time.get_ticks_msec()) / 1000.0
	var pulse: float = 0.5 + 0.5 * sin(t * 4.0)
	var rr: float = 50.0 * k / 1.4
	if gold:
		draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(0, 0.3), Vector2.ZERO))
		draw_circle(Vector2.ZERO, rr * 1.25, Color(1.0, 0.75, 0.1, 0.25 + 0.15 * pulse))
		draw_arc(Vector2.ZERO, rr * 1.25, 0.0, TAU, 40, Color(1.0, 0.9, 0.4, 0.7 + 0.3 * pulse), 4.0)
		draw_set_transform_matrix(Transform2D.IDENTITY)
		var gh: float = h * k
		for i in 7:
			var gx: float = (float(i) - 3.0) * rr * 0.28
			var gl: float = gh * (0.45 + 0.35 * (0.5 + 0.5 * sin(t * 7.0 + float(i) * 1.7)))
			draw_colored_polygon(PackedVector2Array([Vector2(gx - 9.0, 10.0), Vector2(gx + 9.0, 10.0), Vector2(gx, 10.0 - gl)]), Color(1.0, 0.8, 0.15, 0.3))
		return
	draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(0, 0.3), Vector2.ZERO))
	draw_circle(Vector2.ZERO, rr, Color(0.2, 0.7, 1.0, 0.18 + 0.1 * pulse))
	draw_arc(Vector2.ZERO, rr, 0.0, TAU, 40, Color(0.5, 0.9, 1.0, 0.55 + 0.3 * pulse), 3.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if _tex != null:
		var fh: float = float(_tex.get_height())
		var fw: float = 164.0
		var n: int = maxi(1, int(round(float(_tex.get_width()) / fw)))
		var fr: int = int(t * 10.0) % n
		var dh: float = h * k
		var dw: float = dh * fw / fh
		draw_texture_rect_region(_tex, Rect2(-dw * 0.5, 14.0 - dh, dw, dh), Rect2(float(fr) * fw, 0.0, fw, fh))
