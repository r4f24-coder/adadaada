extends RefCounted
## Pencarian petarung/tower/koin dalam ARENA yang sama (mode tower punya dua medan terpisah: peta 1 dan peta 2).
## Node di luar mode tower otomatis berada di arena 0, jadi perilaku mode lain tidak berubah.

static func arena_of(n) -> int:
	if n == null or not is_instance_valid(n):
		return 0
	if "arena" in n:
		return int(n.arena)
	var p = n.get_parent()
	while p != null:
		if "arena_id" in p:
			return int(p.arena_id)
		p = p.get_parent()
	return 0


static func fighters(n) -> Array:
	return n.get_tree().get_nodes_in_group("fighters_%d" % arena_of(n))


static func towers(n) -> Array:
	return n.get_tree().get_nodes_in_group("towers_%d" % arena_of(n))


static func coins(n) -> Array:
	return n.get_tree().get_nodes_in_group("coins_%d" % arena_of(n))
