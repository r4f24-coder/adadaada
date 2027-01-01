extends Node2D
## Api hitam Amaterasu di tanah (1 menit). Musuh yang melewatinya terbakar 30 detik (burn.gd).

const ArenaUtil = preload("res://scripts/arena_util.gd")
const BurnScript = preload("res://characters/_sasuke_akatsuki/burn.gd")
const LIFE := 60.0
const HALF_WIDTH := 130.0
const TINT := Color(1.0, 0.9, 0.3)   # buang semburat biru: apinya hitam pekat

var owner_f = null
var tex: Array = []
var dps := 5.0
var burn_time := 30.0
var t := 0.0
var _scan := 0.0


func _ready() -> void:
	add_to_group("amaterasu")


func _process(delta: float) -> void:
	t += delta
	if t >= LIFE or owner_f == null or not is_instance_valid(owner_f):
		queue_free()
		return
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.1
		for e in ArenaUtil.fighters(owner_f):
			if e.team == owner_f.team or e.is_dead():
				continue
			if absf(e.position.x - position.x) <= HALF_WIDTH and absf(e.ground_y - position.y) <= 70.0 and e.position.y > e.ground_y - 60.0:
				BurnScript.ignite(e, owner_f, tex, dps, burn_time)
	queue_redraw()


func _draw() -> void:
	if tex.is_empty():
		return
	var grow := minf(1.0, t / 0.4)
	var fade := minf(1.0, (LIFE - t) / 1.5)
	# pendar merah gelap supaya api hitam tetap terlihat di latar gelap
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.22))
	draw_circle(Vector2.ZERO, HALF_WIDTH * grow, Color(0.55, 0.0, 0.08, 0.45 * fade))
	for k in 3:
		var fr: Texture2D = tex[(int(t * 9.0) + k * 2) % tex.size()]
		var sz := fr.get_size() * Vector2(0.75, 0.95) * grow
		var x := float(k - 1) * 62.0
		draw_set_transform(Vector2(x, 10.0 + float(k % 2) * 6.0), 0.0, Vector2(-1.0 if k == 1 else 1.0, 1.0))
		draw_texture_rect(fr, Rect2(Vector2(-sz.x / 2.0, -sz.y), sz), false, Color(TINT.r, TINT.g, TINT.b, fade))
