extends Control
## Menu profil ninja (ukuran sama dengan menu tower): kiri upgrade bintang, kanan upgrade level,
## bawah daftar ninja yang dimiliki (idle bergerak, 3 terlihat, geser untuk melihat sisanya).
## Game TIDAK berhenti saat menu terbuka.

signal closed
signal guards_changed
signal ninja_changed

const Game = preload("res://scripts/game.gd")
const SkinScript = preload("res://scripts/skin_sprite.gd")
const AuraFx = preload("res://scripts/aura_fx.gd")

const PANEL := Rect2(100, 50, 1080, 580)
const VISIBLE := 3
const CARD_X0 := 170.0
const CARD_W := 300.0
const CARD_GAP := 20.0
const CARD_Y := 344.0
const CARD_H := 240.0

var tower = null
var coin_label: Label
var note: Label
var sel_id := ""
var first := 0                   # indeks ninja pertama yang terlihat di daftar bawah
var st_name: Label
var st_info: Label
var st_btn: Button
var lv_title: Label
var lv_eff: Label
var lv_hint: Label
var lv_up1: Button
var lv_up10: Button
var card_title: Array = []
var card_name: Array = []
var card_holder: Array = []
var card_skin: Array = []
var card_shown: Array = ["?", "?", "?"]
var card_frame: Array = []
var card_btn: Array = []
var prev_btn: Button
var next_btn: Button
var page_label: Label
var drag_x := -1.0


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.12, 0.22, 0.94)
	bg.position = PANEL.position
	bg.size = PANEL.size
	add_child(bg)
	var frame := ReferenceRect.new()
	frame.position = PANEL.position
	frame.size = PANEL.size
	frame.border_color = Color(1, 1, 1, 0.35)
	frame.border_width = 4.0
	frame.editor_only = false
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	var catcher := Control.new()
	catcher.position = PANEL.position
	catcher.size = PANEL.size
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(catcher)

	_label("PROFIL NINJA", Vector2(124, 58), 34, Color("ffd166"), 300, HORIZONTAL_ALIGNMENT_LEFT)
	coin_label = _label("", Vector2(380, 66), 22, Color("ffd166"), 620, HORIZONTAL_ALIGNMENT_CENTER)
	var close := Button.new()
	close.text = "X"
	close.position = Vector2(1100, 58)
	close.size = Vector2(64, 44)
	close.add_theme_font_size_override("font_size", 26)
	close.pressed.connect(_close)
	add_child(close)

	# kiri: upgrade bintang
	_box(Vector2(120, 112), Vector2(510, 190))
	st_name = _label("", Vector2(132, 118), 30, Color("ffe27a"), 486, HORIZONTAL_ALIGNMENT_LEFT)
	st_info = _label("", Vector2(132, 164), 19, Color("ff9ee8"), 486, HORIZONTAL_ALIGNMENT_LEFT)
	st_btn = Button.new()
	st_btn.position = Vector2(140, 222)
	st_btn.size = Vector2(470, 60)
	st_btn.add_theme_font_size_override("font_size", 22)
	st_btn.pressed.connect(_star)
	add_child(st_btn)

	# kanan: upgrade level
	_box(Vector2(650, 112), Vector2(510, 190))
	lv_title = _label("", Vector2(662, 116), 28, Color.WHITE, 486, HORIZONTAL_ALIGNMENT_LEFT)
	lv_eff = _label("", Vector2(662, 154), 18, Color("ffd166"), 486, HORIZONTAL_ALIGNMENT_LEFT)
	lv_hint = _label("", Vector2(662, 180), 14, Color(1, 1, 1, 0.6), 486, HORIZONTAL_ALIGNMENT_LEFT)
	lv_up1 = _btn(Vector2(664, 214), Vector2(228, 70), _up.bind(1))
	lv_up10 = _btn(Vector2(906, 214), Vector2(238, 70), _up.bind(10))

	# bawah: daftar ninja
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.25)
	line.position = Vector2(120, 306)
	line.size = Vector2(1040, 3)
	add_child(line)
	_label("NINJA KAMU", Vector2(124, 310), 22, Color(1, 1, 1, 0.9), 400, HORIZONTAL_ALIGNMENT_LEFT)
	page_label = _label("", Vector2(760, 312), 18, Color(1, 1, 1, 0.7), 400, HORIZONTAL_ALIGNMENT_RIGHT)
	for k in VISIBLE:
		_card(k, CARD_X0 + (CARD_W + CARD_GAP) * k, CARD_Y)
	prev_btn = _btn(Vector2(120, 440), Vector2(44, 70), _page.bind(-1))
	prev_btn.text = "<"
	prev_btn.add_theme_font_size_override("font_size", 26)
	next_btn = _btn(Vector2(1136, 440), Vector2(44, 70), _page.bind(1))
	next_btn.text = ">"
	next_btn.add_theme_font_size_override("font_size", 26)
	note = _label("", Vector2(120, 596), 17, Color("ff9f9f"), 1040, HORIZONTAL_ALIGNMENT_CENTER)

	var ids: Array = Game.owned_chars()
	if not ids.is_empty():
		sel_id = str(Game.guards[0]) if ids.has(str(Game.guards[0])) else str(ids[0])
		first = clampi(ids.find(sel_id), 0, maxi(0, ids.size() - VISIBLE))
	_refresh()


func _close() -> void:
	closed.emit()


func _label(t: String, pos: Vector2, fs: int, col: Color, w: float, align: int) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.size = Vector2(w, fs + 14)
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	add_child(l)
	return l


func _btn(pos: Vector2, sz: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = sz
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(cb)
	add_child(b)
	return b


func _box(pos: Vector2, sz: Vector2) -> ReferenceRect:
	var b := ColorRect.new()
	b.color = Color(0, 0, 0, 0.55)
	b.position = pos
	b.size = sz
	add_child(b)
	var f := ReferenceRect.new()
	f.position = pos
	f.size = sz
	f.border_color = Color(1, 1, 1, 0.25)
	f.border_width = 2.0
	f.editor_only = false
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(f)
	return f


# ---------------------------------------------------------------- kartu ninja

func _card(k: int, x: float, y: float) -> void:
	card_frame.append(_box(Vector2(x, y), Vector2(CARD_W, CARD_H)))
	card_title.append(_label("", Vector2(x + 10, y + 4), 16, Color("7bd88f"), CARD_W - 20, HORIZONTAL_ALIGNMENT_LEFT))
	var holder := Node2D.new()
	holder.position = Vector2(x + CARD_W * 0.5, y + 170.0)
	holder.scale = Vector2(1.1, 1.1)
	add_child(holder)
	card_holder.append(holder)
	card_skin.append(null)
	card_name.append(_label("", Vector2(x + 10, y + 188), 20, Color("ffe27a"), CARD_W - 20, HORIZONTAL_ALIGNMENT_CENTER))
	var tap := Button.new()
	tap.flat = true
	tap.position = Vector2(x, y)
	tap.size = Vector2(CARD_W, CARD_H)
	tap.pressed.connect(_pick.bind(k))
	add_child(tap)
	card_btn.append(tap)


func _id_at(k: int) -> String:
	var ids: Array = Game.owned_chars()
	var idx: int = first + k
	if idx < 0 or idx >= ids.size():
		return ""
	return str(ids[idx])


func _pick(k: int) -> void:
	var id: String = _id_at(k)
	if id != "":
		sel_id = id
		note.text = ""
		_refresh()


func _page(dir: int) -> void:
	var n: int = Game.owned_chars().size()
	first = clampi(first + dir, 0, maxi(0, n - VISIBLE))
	_refresh()


func _input(e: InputEvent) -> void:
	# geser daftar ninja dengan jari/mouse
	var mb := e as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		var area := Rect2(CARD_X0, CARD_Y, (CARD_W + CARD_GAP) * VISIBLE, CARD_H)
		if mb.pressed:
			drag_x = mb.position.x if area.has_point(mb.position) else -1.0
		else:
			if drag_x >= 0.0:
				var dx: float = mb.position.x - drag_x
				if dx < -70.0:
					_page(1)
				elif dx > 70.0:
					_page(-1)
			drag_x = -1.0


func _set_card_skin(k: int, id: String) -> void:
	for ch in card_holder[k].get_children():
		ch.queue_free()
	var old = card_skin[k]
	if old != null and is_instance_valid(old):
		old.queue_free()
	card_skin[k] = null
	card_shown[k] = id
	var ci: int = Game.char_index_by_id(id) if id != "" else -1
	if ci < 0:
		return
	var c: Dictionary = Game.chars()[ci]
	if str(c.json) == "":
		return
	var s = SkinScript.new()
	if s.setup(str(c.json)):
		if Game.star_of(id) >= Game.STAR_MAX:
			var au = AuraFx.new()
			au.skin = s
			au.z_index = 0   # di menu: urutan anak (aura sebelum sprite), bukan z negatif yang tenggelam di bawah panel
			card_holder[k].add_child(au)
		card_holder[k].add_child(s)
		card_skin[k] = s
	else:
		s.free()


# ---------------------------------------------------------------- aksi upgrade

func _up(n: int) -> void:
	if sel_id == "":
		return
	var got: int = Game.buy_ninja(sel_id, n)
	if got == 0:
		note.text = "ShadowCoin tidak cukup"
	else:
		note.text = ""
		ninja_changed.emit()
	_refresh()


func _star() -> void:
	if sel_id == "":
		return
	if not Game.buy_star(sel_id):
		note.text = "Fragmen belum cukup (didapat dari gacha)"
	else:
		note.text = ""
		card_shown = ["?", "?", "?"]   # bangun ulang idle agar aura bintang maksimal langsung tampil
	_refresh()


func _char_name(id: String) -> String:
	var ci: int = Game.char_index_by_id(id)
	if ci < 0:
		return "(KOSONG)"
	return str(Game.chars()[ci].name)


func _fmt(v: int) -> String:
	var s := str(v)
	var out := ""
	var c := 0
	for k in range(s.length() - 1, -1, -1):
		out = s[k] + out
		c += 1
		if c % 3 == 0 and k > 0:
			out = "." + out
	return out


func _refresh() -> void:
	coin_label.text = "ShadowCoin %s      KageCoin %s" % [_fmt(int(Game.coins["shadow"])), _fmt(int(Game.coins["kage"]))]
	var ids: Array = Game.owned_chars()
	first = clampi(first, 0, maxi(0, ids.size() - VISIBLE))
	for k in VISIBLE:
		var id: String = _id_at(k)
		if card_shown[k] != id:
			_set_card_skin(k, id)
		var has: bool = id != ""
		card_name[k].text = "%s  Lv %d" % [_char_name(id), Game.ninja_level(id)] if has else ""
		var tag := ""
		if has:
			tag = "BINTANG %d/%d" % [Game.star_of(id), Game.STAR_MAX]
			var gi: int = Game.guards.find(id)
			if gi == 0:
				tag += "   (DIKENDALIKAN)"
			elif gi > 0:
				tag += "   (PENJAGA %d)" % (gi + 1)
		card_title[k].text = tag
		card_btn[k].disabled = not has
		card_frame[k].border_color = Color("ffd166") if (has and id == sel_id) else Color(1, 1, 1, 0.25)
		card_frame[k].border_width = 5.0 if (has and id == sel_id) else 2.0
	prev_btn.disabled = first <= 0
	next_btn.disabled = first + VISIBLE >= ids.size()
	prev_btn.visible = ids.size() > VISIBLE
	next_btn.visible = ids.size() > VISIBLE
	page_label.text = "%d ninja" % ids.size() + ("   (geser untuk melihat lainnya)" if ids.size() > VISIBLE else "")

	if sel_id == "":
		st_name.text = "(belum ada ninja)"
		return
	var sid: String = sel_id
	st_name.text = _char_name(sid).to_upper()
	var st: int = Game.star_of(sid)
	var cost: int = Game.star_cost(sid)
	if cost < 0:
		st_info.text = "BINTANG %d/%d  (MAKS, AURA MENYALA)" % [st, Game.STAR_MAX]
		st_btn.text = "BINTANG MAKS"
		st_btn.disabled = true
	else:
		st_info.text = "BINTANG %d/%d    FRAGMEN %d/%d" % [st, Game.STAR_MAX, Game.fragments_of(sid), cost]
		st_btn.text = "NAIK BINTANG"
		st_btn.disabled = Game.fragments_of(sid) < cost
	var lv: int = Game.ninja_level(sid)
	lv_title.text = "LEVEL NINJA  %d / %d" % [lv, Game.NINJA_MAX]
	lv_eff.text = "HP +%d%%   ATK +%d%%   CHAKRA +%d%%" % [int(round(float(Game.NINJA_STEP["hp"]) * 100.0 * (lv - 1))), int(round(float(Game.NINJA_STEP["atk"]) * 100.0 * (lv - 1))), int(round(float(Game.NINJA_STEP["ch"]) * 100.0 * (lv - 1)))]
	lv_hint.text = "Tiap level: HP +5%, ATK +4%, chakra +0,4%."
	var c1: int = Game.ninja_cost(sid)
	if c1 < 0:
		lv_up1.text = "LEVEL MAKS"
		lv_up1.disabled = true
		lv_up10.text = "LEVEL MAKS"
		lv_up10.disabled = true
	else:
		lv_up1.text = "NAIK 1 LEVEL\n%s" % _fmt(c1)
		lv_up1.disabled = int(Game.coins["shadow"]) < c1
		var n10: int = mini(10, Game.NINJA_MAX - lv)
		var c10: int = Game.ninja_cost_n(sid, n10)
		lv_up10.text = "NAIK %d LEVEL\n%s" % [n10, _fmt(c10)]
		lv_up10.disabled = int(Game.coins["shadow"]) < c10


func _process(_delta: float) -> void:
	var ms: int = Time.get_ticks_msec()
	for k in VISIBLE:
		var s = card_skin[k]
		if s != null and is_instance_valid(s):
			s.pose("idle", float(ms) / 1000.0, -1.0, 1, false)
