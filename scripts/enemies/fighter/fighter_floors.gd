class_name FighterFloors
extends RefCounted
## You're on another floor than a walking fighter: it comes to yours (docs/boss_kit.md, "Getting around"). By the
## ramps and stairs (the navmesh); one that can (FighterDef.jumps_floors) leaps up or down to your
## floor as soon as an arc fits. No way up at all: whatever it does otherwise (it waits, or hides).

## What one fighter remembers of it.
class Floors:
	extends RefCounted
	var at := Vector3.INF    ## where you last stood
	var away := 0.0          ## seconds you've been on another floor
	var coming := false      ## it's on its way there (it doesn't turn back half way up a ramp because it can see you from it)
	var clear := false       ## floor all the way to you
	var clear_in := 0.0
	var look_in := 0.0
	var way := false         ## there is a way on foot
	var way_in := 0.0
	var first := 0           ## (it tries the places round you a few at a time)
	var stuck := 0.0         ## seconds it has been walking to you without getting anywhere
	var was := Vector3.INF   ## ...from here

const OTHER := 1.5         ## this much higher or lower than it stands is another floor (metres)
const WAIT := 0.5          ## you have to be there this long (a jump over it isn't enough)
const LOOK := 0.25         ## it looks for a leap this often (seconds)
const TRIES := 4           ## ...this many places each time
const PLACES := 24
const BESIDE := 8          ## ...and this many more right beside you, for one that leaps there (FighterDef.leaps_beside_you)
const LIP := 0.35          ## it steps up onto an edge this high (the side of a ramp's low end), metres
const STEPS: Array[float] = [0.2, 0.4]   ## ...and this far in over it, or, if that's not enough to stand there, this far (metres)
const STUCK := 1.0         ## it has got nowhere for this long: it leaps out of where it is (seconds)
const FAR := 20.0          ## it doesn't leap further than this along the ground (metres)


## You're on a floor none of its attacks reaches from where it is, and there's a way to it: it comes
## (true: that's its walking done this tick).
static func come(f: Fighter, delta: float) -> bool:
	var g := f.floors
	var who := f.target as CharacterBody3D
	if who == null or not f.mover.walks():
		return false
	if who.is_on_floor() or g.at == Vector3.INF:
		g.at = who.global_position
	var rise := g.at.y - f.global_position.y
	g.clear_in -= delta
	if g.clear_in <= 0.0:
		g.clear_in = LOOK
		g.clear = (g.coming or _needs_way(f)) and FighterGround.way_clear(f)
	var there := absf(rise) < OTHER and (g.clear if g.coming or _needs_way(f) else true)   # (as high as you, but a hole between: not there yet)
	if there or (not g.coming and _reaches(f, rise) and FighterGround.sees_now(f, delta)):
		g.away = 0.0
		g.stuck = 0.0
		g.coming = false
		return false
	g.away += delta
	if g.away < WAIT:
		return false
	g.look_in -= delta
	if f.def.jumps_floors > 0.0 and g.look_in <= 0.0 and f.is_on_floor():
		g.look_in = LOOK
		if rise <= f.def.jumps_floors and _leap_there(f):
			return true
	g.way_in -= delta
	if g.way_in <= 0.0:
		g.way_in = 1.0
		g.way = _way_there(f, g.at)
	g.coming = g.way
	if not g.way:
		return false
	if g.was.distance_to(f.global_position) > 0.7:
		g.was = f.global_position
		g.stuck = 0.0
	g.stuck += delta
	if g.stuck > 0.2 and f.is_on_floor():
		step_up(f, _heading(f))
	if g.stuck > STUCK and f.def.jumps_floors > 0.0 and f.is_on_floor():
		g.stuck = 0.0
		if _leap_out(f):
			return true
	f.walk(g.at, f.top_speed(f.def.walk_speed), delta)
	return true


# Which way it's walking (flat; zero = nowhere).
static func _heading(f: Fighter) -> Vector3:
	var nav: Variant = f.mover.get("nav")
	var to := f.floors.at
	if nav is NavPath:
		for p: Vector3 in (nav as NavPath).path.slice((nav as NavPath)._i):
			to = p
			if Vector2(p.x - f.global_position.x, p.z - f.global_position.z).length() > 1.0:
				break
	to -= f.global_position
	to.y = 0.0
	return to.normalized()


## A low edge stops its feet where its way (`to`: that way, flat) goes on: up onto it, just as high as it is. True: it's up there.
static func step_up(f: Fighter, to: Vector3) -> bool:
	var way := Vector3(to.x, 0.0, to.z).normalized()
	var xf := f.global_transform
	if way == Vector3.ZERO or not f.test_move(xf, way * STEPS[-1]) or f.test_move(xf, Vector3.UP * LIP):
		return false
	xf.origin += Vector3.UP * LIP
	for far in STEPS:
		if f.test_move(xf, way * far):
			return false
		var up := xf.translated(way * far)
		var edge := KinematicCollision3D.new()
		if f.test_move(up, Vector3.DOWN * (LIP + 0.05), edge) and edge.get_normal().y > 0.75:   # (else there's nothing up there to stand on)
			f.global_position = up.origin + edge.get_travel()
			return true
	return false


# It's somewhere its body can't walk out of (a low corner under a ramp): over to the nearest floor it can walk on.
static func _leap_out(f: Fighter) -> bool:
	var space := f.get_world_3d().direct_space_state
	var ahead := _heading(f) if _heading(f) != Vector3.ZERO else Vector3.FORWARD
	for turn: float in [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]:   # (the way it was going first: not back into the corner)
		for far: float in [2.5, 4.5, 7.0]:
			var p := f.global_position + ahead.rotated(Vector3.UP, deg_to_rad(turn)) * far
			var floor_hit := LevelRay.hit(f, space, p + Vector3.UP * 2.5, p + Vector3.DOWN * 1.5)
			if not floor_hit.is_empty() and _leap_to(f, floor_hit["position"], [0.5, 1.5]):
				return true
	return false


# The floor at `p` is one it can walk on from (its navmesh is there): not a low corner it would be stuck in.
static func _walks_at(f: Fighter, p: Vector3) -> bool:
	var map := f.get_world_3d().navigation_map
	if not NavPath.enabled or NavigationServer3D.map_get_iteration_id(map) == 0:
		return true
	var on := NavigationServer3D.map_get_closest_point(map, p)
	return Vector2(on.x - p.x, on.z - p.z).length() < 0.6 and absf(on.y - p.y) < 1.0


# All its attacks want floor all the way to you (a charge).
static func _needs_way(f: Fighter) -> bool:
	var any := false
	for m in f.moves:
		if m != null and m.is_attack() and f.mover.from_here(m):
			if not m.needs_way:
				return false
			any = true
	return any


# One of its attacks goes this high, or this low.
static func _reaches(f: Fighter, rise: float) -> bool:
	for m in f.moves:
		if m != null and m.is_attack() and f.mover.from_here(m) and (not m.needs_way or f.floors.clear) and (m.max_rise <= 0.0 or rise <= m.max_rise) and (m.max_drop <= 0.0 or rise >= -m.max_drop):
			return true
	return false


static func _way_there(f: Fighter, to: Vector3) -> bool:
	var map := f.get_world_3d().navigation_map
	if not NavPath.enabled or NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var p := NavigationServer3D.map_get_path(map, f.global_position, to, true)
	return p.size() > 1 and p[0].distance_to(f.global_position) < 2.5 and p[-1].distance_to(to) < 2.5


# A place round you on your floor it can leap to from here: there it goes.
static func _leap_there(f: Fighter) -> bool:
	var g := f.floors
	var space := f.get_world_3d().direct_space_state
	var places := PLACES + (BESIDE if f.def.leaps_beside_you > 0.0 else 0)
	for i in TRIES:
		var n := (g.first + i) % places
		@warning_ignore("integer_division")
		var far: float = [4.5, 8.0, 12.0, f.def.leaps_beside_you][n / 8]
		var p := g.at + Vector3.FORWARD.rotated(Vector3.UP, TAU * ((n % 8) + 0.5 * float(n >= 8)) / 8.0) * far
		var floor_hit := LevelRay.hit(f, space, p + Vector3.UP * 1.2, p + Vector3.DOWN * 0.8)
		if floor_hit.is_empty() or (floor_hit["normal"] as Vector3).y < 0.7 or LevelRay.blocked(f, space, g.at + Vector3.UP, p + Vector3.UP):
			continue
		if _leap_to(f, floor_hit["position"], [1.5, 3.5, 6.0]):
			return true
	g.first = (g.first + TRIES) % places
	return false


# Off it goes to the floor at `p`, with the lowest of these arcs its body fits through. False: none, or it couldn't walk on there.
static func _leap_to(f: Fighter, p: Vector3, arcs: Array) -> bool:
	var to := p + Vector3.UP * 0.03
	var flat := Vector2(to.x - f.global_position.x, to.z - f.global_position.z).length()
	if flat > FAR or not _walks_at(f, p):
		return false
	for h: float in arcs:
		if FighterLeaps.body_fits(f, f.global_position + Vector3.UP * 0.05, to, h):
			var face := atan2(f.global_position.x - to.x, f.global_position.z - to.z) if flat > 0.1 else f.rotation.y
			if f.def.turn_ease <= 0.0:
				f.rotation.y = face
			f.flight = FighterLeaps.Leap.new(f.global_position, to, clampf(0.45 + f.global_position.distance_to(to) * 0.03 + h * 0.03, 0.5, 1.3), h)
			f.flight.to_floor = true
			f.flight.face = face
			Sfx.play_def(f.def.floor_jump_sound, f.global_position + Vector3.UP)
			f.floors.away = 0.0
			f.floors.first = 0
			f.jumped_floors.emit(to)
			return true
	return false
