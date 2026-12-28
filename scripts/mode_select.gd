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

	var t := TextureRect.new()   # logo banner (pengganti tulisan judul)
	t.texture = load("res://assets/brand/banner.png")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.position = Vector2(300, 30)
	t.size = Vector2(680, 275)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(t)

	_btn("1 vs 1", Vector2(190, 330), "res://menu.tscn")
	_btn("SURVIVAL", Vector2(510, 330), "res://modes/tower/nickname.tscn")
	_btn("LATIHAN", Vector2(830, 330), "res://modes/training/training.tscn")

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
	if not OS.has_feature("web"):   # versi browser selalu memuat build terbaru; tidak ada OTA
		_build_update_ui(build)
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
	h.text = "1 vs 1: lawan CPU, tim 3 karakter      SURVIVAL: lindungi tower   LATIHAN: musuh diam"
	h.position = Vector2(0, 520)
	h.size = Vector2(1280, 40)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 22)
	h.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	add_child(h)


# ---------------------------------------------------------------- cek update manual
const BASE_URL := "https://raw.githubusercontent.com/r4f24-coder/adadaada/updates/"
const PCK_CACHE := "user://update.pck"
const PCK_TMP := "user://update.pck.tmp"
const VER_CACHE := "user://update_build.txt"

var upd_btn: Button
var upd_label: Label
var upd_http: HTTPRequest
var upd_stage := ""
var upd_remote := {}
var upd_tries := 0
var upd_build := 0


func _build_update_ui(current: int) -> void:
	upd_build = current
	upd_btn = Button.new()
	upd_btn.text = "CEK UPDATE"
	upd_btn.position = Vector2(1000, 20)
	upd_btn.size = Vector2(260, 70)
	upd_btn.add_theme_font_size_override("font_size", 26)
	upd_btn.pressed.connect(_upd_check)
	add_child(upd_btn)
	upd_label = Label.new()
	upd_label.position = Vector2(990, 96)   # di kanan logo, di atas tombol mode
	upd_label.size = Vector2(270, 220)
	upd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	upd_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	upd_label.add_theme_font_size_override("font_size", 20)
	upd_label.add_theme_color_override("font_color", Color("ffe27a"))
	upd_label.add_theme_color_override("font_outline_color", Color.BLACK)
	upd_label.add_theme_constant_override("outline_size", 5)
	add_child(upd_label)
	upd_http = HTTPRequest.new()
	upd_http.timeout = 15.0
	add_child(upd_http)
	upd_http.request_completed.connect(_upd_done)


func _upd_check() -> void:
	if upd_stage != "":
		return
	upd_tries = 0
	upd_stage = "version"
	upd_btn.disabled = true
	upd_label.text = "Memeriksa versi terbaru..."
	upd_http.timeout = 15.0
	upd_http.download_file = ""
	if upd_http.request(BASE_URL + "build_info_remote.json?t=%d" % int(Time.get_unix_time_from_system())) != OK:
		_upd_end("Gagal memulai pengecekan")


func _upd_end(msg: String) -> void:
	upd_stage = ""
	upd_btn.disabled = false
	upd_label.text = msg


func _upd_url() -> String:
	var c: String = str(upd_remote.get("commit", ""))
	var u: String = BASE_URL + "update.pck?b=%d" % int(upd_remote.get("build", 0))
	if c != "":
		u = "https://raw.githubusercontent.com/r4f24-coder/adadaada/%s/update.pck" % c
	if upd_tries > 0:
		u += ("&" if "?" in u else "?") + "r=%d" % upd_tries
	return u


func _upd_done(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_upd_end("Gagal (hasil %d, kode %d). Cek koneksi internet." % [result, code])
		return
	if upd_stage == "version":
		var d = JSON.parse_string(body.get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			_upd_end("Data versi di server tidak terbaca")
			return
		upd_remote = d
		var rb: int = int(d.get("build", 0))
		var saved: int = 0
		if FileAccess.file_exists(VER_CACHE):
			saved = int(FileAccess.get_file_as_string(VER_CACHE).strip_edges())
		if rb <= upd_build:
			_upd_end("Sudah versi terbaru (build %d)" % upd_build)
		elif rb <= saved:
			_upd_end("Build %d sudah diunduh. TUTUP game lalu buka lagi untuk memakainya." % rb)
		else:
			upd_label.text = "Mengunduh build %d..." % rb
			upd_stage = "download"
			upd_http.timeout = 120.0
			upd_http.download_file = PCK_TMP
			if upd_http.request(_upd_url()) != OK:
				_upd_end("Gagal memulai unduhan")
	elif upd_stage == "download":
		_upd_install()


func _upd_install() -> void:
	var want: String = str(upd_remote.get("sha256", ""))
	var got: String = FileAccess.get_sha256(PCK_TMP) if FileAccess.file_exists(PCK_TMP) else ""
	if want == "" or got != want:
		DirAccess.remove_absolute(PCK_TMP)
		if upd_tries < 2:
			upd_tries += 1
			upd_label.text = "Unduhan tidak cocok, mencoba lagi (%d)..." % upd_tries
			upd_http.download_file = PCK_TMP
			if upd_http.request(_upd_url()) == OK:
				return
		_upd_end("Unduhan rusak (sha256 tidak cocok). Coba lagi sebentar lagi.")
		return
	if FileAccess.file_exists(PCK_CACHE):
		DirAccess.remove_absolute(PCK_CACHE)
	var err: int = DirAccess.rename_absolute(PCK_TMP, PCK_CACHE)
	if err != OK:
		err = DirAccess.copy_absolute(PCK_TMP, PCK_CACHE)
		DirAccess.remove_absolute(PCK_TMP)
	if err != OK or not FileAccess.file_exists(PCK_CACHE):
		_upd_end("Gagal menyimpan paket (kode %d)" % err)
		return
	var f := FileAccess.open(VER_CACHE, FileAccess.WRITE)
	if f != null:
		f.store_string(str(int(upd_remote.get("build", 0))))
		f.close()
	# simpan tanda tangan agar boot.gd mau memuat paket ini saat game dibuka lagi
	var fs := FileAccess.open("user://update.sig", FileAccess.WRITE)
	if fs != null:
		fs.store_string(str(upd_remote.get("sig", "")))
		fs.close()
	if FileAccess.file_exists("user://update_bad.txt"):
		DirAccess.remove_absolute("user://update_bad.txt")
	_upd_end("Build %d terpasang! TUTUP game sepenuhnya lalu buka lagi." % int(upd_remote.get("build", 0)))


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
