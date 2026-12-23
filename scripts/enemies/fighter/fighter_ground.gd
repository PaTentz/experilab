class_name FighterGround
extends RefCounted
## Where a fighter goes between its attacks: it circles you (FighterDef.circle_speed), and gets out of your sight while you're too high up
## for it (FighterDef.hide_out_of_reach). What it remembers of that (which way, where to) is a Ground, one for each fighter (Fighter.ground).

## One fighter's memory of where it's going.
class Ground:
	extends RefCounted
	var way := 0.0          ## circling: 1 or -1 (which way round you)
	var way_left := 0.0     ## seconds it still goes that way
	var stuck := 0.0        ## seconds it hardly moved (a wall: it turns back)
	var sees := true        ## it saw you at the last look
	var look_in := 0.0
	var high := 0.0         ## seconds you've been out of its reach
	var cover := Vector3.INF   ## where it hides (INF: nowhere yet)
	var cover_in := 0.0
	var view := Vector3.INF    ## where it goes to see you again, with you above it (INF: straight to you)
	var view_in := 0.0


const LOOK := 0.2          ## it looks for you this often (seconds: a look costs a ray or two)
const HIGH_FOR := 0.7      ## you have to be up there this long (a jump isn't enough)
const COVER_LOOK := 0.5    ## it looks for a hiding place this often (seconds)
const VIEW_RISE := 1.5     ## you stand this much higher (metres): walking up to you ends under your ledge, blind
const COVER_RINGS: Array[float] = [2.0, 3.5, 5.0, 7.0, 9.0, 12.0, 15.0, 19.0]   ## how far from it it looks (metres)
const COVER_WAYS := 16     ## ...in this many directions
const AHEAD_FROM := 0.75   ## you go at least this share of its own speed: it heads you off (slower, it just comes)
const AHEAD_SIDE := 2.5    ## it waits this far beside your way (metres): never in it, nothing stops you running
const SIDE_FAR := 8.0      ## a dodge takes it about this far (metres)


## Does it see you (looked up a few times a second)?
static func sees_now(f: Fighter, delta: float) -> bool:
	var g := f.ground
	g.look_in -= delta
	if g.look_in <= 0.0:
		g.look_in = LOOK
		g.sees = f.sees(f.target)
		if g.sees:
			g.view = Vector3.INF
	return g.sees


## It lost sight of you: where to go. To you; but once it's close and you're up on something, to the
## nearest place it sees you from (right under your ledge it never would), until it does.
static func look_for(f: Fighter, delta: float) -> Vector3:
	var g := f.ground
	var to := f.target.global_position
	g.view_in -= delta
	if g.view_in <= 0.0:
		g.view_in = COVER_LOOK
		if g.view != Vector3.INF and not FighterSenses.sees_from(f, g.view, f.target):
			g.view = Vector3.INF
		var near := Vector2(to.x - f.global_position.x, to.z - f.global_position.z).length() < f.def.keep_distance
		if g.view == Vector3.INF and near and to.y - f.global_position.y > VIEW_RISE:
			g.view = find_spot(f, func(p: Vector3) -> bool: return FighterSenses.sees_from(f, p, f.target))
	return g.view if g.view != Vector3.INF else to


## Round you at `want` metres, at its circle_speed (or at `base` m/s: above 0); now and then, or when a wall stops it, the
## other way.
static func circle(f: Fighter, want: float, apart: Vector3, delta: float, base := 0.0) -> void:
	var g := f.ground
	var pace := f.top_speed(base if base > 0.0 else f.def.circle_speed)
	g.way_left -= delta
	var v := f.get_real_velocity()
	g.stuck = g.stuck + delta if Vector2(v.x, v.z).length() < pace * f.stride * 0.3 else 0.0
	if g.way == 0.0 or g.way_left <= 0.0:
		g.way = 1.0 if f.rng.randf() < 0.5 else -1.0
		g.way_left = f.rng.randf_range(f.def.circle_turn.x, maxf(f.def.circle_turn.y, f.def.circle_turn.x))
	elif g.stuck > 0.5:
		g.way = -g.way
		g.stuck = 0.0
		g.way_left = maxf(f.def.circle_turn.x, 1.0)
	var out := -f.flat_to_target()
	var at := f.target.global_position
	f.walk(Vector3(at.x, f.mover.level(f), at.z) + out.rotated(Vector3.UP, g.way * 0.4) * want + apart, pace, delta)


## You're too fast to run after (FighterDef.gets_ahead): the place on your way where it can be before you, a little to the
## side of it. Each one picks another, so they're spread along it. INF: just come.
static func ahead(f: Fighter) -> Vector3:
	var pace := f.top_speed(f.def.walk_speed)
	if f.def.gets_ahead <= 0.0 or Foresight.speed(f.target) < pace * AHEAD_FROM:
		return Vector3.INF
	var mine := f.get_instance_id() % 7
	var p := Foresight.meet(f, f.target, pace, 0.4 + 0.15 * mine, f.def.gets_ahead)
	if p == Vector3.INF:
		return Vector3.INF
	var v := (f.target as CharacterBody3D).velocity if f.target is CharacterBody3D else Vector3.FORWARD
	var side := Vector3(-v.z, 0.0, v.x).normalized() * AHEAD_SIDE
	return p + (side if (p + side).distance_squared_to(f.global_position) < (p - side).distance_squared_to(f.global_position) else -side)


## Behind your back, `want` metres off; from in front of you it goes round you, not through you.
static func behind(f: Fighter, want: float) -> Vector3:
	var back := -FighterSenses.way_of_view(f.target)
	back.y = 0.0
	back = back.normalized() if back.length() > 0.01 else Vector3.BACK
	var now := -f.flat_to_target()
	var turn := now.signed_angle_to(back, Vector3.UP)
	var far := want if absf(turn) < 1.2 else maxf(want, 6.0)
	return f.target.global_position + now.rotated(Vector3.UP, clampf(turn, -0.9, 0.9)) * far


## Floor under it all the way along a dodge `way` (a wall on the way ends it there: fine).
static func floor_along(f: Fighter, way: Vector3) -> bool:
	var space := f.get_world_3d().direct_space_state
	way.y = 0.0
	var d := 1.5
	while d <= SIDE_FAR:
		var p := f.global_position + way.normalized() * d
		if LevelRay.blocked(f, space, f.global_position + Vector3.UP * 0.9, p + Vector3.UP * 0.9):
			return true
		if not LevelRay.blocked(f, space, p + Vector3.UP * 0.9, p + Vector3.DOWN * 1.2):
			return false
		d += 1.3
	return true


## Floor all the way from it to you (or to `there`): no hole, no drop, nothing in the way at knee height.
static func way_clear(f: Fighter, there := Vector3.INF) -> bool:
	var space := f.get_world_3d().direct_space_state
	var a := f.global_position
	var b := f.target.global_position if there == Vector3.INF else there
	if LevelRay.blocked(f, space, a + Vector3.UP * 0.9, b + Vector3.UP * 0.9):
		return false
	var steps := maxi(ceili(a.distance_to(b) / 1.5), 1)
	for i in range(1, steps):
		var p := a.lerp(b, float(i) / steps)
		if not LevelRay.blocked(f, space, p + Vector3.UP * 0.9, p + Vector3.DOWN * 1.3):
			return false
	return true


## You're higher than any of its attacks reaches, and stay there. (One with an attack that minds no
## height always reaches you.)
static func out_of_reach(f: Fighter, delta: float) -> bool:
	var reach := -1.0
	for m in f.moves:
		if m != null and m.is_attack():
			if m.max_rise <= 0.0 or not f.mover.from_here(m):   # (one it does from up there: it can fly to you)
				return false
			reach = maxf(reach, m.max_rise)
	var g := f.ground
	if reach < 0.0 or f.target.global_position.y - f.global_position.y <= reach:
		g.high = 0.0
		g.cover = Vector3.INF
		return false
	g.high += delta
	return g.high > HIGH_FOR


## To the nearest place you can't see, and there it stays. Nowhere like that: away from you.
static func hide(f: Fighter, delta: float) -> void:
	var g := f.ground
	g.cover_in -= delta
	if g.cover_in <= 0.0:
		g.cover_in = COVER_LOOK
		if not hidden_at(f, f.global_position):
			if g.cover == Vector3.INF or not hidden_at(f, g.cover):
				g.cover = find_cover(f)
		else:
			g.cover = f.global_position
	if g.cover == Vector3.INF:
		f.walk(f.from_itself(f.flat_to_target() * -4.0), f.top_speed(f.def.walk_speed), delta)
	elif Vector2(g.cover.x - f.global_position.x, g.cover.z - f.global_position.z).length() > 0.4:
		f.walk(g.cover, f.top_speed(f.def.walk_speed), delta)
	else:
		f.hold(delta)


## The nearest spot on the ground round it where you don't see it (INF: none).
static func find_cover(f: Fighter) -> Vector3:
	return find_spot(f, func(p: Vector3) -> bool: return hidden_at(f, p))


## The nearest spot on the ground round it that is `ok` (INF: none).
static func find_spot(f: Fighter, ok: Callable) -> Vector3:
	var space := f.get_world_3d().direct_space_state
	var map := f.get_world_3d().navigation_map
	var has_nav := NavigationServer3D.map_get_iteration_id(map) > 0 \
		and NavigationServer3D.map_get_closest_point(map, f.global_position).distance_to(f.global_position) < 2.5   # (it stands off the navmesh: rays instead, as NavPath goes straight)
	for r in COVER_RINGS:
		for i in COVER_WAYS:
			var p := f.global_position + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / COVER_WAYS) * r
			if has_nav:
				var on := NavigationServer3D.map_get_closest_point(map, p)
				if Vector2(on.x - p.x, on.z - p.z).length() > 0.5 or absf(on.y - p.y) > 2.0:   # (inside a wall, off the edge)
					continue
				p = on
			elif not LevelRay.blocked(f, space, p + Vector3.UP, p + Vector3.DOWN) \
					or LevelRay.blocked(f, space, f.global_position + Vector3.UP * 0.5, p + Vector3.UP * 0.5):   # (no floor, or no straight way there)
				continue
			if ok.call(p):
				return p
	return Vector3.INF


## Standing at `p`, would you not see it (its whole height behind something)?
static func hidden_at(f: Fighter, p: Vector3) -> bool:
	var space := f.get_world_3d().direct_space_state
	var eye := f.target.global_position + Vector3.UP * FighterSenses.HEAD
	var c := f.get_hit_capsule()
	var tall: float = (c[1] as Vector3).y + float(c[2]) - f.global_position.y
	return LevelRay.blocked(f, space, eye, p + Vector3.UP * tall) and LevelRay.blocked(f, space, eye, p + Vector3.UP * 0.3)
