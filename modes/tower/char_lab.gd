extends Control
## Layar TES NINJA (PROFILE > TES, hanya nickname "admin"): memutar SEMUA aksi sprite karakter yang belum dirilis,
## untuk menentukan aksi mana yang dipakai sebagai basic attack / skill / ulti. Nomor aksi dipakai saat memilih.
## Karakter yang diuji ada di folder characters/_<id>/ (awalan "_" = belum muncul di game).

signal closed

const SkinScript = preload("res://scripts/skin_sprite.gd")

const JSON_PATH := "res://characters/_sasuke_akatsuki/sasuke_akatsuki.json"
const PANEL := Rect2(100, 50, 1080, 580)
const VIEW := Rect2(456, 120, 712, 430)
const FEET := Vector2(356, 345)   # posisi kaki di dalam bidang pratinjau

var skin = null
var names: Array = []
var buttons: Array = []
var sel := 0
var t := 0.0
var fps := 10.0
var zoom := 3.0
var facing := 1
var paused := false
var info: Label
var frame_info: Label
var pause_btn: Button


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.09, 0.16, 0.99)
	bg.position = PANEL.position
	bg.size = PANEL.size
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)
	_label("TES NINJA: SASUKE AKATSUKI", Vector2(124, 60), 28, Color("ffd166"), 520)
	_btn("X", Vector2(1100, 58), Vector2(64, 44), func() -> void: closed.emit())

	var view := Control.new()
	view.position = VIEW.position
	view.size = VIEW.size
	view.clip_contents = true
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	var back := ColorRect.new()
	back.color = Color(0.24, 0.28, 0.36, 1)
	back.size = VIEW.size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(back)
	var ground := ColorRect.new()
	ground.color = Color(1, 0.85, 0.2, 0.8)
	ground.position = Vector2(0, FEET.y)
	ground.size = Vector2(VIEW.size.x, 2)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(ground)

	info = _label("", Vector2(468, 124), 22, Color.WHITE, 690)
	frame_info = _label("", Vector2(468, 520), 16, Color(1, 1, 1, 0.75), 690)

	var s = SkinScript.new()
	if not s.setup(JSON_PATH):
		info.text = "Gagal memuat sprite: " + s.error
		s.free()
		return
	skin = s
	skin.position = FEET
	view.add_child(skin)
	for n in skin.anims.keys():
		if str(n) != str(n).to_lower():   # animasi huruf kecil = gabungan untuk permainan
			names.append(str(n))

	var sc := ScrollContainer.new()
	sc.position = Vector2(124, 112)
	sc.size = Vector2(318, 506)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(304, 0)
	sc.add_child(list)
	for i in names.size():
		var b := Button.new()
		b.text = "%d. %s (%d)" % [i + 1, names[i], (skin.anims[names[i]]["frames"] as Array).size()]
		b.custom_minimum_size = Vector2(304, 40)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.mouse_filter = Control.MOUSE_FILTER_PASS   # supaya daftar bisa digeser dengan jari
		b.add_theme_font_size_override("font_size", 14)
		b.pressed.connect(_select.bind(i))
		list.add_child(b)
		buttons.append(b)

	var y := 562.0
	_btn("< FRAME", Vector2(456, y), Vector2(96, 52), _step.bind(-1))
	pause_btn = _btn("PAUSE", Vector2(558, y), Vector2(96, 52), _toggle_pause)
	_btn("FRAME >", Vector2(660, y), Vector2(96, 52), _step.bind(1))
	_btn("LAMBAT", Vector2(774, y), Vector2(90, 52), _speed.bind(-2.0))
	_btn("CEPAT", Vector2(870, y), Vector2(90, 52), _speed.bind(2.0))
	_btn("KECIL", Vector2(974, y), Vector2(62, 52), _zoom.bind(-0.5))
	_btn("BESAR", Vector2(1040, y), Vector2(62, 52), _zoom.bind(0.5))
	_btn("BALIK", Vector2(1108, y), Vector2(60, 52), func() -> void: facing = -facing)
	_select(0)


func _label(text: String, pos: Vector2, fs: int, col: Color, w: float) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = Vector2(w, fs + 12)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _btn(text: String, pos: Vector2, sz: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(cb)
	add_child(b)
	return b


func _select(i: int) -> void:
	sel = i
	t = 0.0
	for k in buttons.size():
		buttons[k].modulate = Color("ffe27a") if k == sel else Color.WHITE


func _count() -> int:
	return (skin.anims[names[sel]]["frames"] as Array).size()


func _toggle_pause() -> void:
	paused = not paused
	pause_btn.text = "PUTAR" if paused else "PAUSE"


func _step(d: int) -> void:
	if skin == null:
		return
	if not paused:
		_toggle_pause()
	var idx: int = posmod(int(t * fps) + d, _count())
	t = (float(idx) + 0.5) / fps


func _speed(d: float) -> void:
	var idx: float = t * fps
	fps = clampf(fps + d, 2.0, 30.0)
	t = idx / fps


func _zoom(d: float) -> void:
	zoom = clampf(zoom + d, 1.0, 5.0)


func _process(delta: float) -> void:
	if skin == null or names.is_empty():
		return
	if not paused:
		t += delta
	var n: int = _count()
	var dur: float = float(n) / fps
	var at: float = fmod(t, dur)
	skin.scale_f = zoom
	skin.pose(names[sel], at, dur, facing, false)
	var idx: int = clampi(int(at / dur * n), 0, n - 1)
	info.text = "%d. %s" % [sel + 1, names[sel]]
	frame_info.text = "frame %d/%d   %d fps   %s" % [idx + 1, n, int(fps), str(skin.anims[names[sel]]["frames"][idx])]
