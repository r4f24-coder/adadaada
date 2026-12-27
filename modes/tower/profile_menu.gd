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
const SetOrbs = preload("res://scripts/set_orbs.gd")
const SetSeal = preload("res://scripts/set_seal.gd")
const CardView = preload("res://scripts/card_view.gd")
const StarRow = preload("res://scripts/star_row.gd")

const PANEL := Rect2(100, 50, 1080, 580)
const VISIBLE := 3
const CARD_X0 := 170.0
const CARD_W := 300.0
const CARD_GAP := 20.0
const CARD_Y := 344.0
const CARD_H := 240.0

var tower = null
var note: Label
var sel_id := ""
var first := 0                   # indeks ninja pertama yang terlihat di daftar bawah
var st_name: Label
var in_name: Label
var in_card: Label
var star_row
var st_btn: Button
var lv_title: Label
var lv_eff: Label
var lv_hint: Label
var lv_up1: Button
var lv_up10: Button
var card_title: Array = []
var card_stars: Array = []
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
var slot_view: Array = []
var picker: Control = null
var pick_slot := 0
var pick_page := 0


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
	var bag_btn := Button.new()
	bag_btn.text = "TAS"
	bag_btn.position = Vector2(850, 58)
	bag_btn.size = Vector2(150, 44)
	bag_btn.add_theme_font_size_override("font_size", 24)
	bag_btn.pressed.connect(_open_bag)
	add_child(bag_btn)
	if Game.nick.strip_edges().to_lower() == "admin":
		var lab_btn := Button.new()
		lab_btn.text = "TES NINJA"
		lab_btn.position = Vector2(690, 58)
		lab_btn.size = Vector2(150, 44)
		lab_btn.add_theme_font_size_override("font_size", 20)
		lab_btn.pressed.connect(_open_lab)
		add_child(lab_btn)
	var close := Button.new()
	close.text = "X"
	close.position = Vector2(1100, 58)
	close.size = Vector2(64, 44)
	close.add_theme_font_size_override("font_size", 26)
	close.pressed.connect(_close)
	add_child(close)

	# kiri atas: upgrade bintang (sederhana, ikon bintang terisi / kosong)
	_box(Vector2(120, 112), Vector2(300, 100))
	st_name = _label("", Vector2(130, 116), 16, Color("ffe27a"), 120, HORIZONTAL_ALIGNMENT_LEFT)
	star_row = StarRow.new()
	star_row.position = Vector2(225, 118)
	star_row.size = Vector2(185, 28)
	add_child(star_row)
	st_btn = Button.new()
	st_btn.position = Vector2(130, 154)
	st_btn.size = Vector2(280, 50)
	st_btn.add_theme_font_size_override("font_size", 12)
	st_btn.pressed.connect(_star)
	add_child(st_btn)

	# kiri bawah: upgrade level (sederhana)
	_box(Vector2(120, 222), Vector2(300, 80))
	lv_title = _label("", Vector2(130, 224), 16, Color.WHITE, 280, HORIZONTAL_ALIGNMENT_LEFT)
	lv_up1 = _btn(Vector2(130, 250), Vector2(138, 46), _up.bind(1))
	lv_up10 = _btn(Vector2(276, 250), Vector2(134, 46), _up.bind(10))
	lv_up1.add_theme_font_size_override("font_size", 14)
	lv_up10.add_theme_font_size_override("font_size", 14)

	# kanan: info semua stat ninja
	_box(Vector2(742, 112), Vector2(418, 190))
	in_name = _label("", Vector2(754, 114), 28, Color("ffe27a"), 396, HORIZONTAL_ALIGNMENT_LEFT)
	lv_eff = _label("", Vector2(754, 150), 16, Color("ffd166"), 396, HORIZONTAL_ALIGNMENT_LEFT)
	lv_hint = _label("", Vector2(754, 224), 17, Color("9ee8ff"), 396, HORIZONTAL_ALIGNMENT_LEFT)
	in_card = _label("", Vector2(754, 250), 15, Color("d9a8ff"), 396, HORIZONTAL_ALIGNMENT_LEFT)

	# tengah: 4 slot kartu equip (2x2)
	for k in Game.CARD_SLOTS:
		var sx: float = 436.0 + 150.0 * k
		var sy: float = 112.0
		var sv = CardView.new()
		sv.position = Vector2(sx, sy)
		sv.size = Vector2(136, 190)
		sv.pressed.connect(_open_picker.bind(k))
		add_child(sv)
		slot_view.append(sv)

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
	var sr = StarRow.new()
	sr.position = Vector2(x + 60, y + 214)
	sr.size = Vector2(CARD_W - 120, 20)
	add_child(sr)
	card_stars.append(sr)
	card_name.append(_label("", Vector2(x + 10, y + 182), 20, Color("ffe27a"), CARD_W - 20, HORIZONTAL_ALIGNMENT_CENTER))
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


## Kunci tampilan: sprite dibangun ulang bila ninja atau set kartunya berubah.
func _skin_key(id: String) -> String:
	return id + ":" + Game.card_set_of(id) if id != "" else ""


func _set_card_skin(k: int, id: String) -> void:
	for ch in card_holder[k].get_children():
		ch.queue_free()
	var old = card_skin[k]
	if old != null and is_instance_valid(old):
		old.queue_free()
	card_skin[k] = null
	card_shown[k] = _skin_key(id)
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
		var kind: String = Game.card_set_of(id)
		if kind == "hashirama_madara":
			var seal = SetSeal.new()
			seal.skin = s
			seal.show_behind_parent = false   # di menu: cukup urutan anak (segel sebelum sprite)
			card_holder[k].add_child(seal)
		card_holder[k].add_child(s)
		if kind == "naruto_sasuke":
			var orbs = SetOrbs.new()
			orbs.skin = s
			orbs.z_index = 0
			card_holder[k].add_child(orbs)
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
		ninja_changed.emit()          # terapkan aura/stat ke pahlawan dan penjaga di medan sekarang juga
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
	var ids: Array = Game.owned_chars()
	first = clampi(first, 0, maxi(0, ids.size() - VISIBLE))
	for k in VISIBLE:
		var id: String = _id_at(k)
		if card_shown[k] != _skin_key(id):
			_set_card_skin(k, id)
		var has: bool = id != ""
		card_name[k].text = "%s  Lv %d" % [_char_name(id), Game.ninja_level(id)] if has else ""
		var tag := ""
		if has:
			var gi: int = Game.guards.find(id)
			if gi == 0:
				tag = "DIKENDALIKAN"
			elif gi > 0:
				tag = "PENJAGA %d" % (gi + 1)
		card_stars[k].visible = has
		if has:
			card_stars[k].setup(Game.star_of(id), Game.STAR_MAX)
		card_title[k].text = tag
		card_btn[k].disabled = not has
		card_frame[k].border_color = Color("ffd166") if (has and id == sel_id) else Color(1, 1, 1, 0.25)
		card_frame[k].border_width = 5.0 if (has and id == sel_id) else 2.0
	prev_btn.disabled = first <= 0
	next_btn.disabled = first + VISIBLE >= ids.size()
	prev_btn.visible = ids.size() > VISIBLE
	next_btn.visible = ids.size() > VISIBLE
	page_label.text = "%d ninja" % ids.size() + ("   (geser untuk melihat lainnya)" if ids.size() > VISIBLE else "")

	_refresh_slots()
	if sel_id == "":
		in_name.text = "(belum ada ninja)"
		st_name.text = ""
		star_row.setup(0, Game.STAR_MAX)
		return
	var sid: String = sel_id
	var st: int = Game.star_of(sid)
	var cost: int = Game.star_cost(sid)
	star_row.setup(st, Game.STAR_MAX)
	st_name.text = "BINTANG %d/%d" % [st, Game.STAR_MAX]
	if cost < 0:
		st_btn.text = "BINTANG MAKS\n%s" % Game.star_text(st)
		st_btn.disabled = true
	else:
		st_btn.text = "NAIK BINTANG   FRAGMEN %d/%d\nlalu %s" % [Game.fragments_of(sid), cost, Game.star_text(st + 1)]
		st_btn.disabled = Game.fragments_of(sid) < cost
	var lv: int = Game.ninja_level(sid)
	lv_title.text = "LEVEL %d / %d" % [lv, Game.NINJA_MAX]
	var c1: int = Game.ninja_cost(sid)
	if c1 < 0:
		lv_up1.text = "LEVEL MAKS"
		lv_up1.disabled = true
		lv_up10.text = "LEVEL MAKS"
		lv_up10.disabled = true
	else:
		lv_up1.text = "+1 LEVEL\n%s" % _fmt(c1)
		lv_up1.disabled = int(Game.coins["shadow"]) < c1
		var n10: int = mini(10, Game.NINJA_MAX - lv)
		var c10: int = Game.ninja_cost_n(sid, n10)
		lv_up10.text = "+%d LEVEL\n%s" % [n10, _fmt(c10)]
		lv_up10.disabled = int(Game.coins["shadow"]) < c10
	# info semua stat
	in_name.text = "%s   Lv %d" % [_char_name(sid).to_upper(), lv]
	lv_eff.text = "%s\n%s\n%s" % [_stat_line(sid, "hp", "HP", lv), _stat_line(sid, "atk", "ATK", lv), _stat_line(sid, "ch", "CHAKRA", lv)]
	var cr: Vector2 = Game.char_crit(sid)
	lv_hint.text = "CRIT %d%%    CRIT DMG x%.2f" % [int(round(cr.x * 100.0)), cr.y]
	var used := 0
	for k in Game.CARD_SLOTS:
		if not Game.card_by_id(int(Game.equip_slots(sid)[k])).is_empty():
			used += 1
	var ct: String = "KARTU %d/%d TERPASANG" % [used, Game.CARD_SLOTS]
	if used == Game.CARD_SLOTS:
		ct += "  (SET LENGKAP)"
	if Game.card_set_text(sid) != "":
		ct += "\n" + Game.card_set_text(sid)
	in_card.text = ct


func _stat_line(sid: String, key: String, nm: String, lv: int) -> String:
	var total: float = (Game.char_up_mult(sid, key) - 1.0) * 100.0   # level + kartu + bintang
	var cb: float = Game.card_bonus(sid, key)
	var s: String = "%s +%d%%" % [nm, int(round(total))]
	if cb > 0.0:
		s += "   (kartu +%d%%)" % int(round(cb))
	return s


func _process(_delta: float) -> void:
	var ms: int = Time.get_ticks_msec()
	for k in VISIBLE:
		var s = card_skin[k]
		if s != null and is_instance_valid(s):
			s.pose("idle", float(ms) / 1000.0, -1.0, 1, false)


# ---------------------------------------------------------------- tas

var bag = null


func _open_bag() -> void:
	if bag != null and is_instance_valid(bag):
		return
	var scr = load("res://modes/tower/bag_menu.gd")
	if scr == null:
		note.text = "Tas gagal dimuat"
		return
	_close_picker()
	bag = scr.new()
	bag.closed.connect(_close_bag)
	bag.changed.connect(_refresh)
	add_child(bag)


func _close_bag() -> void:
	if bag != null and is_instance_valid(bag):
		bag.queue_free()
	bag = null
	_refresh()


# ---------------------------------------------------------------- kartu equip

func _refresh_slots() -> void:
	for k in Game.CARD_SLOTS:
		var sv = slot_view[k]
		sv.disabled = sel_id == ""
		if sel_id == "":
			sv.setup({})
		else:
			sv.setup(Game.card_by_id(int(Game.equip_slots(sel_id)[k])))


func _open_picker(k: int) -> void:
	if sel_id == "":
		return
	pick_slot = k
	pick_page = 0
	_build_picker()


func _close_picker() -> void:
	if picker != null and is_instance_valid(picker):
		picker.queue_free()
	picker = null


func _pk_btn(pos: Vector2, sz: Vector2, txt: String, fs: int, cb: Callable) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = sz
	b.text = txt
	b.add_theme_font_size_override("font_size", fs)
	b.pressed.connect(cb)
	picker.add_child(b)
	return b


func _build_picker() -> void:
	_close_picker()
	picker = Control.new()
	picker.size = Vector2(1280, 720)
	picker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(picker)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.14, 0.98)
	bg.position = Vector2(130, 62)
	bg.size = Vector2(1020, 556)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	picker.add_child(bg)
	var title := Label.new()
	title.text = "KARTU %s  -  SLOT %d" % [_char_name(sel_id), pick_slot + 1]
	title.position = Vector2(150, 70)
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color("ffd166"))
	picker.add_child(title)
	_pk_btn(Vector2(1070, 68), Vector2(64, 40), "X", 22, _close_picker)
	var cur: Dictionary = Game.card_by_id(int(Game.equip_slots(sel_id)[pick_slot]))
	var off := _pk_btn(Vector2(640, 68), Vector2(130, 40), "LEPAS", 18, _unequip)
	off.disabled = cur.is_empty()
	_pk_btn(Vector2(780, 68), Vector2(200, 40), "JUAL SEMUA BIASA", 16, _sell.bind(0))
	var cards: Array = Game.cards.duplicate()
	cards.sort_custom(func(a, b): return int(a["r"]) > int(b["r"]))
	var per := 14
	var pages: int = maxi(1, int(ceil(float(cards.size()) / float(per))))
	pick_page = clampi(pick_page, 0, pages - 1)
	if cards.is_empty():
		var e := Label.new()
		e.text = "Belum punya kartu. Kartu jatuh dari monster dan bos."
		e.position = Vector2(300, 300)
		e.add_theme_font_size_override("font_size", 22)
		picker.add_child(e)
	for i in per:
		var idx: int = pick_page * per + i
		if idx >= cards.size():
			break
		var c: Dictionary = cards[idx]
		var cid: int = int(c["id"])
		var cx: float = 150.0 + 134.0 * (i % 7)
		var cy: float = 120.0 + 185.0 * (i / 7)
		var own: String = Game.card_owner(cid)
		var cv = CardView.new()
		cv.position = Vector2(cx, cy)
		cv.size = Vector2(124, 173)
		picker.add_child(cv)
		cv.setup(c, false, ("dipakai " + _char_name(own)) if own != "" else "")
		cv.pressed.connect(_equip.bind(cid))
	var pv := _pk_btn(Vector2(150, 560), Vector2(60, 46), "<", 22, _pk_page.bind(-1))
	pv.disabled = pick_page <= 0
	var nx := _pk_btn(Vector2(1070, 560), Vector2(64, 46), ">", 22, _pk_page.bind(1))
	nx.disabled = pick_page >= pages - 1
	var pl := Label.new()
	pl.text = "%d kartu   halaman %d/%d   (jual: Biasa 500 ShadowCoin)" % [Game.cards.size(), pick_page + 1, pages]
	pl.position = Vector2(230, 570)
	pl.add_theme_font_size_override("font_size", 17)
	picker.add_child(pl)


func _pk_page(d: int) -> void:
	pick_page += d
	_build_picker()


func _equip(cid: int) -> void:
	Game.equip_card(sel_id, pick_slot, cid)
	_close_picker()
	note.text = ""
	ninja_changed.emit()
	_refresh()


func _unequip() -> void:
	Game.unequip_card(sel_id, pick_slot)
	_close_picker()
	ninja_changed.emit()
	_refresh()


func _sell(r: int) -> void:
	var got: int = Game.sell_unequipped(r)
	note.text = ("Terjual: +%s ShadowCoin" % _fmt(got)) if got > 0 else "Tidak ada kartu %s yang bisa dijual" % str(Game.CARD_RARITY[r]).to_lower()
	_build_picker()
	_refresh()


# ---------------------------------------------------------------- tes sprite ninja baru (khusus admin)

var lab = null


func _open_lab() -> void:
	if lab != null and is_instance_valid(lab):
		return
	var scr = load("res://modes/tower/char_lab.gd")
	if scr == null:
		note.text = "Layar tes gagal dimuat"
		return
	_close_picker()
	lab = scr.new()
	lab.closed.connect(_close_lab)
	add_child(lab)


func _close_lab() -> void:
	if lab != null and is_instance_valid(lab):
		lab.queue_free()
	lab = null
