class_name NavPath
extends RefCounted
## Walking on the level's navmesh (Lab > Enemies > All enemies > pathfinding). Only changes WHERE an enemy
## walks: when a wall, a rim or a building is in the way it heads for the next corner
## round it. Attacks (lunges, charges, grabs) never use it: they stay straight, readable
## lines. No navmesh (classic arena, still baking, switch off) = straight at the goal,
## exactly the old behaviour.
## Jump links (NavigationLink3D placed in the level) join floors at different heights: when the way goes
## through one, `leap` is set and leap_from / leap_to say where it starts and lands. A
## walker that can jump (the charger) walks to leap_from and jumps; others ignore it.
##
## One per walker:  var nav := NavPath.new()   ...   walk_toward(nav.next(self, goal, delta), ...)

static var enabled := true   ## set by the Lab knob
static var queries := 0      ## path queries made, every walker together (tests, perf)

const REFRESH := 0.3         ## at least this many seconds between path queries
const GOAL_MOVED := 1.5      ## ...and only once the goal moved this far (metres) since the last one
const REFRESH_MAX := 1.5     ## ...or this long passed anyway (a door opened, a wall went)
const CORNER_REACHED := 0.7  ## flat distance at which a corner counts as passed
const OWN_FLOOR := 4.0       ## a goal up to this much higher or lower (metres) is still meant to be on its own floor (you jumped)
const EDGE_STEP := 1.0       ## it looks for the edge this far at a time, and stays this far from it (metres)

var path := PackedVector3Array()   ## last path (for the debug view)
var detour := false                ## the way to the goal bends (a corner is being followed)
var leap := false                  ## the next leg is a jump link
var leap_from := Vector3.ZERO      ## where that jump starts (walk here first)
var leap_to := Vector3.ZERO        ## where it lands
var _types := PackedInt32Array()
var _edge := Vector3.INF           # it would go over a drop: the edge, where it stays instead (INF: it doesn't)
var _i := 1
var _refresh := 0.0
var _since := 0.0                  # (seconds since the last query)
var _goal_was := Vector3.INF       # (the goal at the last query)
var layers := 1                    ## the navigation layers it paths on (LevelNav.layers_for: walkers lava can't hurt cross it)

static var _params: NavigationPathQueryParameters3D
static var _result: NavigationPathQueryResult3D


## Where to walk now to reach `goal`: the next corner of the path while the way bends,
## the goal itself once it's a straight run (or there's no navmesh).
func next(body: Node3D, goal: Vector3, delta: float) -> Vector3:
	detour = false
	leap = false
	if not enabled or not body.is_inside_tree():
		path.clear()
		return goal
	var map := body.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return goal
	var pos := body.global_position
	_refresh -= delta
	_since += delta
	if _goal_was == Vector3.INF or (_refresh <= 0.0 and (goal.distance_squared_to(_goal_was) > GOAL_MOVED * GOAL_MOVED or _since >= REFRESH_MAX)):   # (an empty path - off the navmesh - waits too: each query of a big map costs ~0.2 ms)
		_since = 0.0
		_goal_was = goal
		_refresh = REFRESH * randf_range(0.8, 1.2)   # (a little each way: walkers that started together don't all query on one frame)
		_query(map, pos, goal)
		_look_down(body, goal)
		_i = 1
	# Pass corners as they're reached, but never a jump's take-off: the walker jumps there.
	while _i < path.size() - 1 and _flat(pos, path[_i]) < CORNER_REACHED and not _is_link(_i):
		_i += 1
	if _i < path.size() - 1 and _is_link(_i):
		leap = true
		leap_from = path[_i]
		leap_to = path[_i + 1]
	if path.size() < 2 or (_i >= path.size() - 1 and not leap):
		return _edge if _edge != Vector3.INF else goal   # last leg (or no path): straight at it, hops and all; over a drop: to the edge of it
	detour = true
	var c := path[_i]
	return Vector3(c.x, pos.y, c.z)


## Forget the current path (teleported home, landed a jump, new goal far away).
func reset() -> void:
	path.clear()
	_edge = Vector3.INF
	_goal_was = Vector3.INF
	_types.clear()
	_refresh = 0.0
	detour = false
	leap = false


# It wants to be over a drop (round you, where your floor ends): it stays on the edge.
func _look_down(body: Node3D, goal: Vector3) -> void:
	_edge = Vector3.INF
	if path.size() < 2 or (_flat(path[-1], goal) < 0.6 and absf(path[-1].y - goal.y) < 1.5):
		return
	var here := body.global_position
	if absf(path[-1].y - here.y) <= 1.5:
		if not _floor_at(body, goal, path[-1].y):
			_edge = path[-1]
		return
	# The nearest the navmesh gets to it is another floor (it would run off this one, or all the way down):
	# it stays on its own, as far that way as it goes.
	if absf(goal.y - here.y) > OWN_FLOOR or _floor_at(body, goal, here.y):
		return
	var way := Vector3(goal.x - here.x, 0.0, goal.z - here.z)
	var far := 0.0
	while far + EDGE_STEP < way.length() and _floor_at(body, here + way.normalized() * (far + EDGE_STEP), here.y):
		far += EDGE_STEP
	_edge = here + way.normalized() * maxf(far - EDGE_STEP, 0.0)
	path.clear()
	_types.clear()


static func _floor_at(body: Node3D, at: Vector3, y: float) -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, y + 1.0, at.z), Vector3(at.x, y - 2.0, at.z), Layers.SOLID)
	if body is CollisionObject3D:
		q.exclude = [(body as CollisionObject3D).get_rid()]
	return not body.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _query(map: RID, from: Vector3, to: Vector3) -> void:
	queries += 1
	if _params == null:
		_params = NavigationPathQueryParameters3D.new()
		_params.metadata_flags = NavigationPathQueryParameters3D.PATH_METADATA_INCLUDE_TYPES
		_result = NavigationPathQueryResult3D.new()
	_params.map = map
	_params.navigation_layers = layers
	_params.start_position = from
	_params.target_position = to
	NavigationServer3D.query_path(_params, _result)
	path = _result.path
	_types = _result.path_types
	if not path.is_empty() and (_flat(path[0], from) > 2.0 or absf(path[0].y - from.y) > 2.5):
		path.clear()   # it stands off the navmesh (knocked off, a test pad): no path, go straight
		_types.clear()


## Point i is where a jump link starts (the next point is where it lands).
func _is_link(i: int) -> bool:
	return i < _types.size() and _types[i] == NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
