extends Control
## Menu tower (ketuk tower): satu layar berisi upgrade tower di atas dan tiga kotak penjaga (tampilan idle) di bawah.
## Game TIDAK berhenti saat menu terbuka.

signal closed
signal guards_changed

const Game = preload("res://scripts/game.gd")
const SkinScript = preload("res://scripts/skin_sprite.gd")
const AuraFx = preload("res://scripts/aura_fx.gd")
const SetOrbs = preload("res://scripts/set_orbs.gd")
const SetSeal = preload("res://scripts/set_seal.gd")
const StarRow = preload("res://scripts/star_row.gd")

const PANEL := Rect2(100, 50, 1080, 580)
const ROWS := [
	{"id": "hp", "name": "HP TOWER", "desc": "+250 HP maksimum tiap level"},
	{"id": "regen", "name": "REGENERASI", "desc": "+0,4% HP per detik tiap level"},
	{"id": "armor", "name": "ARMOR", "desc": "-5% damage diterima tiap level"},
]

var tower = null
var coin_label: Label
var note: Label
var level_labels := {}
var buttons := {}
var slot_title: Array = []
var slot_name: Array = []
var slot_stars: Array = []
var slot_note: Array = []
var slot_btns: Array = []
var slot_cover: Array = []
var slot_holder: Array = []
var slot_skin: Array = []
var slot_shown: Array = ["?", "?", "?"]
var title_l: Label
var tower2 = null                # tower peta 2 (upgradenya terpisah)
var map_sel := 0                 # penjaga peta berapa yang sedang diatur (0 = peta 1, 1 = peta 2)
var map_btns: Array = []


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# latar polos gelap (seperti semula)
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
	# blok penangkap sentuhan agar tidak tembus ke game
	var catcher := Control.new()
	catcher.position = PANEL.position
	catcher.size = PANEL.size
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(catcher)

	title_l = _label("TOWER", Vector2(124, 58), 34, Color("ffd166"), 600, HORIZONTAL_ALIGNMENT_LEFT)
	coin_label = Label.new()   # jumlah koin tidak ditampilkan di menu tower (label disembunyikan)
	coin_label.visible = false
	add_child(coin_label)
	var close := Button.new()
	close.text = "X"
	close.position = Vector2(1100, 58)
	close.size = Vector2(64, 44)
	close.add_theme_font_size_override("font_size", 26)
	close.pressed.connect(_close)
	add_child(close)

	for i in ROWS.size():
		_up_card(ROWS[i], 120.0 + 360.0 * i, 112.0)
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.25)
	line.position = Vector2(120, 304)
	line.size = Vector2(1040, 3)
	add_child(line)
	_label("PENJAGA TOWER", Vector2(124, 310), 22, Color(1, 1, 1, 0.9), 400, HORIZONTAL_ALIGNMENT_LEFT)
	for i in 3:
		_slot(i, 120.0 + 360.0 * i, 344.0)
	note = _label("", Vector2(120, 600), 17, Color("ff9f9f"), 1040, HORIZONTAL_ALIGNMENT_CENTER)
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


func _box(pos: Vector2, sz: Vector2) -> void:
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


# ---------------------------------------------------------------- upgrade tower

func _up_card(r: Dictionary, x: float, y: float) -> void:
	_box(Vector2(x, y), Vector2(320, 180))
	_label(str(r.name), Vector2(x + 12, y + 6), 24, Color.WHITE, 296, HORIZONTAL_ALIGNMENT_LEFT)
	_label(str(r.desc), Vector2(x + 12, y + 42), 15, Color(1, 1, 1, 0.75), 296, HORIZONTAL_ALIGNMENT_LEFT)
	level_labels[r.id] = _label("", Vector2(x + 12, y + 70), 18, Color("7bd88f"), 296, HORIZONTAL_ALIGNMENT_LEFT)
	var b := Button.new()
	b.position = Vector2(x + 16, y + 112)
	b.size = Vector2(288, 54)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(_buy.bind(str(r.id)))
	add_child(b)
	buttons[r.id] = b


func _buy(id: String) -> void:
	if Game.buy_up(id, map_sel):
		var tw = tower if map_sel == 0 else tower2
		if tw != null and is_instance_valid(tw):
			tw.apply_upgrades(false)
		note.text = ""
	else:
		note.text = "ShadowCoin tidak cukup"
	_refresh()


# ---------------------------------------------------------------- penjaga

func _slot(i: int, x: float, y: float) -> void:
	_box(Vector2(x, y), Vector2(320, 240))
	slot_title.append(_label("PENJAGA 1 (KAMU)" if i == 0 else "PENJAGA %d" % (i + 1), Vector2(x + 10, y + 4), 18, Color(1, 1, 1, 0.8), 300, HORIZONTAL_ALIGNMENT_LEFT))
	var holder := Node2D.new()
	holder.position = Vector2(x + 160.0, y + 160.0)
	holder.scale = Vector2(1.1, 1.1)
	add_child(holder)
	slot_holder.append(holder)
	slot_skin.append(null)
	slot_name.append(_label("", Vector2(x + 40, y + 164), 20, Color("ffe27a"), 240, HORIZONTAL_ALIGNMENT_CENTER))
	var sr = StarRow.new()
	sr.position = Vector2(x + 70, y + 196)
	sr.size = Vector2(180, 26)
	add_child(sr)
	slot_stars.append(sr)
	slot_note.append(_label("", Vector2(x + 10, y + 4), 16, Color("7bd88f"), 300, HORIZONTAL_ALIGNMENT_RIGHT))
	var pair: Array = []
	for d in 2:
		var b := Button.new()
		b.text = "<" if d == 0 else ">"
		b.position = Vector2(x + 12.0 + 244.0 * d, y + 190.0)
		b.size = Vector2(52, 40)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_cycle.bind(i, -1 if d == 0 else 1))
		add_child(b)
		pair.append(b)
	slot_btns.append(pair)
	var cover := ColorRect.new()
	cover.color = Color(0, 0, 0, 0.6)
	cover.position = Vector2(x, y)
	cover.size = Vector2(320, 240)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cover)
	slot_cover.append(cover)


func _set_map(m: int) -> void:
	if m == 1 and not Game.guard_unlocked_in(1, 0):
		note.text = "Peta 2 terbuka di level %d" % Game.MAP2_LEVEL
		return
	note.text = ""
	map_sel = m
	slot_shown = ["?", "?", "?"]
	_refresh()


func _cycle(i: int, dir: int) -> void:
	if not Game.guard_unlocked_in(map_sel, i):
		return
	var gl: Array = Game.guards_of(map_sel)
	# satu ninja hanya boleh terpasang di SATU slot (di peta mana pun). Memilih ninja yang sudah terpasang di tempat lain
	# menukar posisinya: slot asalnya diisi ninja yang tadi ada di slot ini. Slot 1 peta 1 (yang dikendalikan) tidak boleh kosong.
	var opts: Array = [] if (map_sel == 0 and i == 0) else [""]
	for oid in Game.owned_chars():
		opts.append(oid)
	if opts.is_empty():
		return
	var cur: int = opts.find(str(gl[i]))
	if cur < 0:
		cur = 0
	var old: String = str(gl[i])
	for step in opts.size():
		cur = (cur + dir + opts.size()) % opts.size()
		var pick: String = str(opts[cur])
		if pick == old:
			continue
		var moved := ""
		if pick != "":
			var where := Vector2i(-1, -1)
			for m in 2:
				var other: Array = Game.guards_of(m)
				for k in 3:
					if str(other[k]) == pick and not (m == map_sel and k == i):
						where = Vector2i(m, k)
			if where.x >= 0:
				if where.x == 0 and where.y == 0 and old == "":
					continue   # slot yang dikendalikan tidak boleh kosong
				Game.guards_of(where.x)[where.y] = old
				moved = "%s dipindah dari PETA %d slot %d" % [_char_name(pick), where.x + 1, where.y + 1]
		gl[i] = pick
		note.text = moved
		break
	Game.save_profile()
	guards_changed.emit()
	_refresh()


func _char_name(id: String) -> String:
	var ci: int = Game.char_index_by_id(id)
	if ci < 0:
		return "(KOSONG)"
	return str(Game.chars()[ci].name)


## Kunci tampilan: sprite dibangun ulang bila ninja atau set kartunya berubah.
func _skin_key(id: String) -> String:
	return id + ":" + Game.card_set_of(id) if id != "" else ""


func _set_slot_skin(i: int, id: String) -> void:
	for ch in slot_holder[i].get_children():
		ch.queue_free()
	var old = slot_skin[i]
	if old != null and is_instance_valid(old):
		old.queue_free()
	slot_skin[i] = null
	slot_shown[i] = _skin_key(id)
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
			slot_holder[i].add_child(au)
		var kind: String = Game.card_set_of(id)
		if kind == "hashirama_madara":
			var seal = SetSeal.new()
			seal.skin = s
			seal.show_behind_parent = false   # di menu: cukup urutan anak (segel sebelum sprite)
			slot_holder[i].add_child(seal)
		slot_holder[i].add_child(s)
		if kind == "naruto_sasuke":
			var orbs = SetOrbs.new()
			orbs.skin = s
			orbs.z_index = 0
			slot_holder[i].add_child(orbs)
		slot_skin[i] = s
	else:
		s.free()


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
	for r in ROWS:
		var id: String = str(r.id)
		var lv: int = Game.up_level(id, map_sel)
		level_labels[id].text = "Level %d / %d" % [lv, Game.UP_MAX]
		var cost: int = Game.up_cost(id, map_sel)
		var b: Button = buttons[id]
		if cost < 0:
			b.text = "MAKS"
			b.disabled = true
		else:
			b.text = "UPGRADE  %s" % _fmt(cost)
			b.disabled = int(Game.coins["shadow"]) < cost
	title_l.text = "TOWER" if map_sel == 0 else "TOWER PETA 2"
	for i in 3:
		var unlocked: bool = Game.guard_unlocked_in(map_sel, i)
		var want: String = str(Game.guards_of(map_sel)[i]) if unlocked else ""
		if slot_shown[i] != _skin_key(want):
			_set_slot_skin(i, want)
		slot_name[i].text = ("%s  Lv %d" % [_char_name(want), Game.ninja_level(want)] if want != "" else "(KOSONG)") if unlocked else "TERKUNCI"
		slot_stars[i].visible = want != ""
		if want != "":
			slot_stars[i].setup(Game.star_of(want), Game.STAR_MAX)
		slot_note[i].text = "Terbuka" if unlocked else "Buka di LV %d" % (int(Game.GUARD_UNLOCK[i]) if map_sel == 0 else Game.MAP2_LEVEL)
		slot_title[i].text = "PENJAGA 1 (KAMU)" if (map_sel == 0 and i == 0) else "PENJAGA %d" % (i + 1)
		slot_note[i].add_theme_color_override("font_color", Color("7bd88f") if unlocked else Color("ff9f9f"))
		slot_cover[i].visible = not unlocked
		for b in slot_btns[i]:
			b.disabled = not unlocked
	if not Game.gacha_on:
		note.text = "Sementara semua karakter dianggap dimiliki, sampai fitur gacha aktif." if note.text == "" else note.text


func _process(_delta: float) -> void:
	var ms: int = Time.get_ticks_msec()
	for i in 3:
		var s = slot_skin[i]
		if s != null and is_instance_valid(s):
			s.pose("idle", float(ms) / 1000.0, -1.0, 1, false)
