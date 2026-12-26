class_name ShapeMath
extends RefCounted
## Plain sums about a collision shape (a ball, a box, a capsule, a cylinder): how far something is from it, how big it is. For what your hits
## land on (BodyPart, FighterBody) and what swings at you or them (HitShape). All but capsule_of are in the shape's own space: a node scaled
## up doesn't count, whoever asks says so.


## Half its size along each side; no other kind of shape is known (zero).
static func half(s: Shape3D) -> Vector3:
	if s is SphereShape3D:
		return Vector3.ONE * (s as SphereShape3D).radius
	if s is BoxShape3D:
		return (s as BoxShape3D).size * 0.5
	if s is CapsuleShape3D:
		var cap := s as CapsuleShape3D
		return Vector3(cap.radius, cap.height * 0.5, cap.radius)
	if s is CylinderShape3D:
		var cyl := s as CylinderShape3D
		return Vector3(cyl.radius, cyl.height * 0.5, cyl.radius)
	return Vector3.ZERO


## How far `p` is from its surface (below 0: inside it). INF: a kind of shape it doesn't know.
static func distance(s: Shape3D, p: Vector3) -> float:
	var h := half(s)
	if s is SphereShape3D:
		return p.length() - h.x
	if s is BoxShape3D:
		var q := p.abs() - h
		return Vector3(maxf(q.x, 0.0), maxf(q.y, 0.0), maxf(q.z, 0.0)).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0)
	if s is CapsuleShape3D:
		var up := maxf(h.y - h.x, 0.0)
		return (p - Vector3(0.0, clampf(p.y, -up, up), 0.0)).length() - h.x
	if s is CylinderShape3D:
		var out := Vector2(p.x, p.z).length() - h.x
		var over := absf(p.y) - h.y
		return Vector2(maxf(out, 0.0), maxf(over, 0.0)).length() + minf(maxf(out, over), 0.0)
	return INF


## How far its furthest point is from its middle.
static func reach(s: Shape3D) -> float:
	var h := half(s)
	if s is BoxShape3D:
		return h.length()
	return Vector2(h.x, h.y).length() if s is CylinderShape3D else h.y


## Where it is in the world as [segment start, segment end, radius], `grow` metres bigger all round: a box becomes the capsule
## along its longest side that holds it, a sphere a ball.
static func capsule_of(cs: CollisionShape3D, grow := 0.0) -> Array:
	var xf := cs.global_transform
	var s := cs.shape
	var c := xf.origin
	if s is SphereShape3D:
		return [c, c, (s as SphereShape3D).radius * xf.basis.get_scale().x + grow]
	var h := half(s)
	if h == Vector3.ZERO:
		return [c, c, 0.3 + grow]
	# (No lists made on the way: every part of every enemy is asked for this, tick after tick.)
	var side := xf.basis.x * h.x
	var up := xf.basis.y * h.y
	var deep := xf.basis.z * h.z
	var wide := side.length()
	var high := up.length()
	var far := deep.length()
	var r := maxf(high, far)
	var along := side
	var long := wide
	if wide < high or wide < far:   # (two as long: the first of them)
		along = up if high >= far else deep
		long = high if high >= far else far
		r = maxf(wide, far if high >= far else high)
	along = along.normalized() * maxf(long - r, 0.0)
	return [c - along, c + along, r + grow]


## For what nothing in the physics world looks for or meets (a body part, the place a move hits: only its shapes are read, by scripts): it stays
## where it came in there, instead of being moved along every tick for nobody. Call it each time it comes into the tree.
## (Godot's own view of the collision shapes draws them where they are in that world: with it on they do go along.)
static func only_asked(body: CollisionObject3D) -> void:
	body.set_notify_transform(body.get_tree().debug_collisions_hint)
