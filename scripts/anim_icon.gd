extends TextureRect
## Ikon beranimasi dari strip gambar (frame berjajar ke kanan). 80 ms per frame.
## Pakai: var a = AnimIcon.new(); a.setup("res://....png", 8.0 / 9.0)  (ratio = lebar/tinggi satu frame)

var _atlas := AtlasTexture.new()
var _fw := 1.0
var _fh := 1.0
var _n := 1


func setup(path: String, ratio: float = 1.0) -> bool:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if not ResourceLoader.exists(path):
		return false
	var tex: Texture2D = load(path)
	_fh = float(tex.get_height())
	_fw = _fh * ratio
	_n = maxi(1, int(round(float(tex.get_width()) / _fw)))
	_fw = float(tex.get_width()) / float(_n)
	_atlas.atlas = tex
	_atlas.region = Rect2(0.0, 0.0, _fw, _fh)
	texture = _atlas
	return true


func _process(_d: float) -> void:
	var fr: int = int(Time.get_ticks_msec() / 80) % _n
	_atlas.region = Rect2(float(fr) * _fw, 0.0, _fw, _fh)
