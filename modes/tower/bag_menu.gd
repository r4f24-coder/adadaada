extends Control
## Tas: menyimpan fragmen hasil gacha dan kartu equip. Kartu yang tidak dipakai bisa dihapus.
## Dibuka dari tombol TAS di menu profil (sebagai lapisan di atasnya).

signal closed
signal changed

const Game = preload("res://scripts/game.gd")

const RAR_COL := [Color("c9d1d9"), Color("5ec8ff"), Color("ffb347")]
const FRAG_IDS := ["naruto", "minato", "hiruzen", "hashirama"]
const PER_PAGE := 15

var tab := 0            # 0 = fragmen, 1 = kartu
var page := 0
var sel_card := -1
var body: Control
var note: Label


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.14, 0.98)
	bg.position = Vector2(130, 62)
	bg.size = Vector2(1020, 556)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)
	var fr := ReferenceRect.new()
	fr.position = bg.position
	fr.size = bg.size
	fr.border_color = Color(1, 1, 1, 0.35)
	fr.border_width = 3.0
	fr.editor_only = false
	fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fr)
	_text("TAS", Vector2(150, 68), 30, Color("ffd166"))
	_button(Vector2(330, 70), Vector2(170, 44), "FRAGMEN", 20, _set_tab.bind(0))
	_button(Vector2(510, 70), Vector2(170, 44), "KARTU", 20, _set_tab.bind(1))
	_button(Vector2(1070, 70), Vector2(64, 44), "X", 24, _close)
	note = _text("", Vector2(150, 572), 17, Color("ff9f9f"))
	body = Control.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)
	_build()


func _close() -> void:
	closed.emit()


func _text(t: String, pos: Vector2, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _button(pos: Vector2, sz: Vector2, txt: String, fs: int, cb: Callable, parent: Node = null) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = sz
	b.text = txt
	b.add_theme_font_size_override("font_size", fs)
	b.pressed.connect(cb)
	(parent if parent != null else self).add_child(b)
	return b


func _set_tab(t: int) -> void:
	tab = t
	page = 0
	sel_card = -1
	note.text = ""
	_build()


func _clear_body() -> void:
	for ch in body.get_children():
		ch.queue_free()


func _build() -> void:
	_clear_body()
	if tab == 0:
		_build_frags()
	else:
		_build_cards()


func _char_name(id: String) -> String:
	var ci: int = Game.char_index_by_id(id)
	if ci < 0:
		return id.to_upper()
	return str(Game.chars()[ci].name)


func _add(n: Node) -> void:
	body.add_child(n)


func _lbl(t: String, pos: Vector2, sz: Vector2, fs: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.size = sz
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(l)
	return l


func _box(pos: Vector2, sz: Vector2, col: Color) -> void:
	var c := ColorRect.new()
	c.color = Color(0, 0, 0, 0.55)
	c.position = pos
	c.size = sz
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(c)
	var f := ReferenceRect.new()
	f.position = pos
	f.size = sz
	f.border_color = col
	f.border_width = 2.0
	f.editor_only = false
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(f)


# ---------------------------------------------------------------- fragmen

func _build_frags() -> void:
	_lbl("Fragmen hasil gacha. Dipakai untuk menaikkan bintang ninja di menu profil.", Vector2(150, 124), Vector2(980, 30), 18, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_LEFT)
	var ids: Array = FRAG_IDS.duplicate()
	for k in Game.fragments:
		if int(Game.fragments[k]) > 0 and not ids.has(str(k)):
			ids.append(str(k))
	for i in ids.size():
		var id: String = str(ids[i])
		var x: float = 150.0 + 246.0 * (i % 4)
		var y: float = 170.0 + 190.0 * (i / 4)
		var n: int = Game.fragments_of(id)
		_box(Vector2(x, y), Vector2(236, 178), Color("ff9ee8") if n > 0 else Color(1, 1, 1, 0.2))
		var path := "res://modes/tower/images/fragment_%s.png" % id
		if ResourceLoader.exists(path):
			var tr := TextureRect.new()
			tr.texture = load(path)
			tr.position = Vector2(x + 48, y + 8)
			tr.size = Vector2(140, 100)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.modulate = Color.WHITE if n > 0 else Color(1, 1, 1, 0.35)
			_add(tr)
		_lbl(_char_name(id), Vector2(x, y + 108), Vector2(236, 28), 20, Color("ffe27a"))
		var need: int = Game.star_cost(id)
		var txt: String = "x %d" % n
		if need > 0:
			txt += "   (bintang berikut: %d)" % need
		_lbl(txt, Vector2(x, y + 140), Vector2(236, 26), 16, Color("ff9ee8") if n > 0 else Color(1, 1, 1, 0.5))


# ---------------------------------------------------------------- kartu

func _build_cards() -> void:
	var cards: Array = Game.cards.duplicate()
	cards.sort_custom(func(a, b): return int(a["r"]) > int(b["r"]))
	var pages: int = maxi(1, int(ceil(float(cards.size()) / float(PER_PAGE))))
	page = clampi(page, 0, pages - 1)
	_lbl("%d / %d kartu" % [Game.cards.size(), Game.CARD_MAX], Vector2(700, 76), Vector2(220, 34), 20, Color("ffd166"))
	var sel: Dictionary = Game.card_by_id(sel_card)
	var del := _button(Vector2(930, 70), Vector2(130, 44), "HAPUS", 20, _delete, body)
	del.disabled = sel.is_empty()
	if cards.is_empty():
		_lbl("Tas kartu kosong. Kartu jatuh dari monster dan bos.", Vector2(150, 300), Vector2(980, 36), 22, Color(1, 1, 1, 0.7))
	for i in PER_PAGE:
		var idx: int = page * PER_PAGE + i
		if idx >= cards.size():
			break
		var c: Dictionary = cards[idx]
		var cid: int = int(c["id"])
		var cx: float = 150.0 + 196.0 * (i % 5)
		var cy: float = 124.0 + 136.0 * (i / 5)
		var own: String = Game.card_owner(cid)
		var txt: String = "%s\n%s" % [str(Game.CARD_RARITY[int(c["r"])]), Game.card_text(c)]
		if own != "":
			txt += "\n(dipakai %s)" % _char_name(own)
		var b := _button(Vector2(cx, cy), Vector2(188, 126), txt, 15, _select.bind(cid), body)
		var col: Color = RAR_COL[int(c["r"])]
		b.add_theme_color_override("font_color", col)
		b.add_theme_color_override("font_hover_color", col)
		b.add_theme_color_override("font_pressed_color", col)
		if cid == sel_card:
			var f := ReferenceRect.new()
			f.position = Vector2(cx, cy)
			f.size = Vector2(188, 126)
			f.border_color = Color("ffd166")
			f.border_width = 5.0
			f.editor_only = false
			f.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_add(f)
	var pv := _button(Vector2(150, 560), Vector2(60, 46), "<", 22, _turn.bind(-1), body)
	pv.disabled = page <= 0
	var nx := _button(Vector2(1070, 560), Vector2(64, 46), ">", 22, _turn.bind(1), body)
	nx.disabled = page >= pages - 1
	_lbl("halaman %d/%d" % [page + 1, pages], Vector2(480, 568), Vector2(320, 30), 17, Color(1, 1, 1, 0.7))


func _turn(d: int) -> void:
	page += d
	sel_card = -1
	_build()


func _select(cid: int) -> void:
	sel_card = -1 if sel_card == cid else cid
	note.text = ""
	_build()


func _delete() -> void:
	var c: Dictionary = Game.card_by_id(sel_card)
	if c.is_empty():
		return
	if not Game.delete_card(sel_card):
		note.text = "Kartu sedang dipakai ninja. Lepas dulu di menu profil."
		return
	sel_card = -1
	note.text = "Kartu dihapus"
	changed.emit()
	_build()
