extends Node2D
## Menggambar petarung dari atlas (.plist + .png) menurut file konfigurasi .json.
## Lihat characters/README.md untuk format konfigurasi.

const AtlasScript = preload("res://scripts/atlas.gd")

# Jika animasi tidak ada, pakai penggantinya (urut).
const FALLBACK := {
	"attack2": ["attack1"],
	"attack3": ["attack2", "attack1"],
	"attack4": ["attack3", "attack2", "attack1"],
	"skill1": ["attack1"],
	"skill2": ["skill1", "attack1"],
	"skill3": ["skill2", "skill1", "attack1"],
	"jump": ["idle"],
	"walk": ["idle"],
	"hurt": ["idle"],
	"down": ["hurt", "idle"],
	"dead": ["down", "hurt", "idle"],
	"ultimate": ["skill2", "skill1", "attack1"],
	"grabbed": ["hurt", "idle"],
}

var atlas = null
var anims := {}  # nama -> {frames, fps, loop}
var scale_f := 2.0
var anchor := Vector2(0.5, 1.0)
var offset := Vector2.ZERO
var faces_right := true
var display_height := 100.0
var tex: Texture2D = null
var use_offsets := true      # pakai geser 'offset' plist (efek jurus besar)
var use_offset_y := false    # geser vertikal juga (default hanya horizontal)
var extra := Vector2.ZERO
var fixed_height := -1.0     # tinggi tetap untuk bar HP (JSON: display_height); -1 = ikut ukuran frame
var frame_scales := {}       # nama frame -> pengali ukuran (frame yang digambar lebih besar/kecil)
var cur_scale := 1.0
var frame_anchors := {}      # nama frame -> [x, y] posisi badan (kaki) di dalam kanvas, piksel gambar
var cur_anchor := Vector2(-1, -1)
var error := ""
var stats := {}  # dari blok "stats" di JSON (hp, speed, nattack_damage, ...)


func _fail(msg: String) -> bool:
	error = msg
	push_warning("Skin: " + msg)
	return false


func setup(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return _fail("file konfigurasi tidak ada: " + path)
	var cfg = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(cfg) != TYPE_DICTIONARY:
		return _fail("JSON tidak valid (cek tanda { } dan koma): " + path)

	atlas = AtlasScript.new()
	atlas.rotate_cw = str(cfg.get("rotate_back", "ccw")).to_lower() == "cw"

	var loaded := false
	for s in cfg.get("sheets", []):
		if typeof(s) == TYPE_DICTIONARY and atlas.load_sheet(str(s.get("plist", "")), str(s.get("png", ""))):
			loaded = true
	if not loaded:
		return _fail(atlas.error if atlas.error != "" else "daftar 'sheets' kosong")

	scale_f = float(cfg.get("scale", 2.0))
	use_offsets = bool(cfg.get("use_plist_offset", false))
	frame_anchors = cfg.get("frame_anchors", {})
	frame_scales = cfg.get("frame_scales", {})
	fixed_height = float(cfg.get("display_height", -1.0))
	if fixed_height >= 0.0:
		display_height = fixed_height
	use_offset_y = bool(cfg.get("plist_offset_y", false))
	var an: Array = cfg.get("anchor", [0.5, 1.0])
	anchor = Vector2(float(an[0]), float(an[1]))
	var off: Array = cfg.get("offset", [0, 0])
	offset = Vector2(float(off[0]), float(off[1]))
	faces_right = bool(cfg.get("faces_right", true))
	var st = cfg.get("stats", {})
	if typeof(st) == TYPE_DICTIONARY:
		stats = st
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var defs: Dictionary = cfg.get("animations", {})
	var missing: Array = []
	for aname in defs:
		var d: Dictionary = defs[aname]
		var names: Array = []
		if d.has("frames"):
			for fn in d["frames"]:
				if atlas.has_frame(str(fn)):
					names.append(str(fn))
		elif d.has("prefix"):
			names = atlas.names_with_prefix(str(d["prefix"]))
		if names.is_empty():
			missing.append(str(aname))
			continue
		anims[str(aname)] = {
			"frames": names,
			"fps": float(d.get("fps", 8.0)),
			"loop": bool(d.get("loop", false)),
		}
	if anims.is_empty():
		return _fail("tidak ada frame yang cocok dengan prefix (%s)" % ", ".join(missing))
	if not missing.is_empty():
		error = "prefix tidak cocok untuk: " + ", ".join(missing)
	return true


func _resolve(n: String) -> String:
	if anims.has(n):
		return n
	for alt in FALLBACK.get(n, []):
		if anims.has(alt):
			return alt
	if anims.has("idle"):
		return "idle"
	return anims.keys()[0]


## t = waktu animasi; duration > 0 membuat seluruh frame dimainkan tepat dalam durasi itu.
func pose(anim_name: String, t: float, duration: float, facing: int, blink: bool) -> void:
	var a: Dictionary = anims[_resolve(anim_name)]
	var names: Array = a["frames"]
	var n := names.size()
	var idx := 0
	if duration > 0.0:
		idx = clampi(int(t / duration * n), 0, n - 1)
	elif a["loop"]:
		idx = int(t * a["fps"]) % n
	else:
		idx = mini(int(t * a["fps"]), n - 1)
	tex = atlas.get_texture(names[idx])
	extra = atlas.get_extra(names[idx]) if use_offsets else Vector2.ZERO
	cur_anchor = Vector2(-1, -1)
	cur_scale = float(frame_scales.get(names[idx], 1.0))
	if frame_anchors.has(names[idx]):
		var fa: Array = frame_anchors[names[idx]]
		cur_anchor = Vector2(float(fa[0]), float(fa[1]))
	scale.x = float(facing) * (1.0 if faces_right else -1.0)
	modulate.a = 0.5 if blink else 1.0
	if tex != null and cur_anchor.x < 0.0 and fixed_height < 0.0:
		display_height = tex.get_size().y * scale_f * anchor.y
	queue_redraw()


func _draw() -> void:
	if tex == null:
		return
	var sf := scale_f * cur_scale
	var s := tex.get_size() * sf
	if cur_anchor.x >= 0.0:
		# Titik badan karakter di kanvas (terukur dari piksel) dipasang tepat di kaki petarung.
		draw_texture_rect(tex, Rect2(-cur_anchor.x * sf + offset.x, -cur_anchor.y * sf + offset.y, s.x, s.y), false)
		return
	var sh := Vector2(extra.x, extra.y if use_offset_y else 0.0) * scale_f
	draw_texture_rect(tex, Rect2(-s.x * anchor.x + offset.x + sh.x, -s.y * anchor.y + offset.y + sh.y, s.x, s.y), false)
