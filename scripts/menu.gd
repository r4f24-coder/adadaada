extends Control
## Menu utama: pilih karakter (dibaca dari folder characters/), kesulitan, lalu mulai.

const Game = preload("res://scripts/game.gd")
const SkinScript = preload("res://scripts/skin_sprite.gd")
const DIFF_NAMES := ["MUDAH", "NORMAL", "SULIT"]

var previews := []     # animasi idle skin di kartu karakter
var warn_text := ""    # alasan skin gagal dimuat (tampil kuning)
var diff_button: Button


func _ready() -> void:
	var list: Array = Game.chars()
	Game.p1_char = clampi(Game.p1_char, 0, list.size() - 1)
	var n := list.size()
	var w := 300.0 if n <= 3 else 220.0
	var gap := 40.0 if n <= 3 else 16.0
	var x0 := (1280.0 - (n * w + (n - 1) * gap)) / 2.0

	var group := ButtonGroup.new()
	for i in n:
		var c: Dictionary = list[i]
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.position = Vector2(x0 + i * (w + gap), 200)
		b.size = Vector2(w, 250)
		b.button_pressed = (i == Game.p1_char)
		b.pressed.connect(_on_char.bind(i))
		add_child(b)

		var sw := ColorRect.new()
		sw.color = c.color
		sw.position = Vector2(w / 2.0 - 40.0, 20)
		sw.size = Vector2(80, 80)
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(sw)

		var l := Label.new()
		l.text = "%s\n%s\nHP %d   SPD %d   ATK %d" % [
			c.name, c.desc,
			int(c.stats.get("hp", 140)), int(c.stats.get("speed", 220)), int(c.stats.get("nattack_damage", 8)),
		]
		l.position = Vector2(10, 115)
		l.size = Vector2(w - 20.0, 130)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", 22)
		b.add_child(l)

		# Jika karakter punya skin, tampilkan animasi idle-nya menggantikan kotak warna.
		if c.json == "":
			_warn("%s: file .json tidak ditemukan di characters/%s/" % [c.name, c.id])
		else:
			var s = SkinScript.new()
			var ok: bool = s.setup(c.json)
			var err: String = s.error
			if ok:
				var holder := Node2D.new()
				holder.position = Vector2(w / 2.0, 105)
				b.add_child(holder)
				holder.add_child(s)
				previews.append({"holder": holder, "skin": s})
				sw.visible = false
				if err != "":
					_warn("SKIN %s peringatan: %s" % [c.name, err])
			else:
				s.free()
				_warn("SKIN %s GAGAL: %s" % [c.name, err])

	diff_button = _make_button("", Vector2(490, 465), Vector2(300, 60))
	diff_button.pressed.connect(_on_diff)
	_refresh_diff()

	var vs := _make_button("MULAI 1 vs 1", Vector2(330, 560), Vector2(300, 80))
	vs.pressed.connect(func(): get_tree().change_scene_to_file("res://versus.tscn"))
	var sv := _make_button("SURVIVAL", Vector2(650, 560), Vector2(300, 80))
	sv.pressed.connect(func(): get_tree().change_scene_to_file("res://main.tscn"))


func _make_button(text: String, pos: Vector2, sz: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.add_theme_font_size_override("font_size", 28)
	add_child(b)
	return b


func _on_char(i: int) -> void:
	Game.p1_char = i


func _on_diff() -> void:
	Game.difficulty = (Game.difficulty + 1) % 3
	_refresh_diff()


func _refresh_diff() -> void:
	diff_button.text = "CPU: " + DIFF_NAMES[Game.difficulty]


func _warn(msg: String) -> void:
	warn_text = msg if warn_text == "" else warn_text + "  |  " + msg


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for p in previews:
		var s = p.skin
		s.pose("idle", t, -1.0, 1, false)
		if s.tex != null:
			var h: float = s.tex.get_size().y * s.scale_f
			var k := clampf(95.0 / maxf(h, 1.0), 0.2, 1.5)
			p.holder.scale = Vector2(k, k)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()


func _draw() -> void:
	for i in 12:
		var c := Color("1b1f3b").lerp(Color("e07a5f"), float(i) / 11.0)
		draw_rect(Rect2(0, i * 60, 1280, 61), c)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(0, 100), "SHADOW BRAWL", HORIZONTAL_ALIGNMENT_CENTER, 1280, 72)
	draw_string(font, Vector2(0, 160), "Pilih karakter", HORIZONTAL_ALIGNMENT_CENTER, 1280, 28)
	if warn_text != "":
		draw_string(font, Vector2(0, 188), warn_text, HORIZONTAL_ALIGNMENT_CENTER, 1280, 20, Color("ffd166"))
