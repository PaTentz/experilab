class_name ShotFlight
## How a shot flies, from its file's numbers (ShotDef "Flight"): the one place for it, whether it flies by itself (Shot) or with hundreds of
## its kind (ShotRows).


const CIRCLE_OPENS := 0.4   ## (ShotDef.circles) seconds it takes to get out to its circle


## Its velocity this tick: it turns to `goal` (what it homes on; INF: nothing), curves, speeds up or slows, falls.
static func steer(def: ShotDef, velocity: Vector3, at: Vector3, age: float, speed_k: float, goal: Vector3, delta: float) -> Vector3:
	var speed := velocity.length()
	if speed < 0.001:
		return velocity
	var dir := velocity / speed
	if def.homing > 0.0 and age <= def.homing_for and goal != Vector3.INF:
		var want := (goal - at).normalized()
		var ang := dir.angle_to(want)
		if ang > 0.0001:
			dir = dir.slerp(want, minf(deg_to_rad(def.homing) * delta / ang, 1.0)).normalized()
	if def.curve != 0.0:
		dir = dir.rotated(Vector3.UP, deg_to_rad(def.curve) * delta)
	speed = clampf(speed + def.accel * speed_k * delta, def.min_speed * speed_k, def.max_speed * speed_k)
	var out := dir * speed
	out.y -= def.gravity * delta
	return out


## How big it is a tick later (its radius, as it grows: ShotDef.grows).
static func grown(def: ShotDef, radius: float, delta: float) -> float:
	return move_toward(radius, def.grows_to, absf(def.grows) * delta) if (def.grows_to - radius) * def.grows > 0.0 else radius


## Where it is while it circles (ShotDef.circles), `since` seconds in, round `centre`. `out`: the way it was fired (level) and, as its height, how
## high over their feet. It keeps this side of a wall.
static func circle(def: ShotDef, space: PhysicsDirectSpaceState3D, centre: Vector3, out: Vector3, since: float, radius: float) -> Vector3:
	var mid := centre + Vector3.UP * out.y
	var far := def.circles * smoothstep(0.0, CIRCLE_OPENS, since)
	var to := mid + Vector3(out.x, 0.0, out.z).rotated(Vector3.UP, deg_to_rad(def.circle_turn) * since) * far
	var wall := Shot.level_on(space, mid, to)
	if wall.is_empty():
		return to
	var hit: Vector3 = wall["position"]
	return hit.move_toward(mid, radius + 0.05)


## The way it's off round them (circle's `out`), fired that way from `from`.
static func circle_from(velocity: Vector3, from: Vector3, centre: Vector3) -> Vector3:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	flat = flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD
	return Vector3(flat.x, from.y - centre.y, flat.z)


## The round is over: its velocity as it flies off from `at`, at `goal` (INF: straight out from `centre`).
static func off_the_circle(def: ShotDef, at: Vector3, centre: Vector3, goal: Vector3, speed_k: float) -> Vector3:
	var way := goal - at if def.circle_aims and goal != Vector3.INF else Vector3(at.x - centre.x, 0.0, at.z - centre.z)
	return (way.normalized() if way.length() > 0.01 else Vector3.FORWARD) * maxf(def.speed * speed_k, 0.5)


## (ShotDef.circles) does it go round whoever fired it, or just fly off: it came out of another shot (`depth`), or was fired far from them?
static func starts_round(def: ShotDef, shooter: Variant, from: Vector3, depth: int) -> bool:
	if def.circles <= 0.0 or depth > 0 or not goes_round(shooter):
		return false
	var away := from - (shooter as Node3D).global_position
	return Vector2(away.x, away.z).length() <= def.circles + 1.0


## (ShotDef.circles) who it goes round is still there to go round.
static func goes_round(who: Variant) -> bool:
	return is_instance_valid(who) and (who as Node3D).is_inside_tree() and not (who is Fighter and (who as Fighter).health != null and (who as Fighter).health.is_dead)


## On its way back (ShotDef.returns_after), since `back_at`: straight at `home`, speeding up.
static func back_home(def: ShotDef, at: Vector3, home: Vector3, age: float, back_at: float, speed_k: float) -> Vector3:
	var k := clampf((age - back_at) / maxf(def.return_ramp, 0.01), 0.15, 1.0)
	return (home - at).normalized() * def.speed * speed_k * def.return_speed * k


## Its weave, sideways to its flight (0 without one).
static func weave(def: ShotDef, velocity: Vector3, age: float) -> Vector3:
	if def.wave <= 0.0 or velocity.length() < 0.01:
		return Vector3.ZERO
	return ShotShape.across(velocity) * sin(age * TAU * def.wave_rate) * def.wave


## Where on somebody a homing or re-aiming shot goes.
static func goal_on(who: Node3D) -> Vector3:
	return who.global_position + Vector3.UP * 0.9
