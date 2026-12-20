extends Control
## Layar awal: memuat pembaruan (.pck) yang tersimpan, lalu mengecek pembaruan baru di GitHub Releases.
## Penting: skrip ini tidak boleh memuat resource game lain sebelum paket update dimuat.

const BASE_URL := "https://github.com/r4f24-coder/adadaada/releases/download/latest/"
const PCK_CACHE := "user://update.pck"
const PCK_TMP := "user://update.pck.tmp"
const VER_CACHE := "user://update_build.txt"   # nomor build paket yang tersimpan
const BAD_CACHE := "user://update_bad.txt"     # nomor build paket yang bikin game gagal buka
const PENDING := "user://boot_pending"         # ada = boot terakhir belum sampai menu (mode aman)
const NEXT_SCENE := "res://mode_select.tscn"

var label: Label
var http: HTTPRequest
var stage := ""
var remote := {}
var apk_build := 0


func _ready() -> void:
	size = Vector2(1280, 720)
	var bg := ColorRect.new()
	bg.color = Color("14182b")
	bg.size = Vector2(1280, 720)
	add_child(bg)
	label = Label.new()
	label.position = Vector2(0, 320)
	label.size = Vector2(1280, 60)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 28)
	label.text = "Memuat..."
	add_child(label)

	apk_build = _read_build("res://build_info.json")  # build bawaan APK (sebelum paket dimuat)
	_load_cached_patch()

	if not _online_allowed():
		_next()
		return
	http = HTTPRequest.new()
	http.timeout = 10.0
	add_child(http)
	http.request_completed.connect(_on_done)
	stage = "version"
	label.text = "Memeriksa pembaruan..."
	if http.request(BASE_URL + "build_info_remote.json") != OK:
		_next()


func _online_allowed() -> bool:
	return true


func _read_build(path: String) -> int:
	if not FileAccess.file_exists(path):
		return 0
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) == TYPE_DICTIONARY:
		return int(d.get("build", 0))
	return 0


func _read_int(path: String) -> int:
	if FileAccess.file_exists(path):
		return int(FileAccess.get_file_as_string(path).strip_edges())
	return 0


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func _discard_patch(mark_bad: bool) -> void:
	if mark_bad:
		_write(BAD_CACHE, str(_read_int(VER_CACHE)))
	_remove(PCK_CACHE)
	_remove(VER_CACHE)


## Muat paket update tersimpan, kecuali: lebih tua dari APK, atau boot sebelumnya gagal (mode aman).
func _load_cached_patch() -> void:
	if not FileAccess.file_exists(PCK_CACHE):
		return
	if FileAccess.file_exists(PENDING):
		_discard_patch(true)   # pembaruan terakhir membuat game gagal sampai menu -> buang
		_remove(PENDING)
		return
	if _read_int(VER_CACHE) <= apk_build:
		_discard_patch(false)  # APK baru sudah lebih baru dari paket lama
		return
	_write(PENDING, "1")
	if not ProjectSettings.load_resource_pack(PCK_CACHE, true):
		_discard_patch(true)
		_remove(PENDING)


func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_next()
		return
	if stage == "version":
		var d = JSON.parse_string(body.get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			_next()
			return
		remote = d
		var current := _read_build("res://build_info.json")  # build yang sedang berjalan (APK atau paket)
		var rb := int(d.get("build", 0))
		if rb > current and rb > _read_int(BAD_CACHE):
			stage = "download"
			http.timeout = 120.0
			http.download_file = PCK_TMP
			if http.request(BASE_URL + "update.pck") != OK:
				_next()
		else:
			_next()
	elif stage == "download":
		_install_download()


func _install_download() -> void:
	var want := str(remote.get("sha256", ""))
	if want == "" or FileAccess.get_sha256(PCK_TMP) != want:
		_remove(PCK_TMP)   # unduhan rusak / tidak cocok: abaikan
		_next()
		return
	_remove(PCK_CACHE)
	DirAccess.rename_absolute(PCK_TMP, PCK_CACHE)
	_write(VER_CACHE, str(int(remote.get("build", 0))))
	_write(PENDING, "1")
	if not ProjectSettings.load_resource_pack(PCK_CACHE, true):
		_discard_patch(true)
		_remove(PENDING)
	_next()


func _process(_delta: float) -> void:
	if stage == "download" and http != null:
		var total := http.get_body_size()
		var got := http.get_downloaded_bytes()
		label.text = "Mengunduh pembaruan... %d%%" % (int(100.0 * got / total) if total > 0 else 0)


func _next() -> void:
	stage = ""
	label.text = "Memuat..."
	get_tree().change_scene_to_file.call_deferred(NEXT_SCENE)
