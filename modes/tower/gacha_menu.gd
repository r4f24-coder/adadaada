extends Control
## Layar GACHA: daftar banner di kiri, banner besar beranimasi (GIF jadi lembar frame) di tengah,
## tombol tarik x1 / x10 di kanan bawah. Game TIDAK berhenti saat menu terbuka.

signal closed
signal guards_changed

const Game = preload("res://scripts/game.gd")
const DIR := "res://modes/tower/images/gacha/"
const BANNER_RECT := Rect2(250, 62, 990, 500)
const FRAME_W := 800.0
const FRAME_H := 404.0
const COLS := 6
const ROWS := 5
const FRAMES := 30
const FRAME_MS := 75
const SLIDE_HOLD := 4.0      # detik tiap gambar di banner standar sebelum bergeser
const SLIDE_TIME := 0.6

var tower = null
var sel := 0
var t := 0.0
var view: Control
var rect_a: TextureRect
var rect_b: TextureRect
var atl_a := AtlasTexture.new()
var atl_b := AtlasTexture.new()
var sheets := {}                 # id gambar -> Texture2D
var cur_art: Array = []
var title_l: Label
var desc_l: Label
var pity_l: Label
var rot_l: Label               # hitung mundur pergantian banner limited
var banners: Array = []        # banner yang tampil (lihat Game.active_banners)
var shown_limited := ""
var thumb_frames: Array = []
var buy1: Button
var buy10: Button
var cur_cost1: Label
var cur_cost10: Label
var wallet_j: Label
var wallet_s: Label
var cost_icon1: TextureRect
var cost_icon10: TextureRect
var note: Label
var result_layer: Control = null
var anim_node = null
var res_skins: Array = []        # [{"skin", "holder", "fit"}] kartu hasil yang menampilkan idle
const SkinScript = preload("res://scripts/skin_sprite.gd")
const GachaAnim = preload("res://modes/tower/gacha_anim.gd")


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.1, 1.0)
	bg.size = Vector2(1280, 720)
	add_child(bg)

	_label("GACHA", Vector2(30, 16), 34, Color("ffd166"), 300, HORIZONTAL_ALIGNMENT_LEFT)
	_icon("jounin", Vector2(640, 16), 36)
	wallet_j = _label("", Vector2(682, 20), 22, Color("ffe27a"), 190, HORIZONTAL_ALIGNMENT_LEFT)
	_icon("shadow", Vector2(880, 16), 36)
	wallet_s = _label("", Vector2(922, 20), 22, Color("ffe27a"), 250, HORIZONTAL_ALIGNMENT_LEFT)
	var close := Button.new()
	close.text = "X"
	close.position = Vector2(1190, 14)
	close.size = Vector2(60, 44)
	close.add_theme_font_size_override("font_size", 24)
	close.pressed.connect(_close)
	add_child(close)

	# daftar banner (kiri)
	banners = Game.active_banners()
	shown_limited = Game.active_limited()
	for i in banners.size():
		var b: Dictionary = banners[i]
		var y: float = 80.0 + 130.0 * i
		var th := TextureRect.new()
		var art: Array = b["art"]
		var p: String = DIR + "thumb_%s.jpg" % str(art[0])
		if ResourceLoader.exists(p):
			th.texture = load(p)
		th.position = Vector2(28, y)
		th.size = Vector2(200, 101)
		th.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		th.stretch_mode = TextureRect.STRETCH_SCALE
		th.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(th)
		var tag := Label.new()
		tag.text = str(b["tag"])
		tag.position = Vector2(32, y + 2)
		tag.add_theme_font_size_override("font_size", 13)
		tag.add_theme_color_override("font_color", Color.BLACK)
		var tagbg := ColorRect.new()
		tagbg.color = Color("ffd166") if str(b["tag"]) == "LIMITED" else Color("9ad0ff")
		tagbg.position = Vector2(28, y)
		tagbg.size = Vector2(72, 20)
		add_child(tagbg)
		add_child(tag)
		var fr := ReferenceRect.new()
		fr.position = Vector2(26, y - 2)
		fr.size = Vector2(204, 105)
		fr.border_color = Color.WHITE
		fr.border_width = 3.0
		fr.editor_only = false
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(fr)
		thumb_frames.append(fr)
		var btn := Button.new()
		btn.flat = true
		btn.position = Vector2(28, y)
		btn.size = Vector2(200, 101)
		btn.pressed.connect(_select.bind(i))
		add_child(btn)

	rot_l = _label("", Vector2(28, 345), 17, Color("ffe27a"), 200, HORIZONTAL_ALIGNMENT_CENTER)
	rot_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rot_l.size = Vector2(200, 110)
	_update_rotation()

	# banner besar
	view = Control.new()
	view.position = BANNER_RECT.position
	view.size = BANNER_RECT.size
	view.clip_contents = true
	add_child(view)
	rect_a = _art_rect(atl_a)
	rect_b = _art_rect(atl_b)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.38)
	shade.position = BANNER_RECT.position
	shade.size = Vector2(380, 500)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	title_l = _label("", Vector2(268, 80), 38, Color.WHITE, 420, HORIZONTAL_ALIGNMENT_LEFT)
	desc_l = _label("", Vector2(268, 150), 18, Color(1, 1, 1, 0.9), 340, HORIZONTAL_ALIGNMENT_LEFT)
	desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_l.size = Vector2(340, 240)
	var frame := ReferenceRect.new()
	frame.position = BANNER_RECT.position
	frame.size = BANNER_RECT.size
	frame.border_color = Color(1, 1, 1, 0.5)
	frame.border_width = 3.0
	frame.editor_only = false
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)

	# tombol tarik (kanan bawah)
	pity_l = _label("", Vector2(250, 572), 18, Color("7bd88f"), 400, HORIZONTAL_ALIGNMENT_LEFT)
	note = _label("", Vector2(250, 668), 17, Color("ff9f9f"), 400, HORIZONTAL_ALIGNMENT_LEFT)
	buy1 = _pull_button("TARIK x1", Vector2(660, 572), 1)
	buy10 = _pull_button("TARIK x10", Vector2(955, 572), 10)
	_select(0)


func _close() -> void:
	closed.emit()


func _label(txt: String, pos: Vector2, fs: int, col: Color, w: float, align: int) -> Label:
	var l := Label.new()
	l.text = txt
	l.position = pos
	l.size = Vector2(w, fs + 14)
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _cost_label(pos: Vector2) -> Label:
	return _label("", pos, 18, Color("ffe27a"), 200, HORIZONTAL_ALIGNMENT_LEFT)


func _coin_tex(kind: String) -> Texture2D:
	var p: String = "res://modes/tower/images/%scoin.png" % kind
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _icon(kind: String, pos: Vector2, s: float) -> TextureRect:
	var r := TextureRect.new()
	r.texture = _coin_tex(kind)
	r.position = pos
	r.size = Vector2(s, s)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r


func _art_rect(atl: AtlasTexture) -> TextureRect:
	var r := TextureRect.new()
	r.size = BANNER_RECT.size
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture = atl
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(r)
	return r


func _pull_button(text: String, pos: Vector2, n: int) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = Vector2(280, 88)
	b.pressed.connect(_pull.bind(n))
	add_child(b)
	# judul, ikon koin, dan harga berada di dalam tombol
	var title := Label.new()
	title.text = text
	title.position = Vector2(0, 8)
	title.size = Vector2(280, 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(title)
	var ic := TextureRect.new()
	ic.position = Vector2(78, 48)
	ic.size = Vector2(30, 30)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ic)
	var cl := Label.new()
	cl.position = Vector2(114, 48)
	cl.size = Vector2(150, 32)
	cl.add_theme_font_size_override("font_size", 20)
	cl.add_theme_color_override("font_color", Color("ffe27a"))
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(cl)
	if n == 1:
		cost_icon1 = ic
		cur_cost1 = cl
	else:
		cost_icon10 = ic
		cur_cost10 = cl
	return b


func _sheet(id: String) -> Texture2D:
	if not sheets.has(id):
		var p: String = DIR + "banner_%s.jpg" % id
		sheets[id] = load(p) if ResourceLoader.exists(p) else null
	return sheets[id]


func _select(i: int) -> void:
	sel = i
	t = 0.0
	var b: Dictionary = banners[sel]
	cur_art = b["art"]
	atl_a.atlas = _sheet(str(cur_art[0]))
	atl_b.atlas = _sheet(str(cur_art[cur_art.size() - 1]))
	for k in thumb_frames.size():
		thumb_frames[k].visible = k == sel
	title_l.text = str(b["name"])
	var names: Array = []
	for cid in b["chars"]:
		var ci: int = Game.char_index_by_id(str(cid))
		names.append(str(Game.chars()[ci].name) if ci >= 0 else str(cid))
	var rl: Array = []
	for rid in b["rates"]:
		var rci: int = Game.char_index_by_id(str(rid))
		var rname: String = str(Game.chars()[rci].name).to_upper() if rci >= 0 else str(rid).to_upper()
		var rpct: float = snappedf(float(b["rates"][rid]) * 100.0, 0.1)
		rl.append(rname + " " + String.num(rpct, 1).trim_suffix(".0") + "%")
	var fr: String = "%d fragmen" % int(b["frag_min"]) if int(b["frag_min"]) == int(b["frag_max"]) else "%d-%d fragmen" % [int(b["frag_min"]), int(b["frag_max"])]
	desc_l.text = "Karakter: %s\n\nPeluang tiap tarikan:\n%s\nJaminan karakter dalam %d tarikan.\nTanpa karakter, pasti dapat %s.\nKarakter ganda otomatis jadi %d fragmen." % [", ".join(PackedStringArray(names)), "   ".join(PackedStringArray(rl)), int(b["pity"]), fr, int(b["dupe"])]
	_refresh()


func _coin_name(kind: String) -> String:
	return "JouninCoin" if kind == "jounin" else "ShadowCoin"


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
	var b: Dictionary = banners[sel]
	var kind: String = str(b["coin"])
	wallet_j.text = _fmt(int(Game.coins["jounin"]))
	wallet_s.text = _fmt(int(Game.coins["shadow"]))
	var c1: int = int(b["cost"])
	cur_cost1.text = _fmt(c1)
	cur_cost10.text = _fmt(c1 * 10)
	cost_icon1.texture = _coin_tex(kind)
	cost_icon10.texture = _coin_tex(kind)
	buy1.disabled = int(Game.coins[kind]) < c1
	buy10.disabled = int(Game.coins[kind]) < c1 * 10
	pity_l.text = "Jaminan karakter: %d / %d" % [Game.pity_of(str(b["id"])), int(b["pity"])]


var pulling := false


func _pull(n: int) -> void:
	if result_layer != null or anim_node != null:
		return
	var res: Array = []
	if Game.server_on():
		if pulling:
			return
		pulling = true
		note.text = "Menghubungi server..."
		var d: Dictionary = await Game.api().gacha(str(banners[sel]["id"]), n)
		pulling = false
		if not bool(d.get("ok", false)):
			note.text = str(d.get("reason", "gagal")).capitalize()
			return
		res = Array(d["results"])
	else:
		res = Game.gacha_pull(str(banners[sel]["id"]), n)
	if res.is_empty():
		note.text = "Koin tidak cukup"
		return
	note.text = ""
	_refresh()
	var any_hit := false
	for r in res:
		if bool(r["hit"]):
			any_hit = true
	anim_node = GachaAnim.new()
	anim_node.hit = any_hit
	for r in res:   # pemenang duel: karakter yang didapat (yang baru diutamakan)
		if bool(r["hit"]) and (anim_node.hero_id == "" or bool(r["new"])):
			anim_node.hero_id = str(r["char"])
	anim_node.finished.connect(_anim_done.bind(res))
	add_child(anim_node)


func _anim_done(res: Array) -> void:
	if anim_node != null:
		anim_node.queue_free()
		anim_node = null
	_show_result(res)


func _frag_tex(id: String) -> Texture2D:
	var p: String = "res://modes/tower/images/fragment_%s.png" % id
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _thumb_tex(id: String) -> Texture2D:
	var p: String = DIR + "thumb_%s.jpg" % id
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _show_result(res: Array) -> void:
	res_skins.clear()
	result_layer = Control.new()
	result_layer.size = Vector2(1280, 720)
	result_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(result_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.86)
	dim.size = Vector2(1280, 720)
	result_layer.add_child(dim)
	var title := Label.new()
	title.text = "HASIL TARIKAN"
	title.position = Vector2(0, 40)
	title.size = Vector2(1280, 50)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color("ffd166"))
	result_layer.add_child(title)
	var n: int = res.size()
	var per_row: int = 5
	var cw := 200.0
	var ch := 236.0
	var gap := 16.0
	var rows: int = (n + per_row - 1) / per_row
	var y0: float = 130.0 if rows > 1 else 240.0
	for i in n:
		var row: int = i / per_row
		var in_row: int = mini(per_row, n - row * per_row)
		var rw: float = in_row * cw + (in_row - 1) * gap
		var x: float = (1280.0 - rw) * 0.5 + float(i % per_row) * (cw + gap)
		var card := _result_card(res[i], cw, ch)
		card.position = Vector2(x, y0 + float(row) * (ch + gap))
		card.pivot_offset = Vector2(cw, ch) * 0.5
		card.scale = Vector2(0.0, 0.0)
		card.modulate.a = 0.0
		result_layer.add_child(card)
		var tw := create_tween()
		tw.tween_interval(0.12 * float(i))
		tw.tween_property(card, "scale", Vector2(1, 1), 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(card, "modulate:a", 1.0, 0.2)
	var ok := Button.new()
	ok.text = "OK"
	ok.position = Vector2(540, 640)
	ok.size = Vector2(200, 60)
	ok.add_theme_font_size_override("font_size", 28)
	ok.pressed.connect(_close_result)
	result_layer.add_child(ok)


func _result_card(r: Dictionary, cw: float, ch: float) -> Control:
	var id: String = str(r["char"])
	var ci: int = Game.char_index_by_id(id)
	var nm: String = str(Game.chars()[ci].name).to_upper() if ci >= 0 else id.to_upper()
	var hit: bool = bool(r["hit"])
	var is_new: bool = bool(r["new"])
	var root := Control.new()
	root.size = Vector2(cw, ch)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.size = Vector2(cw, ch)
	bg.color = Color(0.2, 0.16, 0.04, 0.95) if hit else Color(0.08, 0.1, 0.2, 0.95)
	root.add_child(bg)
	var fr := ReferenceRect.new()
	fr.size = Vector2(cw, ch)
	fr.border_color = Color("ffd166") if hit else Color(0.5, 0.7, 1.0, 0.6)
	fr.border_width = 4.0 if hit else 2.0
	fr.editor_only = false
	root.add_child(fr)
	root.clip_contents = true
	var skin_ok := false
	if hit and ci >= 0 and str(Game.chars()[ci].json) != "":
		var sk = SkinScript.new()
		if sk.setup(str(Game.chars()[ci].json)):
			var holder := Node2D.new()
			holder.position = Vector2(cw * 0.5, 124.0)
			holder.scale = Vector2(0.8, 0.8)
			root.add_child(holder)
			holder.add_child(sk)
			res_skins.append({"skin": sk, "holder": holder, "fit": false})
			skin_ok = true
		else:
			sk.free()
	if not skin_ok:
		var pic := TextureRect.new()
		pic.texture = _thumb_tex(id) if hit else _frag_tex(id)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.position = Vector2(40, 10)
		pic.size = Vector2(120, 120)
		root.add_child(pic)
	var l1 := Label.new()
	l1.text = nm
	l1.position = Vector2(0, 130)
	l1.size = Vector2(cw, 30)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l1.add_theme_font_size_override("font_size", 22)
	l1.add_theme_color_override("font_color", Color("ffe27a"))
	root.add_child(l1)
	var l2 := Label.new()
	if is_new:
		l2.text = "KARAKTER BARU!"
		l2.add_theme_color_override("font_color", Color("7bffa0"))
	elif hit:
		l2.text = "GANDA\n+%d FRAGMEN" % int(r["frags"])
		l2.add_theme_color_override("font_color", Color("ff9ee8"))
	else:
		l2.text = "+%d FRAGMEN" % int(r["frags"])
		l2.add_theme_color_override("font_color", Color.WHITE)
	l2.position = Vector2(0, 164)
	l2.size = Vector2(cw, 64)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l2.add_theme_font_size_override("font_size", 20)
	root.add_child(l2)
	return root


func _close_result() -> void:
	res_skins.clear()
	if result_layer != null:
		result_layer.queue_free()
		result_layer = null
	_refresh()


func _frame_rect(ms: int) -> Rect2:
	var fr: int = (ms / FRAME_MS) % FRAMES
	# ukuran frame dihitung dari gambarnya: di versi web lembar banner diperkecil (maks 4096 px)
	var tex: Texture2D = atl_a.atlas
	var fw: float = float(tex.get_width()) / COLS if tex != null else FRAME_W
	var fh: float = float(tex.get_height()) / ROWS if tex != null else FRAME_H
	return Rect2(float(fr % COLS) * fw, float(fr / COLS) * fh, fw, fh)


## Hitung mundur; bila banner limited sudah berganti selagi layar terbuka, tutup supaya dibuka ulang.
func _update_rotation() -> void:
	var left: int = Game.rotation_left()
	var nxt: String = Game.next_limited()
	var ci: int = Game.char_index_by_id(nxt)
	var nname: String = str(Game.chars()[ci].name).to_upper() if ci >= 0 else nxt.to_upper()
	rot_l.text = "Limited berganti dalam\n%d hari %02d jam %02d mnt\n\nBerikutnya:\n%s" % [left / 86400, (left % 86400) / 3600, (left % 3600) / 60, nname]


func _process(delta: float) -> void:
	t += delta
	if Game.active_limited() != shown_limited and result_layer == null and anim_node == null and not pulling:
		_close()
		return
	_update_rotation()
	for it in res_skins:
		var sk = it["skin"]
		if sk == null or not is_instance_valid(sk):
			continue
		sk.pose("idle", t, -1.0, 1, false)
		if not bool(it["fit"]) and float(sk.display_height) > 1.0:
			var k: float = clampf(120.0 / float(sk.display_height), 0.2, 2.5)
			it["holder"].scale = Vector2(k, k)
			it["fit"] = true
	var ms: int = int(t * 1000.0)
	var reg: Rect2 = _frame_rect(ms)
	atl_a.region = reg
	atl_b.region = reg
	var w: float = BANNER_RECT.size.x
	if cur_art.size() < 2:
		rect_a.position.x = 0.0
		rect_a.visible = true
		rect_b.visible = false
		return
	# banner standar: dua gambar bergantian dengan geser
	rect_b.visible = true
	var idx: int = int(t / SLIDE_HOLD) % 2
	var phase: float = fmod(t, SLIDE_HOLD)
	var cur_rect: TextureRect = rect_a if idx == 0 else rect_b
	var other_rect: TextureRect = rect_b if idx == 0 else rect_a
	cur_rect.visible = true
	if phase < SLIDE_TIME:
		var p: float = phase / SLIDE_TIME
		p = p * p * (3.0 - 2.0 * p)
		cur_rect.position.x = w * (1.0 - p)
		other_rect.position.x = -w * p
		other_rect.visible = true
	else:
		cur_rect.position.x = 0.0
		other_rect.visible = false
