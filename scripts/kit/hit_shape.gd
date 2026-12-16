class_name HitShape
extends Area3D
## A place a fighter's move hits (docs/boss_kit.md, 4): put one anywhere under the fighter
## (on the limb that swings, so it follows the animation), give it a CollisionShape3D child,
## and name it; a move's HitDef names it, the animation switches it on and off. It never
## blocks or detects anything by itself (bullets pass through it): the fighter asks it,
## every tick it's on, whether you're inside.

const PLAYER_LAYER := 4   ## (the player's collision layer)


func _ready() -> void:
	monitoring = false
	monitorable = false
	collision_layer = 0
	collision_mask = 0


## The bodies of players inside it right now.
static var _q: PhysicsShapeQueryParameters3D


func players_inside() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for c in get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null or cs.disabled:
			continue
		if _q == null:   # (one query object, reused: this runs every tick of a strike)
			_q = PhysicsShapeQueryParameters3D.new()
		var q := _q
		q.shape = cs.shape
		q.transform = cs.global_transform
		q.collision_mask = PLAYER_LAYER
		for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 4):
			var b := hit["collider"] as Node3D
			if b != null and b.is_in_group("player") and not out.has(b):
				out.append(b)
	return out


## Does it touch a body given as a capsule [segment start, segment end, radius] (world space:
## Combat.hit_capsule)? How your swung weapons find what they hit (enemies are capsules, not
## bodies on the player's layer). Spheres, boxes and capsules; the segment is checked at a few
## points along it (bodies are short, shapes are big: close enough).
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
			var p := inv * a.lerp(b, i / 6.0)   # (in the shape's own space)
			var s := cs.shape
			var d := INF
			if s is SphereShape3D:
				d = p.length() - (s as SphereShape3D).radius
			elif s is BoxShape3D:
				var h := (s as BoxShape3D).size * 0.5
				d = (p - p.clamp(-h, h)).length()
			elif s is CapsuleShape3D:
				var cap_s := s as CapsuleShape3D
				var half := maxf(cap_s.height * 0.5 - cap_s.radius, 0.0)
				d = (p - Vector3(0.0, clampf(p.y, -half, half), 0.0)).length() - cap_s.radius
			if d * k <= r:
				return true
	return false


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


static var _combat_script: Script


static func _combat() -> Script:
	if _combat_script == null:
		_combat_script = load("res://scripts/combat/combat.gd")
	return _combat_script
