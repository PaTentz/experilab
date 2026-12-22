extends SceneTree
## Makes the shapes of the tower's arcade machine (scenes/arcade/tower_cabinet.tscn), after the cover of
## A Totally Safe Tower: a crooked little brick tower with a window for the screen, dripping green, held up by a
## beam, and saves them in assets/models/arcade/. Run it again after changing a number:
##   Godot --headless --path . -s tools/tower_cabinet.gd -- --lab-defaults
## With cover=<the cover picture> it also cuts the angry cube's two faces out of it again (assets/textures/arcade/).

const OUT := "res://assets/models/arcade/"
const MATS := "res://assets/materials/arcade/"
const FACES := "res://assets/textures/arcade/angry_cube.png"
const LEAN := 0.16        # how far the top hangs over, metres (at 2.4 up)
const ROUND := 48         # corners round the tower

const SCREEN := Vector2(0.78, 0.43875)   # its glass, as on every cabinet (16:9)
const SCREEN_AT := Vector3(0.06, 1.5, 0.60)
const SCREEN_TILT := -0.17

var _st: SurfaceTool
var _rng := RandomNumberGenerator.new()
var _bend := true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("cover="):
			_cube_faces(a.substr(6))
	var tower := ArrayMesh.new()
	_rng.seed = 7
	_begin()
	_wall()
	_into(tower, "tower_brick")
	_begin()
	_stones()
	_into(tower, "tower_stone")
	_begin()
	_slimes()
	_st.generate_normals()
	_into(tower, "tower_slime")
	_begin()
	_bend = false
	_block(Transform3D(Basis(Vector3.BACK, 0.30), Vector3(0.86, 0.70, 0.12)), Vector3(0.09, 1.44, 0.08), 0.012)   # the beam that holds it up
	_block(Transform3D(Basis(Vector3.BACK, -0.1), Vector3(1.10, 0.035, 0.12)), Vector3(0.20, 0.07, 0.16), 0.01)
	_into(tower, "tower_wood")
	ResourceSaver.save(tower, OUT + "tower_body.res", ResourceSaver.FLAG_COMPRESS)
	print("tower_body ", tower.get_aabb())
	var trail := ArrayMesh.new()
	_begin()
	_trail()
	_into(trail, "tower_trail")
	ResourceSaver.save(trail, OUT + "tower_trail.res", ResourceSaver.FLAG_COMPRESS)
	quit()


func _begin() -> void:
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func _into(m: ArrayMesh, material: String) -> void:
	_st.index()
	_st.generate_tangents()
	_st.commit(m)
	m.surface_set_material(m.get_surface_count() - 1, load(MATS + material + ".tres"))
	m.surface_set_name(m.get_surface_count() - 1, material)


static func lean(y: float) -> float:
	return LEAN * pow(maxf(y, 0.0) / 2.4, 2.0)


func _crooked(v: Vector3) -> Vector3:
	return v + Vector3(lean(v.y), 0, 0) if _bend else v


func _radius(y: float) -> float:
	return lerpf(0.66, 0.555, clampf(y / 2.1, 0.0, 1.0)) + 0.11 * smoothstep(2.10, 2.30, y)


## The round wall, UV in metres (round it, up it).
func _wall() -> void:
	var ys: Array[float] = []
	for i in 25:
		ys.append(0.08 + i * (2.34 - 0.08) / 24.0)
	for i in ys.size() - 1:
		for k in ROUND:
			var q: Array[Vector3] = []
			var n: Array[Vector3] = []
			var uv: Array[Vector2] = []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)]:
				var a := TAU * (k + c.x) / ROUND - PI   # (the seam is at the back)
				var y := ys[i + c.y]
				var out := Vector3(sin(a), 0, cos(a))
				q.append(_crooked(out * _radius(y) + Vector3.UP * y))
				n.append(out)
				uv.append(Vector2(a * 0.6, y))
			for j: int in [0, 1, 2, 0, 2, 3]:
				_st.set_normal(n[j])
				_st.set_uv(uv[j])
				_st.set_color(Color(0, 0, 0))
				_st.add_vertex(q[j])


## Everything of big cut stones: foot, ledge, the screen's frame, the battlements.
func _stones() -> void:
	for k in 15:   # the foot
		_ring_stone(TAU * k / 15.0, TAU / 15.0, 0.50, 0.78 + _rng.randf_range(-0.03, 0.03), 0.0, _rng.randf_range(0.13, 0.17))
	for k in 18:   # under the battlements
		_ring_stone(TAU * k / 18.0, TAU / 18.0, 0.30, 0.71 + _rng.randf_range(-0.01, 0.015), 2.30, 2.42)
	for k in 9:   # the battlements
		_ring_stone(TAU * k / 9.0, TAU / 9.0 * 0.58, 0.50, 0.70 + _rng.randf_range(-0.02, 0.02), 2.42, 2.60 + _rng.randf_range(-0.03, 0.04))
	_ring_stone(0.0, TAU * 0.499, 0.0, 0.52, 2.38, 2.44)   # its roof, two halves
	_ring_stone(PI, TAU * 0.499, 0.0, 0.52, 2.38, 2.44)
	_bend = false
	# The ledge you play at: three slabs side by side, two courses under them.
	for k in 3:
		_block(Transform3D(Basis(Vector3.BACK, _rng.randf_range(-0.012, 0.012)), Vector3(0.05 + (k - 1) * 0.335, 1.03, 0.66)), Vector3(0.33, 0.11, 0.54 + _rng.randf_range(-0.02, 0.02)), 0.018)
	for k in 4:
		_block(Transform3D(Basis(), Vector3(0.05 + (k - 1.5) * 0.205, 0.925, 0.61)), Vector3(0.20, 0.095, 0.40 + _rng.randf_range(-0.015, 0.015)), 0.014)
	for k in 2:
		_block(Transform3D(Basis(), Vector3(0.05 + (k - 0.5) * 0.25, 0.835, 0.57)), Vector3(0.245, 0.08, 0.28), 0.014)
	# The window: stones round the glass, standing out from it.
	var tilt := Transform3D(Basis(Vector3.RIGHT, SCREEN_TILT), SCREEN_AT)
	var w := SCREEN.x * 0.5
	var h := SCREEN.y * 0.5
	_block(tilt * Transform3D(Basis(), Vector3(0, 0, -0.175)), Vector3(SCREEN.x + 0.14, SCREEN.y + 0.14, 0.33), 0.01)   # what's behind the glass
	for side: float in [-1.0, 1.0]:
		for k in 3:
			_block(tilt * Transform3D(Basis(Vector3.BACK, _rng.randf_range(-0.02, 0.02)), Vector3(side * (w + 0.055 + _rng.randf_range(0.0, 0.012)), (k - 1) * 0.155, -0.10)),
				Vector3(0.11, 0.15, 0.30 + _rng.randf_range(-0.015, 0.015)), 0.016)
	for k in 5:   # over it: a flat arch, its middle stone the biggest
		var x := (k - 2) * 0.198
		var big := 0.03 if k == 2 else 0.0
		_block(tilt * Transform3D(Basis(Vector3.BACK, -x * 0.16), Vector3(x, h + 0.066 + big * 0.5 - absf(x) * 0.03, -0.10)), Vector3(0.192, 0.125 + big, 0.31 + big), 0.016)
	_block(tilt * Transform3D(Basis(), Vector3(0, -h - 0.04, -0.10)), Vector3(SCREEN.x + 0.20, 0.075, 0.31), 0.014)
	_bend = true


## A piece of a ring: round `mid` (0 = the front), `wide` radians, between two radii and two heights.
func _ring_stone(mid: float, wide: float, r0: float, r1: float, y0: float, y1: float) -> void:
	var chance := _rng.randf()
	var steps := maxi(2, ceili(wide / 0.14))
	var a0 := mid - wide * 0.5 + 0.004 / maxf(r1, 0.1)
	var a1 := mid + wide * 0.5 - 0.004 / maxf(r1, 0.1)
	var c := 0.014   # (its outer edges are cut off)
	var at := func(a: float, r: float, y: float) -> Vector3: return _crooked(Vector3(sin(a) * r, y, cos(a) * r))
	for k in steps:
		var a := lerpf(a0, a1, float(k) / steps)
		var b := lerpf(a0, a1, float(k + 1) / steps)
		_quad(at.call(a, r1, y0), at.call(b, r1, y0), at.call(b, r1, y1 - c), at.call(a, r1, y1 - c), chance)
		_quad(at.call(a, r1, y1 - c), at.call(b, r1, y1 - c), at.call(b, r1 - c, y1), at.call(a, r1 - c, y1), chance)
		_quad(at.call(a, r1 - c, y1), at.call(b, r1 - c, y1), at.call(b, r0, y1), at.call(a, r0, y1), chance)
		_quad(at.call(b, r0, y0), at.call(a, r0, y0), at.call(a, r0, y1), at.call(b, r0, y1), chance)
		_quad(at.call(a, r0, y0), at.call(b, r0, y0), at.call(b, r1, y0), at.call(a, r1, y0), chance)
	_quad(at.call(a0, r0, y0), at.call(a0, r1, y0), at.call(a0, r1, y1 - c), at.call(a0, r0, y1), chance)
	_quad(at.call(a1, r1, y0), at.call(a1, r0, y0), at.call(a1, r0, y1), at.call(a1, r1, y1 - c), chance)


## Four corners, seen from outside: low left, low right, high right, high left.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, chance: float) -> void:
	var n := (b - a).cross(d - a)
	if n.length_squared() < 1e-12:
		n = (c - b).cross(d - b)
	n = n.normalized()
	var u := (b - a).normalized() if a.distance_squared_to(b) > 1e-9 else (c - d).normalized()
	var v := n.cross(u)
	var corners := [a, b, c, d]
	for i: int in [0, 2, 1, 0, 3, 2]:
		_st.set_normal(n)
		_st.set_uv(Vector2((corners[i] as Vector3).dot(u), (corners[i] as Vector3).dot(v)))
		_st.set_color(Color(chance, 0, 0))
		_st.add_vertex(corners[i])


## A cut stone: a box with its edges cut off.
func _block(at: Transform3D, size: Vector3, cut: float) -> void:
	var chance := _rng.randf()
	var h := size * 0.5
	var i := h - Vector3.ONE * cut
	for ax in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = s
			var u := Vector3.ZERO
			u[(ax + 1) % 3] = 1.0
			var v := n.cross(u)
			var mid := n * h[ax]
			var eu := u * i[(ax + 1) % 3]
			var ev := v * i[(ax + 2) % 3]
			_quad_at(at, mid - eu - ev, mid + eu - ev, mid + eu + ev, mid - eu + ev, chance)
	for ax in 3:   # the twelve cut edges
		var b1 := (ax + 1) % 3
		var b2 := (ax + 2) % 3
		for s1: float in [-1.0, 1.0]:
			for s2: float in [-1.0, 1.0]:
				var p := Vector3.ZERO
				p[b1] = s1 * h[b1]
				p[b2] = s2 * i[b2]
				var q := Vector3.ZERO
				q[b1] = s1 * i[b1]
				q[b2] = s2 * h[b2]
				var along := Vector3.ZERO
				along[ax] = i[ax]
				if s1 * s2 > 0.0:
					_quad_at(at, p - along, p + along, q + along, q - along, chance, p + q)
				else:
					_quad_at(at, p + along, p - along, q - along, q + along, chance, p + q)
	for sx: float in [-1.0, 1.0]:   # and the eight corners
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var s := Vector3(sx, sy, sz)
				_quad_at(at, s * Vector3(h.x, i.y, i.z), s * Vector3(i.x, h.y, i.z), s * Vector3(i.x, i.y, h.z), s * Vector3(i.x, i.y, h.z), chance, s)


## (out: which way is outside, where the order of the corners doesn't say)
func _quad_at(at: Transform3D, a: Vector3, b: Vector3, c: Vector3, d: Vector3, chance: float, out := Vector3.ZERO) -> void:
	if out != Vector3.ZERO and (b - a).cross(c - a).dot(out) < 0.0:
		_quad(_crooked(at * b), _crooked(at * a), _crooked(at * d), _crooked(at * c), chance) if c != d \
			else _quad(_crooked(at * b), _crooked(at * a), _crooked(at * c), _crooked(at * c), chance)
		return
	_quad(_crooked(at * a), _crooked(at * b), _crooked(at * c), _crooked(at * d), chance)


# ---------------------------------------------------------------- what drips

func _slimes() -> void:
	var rim: Array = []   # round the battlements' foot
	for k in 241:
		var a := TAU * k / 240.0 - PI
		rim.append([Vector3(sin(a) * 0.715, 2.42, cos(a) * 0.715), Vector3(sin(a), 0, cos(a))])
	_slime(rim, 0.17, 0.30, 0.10)
	_bend = false
	_slime(_edge([Vector3(-0.45, 1.087, 0.42), Vector3(-0.45, 1.087, 0.93), Vector3(0.55, 1.087, 0.93), Vector3(0.55, 1.087, 0.42)], [Vector3.LEFT, Vector3.BACK, Vector3.RIGHT]), 0.20, 0.22, 0.12)
	_slime(_edge([Vector3(-0.44, 1.83, 0.44), Vector3(-0.44, 1.83, 0.615), Vector3(0.56, 1.83, 0.615), Vector3(0.56, 1.83, 0.44)], [Vector3.LEFT, Vector3.BACK, Vector3.RIGHT]), 0.09, 0.10, 0.10)
	_bend = true


## Points along an edge, a centimetre apart, and which way is out; round the corners.
func _edge(corners: Array, outs: Array) -> Array:
	var got: Array = []
	for k in outs.size():
		var a: Vector3 = corners[k]
		var b: Vector3 = corners[k + 1]
		var n := ceili(a.distance_to(b) / 0.01)
		for i in n + (1 if k == outs.size() - 1 else 0):
			var t := float(i) / n
			var d_a := t * a.distance_to(b)
			var d_b := (1.0 - t) * a.distance_to(b)
			var out: Vector3 = outs[k]
			if k > 0 and d_a < 0.04:
				out = (out + (outs[k - 1] as Vector3) * (1.0 - d_a / 0.04)).normalized()
			elif k < outs.size() - 1 and d_b < 0.04:
				out = (out + (outs[k + 1] as Vector3) * (1.0 - d_b / 0.04)).normalized()
			got.append([a.lerp(b, t), out])
	return got


## Slime lying on an edge and hanging over it: `most` = the longest drip, `apart` = about how far between them.
func _slime(edge: Array, most: float, apart: float, inwards: float) -> void:
	var total := 0.0
	for k in edge.size() - 1:
		total += (edge[k][0] as Vector3).distance_to(edge[k + 1][0])
	var drips: Array = []
	var at := _rng.randf() * apart * 0.3
	while at < total:
		drips.append([at, _rng.randf_range(0.25, 1.0) * most, _rng.randf_range(0.012, 0.026)])
		at += _rng.randf_range(0.18, 0.62) * apart
	var noise := FastNoiseLite.new()
	noise.seed = _rng.randi()
	noise.frequency = 9.0
	const DOWN := 14
	const OVER := 5
	var rows: Array = []
	var s := 0.0
	for k in edge.size():
		if k > 0:
			s += (edge[k][0] as Vector3).distance_to(edge[k - 1][0])
		var n := 0.5 + 0.5 * noise.get_noise_1d(s)
		var long := 0.022 + 0.030 * n
		var bulb := 0.0
		for d: Array in drips:
			var x := absf(s - (d[0] as float)) / (d[2] as float)
			var g := exp(-pow(x * 0.8, 3.0)) if x < 3.0 else 0.0
			var skirt := exp(-x * x * 0.10) * 0.10
			long = maxf(long, (d[1] as float) * maxf(g, skirt))
			bulb = maxf(bulb, g)
		var p: Vector3 = edge[k][0]
		var out: Vector3 = edge[k][1]
		var row: Array[Vector3] = []
		var deep := inwards * (0.5 + n)
		for i in OVER:   # lying on top
			var t := float(i) / OVER
			row.append(p - out * deep * (1.0 - t) + Vector3.UP * (0.016 * sin(minf(t * 1.6, 1.0) * PI * 0.5) - 0.004))
		for i in DOWN + 1:   # hanging over
			var t := float(i) / DOWN
			var fat := 0.013 + 0.006 * n + bulb * 0.013 * smoothstep(0.45, 0.88, t)
			var close := sqrt(maxf(1.0 - pow(t, 8.0), 0.0))
			row.append(p + out * (fat * close * minf(0.35 + t * 5.0, 1.0)) + Vector3.UP * (0.012 * (1.0 - minf(t * 6.0, 1.0)) - long * t))
		rows.append(row)
	for k in rows.size() - 1:
		for i in (rows[k] as Array).size() - 1:
			var a: Vector3 = _crooked(rows[k][i + 1])
			var b: Vector3 = _crooked(rows[k + 1][i + 1])
			var c: Vector3 = _crooked(rows[k + 1][i])
			var d: Vector3 = _crooked(rows[k][i])
			var flip: bool = (b - a).cross(d - a).dot((edge[k][1] as Vector3) + Vector3.UP * 0.6) < 0.0
			var order: Array = [a, b, c, a, c, d] if flip else [a, c, b, a, d, c]
			for v: Vector3 in order:
				_st.set_uv(Vector2(v.x + v.z, v.y))
				_st.add_vertex(v)


# ---------------------------------------------------------------- the cube's leap

## What it leaves behind it, out of the tower's top: two bent sheets, wider towards the cube. UV: across, along.
func _trail() -> void:
	var from := Vector3(-0.22, 2.50, 0.10)
	var way := Vector3(0.02, 2.86, 0.14)
	var to := Vector3(0.24, 3.02, 0.12)
	const N := 14
	for sheet in 2:
		for k in N:
			var q: Array[Vector3] = []
			var uv: Array[Vector2] = []
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var t := float(k + c.y) / N
				var p := from.lerp(way, t).lerp(way.lerp(to, t), t)
				var d := (way - from).lerp(to - way, t).normalized()
				var side := d.cross(Vector3.BACK).normalized() if sheet == 0 else Vector3.BACK
				q.append(p + side * (c.x - 0.5) * lerpf(0.10, 0.40, t))
				uv.append(Vector2(c.x, t))
			for j: int in [0, 2, 1, 0, 3, 2]:
				_st.set_normal(Vector3.BACK)
				_st.set_uv(uv[j])
				_st.add_vertex(q[j])


## The angry cube off the cover, squared up: its face on the left, its dark side on the right.
func _cube_faces(cover: String) -> void:
	var im := Image.load_from_file(cover)
	var k := im.get_width() / 1932.0
	var spot := func(p: Vector2) -> Vector2: return (Vector2(800, 400) + p * 0.4) * k
	var face := [Vector2(334, 84), Vector2(853, 206), Vector2(876, 772), Vector2(347, 673)]
	var side := [Vector2(103, 330), Vector2(336, 84), Vector2(350, 672), Vector2(116, 864)]
	const SIZE := 512
	var out := Image.create(SIZE * 2, SIZE, false, Image.FORMAT_RGB8)
	for n in 2:
		var c: Array = [face, side][n]
		# (from the unit square to four corners: the usual perspective map)
		var p0: Vector2 = spot.call(c[0])
		var p1: Vector2 = spot.call(c[1])
		var p2: Vector2 = spot.call(c[2])
		var p3: Vector2 = spot.call(c[3])
		var s := p0 - p1 + p2 - p3
		var d1 := p1 - p2
		var d2 := p3 - p2
		var den := d1.x * d2.y - d2.x * d1.y
		var g := (s.x * d2.y - d2.x * s.y) / den
		var h := (d1.x * s.y - s.x * d1.y) / den
		for y in SIZE:
			for x in SIZE:
				var u := (x + 0.5) / SIZE
				var v := (y + 0.5) / SIZE
				var w := g * u + h * v + 1.0
				var at := (Vector2(p1 - p0 + g * p1) * u + Vector2(p3 - p0 + h * p3) * v + p0) / w
				var xi := floori(at.x - 0.5)
				var yi := floori(at.y - 0.5)
				var f := at - Vector2(0.5, 0.5) - Vector2(xi, yi)
				out.set_pixel(x + n * SIZE, y, im.get_pixel(xi, yi).lerp(im.get_pixel(xi + 1, yi), f.x).lerp(im.get_pixel(xi, yi + 1).lerp(im.get_pixel(xi + 1, yi + 1), f.x), f.y))
	out.save_png(ProjectSettings.globalize_path(FACES))
