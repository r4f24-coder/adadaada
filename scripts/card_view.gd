extends Control
## Tampilan satu kartu equip (gaya kartu koleksi): border dan warna menurut kelangkaan.
## Biasa = biru, 1 stat. Legenda = emas, 3 stat (berkilau pelan). (Epik sudah dihapus.)
## Stat ditulis kecil berjalan (ticker) di strip bawah kartu; gambar kartu (bisa animasi) mengisi sisanya.

signal pressed

const Game = preload("res://scripts/game.gd")

const ANIM_FPS := 14.0
const TICK_H := 20.0
const TICK_SPEED := 32.0
static var _art_cache := {}
static var _frames_re: RegEx = null

var card: Dictionary = {}
var selected := false
var tag := ""                     # catatan kecil di atas strip (mis. "dipakai X")
var empty_text := "+ KARTU"
var disabled := false
var _t := 0.0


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
	clip_contents = true


func setup(c: Dictionary, sel: bool = false, t: String = "") -> void:
	card = c
	selected = sel
	tag = t
	modulate = Color(1, 1, 1, 0.5) if disabled else Color.WHITE
	queue_redraw()


func _process(delta: float) -> void:
	if not card.is_empty():
		_t += delta   # untuk teks berjalan, animasi gambar, dan kilau legenda
		queue_redraw()


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and not disabled:
		if Rect2(Vector2.ZERO, size).has_point(mb.position):
			pressed.emit()


func _ticker_text() -> String:
	var parts: Array = []
	for k in card["s"].size():
		parts.append("%s +%d%%" % [str(Game.CARD_NAME[str(card["s"][k])]), int(card["v"][k])])
	return "   |   ".join(PackedStringArray(parts)) + "   |   "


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
	var tick_h: float = minf(TICK_H, h * 0.2)
	var body_h: float = h - tick_h
	if art != null:
		var nfr: int = frames_of(str(card.get("a", "")))
		if nfr > 1:
			var fw: float = float(art.get_width()) / float(nfr)
			var fi: int = int(_t * ANIM_FPS) % nfr
			draw_texture_rect_region(art, Rect2(0, 0, w, h), Rect2(fw * fi, 0.0, fw, float(art.get_height())))
		else:
			draw_texture_rect(art, Rect2(0, 0, w, h), false)
	else:
		draw_rect(Rect2(0, 0, w, h), col.darkened(0.82))
		draw_rect(Rect2(0, 0, w, h * 0.55), Color(col.r, col.g, col.b, 0.12))
		var hh: float = clampf(h * 0.18, 16.0, 26.0)
		draw_rect(Rect2(0, 0, w, hh), col.darkened(0.3))
		var hf: int = int(hh * 0.58)
		draw_string(font, Vector2(8, hh * 0.5 + hf * 0.36), str(Game.CARD_RARITY[r]), HORIZONTAL_ALIGNMENT_LEFT, w, hf, Color.WHITE)
		for k in n:
			draw_circle(Vector2(w - 12.0 - 14.0 * k, hh * 0.5), 4.5, col.lightened(0.55))
		# lambang berlian di tengah (jumlah berlian = jumlah stat)
		var c0 := Vector2(w * 0.5, hh + (body_h - hh) * 0.5)
		var rd: float = minf(w, body_h - hh) * 0.28
		var dia := PackedVector2Array([c0 + Vector2(0, -rd), c0 + Vector2(rd * 0.7, 0), c0 + Vector2(0, rd), c0 + Vector2(-rd * 0.7, 0)])
		draw_colored_polygon(dia, Color(col.r, col.g, col.b, 0.35))
		draw_polyline(PackedVector2Array([dia[0], dia[1], dia[2], dia[3], dia[0]]), col.lightened(0.3), 2.0)
	# strip bawah: stat kecil berjalan
	draw_rect(Rect2(0, body_h, w, tick_h), Color(0, 0, 0, 0.78))
	draw_line(Vector2(0, body_h), Vector2(w, body_h), col, 1.5)
	var txt: String = _ticker_text()
	var fs := 11
	var tw: float = maxf(1.0, font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var off: float = fmod(_t * TICK_SPEED, tw)
	var ty: float = body_h + tick_h * 0.5 + fs * 0.36
	var tcol: Color = col.lightened(0.55)
	var x: float = -off
	while x < w:
		draw_string(font, Vector2(x, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tcol)
		x += tw
	if tag != "":
		draw_rect(Rect2(0, body_h - 15.0, w, 15.0), Color(0, 0, 0, 0.6))
		draw_string(font, Vector2(5, body_h - 4.0), tag, HORIZONTAL_ALIGNMENT_LEFT, w - 8.0, 10, Color(1, 1, 1, 0.85))
	# border menurut kelangkaan
	var bw: float = 3.0 + float(r)
	draw_rect(Rect2(bw * 0.5, bw * 0.5, w - bw, h - bw), col, false, bw)
	if r >= 1:
		draw_rect(Rect2(bw + 2.0, bw + 2.0, w - 2.0 * bw - 4.0, h - 2.0 * bw - 4.0), Color(col.r, col.g, col.b, 0.35), false, 1.0)
	if r == 2:
		var a: float = 0.25 + 0.35 * (0.5 + 0.5 * sin(_t * 3.0))
		draw_rect(Rect2(1, 1, w - 2, h - 2), Color(1.0, 0.95, 0.6, a), false, 2.0)
	if selected:
		draw_rect(Rect2(1, 1, w - 2, h - 2), Color.WHITE, false, 3.0)
