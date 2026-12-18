extends SceneTree
## Makes the shapes of the slot machine's Grandma (THREE LEMONS): the game's own Grandma
## (prototypes/three_lemons/art/twemoji/grandma.svg), every part where the drawing has it, carved in 3D. Saves them in
## assets/models/arcade/. Run it again after changing a number:
##   Godot --headless --path . -s tools/grandma_cabinet.gd -- --lab-defaults
## Her head is worked out in the drawing's own units (36 x 36): x from its middle, y up from the middle of her face
## (drawing y 20.5), z out of the page; everything else in metres, standing on the floor, facing +z.
## Each part is a "how far from its surface" function, cut into triangles by _carve().

const OUT := "res://assets/models/arcade/"
const PAINT := "res://assets/materials/arcade/grandma_paint.tres"
const GLASS := "res://assets/materials/arcade/grandma_glass.tres"
const MATS := "res://assets/materials/arcade/"
const UNIT := 0.0275        # metres for one unit of the drawing (her whole head: 36)
const MID := 20.5
const JAW_AT := Vector3(0, -6.5, -1.0)   # what the jaw turns round

const SKIN := Color("ffdc5d")
const HAIR := Color("8b8d91")
const BUN := Color("6d6e71")
const BROW := Color("808285")
const LIPS := Color("df1f32")
const NOSE := Color("c1694f")
const EYES := Color("3a120a")
const PEARL := Color("aa8dd8")
const TEETH := Color("efe6c8")
const GUMS := Color("b8485a")

const HAIRLINE: Array[Vector2] = [Vector2(0, 10), Vector2(1.1, 12), Vector2(3, 13.3), Vector2(6, 14), Vector2(9, 15), Vector2(11.4, 17.4), Vector2(12.6, 20), Vector2(13, 23.5)]

var _st: SurfaceTool
var _unit := UNIT
var _rng := RandomNumberGenerator.new()
var _lines: Array = []   # what's carved into her face: [points, depth, width]


func _initialize() -> void:
	_wrinkles()
	var head := ArrayMesh.new()
	_begin()
	_carve(_skull, SKIN, Vector3(-17, -17, -13), Vector3(17, 18, 15), 0.34, _in_cut, func(p: Vector3) -> bool: return _hair(p) < -0.7 or p.z < -6.0)
	_carve(_hair, HAIR, Vector3(-17, -5, -13), Vector3(17, 19, 16), 0.36, _hair_cut, func(p: Vector3) -> bool: return _skull(p) < -0.6)
	_carve(_bun, BUN, Vector3(-6, 11, -7), Vector3(6, 22, 6), 0.32, _bun_cut, func(p: Vector3) -> bool: return _hair(p) < -0.4)
	for s: float in [-1.0, 1.0]:
		var brow: Array[Vector3] = []
		for k in 5:
			brow.append(_on_face(s * (4.0 + k * 0.75), MID - 18.0 + [0.0, 0.1, 0.12, 0.05, -0.12][k], 0.25))
		_carve(_tube.bind(brow, 1.0), BROW, Vector3(-9, 0.5, 4), Vector3(9, 4.5, 15), 0.24, _brow_cut)
	var nose: Vector3 = _on_face(0.0, MID - 27.0, 0.4)
	_carve(func(p: Vector3) -> float: return _smin(_ball(p - nose, Vector3(2.1, 1.35, 1.9)), _ball(p - nose - Vector3(0, 1.6, -0.9), Vector3(1.0, 2.4, 1.4)), 1.0), NOSE,
		nose - Vector3(4, 4, 4), nose + Vector3(4, 6, 4), 0.36)
	var upper: Array[Vector3] = []
	for k in 13:
		var x := -4.5 + k * 0.75
		upper.append(_on_face(x, MID - _mouth(x) + 0.42, 0.05))
	_carve(func(p: Vector3) -> float: return _smax(_tube(p, upper, 0.62), (MID - p.y) - _mouth(p.x) + 0.04, 0.1), LIPS, Vector3(-6, -12, 3), Vector3(6, -6, 14), 0.22)
	# her upper teeth, behind the lip
	for k in 6:
		var x := (k - 2.5) * 1.22
		var c := _on_face(x, MID - 30.6, -1.7)
		c.y = MID - _mouth(x) - 0.15
		_carve(_rounded.bind(c, Vector3(0.56, 1.0, 0.5), 0.3), TEETH, c - Vector3(1.4, 2, 1.4), c + Vector3(1.4, 2, 1.4), 0.2)
	var gum: Array[Vector3] = []
	for k in 7:
		var x := (k - 3) * 1.25
		var g := _on_face(x, MID - 30.6, -1.8)
		g.y = MID - _mouth(x) + 0.95
		gum.append(g)
	_carve(_tube.bind(gum, 0.75), GUMS, Vector3(-6, -12, 0), Vector3(6, -6, 13), 0.3)
	_into(head, PAINT)
	_begin()
	for s: float in [-1.0, 1.0]:
		var eye: Array[Vector3] = [_on_face(s * 5.0, MID - 21.0, 0.0), _on_face(s * 5.0, MID - 23.0, 0.0)]
		_carve(_tube.bind(eye, 1.12), EYES, Vector3(s * 5 - 2.5, -5.5, 5), Vector3(s * 5 + 2.5, 2.5, 15), 0.2)
		var pearl := Vector3(s * 14.3, MID - 25.2, 0.6)
		_carve(func(p: Vector3) -> float: return (p - pearl).length() - 1.25, PEARL, pearl - Vector3.ONE * 2, pearl + Vector3.ONE * 2, 0.22)
	_into(head, GLASS)
	_save(head, "grandma_head")

	var jaw := ArrayMesh.new()
	_begin()
	_carve(_jaw, SKIN, Vector3(-7, -18, -3), Vector3(7, -7, 15), 0.3, _jaw_cut, Callable(), JAW_AT)
	var lower: Array[Vector3] = []
	for k in 13:
		var x := -4.5 + k * 0.75
		lower.append(_on_face(x, MID - _mouth(x) - 0.42, 0.05))
	_carve(func(p: Vector3) -> float: return _smax(_smax(_tube(p, lower, 0.62), _mouth(p.x) - (MID - p.y) + 0.04, 0.1), absf(p.x) - 4.75, 0.1), LIPS, Vector3(-6, -13, 3), Vector3(6, -7, 14), 0.22, Callable(), Callable(), JAW_AT)
	for k in 6:
		var x := (k - 2.5) * 1.18
		var c := _on_face(x, MID - 31.4, -1.9)
		c.y = MID - _mouth(x) - 0.75
		_carve(_rounded.bind(c, Vector3(0.52, 0.7, 0.45), 0.28), TEETH, c - Vector3(1.4, 2, 1.4), c + Vector3(1.4, 2, 1.4), 0.2, Callable(), Callable(), JAW_AT)
	_into(jaw, PAINT)
	_save(jaw, "grandma_jaw")

	_unit = 1.0
	_rng.seed = 1987
	_body()
	_lever_arm()
	_sign()
	_lemon_shapes()
	_on_break()
	quit()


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
		tris += m.surface_get_array_index_len(i) / 3
	ResourceSaver.save(m, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
	print(name, " ", m.get_aabb(), " ", tris, " triangles")


# ---------------------------------------------------------------- her parts (how far from the surface, under 0 = inside)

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


## Her smile in the drawing: its y at x.
static func _mouth(x: float) -> float:
	return 30.65 - 0.05 * x * x


## Her face whole, nothing carved yet.
func _plain(p: Vector3) -> float:
	var q := Vector3(absf(p.x), p.y, p.z)
	var d := _ball(q, Vector3(13.0, 15.9, 12.0))
	d = _smin(d, _ball(q - Vector3(6.6, -5.6, 8.0), Vector3(3.9, 3.4, 3.6)), 3.0)      # her cheeks
	d = _smin(d, _ball(q - Vector3(0, -12.6, 6.6), Vector3(4.4, 3.0, 4.0)), 2.5)       # her chin
	d = _smax(d, -_ball(q - Vector3(5.0, -1.4, 13.4), Vector3(3.3, 3.4, 3.2)), 2.4)    # where her eyes sit
	return d


func _face(p: Vector3) -> float:
	var d := _plain(p)
	if p.z > 2.0 and d < 1.5:
		d += _cut(p)[0]
	return d


func _skull(p: Vector3) -> float:
	var d := _face(p)
	var q := Vector3(absf(p.x), p.y, p.z)
	var ear := _ball(q - Vector3(13.4, -0.8, -0.6), Vector3(2.1, 4.0, 1.7))
	ear = _smax(ear, -_ball(q - Vector3(14.6, -0.6, 1.0), Vector3(1.0, 2.6, 1.2)), 0.5)
	d = _smin(d, ear, 0.8)
	return maxf(d, -_mouth_hole(p, 0.0))


## The way the jaw goes: from her smile down through her chin.
func _mouth_hole(p: Vector3, gap: float) -> float:
	var up := _mouth(p.x) - (MID - p.y)
	return maxf(maxf(absf(p.x) - 5.0 + gap, up + gap), 1.5 - p.z + gap)


func _jaw(p: Vector3) -> float:
	var d := maxf(_face(p), _mouth_hole(p, 0.14))
	return _smax(d, -_ball(p - Vector3(0, MID - 30.6, 4.0), Vector3(3.9, 1.6, 4.6)), 0.4)   # (hollow behind her teeth)


func _hairline_far(p: Vector3) -> float:
	var q := Vector2(absf(p.x), MID - p.y)
	var best := 1e9
	for i in HAIRLINE.size() - 1:
		best = minf(best, q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q, HAIRLINE[i], HAIRLINE[i + 1])))
	best = sqrt(best)
	var line := 23.5
	for i in HAIRLINE.size() - 1:
		if q.x <= HAIRLINE[i + 1].x:
			line = remap(q.x, HAIRLINE[i].x, HAIRLINE[i + 1].x, HAIRLINE[i].y, HAIRLINE[i + 1].y)
			break
	return best if q.y < line or q.x > 13.0 else -best   # (over 0: hair)


func _strand(p: Vector3) -> float:
	var l := _hairline_far(p)
	return 0.5 + 0.5 * sin(l * 4.6 + 0.5 * sin(p.x * 0.5 + p.y * 0.3))


func _hair(p: Vector3) -> float:
	var d := _ball(p - Vector3(0, MID - 17.2, 0), Vector3(15.5, 14.3, 14.0))
	if d > 2.0:
		return d
	var l := _hairline_far(p)
	d = _smax(d, (-l if p.z > -2.0 else -20.0) * 0.9, 1.4)
	d = _smax(d, (MID - p.y) - 23.2, 1.6)
	d += 0.30 * _strand(p) * smoothstep(0.1, 1.0, l)
	return d + 0.9 * exp(-pow(p.x / 0.55, 2.0)) * smoothstep(0.0, 4.0, p.y)   # (parted in the middle)


func _hair_cut(p: Vector3) -> float:
	return pow(_strand(p), 2.0) * 0.75 * smoothstep(0.1, 1.0, _hairline_far(p)) + exp(-pow(p.x / 0.6, 2.0)) * 0.5


func _wound(p: Vector3) -> float:
	var q := p - Vector3(0, MID - 4.0, 0)
	return 0.5 + 0.5 * sin(Vector2(q.x / 5.0, q.y / 4.0).length() * 15.0 + atan2(q.x, q.y) * 2.0)


func _bun(p: Vector3) -> float:
	return _ball(p - Vector3(0, MID - 4.0, -0.5), Vector3(5.1, 4.1, 5.0)) + 0.34 * _wound(p)


func _bun_cut(p: Vector3) -> float:
	return pow(_wound(p), 2.0) * 0.8


func _brow_cut(p: Vector3) -> float:
	return 0.35 * (0.5 + 0.5 * sin(p.x * 7.0 + p.y * 4.0))


# ---------------------------------------------------------------- what's carved into her face

func _wrinkles() -> void:
	for s: float in [-1.0, 1.0]:
		_line([Vector2(s * 2.9, 25.6), Vector2(s * 4.6, 27.2), Vector2(s * 5.9, 29.2), Vector2(s * 6.1, 31.0)], 0.60, 0.46)   # from her nose round her mouth
		_line([Vector2(s * 3.1, 24.2), Vector2(s * 4.4, 25.2), Vector2(s * 6.0, 25.2), Vector2(s * 7.4, 24.2)], 0.42, 0.40)   # under her eyes
		_line([Vector2(s * 7.6, 21.2), Vector2(s * 9.6, 20.2)], 0.32, 0.36)
		_line([Vector2(s * 7.8, 22.3), Vector2(s * 10.0, 22.3)], 0.32, 0.36)
		_line([Vector2(s * 7.6, 23.3), Vector2(s * 9.5, 24.3)], 0.32, 0.36)
		_line([Vector2(s * 5.05, 30.0), Vector2(s * 5.05, 36.0)], 0.25, 0.22)   # beside the jaw
	_line([Vector2(-3.9, 14.9), Vector2(-1.8, 14.4), Vector2(0, 14.7), Vector2(1.8, 14.4), Vector2(3.9, 14.9)], 0.36, 0.38)
	_line([Vector2(-4.6, 16.2), Vector2(-2.0, 15.8), Vector2(0, 16.1), Vector2(2.0, 15.8), Vector2(4.6, 16.2)], 0.36, 0.38)


func _line(points: Array, deep: float, wide: float) -> void:
	_lines.append([points, deep, wide])


## [how deep it's cut here, the same from 0 to 1]
func _cut(p: Vector3) -> Array:
	var q := Vector2(p.x, MID - p.y)
	var deep := 0.0
	var dirt := 0.0
	for l: Array in _lines:
		var best := 1e9
		for i in (l[0] as Array).size() - 1:
			best = minf(best, q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q, l[0][i], l[0][i + 1])))
		if best < 4.0:
			var g := exp(-best / (l[2] * l[2]))
			deep = maxf(deep, g * l[1])
			dirt = maxf(dirt, g)
	return [deep, dirt]


func _in_cut(p: Vector3) -> float:
	if p.z < 1.0:
		return 0.0
	if _plain(p) < -0.6:
		return 1.0   # (inside her mouth)
	return _cut(p)[1] * 0.8


func _jaw_cut(p: Vector3) -> float:
	return 1.0 if _plain(p) < -0.6 else _cut(p)[1] * 0.8


## The spot on her face at x, y, `out` in front of it.
func _on_face(x: float, y: float, out: float) -> Vector3:
	var z := 18.0
	for i in 40:
		z -= _plain(Vector3(x, y, z)) * 0.8
	return Vector3(x, y, z + out)


# ---------------------------------------------------------------- from "how far" to triangles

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


# ---------------------------------------------------------------- the rest of her, in metres

const SCREEN := Vector2(0.78, 0.43875)   # its glass, as on every cabinet (16:9)
const SCREEN_AT := Vector3(0, 1.42, 0.58)
const SCREEN_TILT := -0.17
const ELBOW := Vector3(0.90, 1.24, 0.20)   # what her lever arm turns round
const SIGN_AT := Vector3(0, 3.50, 0.20)

const DRESS := Color("4a2a63")
const SHAWL := Color("a3182c")
const YARN := Color("cf9a1e")
const WOODEN := Color("5a3217")
const GOLD := Color("e0a52a")
const BAG := Color("6e1f2a")
const RED := Color("e0202c")
const BLACK := Color("15121a")

var _tilt := Transform3D(Basis(Vector3.RIGHT, SCREEN_TILT), SCREEN_AT)
var _untilt := _tilt.affine_inverse()


func _body() -> void:
	var m := ArrayMesh.new()
	_begin()
	_carve(_dress, DRESS, Vector3(-1.0, 0.0, -0.75), Vector3(1.0, 2.35, 0.95), 0.024, _dress_cut, func(p: Vector3) -> bool: return _shawl(p) < -0.02 or p.z < -0.5 or p.y < 0.03)
	for s: float in [-1.0, 1.0]:   # her sleeves
		var out := ELBOW if s > 0.0 else Vector3(-0.86, 1.16, 0.34)
		var sleeve: Array[Vector3] = [Vector3(s * 0.56, 1.64, 0.02), out + Vector3(-s * 0.03, 0.05, -0.02)]
		_carve(func(p: Vector3) -> float: return _tube(p, sleeve, 0.125) + 0.008 * sin((p.y + p.x * s * 0.5) * 70.0), DRESS,
			Vector3(minf(s * 0.4, s * 1.1), 0.95, -0.2), Vector3(maxf(s * 0.4, s * 1.1), 1.85, 0.6), 0.018)
		_carve(func(p: Vector3) -> float: return (p - out).length() - 0.098, WOODEN, out - Vector3.ONE * 0.12, out + Vector3.ONE * 0.12, 0.014)   # (a wooden ball for an elbow)
	# What's behind the glass, and the board you play at.
	_carve(func(p: Vector3) -> float: return _rounded(_untilt * p, Vector3(0, 0, -0.20), Vector3(0.44, 0.27, 0.19), 0.03), WOODEN, Vector3(-0.5, 1.05, 0.05), Vector3(0.5, 1.8, 0.75), 0.02)
	var board := Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, 1.10, 0.72))
	var off_board := board.affine_inverse()
	_carve(func(p: Vector3) -> float: return _rounded(off_board * p, Vector3.ZERO, Vector3(0.53, 0.030, 0.17), 0.016), WOODEN, Vector3(-0.58, 1.0, 0.5), Vector3(0.58, 1.2, 0.95), 0.012)
	for b: Array in [[-0.24, 0.040, "2f6fe0"], [-0.13, 0.040, "2f6fe0"], [-0.01, 0.046, "e0202c"], [0.12, 0.046, "e8a317"], [0.30, 0.066, "2fae4a"]]:   # (the game's own buttons, off a coat)
		_coat_button(board * Transform3D(Basis(Vector3.UP, _rng.randf() * 1.5), Vector3(b[0], 0.030, 0.02)), b[1], Color(b[2] as String))
	_resting_arm()
	_bag()
	_into(m, PAINT)
	_begin()
	_carve(_shawl, SHAWL, Vector3(-1.05, 0.7, -0.80), Vector3(1.05, 2.45, 0.85), 0.024, _shawl_stripe, func(p: Vector3) -> bool: return _dress(p) < -0.015 or p.z < -0.55)
	var collar: Array[Vector3] = []
	for k in 25:
		var a := TAU * k / 24.0
		collar.append(Vector3(sin(a) * 0.41, 1.82 - 0.11 * cos(a), 0.08 + cos(a) * 0.36))
	_carve(func(p: Vector3) -> float: return _tube(p, collar, 0.082) + 0.010 * sin(atan2(p.x, p.z - 0.1) * 34.0 + p.y * 40.0), SHAWL, Vector3(-0.55, 1.6, -0.4), Vector3(0.55, 2.05, 0.6), 0.022)
	_fringe()
	for s: float in [-1.0, 1.0]:   # her slippers
		var at := Vector3(s * 0.24, 0.075, 0.73)
		_carve(func(p: Vector3) -> float: return _ball(p - at, Vector3(0.12, 0.085, 0.19)), Color("e58aa8"), at - Vector3(0.15, 0.075, 0.22), at + Vector3(0.15, 0.12, 0.22), 0.018)
		_carve(func(p: Vector3) -> float: return (p - at - Vector3(0, 0.08, 0.10)).length() - 0.042 + 0.006 * sin(p.x * 260.0) * sin(p.y * 240.0), YARN, at + Vector3(-0.06, 0.02, 0.04), at + Vector3(0.06, 0.14, 0.16), 0.011)
	_into(m, MATS + "grandma_wool.tres")
	_begin()
	_screen_frame()
	_coins()
	_into(m, MATS + "grandma_gold.tres")
	_save(m, "grandma_body")


func _torso(p: Vector3) -> float:
	var d := _ball(p - Vector3(0, 1.12, -0.10), Vector3(0.69, 0.90, 0.50))
	d = _smin(d, _ball(p - Vector3(0, 1.84, -0.20), Vector3(0.58, 0.44, 0.40)), 0.25)   # (her back, bent)
	return _smin(d, _ball(Vector3(absf(p.x), p.y, p.z) - Vector3(0.50, 1.64, -0.04), Vector3(0.24, 0.25, 0.25)), 0.18)


func _dress(p: Vector3) -> float:
	var d := _torso(p)
	d = _smin(d, _ball(p - Vector3(0, 0.22, 0.06), Vector3(0.82, 0.82, 0.64)), 0.2)
	d = _smin(d, _ball(Vector3(absf(p.x), p.y, p.z) - Vector3(0.28, 0.50, 0.40), Vector3(0.32, 0.36, 0.38)), 0.16)   # her knees
	d += 0.018 * _fold(p) * smoothstep(1.0, 0.45, p.y)
	return maxf(d, 0.015 - p.y)


func _fold(p: Vector3) -> float:
	var a := atan2(p.x, p.z + 0.1)
	return 0.5 + 0.5 * sin(a * 23.0 + 1.6 * sin(a * 5.0) + p.y * 1.5)


func _dress_cut(p: Vector3) -> float:
	return pow(_fold(p), 3.0) * 0.6 * smoothstep(1.0, 0.45, p.y)


const OVER_ARM: Array[Vector3] = [Vector3(0.52, 1.64, 0.0), Vector3(0.70, 1.46, 0.08)]

## How high the shawl's edge hangs here.
func _edge(x: float) -> float:
	return 0.86 + 0.30 * pow(absf(x), 1.5)


func _shawl(p: Vector3) -> float:
	var d := _smin(_torso(p), _rounded(_untilt * p, Vector3(0, 0, -0.22), Vector3(0.47, 0.29, 0.20), 0.06), 0.16)
	d = _smin(d, _tube(Vector3(absf(p.x), p.y, p.z), OVER_ARM, 0.135), 0.10) - 0.045   # (it hangs over her arms)
	if d > 0.2:
		return d
	d += 0.012 * sin(atan2(p.x, p.z + 0.1) * 13.0 + p.y * 2.0)
	d = _smax(d, _edge(p.x) - p.y, 0.03)
	if p.z > 0.0:   # (open in front, round the screen and down)
		var q := _untilt * p
		var open := maxf(absf(q.x) - 0.425, q.y - 0.255)
		d = _smax(d, -open, 0.03)
	return d


func _shawl_stripe(p: Vector3) -> float:
	var up := p.y - _edge(p.x)
	var out := minf(minf(absf(up - 0.0675) - 0.0175, absf(up - 0.165) - 0.035), absf(up - 0.2625) - 0.0175)   # (how far outside the nearest stripe: the shader cuts it at half)
	return clampf(0.5 - out * 12.0, 0.0, 1.0)


## Tassels along the shawl's edge.
func _fringe() -> void:
	for k in 46:
		var a := TAU * (k + 0.5) / 46.0
		var dir := Vector3(sin(a), 0, cos(a))
		if absf(a - PI) < 0.7:
			continue   # (her back, to the wall)
		var at := dir * 1.1 + Vector3(0, 0, -0.1)
		for i in 30:
			at.y = _edge(at.x) + 0.012
			at -= dir * (_torso(at) - 0.03) * 0.7
		if absf(at.x) < 0.47 and at.z > 0.0:
			continue
		var line: Array[Vector3] = [at, at + Vector3(dir.x * 0.008, -0.045, dir.z * 0.008), at + Vector3(dir.x * 0.012 + _rng.randf_range(-0.01, 0.01), -0.11 - _rng.randf() * 0.02, dir.z * 0.012)]
		_carve(func(p: Vector3) -> float: return minf(_tube(p, line, 0.013 + 0.010 * smoothstep(at.y - 0.05, at.y - 0.12, p.y)), (p - line[1]).length() - 0.019), YARN,
			at - Vector3(0.045, 0.16, 0.045), at + Vector3(0.045, 0.03, 0.045), 0.011)


func _resting_arm() -> void:
	var skin: Array[Vector3] = [Vector3(-0.86, 1.15, 0.36), Vector3(-0.66, 1.19, 0.66)]
	var palm := Vector3(-0.50, 1.175, 0.79)
	var wrist: Array[Vector3] = [skin[1], palm]
	_carve(func(p: Vector3) -> float: return _smin(_smin(_tube(p, skin, 0.058), _tube(p, wrist, 0.040), 0.04), _ball(p - palm, Vector3(0.070, 0.036, 0.065)), 0.05), SKIN,
		Vector3(-1.0, 1.0, 0.25), Vector3(-0.38, 1.3, 0.9), 0.013)
	for k in 5:   # her fingers over the board's edge, nails done
		var x := -0.555 + k * 0.036
		var f: Array[Vector3] = [Vector3(x * 0.4 - 0.30, 1.185, 0.82), Vector3(x, 1.188 + 0.006 * (k % 2), 0.885), Vector3(x, 1.155, 0.925), Vector3(x, 1.105, 0.925)]
		if k == 4:   # (the thumb, lying on it)
			f = [Vector3(-0.46, 1.175, 0.78), Vector3(-0.405, 1.165, 0.81), Vector3(-0.375, 1.160, 0.855)]
		_carve(func(p: Vector3) -> float: return _tube(p, f, 0.0165) - 0.003 * exp(-pow((p - f[1]).length() / 0.015, 2.0)), SKIN, Vector3(-0.62, 1.07, 0.75), Vector3(-0.34, 1.23, 0.97), 0.0085)
		var tip: Vector3 = f[-1]
		var nail := Vector3(0.0125, 0.024, 0.009) if k < 4 else Vector3(0.012, 0.009, 0.022)
		_carve(func(p: Vector3) -> float: return _ball(p - tip - Vector3(0, -0.006, 0.012), nail), RED, tip - Vector3.ONE * 0.04, tip + Vector3.ONE * 0.04, 0.006)


func _lever_arm() -> void:
	var m := ArrayMesh.new()
	_begin()
	var bone: Array[Vector3] = [Vector3(0, 0.05, 0.0), Vector3(0, 0.40, 0.06)]
	var wrist: Array[Vector3] = [bone[1], Vector3(0, 0.50, 0.075)]
	_carve(func(p: Vector3) -> float: return _smin(_tube(p, bone, 0.056 - 0.02 * (p.y - 0.05)), _tube(p, wrist, 0.036), 0.03), SKIN, Vector3(-0.1, -0.02, -0.1), Vector3(0.1, 0.56, 0.18), 0.013)
	var fist := Vector3(0, 0.55, 0.085)
	_carve(func(p: Vector3) -> float: return _ball(p - fist - Vector3(0, 0, -0.012), Vector3(0.056, 0.060, 0.044)), SKIN, fist - Vector3.ONE * 0.09, fist + Vector3.ONE * 0.09, 0.011)
	for k in 4:   # her fingers round the rod
		var y := fist.y - 0.046 + k * 0.031
		var f: Array[Vector3] = [Vector3(0.050, y, 0.065), Vector3(0.040, y, 0.112), Vector3(0.0, y, 0.130), Vector3(-0.036, y, 0.112)]
		_carve(_tube.bind(f, 0.0165), SKIN, Vector3(-0.07, y - 0.03, 0.03), Vector3(0.08, y + 0.03, 0.16), 0.0085)
		_carve(func(p: Vector3) -> float: return _ball(p - Vector3(-0.044, y, 0.114), Vector3(0.018, 0.011, 0.012)), RED, Vector3(-0.08, y - 0.02, 0.08), Vector3(-0.01, y + 0.02, 0.15), 0.006)
	var thumb: Array[Vector3] = [Vector3(-0.045, fist.y - 0.02, 0.06), Vector3(-0.042, fist.y + 0.035, 0.085), Vector3(-0.015, fist.y + 0.066, 0.112)]
	_carve(_tube.bind(thumb, 0.018), SKIN, Vector3(-0.09, 0.48, 0.02), Vector3(0.03, 0.66, 0.16), 0.0085)
	_into(m, PAINT)
	_begin()
	var rod: Array[Vector3] = [Vector3(0, 0.44, 0.085), Vector3(0, 0.74, 0.098)]
	_carve(_tube.bind(rod, 0.015), Color("b9bcc6"), Vector3(-0.03, 0.42, 0.05), Vector3(0.03, 0.78, 0.13), 0.009)
	_into(m, MATS + "grandma_gold.tres")
	_begin()
	_carve(func(p: Vector3) -> float: return (p - Vector3(0, 0.80, 0.10)).length() - 0.088, RED, Vector3(-0.1, 0.70, 0.0), Vector3(0.1, 0.90, 0.2), 0.013)   # (the game's red knob)
	_into(m, GLASS)
	_save(m, "grandma_arm")


func _coat_button(at: Transform3D, r: float, paint: Color) -> void:
	var back := at.affine_inverse()
	var far := func(w: Vector3) -> float:
		var p := back * w
		var flat := Vector2(p.x, p.z).length()
		var d := _smax(flat - r, absf(p.y - 0.008) - 0.012, 0.008)
		d = _smax(d, -maxf(flat - r * 0.72, 0.014 - p.y), 0.006)   # (its rim stands up)
		return maxf(d, -(Vector2(absf(p.x) - r * 0.24, absf(p.z) - r * 0.24).length() - r * 0.13))
	_carve(far, paint, at.origin - Vector3(r + 0.02, 0.04, r + 0.02), at.origin + Vector3(r + 0.02, 0.05, r + 0.02), 0.0065)


# ---------------------------------------------------------------- her handbag: the coins, and her teeth

const BAG_AT := Vector3(0.02, 0.66, 0.97)

func _bag_out(p: Vector3) -> float:
	var q := p - BAG_AT
	var wide := 0.30 - 0.05 * smoothstep(-0.1, 0.17, q.y)
	return _rounded(q, Vector3.ZERO, Vector3(wide, 0.19, 0.135 + 0.015 * smoothstep(0.0, 0.18, q.y)), 0.09)


func _bag_far(p: Vector3) -> float:
	var d := _bag_out(p)
	var skin := maxf(d, -maxf(d + 0.022, BAG_AT.y + 0.02 - p.y))   # (hollow from a bit over its middle)
	return maxf(skin, p.y - BAG_AT.y - 0.15)


func _bag() -> void:
	_carve(_bag_far, BAG, BAG_AT - Vector3(0.34, 0.22, 0.18), BAG_AT + Vector3(0.34, 0.20, 0.18), 0.015, func(p: Vector3) -> float: return 0.7 if _bag_out(p) < -0.012 else 0.0)
	for s: float in [-1.0, 1.0]:   # its handles, over the board
		var strap: Array[Vector3] = [BAG_AT + Vector3(s * 0.19, 0.13, -0.10), Vector3(s * 0.20, 0.98, 0.89), Vector3(s * 0.20, 1.115, 0.90), Vector3(s * 0.20, 1.135, 0.875), Vector3(s * 0.20, 1.115, 0.85)]
		_carve(_tube.bind(strap, 0.014), BAG, Vector3(s * 0.2 - 0.04, 0.74, 0.70), Vector3(s * 0.2 + 0.05, 1.18, 0.95), 0.010)
	# Her teeth, on top of the money: gums in a U, two rows, half open.
	for half: float in [-1.0, 1.0]:
		var jaw := Transform3D(Basis.from_euler(Vector3(0.35 - half * 0.28, 0.35, 0.06)), BAG_AT + Vector3(0.07, 0.222 + half * 0.030, 0.02))
		var gum: Array[Vector3] = []
		for k in 13:
			var a := lerpf(-1.75, 1.75, k / 12.0)
			gum.append(jaw * Vector3(sin(a) * 0.062, half * 0.020, cos(a) * 0.066 - 0.02))
		_carve(_tube.bind(gum, 0.0165), GUMS, jaw.origin - Vector3.ONE * 0.13, jaw.origin + Vector3.ONE * 0.13, 0.010)
		for k in 9:
			var a := lerpf(-1.45, 1.45, k / 8.0)
			var t := jaw * Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 0.068, half * 0.002, cos(a) * 0.072 - 0.02))
			var back := t.affine_inverse()
			_carve(func(p: Vector3) -> float: return _rounded(back * p, Vector3.ZERO, Vector3(0.0125, 0.015, 0.0085), 0.006), TEETH, t.origin - Vector3.ONE * 0.026, t.origin + Vector3.ONE * 0.026, 0.0062)


func _coins() -> void:
	for k in 74:
		var p := Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		var at := BAG_AT + Vector3(p.x * 0.215, 0.10 + 0.075 * (1.0 - p.length_squared() * 0.5) + _rng.randf_range(-0.012, 0.014), p.y * 0.095)
		_coin(Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf() * TAU, _rng.randf_range(-0.6, 0.6))), at))
	_coin(Transform3D(Basis.from_euler(Vector3(1.15, 0.2, 0.1)), BAG_AT + Vector3(-0.14, 0.135, 0.150)))   # (one on its way out)
	for k in 9:   # and on the floor
		var at := Vector3(_rng.randf_range(-0.30, 0.42), 0.024, _rng.randf_range(1.02, 1.34))
		_coin(Transform3D(Basis.from_euler(Vector3(0, _rng.randf() * TAU, 0.0 if k % 3 else 0.16)), at + Vector3.UP * (0.0 if k % 3 else 0.010)))


func _coin(at: Transform3D) -> void:
	const R := 0.036
	const THICK := 0.0045
	const N := 18
	var col := GOLD.lerp(Color("ffd860"), _rng.randf()).srgb_to_linear()
	var rings := [[0.0, 0.6], [R * 0.74, 0.6], [R * 0.80, 1.0], [R, 1.0]]
	for k in N:
		var a := TAU * k / N
		var b := TAU * (k + 1) / N
		for side: float in [-1.0, 1.0]:
			for i in 3:
				_flat(at, [_round(a, rings[i], side * THICK), _round(b, rings[i], side * THICK), _round(b, rings[i + 1], side * THICK), _round(a, rings[i + 1], side * THICK)], Vector3(0, side, 0), col)
		_flat(at, [_round(a, [R, 1.0], -THICK), _round(b, [R, 1.0], -THICK), _round(b, [R, 1.0], THICK), _round(a, [R, 1.0], THICK)], Vector3(sin((a + b) * 0.5), 0, cos((a + b) * 0.5)), col)


func _round(a: float, ring: Array, y: float) -> Vector3:
	return Vector3(sin(a) * ring[0], y * ring[1], cos(a) * ring[0])


func _flat(at: Transform3D, c: Array, out: Vector3, col: Color) -> void:
	var order: Array = [0, 1, 2, 0, 2, 3]
	if ((c[2] as Vector3) - c[1]).cross((c[3] as Vector3) - c[2]).dot(out) > 0.0:   # (the engine wants them clockwise)
		order = [0, 2, 1, 0, 3, 2]
	for i: int in order:
		_st.set_normal(at.basis * out)
		_st.set_color(col)
		_st.add_vertex(at * (c[i] as Vector3))


## A gold frame round the glass, twisted like a rope.
func _screen_frame() -> void:
	var w := SCREEN.x * 0.5 + 0.028
	var h := SCREEN.y * 0.5 + 0.028
	var loop: Array[Vector3] = []
	for c: Array in [[w, h, 0.0], [-w, h, 0.5], [-w, -h, 1.0], [w, -h, 1.5]]:
		for k in 4:
			var a: float = (c[2] + k / 6.0) * PI
			const R := 0.035
			loop.append(_tilt * Vector3(c[0] - signf(c[0]) * R + cos(a) * R, c[1] - signf(c[1]) * R + sin(a) * R, 0.005))
	loop.append(loop[0])
	_carve(func(p: Vector3) -> float:
		var q := _untilt * p
		return _tube(p, loop, 0.034) + 0.006 * sin((q.x + q.y if q.x * q.y < 0.0 else q.x - q.y) * 90.0 + q.z * 60.0),
		GOLD, Vector3(-0.50, 1.12, 0.46), Vector3(0.50, 1.74, 0.74), 0.012)


# ---------------------------------------------------------------- the sign over her, and its lemons

func _sign() -> void:
	var m := ArrayMesh.new()
	_begin()
	_carve(func(p: Vector3) -> float: return _rounded(p, SIGN_AT, Vector3(0.86, 0.20, 0.04), 0.03), BLACK, SIGN_AT - Vector3(0.92, 0.26, 0.08), SIGN_AT + Vector3(0.92, 0.26, 0.08), 0.025)
	for s: float in [-1.0, 1.0]:   # two posts out of her shawl
		var post: Array[Vector3] = [Vector3(s * 0.34, 1.95, -0.28), Vector3(s * 0.44, 2.7, -0.06), SIGN_AT + Vector3(s * 0.45, -0.1, -0.04)]
		_carve(_tube.bind(post, 0.026), BLACK, Vector3(s * 0.45 - 0.2, 1.85, -0.4), Vector3(s * 0.45 + 0.2, 3.42, 0.2), 0.017)
	_into(m, PAINT)
	_begin()
	var rim: Array[Vector3] = []
	for c: Vector2 in [Vector2(0.84, 0.18), Vector2(-0.84, 0.18), Vector2(-0.84, -0.18), Vector2(0.84, -0.18), Vector2(0.84, 0.18)]:
		rim.append(SIGN_AT + Vector3(c.x, c.y, 0.035))
	_carve(_tube.bind(rim, 0.022), GOLD, SIGN_AT - Vector3(0.92, 0.26, 0.02), SIGN_AT + Vector3(0.92, 0.26, 0.09), 0.013)
	for k in 3:   # chains for the lemons; the one in the middle has nobody on it
		var top := SIGN_AT + Vector3((k - 1) * 0.66, -0.20, 0.0)
		for i in 3:
			var link: Array[Vector3] = []
			for j in 13:
				var a := TAU * j / 12.0
				link.append(top + Vector3(0, -0.018 - i * 0.030, 0) + Basis(Vector3.UP, PI * 0.5 * (i % 2)) * Vector3(cos(a) * 0.010, sin(a) * 0.020, 0))
			_carve(_tube.bind(link, 0.0045), Color("8f8a80"), top + Vector3(-0.022, -0.048 - i * 0.030, -0.022), top + Vector3(0.022, 0.012 - i * 0.030, 0.022), 0.0045)
		var hook: Array[Vector3] = [top + Vector3(0, -0.092, 0)]
		for i in 9:
			var a := lerpf(0.5, -0.9, i / 8.0) * PI
			hook.append(top + Vector3(cos(a) * 0.020, -0.128 + sin(a) * 0.020, 0))
		_carve(_tube.bind(hook, 0.0065), Color("8f8a80"), top - Vector3(0.04, 0.17, 0.02), top + Vector3(0.04, -0.08, 0.02), 0.0055)
	_into(m, MATS + "grandma_gold.tres")
	_begin()
	const BULBS := 48
	const HALF := Vector2(0.84, 0.18)
	for k in BULBS:
		var along := 4.0 * (HALF.x + HALF.y) * k / BULBS
		var at := SIGN_AT + Vector3(0, 0, 0.058)
		for c: Array in [[Vector2(-1, 1), Vector2(1, 0), HALF.x * 2], [Vector2(1, 1), Vector2(0, -1), HALF.y * 2], [Vector2(1, -1), Vector2(-1, 0), HALF.x * 2], [Vector2(-1, -1), Vector2(0, 1), HALF.y * 2]]:
			if along < c[2]:
				var flat: Vector2 = (c[0] as Vector2) * HALF + (c[1] as Vector2) * along
				at += Vector3(flat.x, flat.y, 0)
				break
			along -= c[2]
		_bead(at, 0.017, Color(float(k) / BULBS, 1.0 if k == 13 else 0.0, 0))
	_into(m, MATS + "grandma_bulbs.tres")
	_save(m, "grandma_sign")


func _bead(at: Vector3, r: float, col: Color) -> void:
	const N := 8
	const M := 5
	for i in M:
		for k in N:
			var c: Array = []
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var a := TAU * (k + q.x) / N
				var b := PI * (i + q.y) / M
				c.append(Vector3(sin(b) * sin(a), cos(b), sin(b) * cos(a)))
			for j: int in [0, 1, 2, 0, 2, 3]:
				_st.set_normal(c[j])
				_st.set_color(col)
				_st.add_vertex(at + (c[j] as Vector3) * r)


const LEMON := Color("ffcc4d")
const LEAF := Color("5c913b")

## One lemon, hanging by its stem (0, 0, 0), its leaves as in the game's drawing.
func _lemon_far(p: Vector3) -> float:
	var q := p - Vector3(0, -0.155, 0)
	var d := _ball(q, Vector3(0.093, 0.112, 0.093))
	d = _smin(d, _ball(q - Vector3(0, -0.112, 0), Vector3(0.024, 0.026, 0.024)), 0.05)
	d = _smin(d, _ball(q - Vector3(0, 0.100, 0), Vector3(0.036, 0.024, 0.036)), 0.04)
	return d + 0.0012 * sin(q.x * 210.0) * sin(q.y * 190.0) * sin(q.z * 200.0)


func _lemon_body(about: Vector3) -> void:
	_carve(_lemon_far, LEMON, Vector3(-0.12, -0.32, -0.12), Vector3(0.12, -0.01, 0.12), 0.011, Callable(), Callable(), about)
	var stem: Array[Vector3] = [Vector3(0, -0.04, 0), Vector3(0.006, -0.012, 0), Vector3(0.0, 0.012, 0)]
	var green := func(_p: Vector3) -> float: return 1.0
	_carve(_tube.bind(stem, 0.009), LEAF, Vector3(-0.03, -0.06, -0.03), Vector3(0.03, 0.03, 0.03), 0.007, green, Callable(), about)
	for s: float in [-1.0, 1.0]:
		var leaf := Transform3D(Basis.from_euler(Vector3(0.25, 0.0, s * -0.45)), Vector3(s * 0.062, -0.050, 0.02))
		var back := leaf.affine_inverse()
		_carve(func(p: Vector3) -> float:
			var q := back * p
			q.y += q.x * q.x * 4.0
			return maxf(_ball(q, Vector3(0.068, 0.030, 0.034)), absf(q.y) - 0.005), LEAF, leaf.origin - Vector3(0.085, 0.06, 0.06), leaf.origin + Vector3(0.085, 0.06, 0.06), 0.008, green, Callable(), about)


func _lemon_shapes() -> void:
	var m := ArrayMesh.new()
	_begin()
	_lemon_body(Vector3.ZERO)
	_into(m, MATS + "grandma_lemon.tres")
	_save(m, "grandma_lemon")


## The third one, on its break: on a crate, legs crossed, eyes half shut, a cigarette. Its stem is 0.50 up.
func _on_break() -> void:
	var m := ArrayMesh.new()
	var up := Vector3(0, 0.50, 0)
	_begin()
	_lemon_body(-up)
	_into(m, MATS + "grandma_lemon_off.tres")
	_begin()
	for k in 3:   # the crate
		for s: float in [-1.0, 1.0]:
			_carve(func(p: Vector3) -> float: return _rounded(p, Vector3(0, 0.035 + k * 0.072, s * 0.115), Vector3(0.15, 0.030, 0.010), 0.006), WOODEN, Vector3(-0.17, k * 0.072 - 0.01, s * 0.115 - 0.02), Vector3(0.17, 0.08 + k * 0.072, s * 0.115 + 0.02), 0.0085)
			_carve(func(p: Vector3) -> float: return _rounded(p, Vector3(s * 0.145, 0.035 + k * 0.072, 0), Vector3(0.010, 0.030, 0.11), 0.006), WOODEN, Vector3(s * 0.145 - 0.02, k * 0.072 - 0.01, -0.13), Vector3(s * 0.145 + 0.02, 0.08 + k * 0.072, 0.13), 0.0085)
	_carve(func(p: Vector3) -> float: return _rounded(p, Vector3(0, 0.222, 0), Vector3(0.155, 0.010, 0.125), 0.006), WOODEN, Vector3(-0.18, 0.20, -0.15), Vector3(0.18, 0.245, 0.15), 0.0085)
	var limbs: Array = [   # its legs (one over the other), its arms
		[Vector3(-0.045, 0.27, 0.06), Vector3(-0.055, 0.255, 0.165), Vector3(-0.050, 0.14, 0.185), Vector3(-0.050, 0.045, 0.185)],
		[Vector3(0.045, 0.27, 0.06), Vector3(0.030, 0.290, 0.180), Vector3(-0.045, 0.270, 0.205), Vector3(-0.085, 0.195, 0.235)],
		[Vector3(-0.085, 0.345, 0.02), Vector3(-0.155, 0.295, 0.03), Vector3(-0.140, 0.240, 0.06)],
		[Vector3(0.085, 0.345, 0.02), Vector3(0.150, 0.300, 0.07), Vector3(0.095, 0.320, 0.150)]]
	for l: Array in limbs:
		var line: Array[Vector3] = []
		line.assign(l)
		_carve(_tube.bind(line, 0.0095), BLACK, Vector3(-0.19, 0.0, -0.02), Vector3(0.19, 0.40, 0.27), 0.0075)
	for foot: Array in [[Vector3(-0.050, 0.026, 0.205), 0.0], [Vector3(-0.092, 0.178, 0.258), 0.5]]:
		var at: Vector3 = foot[0]
		var back := Transform3D(Basis(Vector3.RIGHT, foot[1]), at).affine_inverse()
		_carve(func(p: Vector3) -> float: return maxf(_ball(back * p, Vector3(0.026, 0.026, 0.046)), -0.020 - (back * p).y), RED, at - Vector3.ONE * 0.06, at + Vector3.ONE * 0.06, 0.0085)
	for h: Vector3 in [Vector3(-0.138, 0.236, 0.064), Vector3(0.092, 0.322, 0.156)]:
		_carve(func(p: Vector3) -> float: return _ball(p - h, Vector3(0.020, 0.018, 0.020)), Color("f2efe6"), h - Vector3.ONE * 0.03, h + Vector3.ONE * 0.03, 0.007)
	# its face: lids half down, bags under its eyes, a flat mouth with the cigarette in the corner
	var mid := up + Vector3(0, -0.145, 0)
	for s: float in [-1.0, 1.0]:
		var eye := mid + Vector3(s * 0.034, 0.018, 0.084)
		var box := Vector3.ONE * 0.034
		_carve(func(p: Vector3) -> float: return maxf(_ball(p - eye, Vector3(0.024, 0.026, 0.017)), eye.y + 0.002 - p.y), LEMON.darkened(0.22), eye - box, eye + box, 0.006)
		_carve(func(p: Vector3) -> float: return maxf(_ball(p - eye, Vector3(0.022, 0.024, 0.014)), p.y - eye.y - 0.002), Color("f6f1de"), eye - box, eye + box, 0.006)
		_carve(func(p: Vector3) -> float: return maxf(_ball(p - eye - Vector3(0.004, -0.004, 0.009), Vector3(0.008, 0.010, 0.008)), p.y - eye.y - 0.001), BLACK, eye - box, eye + box, 0.0045)
		var under: Array[Vector3] = [eye + Vector3(-0.018, -0.028, 0.004), eye + Vector3(0, -0.033, 0.007), eye + Vector3(0.018, -0.028, 0.002)]
		_carve(_tube.bind(under, 0.004), LEMON.darkened(0.45), eye - Vector3(0.035, 0.05, 0.02), eye + Vector3(0.035, -0.01, 0.025), 0.005)
	var mouth: Array[Vector3] = [mid + Vector3(-0.032, -0.048, 0.076), mid + Vector3(0.0, -0.044, 0.086), mid + Vector3(0.034, -0.050, 0.076)]
	_carve(_tube.bind(mouth, 0.0045), Color("4a1f10"), mid + Vector3(-0.05, -0.07, 0.05), mid + Vector3(0.05, -0.03, 0.10), 0.005)
	var cig: Array[Vector3] = [mid + Vector3(0.026, -0.048, 0.080), mid + Vector3(0.048, -0.058, 0.136)]
	_carve(_tube.bind(cig, 0.0062), Color("f4f1ea"), mid + Vector3(0.01, -0.08, 0.06), mid + Vector3(0.07, -0.03, 0.15), 0.005)
	_into(m, PAINT)
	_begin()
	_bead(cig[1] + Vector3(0.001, 0, 0.003), 0.0075, Color(0, 0, 0))
	_into(m, MATS + "grandma_ember.tres")
	_save(m, "grandma_break")
	print("the ember is at ", cig[1])
