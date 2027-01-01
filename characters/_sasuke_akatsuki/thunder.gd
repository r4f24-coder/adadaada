extends Node2D
## Petir skill 2 di badan musuh: frame 18-48 aksi Skill1 (tanpa 25), tetapi 21-24 diganti
## sambaran besar Fx_Skill2_Stage3_Shan_Dian_Fx2 (9 frame, disimpan di nomor 100-108).

const FPS := 15.0
## [frame dari, sampai, skala, tempat]  tempat: "badan" (tengah badan), "bawah" (alas gambar di tanah), "tanah" (rata tanah)
const PARTS := [
	[18, 20, 2.0, "badan"],    # ledakan kilat
	[100, 108, 2.4, "sambar"],  # sambaran besar dari atas
	[26, 32, 2.0, "bawah"],    # aura biru
	[33, 37, 2.4, "tanah"],    # gelombang di tanah
	[38, 38, 2.5, "badan"],
	[39, 42, 2.4, "tanah"],    # listrik menjalar di tanah
	[43, 48, 1.4, "bawah"],    # kobaran petir penutup
]

var target = null          # diikuti selama masih ada
var ground := Vector2.ZERO # titik tanah bila tidak ada target
var tex: Dictionary = {}   # nomor frame -> tekstur
var _seq: Array = []       # [tekstur, skala, tempat]
var t := 0.0
var holds: Array = []       # penahan musuh yang tersetrum (shock_hold.gd)


func _ready() -> void:
	z_index = 20
	position = ground
	for p in PARTS:
		for i in range(int(p[0]), int(p[1]) + 1):
			if tex.has(i):
				_seq.append([tex[i], float(p[2]), str(p[3])])


func _process(delta: float) -> void:
	t += delta
	if int(t * FPS) >= _seq.size():
		for h in holds:   # efek habis: musuh lepas dan terjatuh
			h.release()
		queue_free()
		return
	if target != null and is_instance_valid(target) and holds.is_empty():
		position = Vector2(target.position.x, target.position.y)
	queue_redraw()


func _draw() -> void:
	var i := int(t * FPS)
	if i >= _seq.size():
		return
	var s: Array = _seq[i]
	var t2: Texture2D = s[0]
	var sz := t2.get_size() * float(s[1])
	var y := -75.0 - sz.y / 2.0            # "badan"
	if s[2] == "bawah":
		y = -sz.y + 24.0
	elif s[2] == "sambar":                  # titik hantamnya sekitar piksel ke-180 dari atas gambar
		y = -180.0 * float(s[1]) - 20.0
	elif s[2] == "tanah":
		y = -sz.y / 2.0 - 4.0
	draw_texture_rect(t2, Rect2(Vector2(-sz.x / 2.0, y), sz), false)
