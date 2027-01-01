extends Node2D
## Anak petarung: tebasan asli sprite + petir yang mengikuti tiap pukulan basic (antar-frame dipudar-silang),
## kawah biru saat pedang ditancapkan (pukulan 4), dan bayangan ekor biru di belakang badan selama menyerang.

# per pukulan: [awalan frame, dari, sampai, mulai (detik), lama, posisi (x ke depan, y), skala]
const HITS := [
	["YingZuo_Combo_", 33, 38, 0.08, 0.26, Vector2(130, -100), 1.2],
	["YingZuo_Combo_", 27, 32, 0.09, 0.26, Vector2(140, -90), 1.25],
	["YingZuo_Combo_", 60, 64, 0.10, 0.30, Vector2(185, -82), 1.45],
]
# tebasan asli tiap pukulan (format sama dengan HITS), digambar di atas petir
const SLASHES := [
	["YingZuo_NAttack_Stage1_", 7, 11, 0.09, 0.22, Vector2(70, -90), 1.2],
	["YingZuo_NAttack_Stage2_", 19, 24, 0.09, 0.24, Vector2(80, -80), 2.0],
	["YingZuo_NAttack_Stage3_", 11, 14, 0.13, 0.22, Vector2(170, -80), 1.5],
]
const CRATER_AT := 0.12     # detik pukulan 4: pedang menancap
const CRATER_LIFE := 0.9
const CRATER_SCALE := 1.4
const SWORD_X := 51.5       # posisi pedang di kanvas frame Stage5
const GHOST_STEP := 0.035
const GHOST_LIFE := 0.18

var f = null
var ms = null
var _tex: Array = []
var _ghosts: Array = []   # {tex, pos, anchor, dir, age}
var _ghost_wait := 0.0
var _slash_tex: Array = []
var _crater_tex: Array = []
var _craters: Array = []   # {pos, age}
var _crater_done := false
var _back: Node2D
var _floor: Node2D   # kawah, di lapisan sendiri supaya tidak menutupi korban


func _ready() -> void:
	for h in HITS:
		_tex.append(ms.fx_seq(h[0], h[1], h[2]))
	for h in SLASHES:
		_slash_tex.append(ms.fx_seq(h[0], h[1], h[2]))
	_crater_tex = ms.fx_seq("YingZuo_Fx_Skill2_Stage2_Zha_Sword_", 1, 1)
	_floor = Node2D.new()
	_floor.show_behind_parent = true
	_floor.z_as_relative = false
	_floor.draw.connect(_draw_craters)
	add_child(_floor)
	_back = Node2D.new()
	_back.show_behind_parent = true
	_back.draw.connect(_draw_ghosts)
	add_child(_back)


func _physics_process(_delta: float) -> void:
	ms.pin_update()


func _process(delta: float) -> void:
	if f.moveset != ms:   # karakter diganti: efek ini ikut hilang
		queue_free()
		return
	var attacking: bool = f.state == f.S.ATTACK
	_ghost_wait -= delta
	var skin = f.skin
	if attacking and _ghost_wait <= 0.0 and skin != null and skin.tex != null and skin.cur_anchor.x >= 0.0:
		_ghost_wait = GHOST_STEP
		_ghosts.append({"tex": skin.tex, "pos": f.position, "anchor": skin.cur_anchor, "dir": skin.scale.x, "age": 0.0})
	for g in _ghosts:
		g.age += delta
	_ghosts = _ghosts.filter(func(g): return g.age < GHOST_LIFE)
	_update_craters(delta)
	_back.queue_redraw()
	_floor.z_index = ms.floor_z
	_floor.queue_redraw()
	queue_redraw()


func _update_craters(delta: float) -> void:
	for c in _craters:
		c.age += delta
	_craters = _craters.filter(func(c): return c.age < CRATER_LIFE)
	if f.state != f.S.ATTACK or f.atk_idx != 3:
		_crater_done = false
		return
	var skin = f.skin
	if not _crater_done and f.state_t >= CRATER_AT and skin != null and skin.cur_anchor.x >= 0.0:
		_crater_done = true
		var dx: float = (SWORD_X - skin.cur_anchor.x) * skin.scale_f * f.facing
		_craters.append({"pos": Vector2(f.position.x + dx, f.position.y), "age": 0.0})


func _draw_craters() -> void:
	if not _crater_tex.is_empty():
		var t0: Texture2D = _crater_tex[0]
		for c in _craters:
			var grow: float = lerpf(0.6, 1.0, minf(1.0, c.age / 0.1))
			var fade: float = minf(1.0, (CRATER_LIFE - c.age) / 0.35)
			var sz: Vector2 = t0.get_size() * CRATER_SCALE * grow
			_floor.draw_set_transform(c.pos - f.position, 0.0, Vector2.ONE)
			_floor.draw_texture_rect(t0, Rect2(-sz / 2.0, sz), false, Color(1, 1, 1, fade))


func _draw_ghosts() -> void:
	var sc: float = f.skin.scale_f if f.skin != null else 2.0
	for g in _ghosts:
		var a: float = 0.5 * (1.0 - g.age / GHOST_LIFE)
		_back.draw_set_transform(g.pos - f.position, 0.0, Vector2(g.dir, 1.0))
		var t: Texture2D = g.tex
		_back.draw_texture_rect(t, Rect2(-g.anchor * sc, t.get_size() * sc), false, Color(0.35, 0.7, 1.6, a))


func _draw() -> void:
	if f.state != f.S.ATTACK or f.atk_idx >= HITS.size():   # pukulan 4: sambaran petir + kawah
		return
	var i: int = f.atk_idx
	_play(HITS[i], _tex[i])
	_play(SLASHES[i], _slash_tex[i])


func _play(h: Array, tex: Array) -> void:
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
