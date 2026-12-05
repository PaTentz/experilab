class_name Combat
extends RefCounted
## Shared helpers for anything damageable (group "enemies", has take_hit()).
## Enemies can describe their body with get_hit_capsule() -> [a, b, radius];
## without it they get the practice-target capsule.

const DEFAULT_RADIUS := 0.6


static func enemies(tree: SceneTree) -> Array[Node]:
	return tree.get_nodes_in_group("enemies")


## [segment start, segment end, radius] in world space.
static func hit_capsule(enemy: Node) -> Array:
	if enemy.has_method("get_hit_capsule"):
		return enemy.call("get_hit_capsule")
	var base := (enemy as Node3D).global_position
	return [base + Vector3.UP * 0.6, base + Vector3.UP * 1.6, DEFAULT_RADIUS]


static func center(enemy: Node) -> Vector3:
	var c := hit_capsule(enemy)
	return (c[0] + c[1]) * 0.5


static func is_alive(enemy: Node) -> bool:
	var h: Node = enemy.get_node_or_null("HealthComponent")
	return h == null or not h.get("is_dead")


## Closest point on the enemy's body to a point (for punches, explosions).
static func closest_point(enemy: Node, to: Vector3) -> Vector3:
	var c := hit_capsule(enemy)
	return Geometry3D.get_closest_point_to_segment(to, c[0], c[1])


## Distance from a point to the enemy's surface (negative = inside).
static func surface_distance(enemy: Node, to: Vector3) -> float:
	var c := hit_capsule(enemy)
	return closest_point(enemy, to).distance_to(to) - float(c[2])
