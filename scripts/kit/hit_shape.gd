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


## Show it in the Lab's hitbox view (viz hitboxes) while it's on.
func show_zone() -> void:
	if not Combat.zones_on:   # (the hitbox view is off: nothing to draw, no cost)
		return
	for c in get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null:
			continue
		var s := cs.shape
		var at := cs.global_position
		var k := cs.global_basis.get_scale().x   # (its fighter's size grows it)
		if s is SphereShape3D:
			Combat.zone_sphere(at, (s as SphereShape3D).radius * k)
		elif s is BoxShape3D:
			Combat.zone_box(at, (s as BoxShape3D).size * cs.global_basis.get_scale())
		elif s is CapsuleShape3D:
			var cap := s as CapsuleShape3D
			Combat.zone_sphere(at, maxf(cap.radius, cap.height * 0.5) * k)
		elif s is CylinderShape3D:
			var cyl := s as CylinderShape3D
			Combat.zone_cylinder(at, cyl.radius * k, at.y - cyl.height * 0.5 * k, at.y + cyl.height * 0.5 * k)
