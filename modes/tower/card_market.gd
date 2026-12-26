extends Control
## Pasar kartu Legenda antar pemain (tab TRADE > KARTU). Harga dalam KageCoin, minimal 1, penjual boleh pasang lebih tinggi.
## Semua transaksi diproses server (/market_list, /market_sell, /market_buy, /market_cancel).

signal message(text: String)
signal changed

const Game = preload("res://scripts/game.gd")

var head: Label
var list_rows: VBoxContainer
var mine_rows: VBoxContainer
var spin: SpinBox
var sell_btn: Button
var sel := -1
var busy := false
var listings: Array = []


func _ready() -> void:
	size = Vector2(608, 372)
	head = _label("PASAR KARTU LEGENDA  (harga dalam KageCoin)", Vector2(0, 0), 17, Color(1, 1, 1, 0.85), 608)
	var sc := ScrollContainer.new()
	sc.position = Vector2(8, 28)
	sc.size = Vector2(592, 150)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	list_rows = VBoxContainer.new()
	list_rows.add_theme_constant_override("separation", 3)
	sc.add_child(list_rows)
	_label("KARTU LEGENDA SAYA  (ketuk untuk memilih, yang sedang dipakai ninja tidak tampil)", Vector2(0, 184), 15, Color(1, 1, 1, 0.7), 608)
	var sc2 := ScrollContainer.new()
	sc2.position = Vector2(8, 208)
	sc2.size = Vector2(592, 100)
	sc2.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc2)
	mine_rows = VBoxContainer.new()
	mine_rows.add_theme_constant_override("separation", 3)
	sc2.add_child(mine_rows)
	_label("Harga:", Vector2(8, 322), 20, Color.WHITE, 80).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	spin = SpinBox.new()
	spin.min_value = 1
	spin.max_value = 99999
	spin.step = 1
	spin.value = 1
	spin.custom_minimum_size = Vector2(170, 44)
	spin.position = Vector2(88, 318)
	spin.size = Vector2(170, 44)
	spin.get_line_edit().add_theme_font_size_override("font_size", 22)
	add_child(spin)
	_label("KageCoin", Vector2(268, 322), 20, Color("ffe27a"), 110).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	sell_btn = Button.new()
	sell_btn.text = "JUAL KARTU"
	sell_btn.position = Vector2(400, 316)
	sell_btn.size = Vector2(200, 48)
	sell_btn.add_theme_font_size_override("font_size", 20)
	sell_btn.pressed.connect(_do_sell)
	add_child(sell_btn)
	_fill_mine()


func _label(t: String, pos: Vector2, fs: int, col: Color, w: float) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.size = Vector2(w, fs + 12)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	add_child(l)
	return l


func _cell(t: String, w: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.custom_minimum_size = Vector2(w, 34)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", col)
	l.clip_text = true
	return l


func _one_line(c: Dictionary) -> String:
	return Game.card_text(c).replace("\n", "  ")


## Muat ulang daftar dari server.
func refresh() -> void:
	_fill_mine()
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
	else:
		message.emit(str(d.get("reason", "gagal")))
	_fill_list()


func _fill_list() -> void:
	for c in list_rows.get_children():
		c.queue_free()
	if listings.is_empty():
		list_rows.add_child(_cell("Belum ada kartu yang dijual.", 592, Color(1, 1, 1, 0.5)))
		return
	for L in listings:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var mine: bool = bool(L.get("mine", false))
		row.add_child(_cell(_one_line(L["card"]), 288, Color("ffd166")))
		row.add_child(_cell("oleh %s" % ("kamu" if mine else str(L.get("seller", "?"))), 130, Color(1, 1, 1, 0.7)))
		row.add_child(_cell("%d KAGE" % int(L.get("price", 0)), 84, Color.WHITE))
		var b := Button.new()
		b.custom_minimum_size = Vector2(80, 34)
		b.add_theme_font_size_override("font_size", 15)
		b.text = "TARIK" if mine else "BELI"
		b.disabled = (not mine) and int(Game.coins["kage"]) < int(L.get("price", 0))
		b.pressed.connect(_do_cancel.bind(int(L["id"])) if mine else _do_buy.bind(int(L["id"])))
		row.add_child(b)
		list_rows.add_child(row)


func _fill_mine() -> void:
	if mine_rows == null:
		return
	for c in mine_rows.get_children():
		c.queue_free()
	var any := false
	for c in Game.cards:
		if int(c["r"]) != 2 or Game.card_owner(int(c["id"])) != "":
			continue
		any = true
		var b := Button.new()
		b.text = _one_line(c)
		b.custom_minimum_size = Vector2(580, 34)
		b.add_theme_font_size_override("font_size", 16)
		b.modulate = Color(1.0, 0.9, 0.45) if int(c["id"]) == sel else Color(0.85, 0.85, 0.85)
		b.pressed.connect(_pick.bind(int(c["id"])))
		mine_rows.add_child(b)
	if not any:
		mine_rows.add_child(_cell("Tidak ada kartu Legenda yang bisa dijual.", 580, Color(1, 1, 1, 0.5)))
	if Game.card_by_id(sel).is_empty():
		sel = -1
	if sell_btn != null:
		sell_btn.disabled = sel < 0 or not Game.server_on()


func _pick(cid: int) -> void:
	sel = -1 if sel == cid else cid
	_fill_mine()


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
		var r: String = str(d.get("reason", "gagal"))
		message.emit(r.substr(0, 1).to_upper() + r.substr(1))
	changed.emit()
	refresh()


func _do_sell() -> void:
	if sel >= 0:
		_act("/market_sell", {"card": sel, "price": int(spin.value)})


func _do_buy(id: int) -> void:
	_act("/market_buy", {"id": id})


func _do_cancel(id: int) -> void:
	_act("/market_cancel", {"id": id})
