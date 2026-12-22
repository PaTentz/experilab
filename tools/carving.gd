extends SceneTree
## What the tools that carve an arcade machine's body share (tools/grandma_cabinet.gd, tools/ritual_cabinet.gd): each
## part is a "how far from its surface" function (under 0 = inside), cut into triangles by _carve(). The paint goes in
## the vertex color, how dirty (deep in a cut) it is in its alpha.

const OUT := "res://assets/models/arcade/"

var _st: SurfaceTool
var _unit := 1.0   # metres for one unit of the shape
@warning_ignore("unused_private_class_variable")   # (for the tools that extend this)
var _rng := RandomNumberGenerator.new()


func _begin() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func _into(m: ArrayMesh, material: String) -> void:
	_st.index()
	_st.commit(m)
	m.surface_set_material(m.get_surface_count() - 1, load(material))


func _save(m: ArrayMesh, name: String) -> void:
	var tris := 0
	for i in m.get_surface_count():
		@warning_ignore("integer_division")
		tris += m.surface_get_array_index_len(i) / 3
	ResourceSaver.save(m, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	print(name, " ", m.get_aabb(), " ", tris, " triangles")


static func _ball(p: Vector3, r: Vector3) -> float:
	var a := (p / r).length()
	var b := (p / (r * r)).length()
	return a * (a - 1.0) / maxf(b, 0.0001)


static func _smin(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25


static func _smax(a: float, b: float, k: float) -> float:
	return -_smin(-a, -b, k)


func _tube(p: Vector3, along: Array[Vector3], r: float) -> float:
	var best := 1e9
	for i in along.size() - 1:
		var a := along[i]
		var ab := along[i + 1] - a
		best = minf(best, p.distance_squared_to(a + ab * clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)))
	return sqrt(best) - r


func _rounded(p: Vector3, at: Vector3, half: Vector3, r: float) -> float:
	var q := (p - at).abs() - half + Vector3.ONE * r
	return q.max(Vector3.ZERO).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0) - r


## Cuts the shape `far` into triangles `cell` big between two corners and puts them in the current surface (a point in
## each little box its surface goes through, pulled onto it). `dirt`: how dirty a spot is; `hidden`: what nobody sees.
func _carve(far: Callable, paint: Color, from: Vector3, to: Vector3, cell: float, dirt := Callable(), hidden := Callable(), about := Vector3.ZERO) -> void:
	const BLOCK := 4
	var n := Vector3i(((to - from) / cell).ceil()) + Vector3i.ONE
	var at := func(i: int, j: int, k: int) -> Vector3: return from + Vector3(i, j, k) * cell
	var reach := cell * BLOCK * 1.75
	var vals := {}   # (only near the surface)
	var boxes: Array[Vector3i] = []
	for bi in range(0, n.x, BLOCK):
		for bj in range(0, n.y, BLOCK):
			for bk in range(0, n.z, BLOCK):
				if absf(far.call(from + (Vector3(bi, bj, bk) + Vector3.ONE * BLOCK * 0.5) * cell)) < reach:
					boxes.append(Vector3i(bi, bj, bk))
	var val := func(c: Vector3i) -> float:
		var got: Variant = vals.get(c)
		if got == null:
			got = far.call(at.call(c.x, c.y, c.z))
			vals[c] = got
		return got
	const CORNERS: Array[Vector3i] = [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1)]
	const EDGES: Array[Vector2i] = [Vector2i(0, 1), Vector2i(2, 3), Vector2i(4, 5), Vector2i(6, 7), Vector2i(0, 2), Vector2i(1, 3), Vector2i(4, 6), Vector2i(5, 7), Vector2i(0, 4), Vector2i(1, 5), Vector2i(2, 6), Vector2i(3, 7)]
	var spots := {}   # little box -> [spot, normal, color, hidden]
	var col := paint.srgb_to_linear()
	for b in boxes:
		for i in BLOCK:
			for j in BLOCK:
				for k in BLOCK:
					var c := b + Vector3i(i, j, k)
					var v: Array[float] = []
					var inside := 0
					for o in CORNERS:
						var x: float = val.call(c + o)
						v.append(x)
						inside += 1 if x < 0.0 else 0
					if inside == 0 or inside == 8:
						continue
					var sum := Vector3.ZERO
					var many := 0
					for e in EDGES:
						if (v[e.x] < 0.0) != (v[e.y] < 0.0):
							sum += Vector3(CORNERS[e.x]).lerp(Vector3(CORNERS[e.y]), v[e.x] / (v[e.x] - v[e.y]))
							many += 1
					var p := from + (Vector3(c) + sum / many) * cell
					var nrm := _slope(far, p, cell * 0.35)
					p -= nrm * clampf(far.call(p), -cell * 0.5, cell * 0.5)
					var paint_here := Color(col.r, col.g, col.b, clampf(dirt.call(p), 0.0, 1.0) if dirt.is_valid() else 0.0)
					spots[c] = [p, _slope(far, p, cell * 0.25), paint_here, hidden.is_valid() and hidden.call(p)]
	const AX: Array[Vector3i] = [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)]
	for c: Vector3i in spots:
		for a in 3:
			var u := AX[(a + 1) % 3]
			var w := AX[(a + 2) % 3]
			var v0: float = val.call(c)
			var v1: float = val.call(c + AX[a])
			if (v0 < 0.0) == (v1 < 0.0):
				continue
			var q := [spots.get(c), spots.get(c - u), spots.get(c - u - w), spots.get(c - w)]
			if q.has(null) or (q[0][3] and q[1][3] and q[2][3] and q[3][3]):
				continue
			for i: int in ([0, 2, 1, 0, 3, 2] if v0 < 0.0 else [0, 1, 2, 0, 2, 3]):
				_st.set_normal(q[i][1])
				_st.set_color(q[i][2])
				_st.add_vertex(((q[i][0] as Vector3) - about) * _unit)


func _slope(far: Callable, p: Vector3, e: float) -> Vector3:
	return Vector3(far.call(p + Vector3(e, 0, 0)) - far.call(p - Vector3(e, 0, 0)),
		far.call(p + Vector3(0, e, 0)) - far.call(p - Vector3(0, e, 0)),
		far.call(p + Vector3(0, 0, e)) - far.call(p - Vector3(0, 0, e))).normalized()
