extends Control
## Menu RANK (tombol piala di samping GACHA). Peringkat KageCoin semua pemain: HANYA yang punya KageCoin (>= 1) tampil;
## begitu saldo jadi 0 pemain keluar dari daftar. Ketuk satu baris untuk melihat detail pemain: profil, ninja penjaga 1,
## jumlah KageCoin (besar) dengan total dalam ShadowCoin (kecil), kartu Legenda miliknya, dan riwayat transaksinya.
## Data dari server (/rank, /rank_player). Game TIDAK berhenti saat menu terbuka.

signal closed
signal guards_changed

const Game = preload("res://scripts/game.gd")
const SkinScript = preload("res://scripts/skin_sprite.gd")
const CardView = preload("res://scripts/card_view.gd")
const StarRow = preload("res://scripts/star_row.gd")

const PANEL := Rect2(100, 50, 1080, 580)
const COIN_PATH := "res://modes/tower/images/kagecoin.png"

var tower = null
var status: Label
var me_label: Label
var list_box: VBoxContainer
var detail: Control = null
var det_skin = null
var det_holder: Node2D = null
var busy := false
var req_seq := 0


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.12, 0.22, 0.95)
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

	_label("RANK KAGECOIN", Vector2(124, 58), 34, Color("ffd166"), 520, HORIZONTAL_ALIGNMENT_LEFT, self)
	_label("Hanya pemain yang punya KageCoin. Ketuk nama untuk melihat detail.", Vector2(124, 100), 16, Color(1, 1, 1, 0.6), 700, HORIZONTAL_ALIGNMENT_LEFT, self)
	var close := Button.new()
	close.text = "X"
	close.position = Vector2(1100, 58)
	close.size = Vector2(64, 44)
	close.add_theme_font_size_override("font_size", 26)
	close.pressed.connect(_close)
	add_child(close)

	# kepala tabel: nomor | nickname | KageCoin
	var hd := ColorRect.new()
	hd.color = Color(1, 1, 1, 0.1)
	hd.position = Vector2(124, 130)
	hd.size = Vector2(1032, 36)
	add_child(hd)
	_label("RANK", Vector2(134, 134), 19, Color(1, 1, 1, 0.75), 100, HORIZONTAL_ALIGNMENT_LEFT, self)
	_label("NICKNAME", Vector2(264, 134), 19, Color(1, 1, 1, 0.75), 400, HORIZONTAL_ALIGNMENT_LEFT, self)
	_label("KAGECOIN", Vector2(860, 134), 19, Color(1, 1, 1, 0.75), 280, HORIZONTAL_ALIGNMENT_RIGHT, self)
	var sc := ScrollContainer.new()
	sc.position = Vector2(124, 170)
	sc.size = Vector2(1032, 400)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 3)
	list_box.custom_minimum_size = Vector2(1016, 0)
	sc.add_child(list_box)
	me_label = _label("", Vector2(124, 578), 20, Color("7bd88f"), 1032, HORIZONTAL_ALIGNMENT_LEFT, self)
	status = _label("Memuat peringkat...", Vector2(124, 590), 15, Color(1, 1, 1, 0.6), 1032, HORIZONTAL_ALIGNMENT_RIGHT, self)
	_load_rank()


func _label(t: String, pos: Vector2, fs: int, col: Color, w: float, al: int, parent: Node) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.size = Vector2(w, fs + 12)
	l.horizontal_alignment = al as HorizontalAlignment
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _coin_icon(pos: Vector2, sz: Vector2, parent: Node) -> void:
	if not ResourceLoader.exists(COIN_PATH):
		return
	var t := TextureRect.new()
	t.texture = load(COIN_PATH)
	t.position = pos
	t.size = sz
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)


func _fmt(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	var n := s.length()
	for i in n:
		out += s[i]
		if (n - 1 - i) % 3 == 0 and i < n - 1:
			out += "."
	return ("-" if v < 0 else "") + out


func _when(t: int) -> String:
	var off: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(t + off)
	return "%02d/%02d %02d:%02d" % [int(d["day"]), int(d["month"]), int(d["hour"]), int(d["minute"])]


func _close() -> void:
	req_seq += 1
	closed.emit()


# ---------------------------------------------------------------- daftar rank

func _load_rank() -> void:
	if not Game.server_on():
		status.text = "Rank hanya tersedia saat online."
		return
	busy = true
	var d: Dictionary = await Game.api().rank()
	busy = false
	if not is_instance_valid(self):
		return
	if not bool(d.get("ok", false)):
		status.text = str(d.get("reason", "gagal memuat rank"))
		return
	status.text = ""
	_fill_list(Array(d.get("list", [])))
	var me = d.get("me", null)
	if typeof(me) == TYPE_DICTIONARY:
		me_label.text = "Peringkatmu: #%d  (%s KageCoin)" % [int(me["rank"]), _fmt(int(me["kage"]))]
		me_label.add_theme_color_override("font_color", Color("7bd88f"))
	else:
		me_label.text = "Kamu belum punya KageCoin, jadi belum masuk rank."
		me_label.add_theme_color_override("font_color", Color("ff9f9f"))


func _fill_list(list: Array) -> void:
	for c in list_box.get_children():
		c.queue_free()
	if list.is_empty():
		var e := Label.new()
		e.text = "Belum ada pemain yang punya KageCoin."
		e.add_theme_font_size_override("font_size", 20)
		e.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
		list_box.add_child(e)
		return
	var medal: Array = [Color("ffd24a"), Color("d6dde6"), Color("e0934f")]
	for it in list:
		var rk: int = int(it["rank"])
		var b := Button.new()
		b.custom_minimum_size = Vector2(1016, 44)
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		var row := ColorRect.new()
		row.color = Color(1, 1, 1, 0.06 if rk % 2 == 0 else 0.0)
		row.size = Vector2(1016, 44)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(row)
		var col: Color = medal[rk - 1] if rk <= 3 else Color(1, 1, 1, 0.85)
		_label("#%d" % rk, Vector2(10, 6), 24, col, 110, HORIZONTAL_ALIGNMENT_LEFT, b)
		_label(str(it["name"]), Vector2(140, 6), 24, col if rk <= 3 else Color.WHITE, 560, HORIZONTAL_ALIGNMENT_LEFT, b)
		_label(_fmt(int(it["kage"])), Vector2(600, 6), 24, Color("ffe27a"), 340, HORIZONTAL_ALIGNMENT_RIGHT, b)
		_coin_icon(Vector2(950, 6), Vector2(32, 32), b)
		b.pressed.connect(_open_detail.bind(str(it["id"]), str(it["name"])))
		list_box.add_child(b)


# ---------------------------------------------------------------- detail pemain

func _open_detail(id: String, nm: String) -> void:
	if detail != null or busy:
		return
	req_seq += 1
	var my_seq: int = req_seq
	status.text = "Memuat %s..." % nm
	busy = true
	var d: Dictionary = await Game.api().rank_player(id)
	busy = false
	if not is_instance_valid(self) or my_seq != req_seq:
		return
	if not bool(d.get("ok", false)):
		status.text = str(d.get("reason", "gagal"))
		return
	status.text = ""
	_build_detail(d)


func _box(parent: Node, pos: Vector2, sz: Vector2, col: Color = Color(1, 1, 1, 0.07)) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.position = pos
	r.size = sz
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _build_detail(d: Dictionary) -> void:
	detail = Control.new()
	detail.position = Vector2.ZERO
	detail.size = Vector2(1280, 720)
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(detail)
	var bg := ColorRect.new()
	bg.color = Color(0.07, 0.09, 0.18, 0.99)
	bg.position = PANEL.position
	bg.size = PANEL.size
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	detail.add_child(bg)
	var back := Button.new()
	back.text = "X"
	back.position = Vector2(1100, 58)
	back.size = Vector2(64, 44)
	back.add_theme_font_size_override("font_size", 26)
	back.pressed.connect(_close_detail)
	detail.add_child(back)
	_label("DETAIL PEMAIN", Vector2(124, 58), 30, Color("ffd166"), 400, HORIZONTAL_ALIGNMENT_LEFT, detail)

	# merah: profil (lingkaran level + nama)
	_box(detail, Vector2(124, 108), Vector2(616, 64))
	var lv: int = Game.level_of(int(d.get("xp", 0)))
	var ring := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.2, 0.36, 1)
	sb.set_corner_radius_all(26)
	sb.border_color = Color("ffd166")
	sb.set_border_width_all(3)
	ring.add_theme_stylebox_override("panel", sb)
	ring.position = Vector2(134, 114)
	ring.size = Vector2(52, 52)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(ring)
	_label("%d" % lv, Vector2(134, 124), 22, Color("ffd166"), 52, HORIZONTAL_ALIGNMENT_CENTER, detail)
	_label(str(d.get("name", "?")), Vector2(200, 112), 32, Color.WHITE, 420, HORIZONTAL_ALIGNMENT_LEFT, detail)
	_label("Level akun %d" % lv, Vector2(560, 124), 17, Color(1, 1, 1, 0.6), 170, HORIZONTAL_ALIGNMENT_RIGHT, detail)

	# biru: KageCoin besar di tengah + total ShadowCoin kecil
	_box(detail, Vector2(124, 180), Vector2(616, 120))
	var kage: int = int(d.get("kage", 0))
	var big := _fmt(kage)
	var fs := 54
	var tw: float = ThemeDB.fallback_font.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x0: float = 124.0 + (616.0 - (tw + 76.0)) * 0.5
	_coin_icon(Vector2(x0, 196), Vector2(64, 64), detail)
	_label(big, Vector2(x0 + 76.0, 190), fs, Color("ffe27a"), tw + 20.0, HORIZONTAL_ALIGNMENT_LEFT, detail)
	var price: int = int(d.get("price", 0))
	var tot: String = "total jika ditukar: %s ShadowCoin  (1 KageCoin = %s)" % [_fmt(int(float(d.get("shadow_total", 0)))), _fmt(price)] if price > 0 else "total ShadowCoin: harga belum tersedia"
	_label("KAGECOIN", Vector2(124, 258), 15, Color(1, 1, 1, 0.55), 616, HORIZONTAL_ALIGNMENT_CENTER, detail)
	_label(tot, Vector2(124, 276), 14, Color(1, 1, 1, 0.6), 616, HORIZONTAL_ALIGNMENT_CENTER, detail)

	# kartu
	var cards: Array = Array(d.get("cards", []))
	_label("KARTU LEGENDA  (%d)    kartu Biasa: %d" % [cards.size(), int(d.get("common", 0))], Vector2(124, 306), 17, Color("ffd166"), 616, HORIZONTAL_ALIGNMENT_LEFT, detail)
	var cs := ScrollContainer.new()
	cs.position = Vector2(124, 330)
	cs.size = Vector2(616, 140)
	cs.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail.add_child(cs)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 6)
	cs.add_child(ch)
	if cards.is_empty():
		var e := Label.new()
		e.text = "Tidak punya kartu Legenda."
		e.add_theme_font_size_override("font_size", 17)
		e.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
		ch.add_child(e)
	for c in cards:
		var tag := ""
		if bool(c.get("listed", false)):
			tag = "dijual"
		elif str(c.get("eq", "")) != "":
			tag = "dipakai"
		var cv = CardView.new()
		cv.custom_minimum_size = Vector2(100, 134)
		ch.add_child(cv)
		cv.setup(c, false, tag)
		cv.set_deferred("mouse_filter", Control.MOUSE_FILTER_IGNORE)   # (CardView mengaturnya di _ready) supaya daftar bisa digeser

	# hijau: ninja penjaga 1
	_box(detail, Vector2(760, 108), Vector2(396, 362))
	_label("NINJA PENJAGA 1", Vector2(760, 112), 18, Color(1, 1, 1, 0.8), 396, HORIZONTAL_ALIGNMENT_CENTER, detail)
	det_holder = Node2D.new()
	det_holder.position = Vector2(958, 380)
	det_holder.scale = Vector2(1.3, 1.3)
	detail.add_child(det_holder)
	var nid: String = str(d.get("char", "naruto"))
	var ci: int = Game.char_index_by_id(nid)
	var cname: String = "?"
	if ci >= 0:
		var cdef: Dictionary = Game.chars()[ci]
		cname = str(cdef.name)
		if str(cdef.json) != "":
			var s = SkinScript.new()
			if s.setup(str(cdef.json)):
				det_holder.add_child(s)
				det_skin = s
			else:
				s.free()
	_label(cname, Vector2(760, 392), 26, Color("ffe27a"), 396, HORIZONTAL_ALIGNMENT_CENTER, detail)
	var sr = StarRow.new()
	sr.position = Vector2(868, 428)
	sr.size = Vector2(180, 26)
	detail.add_child(sr)
	sr.setup(int(d.get("stars", 0)), Game.STAR_MAX)
	_label("Level ninja %d" % int(d.get("nlv", 1)), Vector2(760, 454), 15, Color(1, 1, 1, 0.6), 396, HORIZONTAL_ALIGNMENT_CENTER, detail)

	# kuning: riwayat transaksi
	_label("RIWAYAT TRANSAKSI", Vector2(124, 478), 17, Color("ffd166"), 400, HORIZONTAL_ALIGNMENT_LEFT, detail)
	var hx := 124.0
	for c in [["WAKTU", 130.0], ["JENIS", 150.0], ["AKSI", 120.0], ["HARGA", 330.0], ["DENGAN", 270.0]]:
		_label(str(c[0]), Vector2(hx, 500), 14, Color(1, 1, 1, 0.5), float(c[1]), HORIZONTAL_ALIGNMENT_LEFT, detail)
		hx += float(c[1])
	var hs := ScrollContainer.new()
	hs.position = Vector2(124, 522)
	hs.size = Vector2(1032, 104)
	hs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail.add_child(hs)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 0)
	hv.custom_minimum_size = Vector2(1016, 0)
	hs.add_child(hv)
	var hist: Array = Array(d.get("history", []))
	if hist.is_empty():
		var e2 := Label.new()
		e2.text = "Belum ada transaksi."
		e2.add_theme_font_size_override("font_size", 16)
		e2.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
		hv.add_child(e2)
	for h in hist:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		var kind: String = str(h.get("kind", ""))
		var sell: bool = str(h.get("side", "")) == "sell"
		var kname: String = "KAGE" if kind == "kage" else ("JOUNIN" if kind == "jounin" else "KARTU")
		var kcol: Color = Color("ffe27a") if kind == "kage" else (Color("8fd3ff") if kind == "jounin" else Color("ffd166"))
		var pr: String = ("%s" % _fmt(int(h.get("price", 0)))) if kind != "card" else ("%s KAGE" % _fmt(int(h.get("price", 0))))
		row.add_child(_cell(_when(int(h.get("t", 0))), 130, Color(1, 1, 1, 0.75)))
		row.add_child(_cell(kname, 150, kcol))
		row.add_child(_cell("JUAL" if sell else "BELI", 120, Color("ff9fb0") if sell else Color("7bd88f")))
		row.add_child(_cell(pr, 330, Color.WHITE))
		row.add_child(_cell(str(h.get("who", "")), 270, Color(1, 1, 1, 0.7)))
		hv.add_child(row)


func _cell(t: String, w: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.custom_minimum_size = Vector2(w, 24)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", col)
	l.clip_text = true
	return l


func _close_detail() -> void:
	if detail != null:
		detail.queue_free()
		detail = null
	det_skin = null
	det_holder = null


func _process(_delta: float) -> void:
	if det_skin != null and is_instance_valid(det_skin):
		det_skin.pose("idle", float(Time.get_ticks_msec()) / 1000.0, -1.0, 1, false)
