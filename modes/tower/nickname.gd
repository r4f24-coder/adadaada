extends Control
## Layar masuk mode Lindungi Tower: isi nickname. Koin disimpan di folder user per nickname.

const Game = preload("res://scripts/game.gd")


var edit: LineEdit
var info: Label
var start_btn: Button
var note: Label
var popup: Control
var code_edit: TextEdit
var popup_msg: Label
var pending_overwrite := false
var pass_edit: LineEdit
var pass2_edit: LineEdit
var head: Label
var switch_btn: Button
var reg_mode := false
var busy := false


func _ready() -> void:
	size = Vector2(1280, 720)
	var bg := ColorRect.new()
	bg.color = Color("14182b")
	bg.size = Vector2(1280, 720)
	add_child(bg)

	_label("LINDUNGI TOWER", Vector2(0, 90), 56, Color.WHITE)
	head = _label("Masukkan nickname", Vector2(0, 200), 28, Color("ffd166"))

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
	if Game.server_on():
		_server_layout(copy_btn, paste_btn)


func _server_layout(copy_btn: Button, paste_btn: Button) -> void:
	# mode server: layar MASUK dan layar DAFTAR terpisah; kode save lokal dimatikan (data resmi ada di server)
	copy_btn.visible = false
	paste_btn.visible = false
	info.visible = false
	pass_edit = _pass_field("password (min 6)")
	pass_edit.text_submitted.connect(func(_t): _online_action())
	pass2_edit = _pass_field("ulangi password")
	pass2_edit.text_submitted.connect(func(_t): _online_action())
	switch_btn = Button.new()
	switch_btn.size = Vector2(420, 52)
	switch_btn.add_theme_font_size_override("font_size", 22)
	switch_btn.pressed.connect(func(): _set_mode(not reg_mode))
	add_child(switch_btn)
	_set_mode(false)


func _pass_field(hint: String) -> LineEdit:
	var e := LineEdit.new()
	e.size = Vector2(500, 64)
	e.secret = true
	e.max_length = 64
	e.placeholder_text = hint
	e.alignment = HORIZONTAL_ALIGNMENT_CENTER
	e.add_theme_font_size_override("font_size", 28)
	add_child(e)
	return e


## Susun ulang layar: reg=false -> MASUK (nickname + password), reg=true -> DAFTAR (nickname + password + ulangi).
func _set_mode(reg: bool) -> void:
	reg_mode = reg
	note.text = ""
	pass_edit.text = ""
	pass2_edit.text = ""
	pass2_edit.visible = reg
	if reg:
		head.text = "DAFTAR AKUN BARU"
		edit.position = Vector2(390, 250)
		pass_edit.position = Vector2(390, 335)
		pass2_edit.position = Vector2(390, 410)
		start_btn.text = "DAFTAR"
		start_btn.position = Vector2(490, 495)
		note.position = Vector2(0, 578)
		switch_btn.text = "Sudah punya akun? MASUK"
		switch_btn.position = Vector2(430, 625)
	else:
		head.text = "MASUK"
		edit.position = Vector2(390, 260)
		pass_edit.position = Vector2(390, 360)
		start_btn.text = "MASUK"
		start_btn.position = Vector2(490, 460)
		note.position = Vector2(0, 552)
		switch_btn.text = "Belum punya akun? DAFTAR"
		switch_btn.position = Vector2(430, 600)
	start_btn.size = Vector2(300, 80)
	edit.size = Vector2(500, 80)


func _label(t: String, pos: Vector2, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.position = pos
	l.size = Vector2(1280, fs + 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	add_child(l)
	return l


## Keyboard layar di browser HP mengisi kolom tanpa mengirim text_changed, sehingga tombol MASUK/DAFTAR tetap mati.
## Di web, isi kolom nickname dicek tiap frame.
var seen_nick := ""


func _process(_delta: float) -> void:
	if OS.has_feature("web") and edit != null and edit.text != seen_nick:
		seen_nick = edit.text
		_on_changed(seen_nick)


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
	if Game.server_on():
		_online_action()
		return
	Game.login(edit.text)
	# survival hanya memakai satu karakter
	Game.char_id = str(Game.guards[0])   # karakter yang dikendalikan = penjaga slot 1
	Game.save_profile()
	get_tree().change_scene_to_file("res://modes/tower/tower_mode.tscn")


func _online_action() -> void:
	if busy:
		return
	note.add_theme_color_override("font_color", Color("ff9f9f"))
	if Game._safe(edit.text) == "":
		note.text = "Nickname: pakai huruf, angka, atau _ (3-16 karakter)"
		return
	if pass_edit.text.length() < 6:
		note.text = "Password minimal 6 karakter"
		return
	if reg_mode and pass_edit.text != pass2_edit.text:
		note.text = "Password dan ulangi password tidak sama"
		return
	busy = true
	note.add_theme_color_override("font_color", Color("ffd166"))
	note.text = "Mendaftar..." if reg_mode else "Menghubungi server..."
	var d: Dictionary
	if reg_mode:
		d = await Game.api().register(edit.text.strip_edges(), pass_edit.text)
	else:
		d = await Game.api().login(edit.text.strip_edges(), pass_edit.text)
	busy = false
	_online_done(d)


func _online_done(d: Dictionary) -> void:
	if not bool(d.get("ok", false)):
		note.add_theme_color_override("font_color", Color("ff9f9f"))
		note.text = str(d.get("reason", "gagal"))
		return
	var prof: Dictionary = d["profile"]
	Game.import_profile(prof)   # simpan salinan data resmi dari server di HP ini
	Game.login(str(prof.get("nickname", edit.text)))
	Game.char_id = str(Game.guards[0])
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
	code_edit.placeholder_text = "SB2-..."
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
