extends Control
## Layar masuk mode Lindungi Tower: isi nickname. Koin disimpan di folder user per nickname.

const Game = preload("res://scripts/game.gd")

var edit: LineEdit
var info: Label
var start_btn: Button


func _ready() -> void:
	size = Vector2(1280, 720)
	var bg := ColorRect.new()
	bg.color = Color("14182b")
	bg.size = Vector2(1280, 720)
	add_child(bg)

	_label("LINDUNGI TOWER", Vector2(0, 90), 56, Color.WHITE)
	_label("Masukkan nickname", Vector2(0, 200), 28, Color("ffd166"))

	edit = LineEdit.new()
	edit.position = Vector2(390, 260)
	edit.size = Vector2(500, 80)
	edit.max_length = 16
	edit.placeholder_text = "nickname"
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.add_theme_font_size_override("font_size", 36)
	edit.text = Game.last_nick()
	edit.text_changed.connect(_on_changed)
	edit.text_submitted.connect(_on_submit)
	add_child(edit)

	info = Label.new()
	info.position = Vector2(290, 360)
	info.size = Vector2(700, 120)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 24)
	add_child(info)

	start_btn = Button.new()
	start_btn.text = "MASUK"
	start_btn.position = Vector2(490, 500)
	start_btn.size = Vector2(300, 80)
	start_btn.add_theme_font_size_override("font_size", 32)
	start_btn.pressed.connect(_start)
	add_child(start_btn)

	var back := Button.new()
	back.text = "KEMBALI"
	back.position = Vector2(20, 20)
	back.size = Vector2(160, 60)
	back.add_theme_font_size_override("font_size", 22)
	back.pressed.connect(_back)
	add_child(back)
	_on_changed(edit.text)


func _label(t: String, pos: Vector2, fs: int, col: Color) -> void:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.size = Vector2(1280, fs + 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	add_child(l)


func _on_changed(t: String) -> void:
	var ok := Game._safe(t) != ""
	start_btn.disabled = not ok
	var d: Dictionary = Game.peek_profile(t) if ok else {}
	if d.is_empty():
		info.text = "Pemain baru. Koin mulai dari 0." if ok else "Pakai huruf atau angka."
	else:
		info.text = "Data ditemukan  |  LV %d\nShadowCoin %d   JouninCoin %d   KageCoin %d" % [int(d.get("xp", 0)) / Game.XP_PER_LEVEL, int(d.get("shadow", 0)), int(d.get("jounin", 0)), int(d.get("kage", 0))]


func _on_submit(_t: String) -> void:
	_start()


func _start() -> void:
	if Game._safe(edit.text) == "":
		return
	Game.login(edit.text)
	# level 0 / belum punya karakter: pilih 1 dari 3 dulu
	if Game.char_index_by_id(Game.char_id) < 0:
		get_tree().change_scene_to_file("res://modes/tower/char_select.tscn")
	else:
		get_tree().change_scene_to_file("res://modes/tower/tower_mode.tscn")


func _back() -> void:
	get_tree().change_scene_to_file("res://mode_select.tscn")
