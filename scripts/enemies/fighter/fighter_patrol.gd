class_name FighterPatrol
extends RefCounted
## An enemy that hasn't noticed you walks a round (docs/level_parts.md): the path you drew for it in Godot, a
## Path3D under its EnemyGroup, or Fighter.round_path. A closed path goes round and round, an open one up and back. It looks
## where it's going: it sees you in front of it (FighterDef.round_view), not behind; close by it still hears you.

## One fighter's round.
class Round:
	extends RefCounted
	var path: Path3D
	var along := 0.0     ## where on it it is (metres from its start)
	var way := 1.0       ## 1 = onwards, -1 = back
	var stuck := 0.0     ## seconds it has been getting nowhere
	var found := false   ## it knows where on it it stands

const STUCK := 1.2       ## something in its way this long (seconds): it turns round, on from where it is
const LEASH := 2.5       ## the place it walks to keeps no further ahead of it than this (metres)


## Put `f` on `path`, `along` metres from its start.
static func put(f: Fighter, path: Path3D, along: float) -> void:
	var r := Round.new()
	r.path = path
	r.along = along
	r.found = true
	f.patrol = r
	var on := path.to_global(path.curve.sample_baked(fposmod(along + 0.5, path.curve.get_baked_length()))) - path.to_global(path.curve.sample_baked(along))
	if Vector2(on.x, on.z).length() > 0.01:   # (it stands there looking where it's going)
		f.rotation.y = atan2(-on.x, -on.z)


## One tick of it (false: it has no round to walk).
static func walk(f: Fighter, delta: float) -> bool:
	var r := f.patrol
	if r == null or not is_instance_valid(r.path) or r.path.curve == null or r.path.curve.point_count < 2:
		return false
	var curve := r.path.curve
	var long := curve.get_baked_length()
	var height := f.flies_at()
	if not r.found:   # (back from a fight: on from the nearest place of it)
		r.along = curve.get_closest_offset(r.path.to_local(f.global_position + Vector3.UP * 0.1))
		r.found = true
	var speed := f.def.walk_speed * f.def.round_speed * f.pace()
	var to := r.path.to_global(curve.sample_baked(r.along)) - f.global_position
	if height <= 0.0:
		to.y = 0.0
	if to.length() < LEASH:
		r.along += speed * delta * r.way
		if curve.closed or curve.get_point_position(0).distance_to(curve.get_point_position(curve.point_count - 1)) < 0.5:
			r.along = fposmod(r.along, long)
		elif r.along > long or r.along < 0.0:
			r.way = -r.way
			r.along = clampf(r.along, 0.0, long)
	f._walk(r.path.to_global(curve.sample_baked(r.along)) - Vector3.UP * height, speed, delta)
	var going := Vector3(f.velocity.x, 0.0, f.velocity.z)
	r.stuck = r.stuck + delta if f.get_real_velocity().length() < speed * 0.25 else 0.0
	if r.stuck > STUCK:
		r.stuck = 0.0
		r.way = -r.way
		r.found = false
	if going.length() > 0.3:
		f.rotation.y = rotate_toward(f.rotation.y, atan2(-going.x, -going.z), deg_to_rad(f.def.turn_speed * 0.6) * delta)
	f.home = f.global_position   # (giving up on you, it comes back to here)
	return true


## Is `who` in front of it, where it looks?
static func in_view(f: Fighter, who: Node3D) -> bool:
	var to := who.global_position - f.global_position
	to.y = 0.0
	return to.length() < 0.5 or rad_to_deg((-f.global_basis.z).angle_to(to)) <= f.def.round_view
