extends Control
## Menu upgrade tower (muncul saat tower diketuk). Game dijeda selama menu terbuka.

signal closed

const Game = preload("res://scripts/game.gd")

const ROWS := [
	{"id": "hp", "name": "HP TOWER", "desc": "+250 HP maksimum tiap level"},
	{"id": "regen", "name": "REGENERASI", "desc": "+0,4% HP per detik tiap level"},
	{"id": "armor", "name": "ARMOR", "desc": "-5% damage diterima tiap level"},
]

var tower = null
var coin_label: Label
var level_labels := {}
var buttons := {}
var note: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	size = Vector2(1280, 720)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.7)
	dim.size = Vector2(1280, 720)
	add_child(dim)
	var box := ColorRect.new()
	box.color = Color("1b2038")
	box.position = Vector2(300, 90)
	box.size = Vector2(680, 540)
	add_child(box)
	_label("UPGRADE TOWER", Vector2(300, 104), 40, Color.WHITE, 680)
	coin_label = _label("", Vector2(300, 160), 26, Color("ffd166"), 680)
	var y := 220.0
	for r in ROWS:
		_row(r, y)
		y += 108.0
	note = _label("", Vector2(300, 540), 20, Color("ff9f9f"), 680)
	var close := Button.new()
	close.text = "TUTUP"
	close.position = Vector2(540, 560)
	close.size = Vector2(200, 56)
	close.add_theme_font_size_override("font_size", 26)
	close.pressed.connect(func(): closed.emit())
	add_child(close)
	_refresh()


func _label(t: String, pos: Vector2, fs: int, col: Color, w: float) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.size = Vector2(w, fs + 16)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	add_child(l)
	return l


func _row(r: Dictionary, y: float) -> void:
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, 0.06)
	bg.position = Vector2(325, y)
	bg.size = Vector2(630, 96)
	add_child(bg)
	var n := Label.new()
	n.text = str(r.name)
	n.position = Vector2(345, y + 8)
	n.add_theme_font_size_override("font_size", 26)
	add_child(n)
	var d := Label.new()
	d.text = str(r.desc)
	d.position = Vector2(345, y + 44)
	d.add_theme_font_size_override("font_size", 18)
	d.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	add_child(d)
	var lv := Label.new()
	lv.position = Vector2(345, y + 68)
	lv.add_theme_font_size_override("font_size", 18)
	lv.add_theme_color_override("font_color", Color("7bd88f"))
	add_child(lv)
	level_labels[r.id] = lv
	var b := Button.new()
	b.position = Vector2(745, y + 12)
	b.size = Vector2(190, 72)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(_buy.bind(str(r.id)))
	add_child(b)
	buttons[r.id] = b


func _fmt(v: int) -> String:
	var s := str(v)
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "." + out
	return out


func _refresh() -> void:
	coin_label.text = "ShadowCoin: %s" % _fmt(int(Game.coins["shadow"]))
	for r in ROWS:
		var id: String = str(r.id)
		var lv: int = Game.up_level(id)
		level_labels[id].text = "Level %d / %d" % [lv, Game.UP_MAX]
		var cost: int = Game.up_cost(id)
		var b: Button = buttons[id]
		if cost < 0:
			b.text = "MAKS"
			b.disabled = true
		else:
			b.text = "UPGRADE\n%s" % _fmt(cost)
			b.disabled = int(Game.coins["shadow"]) < cost


func _buy(id: String) -> void:
	if Game.buy_up(id):
		if tower != null and is_instance_valid(tower):
			tower.apply_upgrades(false)
		note.text = ""
	else:
		note.text = "ShadowCoin tidak cukup"
	_refresh()
