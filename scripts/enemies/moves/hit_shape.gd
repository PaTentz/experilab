class_name HitShape
extends Area3D
## A place a fighter's move hits (docs/boss_kit.md, 4): put one anywhere under the fighter
## (on the limb that swings, so it follows the animation), give it a CollisionShape3D child,
## and name it; a move's HitDef names it, the animation switches it on and off. It never
## blocks or detects anything by itself (bullets pass through it): the fighter asks it,
## every tick it's on, whether you're inside.

static var _q: PhysicsShapeQueryParameters3D   # (one, used again and again: this runs every tick of a strike)
static var _combat_script: Script


func _ready() -> void:
	monitoring = false
	monitorable = false
	collision_layer = 0
	collision_mask = 0


## The bodies of players inside it right now.
func players_inside() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for c in get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null or cs.disabled:
			continue
		if _q == null:
			_q = PhysicsShapeQueryParameters3D.new()
		var q := _q
		q.shape = cs.shape
		q.transform = cs.global_transform
		q.collision_mask = Layers.PLAYER
		for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 4):
			var b := hit["collider"] as Node3D
			if b != null and b.is_in_group("player") and not out.has(b):
				out.append(b)
	return out


## Does it touch a body given as a capsule [segment start, segment end, radius] (world space:
## Combat.hit_capsule)? How your swung weapons find what they hit (enemies are capsules, not
## bodies on the player's layer). The segment is checked at a few points along it (bodies are
## short, shapes are big: close enough).
func touches_capsule(cap: Array) -> bool:
	if cap.size() < 3:
		return false
	var a: Vector3 = cap[0]
	var b: Vector3 = cap[1]
	var r: float = cap[2]
	for c in get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null or cs.disabled:
			continue
		var xf := cs.global_transform
		var inv := xf.affine_inverse()
		var k := xf.basis.get_scale().x
		for i in 7:
			if ShapeMath.distance(cs.shape, inv * a.lerp(b, i / 6.0)) * k <= r:
				return true
	return false


## About how far it reaches from its middle, metres.
func reach() -> float:
	var r := 0.0
	for c in get_children():
		var cs := c as CollisionShape3D
		if cs != null and cs.shape != null:
			r = maxf(r, (ShapeMath.reach(cs.shape) + cs.position.length()) * cs.global_basis.get_scale().x)
	return r


## Show it in the Lab's hitbox view (viz hitboxes) while it's on.
func show_zone() -> void:
	var C = _combat()   # (looked up, not named: weapon scenes hold hit shapes, and Combat reads the weapon list)
	if not C.zones_on:   # (the hitbox view is off: nothing to draw, no cost)
		return
	for c in get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null:
			continue
		var s := cs.shape
		var at := cs.global_position
		var k := cs.global_basis.get_scale().x   # (its fighter's size grows it)
		if s is SphereShape3D:
			C.zone_sphere(at, (s as SphereShape3D).radius * k)
		elif s is BoxShape3D:
			C.zone_box(at, (s as BoxShape3D).size * cs.global_basis.get_scale())
		elif s is CapsuleShape3D:
			var cap := s as CapsuleShape3D
			if cap.height > cap.radius * 8.0:   # (a beam: balls along it)
				for i in 9:
					C.zone_sphere(at + cs.global_basis.y * cap.height * (i / 8.0 - 0.5), cap.radius * k)
			else:
				C.zone_sphere(at, maxf(cap.radius, cap.height * 0.5) * k)
		elif s is CylinderShape3D:
			var cyl := s as CylinderShape3D
			C.zone_cylinder(at, cyl.radius * k, at.y - cyl.height * 0.5 * k, at.y + cyl.height * 0.5 * k)


static func _combat() -> Script:
	if _combat_script == null:
		_combat_script = load("res://scripts/combat/combat.gd")
	return _combat_script
