extends Control
## Pasar kartu Legenda antar pemain (tab TRADE > KARTU). Harga dalam KageCoin, minimal 1, penjual boleh pasang lebih tinggi.
## Tampilan: kartu yang dijual (gambar kartu bergerak seperti di tas) berjajar dan bisa digeser, di bawah tiap kartu
## nama penjual kecil, harga, dan tombol BELI. Di bawahnya riwayat penjualan semua pemain dan tombol JUAL KARTU
## yang membuka jendela baru (pilih kartu, pasang harga, daftar kartu yang kita jual maks 10 dan bisa ditarik).
## Semua transaksi diproses server (/market_list, /market_sell, /market_buy, /market_cancel).

signal message(text: String)
signal changed

const Game = preload("res://scripts/game.gd")
const CardView = preload("res://scripts/card_view.gd")
const MAX_SELL := 10
const COL_W := 146.0

var head: Label
var grid: HBoxContainer
var hist_rows: VBoxContainer
var sell_open_btn: Button
var popup: Control = null
var pop_pick: HBoxContainer
var pop_mine: HBoxContainer
var pop_spin: SpinBox
var pop_btn: Button
var pop_count: Label
var sel := -1
var busy := false
var listings: Array = []
var mine: Array = []
var sold: Array = []


func _ready() -> void:
	size = Vector2(608, 392)
	head = _label("PASAR KARTU LEGENDA  (harga dalam KageCoin)", Vector2(0, 0), 17, Color(1, 1, 1, 0.85), 608, self)
	var sc := ScrollContainer.new()
	sc.position = Vector2(8, 24)
	sc.size = Vector2(592, 240)
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	grid = HBoxContainer.new()
	grid.add_theme_constant_override("separation", 6)
	sc.add_child(grid)
	_label("RIWAYAT PENJUALAN KARTU", Vector2(8, 268), 15, Color(1, 1, 1, 0.8), 420, self).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var hd := HBoxContainer.new()
	hd.position = Vector2(8, 288)
	hd.add_theme_constant_override("separation", 0)
	add_child(hd)
	for c in [["WAKTU", 92], ["PENJUAL", 104], ["PEMBELI", 104], ["HARGA", 100]]:
		hd.add_child(_cell(str(c[0]), int(c[1]), Color(1, 1, 1, 0.5), 20))
	var hs := ScrollContainer.new()
	hs.position = Vector2(8, 308)
	hs.size = Vector2(412, 82)
	hs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(hs)
	hist_rows = VBoxContainer.new()
	hist_rows.add_theme_constant_override("separation", 1)
	hs.add_child(hist_rows)
	sell_open_btn = Button.new()
	sell_open_btn.text = "JUAL KARTU"
	sell_open_btn.position = Vector2(436, 304)
	sell_open_btn.size = Vector2(164, 80)
	sell_open_btn.add_theme_font_size_override("font_size", 22)
	sell_open_btn.pressed.connect(_open_popup)
	add_child(sell_open_btn)
	_fill_all()


func _label(t: String, pos: Vector2, fs: int, col: Color, w: float, parent: Node) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.size = Vector2(w, fs + 12)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func _cell(t: String, w: int, col: Color, h: int = 24, fs: int = 15) -> Label:
	var l := Label.new()
	l.text = t
	l.custom_minimum_size = Vector2(w, h)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.clip_text = true
	return l


func _when(t: int) -> String:
	var off: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(t + off)
	return "%02d/%02d %02d:%02d" % [int(d["day"]), int(d["month"]), int(d["hour"]), int(d["minute"])]


func _cap(r: String) -> String:
	return r.substr(0, 1).to_upper() + r.substr(1)


## Muat ulang dari server.
func refresh() -> void:
	_fill_all()
	if not Game.server_on():
		head.text = "Pasar kartu hanya tersedia saat online."
		return
	head.text = "PASAR KARTU LEGENDA  (harga dalam KageCoin)"
	if busy:
		return
	busy = true
	var d: Dictionary = await Game.api().market_list()
	busy = false
	if not is_instance_valid(self):
		return
	if bool(d.get("ok", false)):
		listings = Array(d.get("list", []))
		mine = Array(d.get("mine", []))
		sold = Array(d.get("sold", []))
	else:
		message.emit(str(d.get("reason", "gagal")))
	_fill_all()


func _fill_all() -> void:
	_fill_grid()
	_fill_hist()
	if popup != null:
		_fill_popup()


# ---------------------------------------------------------------- kartu yang dijual orang lain

func _fill_grid() -> void:
	for c in grid.get_children():
		c.queue_free()
	if listings.is_empty():
		var e := _cell("Belum ada kartu yang dijual pemain lain.", 580, Color(1, 1, 1, 0.5), 40, 17)
		grid.add_child(e)
		return
	for L in listings:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(COL_W, 0)
		col.add_theme_constant_override("separation", 2)
		var cv = CardView.new()
		cv.custom_minimum_size = Vector2(140, 172)
		col.add_child(cv)
		cv.setup(L["card"])
		cv.set_deferred("mouse_filter", Control.MOUSE_FILTER_IGNORE)   # (CardView mengaturnya di _ready) supaya daftar bisa digeser dengan jari
		col.add_child(_cell("oleh %s" % str(L.get("seller", "?")), int(COL_W), Color(1, 1, 1, 0.6), 16, 12))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.add_child(_cell("%d KAGE" % int(L.get("price", 0)), 70, Color("ffe27a"), 32, 15))
		var b := Button.new()
		b.text = "BELI"
		b.custom_minimum_size = Vector2(62, 32)
		b.add_theme_font_size_override("font_size", 15)
		b.disabled = int(Game.coins["kage"]) < int(L.get("price", 0))
		b.pressed.connect(_do_buy.bind(int(L["id"])))
		row.add_child(b)
		col.add_child(row)
		grid.add_child(col)


# ---------------------------------------------------------------- riwayat penjualan

func _fill_hist() -> void:
	for c in hist_rows.get_children():
		c.queue_free()
	if sold.is_empty():
		hist_rows.add_child(_cell("Belum ada kartu yang terjual.", 400, Color(1, 1, 1, 0.5)))
		return
	for h in sold:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		row.add_child(_cell(_when(int(h.get("t", 0))), 92, Color(1, 1, 1, 0.75)))
		row.add_child(_cell(str(h.get("seller", "?")), 104, Color.WHITE))
		row.add_child(_cell(str(h.get("buyer", "?")), 104, Color.WHITE))
		row.add_child(_cell("%d KAGE" % int(h.get("price", 0)), 100, Color("ffe27a")))
		hist_rows.add_child(row)


# ---------------------------------------------------------------- jendela JUAL KARTU

func _open_popup() -> void:
	if popup != null:
		return
	if not Game.server_on():
		message.emit("Pasar kartu hanya tersedia saat online")
		return
	sel = -1
	# jendela menutupi seluruh panel menu (panel: x 320..960, y 60..620; kita di x 336, y 190)
	popup = ColorRect.new()
	(popup as ColorRect).color = Color(0.07, 0.09, 0.18, 0.99)
	popup.position = Vector2(-16, -130)
	popup.size = Vector2(640, 560)
	add_child(popup)
	_label("JUAL KARTU LEGENDA", Vector2(0, 8), 22, Color("ffd166"), 640, popup)
	var x := Button.new()
	x.text = "X"
	x.position = Vector2(580, 8)
	x.size = Vector2(48, 40)
	x.add_theme_font_size_override("font_size", 22)
	x.pressed.connect(_close_popup)
	popup.add_child(x)
	_label("1. Pilih kartu Legenda dari tasmu (yang sedang dipakai ninja tidak tampil)", Vector2(0, 52), 15, Color(1, 1, 1, 0.75), 640, popup)
	var s1 := ScrollContainer.new()
	s1.position = Vector2(16, 80)
	s1.size = Vector2(608, 176)
	s1.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	popup.add_child(s1)
	pop_pick = HBoxContainer.new()
	pop_pick.add_theme_constant_override("separation", 8)
	s1.add_child(pop_pick)
	_label("2. Harga", Vector2(16, 268), 18, Color.WHITE, 90, popup).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pop_spin = SpinBox.new()
	pop_spin.min_value = 1
	pop_spin.max_value = 99999
	pop_spin.step = 1
	pop_spin.value = 1
	pop_spin.position = Vector2(110, 264)
	pop_spin.size = Vector2(170, 44)
	pop_spin.get_line_edit().add_theme_font_size_override("font_size", 22)
	popup.add_child(pop_spin)
	_label("KageCoin (minimal 1)", Vector2(290, 268), 17, Color("ffe27a"), 190, popup).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	pop_btn = Button.new()
	pop_btn.text = "PASANG JUAL"
	pop_btn.position = Vector2(470, 260)
	pop_btn.size = Vector2(154, 52)
	pop_btn.add_theme_font_size_override("font_size", 19)
	pop_btn.pressed.connect(_do_sell)
	popup.add_child(pop_btn)
	pop_count = _label("", Vector2(0, 324), 15, Color(1, 1, 1, 0.75), 640, popup)
	var s2 := ScrollContainer.new()
	s2.position = Vector2(16, 352)
	s2.size = Vector2(608, 200)
	s2.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	popup.add_child(s2)
	pop_mine = HBoxContainer.new()
	pop_mine.add_theme_constant_override("separation", 8)
	s2.add_child(pop_mine)
	_fill_popup()


func _close_popup() -> void:
	if popup != null:
		popup.queue_free()
		popup = null


func _fill_popup() -> void:
	if popup == null:
		return
	for c in pop_pick.get_children():
		c.queue_free()
	for c in pop_mine.get_children():
		c.queue_free()
	var any := false
	for c in Game.cards:
		if int(c["r"]) != 2 or Game.card_owner(int(c["id"])) != "":
			continue
		any = true
		var cv = CardView.new()
		cv.custom_minimum_size = Vector2(112, 156)
		pop_pick.add_child(cv)
		cv.setup(c, int(c["id"]) == sel)
		cv.pressed.connect(_pick.bind(int(c["id"])))
	if not any:
		pop_pick.add_child(_cell("Tidak ada kartu Legenda yang bisa dijual.", 580, Color(1, 1, 1, 0.5), 40, 17))
	if Game.card_by_id(sel).is_empty():
		sel = -1
	pop_count.text = "KARTU YANG KAMU JUAL  (%d / %d)" % [mine.size(), MAX_SELL]
	pop_btn.disabled = sel < 0 or mine.size() >= MAX_SELL
	if mine.is_empty():
		pop_mine.add_child(_cell("Kamu belum menjual kartu.", 580, Color(1, 1, 1, 0.5), 40, 17))
	for L in mine:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(118, 0)
		col.add_theme_constant_override("separation", 2)
		var cv = CardView.new()
		cv.custom_minimum_size = Vector2(112, 148)
		col.add_child(cv)
		cv.setup(L["card"])
		cv.set_deferred("mouse_filter", Control.MOUSE_FILTER_IGNORE)
		col.add_child(_cell("%d KAGE" % int(L.get("price", 0)), 112, Color("ffe27a"), 20, 15))
		var b := Button.new()
		b.text = "TARIK"
		b.custom_minimum_size = Vector2(112, 30)
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(_do_cancel.bind(int(L["id"])))
		col.add_child(b)
		pop_mine.add_child(col)


func _pick(cid: int) -> void:
	sel = -1 if sel == cid else cid
	_fill_popup()


# ---------------------------------------------------------------- aksi ke server

func _act(path: String, extra: Dictionary) -> void:
	if busy:
		return
	busy = true
	message.emit("Menghubungi server...")
	var d: Dictionary = await Game.api().market_action(path, extra)
	busy = false
	if not is_instance_valid(self):
		return
	if bool(d.get("ok", false)):
		message.emit("")
		sel = -1
	else:
		message.emit(_cap(str(d.get("reason", "gagal"))))
	changed.emit()
	refresh()


func _do_sell() -> void:
	if sel >= 0:
		_act("/market_sell", {"card": sel, "price": int(pop_spin.value)})


func _do_buy(id: int) -> void:
	_act("/market_buy", {"id": id})


func _do_cancel(id: int) -> void:
	_act("/market_cancel", {"id": id})
