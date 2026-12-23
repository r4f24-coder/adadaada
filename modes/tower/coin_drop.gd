extends Node2D
## Koin yang jatuh dari musuh. Dekati untuk mengambil (koin langka tertarik dari jauh).

const IMG_DIR := "res://modes/tower/images/"
const Game = preload("res://scripts/game.gd")
const ArenaUtil = preload("res://scripts/arena_util.gd")

var kind := "shadow"        # shadow / jounin / kage
var amount := 1
var arena := 0
var picker = null           # petarung pemain
var ground_y := 650.0
var vel := Vector2.ZERO
var air := true
var life := 30.0
var t := 0.0
var _tex: Texture2D = null
var _anim: Texture2D = null     # kagecoin_anim.png (kilau + aura), 128x144 per frame
var _done := false


func _ready() -> void:
	add_to_group("coins")
	add_to_group("coins_%d" % arena)
	var path: String = IMG_DIR + kind + "coin.png"
	if ResourceLoader.exists(path):
		_tex = load(path)
	if kind == "kage" and ResourceLoader.exists(IMG_DIR + "kagecoin_anim.png"):
		_anim = load(IMG_DIR + "kagecoin_anim.png")
	vel = Vector2(randf_range(-90.0, 90.0), randf_range(-340.0, -220.0))
	z_index = clampi(int((ground_y - 400.0) / 12.0), 1, 19)


func _process(delta: float) -> void:
	t += delta
	life -= delta
	if air:
		vel.y += 1200.0 * delta
		position += vel * delta
		if position.y >= ground_y:
			position.y = ground_y
			air = false
	else:
		var who = _collector()
		if who != null:
			var to: Vector2 = who.position - position
			var mag := 300.0 if kind != "shadow" else 170.0
			if absf(to.x) < 44.0 and absf(who.ground_y - ground_y) < 55.0:
				_collect()
				return
			if to.length() < mag:
				position += to.normalized() * 520.0 * delta
				ground_y = position.y
	if life <= 0.0:
		queue_free()
	queue_redraw()


## Pengambil terdekat di peta yang sama: pahlawan ATAU penjaga tower yang masih hidup.
func _collector():
	var best = null
	var bd := 1e9
	for f in ArenaUtil.fighters(self):
		if f.team != 0 or f.is_dead():
			continue
		if not (f.is_player or f.guard_tower != null):
			continue
		var d: float = absf(f.position.x - position.x)
		if d < bd:
			bd = d
			best = f
	return best


func _collect() -> void:
	if _done:
		return
	_done = true
	Game.add_coin(kind, amount)
	var lab := Label.new()
	lab.text = "+%d %s" % [amount, kind.to_upper() + "COIN"]
	lab.add_theme_font_size_override("font_size", 22)
	lab.add_theme_color_override("font_color", Color("ffe27a"))
	lab.add_theme_constant_override("outline_size", 6)
	lab.add_theme_color_override("font_outline_color", Color.BLACK)
	if kind == "kage" and get_tree().current_scene != null and get_tree().current_scene.has_method("show_kage_popup"):
		get_tree().current_scene.show_kage_popup(amount)
	lab.position = position + Vector2(-40, -90)
	lab.z_index = 30
	get_parent().add_child(lab)
	var tw := lab.create_tween()
	tw.tween_property(lab, "position:y", lab.position.y - 50.0, 0.8)
	tw.tween_callback(lab.queue_free)
	queue_free()


func _draw() -> void:
	if life < 5.0 and int(t * 8.0) % 2 == 0:
		return
	var bob := 0.0 if air else sin(t * 5.0) * 4.0
	if _anim != null:
		var fh: float = float(_anim.get_height())
		var fw: float = fh * 8.0 / 9.0
		var n: int = maxi(1, int(float(_anim.get_width()) / fw))
		var fr: int = int(t * 12.5) % n
		var dw: float = 64.0
		var dh: float = dw * fh / fw
		draw_texture_rect_region(_anim, Rect2(-dw * 0.5, -dh + 6.0 + bob, dw, dh), Rect2(float(fr) * fw, 0.0, fw, fh))
	elif _tex != null:
		var sz := _tex.get_size() * 0.9
		draw_texture_rect(_tex, Rect2(-sz.x * 0.5, -sz.y - 10.0 + bob, sz.x, sz.y), false)
	else:
		draw_circle(Vector2(0, -20.0 + bob), 12.0, Color("ffd54f"))
