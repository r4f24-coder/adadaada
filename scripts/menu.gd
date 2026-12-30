extends Control
## Menu utama: geser (swipe) atau tekan panah untuk memilih karakter, atur kesulitan, lalu mulai.

const Game = preload("res://scripts/game.gd")
const SkinScript = preload("res://scripts/skin_sprite.gd")
const DIFF_NAMES := ["MUDAH", "NORMAL", "SULIT"]
const CARD_W := 340.0
const CARD_H := 210.0
const SWIPE_MIN := 70.0

var cards := []        # Control per karakter
var previews := []     # animasi idle skin tiap kartu: {holder, skin, card}
var warn_text := ""    # alasan skin gagal dimuat (tampil kuning)
var diff_button: Button
var team_btn: Button     # tombol bawa/lepas karakter yang sedang ditampilkan
var slot_btns := []      # 3 slot tim (tekan untuk melepas)
var holder: Control    # induk semua kartu (digeser saat transisi)
var cur := 0
var touch_start := Vector2.ZERO
var touch_active := false
var slide_tween: Tween = null


func _ready() -> void:
	Game.cutins_enabled = true
	var list: Array = Game.chars()
	var n := list.size()
	cur = clampi(Game.p1_char, 0, n - 1)
	Game.team = Game.player_team()

	holder = Control.new()
	holder.position = Vector2((1280.0 - CARD_W) / 2.0, 190.0)
	holder.size = Vector2(CARD_W, CARD_H)
	add_child(holder)
	for i in n:
		_build_card(i, list[i])

	if n > 1:
		var lb := _make_button("<", Vector2(330, 240), Vector2(90, 120))
		lb.pressed.connect(_shift.bind(-1))
		var rb := _make_button(">", Vector2(860, 240), Vector2(90, 120))
		rb.pressed.connect(_shift.bind(1))

	team_btn = _make_button("", Vector2(500, 408), Vector2(280, 46))
	team_btn.add_theme_font_size_override("font_size", 22)
	team_btn.pressed.connect(_toggle_team)
	var sx := (1280.0 - (Game.TEAM_SIZE * 160.0 + (Game.TEAM_SIZE - 1) * 12.0)) / 2.0
	for k in Game.TEAM_SIZE:
		var sb := _make_button("", Vector2(sx + k * 172.0, 464), Vector2(160, 62))
		sb.add_theme_font_size_override("font_size", 18)
		sb.pressed.connect(_remove_slot.bind(k))
		slot_btns.append(sb)
	_refresh_team()

	diff_button = _make_button("", Vector2(1000, 20), Vector2(260, 50))
	diff_button.add_theme_font_size_override("font_size", 22)
	diff_button.pressed.connect(_on_diff)
	_refresh_diff()

	var fx_btn := _make_button("", Vector2(1000, 78), Vector2(260, 46))
	fx_btn.add_theme_font_size_override("font_size", 20)
	var label := func(): fx_btn.text = "IMPACT FRAME: " + ("ON" if Game.impact_fx else "OFF")
	label.call()
	fx_btn.pressed.connect(func():
		Game.impact_fx = not Game.impact_fx
		label.call())

	var vs := _make_button("MULAI 1 vs 1", Vector2(330, 560), Vector2(300, 80))
	vs.pressed.connect(func(): get_tree().change_scene_to_file("res://versus.tscn"))
	var back := _make_button("KEMBALI", Vector2(650, 560), Vector2(300, 80))
	back.pressed.connect(_to_modes)
	_show_only(cur)


func _build_card(i: int, c: Dictionary) -> void:
	var card := Control.new()
	card.size = Vector2(CARD_W, CARD_H)
	holder.add_child(card)
	cards.append(card)

	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.size = card.size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(bg)

	var sw := ColorRect.new()
	sw.color = c.color
	sw.position = Vector2(CARD_W / 2.0 - 40.0, 20)
	sw.size = Vector2(80, 80)
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(sw)

	var l := Label.new()
	l.text = "%s\n%s\nHP %d   SPD %d   ATK %d" % [
		c.name, c.desc,
		int(c.stats.get("hp", 140)), int(c.stats.get("speed", 220)), int(c.stats.get("nattack_damage", 8)),
	]
	l.position = Vector2(10, 115)
	l.size = Vector2(CARD_W - 20.0, 120)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", 22)
	card.add_child(l)

	# Jika karakter punya skin, tampilkan animasi idle-nya menggantikan kotak warna.
	if c.json == "":
		_warn("%s: file .json tidak ditemukan di characters/%s/" % [c.name, c.id])
		return
	var s = SkinScript.new()
	var ok: bool = s.setup(c.json)
	var err: String = s.error
	if ok:
		var h := Node2D.new()
		h.position = Vector2(CARD_W / 2.0, 105)
		card.add_child(h)
		h.add_child(s)
		previews.append({"holder": h, "skin": s})
		sw.visible = false
		if err != "":
			_warn("SKIN %s peringatan: %s" % [c.name, err])
	else:
		s.free()
		_warn("SKIN %s GAGAL: %s" % [c.name, err])


func _show_only(idx: int) -> void:
	for i in cards.size():
		cards[i].visible = (i == idx)
	_refresh_team()
	queue_redraw()


## Bawa / lepas karakter yang sedang ditampilkan dari tim (maks. 3, minimal 1).
func _toggle_team() -> void:
	if Game.team.has(cur):
		if Game.team.size() > 1:
			Game.team.erase(cur)
	elif Game.team.size() < Game.TEAM_SIZE:
		Game.team.append(cur)
	_refresh_team()


func _remove_slot(k: int) -> void:
	if k < Game.team.size() and Game.team.size() > 1:
		Game.team.remove_at(k)
	_refresh_team()


func _refresh_team() -> void:
	var list: Array = Game.chars()
	Game.p1_char = Game.team[0] if not Game.team.is_empty() else 0
	for k in slot_btns.size():
		slot_btns[k].text = ("%d. %s" % [k + 1, list[Game.team[k]].name]) if k < Game.team.size() else "(kosong)"
	if team_btn == null:
		return
	if Game.team.has(cur):
		team_btn.text = "LEPAS DARI TIM"
		team_btn.disabled = Game.team.size() <= 1
	else:
		team_btn.text = "BAWA KE TIM" if Game.team.size() < Game.TEAM_SIZE else "TIM PENUH"
		team_btn.disabled = Game.team.size() >= Game.TEAM_SIZE


## Pindah ke karakter berikutnya/sebelumnya (melingkar) dengan animasi geser.
func _shift(dir: int) -> void:
	var n := cards.size()
	if n < 2:
		return
	cur = (cur + dir + n) % n
	_show_only(cur)
	if slide_tween != null and slide_tween.is_valid():
		slide_tween.kill()
	holder.position.x = (1280.0 - CARD_W) / 2.0 + dir * 220.0
	holder.modulate.a = 0.0
	slide_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	slide_tween.tween_property(holder, "position:x", (1280.0 - CARD_W) / 2.0, 0.22)
	slide_tween.tween_property(holder, "modulate:a", 1.0, 0.22)


func _make_button(text: String, pos: Vector2, sz: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.add_theme_font_size_override("font_size", 28 if sz.x > 100.0 else 48)
	add_child(b)
	return b


func _on_diff() -> void:
	Game.difficulty = (Game.difficulty + 1) % 3
	_refresh_diff()


func _refresh_diff() -> void:
	diff_button.text = "CPU: " + DIFF_NAMES[Game.difficulty]


func _warn(msg: String) -> void:
	warn_text = msg if warn_text == "" else warn_text + "  |  " + msg


# Geser di area kartu: layar sentuh lewat ScreenTouch, desktop lewat mouse/keyboard.
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			touch_start = e.position
			touch_active = e.position.y < 400.0
		elif touch_active:
			touch_active = false
			_finish_swipe(e.position)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not DisplayServer.is_touchscreen_available():
		if e.pressed:
			touch_start = e.position
			touch_active = e.position.y < 400.0
		elif touch_active:
			touch_active = false
			_finish_swipe(e.position)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_LEFT or e.keycode == KEY_A:
			_shift(-1)
		elif e.keycode == KEY_RIGHT or e.keycode == KEY_D:
			_shift(1)


func _finish_swipe(end: Vector2) -> void:
	var d := end - touch_start
	if absf(d.x) >= SWIPE_MIN and absf(d.x) > absf(d.y) * 1.2:
		_shift(-1 if d.x > 0.0 else 1)  # geser ke kanan = karakter sebelumnya


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for p in previews:
		var s = p.skin
		s.pose("idle", t, -1.0, 1, false)
		if s.tex != null:
			var h: float = s.tex.get_size().y * s.scale_f
			var k := clampf(95.0 / maxf(h, 1.0), 0.2, 1.5)
			p.holder.scale = Vector2(k, k)


func _to_modes() -> void:
	get_tree().change_scene_to_file("res://mode_select.tscn")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_to_modes()


func _draw() -> void:
	for i in 12:
		var c := Color("1b1f3b").lerp(Color("e07a5f"), float(i) / 11.0)
		draw_rect(Rect2(0, i * 60, 1280, 61), c)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0, 100), "SHADOW BRAWL", HORIZONTAL_ALIGNMENT_CENTER, 1280, 72)
	draw_string(font, Vector2(0, 150), "Pilih tim (maks. 3)" + ("  -  geser atau tekan panah" if cards.size() > 1 else ""), HORIZONTAL_ALIGNMENT_CENTER, 1280, 28)
	# penanda halaman
	var n := cards.size()
	for i in n:
		var x := 640.0 + (i - (n - 1) / 2.0) * 24.0
		draw_circle(Vector2(x, 176), 6.0 if i == cur else 4.0, Color(1, 1, 1, 0.95 if i == cur else 0.4))
	if warn_text != "":
		draw_string(font, Vector2(0, 700), warn_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 20, Color("ffd166"))
