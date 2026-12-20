extends Control
## Pilih 1 dari 3 karakter saat level 0. Pilihan disimpan di profil nickname.

const Game = preload("res://scripts/game.gd")
const SkinScript = preload("res://scripts/skin_sprite.gd")

var previews := []


func _ready() -> void:
	size = Vector2(1280, 720)
	var bg := ColorRect.new()
	bg.color = Color("14182b")
	bg.size = Vector2(1280, 720)
	add_child(bg)

	var t := Label.new()
	t.text = "PILIH KARAKTERMU"
	t.position = Vector2(0, 40)
	t.size = Vector2(1280, 70)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 48)
	add_child(t)

	var list: Array = Game.chars()
	var n := mini(3, list.size())
	var cw := 340.0
	var gap := 40.0
	var x0 := (1280.0 - (cw * n + gap * (n - 1))) / 2.0
	for i in n:
		_card(i, list[i], Vector2(x0 + i * (cw + gap), 140), cw)

	var note := Label.new()
	note.text = "Pilihan ini dipakai terus untuk nickname %s" % Game.nick
	note.position = Vector2(0, 660)
	note.size = Vector2(1280, 30)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	add_child(note)


func _card(i: int, c: Dictionary, pos: Vector2, w: float) -> void:
	var card := Control.new()
	card.position = pos
	card.size = Vector2(w, 500)
	add_child(card)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.5)
	bg.size = card.size
	card.add_child(bg)

	var sw := ColorRect.new()
	sw.color = c.color
	sw.position = Vector2(w / 2.0 - 40.0, 40)
	sw.size = Vector2(80, 80)
	card.add_child(sw)

	var s = SkinScript.new()
	if c.json != "" and s.setup(c.json):
		var h := Node2D.new()
		h.position = Vector2(w / 2.0, 220)
		card.add_child(h)
		h.add_child(s)
		previews.append({"holder": h, "skin": s})
		sw.visible = false
	else:
		s.free()

	var l := Label.new()
	l.text = "%s\n%s\nHP %d   SPD %d" % [c.name, c.desc, int(c.stats.get("hp", 140)), int(c.stats.get("speed", 220))]
	l.position = Vector2(10, 250)
	l.size = Vector2(w - 20.0, 130)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 24)
	card.add_child(l)

	var b := Button.new()
	b.text = "PILIH"
	b.position = Vector2(w / 2.0 - 100.0, 400)
	b.size = Vector2(200, 70)
	b.add_theme_font_size_override("font_size", 30)
	b.pressed.connect(_pick.bind(i))
	card.add_child(b)


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for p in previews:
		var s = p.skin
		s.pose("idle", t, -1.0, 1, false)
		if s.tex != null:
			var hh: float = s.tex.get_size().y * s.scale_f
			var k := clampf(150.0 / maxf(hh, 1.0), 0.2, 1.8)
			p.holder.scale = Vector2(k, k)


func _pick(i: int) -> void:
	Game.char_id = str(Game.chars()[i].id)
	Game.save_profile()
	get_tree().change_scene_to_file("res://modes/tower/tower_mode.tscn")
