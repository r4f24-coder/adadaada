extends CanvasLayer
## Cut-in animasi di layar (pengganti GIF). Godot tidak memutar .gif, jadi GIF dikonversi dulu
## menjadi urutan PNG (lihat tools/gif_to_frames.py), lalu diputar sekali oleh node ini.
## Game tetap berjalan selama cut-in tampil. Bila gambar tidak ada, tidak terjadi apa-apa.
##
## Konfigurasi (di stats.cutins.<nama> pada JSON karakter):
##   dir     folder frame, mis. "res://characters/hiruzen/fx/ultimate/"
##   prefix  awalan nama file, frame bernomor 3 digit mulai 001 (default "f_")  -> f_001.png
##   fps     kecepatan (default 12)
##   pause   true = game berhenti selama cut-in, lanjut setelah selesai (default false)
##   fit     "stretch" = memenuhi layar (boleh gepeng, tidak terpotong); selain itu pakai height
##   height  tinggi tampilan dalam piksel layar 720 (default 720; lebar mengikuti rasio)
##   align   "center" | "left" | "right" (default "center")
##   dim     gelapkan latar 0..1 (default 0)
##   hold    lama frame terakhir ditahan, detik (default 0.2)

static var _cache := {}

var frames: Array = []
var fps := 12.0
var height := 720.0
var align := "center"
var fit := "height"
var pause := false
var dim := 0.0
var hold := 0.2
var t := 0.0
var canvas: Control


static func play(parent: Node, cfg: Dictionary) -> void:
	if parent == null:
		return
	var dir := str(cfg.get("dir", ""))
	var prefix := str(cfg.get("prefix", "f_"))
	var key := dir + prefix
	if not _cache.has(key):
		var list: Array = []
		for i in range(0, 1000):
			var path := "%s%s%03d.png" % [dir, prefix, i]
			if ResourceLoader.exists(path):
				var tex = load(path)
				if tex is Texture2D:
					list.append(tex)
			elif i > 0:
				break
		_cache[key] = list
	var list2: Array = _cache[key]
	if list2.is_empty():
		push_warning("Cut-in: tidak ada frame di %s%s###.png" % [dir, prefix])
		return
	var c = (load("res://scripts/cutin.gd") as GDScript).new()
	c.frames = list2
	c.fps = float(cfg.get("fps", 12.0))
	c.height = float(cfg.get("height", 720.0))
	c.align = str(cfg.get("align", "center"))
	c.fit = str(cfg.get("fit", "height"))
	c.pause = bool(cfg.get("pause", false))
	c.dim = float(cfg.get("dim", 0.0))
	c.hold = float(cfg.get("hold", 0.2))
	parent.add_child(c)


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS  # tetap berjalan saat game dijeda
	if pause:
		get_tree().paused = true
	canvas = Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.size = Vector2(1280, 720)
	canvas.draw.connect(_on_draw)
	add_child(canvas)


func _exit_tree() -> void:
	if pause and get_tree() != null:
		get_tree().paused = false


func _process(delta: float) -> void:
	t += delta
	if t >= float(frames.size()) / fps + hold:
		queue_free()
		return
	canvas.queue_redraw()


func _on_draw() -> void:
	if dim > 0.0:
		canvas.draw_rect(Rect2(0, 0, 1280, 720), Color(0, 0, 0, dim))
	var tex: Texture2D = frames[mini(int(t * fps), frames.size() - 1)]
	if fit == "stretch":
		canvas.draw_texture_rect(tex, Rect2(0, 0, 1280, 720), false)
		return
	var ts := tex.get_size()
	var k := height / maxf(ts.y, 1.0)
	var sz := ts * k
	var x := (1280.0 - sz.x) / 2.0
	if align == "left":
		x = 0.0
	elif align == "right":
		x = 1280.0 - sz.x
	canvas.draw_texture_rect(tex, Rect2(Vector2(x, (720.0 - sz.y) / 2.0), sz), false)
