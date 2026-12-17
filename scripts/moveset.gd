extends RefCounted
## Kelas dasar jurus karakter.
## Setiap karakter punya satu skrip turunan di characters/<id>/<id>.gd yang meng-override
## fungsi di bawah. Jurus yang tidak di-override dianggap tidak tersedia.
## `f` adalah petarung pemilik jurus (scripts/fighter.gd). Fungsi bantu yang boleh dipakai:
##   f.do_hit(damage, jarak, knockdown)   serang musuh di depan
##   f.stat("kunci", bawaan)              baca angka dari blok "stats" di JSON karakter
##   f.facing, f.position, f.velocity, f.team, f.dmg_mult, f.get_parent()
##   musuh.grab(f) / musuh.release_grab() / musuh.is_grabbed() / musuh.grabber

var f = null  # petarung pemilik (diisi otomatis)


# ---------------------------------------------------------------- jurus S1 dan S2
# kind: 1 = tombol S1, 2 = tombol S2

## Energi yang dipakai. INF = jurus tidak tersedia.
func skill_cost(_kind: int) -> float:
	return INF


func skill_cooldown(_kind: int) -> float:
	return 0.0


## Lama animasi jurus (detik). Frame animasi "skill1"/"skill2" diputar pas selama ini.
func skill_duration(_kind: int) -> float:
	return 0.4


## Jarak (min, maks) antara petarung dan lawan saat CPU boleh memakai jurus ini.
func skill_ai_range(_kind: int) -> Vector2:
	return Vector2.ZERO


func skill_start(_kind: int) -> void:
	pass


## Dipanggil tiap frame selama jurus. t = detik sejak mulai. Kembalikan true bila selesai.
func skill_update(_kind: int, _t: float, _delta: float) -> bool:
	return true


# ---------------------------------------------------------------- ultimate (tombol ULT)

func ult_cost() -> float:
	return INF


## Lama animasi "ultimate" sebelum frame terakhir ditahan (detik).
func ult_duration() -> float:
	return 1.0


func ult_ai_range() -> Vector2:
	return Vector2.ZERO


func ult_start() -> void:
	pass


## Kembalikan true bila ultimate selesai.
func ult_update(_t: float, _delta: float) -> bool:
	return true


## Dipanggil saat ultimate berakhir atau terputus (terkena pukulan).
func ult_end() -> void:
	pass


## Dipanggil saat petarung ini berhasil membunuh `victim` (serangan apa pun).
func on_kill(_victim) -> void:
	pass


# ---------------------------------------------------------------- korban cengkeraman
# Dipanggil pada moveset penyerang saat musuh berstatus dicengkeram (f.grab).

## Posisi dunia tempat korban ditahan.
func grab_hold_position() -> Vector2:
	return f.position


## HP korban berkurang per detik.
func grab_drain() -> float:
	return 0.0
