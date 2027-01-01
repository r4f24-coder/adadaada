extends Node2D
## Anak petarung: petir yang mengikuti tiap pukulan basic (antar-frame dipudar-silang supaya halus)
## dan bayangan ekor biru di belakang badan selama menyerang.

# per pukulan: [awalan frame, dari, sampai, mulai (detik), lama, posisi (x ke depan, y), skala]
const HITS := [
	["YingZuo_Combo_", 33, 38, 0.08, 0.26, Vector2(105, -70), 1.0],
	["YingZuo_Combo_", 27, 32, 0.09, 0.26, Vector2(115, -62), 1.05],
	["YingZuo_Combo_", 60, 64, 0.10, 0.30, Vector2(150, -58), 1.2],
	["YingZuo_Fx_Skill2_Stage3_Lei_Qiu_", 1, 9, 0.02, 0.34, Vector2(28, -125), 1.5],
]
const GHOST_STEP := 0.035
const GHOST_LIFE := 0.18

var f = null
var ms = null
var _tex: Array = []
var _ghosts: Array = []   # {tex, pos, anchor, dir, age}
var _ghost_wait := 0.0
var _back: Node2D


func _ready() -> void:
	for h in HITS:
		_tex.append(ms.fx_seq(h[0], h[1], h[2]))
	_back = Node2D.new()
	_back.show_behind_parent = true
	_back.draw.connect(_draw_ghosts)
	add_child(_back)


func _process(delta: float) -> void:
	var attacking: bool = f.state == f.S.ATTACK
	_ghost_wait -= delta
	var skin = f.skin
	if attacking and _ghost_wait <= 0.0 and skin != null and skin.tex != null and skin.cur_anchor.x >= 0.0:
		_ghost_wait = GHOST_STEP
		_ghosts.append({"tex": skin.tex, "pos": f.position, "anchor": skin.cur_anchor, "dir": skin.scale.x, "age": 0.0})
	for g in _ghosts:
		g.age += delta
	_ghosts = _ghosts.filter(func(g): return g.age < GHOST_LIFE)
	_back.queue_redraw()
	queue_redraw()


func _draw_ghosts() -> void:
	var sc: float = f.skin.scale_f if f.skin != null else 2.0
	for g in _ghosts:
		var a: float = 0.5 * (1.0 - g.age / GHOST_LIFE)
		_back.draw_set_transform(g.pos - f.position, 0.0, Vector2(g.dir, 1.0))
		var t: Texture2D = g.tex
		_back.draw_texture_rect(t, Rect2(-g.anchor * sc, t.get_size() * sc), false, Color(0.35, 0.7, 1.6, a))


func _draw() -> void:
	if f.state != f.S.ATTACK:
		return
	var i: int = mini(f.atk_idx, HITS.size() - 1)
	var h: Array = HITS[i]
	var tex: Array = _tex[i]
	var k: float = (f.state_t - float(h[3])) / float(h[4])
	if k < 0.0 or k >= 1.0 or tex.is_empty():
		return
	var at: float = k * float(tex.size())
	var n: int = int(at)
	var mix: float = at - float(n)
	var fade: float = minf(1.0, minf(k / 0.12, (1.0 - k) / 0.25))
	var pos: Vector2 = h[5]
	draw_set_transform(Vector2(pos.x * f.facing, pos.y), 0.0, Vector2(f.facing, 1.0))
	_frame(tex[n], float(h[6]), fade)
	if n + 1 < tex.size():
		_frame(tex[n + 1], float(h[6]), fade * mix)


func _frame(t: Texture2D, sc: float, a: float) -> void:
	var sz := t.get_size() * sc
	draw_texture_rect(t, Rect2(-sz / 2.0, sz), false, Color(1, 1, 1, a))
