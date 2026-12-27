extends Node2D
## Semburan lumpur + batu dari tangan Kurotsuchi (melayang) ke tanah, lalu duri batu mencuat.
## Gambar pixel-art di fx/ (dibuat tools/make_kurotsuchi_fx.py), 1 piksel gambar = 3 piksel game.

const PX := 3.0
const DIR := "res://characters/kurotsuchi/fx/"
const BLOBS := 46
# [geser x dari titik jatuh, jenis duri, jeda muncul (detik)]
const SPIKES := [[-225.0, 2, 0.34], [225.0, 2, 0.34], [-160.0, 1, 0.24], [160.0, 1, 0.24],
		[-85.0, 0, 0.12], [85.0, 1, 0.12], [0.0, 0, 0.0]]

var src := Vector2.ZERO    # ujung atas (tangan)
var dst := Vector2.ZERO    # titik jatuh di tanah
var life := 1.8
var _t := 0.0
var _mud: Array = []
var _line: Array = []
var _rock: Array = []
var _spike: Array = []


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 6:
		_mud.append(load(DIR + "mud_%d.png" % i))
		_line.append(load(DIR + "mud_%d_line.png" % i))
	for i in 3:
		_rock.append(load(DIR + "rock_%d.png" % i))
		_spike.append(load(DIR + "spike_%d.png" % i))


func _process(delta: float) -> void:
	_t += delta
	if _t >= life:
		queue_free()
		return
	modulate.a = clampf((life - _t) / 0.3, 0.0, 1.0)
	queue_redraw()


func _put(tex: Texture2D, pos: Vector2, squash: float = 1.0) -> void:
	if tex == null:
		return
	var s := tex.get_size() * PX * Vector2(1.0, squash)
	draw_texture_rect(tex, Rect2((pos - s * 0.5).snapped(Vector2(PX, PX)), s), false)


func _curve(k: float) -> Vector2:
	var mid := Vector2(lerpf(src.x, dst.x, 0.75), lerpf(src.y, dst.y, 0.2))
	return src.lerp(mid, k).lerp(mid.lerp(dst, k), k)


func _draw() -> void:
	var reach := clampf(_t / 0.3, 0.0, 1.0)   # semburan memanjang dari atas ke bawah
	var landed := _t - 0.3                     # detik sejak sampai di tanah
	if landed > 0.0:
		_draw_spikes(landed)
	# aliran lumpur: garis tepi dulu, baru isinya, supaya menyatu jadi satu semburan
	for layer in [_line, _mud]:
		for i in BLOBS:
			var k := (float(i) + fposmod(_t * 14.0, 1.0)) / float(BLOBS)
			if k > reach:
				continue
			var n := clampi(int(k * 6.0), 0, 5)
			var p := _curve(k)
			p.y += sin(_t * 18.0 - k * 16.0) * lerpf(2.0, 11.0, k)
			_put(layer[n], p)
	# kerikil ikut tersembur
	for i in 9:
		var k := fposmod(_t * 1.7 + float(i) / 9.0, 1.0)
		if k <= reach:
			var off := sin(float(i) * 2.3 + _t * 9.0) * lerpf(8.0, 46.0, k)
			_put(_rock[i % 3], _curve(k) + Vector2(0.0, off))
	if landed > 0.0:
		_draw_splash(landed)


## Duri batu mencuat bergantian dari tengah ke luar, lalu amblas menjelang akhir.
func _draw_spikes(landed: float) -> void:
	var sink := clampf((life - _t) / 0.35, 0.0, 1.0)
	for d in SPIKES:
		var tex: Texture2D = _spike[d[1]]
		var grow := clampf((landed - float(d[2])) / 0.16, 0.0, 1.0) * sink
		if tex == null or grow <= 0.0:
			continue
		var w := float(tex.get_width())
		var h := float(tex.get_height())
		var shown := maxf(1.0, floorf(h * grow))
		var pos := Vector2(dst.x + float(d[0]) - w * PX * 0.5, dst.y + 6.0 - shown * PX)
		draw_texture_rect_region(tex, Rect2(pos.snapped(Vector2(PX, PX)), Vector2(w, shown) * PX), Rect2(0.0, 0.0, w, shown))


## Genangan lumpur melebar dan bongkahan batu terpental di titik jatuh.
func _draw_splash(landed: float) -> void:
	var spread := clampf(landed / 0.5, 0.15, 1.0)
	for layer in [_line, _mud]:
		for i in 17:
			var side := (float(i) - 8.0) / 8.0
			var n := clampi(int((1.0 - absf(side)) * 5.0) + (i % 2), 0, 5)
			var wob := sin(_t * 11.0 + float(i) * 1.7) * 3.0
			_put(layer[n], Vector2(dst.x + side * 250.0 * spread, dst.y - 2.0 + wob), 0.55)
	for i in 14:
		var ph := fposmod(landed * 1.5 + float(i) * 0.137, 1.0)
		var side := (float(i) - 6.5) / 6.5
		var q := dst + Vector2(side * (40.0 + ph * 210.0), -sin(ph * PI) * (60.0 + float(i % 4) * 34.0))
		_put(_rock[i % 3], q)
