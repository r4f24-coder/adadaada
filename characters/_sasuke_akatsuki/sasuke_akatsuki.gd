extends "res://scripts/moveset.gd"
## Sasuke Akatsuki (uji). Baru basic attack 4 pukulan:
##  1 tebasan (petir miring)   2 sapuan (petir mendatar)   3 tusukan (petir panjang)   4 tancap pedang (sambaran petir)
## Efek yang mengikuti gerakan ada di lightning_fx.gd; di sini efek saat serangan mengenai.

const LightningScript = preload("res://characters/_sasuke_akatsuki/lightning_fx.gd")


func attached() -> void:
	var l = LightningScript.new()
	l.f = f
	l.ms = self
	f.add_child.call_deferred(l)


func on_attack_hit(idx: int) -> void:
	var hit := false
	var reach: float = f._atk("atk_reach", f.ATK_REACH)
	if f.landed:
		var spark: Array = fx_seq("YingZuo_Fx_Skill2_Stage3_Lei_Qiu_", 1, 8)
		for e in ArenaUtil.fighters(f):
			if e.team == f.team:
				continue
			var dx: float = (e.position.x - f.position.x) * f.facing
			if dx > -60.0 and dx < reach + 40.0:
				hit = true
				fx_play_tex(e.position + Vector2(0, -60), spark, {"fps": 30.0, "scale": 1.5})
				if idx == 3:
					_strike(e.position.x, e.position.y)
	if idx == 3 and not hit:
		_strike(f.position.x + f.facing * 110.0, f.ground_y)   # pedang tetap memanggil petir walau meleset


## Sambaran petir dari atas ke titik tanah (x, y).
func _strike(x: float, y: float) -> void:
	var bolt: Array = fx_seq("YingZuo_Fx_Zha_Sword_Lightning_Fx_", 1, 7)
	fx_play_tex(Vector2(x, y - 180.0), bolt, {"fps": 22.0, "scale": 1.7})
