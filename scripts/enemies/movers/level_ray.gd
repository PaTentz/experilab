class_name LevelRay
extends RefCounted
## A straight line through the place: does the level (walls, floors, ceilings) stop it? Bodies don't count (you, enemies): it goes on
## through them. Every enemy looks, walks, leaps and aims with it.

const THROUGH := 6   ## this many bodies in a row at most


## The first thing of the level between `a` and `b` (what a physics ray says of it: "position", "normal"...), or empty. `by`: who asks, not in its own way (null: nobody).
static func hit(by: CollisionObject3D, space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, Layers.SOLID)
	var skip: Array[RID] = []
	if by != null:
		skip.append(by.get_rid())
	for i in THROUGH:
		q.exclude = skip
		var met := space.intersect_ray(q)
		if met.is_empty() or not (met["collider"] is CharacterBody3D):
			return met
		skip.append(met["rid"])
	return {}


## Is there anything of the level between `a` and `b`?
static func blocked(by: CollisionObject3D, space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	return not hit(by, space, a, b).is_empty()
