class_name ShotStay
## A shot that stays (ShotDef.stays): stuck where it hit, or hanging in the air. It waits its time, or until somebody comes near, and then it ends as
## its file says (a blast, a split, what it leaves). The one place for it, whether it flies by itself (Shot) or with hundreds of its kind (ShotRows).

enum Kind { NO, STICKS, HANGS }   ## what ShotDef.stays means, in the same order

const ASLEEP := -1.0   ## (waking) nobody came near yet


## Seconds until it goes off, once somebody came near (`near`: who counts, their middles), or its time is nearly up (`left` of it); ASLEEP before.
static func waking(def: ShotDef, at: Vector3, was: float, near: PackedVector3Array, left: float, delta: float) -> float:
	if was >= 0.0:
		return maxf(was - delta, 0.0)
	if def.wakes_near > 0.0:
		for p in near:
			if p.distance_squared_to(at) <= def.wakes_near * def.wakes_near:
				return minf(def.wakes_in, maxf(left, 0.0))
	return maxf(left, 0.0) if left <= def.wakes_in else ASLEEP


## The middles of everyone an enemy's can hit; of the enemies, for one of yours.
static func who_counts(tree: SceneTree, yours: bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	if yours:
		for e: Node in Combat.enemies(tree):
			if Combat.can_hurt(e):
				out.append(Combat.center(e))
	else:
		for p in Players.targets():
			out.append(p.global_position + Vector3.UP * 0.9)
	return out


## What it's stuck to is still there. (Broken cover, a pillar that sank: it lets go.)
static func holds(to: Variant) -> bool:
	if typeof(to) != TYPE_OBJECT or to == null:
		return typeof(to) == TYPE_NIL
	return is_instance_valid(to) and (to as Node).is_inside_tree() and not (to as Node).is_queued_for_deletion() and not (to is ArenaPiece and (to as ArenaPiece).is_broken)


## It swells and shrinks as it's about to go off: how much bigger it's drawn.
static func swell(waking_: float) -> float:
	return 1.0 + 0.3 * absf(sin(waking_ * 22.0)) if waking_ >= 0.0 else 1.0
