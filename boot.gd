extends Control
## Layar awal: memuat pembaruan (.pck) yang tersimpan, lalu mengecek pembaruan baru di GitHub Releases.
## Penting: skrip ini tidak boleh memuat resource game lain sebelum paket update dimuat.

# File pembaruan ada di cabang "updates" (alamat langsung, tanpa pengalihan; unduhan Releases gagal 404 di Godot)
const BASE_URL := "https://raw.githubusercontent.com/r4f24-coder/adadaada/updates/"
const PCK_CACHE := "user://update.pck"
const PCK_TMP := "user://update.pck.tmp"
const PART_TMP := "user://update.part.tmp"     # satu potongan paket yang sedang diunduh
const VER_CACHE := "user://update_build.txt"   # nomor build paket yang tersimpan
const BAD_CACHE := "user://update_bad.txt"     # nomor build paket yang bikin game gagal buka
const PENDING := "user://boot_pending"         # ada = boot terakhir belum sampai menu (mode aman)
const STATUS := "user://update_status.txt"      # hasil pembaruan terakhir (dibaca layar menu)
const SIG_CACHE := "user://update.sig"          # tanda tangan paket yang tersimpan (base64)
# Kunci PUBLIK untuk memeriksa tanda tangan update. Kunci privatnya hanya ada di rahasia GitHub Actions (UPDATE_SIGN_KEY).
const UPDATE_PUBLIC_KEY := """-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAqs3P7GaTn8lh4PH5KjFF
lRwrPi8BrTfodxvII1HdjJqS8Sloglyi8Whb7pPYcXk7Kw4egQ0XWuKi1iSiVD5j
SC060j4FiZdVb7K9opWePjs3VWHjr1NguHs5pK3zdQsoEuAmXPNA3JTwRkiPWUf9
bLfKDko5KxmVACoe+WNiPzhnMsP9CTKV0V45hiZvx5zDbvF1i9++GpBj0Rvg4J5k
L+dwvkIQA98qa0j4/XQVDzD3H8O2vWJShfp4JrRCokEhER6xLChkLADukNY/TX7r
uMZXBcKd2cy17uIl5zra2eiaOtp9GuhqzmCSpuMAt4Ik2o9ktlz5Ydpoe52WyjU/
IFCDEdTG8edwtwp3iJrcUakOXDhErfyNmjSJx9ls+1tVV1g/mdYL56dwJmeO4PIR
1f9q4IVwQC5e4qRFTAqbcX7A2TBRBY59ZIPpK1S8W08c4zuR6m8hgOVaC4xDahpq
Ag8cgOWvzB+2xEt3HxVXkZcDUxjBzp2fVKr2JVa+/mSPAgMBAAE=
-----END PUBLIC KEY-----
"""
const NEXT_SCENE := "res://mode_select.tscn"

var label: Label
var http: HTTPRequest
var stage := ""
var remote := {}
var apk_build := 0
var tries := 0      # percobaan unduh ulang bila sha256 tidak cocok
var part_idx := 0   # potongan paket yang sedang diunduh (paket besar dipecah supaya tiap berkas < batas GitHub 100 MB)
var status_text := ""
var hold := 0.0     # tahan layar boot agar pesan sempat terbaca
var lines: Array = []   # riwayat pesan boot ini (juga disimpan ke user://update.log)
var waiting := false
var wait_left := 0.0
var tapped := false
const LOG := "user://update.log"


func _ready() -> void:
	size = Vector2(1280, 720)
	var bg := ColorRect.new()
	bg.color = Color("14182b")
	bg.size = Vector2(1280, 720)
	add_child(bg)
	label = Label.new()
	label.position = Vector2(40, 200)
	label.size = Vector2(1200, 400)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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
	if http.request(BASE_URL + "build_info_remote.json?t=%d" % int(Time.get_unix_time_from_system())) != OK:
		_next()


## Alamat paket. Bila info versi menyertakan "commit", pakai alamat terkunci ke commit itu (isinya tidak bisa berubah
## di tengah penerbitan). Jika tidak, alamat cabang dengan penanda build.
func _pck_url() -> String:
	var c := str(remote.get("commit", ""))
	var u := BASE_URL + "update.pck?b=%d" % int(remote.get("build", 0))
	if c != "":
		u = "https://raw.githubusercontent.com/r4f24-coder/adadaada/%s/update.pck" % c
	if tries > 0:
		u += ("&" if "?" in u else "?") + "r=%d" % tries
	return u


## Alamat satu potongan paket (update.pck.partNN), terkunci ke commit yang sama.
func _part_url(i: int) -> String:
	var c := str(remote.get("commit", ""))
	var base: String = BASE_URL if c == "" else "https://raw.githubusercontent.com/r4f24-coder/adadaada/%s/" % c
	var u := "%supdate.pck.part%02d" % [base, i]
	if tries > 0:
		u += "?r=%d" % tries
	return u


## Mulai (atau ulangi) unduhan paket. Paket besar dipecah jadi beberapa potongan (info "parts"), yang disambung di sini.
func _start_download() -> bool:
	http.timeout = 120.0
	if int(remote.get("parts", 0)) > 1:
		_remove(PCK_TMP)
		part_idx = 0
		stage = "part"
		return _request_part()
	stage = "download"
	http.download_file = PCK_TMP
	return http.request(_pck_url()) == OK


func _request_part() -> bool:
	_remove(PART_TMP)
	http.download_file = PART_TMP
	return http.request(_part_url(part_idx)) == OK


## Sambung potongan yang baru diunduh ke PCK_TMP (dibaca per 4 MB agar hemat memori).
func _append_part() -> bool:
	var src := FileAccess.open(PART_TMP, FileAccess.READ)
	if src == null:
		return false
	var dst := FileAccess.open(PCK_TMP, FileAccess.READ_WRITE if FileAccess.file_exists(PCK_TMP) else FileAccess.WRITE)
	if dst == null:
		return false
	dst.seek_end()
	var left: int = src.get_length()
	while left > 0:
		var n: int = mini(left, 4 * 1024 * 1024)
		dst.store_buffer(src.get_buffer(n))
		left -= n
	dst.close()
	src.close()
	_remove(PART_TMP)
	return true


func _status(t: String, wait: float = 0.0) -> void:
	status_text = t
	lines.append(t)
	label.text = "\n".join(lines)
	_write(STATUS, t)
	_write(LOG, "\n".join(lines))
	hold = maxf(hold, wait)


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


## Periksa tanda tangan RSA-SHA256 atas teks "<build>:<sha256 paket>". Tanpa tanda tangan sah, paket tidak dipakai.
func _sig_ok(build: int, sha: String, sig_b64: String) -> bool:
	if sig_b64 == "" or sha == "":
		return false
	var key := CryptoKey.new()
	if key.load_from_string(UPDATE_PUBLIC_KEY, true) != OK:
		return false
	var sig: PackedByteArray = Marshalls.base64_to_raw(sig_b64)
	if sig.is_empty():
		return false
	var msg := "%d:%s" % [build, sha]
	return Crypto.new().verify(HashingContext.HASH_SHA256, msg.sha256_buffer(), sig, key)


func _discard_patch(mark_bad: bool) -> void:
	if mark_bad:
		_write(BAD_CACHE, str(_read_int(VER_CACHE)))
	_remove(PCK_CACHE)
	_remove(VER_CACHE)
	_remove(SIG_CACHE)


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
	var cached_sig: String = FileAccess.get_file_as_string(SIG_CACHE) if FileAccess.file_exists(SIG_CACHE) else ""
	if not _sig_ok(_read_int(VER_CACHE), FileAccess.get_sha256(PCK_CACHE), cached_sig):
		_discard_patch(false)   # paket tersimpan tidak bertanda tangan sah (mis. dari sebelum fitur ini): buang
		_status("Paket tersimpan tidak bertanda tangan sah (dibuang)", 2.0)
		return
	_write(PENDING, "1")
	if not ProjectSettings.load_resource_pack(PCK_CACHE, true):
		_discard_patch(true)
		_remove(PENDING)
		_status("Pembaruan tersimpan gagal dimuat (dibuang)", 2.0)
		return
	var now := _read_build("res://build_info.json")
	_status("Pembaruan aktif: build %d (APK build %d)" % [now, apk_build])


func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		if stage == "part" and tries < 2:
			tries += 1
			_status("Potongan %d gagal diunduh, mengulang (%d)..." % [part_idx + 1, tries])
			if _start_download():
				return
		_status("Cek pembaruan gagal (hasil %d, kode %d, tahap %s)" % [result, code, stage], 1.5)
		_next()
		return
	if stage == "version":
		var d = JSON.parse_string(body.get_string_from_utf8())
		if typeof(d) != TYPE_DICTIONARY:
			_status("Data versi di server tidak terbaca", 1.5)
			_next()
			return
		remote = d
		var current := _read_build("res://build_info.json")  # build yang sedang berjalan (APK atau paket)
		var rb := int(d.get("build", 0))
		if rb > current and rb > _read_int(BAD_CACHE):
			if not _start_download():
				_status("Gagal memulai unduhan", 1.5)
				_next()
		else:
			if not status_text.begins_with("Pembaruan aktif"):
				_status("Sudah versi terbaru (build %d)" % current)
			_next()
	elif stage == "part":
		if not _append_part():
			_remove(PCK_TMP)
			_status("Gagal menyambung potongan paket", 2.0)
			_next()
			return
		part_idx += 1
		if part_idx < int(remote.get("parts", 0)):
			if not _request_part():
				_remove(PCK_TMP)
				_status("Gagal memulai unduhan potongan %d" % (part_idx + 1), 2.0)
				_next()
			return
		stage = "download"
		_install_download()
	elif stage == "download":
		_install_download()


func _install_download() -> void:
	var want := str(remote.get("sha256", ""))
	var got := FileAccess.get_sha256(PCK_TMP) if FileAccess.file_exists(PCK_TMP) else ""
	if want == "" or got != want:
		_remove(PCK_TMP)
		if tries < 2:
			# bisa terjadi bila build baru sedang diterbitkan: coba unduh ulang
			tries += 1
			_status("Unduhan tidak cocok, mencoba lagi (%d)..." % tries)
			if _start_download():
				return
		_status("Unduhan rusak (sha256 tidak cocok), dilewati", 2.0)
		_next()
		return
	if not _sig_ok(int(remote.get("build", 0)), got, str(remote.get("sig", ""))):
		_remove(PCK_TMP)
		_status("Tanda tangan pembaruan tidak sah, pembaruan DITOLAK", 3.0)
		_next()
		return
	_remove(PCK_CACHE)
	var err := DirAccess.rename_absolute(PCK_TMP, PCK_CACHE)
	if err != OK:
		err = DirAccess.copy_absolute(PCK_TMP, PCK_CACHE)
		_remove(PCK_TMP)
	if err != OK or not FileAccess.file_exists(PCK_CACHE):
		_status("Gagal menyimpan paket (kode %d)" % err, 2.0)
		_next()
		return
	var want_build := int(remote.get("build", 0))
	_write(VER_CACHE, str(want_build))
	_write(SIG_CACHE, str(remote.get("sig", "")))
	_write(PENDING, "1")
	if not ProjectSettings.load_resource_pack(PCK_CACHE, true):
		_discard_patch(false)
		_remove(PENDING)
		_status("Paket diunduh tetapi gagal dimuat", 2.5)
		_next()
		return
	var now := _read_build("res://build_info.json")
	if now == want_build:
		_status("Pembaruan terpasang: build %d" % now, 1.2)
	else:
		_status("Paket dimuat tetapi isi tidak berganti (build %d, seharusnya %d)" % [now, want_build], 3.0)
	_next()


func _process(delta: float) -> void:
	if (stage == "download" or stage == "part") and http != null:
		var total := http.get_body_size()
		var got := http.get_downloaded_bytes()
		var parts := int(remote.get("parts", 0))
		var tag := " (bagian %d/%d)" % [part_idx + 1, parts] if stage == "part" else ""
		label.text = "\n".join(lines) + "\nMengunduh pembaruan%s... %d%%" % [tag, (int(100.0 * got / total) if total > 0 else 0)]
	if waiting:
		wait_left -= delta
		if tapped or wait_left <= 0.0:
			waiting = false
			get_tree().change_scene_to_file.call_deferred(NEXT_SCENE)


func _input(e: InputEvent) -> void:
	if waiting and ((e is InputEventScreenTouch and e.pressed) or (e is InputEventKey and e.pressed) or (e is InputEventMouseButton and e.pressed)):
		tapped = true


func _next() -> void:
	stage = ""
	if hold > 0.0:
		# pesan penting: tahan lama dan tunggu sentuhan agar sempat dibaca
		label.text = "\n".join(lines) + "\n\n(sentuh layar untuk lanjut)"
		waiting = true
		wait_left = maxf(hold * 4.0, 8.0)
	else:
		get_tree().change_scene_to_file.call_deferred(NEXT_SCENE)
