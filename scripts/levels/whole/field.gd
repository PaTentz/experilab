class_name Field
extends RefCounted
## One simple shape as a distance ("how far is this point from it, below 0 inside"), what a Whole melts
## together (docs/level_pieces.md, "Whole"). A Piece says which ones it's made of (Piece.fields()).

enum Kind { BOX, CONE, BALL, VAULT, TUBE, ARCH, BUTTRESS }

var kind := Kind.BOX
var xf := Transform3D()     ## where it is (in the Whole's space, once it's in one)
var inv := Transform3D()    ## (its inverse: set by place())
var a := Vector3.ZERO       ## its numbers: what they mean depends on the kind (see the makers below)
var b := Vector3.ZERO
var path := PackedVector3Array()   ## (TUBE: the middle of its floor, point by point)
var carves := false         ## cuts a hole instead of adding
var blend := 0.0            ## how softly it joins what's there, metres
var look := 0               ## which of the Whole's surfaces it's made of
var box := AABB()           ## all it can reach (in the Whole's space)


## A box: half its size, its middle at `at`.
static func box_of(at: Transform3D, size: Vector3) -> Field:
	return _made(Kind.BOX, at, size * 0.5, Vector3.ZERO, AABB(size * -0.5, size))


## A cylinder or cone standing on its origin.
static func cone_of(at: Transform3D, bottom: float, top: float, height: float) -> Field:
	var r := maxf(bottom, top)
	return _made(Kind.CONE, at, Vector3(bottom, top, height), Vector3.ZERO, AABB(Vector3(-r, 0, -r), Vector3(r * 2, height, r * 2)))


## A ball round its origin; what's under `cut` (its own height, from its middle) is left out.
static func ball_of(at: Transform3D, radius: float, cut: float) -> Field:
	return _made(Kind.BALL, at, Vector3(radius, cut, 0), Vector3.ZERO, AABB(Vector3(-radius, maxf(cut, -radius), -radius), Vector3(radius * 2, radius - maxf(cut, -radius), radius * 2)))


## A round room: a flat floor at its origin, straight walls, a dome.
static func vault_of(at: Transform3D, radius: float, walls: float, dome: float) -> Field:
	return _made(Kind.VAULT, at, Vector3(radius, walls, maxf(dome, 0.01)), Vector3.ZERO, AABB(Vector3(-radius, 0, -radius), Vector3(radius * 2, walls + dome, radius * 2)))


## A passage along a path (the middle of its floor): a flat floor, straight walls, a round top.
static func tube_of(at: Transform3D, along: PackedVector3Array, width: float, walls: float, dome: float) -> Field:
	var around := AABB(along[0], Vector3.ZERO)
	for p in along:
		around = around.expand(p)
	var f := _made(Kind.TUBE, at, Vector3(width * 0.5, walls, maxf(dome, 0.01)), Vector3.ZERO, around.grow(maxf(width * 0.5, walls + dome)))
	f.path = along
	return f


## A rib over a way: `width` and `height` of the opening under it, how thick it is at its feet and at its
## top, how deep it is. `round_by` 0 = a flat band, 1 = round like a bone.
static func arch_of(at: Transform3D, width: float, height: float, feet: float, top: float, deep: float, round_by: float) -> Field:
	var out := width * 0.5 + maxf(feet, top)
	return _made(Kind.ARCH, at, Vector3(width * 0.5, height, deep * 0.5), Vector3(feet, top, round_by), AABB(Vector3(-out, 0, -deep), Vector3(out * 2, height + maxf(feet, top), deep * 2)))


## A support that swells out of a wall behind it (toward -z): how wide, how high, how far out at its
## bottom and at its top.
static func buttress_of(at: Transform3D, width: float, height: float, bottom: float, top: float) -> Field:
	var out := maxf(bottom, top)
	return _made(Kind.BUTTRESS, at, Vector3(width * 0.5, height, 0), Vector3(bottom, top, 0), AABB(Vector3(-width * 0.5, 0, -out), Vector3(width, height, out + 1.0)))


static func _made(k: Kind, at: Transform3D, n: Vector3, m: Vector3, around: AABB) -> Field:
	var f := Field.new()
	f.kind = k
	f.a = n
	f.b = m
	f.box = around
	f.place(at)
	return f


## Moved by `by` (from its piece's space to the Whole's).
func place(by: Transform3D) -> Field:
	box = by * box
	xf = by * xf
	inv = xf.affine_inverse()
	return self


## How far `at` is from it (the Whole's space); below 0 inside.
func dist(at: Vector3) -> float:
	var p := inv * at
	match kind:
		Kind.BOX:
			var q := p.abs() - a
			return Vector3(maxf(q.x, 0.0), maxf(q.y, 0.0), maxf(q.z, 0.0)).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0)
		Kind.CONE:
			var r := lerpf(a.x, a.y, clampf(p.y / a.z, 0.0, 1.0))
			var lean := absf(a.x - a.y) / a.z
			var side := (sqrt(p.x * p.x + p.z * p.z) - r) / sqrt(1.0 + lean * lean)
			return _cap(side, maxf(-p.y, p.y - a.z))
		Kind.BALL:
			return _cap(p.length() - a.x, a.y - p.y)
		Kind.VAULT:
			return _cap(_dome(sqrt(p.x * p.x + p.z * p.z), p.y), -p.y)
		Kind.TUBE:
			return _tube(p)
		Kind.ARCH:
			var up := clampf(p.y / a.y, 0.0, 1.0)
			var th := lerpf(b.x, b.y, up)
			var dome := a.x if a.y > a.x else a.y
			var walls := a.y - dome
			var s := Vector2(p.x, maxf(p.y - walls, 0.0) * a.x / dome).length() - a.x
			s = absf(s - th * 0.5) - th * 0.5
			var z := absf(p.z) - a.z * lerpf(1.25, 0.85, up)
			var flat := _cap(s, z)
			if b.z > 0.0:
				var rr := Vector2((s + th * 0.5) / maxf(th * 0.5, 0.05), (z + a.z) / maxf(a.z, 0.05)).length() - 1.0
				flat = lerpf(flat, rr * minf(th * 0.5, a.z), b.z)
			return maxf(flat, -p.y)
		Kind.BUTTRESS:
			var t := clampf(p.y / a.y, 0.0, 1.0)
			var out := lerpf(b.x, b.y, 1.0 - (1.0 - t) * (1.0 - t))
			var side := absf(p.x) / (a.x * lerpf(1.0, 0.72, t))
			var swell := cos(minf(side, 1.0) * PI * 0.5)   # (round across, so a wall-run goes over it, not into it)
			return _cap((-p.z - out * swell * swell) * 0.75, maxf(maxf(p.z - 1.0, absf(p.x) - a.x), maxf(-p.y, p.y - a.y)))
	return 1.0e6


# Both at once (the corner between them stays a corner).
static func _cap(u: float, v: float) -> float:
	return Vector2(maxf(u, 0.0), maxf(v, 0.0)).length() + minf(maxf(u, v), 0.0)


# Straight walls `a.x` from the middle up to `a.y`, then a dome `a.z` high.
func _dome(out: float, up: float) -> float:
	if up <= a.y:
		return out - a.x
	var k := a.x / a.z
	return (Vector2(out, (up - a.y) * k).length() - a.x) * minf(1.0, 1.0 / k)


func _tube(p: Vector3) -> float:
	var best := 1.0e6
	var mid := a.y * 0.5
	for i in path.size() - 1:
		var from := path[i]
		var along := path[i + 1] - from
		var l := along.length()
		var dir := along / l
		var side := dir.cross(Vector3.UP).normalized()
		var up := side.cross(dir)
		var q := p - from
		var t := q.dot(dir)
		var over := maxf(maxf(-t, t - l), 0.0)   # (past this bit's end: the next bit has it, or it's the passage's end)
		if over > 0.0 and (Vector3(q.dot(side), q.dot(up) - mid, over).length() - a.x - a.y - a.z) > best:
			continue
		var out := absf(q.dot(side))
		var ends := over > 0.0 and ((t < 0.0 and i == 0) or (t > l and i == path.size() - 2))
		if over > 0.0 and not ends:   # (a bend: round its outer side, so no wedge of rock is left between two bits)
			out = Vector2(out, over).length()
		var d := _cap(_dome(out, q.dot(up)), -q.dot(up))
		if ends:
			d = Vector2(maxf(d, 0.0), over).length()
		elif over <= 0.0:   # (inside: its end wall may be nearer than its sides)
			if i == 0:
				d = maxf(d, -t)
			if i == path.size() - 2:
				d = maxf(d, t - l)
		best = minf(best, d)
	return best
