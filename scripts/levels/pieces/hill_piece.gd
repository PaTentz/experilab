@tool
class_name HillPiece
extends Piece
## A hill as you'd find one: it swells softly out of the ground, no side is like another, its top can sit toward one side (steep there, a long slope on the other). Give it a Path3D
## child and a path goes up it: the ground is levelled across it. Of the Path3D only where it goes counts, not how high its points are. Origin: the middle of its foot, on the ground.
## Rocks go on it as RockPieces. Whoever wants to know how high it is somewhere asks its land() (grass, flowers).

const STEP := 0.5      ## metres between two points of its ground
const UNDER := 0.06    ## its foot runs out this far under the ground, or the two would flicker in each other
const FAR := 99.0
const CROOKED := 0.3   ## how crooked its outline is at uneven 1
const SOFT := 0.25     ## this much of its way up, at its foot and on top, is where it bends
const SHOULDER := 0.6  ## level this far beyond the edge of its path too, or the slope pokes through it (metres)
const BANK := 4.0      ## how far beside its path the ground runs into the slope again (metres)
const EVENED := 40     ## how often that part is evened out: less leaves steps where two bends of the path are near each other

## How wide its foot is, along x and z.
@export_custom(PROPERTY_HINT_RANGE, "2,200,0.5,or_greater,suffix:m") var size := Vector2(24, 20):
	set(v):
		size = v.max(Vector2.ONE)
		_changed()
## How high its top is. Up to about a fifth of its foot you can run up it from every side; where its top sits close to its edge it's steeper.
@export_custom(PROPERTY_HINT_RANGE, "0.5,60,0.5,or_greater,suffix:m") var height := 5.0:
	set(v):
		height = v
		_changed()
## Where its top is, x and z from its middle. Off to one side: steep there, a long slope on the other.
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var top := Vector2.ZERO:
	set(v):
		top = v
		_changed()
## How much of it is flat, on top: 0 = round, 0.5 = half of it is a plateau.
@export_range(0.0, 0.8, 0.05) var flat_top := 0.15:
	set(v):
		flat_top = v
		_changed()
## Humps and hollows all over it, and how crooked its outline is: 0 = as if turned on a lathe, 1 = wild.
@export_range(0.0, 1.0, 0.05) var uneven := 0.5:
	set(v):
		uneven = v
		_changed()
## Shuffles its humps and hollows.
@export var variety := 0:
	set(v):
		variety = v
		_changed()

@export_group("Its path (a Path3D under it)")
## How wide it is.
@export_custom(PROPERTY_HINT_RANGE, "0.5,10,0.5,or_greater,suffix:m") var way_width := 2.0:
	set(v):
		way_width = v
		_changed()
## What it's made of. Empty: only the ground is levelled.
@export var way_surface: Surface:
	set(v):
		way_surface = v
		_changed()

static var _known := {}    # (in the game) its numbers -> [its ground, its shapes]: when you come back to a place, they are there already

var _land: Land
var _listens: Path3D       # (editor)
var _way_at: Transform3D   # (editor: where that stood)


## Its ground as numbers: stays right after the level has taken the piece in (and the piece is gone).
class Land:
	extends RefCounted
	var out: Transform3D            ## where the hill is
	var inv: Transform3D
	var from: Vector2               ## the corner its ground starts at (all here in the hill's own metres)
	var many: Vector2i              ## how many points along x and z
	var high: PackedFloat32Array    ## how high each one is
	var way: PackedVector2Array     ## the middle of its path, point by point
	var half := 0.0                 ## half as wide as that is
	var off: PackedFloat32Array     ## how far each point is from the middle of its path (FAR: not near it)
	var foot: Rect2                 ## what the hill itself covers

	## The same ground, for a hill that may lie somewhere else.
	func again() -> Land:
		var l := Land.new()
		for what: StringName in [&"from", &"many", &"high", &"way", &"half", &"off", &"foot"]:
			l.set(what, get(what))
		return l

	## How high it is there (world), -INF where there's only the flat ground.
	func top_at(x: float, z: float) -> float:
		var l := inv * Vector3(x, out.origin.y, z)
		var y := at(Vector2(l.x, l.z))
		return out.origin.y + y if y > 0.0 else -INF

	## The same in its own metres (below 0: under the ground there).
	func at(p: Vector2) -> float:
		return _between(high, p, -UNDER)

	func _between(of: PackedFloat32Array, p: Vector2, outside: float) -> float:
		var g := (p - from) / STEP
		var i := floori(g.x)
		var j := floori(g.y)
		if of.is_empty() or i < 0 or j < 0 or i >= many.x - 1 or j >= many.y - 1:
			return outside
		var u := g.x - i
		var v := g.y - j
		var a := of[j * many.x + i]
		var b := of[j * many.x + i + 1]
		var c := of[(j + 1) * many.x + i]
		var d := of[(j + 1) * many.x + i + 1]
		return a + (b - a) * u + (c - a) * v if u + v < 1.0 else d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)   # (each square is two triangles)

	## How far a spot (world) is from the edge of its path: below 0 = on it.
	func off_way(x: float, z: float) -> float:
		var l := inv * Vector3(x, out.origin.y, z)
		return _between(off, Vector2(l.x, l.z), FAR) - half

	## Does it lie there, or within a few steps of there (world)?
	func is_by(x: float, z: float) -> bool:
		var l := inv * Vector3(x, out.origin.y, z)
		return foot.grow(1.0).has_point(Vector2(l.x, l.z))


## Its ground (made once; again when one of its numbers changes).
func land() -> Land:
	if _land == null:
		var numbers := _numbers()
		if _known.has(numbers):
			_land = (_known[numbers][0] as Land).again()
		else:
			_land = _make_land()
			if not Engine.is_editor_hint():
				_known[numbers] = [_land.again(), []]
	if is_inside_tree():
		_land.out = global_transform
		_land.inv = global_transform.affine_inverse()
	return _land


# All that says how it looks.
func _numbers() -> Array:
	var out: Array = [size, height, top, flat_top, uneven, variety, way_width, way_surface]
	var p := _path()
	if p != null and p.curve != null:
		out.append_array([p.transform, p.curve.closed])
		for i in p.curve.point_count:
			out.append_array([p.curve.get_point_position(i), p.curve.get_point_in(i), p.curve.get_point_out(i)])
	return out


func _changed() -> void:
	_land = null
	super()


func _ready() -> void:
	set_process(Engine.is_editor_hint())
	if Engine.is_editor_hint():
		child_order_changed.connect(_listen)
		_listen()
	super()


# (editor) Its path moved or turned as a whole: nothing says so by itself.
func _process(_delta: float) -> void:
	if is_instance_valid(_listens) and _listens.transform != _way_at:
		_way_at = _listens.transform
		_changed()


# (editor) It's drawn again as you drag its path's points, or give that another curve.
func _listen() -> void:
	var p := _path()
	if p == _listens:
		return
	if is_instance_valid(_listens) and _listens.curve_changed.is_connected(_changed):
		_listens.curve_changed.disconnect(_changed)
	_listens = p
	if p != null:
		_way_at = p.transform
		p.curve_changed.connect(_changed)
	_changed()


func _path() -> Path3D:
	for c: Node in get_children():
		if c is Path3D:
			return c
	return null


# ---------------------------------------------------------------- how high it is

func _make_land() -> Land:
	var l := Land.new()
	var wild := 1.0 / (1.0 - CROOKED * uneven)   # (so much further out than its foot its outline can be, seen from its top)
	var edge := size * 0.5 * (Vector2.ONE * wild + _top_in().abs() * (wild - 1.0)) + Vector2.ONE * STEP
	l.foot = Rect2(-edge, edge * 2.0)
	_take_way(l)
	var all := l.foot
	for v in l.way:   # (its path may start out on the flat)
		all = all.merge(Rect2(v, Vector2.ZERO).grow(l.half + 1.0))
	l.from = (all.position / STEP).floor() * STEP
	l.many = Vector2i(((all.end - l.from) / STEP).ceil()) + Vector2i.ONE
	l.high.resize(l.many.x * l.many.y)
	var humps := FastNoiseLite.new()
	humps.seed = variety
	humps.frequency = 1.7 / maxf(size.x, size.y)
	humps.fractal_octaves = 2
	for j in l.many.y:
		for i in l.many.x:
			l.high[j * l.many.x + i] = _swell(l.from + Vector2(i, j) * STEP, humps)
	_level_the_way(l)
	return l


# Where its top is as a share of its foot (not nearer to the edge than 0.8).
func _top_in() -> Vector2:
	return (top / (size * 0.5)).limit_length(0.8)


# How high it is without its path: rings round its foot that shrink toward its top.
func _swell(p: Vector2, humps: FastNoiseLite) -> float:
	var q := p / (size * 0.5)
	var s := _top_in()
	var e := q - s
	var a := 1.0 - s.length_squared()
	var b := e.dot(s)
	var t := (b + sqrt(b * b + a * e.length_squared())) / a   # (0 on its top, 1 at its foot)
	t *= 1.0 + CROOKED * uneven * humps.get_noise_2d(p.x * 1.4 + 300.0, p.y * 1.4)
	if t >= 1.0:
		return -UNDER
	var up := _slope_up(clampf((1.0 - t) / (1.0 - flat_top), 0.0, 1.0))
	var lumps := height * 0.45 * uneven * humps.get_noise_2d(p.x, p.y) * smoothstep(0.0, 0.45, 1.0 - t)
	return (height + UNDER) * up - UNDER + lumps


# 0 at its foot, 1 on top: soft at both ends, and in between no steeper than it has to be (or you couldn't run up it).
static func _slope_up(u: float) -> float:
	if u < SOFT:
		return u * u / (2.0 * SOFT * (1.0 - SOFT))
	if u > 1.0 - SOFT:
		return 1.0 - (1.0 - u) * (1.0 - u) / (2.0 * SOFT * (1.0 - SOFT))
	return (u - SOFT * 0.5) / (1.0 - SOFT)


# Where its path goes.
func _take_way(l: Land) -> void:
	var p := _path()
	if p == null or p.curve == null or p.curve.point_count < 2:
		return
	for v: Vector3 in p.curve.tessellate_even_length(5, 0.6):
		var at := p.transform * v
		l.way.append(Vector2(at.x, at.z))
	l.half = way_width * 0.5
	var last := l.way[-1]
	var before := l.way[-2]
	l.way.remove_at(l.way.size() - 1)
	for f: float in [0.4, 0.7, 0.85, 0.95, 1.0]:   # (closer together where it ends: that's round)
		l.way.append(before.lerp(last, f))


# Across its path the ground is level, along it it rises evenly.
func _level_the_way(l: Land) -> void:
	if l.way.is_empty():
		return
	var rises := PackedFloat32Array()
	for v in l.way:
		rises.append(l.at(v))
	for again in 6:
		var old := rises.duplicate()
		for i in range(1, rises.size() - 1):
			rises[i] = (old[i - 1] + old[i] * 2.0 + old[i + 1]) * 0.25
	# On the path a point is as high as the spot of the path it's nearest to. Only the points round each bit of the path are looked at.
	var flat := l.half + SHOULDER
	var reach := flat + BANK
	var more := PackedFloat32Array()   # (how much higher than the slope was)
	more.resize(l.high.size())
	l.off.resize(l.high.size())
	l.off.fill(FAR)
	var wide := l.many.x   # (these sums are done tens of thousands of times: nothing is looked up twice in them)
	var from := l.from
	var high := l.high
	var off := l.off
	for k in l.way.size() - 1:
		var a := l.way[k]
		var ab := l.way[k + 1] - a
		if ab.is_zero_approx():   # (two of its points in one place)
			continue
		var long := ab.length_squared()
		var box := Rect2(a, Vector2.ZERO).expand(a + ab).grow(reach)
		var lo := Vector2i(((box.position - l.from) / STEP).ceil()).maxi(0)
		var hi := Vector2i(((box.end - l.from) / STEP).floor()).min(l.many - Vector2i.ONE)
		for j in range(lo.y, hi.y + 1):
			var n := j * wide + lo.x - 1
			for i in range(lo.x, hi.x + 1):
				n += 1
				var q := from + Vector2(i, j) * STEP
				var t := clampf((q - a).dot(ab) / long, 0.0, 1.0)
				var d := q.distance_to(a + ab * t)
				if d < off[n]:
					off[n] = d
					more[n] = (lerpf(rises[k], rises[k + 1], t) - high[n]) * (1.0 - smoothstep(flat, reach, d))
	l.off = off
	# Beside it that runs out evenly, whatever way the path bends: each point there between the four round it.
	var beside := PackedInt32Array()
	for j in range(1, l.many.y - 1):
		for i in range(1, l.many.x - 1):
			var d := l.off[j * l.many.x + i]
			if d > flat and d < reach:
				beside.append(j * l.many.x + i)
	for again in EVENED:
		for n in beside:
			more[n] = (more[n - 1] + more[n + 1] + more[n - wide] + more[n + wide]) * 0.25
	for n in more.size():
		high[n] += more[n]
	l.high = high


# ---------------------------------------------------------------- its shape

func shapes() -> Array:
	var l := land()
	var kept: Array = _known[_numbers()][1] if not Engine.is_editor_hint() else []
	if kept.is_empty():
		kept.append_array(_shapes_of(l))
	return kept


func _shapes_of(l: Land) -> Array:
	var points := PackedVector3Array()
	var leans := PackedVector3Array()
	var uvs := PackedVector2Array()
	var wide := l.many.x
	var high := l.high
	for n in high.size():
		@warning_ignore("integer_division")
		var i := Vector2i(n % wide, n / wide)
		var p := l.from + Vector2(i) * STEP
		points.append(Vector3(p.x, high[n], p.y))
		uvs.append(p)
		if i.x < 2 or i.y < 2 or i.x > wide - 3 or i.y > l.many.y - 3:
			leans.append(_lean(l, p))
		else:   # (the same, but it's known which points lie round it)
			var way_up := Vector3(high[n - 1] - high[n + 1], 2.0 * STEP, high[n - wide] - high[n + wide]).normalized()
			leans.append(Vector3.UP.lerp(way_up, smoothstep(0.0, 0.5, high[n])).normalized())
	var faces := PackedInt32Array()
	for j in l.many.y - 1:
		for i in l.many.x - 1:
			var a := j * wide + i
			var b := a + 1
			var c := a + wide
			var d := c + 1
			var shared := maxf(high[b], high[c])
			if maxf(shared, high[a]) > 0.0:   # (all of it under the ground: nobody sees it)
				faces.append_array([a, b, c])
			if maxf(shared, high[d]) > 0.0:
				faces.append_array([d, c, b])
	var solid_faces := PackedVector3Array()
	solid_faces.resize(faces.size())
	for f in faces.size():
		solid_faces[f] = points[faces[f]]
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(solid_faces)
	var out: Array = [{"xf": Transform3D(), "mesh": _mesh(points, leans, uvs, faces), "shape": shape}]
	if way_surface != null and l.way.size() > 1:
		out.append({"xf": Transform3D(), "mesh": _way_mesh(l), "mat": way_surface.look()})
	return out


# Which way the ground looks there: at its foot as the flat ground does, or a line shows where it starts.
func _lean(l: Land, p: Vector2) -> Vector3:
	var e := STEP
	var n := Vector3(l.at(p - Vector2(e, 0)) - l.at(p + Vector2(e, 0)), 2.0 * e, l.at(p - Vector2(0, e)) - l.at(p + Vector2(0, e))).normalized()
	return Vector3.UP.lerp(n, smoothstep(0.0, 0.5, l.at(p))).normalized()


# A strip that lies on the ground, a little wider here and there, its sides going under. It starts square, to join another path, and ends round.
func _way_mesh(l: Land) -> Mesh:
	const ACROSS: Array[float] = [-1.0, -1.0, -0.5, 0.0, 0.5, 1.0, 1.0]
	var points := PackedVector3Array()
	var leans := PackedVector3Array()
	var uvs := PackedVector2Array()
	var faces := PackedInt32Array()
	var left := PackedFloat32Array()   # (from each point along it to its end)
	left.resize(l.way.size())
	for i in range(l.way.size() - 2, -1, -1):
		left[i] = left[i + 1] + l.way[i].distance_to(l.way[i + 1])
	for i in l.way.size():
		var on := (l.way[mini(i + 1, l.way.size() - 1)] - l.way[maxi(i - 1, 0)]).normalized()
		var open := minf(left[i] / l.half, 1.0)   # (1, and 0 at its end)
		var side := Vector2(-on.y, on.x)
		for k in ACROSS.size():
			var wide := l.half * (1.0 + 0.10 * sin(i * 0.9 + ACROSS[k] * 2.0) * absf(ACROSS[k]) * clampf((i - 3) / 6.0, 0.0, 1.0))   # (it starts as wide as the path that leads to it)
			var p := l.way[i] + side * ACROSS[k] * wide * sqrt(1.0 - (1.0 - open) * (1.0 - open))
			points.append(Vector3(p.x, maxf(l.at(p), 0.0) + (0.03 if k > 0 and k < ACROSS.size() - 1 else -0.10), p.y))
			leans.append(_lean(l, p))
			uvs.append(p)
			if i > 0 and k > 0:
				var d := i * ACROSS.size() + k
				var b := d - ACROSS.size()
				faces.append_array([b - 1, d - 1, b, d, b, d - 1])
	return _mesh(points, leans, uvs, faces)


static func _mesh(points: PackedVector3Array, leans: PackedVector3Array, uvs: PackedVector2Array, faces: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = points
	a[Mesh.ARRAY_NORMAL] = leans
	a[Mesh.ARRAY_TEX_UV] = uvs
	a[Mesh.ARRAY_INDEX] = faces
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _get_configuration_warnings() -> PackedStringArray:
	var out := super()
	if is_melted_in():
		out.append("A Whole can't melt it in: put it beside the Whole, not under it.")
	return out
