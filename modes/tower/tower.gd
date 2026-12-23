extends Node2D
const ArenaUtil = preload("res://scripts/arena_util.gd")
## Tower yang harus dilindungi: satu bangunan dengan HP di tengah arena.
## Musuh (tim 1) menyerangnya; pemain (tim 0) tidak merusaknya.

signal destroyed

const Game = preload("res://scripts/game.gd")

const TEX_PATH := "res://modes/tower/images/tower.png"
var tex_path := TEX_PATH
var arena := 0

const BASE_HP := 1500.0
const HP_PER_LV := 250.0       # upgrade HP: +250 HP maksimum per level
const REGEN_PER_LV := 0.004    # upgrade regenerasi: +0,4% HP maks per detik per level
const ARMOR_PER_LV := 0.05     # upgrade armor: -5% damage diterima per level
var max_hp := 1500.0
var hp := 1500.0
var ground_y := 650.0       # y dasar tower sekaligus lane tempat musuh berdiri
var half_width := 95.0      # lebar sentuh (dari titik tengah) untuk serangan
var sprite_scale := 0.30
var flash := 0.0
var dead := false
const HEAL_RX := 240.0      # area pemulihan di sekitar tower (elips di lantai)
const HEAL_RY := 90.0
const TOWER_HEAL := 0.015   # tower pulih 1,5% HP-nya per detik bila pemain dekat
const PLAYER_HEAL := 0.04   # pemain pulih 4% HP per detik di dekat tower
var healing := false
var burning := false         # bos hidup: tower terbakar (kena damage terus)
var burn_t := 0.0
var _tex: Texture2D = null


func _ready() -> void:
	add_to_group("towers")
	add_to_group("towers_%d" % arena)
	position = Vector2(640.0, ground_y)
	z_index = clampi(int((ground_y - 400.0) / 12.0), 1, 19) - 1
	if ResourceLoader.exists(tex_path):
		_tex = load(tex_path)


## Terapkan level upgrade dari profil. full = isi HP penuh (awal permainan).
func apply_upgrades(full: bool) -> void:
	var old_max := max_hp
	max_hp = BASE_HP + HP_PER_LV * Game.up_level("hp", arena)
	if full:
		hp = max_hp
	else:
		hp = minf(max_hp, hp + (max_hp - old_max))


## Bangun ulang tower dengan HP penuh (mode survival tidak memakai layar game over).
func rebuild() -> void:
	dead = false
	hp = max_hp
	flash = 0.0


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
	hp = maxf(0.0, hp - amount * (1.0 - ARMOR_PER_LV * Game.up_level("armor", arena)))
	flash = 0.18
	if hp <= 0.0:
		dead = true
		destroyed.emit()


func in_heal_zone(f) -> bool:
	return absf(f.position.x - position.x) <= HEAL_RX and absf(f.ground_y - ground_y) <= HEAL_RY


## Titik berdiri di area pemulihan (sisi yang sama dengan pemain, agar tidak menyeberang tower).
func heal_spot(from_x: float) -> Vector2:
	var side := -1.0 if from_x < position.x else 1.0
	return Vector2(position.x + side * 150.0, ground_y)


func _process(delta: float) -> void:
	flash = maxf(0.0, flash - delta)
	burn_t += delta
	healing = false
	if not dead:
		hp = minf(max_hp, hp + max_hp * REGEN_PER_LV * Game.up_level("regen", arena) * delta)
		for f in ArenaUtil.fighters(self):
			if f.is_player and not f.is_dead() and in_heal_zone(f):
				healing = true
				hp = minf(max_hp, hp + max_hp * TOWER_HEAL * delta)
	queue_redraw()


func _draw_burn() -> void:
	# nyala api kecil di sekitar tower
	for i in 9:
		var ph: float = fmod(burn_t * 1.6 + float(i) * 0.37, 1.0)
		var x: float = -80.0 + float(i) * 20.0 + sin(burn_t * 3.0 + float(i)) * 6.0
		var y: float = -40.0 - ph * 110.0 - float(i % 3) * 30.0
		var r: float = 14.0 * (1.0 - ph) + 3.0
		draw_circle(Vector2(x, y), r, Color(1.0, 0.45 + 0.4 * ph, 0.1, 0.8 * (1.0 - ph)))


func _draw() -> void:
	if burning:
		_draw_burn()
	# area pemulihan di lantai: hijau terang saat ada pemain di dalamnya
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, HEAL_RY / HEAL_RX))
	var a := 0.9 if healing else 0.3
	draw_circle(Vector2.ZERO, HEAL_RX, Color(0.3, 1.0, 0.5, 0.18 if healing else 0.05))
	draw_arc(Vector2.ZERO, HEAL_RX, 0.0, TAU, 64, Color(0.4, 1.0, 0.6, a), 3.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _tex != null:
		var sz := _tex.get_size() * sprite_scale
		var col := Color(1, 0.55, 0.55) if flash > 0.0 else Color.WHITE
		if dead:
			col = Color(0.35, 0.35, 0.35, 0.8)
		# alas gambar = dasar tower (tengah-bawah)
		draw_texture_rect(_tex, Rect2(Vector2(-sz.x * 0.5, -sz.y + 30.0), sz), false, col)
	else:
		draw_rect(Rect2(-90, -300, 180, 330), Color("8b2e2e"))
	# HP tower: bar kecil oranye di bawah tower
	if not dead:
		var frac := clampf(hp / max_hp, 0.0, 1.0)
		draw_rect(Rect2(-78, 36, 156, 16), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(-76, 38, 152.0 * frac, 12), Color("f2a33a") if frac > 0.3 else Color("e63946"))
		draw_rect(Rect2(-78, 36, 156, 16), Color(1, 1, 1, 0.5), false, 1.5)
		var font := ThemeDB.fallback_font
		var txt := "%d / %d" % [int(hp), int(max_hp)]
		draw_string_outline(font, Vector2(-78, 49), txt, HORIZONTAL_ALIGNMENT_CENTER, 156.0, 12, 4, Color.BLACK)
		draw_string(font, Vector2(-78, 49), txt, HORIZONTAL_ALIGNMENT_CENTER, 156.0, 12, Color.WHITE)
		draw_string_outline(font, Vector2(-78, 70), "KETUK TOWER: UPGRADE", HORIZONTAL_ALIGNMENT_CENTER, 156.0, 12, 4, Color.BLACK)
		draw_string(font, Vector2(-78, 70), "KETUK TOWER: UPGRADE", HORIZONTAL_ALIGNMENT_CENTER, 156.0, 12, Color("ffd166"))
