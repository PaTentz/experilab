class_name AirPath
extends RefCounted
## The free air of a level, so what flies finds its way round floors, walls and pillars
## (docs/boss_kit.md, "Getting around"): the level cut into cells, the empty ones joined. Made once per level, a
## little every tick, the first time something flying has no straight line to where it's going. A
## level too big for it (VERTIGO): they fly straight, as ever. A place whose parts move (ArenaLayouts) has it made again: forget().

const CELL := 3.0          ## metres a cell is wide
const WIDEST := 4.0        ## ...in a big level, at most: as wide as it takes to stay under MOST
const MOST := 32000        ## more cells than this, even that wide: no air paths in this level
const A_TICK := 500        ## cells looked at per physics tick while it's being made

static var _made := {}     # (Level -> AirPath)
static var _kept := {}     # (Level -> the rooms in it that something moves through, Array[AABB]: no way goes there)

var ready := false
var too_big := false
var _from := Vector3.ZERO
var _n := Vector3i.ZERO
var _cell_size := CELL
var _at := 0
var _tick := -1
var _star := AStar3D.new()
var _box := BoxShape3D.new()
var _not_in: Array[AABB] = []


## The air of the level round `f` (null: none, or too big). Asking makes it, bit by bit.
static func of(f: Node3D) -> AirPath:
	for k: Variant in _made.keys():
		if not is_instance_valid(k):
			_made.erase(k)
			_kept.erase(k)
	for n in f.get_tree().get_nodes_in_group("level"):
		var lv := n as Level
		var box := lv.bounds()
		if not box.has_point(f.global_position):
			continue
		if not _made.has(lv):
			_made[lv] = AirPath.new(box)
			_made[lv]._not_in.assign(_kept.get(lv, []))
		var a: AirPath = _made[lv]
		if a.too_big:
			return null
		a._make(f.get_world_3d().direct_space_state)
		return a if a.ready else null
	return null


## The place changed: its air is looked at again the next time someone asks. `kept`: rooms something moves through from now on, never free.
static func forget(level: Level, kept: Array[AABB] = []) -> void:
	_made.erase(level)
	_kept[level] = kept


## It's made, or there won't be one: no need to ask again.
static func settled(f: Node3D) -> bool:
	var a := of(f)
	return a != null or not f.get_tree().get_nodes_in_group("level").any(func(n: Node) -> bool: return _made.has(n) and not (_made[n] as AirPath).too_big)


func _init(box: AABB) -> void:
	_cell_size = clampf(pow(box.get_volume() / (MOST * 0.9), 1.0 / 3.0), CELL, WIDEST)
	_from = box.position + Vector3.ONE * _cell_size * 0.5
	_n = Vector3i((box.size / _cell_size).ceil())
	too_big = _n.x * _n.y * _n.z > MOST
	_box.size = Vector3.ONE * (_cell_size - 0.5)


func _make(space: PhysicsDirectSpaceState3D) -> void:
	if ready or _tick == Engine.get_physics_frames():
		return
	_tick = Engine.get_physics_frames()
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _box
	q.collision_mask = Layers.SOLID
	for i in A_TICK:
		if _at >= _n.x * _n.y * _n.z:
			ready = true
			return
		var c := _cell(_at)
		var p := _from + Vector3(c) * _cell_size
		q.transform = Transform3D(Basis(), p)
		var room := AABB(p - _box.size * 0.5, _box.size)
		var solid := _not_in.any(func(b: AABB) -> bool: return b.intersects(room)) \
			or space.intersect_shape(q, 4).any(func(h: Dictionary) -> bool: return not h["collider"] is CharacterBody3D)
		if not solid:
			_star.add_point(_at, p)
			for back: Vector3i in [Vector3i(-1, 0, 0), Vector3i(0, -1, 0), Vector3i(0, 0, -1)]:
				_join(c, back)
			for back: Array in [[Vector3i(-1, 0, -1), Vector3i(-1, 0, 0), Vector3i(0, 0, -1)], [Vector3i(-1, -1, 0), Vector3i(-1, 0, 0), Vector3i(0, -1, 0)], [Vector3i(0, -1, -1), Vector3i(0, 0, -1), Vector3i(0, -1, 0)]]:
				if _free(c + back[1]) and _free(c + back[2]):
					_join(c, back[0])
		_at += 1


func _cell(i: int) -> Vector3i:
	@warning_ignore("integer_division")
	return Vector3i(i % _n.x, i / (_n.x * _n.z), (i / _n.x) % _n.z)


func _id(c: Vector3i) -> int:
	if c.x < 0 or c.y < 0 or c.z < 0 or c.x >= _n.x or c.y >= _n.y or c.z >= _n.z:
		return -1
	return c.x + c.z * _n.x + c.y * _n.x * _n.z


func _free(c: Vector3i) -> bool:
	var i := _id(c)
	return i >= 0 and _star.has_point(i)


func _join(c: Vector3i, by: Vector3i) -> void:
	if _free(c + by):
		_star.connect_points(_id(c), _id(c + by))


## The way through the air from `a` to `b` (empty: none). `f` is who flies (its rays skip it).
func way(f: Fighter, a: Vector3, b: Vector3) -> PackedVector3Array:
	var from := _near(f, a)
	var to := _near(f, b)
	return _star.get_point_path(from, to) if from >= 0 and to >= 0 else PackedVector3Array()


# The free cell nearest to a point, with nothing between them (a thin floor counts).
func _near(f: Fighter, p: Vector3) -> int:
	var space := f.get_world_3d().direct_space_state
	var c := Vector3i(((p - _from) / _cell_size).round())
	var found: Array = []
	for x in range(-2, 3):
		for y in range(-2, 3):
			for z in range(-2, 3):
				var i := _id(c + Vector3i(x, y, z))
				if i >= 0 and _star.has_point(i):
					found.append([_star.get_point_position(i).distance_squared_to(p), i])
	found.sort_custom(func(u: Array, v: Array) -> bool: return u[0] < v[0])
	for k in mini(found.size(), 12):
		if not LevelRay.blocked(f, space, p, _star.get_point_position(found[k][1])):
			return found[k][1]
	return -1


# ---------------------------------------------------------------- one flyer's way

## What one flyer follows. `next` says where to fly now to get to `to`.
class Way:
	extends RefCounted
	const REFRESH := 0.5
	const LOOK := 0.1      ## it checks its line this often (seconds: a look costs a few rays)
	var path := PackedVector3Array()
	var detour := false
	var _look_in := 0.0
	var _again := 0.0
	var _settled := false
	var _to := Vector3.ZERO

	func next(f: Fighter, to: Vector3, delta: float) -> Vector3:
		if not _settled:
			_settled = AirPath.settled(f)
		_look_in -= delta
		_again -= delta
		if _look_in > 0.0:
			return _to if detour else to
		_look_in = LOOK
		var from := f.get_hit_capsule()[1] as Vector3
		from = Vector3(f.global_position.x, (f.global_position.y + from.y) * 0.5, f.global_position.z)
		if clear(f, from, to):
			detour = false
			path.clear()
			return to
		if _again <= 0.0:
			_again = REFRESH
			var air := AirPath.of(f)
			path = air.way(f, from, to) if air != null else PackedVector3Array()
		detour = false
		for i in range(mini(path.size(), 10) - 1, -1, -1):   # (the furthest of the next few it can fly straight to)
			if clear(f, from, path[i]):
				detour = true
				_to = path[i] + f.global_position - from
				path = path.slice(i)
				break
		return _to if detour else to

	## Nothing of the level between two points, for something about a metre wide.
	static func clear(f: Fighter, a: Vector3, b: Vector3) -> bool:
		var space := f.get_world_3d().direct_space_state
		var side := (b - a).cross(Vector3.UP).normalized() * 0.8
		if side == Vector3.ZERO:
			side = Vector3.RIGHT * 0.8
		return not LevelRay.blocked(f, space, a, b) and not LevelRay.blocked(f, space, a + side, b + side) \
			and not LevelRay.blocked(f, space, a - side, b - side)


## `up` metres over `p`, or lower under a floor or a roof (`room` metres under it).
static func over(f: Fighter, p: Vector3, up: float, room: float) -> Vector3:
	var hit := LevelRay.hit(f, f.get_world_3d().direct_space_state, p + Vector3.UP * 0.5, p + Vector3.UP * (up + room))
	return p + Vector3.UP * (up if hit.is_empty() else clampf(float(hit["position"].y) - p.y - room, 0.3, up))
