class_name NavPath
extends RefCounted
## Walking on the level's navmesh (Lab > Game > pathfinding). Only changes WHERE an enemy
## walks: when a wall, a rim or a building is in the way it heads for the next corner
## round it. Attacks (lunges, charges, grabs) never use it: they stay straight, readable
## lines. No navmesh (classic arena, still baking, switch off) = straight at the goal,
## exactly the old behaviour.
##
## One per walker:  var nav := NavPath.new()   ...   walk_toward(nav.next(self, goal, delta), ...)

static var enabled := true   ## set by the Lab knob

const REFRESH := 0.3         ## seconds between path queries (the goal moves all the time)
const CORNER_REACHED := 0.7  ## flat distance at which a corner counts as passed

var path := PackedVector3Array()   ## last path (for the debug view)
var detour := false                ## the way to the goal bends (a corner is being followed)
var _i := 1
var _refresh := 0.0


## Where to walk now to reach `goal`: the next corner of the path while the way bends,
## the goal itself once it's a straight run (or there's no navmesh).
func next(body: Node3D, goal: Vector3, delta: float) -> Vector3:
	detour = false
	if not enabled or not body.is_inside_tree():
		path.clear()
		return goal
	var map := body.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return goal
	var pos := body.global_position
	_refresh -= delta
	if _refresh <= 0.0 or path.size() < 2:
		_refresh = REFRESH
		path = NavigationServer3D.map_get_path(map, pos, goal, true)
		_i = 1
	while _i < path.size() - 1 and _flat(pos, path[_i]) < CORNER_REACHED:
		_i += 1
	if path.size() < 2 or _i >= path.size() - 1:
		return goal   # last leg (or no path): straight at it, hops and all
	detour = true
	var c := path[_i]
	return Vector3(c.x, pos.y, c.z)


## Forget the current path (teleported home, new goal far away).
func reset() -> void:
	path.clear()
	_refresh = 0.0
	detour = false


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
