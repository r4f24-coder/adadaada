extends Control
## Tampilan satu kartu equip (gaya kartu koleksi): border dan warna menurut kelangkaan,
## header nama kelangkaan + titik jumlah stat, baris stat di tengah.
## Biasa = biru, 1 stat. Epik = ungu, 2 stat. Legenda = emas, 3 stat (berkilau pelan).

signal pressed

const Game = preload("res://scripts/game.gd")

var card: Dictionary = {}
var selected := false
var tag := ""                     # catatan kecil di bawah kartu (mis. "dipakai X")
var empty_text := "+ KARTU"
var disabled := false
var _t := 0.0


const ANIM_FPS := 14.0
static var _art_cache := {}
static var _frames_re: RegEx = null


## Jumlah frame dari nama file strip animasi "nama_f12.png" (12 frame berjajar mendatar); 1 = gambar diam.
static func frames_of(nm: String) -> int:
	if _frames_re == null:
		_frames_re = RegEx.new()
		_frames_re.compile("_f(\\d+)\\.[A-Za-z]+$")
	var m := _frames_re.search(nm)
	return maxi(1, int(m.get_string(1))) if m != null else 1


## Gambar kartu dari folder modes/tower/cards/<kelangkaan>/ (nama file tersimpan di kartu: "a").
static func _art(c: Dictionary) -> Texture2D:
	var nm: String = str(c.get("a", ""))
	if nm == "":
		return null
	var path: String = "%s/%s/%s" % [Game.CARD_ART_DIR, Game.CARD_ART_SUB[clampi(int(c["r"]), 0, 2)], nm]
	if not _art_cache.has(path):
		_art_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _art_cache[path]


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func setup(c: Dictionary, sel: bool = false, t: String = "") -> void:
	card = c
	selected = sel
	tag = t
	modulate = Color(1, 1, 1, 0.5) if disabled else Color.WHITE
	queue_redraw()


func _process(delta: float) -> void:
	if not card.is_empty() and (int(card["r"]) == 2 or frames_of(str(card.get("a", ""))) > 1):
		_t += delta
		queue_redraw()


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and not disabled:
		if Rect2(Vector2.ZERO, size).has_point(mb.position):
			pressed.emit()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var font: Font = ThemeDB.fallback_font
	if card.is_empty():
		draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(1, 1, w - 2, h - 2), Color(1, 1, 1, 0.25), false, 2.0)
		draw_string(font, Vector2(0, h * 0.5 + 8.0), empty_text, HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color(1, 1, 1, 0.55))
		return
	var r: int = clampi(int(card["r"]), 0, 2)
	var col: Color = Game.CARD_COL[r]
	var n: int = card["s"].size()
	var art: Texture2D = _art(card)
	var portrait: bool = h > w * 1.1
	var hh: float = 0.0
	var top: float
	var bottom: float = h - (15.0 if tag != "" else 4.0)
	if art != null:
		# gambar kartu buatan pemain: stat ditulis di panel gelap bagian bawah
		var nfr: int = frames_of(str(card.get("a", "")))
		if nfr > 1:
			var fw: float = float(art.get_width()) / float(nfr)
			var fi: int = int(_t * ANIM_FPS) % nfr
			draw_texture_rect_region(art, Rect2(0, 0, w, h), Rect2(fw * fi, 0.0, fw, float(art.get_height())))
		else:
			draw_texture_rect(art, Rect2(0, 0, w, h), false)
		top = h * 0.56
		draw_rect(Rect2(5, top - 2.0, w - 10.0, bottom - top + 4.0), Color(0, 0, 0, 0.72))
	else:
		draw_rect(Rect2(0, 0, w, h), col.darkened(0.82))
		draw_rect(Rect2(0, 0, w, h * 0.55), Color(col.r, col.g, col.b, 0.12))
		hh = clampf(h * 0.24, 18.0, 30.0)
		draw_rect(Rect2(0, 0, w, hh), col.darkened(0.3))
		var hf: int = int(hh * 0.58)
		draw_string(font, Vector2(8, hh * 0.5 + hf * 0.36), str(Game.CARD_RARITY[r]), HORIZONTAL_ALIGNMENT_LEFT, w, hf, Color.WHITE)
		for k in n:
			draw_circle(Vector2(w - 12.0 - 14.0 * k, hh * 0.5), 4.5, col.lightened(0.55))
		top = hh + 3.0
	var area: float = bottom - top
	var rowh: float = area / 3.0
	var y0: float = top + (area - rowh * n) * 0.5
	for k in n:
		var ry: float = y0 + rowh * k
		if k > 0:
			draw_line(Vector2(8, ry), Vector2(w - 8, ry), Color(1, 1, 1, 0.12), 1.0)
		var sname: String = str(Game.CARD_NAME[str(card["s"][k])])
		var sval: String = "+%d%%" % int(card["v"][k])
		if portrait:
			# kartu tegak: nama kecil di atas, nilai besar di bawahnya, rata tengah
			var fn: int = int(clampf(rowh * 0.26, 10.0, 15.0))
			var fv: int = int(clampf(rowh * 0.42, 14.0, 24.0))
			draw_string(font, Vector2(0, ry + rowh * 0.40), sname, HORIZONTAL_ALIGNMENT_CENTER, w, fn, Color(1, 1, 1, 0.9))
			draw_string(font, Vector2(0, ry + rowh * 0.84), sval, HORIZONTAL_ALIGNMENT_CENTER, w, fv, col.lightened(0.35))
		else:
			var fs: int = int(clampf(rowh * 0.55, 11.0, 19.0))
			var by: float = ry + rowh * 0.5 + fs * 0.36
			draw_string(font, Vector2(10, by), sname, HORIZONTAL_ALIGNMENT_LEFT, w * 0.6, fs, Color(1, 1, 1, 0.92))
			draw_string(font, Vector2(0, by), sval, HORIZONTAL_ALIGNMENT_RIGHT, w - 10.0, fs, col.lightened(0.35))
	if tag != "":
		draw_string(font, Vector2(6, h - 4.0), tag, HORIZONTAL_ALIGNMENT_LEFT, w - 8.0, 11, Color(1, 1, 1, 0.8))
	# border menurut kelangkaan
	var bw: float = 3.0 + float(r)
	draw_rect(Rect2(bw * 0.5, bw * 0.5, w - bw, h - bw), col, false, bw)
	if r >= 1:
		draw_rect(Rect2(bw + 2.0, bw + 2.0, w - 2.0 * bw - 4.0, h - 2.0 * bw - 4.0), Color(col.r, col.g, col.b, 0.35), false, 1.0)
	if r == 2:
		var hh2: float = hh
		var a: float = 0.25 + 0.35 * (0.5 + 0.5 * sin(_t * 3.0))
		draw_rect(Rect2(1, 1, w - 2, h - 2), Color(1.0, 0.95, 0.6, a), false, 2.0)
		if hh2 > 0.0:
			draw_rect(Rect2(0, 0, w, hh2), Color(1.0, 0.95, 0.6, 0.08 + 0.1 * (0.5 + 0.5 * sin(_t * 3.0))))
	if selected:
		draw_rect(Rect2(1, 1, w - 2, h - 2), Color.WHITE, false, 3.0)
