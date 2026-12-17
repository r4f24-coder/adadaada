extends "res://scripts/moveset.gd"
## TEMPLATE jurus karakter baru.
## Cara pakai: salin folder _template menjadi characters/<id>/, lalu ubah nama
## template.json -> <id>.json dan template.gd -> <id>.gd. Folder yang namanya diawali "_"
## tidak dimuat sebagai karakter. Lihat characters/README.md.
##
## Contoh ini hanya punya S1 (pukulan area singkat). S2 dan ULT tidak tersedia
## karena skill_cost / ult_cost mengembalikan INF. Salin pola S1 untuk menambah jurus.

var _hit_done := false


func skill_cost(kind: int) -> float:
	if kind == 1:
		return float(f.stat("skill1_cost", 25.0))
	return INF  # S2 tidak tersedia


func skill_cooldown(_kind: int) -> float:
	return 1.0


func skill_duration(_kind: int) -> float:
	return 0.4


func skill_ai_range(_kind: int) -> Vector2:
	return Vector2(0.0, 140.0)  # CPU memakai jurus saat jarak lawan 0..140


func skill_start(_kind: int) -> void:
	_hit_done = false


func skill_update(_kind: int, t: float, _delta: float) -> bool:
	f.velocity.x = 0.0
	if not _hit_done and t >= 0.15:
		_hit_done = true
		f.do_hit(float(f.stat("skill1_damage", 30.0)), 140.0, true)
	return t >= 0.4
