extends Control
## Layar awal: pilih mode 1 vs 1 atau Survival.


func _ready() -> void:
	# sampai di menu = boot berhasil (hapus penanda mode aman pembaruan)
	if FileAccess.file_exists("user://boot_pending"):
		DirAccess.remove_absolute("user://boot_pending")
	size = Vector2(1280, 720)
	var bg := ColorRect.new()
	bg.color = Color("14182b")
	bg.size = Vector2(1280, 720)
	add_child(bg)

	var t := Label.new()
	t.text = "SHADOW BRAWL"
	t.position = Vector2(0, 120)
	t.size = Vector2(1280, 90)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 72)
	add_child(t)

	_btn("1 vs 1", Vector2(340, 330), "res://menu.tscn")
	_btn("SURVIVAL", Vector2(680, 330), "res://modes/tower/nickname.tscn")

	# info versi (bantu memastikan pembaruan aktif): nomor build yang berjalan + hasil pembaruan terakhir
	var build := 0
	if FileAccess.file_exists("res://build_info.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://build_info.json"))
		if typeof(d) == TYPE_DICTIONARY:
			build = int(d.get("build", 0))
	var info := Label.new()
	var st := ""
	if FileAccess.file_exists("user://update.log"):
		st = FileAccess.get_file_as_string("user://update.log")
	elif FileAccess.file_exists("user://update_status.txt"):
		st = FileAccess.get_file_as_string("user://update_status.txt")
	info.text = "Build %d\n%s" % [build, st]
	info.position = Vector2(12, 560)
	info.size = Vector2(900, 150)
	info.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 20)
	info.add_theme_color_override("font_color", Color("ffe27a"))
	info.add_theme_color_override("font_outline_color", Color.BLACK)
	info.add_theme_constant_override("outline_size", 5)
	add_child(info)

	var h := Label.new()
	h.text = "1 vs 1: lawan CPU, tim 3 karakter      SURVIVAL: lindungi tower, naik level"
	h.position = Vector2(0, 520)
	h.size = Vector2(1280, 40)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 22)
	h.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	add_child(h)


func _btn(text: String, pos: Vector2, scene: String) -> void:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(260, 140)
	b.add_theme_font_size_override("font_size", 36)
	b.pressed.connect(_go.bind(scene))
	add_child(b)


func _go(scene: String) -> void:
	get_tree().change_scene_to_file(scene)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().quit()
