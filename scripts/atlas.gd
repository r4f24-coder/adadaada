extends RefCounted
## Pembaca atlas format TexturePacker/cocos2d (.plist + .png).
## Mendukung frame yang diputar, trimming (sourceColorRect) dan ukuran asli (sourceSize).
## Setiap frame dikembalikan sebagai tekstur berukuran sourceSize, jadi semua frame
## satu animasi sudah sejajar tanpa perlu menghitung offset lagi.

# Frame yang "rotated" disimpan di sheet dalam keadaan diputar 90 derajat.
# Default: dikembalikan dengan putaran berlawanan arah jarum jam.
# Jika sprite terlihat miring, set "rotate_back": "cw" di file skin .json.
var rotate_cw := false
var error := ""

var frames := {}   # nama -> {rect, rotated, src_pos, src_size, sheet}
var images := []   # Image per sheet
var cache := {}    # nama -> Texture2D
var _num_re := RegEx.new()


func _init() -> void:
	_num_re.compile("-?\\d+(?:\\.\\d+)?")


func load_sheet(plist_path: String, png_path: String = "") -> bool:
	if not FileAccess.file_exists(plist_path):
		return _fail("plist tidak ditemukan: " + plist_path)
	var root = _parse(FileAccess.get_file_as_string(plist_path))
	if typeof(root) != TYPE_DICTIONARY or not root.has("frames"):
		return _fail("format plist tidak dikenali: " + plist_path)

	if png_path == "":
		var tex_name := plist_path.get_file().get_basename() + ".png"
		if root.has("metadata") and typeof(root["metadata"]) == TYPE_DICTIONARY:
			tex_name = str(root["metadata"].get("textureFileName", tex_name))
		png_path = plist_path.get_base_dir().path_join(tex_name)

	var tex = load(png_path)
	if tex == null or not (tex is Texture2D):
		return _fail("gambar atlas tidak ditemukan/ter-import: " + png_path)
	var img: Image = tex.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)

	var sheet := images.size()
	images.append(img)

	var fdict: Dictionary = root["frames"]
	for fname in fdict:
		var d: Dictionary = fdict[fname]
		var fr := _nums(str(d.get("frame", "")))
		var ss := _nums(str(d.get("sourceSize", "")))
		if fr.size() < 4 or ss.size() < 2:
			continue
		var sc := _nums(str(d.get("sourceColorRect", "")))
		if sc.size() < 4:
			sc = [0, 0, fr[2], fr[3]]
		# Geser tambahan dari "offset" plist di luar trimming (titik asal karakter di dalam kanvas).
		# Trimming biasa sudah ditangani sourceColorRect; selisihnya = geser khusus frame ini.
		var of := _nums(str(d.get("offset", "{0,0}")))
		var extra := Vector2.ZERO
		if of.size() >= 2:
			var exp_x: float = (sc[0] + sc[2] / 2.0) - ss[0] / 2.0
			var exp_y: float = ss[1] / 2.0 - (sc[1] + sc[3] / 2.0)  # y ke atas
			extra = Vector2(of[0] - exp_x, -(of[1] - exp_y))        # y ke bawah (layar)
			if absf(extra.x) < 0.01 and absf(extra.y) < 0.01:
				extra = Vector2.ZERO
		frames[str(fname)] = {
			"extra": extra,
			"rect": Rect2i(int(fr[0]), int(fr[1]), int(fr[2]), int(fr[3])),
			"rotated": bool(d.get("rotated", false)),
			"src_pos": Vector2i(int(sc[0]), int(sc[1])),
			"src_size": Vector2i(int(ss[0]), int(ss[1])),
			"sheet": sheet,
		}
	if frames.is_empty():
		return _fail("plist terbaca tetapi tidak ada frame: " + plist_path)
	return true


func _fail(msg: String) -> bool:
	error = msg
	push_warning("Skin: " + msg)
	return false


func has_frame(fname: String) -> bool:
	return frames.has(fname)


func names_with_prefix(prefix: String) -> Array:
	var out := []
	for n in frames:
		if String(n).begins_with(prefix):
			out.append(String(n))
	out.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return out


## Geser tambahan frame (layar: x kanan, y bawah, dalam piksel gambar); nol bila tidak ada.
func get_extra(fname: String) -> Vector2:
	if frames.has(fname):
		return frames[fname].extra
	return Vector2.ZERO


## Tinggi kanvas sumber sebuah frame.
func source_height(fname: String) -> float:
	if frames.has(fname):
		return float(frames[fname].src_size.y)
	return 0.0


func get_texture(fname: String) -> Texture2D:
	if cache.has(fname):
		return cache[fname]
	if not frames.has(fname):
		return null
	var f: Dictionary = frames[fname]
	var r: Rect2i = f.rect
	var sz: Vector2i = r.size
	if f.rotated:
		sz = Vector2i(r.size.y, r.size.x)  # luas di sheet tertukar
	var img: Image = images[f.sheet]
	var area := Rect2i(r.position, sz).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	if area.size.x <= 0 or area.size.y <= 0:
		return null
	var region := img.get_region(area)
	if f.rotated:
		region.rotate_90(CLOCKWISE if rotate_cw else COUNTERCLOCKWISE)

	var ssz: Vector2i = f.src_size
	var out := Image.create(maxi(ssz.x, 1), maxi(ssz.y, 1), false, Image.FORMAT_RGBA8)
	out.blit_rect(region, Rect2i(Vector2i.ZERO, region.get_size()), f.src_pos)
	var t := ImageTexture.create_from_image(out)
	cache[fname] = t
	return t


# ---------------------------------------------------------------- plist parser

func _nums(s: String) -> Array:
	var out := []
	for m in _num_re.search_all(s):
		out.append(float(m.get_string()))
	return out


func _parse(text: String):
	var xml := XMLParser.new()
	if xml.open_buffer(text.to_utf8_buffer()) != OK:
		return null
	var tokens := []
	var want := ""
	while xml.read() == OK:
		match xml.get_node_type():
			XMLParser.NODE_ELEMENT:
				var n := xml.get_node_name()
				if n in ["key", "string", "integer", "real"]:
					want = n
				elif n in ["dict", "array", "true", "false"]:
					tokens.append([n])
			XMLParser.NODE_ELEMENT_END:
				var n2 := xml.get_node_name()
				if want != "":
					tokens.append([want, ""])  # elemen teks kosong
					want = ""
				if n2 in ["dict", "array"]:
					tokens.append(["/" + n2])
			XMLParser.NODE_TEXT:
				if want != "":
					tokens.append([want, xml.get_node_data().strip_edges()])
					want = ""
	if tokens.is_empty():
		return null
	return _value(tokens, [0])


func _value(tokens: Array, i: Array):
	if i[0] >= tokens.size():
		return null
	var t: Array = tokens[i[0]]
	i[0] += 1
	match t[0]:
		"dict":
			var d := {}
			while i[0] < tokens.size() and tokens[i[0]][0] != "/dict":
				var k := str(tokens[i[0]][1])
				i[0] += 1
				d[k] = _value(tokens, i)
			i[0] += 1
			return d
		"array":
			var a := []
			while i[0] < tokens.size() and tokens[i[0]][0] != "/array":
				a.append(_value(tokens, i))
			i[0] += 1
			return a
		"string":
			return t[1]
		"integer":
			return int(t[1])
		"real":
			return float(t[1])
		"true":
			return true
		"false":
			return false
	return null
