extends Node2D
## Elang panggilan (ulti): Sasuke berdiri di punggungnya dan bisa dikendalikan selama 1 menit.
## Selama menunggang skill 1-3 tetap bisa dipakai; ATK memanggil angin (lihat fighter.gd, var `mount`).

const LIFE := 60.0
const SCALE := 1.2
const ALT_MIN := 110.0
const ALT_MAX := 260.0
const SEAT := Vector2(112.0, 140.0)   # titik punggung elang pada kanvas 262x249 (menghadap kanan)

var f = null
var fly: Array = []
var puff: Array = []
var ring: Array = []
var alt := 0.0
var alt_goal := 165.0
var t := 0.0
var _flap := 0.0
var atk_cd := 0.0
var on_attack := Callable()   # diisi moveset: jurus ATK selama menunggang


func _ready() -> void:
	show_behind_parent = true


## ATK di atas elang: gaya tebasan singkat, lalu angin di musuh.
func attack() -> void:
	if atk_cd > 0.0 or not on_attack.is_valid():
		return
	atk_cd = 0.7
	f.prev_anim = "attack1"
	f.prev_dur = 0.35
	f.prev_left = 0.35
	on_attack.call()


## Dipanggil fighter.gd tiap frame fisika selama menunggang (saat tidak memakai jurus).
func control(delta: float) -> void:
	var mx: float = float(f.intent.move)
	var my: float = float(f.intent.move_y)
	f.velocity.x = mx * f.speed * 1.35
	if mx != 0.0:
		f.facing = 1 if mx > 0.0 else -1
	elif f.intent.face != 0:
		f.facing = f.intent.face
	if my != 0.0:
		if f.lane_max > f.lane_min:
			f.ground_y = clampf(f.ground_y + my * f.speed * 0.6 * delta, f.lane_min, f.lane_max)
		else:
			alt_goal = clampf(alt_goal - my * 180.0 * delta, ALT_MIN, ALT_MAX)


func _physics_process(delta: float) -> void:
	t += delta
	atk_cd -= delta
	_flap += delta * (10.0 if absf(f.velocity.x) > 10.0 else 6.0)   # kepakan pelan saat diam
	alt = move_toward(alt, alt_goal + sin(t * 3.0) * 6.0, 320.0 * delta)
	if t >= LIFE:
		f.dismount()
		return
	queue_redraw()


func _draw() -> void:
	if fly.is_empty():
		return
	if t < LIFE - 5.0 or int(t * 10.0) % 2 == 0:   # berkedip 5 detik terakhir
		var tex: Texture2D = fly[int(_flap) % fly.size()]
		draw_set_transform(Vector2(0.0, 0.0), 0.0, Vector2(f.facing, 1.0))
		draw_texture_rect(tex, Rect2(-SEAT * SCALE, tex.get_size() * SCALE), false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_burst(ring, 20.0, 2.2)
	_burst(puff, 14.0, 3.0)
	draw_string(ThemeDB.fallback_font, Vector2(-16.0, -178.0), "%ds" % int(ceil(LIFE - t)), HORIZONTAL_ALIGNMENT_CENTER, 32.0, 18, Color("ffd166"))


## Kepulan asap saat elang baru muncul.
func _burst(frames: Array, fps: float, sc: float) -> void:
	var i := int(t * fps)
	if i >= frames.size():
		return
	var tex: Texture2D = frames[i]
	var sz := tex.get_size() * sc
	draw_texture_rect(tex, Rect2(Vector2(0.0, -20.0) - sz / 2.0, sz), false)
