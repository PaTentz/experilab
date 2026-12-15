class_name FighterSenses
extends RefCounted
## What a fighter notices, split out of fighter.gd: whether it sees someone (no wall, floor,
## ceiling or cloud between), how awake it should be (sleeping far off, dozing, full), whether it
## gives up on you. The situations that use these stay on the Fighter.

const HEAD := 1.5   ## it looks for your head this high over your feet (metres)
const FEET := 0.4   ## or your feet round a low wall, this high


## Nothing of the level between its eyes and `who` (a wall, a floor, a ceiling, a cloud): it
## can see them.
static func sees(f: Fighter, who: Node3D) -> bool:
	return f.is_inside_tree() and sees_from(f, f.global_position, who)


## Would it see `who`, standing at `p`?
static func sees_from(f: Fighter, p: Vector3, who: Node3D) -> bool:
	if not f.is_inside_tree() or who == null:
		return false
	var c := f.get_hit_capsule()
	var eye: Vector3 = (c[1] as Vector3) + p - f.global_position
	var space := f.get_world_3d().direct_space_state
	for at: Vector3 in [who.global_position + Vector3.UP * HEAD, who.global_position + Vector3.UP * FEET]:
		if not FighterLeaps.hits_level(f, space, eye, at) and not ConditionCloud.sight_blocked(f.get_tree(), eye, at):
			return true
	return false


## How awake it should be (Fighter.Awake): by the nearest player's distance (it takes that one
## as its target). FighterDef sleep_beyond, dozing_beyond.
static func awake_level(f: Fighter) -> int:
	var t := Players.nearest_target(f.global_position)
	if t == null:
		return Fighter.Awake.ASLEEP
	f.target = t
	var d := f._mover.distance(f, t.global_position)
	if d > maxf(f.def.sleep_beyond, f.def.sight_range):
		return Fighter.Awake.ASLEEP
	if f.def.dozing_beyond > 0.0 and d > f.def.dozing_beyond:
		return Fighter.Awake.DOZING
	return Fighter.Awake.FULL


## Does it give up on you: you got further than its def's give_up_range from its home (never in
## an arena, never with give_up_range 0)?
static func gives_up(f: Fighter) -> bool:
	return f.def.give_up_range > 0.0 and f.arena == null and f.target != null \
		and f.target.global_position.distance_to(f.home) > f.def.give_up_range
