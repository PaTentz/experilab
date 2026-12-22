class_name ShotShape
## Which part of a shot can hit: one point for most, all of its length for a long one (ShotDef.long: a line, a cross or a ring lying
## across its flight). Shot asks it what's near its way, WallCuts and CutSlit how it lies.

const CROSS := [-45.0, -135.0]   ## (a cross) how its two cuts lie, on top of its slant: each is drawn from its upper end down
const RING_PARTS := 24           ## (a ring) it hits as this many straight pieces
const LOOK_ROUND := 1.6          ## (a long one) it's tested against a body this far along it, both ways from its nearest place...
const LOOK_STEP := 0.2           ## ...in steps of this many metres


## Half of a long one, from its middle to one end: across its flight, turned by its slant (zero for the others).
static func half(shot: Shot) -> Vector3:
	if shot.def.long <= 0.0:
		return Vector3.ZERO
	var way := shot.way()
	return across(way).rotated(way, deg_to_rad(shot.def.slant)) * shot.def.long * 0.5


## The straight pieces it's made of, from its middle: a start and an end each. None for one that's a point.
static func pieces(shot: Shot) -> PackedVector3Array:
	var out := PackedVector3Array()
	if shot.def.long <= 0.0:
		return out
	var way := shot.way()
	var h := half(shot)
	match shot.def.shape:
		ShotDef.Shape.CROSS:
			for turn: float in CROSS:
				var arm := h.rotated(way, deg_to_rad(turn))
				out.append(-arm)
				out.append(arm)
		ShotDef.Shape.RING:
			for i in RING_PARTS:
				out.append(h.rotated(way, TAU * i / RING_PARTS))
				out.append(h.rotated(way, TAU * (i + 1) / RING_PARTS))
		_:
			out.append(-h)
			out.append(h)
	return out


## The place of it nearest to `at` (both in the world).
static func nearest(shot: Shot, at: Vector3) -> Vector3:
	var all := pieces(shot)
	var mid := shot.global_position
	var best := mid
	var best_d := INF
	for i in range(0, all.size(), 2):
		var p := Geometry3D.get_closest_point_to_segment(at, mid + all[i], mid + all[i + 1])
		if p.distance_squared_to(at) < best_d:
			best = p
			best_d = p.distance_squared_to(at)
	return best


## Places along all of it (from its middle), close enough together that nobody fits between.
static func along(shot: Shot) -> PackedVector3Array:
	var all := pieces(shot)
	if all.is_empty():
		return PackedVector3Array([Vector3.ZERO])
	var out := PackedVector3Array()
	for i in range(0, all.size(), 2):
		var n := ceili(all[i].distance_to(all[i + 1]) / maxf(shot.radius + 0.25, 0.1)) + 1
		for k in n:
			out.append(all[i].lerp(all[i + 1], k / float(n - 1)))
	return out


## The nearest the path from `a` to `b`, of any part of it, comes to the line `c`-`d`; and by which part (from its middle).
static func near(shot: Shot, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> Array:
	var best := INF
	var by := Vector3.ZERO
	for o in _along_near(shot, (c + d) * 0.5 - (a + b) * 0.5):
		var far := Projectile.between(a + o, b + o, c, d)
		if far < best:
			best = far
			by = o
	return [best, by]


# Where along it a hit on a body round `at` (from its middle) can be: only the places near it, or one as wide as a hall would cost a lot.
static func _along_near(shot: Shot, at: Vector3) -> PackedVector3Array:
	var all := pieces(shot)
	if all.is_empty():
		return PackedVector3Array([Vector3.ZERO])
	var out := PackedVector3Array()
	for i in range(0, all.size(), 2):
		var a := all[i]
		var b := all[i + 1]
		var p := Geometry3D.get_closest_point_to_segment(at, a, b)
		if p.distance_to(at) > 4.0 + shot.radius:
			continue
		var long := a.distance_to(b)
		var on := a.distance_to(p)
		var from := maxf(on - LOOK_ROUND, 0.0)
		var to := minf(on + LOOK_ROUND, long)
		var n := maxi(ceili((to - from) / LOOK_STEP), 1)
		for k in n + 1:
			out.append(a.lerp(b, lerpf(from, to, k / float(n)) / long))
	return out


## To the right of something flying `way`.
static func across(way: Vector3) -> Vector3:
	var side := way.cross(Vector3.UP)
	return side.normalized() if side.length() > 0.01 else Vector3.RIGHT
