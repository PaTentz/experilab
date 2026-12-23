class_name ShotCrawl
## A shot that runs along the floor (ShotDef.crawls): over bumps and slopes, up a wall, over its top and down the other side. Until it has a floor
## under it, it falls. The one place for it, whether it flies by itself (Shot) or with hundreds of its kind (ShotRows).

const FALL := 30.0       ## it falls this fast to the floor, metres a second each second (unless its file has a gravity of its own)
const STEP := 0.6        ## it keeps hold of a floor that drops by this much, metres
const SAME := 0.999      ## two floors that face as nearly the same way as this are one


## The way it's off: level, as fast as it was fired (it falls by itself).
static func launch(velocity: Vector3) -> Vector3:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	return flat.normalized() * velocity.length() if flat.length() > 0.05 * velocity.length() else velocity


## One tick of it: [where to, its velocity, the way the surface under it faces (zero: in the air), the wall that ends it or {}].
static func step(def: ShotDef, space: PhysicsDirectSpaceState3D, at: Vector3, velocity: Vector3, surface: Vector3, radius: float, age: float, speed_k: float, goal: Vector3, delta: float) -> Array:
	if surface == Vector3.ZERO:   # (what it does along the floor is steered, its fall is its own)
		var flat := ShotFlight.steer(def, Vector3(velocity.x, 0.0, velocity.z), at, age, speed_k, Vector3(goal.x, at.y, goal.z) if goal != Vector3.INF else goal, delta)
		return _falls(def, space, at, Vector3(flat.x, velocity.y - (def.gravity if def.gravity > 0.0 else FALL) * delta, flat.z), radius, speed_k, goal, delta)
	var v := ShotFlight.steer(def, velocity, at, age, speed_k, goal, delta)
	if velocity.length() >= 0.001:
		v.y += def.gravity * delta   # (it holds on: nothing pulls it down)
	v = along(v, surface, velocity.normalized())
	var way := v.normalized()
	var to := at + v * delta
	var ahead := Shot.level_on(space, at, to + way * radius)
	if not ahead.is_empty():
		var n: Vector3 = ahead["normal"]
		if not def.climbs and n.y < 0.5:
			return [to, v, surface, ahead]
		return _onto(ahead, v, surface, radius)
	var under := Shot.level_on(space, to, to - surface * (radius + STEP))
	if not under.is_empty():
		return _onto(under, v, surface, radius)
	if def.climbs:   # (over the edge, and down the other side)
		var below := to - surface * (radius + 0.15)
		var side := Shot.level_on(space, below, below - way * (v.length() * delta + radius + 0.5))
		if not side.is_empty():
			return _onto(side, v, surface, radius)
	return [to, v, Vector3.ZERO, {}]


## `v`, along a surface that faces `n`, as fast as it was (straight at it: `else_way`, turned along it).
static func along(v: Vector3, n: Vector3, else_way := Vector3.ZERO) -> Vector3:
	var t := v - n * v.dot(n)
	if t.length() < 0.05 * v.length() or t.length() < 0.0001:
		t = else_way - n * else_way.dot(n)
	if t.length() < 0.0001:
		t = n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.UP)
	return t.normalized() * v.length()


static func _falls(def: ShotDef, space: PhysicsDirectSpaceState3D, at: Vector3, v: Vector3, radius: float, speed_k: float, goal: Vector3, delta: float) -> Array:
	var to := at + v * delta
	var hit := Shot.level_on(space, at, to + v.normalized() * radius)
	if hit.is_empty():
		return [to, v, Vector3.ZERO, {}]
	var n: Vector3 = hit["normal"]
	if not def.climbs and n.y < 0.5:   # (a wall)
		return [to, v, Vector3.ZERO, hit]
	var flat := Vector3(v.x, 0.0, v.z)
	var speed := flat.length()
	if speed < 0.5:   # (it came straight down: off to whoever it's after)
		speed = maxf(def.speed * speed_k, 0.5)
		flat = goal - at if goal != Vector3.INF else v
	return [(hit["position"] as Vector3) + n * radius, along(flat.normalized() * speed, n, Vector3.UP), n, {}]


# It goes on over what it met, turned with it.
static func _onto(hit: Dictionary, v: Vector3, surface: Vector3, radius: float) -> Array:
	var n: Vector3 = hit["normal"]
	var turned := v
	if surface.dot(n) < SAME:
		turned = (Quaternion(surface, n) if surface.dot(n) > -0.999 else Quaternion(v.normalized().cross(surface).normalized(), PI)) * v
	return [(hit["position"] as Vector3) + n * radius, along(turned, n, turned.normalized()), n, {}]
