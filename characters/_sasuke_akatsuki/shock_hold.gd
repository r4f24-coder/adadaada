extends Node
## Penahan satu musuh yang tersetrum (antarmuka cengkeraman di fighter.gd).
## Musuh diam bergetar di tempatnya sampai efek petir habis.

var victim = null
var spot := Vector2.ZERO
var face := 1
var _t := 0.0


func grab_active() -> bool:
	return not is_queued_for_deletion()


func grab_hold_position() -> Vector2:
	_t += 1.0
	return spot + Vector2(3.0 if int(_t / 3.0) % 2 == 0 else -3.0, 0.0)


func grab_drain_rate() -> float:
	return 0.0


func grab_facing() -> int:
	return face


func release() -> void:
	if victim != null and is_instance_valid(victim) and victim.is_grabbed() and victim.grabber == self:
		victim.release_grab()
	victim = null
