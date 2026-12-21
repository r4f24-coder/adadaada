extends Control
## Layar masuk mode Lindungi Tower: isi nickname. Koin disimpan di folder user per nickname.

const Game = preload("res://scripts/game.gd")
const SkinScript = preload("res://scripts/skin_sprite.gd")

const HERO_ID := "naruto"   # satu-satunya karakter di mode survival

var edit: LineEdit
var info: Label
var start_btn: Button
var note: Label
var popup: Control
var code_edit: TextEdit
var popup_msg: Label
var pending_overwrite := false
var hero_skin = null
var hero_holder: Node2D = null


func _ready() -> void:
	size = Vector2(1280, 720)
	var bg := ColorRect.new()
	bg.color = Color("14182b")
	bg.size = Vector2(1280, 720)
	add_child(bg)

	_label("LINDUNGI TOWER", Vector2(0, 90), 56, Color.WHITE)
	_label("Masukkan nickname", Vector2(0, 200), 28, Color("ffd166"))
	_build_hero()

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

	var copy_btn := Button.new()
	copy_btn.text = "SALIN KODE SAVE"
	copy_btn.position = Vector2(290, 610)
	copy_btn.size = Vector2(320, 64)
	copy_btn.add_theme_font_size_override("font_size", 22)
	copy_btn.pressed.connect(_copy_code)
	add_child(copy_btn)
	var paste_btn := Button.new()
	paste_btn.text = "MASUKKAN KODE SAVE"
	paste_btn.position = Vector2(670, 610)
	paste_btn.size = Vector2(320, 64)
	paste_btn.add_theme_font_size_override("font_size", 22)
	paste_btn.pressed.connect(_open_popup)
	add_child(paste_btn)
	note = Label.new()
	note.position = Vector2(0, 580)
	note.size = Vector2(1280, 28)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 18)
	note.add_theme_color_override("font_color", Color("7bd88f"))
	add_child(note)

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
		info.text = "Data ditemukan  |  LV %d\nShadowCoin %d   JouninCoin %d   KageCoin %d" % [Game.level_of(int(d.get("xp", 0))), int(d.get("shadow", 0)), int(d.get("jounin", 0)), int(d.get("kage", 0))]


func _on_submit(_t: String) -> void:
	_start()


func _start() -> void:
	if Game._safe(edit.text) == "":
		return
	Game.login(edit.text)
	# survival hanya memakai satu karakter
	Game.char_id = HERO_ID
	Game.save_profile()
	get_tree().change_scene_to_file("res://modes/tower/tower_mode.tscn")


func _back() -> void:
	get_tree().change_scene_to_file("res://mode_select.tscn")


# ---------------------------------------------------------------- kode save

func _copy_code() -> void:
	var d: Dictionary = Game.peek_profile(edit.text)
	if d.is_empty():
		note.text = "Belum ada data untuk nickname ini"
		return
	d["nickname"] = edit.text.strip_edges()
	DisplayServer.clipboard_set(Game.make_code(d))
	note.text = "Kode save disalin. Simpan di catatan / chat."


func _open_popup() -> void:
	if popup != null:
		return
	pending_overwrite = false
	popup = Control.new()
	popup.size = Vector2(1280, 720)
	add_child(popup)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.8)
	dim.size = Vector2(1280, 720)
	popup.add_child(dim)
	var t := Label.new()
	t.text = "Tempel kode save di bawah"
	t.position = Vector2(0, 90)
	t.size = Vector2(1280, 40)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 30)
	popup.add_child(t)
	code_edit = TextEdit.new()
	code_edit.position = Vector2(240, 150)
	code_edit.size = Vector2(800, 220)
	code_edit.placeholder_text = "SB1-..."
	code_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	code_edit.add_theme_font_size_override("font_size", 20)
	popup.add_child(code_edit)
	popup_msg = Label.new()
	popup_msg.position = Vector2(140, 385)
	popup_msg.size = Vector2(1000, 60)
	popup_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	popup_msg.add_theme_font_size_override("font_size", 22)
	popup_msg.add_theme_color_override("font_color", Color("ffd166"))
	popup.add_child(popup_msg)
	_popup_button("TEMPEL", Vector2(240, 470), _paste_clip)
	_popup_button("PULIHKAN", Vector2(500, 470), _restore)
	_popup_button("BATAL", Vector2(760, 470), _close_popup)


func _popup_button(text: String, pos: Vector2, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(280, 70)
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(cb)
	popup.add_child(b)


func _paste_clip() -> void:
	code_edit.text = DisplayServer.clipboard_get()
	pending_overwrite = false
	popup_msg.text = "Kode ditempel. Tekan PULIHKAN."


func _restore() -> void:
	var d: Dictionary = Game.decode_code(code_edit.text)
	if d.is_empty():
		popup_msg.text = "Kode tidak valid (salah ketik atau terpotong). Salin ulang kodenya."
		pending_overwrite = false
		return
	var local: Dictionary = Game.peek_profile(str(d.nickname))
	if not local.is_empty() and int(local.get("xp", 0)) > int(d.xp) and not pending_overwrite:
		pending_overwrite = true
		popup_msg.text = "Data di HP ini lebih baru (LV %d). Tekan PULIHKAN lagi untuk menimpa." % Game.level_of(int(local.get("xp", 0)))
		return
	Game.import_profile(d)
	edit.text = str(d.nickname)
	_on_changed(edit.text)
	_close_popup()
	note.text = "Data %s dipulihkan (LV %d). Tekan MASUK." % [d.nickname, Game.level_of(int(d.xp))]


func _close_popup() -> void:
	if popup != null:
		popup.queue_free()
		popup = null


# ---------------------------------------------------------------- karakter

func _build_hero() -> void:
	var ci: int = Game.char_index_by_id(HERO_ID)
	if ci < 0:
		ci = 0
	var c: Dictionary = Game.chars()[ci]
	var panel := ColorRect.new()
	panel.color = Color(0, 0, 0, 0.35)
	panel.position = Vector2(60, 250)
	panel.size = Vector2(220, 300)
	add_child(panel)
	var s = SkinScript.new()
	if c.json != "" and s.setup(c.json):
		hero_holder = Node2D.new()
		hero_holder.position = Vector2(170, 440)
		add_child(hero_holder)
		hero_holder.add_child(s)
		hero_skin = s
	else:
		s.free()
		var sw := ColorRect.new()
		sw.color = c.color
		sw.position = Vector2(130, 340)
		sw.size = Vector2(80, 80)
		add_child(sw)
	var l := Label.new()
	l.text = str(c.name)
	l.position = Vector2(60, 480)
	l.size = Vector2(220, 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 28)
	add_child(l)


func _process(_delta: float) -> void:
	if hero_skin == null:
		return
	hero_skin.pose("idle", Time.get_ticks_msec() / 1000.0, -1.0, 1, false)
	if hero_skin.tex != null:
		var hh: float = hero_skin.tex.get_size().y * hero_skin.scale_f
		var k: float = clampf(190.0 / maxf(hh, 1.0), 0.2, 2.4)
		hero_holder.scale = Vector2(k, k)
