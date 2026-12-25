class_name NavCut
extends RefCounted
## A copy of a navmesh, cut along lines where something stands that it doesn't know (a crate, a gate that came down): the paths on it go round
## them, by the shortest way there is, be that round a corner or by quite another ramp. Made on a thread (LevelNav.map_without).

const BESIDE := 0.25   ## paths keep this much more off the ends of such a line than off a wall (metres: they cut their corners a little)
const HEIGHT := 1.5    ## it's cut only as near over and under the line as this (metres): not the floor above
const LEAST := 0.15    ## a cut shorter than this (metres) is none
const CELL := 0.05     ## points nearer to each other than this are one (metres)

var lines: Array = []                ## what it's cut along: [one end, the other end] each, where the mesh is
var mesh: NavigationMesh             ## what it's cut out of
var made: NavigationMesh             ## the copy, once make() is through
var task := -1                       ## the thread's task that makes it (-1: it's done)
var map := RID()                     ## the navigation map it's in...
var region := RID()                  ## ...and its region there
var asked := 0                       ## the last tick somebody wanted to know a way on it

var _at := PackedVector3Array()
var _polys: Array[PackedInt32Array] = []
var _on_edge := {}                   # an edge, by its two points -> the point where the line crosses it


func make() -> void:
	_at = mesh.get_vertices()
	var one := {}   # (points in the same place count as one: that's how two pieces know they touch)
	var same := PackedInt32Array()
	for i in _at.size():
		var cell := Vector3i((_at[i] / CELL).round())
		same.append(one.get_or_add(cell, i))
	for i in mesh.get_polygon_count():
		var p := mesh.get_polygon(i)
		for k in p.size():
			p[k] = same[p[k]]
		_polys.append(p)
	for line: Array in lines:
		var beside: Vector3 = ((line[1] - line[0]) * Vector3(1, 0, 1)).normalized() * (mesh.agent_radius + BESIDE)
		_cut(line[0] - beside, line[1] + beside)
	made = NavigationMesh.new()
	made.cell_size = CELL
	made.cell_height = CELL
	made.vertices = _at
	for p in _polys:
		made.add_polygon(p)


# Every piece the line from `a` to `b` leads through falls in two. They still touch where the line ends before the piece does.
func _cut(a: Vector3, b: Vector3) -> void:
	var on := Vector2(b.x - a.x, b.z - a.z)
	var long := on.length()
	if long < LEAST:
		return
	on /= long
	_on_edge.clear()
	var whole: Array[PackedInt32Array] = []
	var parts: Array[PackedInt32Array] = []
	for p in _polys:
		var first := -1
		var second := -1
		var was := _left_of(a, on, _at[p[-1]])
		for k in p.size():
			var left := _left_of(a, on, _at[p[k]])
			if left != was:
				if first < 0:
					first = k
				else:
					second = k
			was = left
		if second < 0 or not _halves(p, first, second, a, on, long, parts):
			whole.append(p)
	_polys = parts
	for p in whole:   # (its neighbour's edge has one more point now: so has its own)
		var more := PackedInt32Array()
		for k in p.size():
			more.append(p[k - 1])
			var there := _edge(p[k - 1], p[k])
			if _on_edge.has(there):
				more.append(_on_edge[there])
		if more.size() == p.size():
			_polys.append(p)
		else:
			_fan(more, _polys)


# The line comes in over the edge that ends in point `first` of that piece and goes out over the one that ends in `second`.
func _halves(p: PackedInt32Array, first: int, second: int, a: Vector3, on: Vector2, long: float, parts: Array[PackedInt32Array]) -> bool:
	var enters := _crossing(p[first - 1], p[first], a, on)
	var leaves := _crossing(p[second - 1], p[second], a, on)
	var t0 := _along(a, on, enters)
	var t1 := _along(a, on, leaves)
	var from := 0.0   # (the line stands on this share of the way from the one edge to the other...)
	var to := 1.0     # (...up to this)
	if minf(t0, t1) < 0.0 or maxf(t0, t1) > long:   # (it ends in here. Else it cuts off however small a corner: they'd slip through there)
		from = clampf(inverse_lerp(t0, t1, clampf(t0, 0.0, long)), 0.0, 1.0)
		to = clampf(inverse_lerp(t0, t1, clampf(t1, 0.0, long)), 0.0, 1.0)
		if (to - from) * absf(t1 - t0) < LEAST:
			return false
	var middle := enters.lerp(leaves, (from + to) * 0.5)
	if absf(middle.y - a.y) > HEIGHT:
		return false
	var e0 := _point_on(p[first - 1], p[first], enters)
	var e1 := _point_on(p[second - 1], p[second], leaves)
	var near := PackedInt32Array()   # (where the line ends within the piece: the halves touch from there to its edge)
	var far := PackedInt32Array()
	if from * absf(t1 - t0) > LEAST:
		near.append(_new_point(enters.lerp(leaves, from)))
	if (1.0 - to) * absf(t1 - t0) > LEAST:
		far.append(_new_point(enters.lerp(leaves, to)))
	var one := PackedInt32Array([e0])
	one.append_array(p.slice(first, second))
	one.append(e1)
	var in_it := _middle(one)
	one.append_array(far)
	one.append(_new_point(middle + ((in_it - middle) * 0.3).limit_length(0.15)))   # (a little off the line: along it the two don't touch)
	one.append_array(near)
	var other := PackedInt32Array([e1])
	other.append_array(p.slice(second))
	other.append_array(p.slice(0, first))
	other.append(e0)
	other.append_array(near)
	other.append_array(far)
	_fan(one, parts)
	_fan(other, parts)
	return true


# That piece in triangles round its middle: whatever points its edges have, each is a proper one.
func _fan(p: PackedInt32Array, into: Array[PackedInt32Array]) -> void:
	var c := _new_point(_middle(p))
	for k in p.size():
		into.append(PackedInt32Array([c, p[k - 1], p[k]]))


func _middle(p: PackedInt32Array) -> Vector3:
	var sum := Vector3.ZERO
	for i in p:
		sum += _at[i]
	return sum / p.size()


func _new_point(at: Vector3) -> int:
	_at.append(at)
	return _at.size() - 1


# Where the line crosses that edge, a little off its ends. (The same for both the pieces it's an edge of.)
func _crossing(i: int, j: int, a: Vector3, on: Vector2) -> Vector3:
	var from := _at[mini(i, j)]
	var to := _at[maxi(i, j)]
	var d0 := _off(a, on, from)
	var d1 := _off(a, on, to)
	var keeps := minf(CELL * 2.0 / maxf(from.distance_to(to), 0.001), 0.5)
	return from.lerp(to, clampf(d0 / (d0 - d1), keeps, 1.0 - keeps))


func _point_on(i: int, j: int, at: Vector3) -> int:
	var there := _edge(i, j)
	if not _on_edge.has(there):
		_on_edge[there] = _new_point(at)
	return _on_edge[there]


static func _edge(i: int, j: int) -> Vector2i:
	return Vector2i(mini(i, j), maxi(i, j))


static func _off(a: Vector3, on: Vector2, at: Vector3) -> float:
	return (at.x - a.x) * on.y - (at.z - a.z) * on.x


static func _left_of(a: Vector3, on: Vector2, at: Vector3) -> bool:
	return _off(a, on, at) > 0.0


static func _along(a: Vector3, on: Vector2, at: Vector3) -> float:
	return (at.x - a.x) * on.x + (at.z - a.z) * on.y
