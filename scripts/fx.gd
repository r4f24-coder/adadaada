extends Node2D
## Efek animasi sekali putar dari atlas bersama (res://fx/SkillEffect.plist, DamageEffect.plist).
## Pakai:  FxScript.play(parent, posisi, "red_damge_")  /  FxScript.play(parent, pos, "HiraishinEffect_", {fps: 18, scale: 2.5})
## Aman dipanggil walau gambar tidak ada (tidak terjadi apa-apa).

const AtlasScript = preload("res://scripts/atlas.gd")
const SHEETS := ["res://fx/SkillEffect.plist", "res://fx/DamageEffect.plist"]

static var _atlases: Array = []
static var _loaded := false
static var _cache := {}

var frames: Array = []
var fps := 20.0
var sprite_scale := 2.0
var flip := 1.0
var t := 0.0
var tint := Color.WHITE


static func _frames(prefix: String) -> Array:
	if _cache.has(prefix):
		return _cache[prefix]
	if not _loaded:
		_loaded = true
		for p in SHEETS:
			var at = AtlasScript.new()
			if at.load_sheet(p):
				_atlases.append(at)
	var out: Array = []
	for at in _atlases:
		for n in at.names_with_prefix(prefix):
			var tex = at.get_texture(n)
			if tex != null:
				out.append(tex)
		if not out.is_empty():
			break
	_cache[prefix] = out
	return out


static func play_exists(prefix: String) -> bool:
	return not _frames(prefix).is_empty()


## opts: fps, scale, flip (1/-1), tint
static func play(parent: Node, pos: Vector2, prefix: String, opts: Dictionary = {}) -> void:
	play_tex(parent, pos, _frames(prefix), opts)


## Sama seperti play, tetapi memakai daftar tekstur yang sudah disiapkan (mis. dari atlas karakter).
static func play_tex(parent: Node, pos: Vector2, fr: Array, opts: Dictionary = {}) -> void:
	if parent == null or fr.is_empty():
		return
	var n = (load("res://scripts/fx.gd") as GDScript).new()
	n.frames = fr
	n.fps = float(opts.get("fps", 20.0))
	if opts.has("duration"):
		n.fps = float(fr.size()) / maxf(float(opts["duration"]), 0.05)  # tahan satu gambar selama durasi ini
	n.sprite_scale = float(opts.get("scale", 2.0))
	n.flip = float(opts.get("flip", 1.0))
	n.tint = opts.get("tint", Color.WHITE)
	n.position = pos
	n.z_index = 20
	parent.add_child(n)


func _process(delta: float) -> void:
	t += delta
	if t * fps >= float(frames.size()):
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var tex: Texture2D = frames[mini(int(t * fps), frames.size() - 1)]
	var sz := tex.get_size() * sprite_scale
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(flip, 1.0))
	draw_texture_rect(tex, Rect2(-sz / 2.0, sz), false, tint)
