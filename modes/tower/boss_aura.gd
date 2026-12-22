extends Node2D
const ArenaUtil = preload("res://scripts/arena_util.gd")
## Area damage di sekeliling bos: lantai membara, musuh bos (pemain & penjaga) yang berdiri di dalamnya
## terkuras HP-nya terus-menerus (tanpa mental).

const RX := 230.0       # setengah lebar area (x)
const RY := 80.0        # setengah kedalaman area (lantai)
const DPS := 12.0       # kuras HP per detik

var boss = null
var t := 0.0
var tick := 0.0


func _process(delta: float) -> void:
	t += delta
	if boss == null or not is_instance_valid(boss) or boss.is_dead():
		queue_free()
		return
	position = Vector2(0.0, 0.0)   # anak bos: ikut bergerak bersamanya
	tick += delta
	if tick >= 0.25:
		var dmg: float = DPS * tick * float(boss.dmg_mult) / 0.8
		tick = 0.0
		for f in ArenaUtil.fighters(self):
			if f.team == boss.team or f.is_dead():
				continue
			if absf(f.position.x - boss.position.x) <= RX and absf(f.ground_y - boss.ground_y) <= RY * 1.4:
				f._drain(dmg)
	queue_redraw()


func _draw() -> void:
	var pulse: float = 0.5 + 0.5 * sin(t * 5.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, RY / RX))
	draw_circle(Vector2.ZERO, RX, Color(1.0, 0.25, 0.1, 0.14 + 0.08 * pulse))
	draw_arc(Vector2.ZERO, RX, 0.0, TAU, 64, Color(1.0, 0.5, 0.15, 0.55 + 0.3 * pulse), 5.0)
	draw_arc(Vector2.ZERO, RX * (0.55 + 0.1 * pulse), 0.0, TAU, 48, Color(1.0, 0.35, 0.1, 0.35), 3.0)
