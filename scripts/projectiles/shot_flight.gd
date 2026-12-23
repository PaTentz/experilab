class_name ShotFlight
## How a shot flies, from its file's numbers (ShotDef "Flight"): the one place for it, whether it flies by itself (Shot) or with hundreds of
## its kind (ShotRows).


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


## Its weave, sideways to its flight (0 without one).
static func weave(def: ShotDef, velocity: Vector3, age: float) -> Vector3:
	if def.wave <= 0.0 or velocity.length() < 0.01:
		return Vector3.ZERO
	return ShotShape.across(velocity) * sin(age * TAU * def.wave_rate) * def.wave


## Where on somebody a homing or re-aiming shot goes.
static func goal_on(who: Node3D) -> Vector3:
	return who.global_position + Vector3.UP * 0.9
