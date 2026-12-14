class_name FighterLeaps
extends RefCounted
## A fighter's arena spots and leaps, split out of fighter.gd: which spots are free for it,
## which it can reach, how high an arc fits under the roof, whether a ray hits the level. The
## leap itself (its state, its tick) stays on the Fighter.

const ARC_STEPS := 8   ## points along an arc checked against walls and ceilings


## The kinds of arena spot free for it now (the picker skips moves that need one it hasn't).
static func free_spots(f: Fighter) -> Dictionary:
	var out := {}
	if f.arena == null:
		return out
	for a in f.arena.all_spots():
		if out.has(a.kind):
			continue
		if a.active and (a.taken_by == null or not is_instance_valid(a.taken_by)) and can_reach(f, a):   # (the one it stands on isn't free: no leap in place, as FightArena.pick_spot)
			out[a.kind] = true
	return out


## Can it get to this spot: a leap that clears the walls and ceilings on the way (indoors, a
## spot behind a wall or under a low roof it can't arc to is skipped).
static func can_reach(f: Fighter, a: ArenaSpot) -> bool:
	return leap_height(f, f.global_position, a.global_position, 3.0) >= 0.0   # (any arc up to the usual 3 m)


## The highest arc up to `want` metres (over the straight line, at its top) from `from` to `to`
## that its body fits through: lower under a ceiling; -1 when even a low one hits a wall.
static func leap_height(f: Fighter, from: Vector3, to: Vector3, want: float) -> float:
	if not f.is_inside_tree():
		return want
	var c := f.get_hit_capsule()
	var mid: Vector3 = (c[0] + c[1]) * 0.5
	var low := mid - f.global_position + Vector3.UP * 0.1   # (its middle, a little up off the floor)
	var top: Vector3 = c[1] + Vector3.UP * float(c[2]) - f.global_position   # (the top of its head)
	var space := f.get_world_3d().direct_space_state
	for h in [want, want * 0.6, want * 0.3, minf(want, 0.3)]:
		if arc_clear(f, space, from, to, h, [low, top]):
			return h
	return -1.0


## A ray hits the level (walls, floors, ceilings), not a body (it, you, other fighters).
static func hits_level(f: Fighter, space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	var skip: Array[RID] = [f.get_rid()]
	for i in 6:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return false
		if not (hit["collider"] is CharacterBody3D):
			return true
		skip.append(hit["rid"])
	return false


static func arc_clear(f: Fighter, space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, h: float, offsets: Array) -> bool:
	for off: Vector3 in offsets:
		var prev := from + off
		for i in range(1, ARC_STEPS + 1):
			var k := float(i) / ARC_STEPS
			var p := from.lerp(to, k) + Vector3.UP * h * 4.0 * k * (1.0 - k) + off
			if hits_level(f, space, prev, p):
				return false
			prev = p
	return true
