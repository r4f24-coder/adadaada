extends Control
## Menu tower (ketuk tower): tab UPGRADE dan tab PENJAGA. Game TIDAK berhenti saat menu terbuka.

signal closed
signal guards_changed
signal ninja_changed

const Game = preload("res://scripts/game.gd")

const ROWS := [
	{"id": "hp", "name": "HP TOWER", "desc": "+250 HP maksimum tiap level"},
	{"id": "regen", "name": "REGENERASI", "desc": "+0,4% HP per detik tiap level"},
	{"id": "armor", "name": "ARMOR", "desc": "-5% damage diterima tiap level"},
]

var tower = null
const AnimIcon = preload("res://scripts/anim_icon.gd")
var pf_nodes: Array = []      # kontrol tab PROFIL (pilih bingkai)
var pf_btns := {}
var hr_nodes: Array = []      # kontrol tab HERO (upgrade karakter)
var hr_name: Label
var hr_star: Label
var hr_star_btn: Button
var hr_lv: Label
var hr_eff: Label
var hr_next: Label
var hr_up1: Button
var hr_up10: Button
var hr_sel := 0
var sh_nodes: Array = []      # kontrol tab SHOP (potion)
var sh_stock := {}
var sh_btns := {}
var mode := "tower"           # isi menu: tower / shop / profile / border / gacha (diatur pemanggil)
const TABS_BY_MODE := {"tower": [0, 1], "shop": [2, 4], "profile": [5], "border": [3], "gacha": [6]}
const TAB_NAMES := {0: "UPGRADE", 1: "PENJAGA", 2: "TRADE", 3: "BINGKAI", 4: "POTION", 5: "NINJA", 6: "GACHA"}
var gc_nodes: Array = []      # kontrol tab GACHA (sementara: segera hadir)
var tab_btn_map := {}
var tab := 0
var box: ColorRect
var tr_nodes: Array = []      # kontrol tab TRADE
var tr_price: Label
var tr_info: Label
var tr_hold: Label
var tr_hold2: Label
var tr_buy: Button
var tr_sell: Button
var http: HTTPRequest
var fetching := false
var fetch_step := 0
var refresh_t := 0.0
var coin_label: Label
var up_nodes: Array = []      # kontrol tab UPGRADE
var gd_nodes: Array = []      # kontrol tab PENJAGA
var level_labels := {}
var buttons := {}
var guard_names: Array = []
var guard_notes: Array = []
var guard_btns: Array = []
var note: Label


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	box = ColorRect.new()
	box.color = Color(0.1, 0.12, 0.22, 0.94)
	box.position = Vector2(320, 60)
	box.size = Vector2(640, 390)
	add_child(box)
	var shown: Array = TABS_BY_MODE.get(mode, [0, 1])
	for k in shown.size():
		_tab_button(str(TAB_NAMES[shown[k]]), Vector2(336.0 + 112.0 * k, 66.0), int(shown[k]))
	coin_label = _label("", Vector2(320, 104), 17, Color("ffd166"), 640)
	var close := Button.new()
	close.text = "X"
	close.position = Vector2(884, 66)
	close.size = Vector2(60, 40)
	close.add_theme_font_size_override("font_size", 24)
	close.pressed.connect(_close)
	add_child(close)
	var y := 128.0
	for r in ROWS:
		_up_row(r, y)
		y += 92.0
	for i in 3:
		_guard_row(i, 128.0 + 92.0 * i)
	_build_trade()
	_build_profile()
	_build_shop()
	_build_hero()
	_build_gacha()
	note = _label("", Vector2(320, 414), 18, Color("ff9f9f"), 640)
	http = HTTPRequest.new()
	http.timeout = 12.0
	add_child(http)
	http.request_completed.connect(_price_done)
	_show_tab(int(shown[0]))


func _close() -> void:
	closed.emit()


func _label(t: String, pos: Vector2, fs: int, col: Color, w: float) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.size = Vector2(w, fs + 14)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	add_child(l)
	return l


func _tab_button(text: String, pos: Vector2, idx: int) -> void:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(106, 40)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(_show_tab.bind(idx))
	add_child(b)
	tab_btn_map[idx] = b


func _show_tab(idx: int) -> void:
	tab = idx
	for n in up_nodes:
		n.visible = idx == 0
	for n in gd_nodes:
		n.visible = idx == 1
	for n in tr_nodes:
		n.visible = idx == 2
	for n in pf_nodes:
		n.visible = idx == 3
	for n in sh_nodes:
		n.visible = idx == 4
	for n in hr_nodes:
		n.visible = idx == 5
	for n in gc_nodes:
		n.visible = idx == 6
	for k in tab_btn_map:
		tab_btn_map[k].disabled = int(k) == idx
	note.text = ""
	box.size.y = 560.0 if idx == 2 else 390.0
	note.position.y = 588.0 if idx == 2 else 414.0
	_refresh()


func _track(n: Control, to_up: bool) -> void:
	if to_up:
		up_nodes.append(n)
	elif to_up == false:
		gd_nodes.append(n)


func _mk_label(t: String, pos: Vector2, fs: int, col: Color, to_up: bool) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	add_child(l)
	_track(l, to_up)
	return l


func _mk_bg(y: float, to_up: bool) -> void:
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, 0.07)
	bg.position = Vector2(336, y)
	bg.size = Vector2(608, 84)
	add_child(bg)
	_track(bg, to_up)


func _mk_btn(text: String, pos: Vector2, sz: Vector2, fs: int, cb: Callable, to_up: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.add_theme_font_size_override("font_size", fs)
	b.pressed.connect(cb)
	add_child(b)
	_track(b, to_up)
	return b


# ---------------------------------------------------------------- tab UPGRADE

func _up_row(r: Dictionary, y: float) -> void:
	_mk_bg(y, true)
	_mk_label(str(r.name), Vector2(352, y + 4), 24, Color.WHITE, true)
	_mk_label(str(r.desc), Vector2(352, y + 36), 17, Color(1, 1, 1, 0.7), true)
	level_labels[r.id] = _mk_label("", Vector2(352, y + 58), 17, Color("7bd88f"), true)
	buttons[r.id] = _mk_btn("", Vector2(744, y + 10), Vector2(190, 64), 20, _buy.bind(str(r.id)), true)


func _buy(id: String) -> void:
	if Game.buy_up(id):
		if tower != null and is_instance_valid(tower):
			tower.apply_upgrades(false)
		note.text = ""
	else:
		note.text = "ShadowCoin tidak cukup"
	_refresh()


# ---------------------------------------------------------------- tab PENJAGA

func _guard_row(i: int, y: float) -> void:
	_mk_bg(y, false)
	_mk_label("PENJAGA %d" % (i + 1), Vector2(352, y + 4), 22, Color.WHITE, false)
	guard_notes.append(_mk_label("", Vector2(352, y + 40), 17, Color("ffd166"), false))
	var pair: Array = []
	pair.append(_mk_btn("<", Vector2(620, y + 14), Vector2(52, 56), 24, _cycle.bind(i, -1), false))
	guard_names.append(_mk_label("", Vector2(676, y + 28), 22, Color("ffe27a"), false))
	pair.append(_mk_btn(">", Vector2(886, y + 14), Vector2(52, 56), 24, _cycle.bind(i, 1), false))
	guard_btns.append(pair)


func _cycle(i: int, dir: int) -> void:
	if not Game.guard_unlocked(i):
		return
	var opts: Array = [""]
	opts.append_array(Game.owned_chars())
	var cur: int = opts.find(str(Game.guards[i]))
	if cur < 0:
		cur = 0
	Game.guards[i] = opts[(cur + dir + opts.size()) % opts.size()]
	Game.save_profile()
	guards_changed.emit()
	_refresh()


func _char_name(id: String) -> String:
	var ci: int = Game.char_index_by_id(id)
	if ci < 0:
		return "(kosong)"
	return str(Game.chars()[ci].name)


# ---------------------------------------------------------------- umum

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
	coin_label.text = "ShadowCoin %s    KageCoin %s" % [_fmt(int(Game.coins["shadow"])), _fmt(int(Game.coins["kage"]))]
	coin_label.visible = tab != 2 and tab != 6
	_refresh_profile()
	_refresh_shop()
	_refresh_hero()
	_refresh_trade()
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
			b.text = "UPGRADE  %s" % _fmt(cost)
			b.disabled = int(Game.coins["shadow"]) < cost
	for i in 3:
		var unlocked: bool = Game.guard_unlocked(i)
		guard_names[i].text = _char_name(str(Game.guards[i])) if unlocked else "TERKUNCI"
		guard_notes[i].text = "Terbuka" if unlocked else "Buka di LV %d" % int(Game.GUARD_UNLOCK[i])
		guard_notes[i].add_theme_color_override("font_color", Color("7bd88f") if unlocked else Color("ff9f9f"))
		for b in guard_btns[i]:
			b.disabled = not unlocked
	if tab == 1 and not Game.gacha_on:
		note.text = "Sementara semua karakter dianggap dimiliki, sampai fitur gacha aktif."


# ---------------------------------------------------------------- tab TRADE (harga real-time: Kage = BTC, Jounin = ETH)

const PRICE_URLS := {
	"kage": [
		"https://api.coingecko.com/api/v3/simple/price?ids=bitcoin&vs_currencies=idr",
		"https://indodax.com/api/ticker/btcidr",
	],
	"jounin": [
		"https://api.coingecko.com/api/v3/simple/price?ids=ethereum&vs_currencies=idr",
		"https://indodax.com/api/ticker/ethidr",
	],
}
const PRICE_KEYS := {"kage": "bitcoin", "jounin": "ethereum"}
var tr_coin := "kage"          # koin yang sedang dipilih di tab TRADE
var fetch_kind := "kage"       # koin yang harganya sedang diambil
var tr_sel: Dictionary = {}    # tombol pilih koin
var tr_big: Dictionary = {}    # ikon besar per koin
var tr_small: Dictionary = {}  # ikon kecil jumlah koin per koin
var tr_chart: Control          # grafik harga
var tr_rows: VBoxContainer     # isi tabel riwayat trade
var mk_points := {"kage": [], "jounin": []}   # titik grafik dari server per koin
var mk_trades: Array = []      # riwayat trade semua pemain dari server
var trading := false
var cards_mode := false        # tab TRADE sedang menampilkan pasar kartu
var tr_coin_nodes: Array = []  # kontrol khusus tampilan koin (disembunyikan di mode kartu)
var cm = null                 # pasar kartu (card_market.gd)
var cm_t := 0.0
var diag := ""               # alasan server gagal mengambil harga (bila ada)


func _tr_label(t: String, pos: Vector2, fs: int, col: Color, w: float) -> Label:
	var l := _label(t, pos, fs, col, w)
	tr_nodes.append(l)
	return l


## Ikon koin; mengembalikan node-nya (kage beranimasi, lainnya gambar biasa). Null bila gambar tidak ada.
func _tr_icon(kind: String, pos: Vector2, sz: Vector2) -> Control:
	if kind == "kage":
		# ikon kilau beranimasi: bingkai berisi aura, jadi digambar lebih besar dari koinnya
		var a = AnimIcon.new()
		if a.setup("res://modes/tower/images/kagecoin_anim.png", 8.0 / 9.0):
			a.position = pos - sz * 0.3
			a.size = sz * 1.6
			add_child(a)
			tr_nodes.append(a)
			return a
		a.free()
	var path := "res://modes/tower/images/%scoin.png" % kind
	if not ResourceLoader.exists(path):
		return null
	var t := TextureRect.new()
	t.texture = load(path)
	t.position = pos
	t.size = sz
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)
	tr_nodes.append(t)
	return t


func _tr_button(text: String, pos: Vector2, sz: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(cb)
	add_child(b)
	tr_nodes.append(b)
	return b


func _build_trade() -> void:
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, 0.07)
	bg.position = Vector2(336, 130)
	bg.size = Vector2(608, 270)
	add_child(bg)
	tr_nodes.append(bg)
	# pilih: KAGECOIN / JOUNINCOIN (dengan ikon) / KARTU (pasar kartu Legenda)
	for i in 3:
		var kind: String = ["kage", "jounin", "cards"][i]
		var x: float = 346.0 + 200.0 * i
		var label: String = "KARTU" if kind == "cards" else "%sCOIN" % str(Game.COIN_TITLE[kind])
		var cb: Callable = _tr_pick_cards if kind == "cards" else _tr_pick.bind(kind)
		var b := _tr_button(label, Vector2(x, 136), Vector2(194, 44), cb)
		b.add_theme_font_size_override("font_size", 17)
		tr_sel[kind] = b
		if kind != "cards":
			var small := _tr_icon(kind, Vector2(x + 8.0, 142.0), Vector2(28, 32))
			if small != null:
				small.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var coin_start := tr_nodes.size()
	for kind in ["kage", "jounin"]:
		tr_big[kind] = _tr_icon(kind, Vector2(372, 196), Vector2(52, 52))
	_tr_label("=", Vector2(432, 200), 34, Color(1, 1, 1, 0.8), 40)
	_tr_icon("shadow", Vector2(478, 196), Vector2(48, 48))
	tr_price = _tr_label("...", Vector2(540, 200), 30, Color("ffe27a"), 210)
	tr_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tr_info = _tr_label("", Vector2(336, 250), 16, Color(1, 1, 1, 0.65), 608)
	_tr_icon("shadow", Vector2(372, 280), Vector2(32, 32))
	tr_hold = _tr_label("", Vector2(412, 282), 22, Color("ffe27a"), 260)
	tr_hold.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for kind in ["kage", "jounin"]:
		tr_small[kind] = _tr_icon(kind, Vector2(690, 278), Vector2(32, 38))
	tr_hold2 = _tr_label("", Vector2(730, 282), 22, Color("ffe27a"), 200)
	tr_hold2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tr_buy = _tr_button("BELI 1 KAGE", Vector2(356, 324), Vector2(190, 60), _tr_buy)
	tr_sell = _tr_button("JUAL 1 KAGE", Vector2(560, 324), Vector2(190, 60), _tr_sell)
	_tr_button("REFRESH", Vector2(764, 324), Vector2(160, 60), _fetch_price)
	# grafik harga (kotak hijau di kanan harga)
	tr_chart = load("res://modes/tower/price_chart.gd").new()
	tr_chart.position = Vector2(756, 186)
	tr_chart.size = Vector2(182, 84)
	add_child(tr_chart)
	tr_nodes.append(tr_chart)
	# tabel riwayat trade semua pemain (bisa digulir)
	_tr_label("RIWAYAT TRADE SEMUA PEMAIN", Vector2(336, 406), 17, Color(1, 1, 1, 0.85), 608)
	var head := HBoxContainer.new()
	head.position = Vector2(344, 432)
	head.add_theme_constant_override("separation", 0)
	add_child(head)
	tr_nodes.append(head)
	for c in [["WAKTU", 120], ["PEMAIN", 190], ["KOIN", 90], ["AKSI", 80], ["HARGA", 120]]:
		head.add_child(_row_label(str(c[0]), int(c[1]), Color(1, 1, 1, 0.5)))
	var sc := ScrollContainer.new()
	sc.position = Vector2(344, 456)
	sc.size = Vector2(592, 104)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	tr_nodes.append(sc)
	tr_rows = VBoxContainer.new()
	tr_rows.add_theme_constant_override("separation", 2)
	sc.add_child(tr_rows)
	_fill_history()
	tr_coin_nodes = tr_nodes.slice(coin_start)
	# pasar kartu Legenda (dimuat dengan load() agar galat skrip ini tidak merusak tab koin)
	var cm_script = load("res://modes/tower/card_market.gd")
	if cm_script != null:
		cm = cm_script.new()
		cm.position = Vector2(336, 190)
		cm.visible = false
		add_child(cm)
		cm.message.connect(_cm_msg)
		cm.changed.connect(_refresh)


func _row_label(t: String, w: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.custom_minimum_size = Vector2(w, 22)
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", col)
	l.clip_text = true
	return l


func _when(t: int) -> String:
	var off: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(t + off)
	return "%02d/%02d %02d:%02d" % [int(d["day"]), int(d["month"]), int(d["hour"]), int(d["minute"])]


func _fill_history() -> void:
	for c in tr_rows.get_children():
		c.queue_free()
	if mk_trades.is_empty():
		var e := _row_label("Belum ada trade." if Game.server_on() else "Riwayat hanya tersedia saat online.", 592, Color(1, 1, 1, 0.5))
		tr_rows.add_child(e)
		return
	for t in mk_trades:
		var buy: bool = str(t.get("side", "")) == "buy"
		var kind: String = str(t.get("coin", ""))
		var col: Color = Color("7bd88f") if buy else Color("ff9f9f")
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		row.add_child(_row_label(_when(int(t.get("t", 0))), 120, Color(1, 1, 1, 0.75)))
		row.add_child(_row_label(str(t.get("nick", "?")), 190, Color.WHITE))
		row.add_child(_row_label(str(Game.COIN_TITLE.get(kind, kind)), 90, Color("ffe27a")))
		row.add_child(_row_label("BELI" if buy else "JUAL", 80, col))
		row.add_child(_row_label(_fmt(int(t.get("price", 0))), 120, Color(1, 1, 1, 0.85)))
		tr_rows.add_child(row)


func _cm_msg(t: String) -> void:
	note.text = t


func _tr_pick_cards() -> void:
	cards_mode = true
	note.text = ""
	cm_t = 0.0
	if cm != null:
		cm.refresh()
	_refresh()


func _tr_pick(kind: String) -> void:
	cards_mode = false
	tr_coin = kind
	note.text = ""
	if not Game.price_fresh(kind) and not fetching:
		_fetch_price()
	_refresh()


func _tr_buy() -> void:
	_tr_do("buy")


func _tr_sell() -> void:
	_tr_do("sell")


func _tr_do(side: String) -> void:
	if side == "sell" and tr_coin == "jounin":
		note.text = "JouninCoin tidak bisa dijual"
		return
	if not Game.server_on():
		note.text = Game.buy_coin(tr_coin) if side == "buy" else Game.sell_coin(tr_coin)
		_refresh()
		return
	if trading:
		return
	trading = true
	note.text = "Menghubungi server..."
	var d: Dictionary = await Game.api().trade(tr_coin, side, float(Game.prices[tr_coin]["price"]))
	trading = false
	if bool(d.get("ok", false)):
		note.text = ""
		_fetch_price()
	else:
		var r: String = str(d.get("reason", "gagal"))
		note.text = r.substr(0, 1).to_upper() + r.substr(1)
	_refresh()


func _fetch_price() -> void:
	if fetching:
		return
	fetching = true
	fetch_kind = tr_coin
	fetch_step = 0
	if Game.server_on():
		_fetch_server()
		return
	_request_price()


## Harga + grafik + riwayat dari server. Bila server tidak punya harga, pakai harga internet klien (cadangan).
func _fetch_server() -> void:
	tr_info.text = "Mengambil harga..."
	var kind := fetch_kind
	var d: Dictionary = await Game.api().market(kind, float(Game.prices[kind]["price"]))
	if not is_instance_valid(self):
		return
	if not bool(d.get("ok", false)):
		fetching = false
		tr_info.text = "Server: %s. Tekan REFRESH." % str(d.get("reason", "gagal"))
		_refresh()
		return
	mk_points[kind] = Array(d.get("points", []))
	mk_trades = Array(d.get("trades", []))
	_fill_history()
	diag = str(d.get("diag", ""))
	if float(d.get("price", 0.0)) > 0.0:
		fetching = false
		Game.set_price(kind, float(d["price"]), "Server" if str(d.get("src", "")) == "server" else "Klien")
		_refresh()
		return
	fetch_step = 0
	_request_price()


func _request_price() -> void:
	tr_info.text = "Mengambil harga..."
	var urls: Array = PRICE_URLS[fetch_kind]
	if http.request(str(urls[fetch_step])) != OK:
		_price_fail()


func _price_fail() -> void:
	fetch_step += 1
	if fetch_step < PRICE_URLS[fetch_kind].size():
		_request_price()
		return
	fetching = false
	tr_info.text = "Gagal mengambil harga. Cek koneksi internet, lalu REFRESH."
	_refresh()


func _price_done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_price_fail()
		return
	var d = JSON.parse_string(body.get_string_from_utf8())
	var price := 0.0
	var src := ""
	var key: String = str(PRICE_KEYS[fetch_kind])
	if typeof(d) == TYPE_DICTIONARY:
		if d.has(key) and typeof(d[key]) == TYPE_DICTIONARY:
			price = float(d[key].get("idr", 0.0))
			src = "CoinGecko"
		elif d.has("ticker") and typeof(d["ticker"]) == TYPE_DICTIONARY:
			price = float(str(d["ticker"].get("last", "0")))
			src = "Indodax"
	if price <= 0.0:
		_price_fail()
		return
	fetching = false
	Game.set_price(fetch_kind, price, src)
	_refresh()


func _process(delta: float) -> void:
	if tab != 2:
		return
	if cards_mode:
		cm_t += delta
		if cm_t >= 15.0 and cm != null:
			cm_t = 0.0
			cm.refresh()
		_refresh_trade()
		return
	refresh_t += delta
	if refresh_t >= 30.0:
		refresh_t = 0.0
		_fetch_price()
	elif int(Game.prices[tr_coin]["time"]) == 0 and not fetching:
		_fetch_price()
	_refresh_trade()


func _refresh_trade() -> void:
	var title: String = str(Game.COIN_TITLE[tr_coin])
	for kind in tr_sel:
		var on: bool = (kind == "cards") if cards_mode else (kind == tr_coin)
		tr_sel[kind].modulate = Color(1.0, 0.9, 0.45) if on else Color(0.7, 0.7, 0.7)
	if cm != null:
		cm.visible = tab == 2 and cards_mode
	if tab == 2:
		for n in tr_coin_nodes:
			n.visible = not cards_mode
		for kind in tr_big:
			if tr_big[kind] != null:
				tr_big[kind].visible = kind == tr_coin and not cards_mode
			if tr_small[kind] != null:
				tr_small[kind].visible = kind == tr_coin and not cards_mode
	# grafik server; bila server belum punya cukup titik, pakai titik harga sesi ini dari internet HP
	var srv: Array = mk_points[tr_coin]
	tr_chart.set_points(srv if Game.server_on() and srv.size() >= 2 else Game.price_hist[tr_coin])
	tr_buy.text = "BELI 1 %s" % title
	tr_sell.text = "JUAL 1 %s" % title
	tr_sell.visible = tab == 2 and tr_coin != "jounin" and not cards_mode   # JouninCoin hanya bisa dibeli
	var pd: Dictionary = Game.prices[tr_coin]
	var price: int = Game.coin_price(tr_coin)
	if price > 0:
		tr_price.text = _fmt(price)
		var age: int = int(Time.get_unix_time_from_system()) - int(pd["time"])
		var arrow := ""
		if float(pd["prev"]) > 0.0 and float(pd["price"]) > float(pd["prev"]):
			arrow = "  \u25B2"
		elif float(pd["prev"]) > 0.0 and float(pd["price"]) < float(pd["prev"]):
			arrow = "  \u25BC"
		if not fetching:
			tr_info.text = "diperbarui %d detik lalu%s" % [age, arrow]
			if Game.server_on() and str(pd["src"]) != "Server" and diag != "":
				tr_info.text += "  (server gagal ambil harga: %s)" % diag
	elif not fetching:
		tr_price.text = "-"
		tr_info.text = ""
	tr_hold.text = _fmt(int(Game.coins["shadow"]))
	tr_hold2.text = _fmt(int(Game.coins[tr_coin]))
	tr_buy.disabled = not Game.price_fresh(tr_coin) or int(Game.coins["shadow"]) < price
	tr_sell.disabled = not Game.price_fresh(tr_coin) or int(Game.coins[tr_coin]) < 1


# ---------------------------------------------------------------- tab PROFIL (pilih bingkai)

const BORDER_OPTS := [
	["green", "HIJAU", "res://modes/tower/images/avatar_ring2_anim.png"],
	["pink", "PINK", "res://modes/tower/images/avatar_ring_anim.png"],
	["none", "POLOS", ""],
]


func _build_profile() -> void:
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, 0.07)
	bg.position = Vector2(336, 130)
	bg.size = Vector2(608, 270)
	add_child(bg)
	pf_nodes.append(bg)
	var t := _label("PILIH BINGKAI PROFIL", Vector2(336, 138), 20, Color(1, 1, 1, 0.85), 608)
	pf_nodes.append(t)
	for i in BORDER_OPTS.size():
		var o: Array = BORDER_OPTS[i]
		var x: float = 356.0 + 200.0 * i
		if str(o[2]) != "":
			var a = AnimIcon.new()
			if a.setup(str(o[2]), 1.0):
				a.position = Vector2(x + 20.0, 172.0)
				a.size = Vector2(120, 120)
				add_child(a)
				pf_nodes.append(a)
			else:
				a.free()
		else:
			var l := _label("tanpa\nanimasi", Vector2(x, 206), 18, Color(1, 1, 1, 0.5), 160)
			pf_nodes.append(l)
		var b := Button.new()
		b.position = Vector2(x, 308)
		b.size = Vector2(160, 56)
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(_pick_border.bind(str(o[0])))
		add_child(b)
		pf_nodes.append(b)
		pf_btns[str(o[0])] = b


func _pick_border(id: String) -> void:
	Game.border = id
	Game.save_profile()
	_refresh()


func _refresh_profile() -> void:
	for o in BORDER_OPTS:
		var id: String = str(o[0])
		if pf_btns.has(id):
			var b: Button = pf_btns[id]
			var on: bool = Game.border == id
			b.text = ("DIPAKAI  " if on else "PAKAI  ") + str(o[1])
			b.disabled = on


# ---------------------------------------------------------------- tab SHOP (potion)

const SHOP_ITEMS := [
	["hp", "POTION HP", "Pulihkan 40% HP. Otomatis dipakai saat HP < 40%.", "res://modes/tower/images/potion_hp.png"],
	["chakra", "POTION CHAKRA", "Pulihkan 50% chakra. Otomatis dipakai saat chakra < 20%.", "res://modes/tower/images/potion_chakra.png"],
]


func _build_shop() -> void:
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, 0.07)
	bg.position = Vector2(336, 130)
	bg.size = Vector2(608, 270)
	add_child(bg)
	sh_nodes.append(bg)
	for i in SHOP_ITEMS.size():
		var it: Array = SHOP_ITEMS[i]
		var y: float = 142.0 + 122.0 * i
		var icon := TextureRect.new()
		if ResourceLoader.exists(str(it[3])):
			icon.texture = load(str(it[3]))
		icon.position = Vector2(350, y)
		icon.size = Vector2(96, 96)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon)
		sh_nodes.append(icon)
		var nm := _label(str(it[1]), Vector2(456, y + 2), 24, Color("ffe27a"), 300)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sh_nodes.append(nm)
		var ds := _label(str(it[2]), Vector2(456, y + 36), 14, Color(1, 1, 1, 0.7), 330)
		ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.size = Vector2(330, 44)
		sh_nodes.append(ds)
		var st := _label("", Vector2(456, y + 72), 18, Color("7bd88f"), 300)
		st.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		sh_nodes.append(st)
		sh_stock[str(it[0])] = st
		var b := Button.new()
		b.text = "BELI  %d" % Game.POTION_PRICE
		b.position = Vector2(790, y + 20)
		b.size = Vector2(140, 56)
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(_buy_potion.bind(str(it[0])))
		add_child(b)
		sh_nodes.append(b)
		sh_btns[str(it[0])] = b


func _buy_potion(kind: String) -> void:
	if not Game.buy_potion(kind):
		note.text = "ShadowCoin tidak cukup"
	else:
		note.text = ""
	_refresh()


func _refresh_shop() -> void:
	for k in sh_stock:
		sh_stock[k].text = "Stok: %d" % int(Game.potions[k])
		sh_btns[k].disabled = int(Game.coins["shadow"]) < Game.POTION_PRICE


# ---------------------------------------------------------------- tab HERO (upgrade karakter + bintang)



func _hr_add(n: Control) -> void:
	hr_nodes.append(n)


func _build_hero() -> void:
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, 0.07)
	bg.position = Vector2(336, 130)
	bg.size = Vector2(608, 270)
	add_child(bg)
	_hr_add(bg)
	var prev := _hr_btn("<", Vector2(346, 136), Vector2(52, 40), _hero_cycle.bind(-1))
	prev.add_theme_font_size_override("font_size", 22)
	hr_name = _label("", Vector2(404, 140), 24, Color("ffe27a"), 400)
	_hr_add(hr_name)
	var nxt := _hr_btn(">", Vector2(882, 136), Vector2(52, 40), _hero_cycle.bind(1))
	nxt.add_theme_font_size_override("font_size", 22)
	hr_star = _label("", Vector2(346, 184), 17, Color("ff9ee8"), 380)
	hr_star.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hr_add(hr_star)
	hr_star_btn = _hr_btn("NAIK BINTANG", Vector2(730, 180), Vector2(204, 36), _hero_star)
	hr_star_btn.add_theme_font_size_override("font_size", 16)
	var card := ColorRect.new()
	card.color = Color(1, 1, 1, 0.06)
	card.position = Vector2(346, 224)
	card.size = Vector2(588, 168)
	add_child(card)
	_hr_add(card)
	hr_lv = _label("", Vector2(356, 228), 28, Color.WHITE, 568)
	hr_lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hr_add(hr_lv)
	hr_eff = _label("", Vector2(356, 266), 18, Color("ffd166"), 568)
	hr_eff.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hr_add(hr_eff)
	hr_next = _label("", Vector2(356, 292), 15, Color(1, 1, 1, 0.65), 568)
	hr_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_hr_add(hr_next)
	hr_up1 = _hr_btn("", Vector2(360, 332), Vector2(270, 50), _hero_up.bind(1))
	hr_up1.add_theme_font_size_override("font_size", 18)
	hr_up10 = _hr_btn("", Vector2(648, 332), Vector2(270, 50), _hero_up.bind(10))
	hr_up10.add_theme_font_size_override("font_size", 18)


func _hr_btn(text: String, pos: Vector2, sz: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.pressed.connect(cb)
	add_child(b)
	_hr_add(b)
	return b


func _hero_id() -> String:
	var ids: Array = Game.owned_chars()
	if ids.is_empty():
		return ""
	hr_sel = clampi(hr_sel, 0, ids.size() - 1)
	return str(ids[hr_sel])


func _hero_cycle(dir: int) -> void:
	var n: int = Game.owned_chars().size()
	if n > 0:
		hr_sel = (hr_sel + dir + n) % n
	_refresh()


func _hero_up(n: int) -> void:
	var got: int = Game.buy_ninja(_hero_id(), n)
	if got == 0:
		note.text = "ShadowCoin tidak cukup"
	else:
		note.text = ""
		ninja_changed.emit()
	_refresh()


func _hero_star() -> void:
	if not Game.buy_star(_hero_id()):
		note.text = "Fragmen belum cukup (didapat dari gacha)"
	else:
		note.text = ""
	_refresh()


func _refresh_hero() -> void:
	var id: String = _hero_id()
	hr_name.text = _char_name(id).to_upper() if id != "" else "(belum ada karakter)"
	if id == "":
		return
	var st: int = Game.star_of(id)
	var cost: int = Game.star_cost(id)
	if cost < 0:
		hr_star.text = "BINTANG %d/%d  (MAKS, AURA MENYALA)" % [st, Game.STAR_MAX]
		hr_star_btn.text = "BINTANG MAKS"
		hr_star_btn.disabled = true
	else:
		hr_star.text = "BINTANG %d/%d   FRAGMEN %d/%d" % [st, Game.STAR_MAX, Game.fragments_of(id), cost]
		hr_star_btn.text = "NAIK BINTANG"
		hr_star_btn.disabled = Game.fragments_of(id) < cost
	var lv: int = Game.ninja_level(id)
	hr_lv.text = "LEVEL NINJA  %d / %d" % [lv, Game.NINJA_MAX]
	hr_eff.text = "HP +%d%%    ATK +%d%%    CHAKRA +%d%%" % [int(round(float(Game.NINJA_STEP["hp"]) * 100.0 * (lv - 1))), int(round(float(Game.NINJA_STEP["atk"]) * 100.0 * (lv - 1))), int(round(float(Game.NINJA_STEP["ch"]) * 100.0 * (lv - 1)))]
	hr_next.text = "Level akun (dari XP) terpisah dari level ninja. Tiap level ninja: HP +5%, ATK +4%, chakra +0,4%."
	var c1: int = Game.ninja_cost(id)
	if c1 < 0:
		hr_up1.text = "LEVEL MAKS"
		hr_up1.disabled = true
		hr_up10.text = "LEVEL MAKS"
		hr_up10.disabled = true
	else:
		hr_up1.text = "NAIK 1 LEVEL  %s" % _fmt(c1)
		hr_up1.disabled = int(Game.coins["shadow"]) < c1
		var n10: int = mini(10, Game.NINJA_MAX - lv)
		var c10: int = Game.ninja_cost_n(id, n10)
		hr_up10.text = "NAIK %d LEVEL  %s" % [n10, _fmt(c10)]
		hr_up10.disabled = int(Game.coins["shadow"]) < c10


# ---------------------------------------------------------------- tab GACHA (sementara)

func _build_gacha() -> void:
	var bg := ColorRect.new()
	bg.color = Color(1, 1, 1, 0.07)
	bg.position = Vector2(336, 130)
	bg.size = Vector2(608, 270)
	add_child(bg)
	gc_nodes.append(bg)
	var t := _label("GACHA SEGERA HADIR", Vector2(336, 220), 34, Color("ffe27a"), 608)
	gc_nodes.append(t)
	var d := _label("Karakter dan fragmen bintang akan didapat dari sini.", Vector2(336, 270), 18, Color(1, 1, 1, 0.7), 608)
	gc_nodes.append(d)
