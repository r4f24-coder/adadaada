extends Node2D
## Tower yang harus dilindungi: satu bangunan dengan HP di tengah arena.
## Musuh (tim 1) menyerangnya; pemain (tim 0) tidak merusaknya.

signal destroyed

const TEX_PATH := "res://modes/tower/images/tower.png"

var max_hp := 1500.0
var hp := 1500.0
var ground_y := 650.0       # y dasar tower sekaligus lane tempat musuh berdiri
var half_width := 95.0      # lebar sentuh (dari titik tengah) untuk serangan
var sprite_scale := 0.30
var flash := 0.0
var dead := false
var _tex: Texture2D = null


func _ready() -> void:
	add_to_group("towers")
	position = Vector2(640.0, ground_y)
	z_index = clampi(int((ground_y - 400.0) / 12.0), 1, 19) - 1
	if ResourceLoader.exists(TEX_PATH):
		_tex = load(TEX_PATH)


func is_dead() -> bool:
	return dead


## Titik terdekat di sisi tower dari posisi x tertentu (tempat penyerang berdiri).
func edge_x(from_x: float) -> float:
	if from_x < position.x:
		return position.x - half_width
	return position.x + half_width


func take_damage(amount: float) -> void:
	if dead:
		return
	hp = maxf(0.0, hp - amount)
	flash = 0.18
	if hp <= 0.0:
		dead = true
		destroyed.emit()


func _process(delta: float) -> void:
	flash = maxf(0.0, flash - delta)
	queue_redraw()


func _draw() -> void:
	if _tex != null:
		var sz := _tex.get_size() * sprite_scale
		var col := Color(1, 0.55, 0.55) if flash > 0.0 else Color.WHITE
		if dead:
			col = Color(0.35, 0.35, 0.35, 0.8)
		# alas gambar = dasar tower (tengah-bawah)
		draw_texture_rect(_tex, Rect2(Vector2(-sz.x * 0.5, -sz.y + 30.0), sz), false, col)
	else:
		draw_rect(Rect2(-90, -300, 180, 330), Color("8b2e2e"))
