extends SceneTree
## Makes the shapes of VERTIGO's city look (docs/vertigo_look.md) and saves them in assets/models/city/: the
## tiny houses on the tiny people's building, and what floats outside the glass walls. Only looks: nothing here
## is solid. Run it again after changing a number:
##   Godot --headless --path . -s tools/city_shapes.gd -- --lab-defaults

const OUT := "res://assets/models/city/"
const SIDES: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]

var _rng := RandomNumberGenerator.new()
var _st: SurfaceTool
var _colour := Color.BLACK


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_tiny_houses(Vector3(16, 12, 16))
	_tiny_roof(Vector3(16, 12, 16))
	_hand()
	_mushroom()
	_planet()
	_upside_down()
	_fish()
	_tram()
	quit()


func _start(chance: int) -> void:
	_rng.seed = chance
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func _save(called: String, smooth := false) -> void:
	if smooth:
		_st.generate_normals()
	_st.index()
	_st.generate_tangents()
	var m := _st.commit()
	ResourceSaver.save(m, OUT + called + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%s: %d corners, %s" % [called, m.surface_get_array_len(0), m.get_aabb().size])


## A four-cornered face, seen from outside: a (low left), b (low right), c (high right), d (high left).
func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv_a: Vector2, uv_c: Vector2, whole: Vector2, colour: Color) -> void:
	var n := (b - a).cross(d - a).normalized()
	var uvs := [uv_a, Vector2(uv_c.x, uv_a.y), uv_c, Vector2(uv_a.x, uv_c.y)]
	var at := [a, b, c, d]
	for i: int in [0, 2, 1, 0, 3, 2]:
		_st.set_smooth_group(-1)
		_st.set_normal(n)
		_st.set_uv(uvs[i])
		_st.set_uv2(whole)
		_st.set_color(colour)
		_st.add_vertex(at[i])


# ---------------------------------------------------------------- the tiny people's building

## A little house stuck on a wall: its front, its two sides, its top and its underside.
func _wall_house(mid: Vector3, u: Vector3, n: Vector3, w: float, h: float, out: float, chance: float, street: bool) -> void:
	var l := mid - u * w * 0.5
	var r := mid + u * w * 0.5
	var up := Vector3.UP * h
	var f := n * out
	var whole := Vector2(w, h)
	var s := 1.0 if street else 0.0
	_face(l + f, r + f, r + f + up, l + f + up, Vector2(-w * 0.5, 0), Vector2(w * 0.5, h), whole, Color(chance, s, 0.0))
	_face(r + f, r, r + up, r + f + up, Vector2(0, 0), Vector2(out, h), whole, Color(chance, s, 0.5))
	_face(l, l + f, l + f + up, l + up, Vector2(0, 0), Vector2(out, h), whole, Color(chance, s, 0.5))
	_face(l + f + up, r + f + up, r + up, l + up, Vector2(0, 0), Vector2(w, out), whole, Color(chance, s, 1.0))
	_face(l, r, r + f, l + f, Vector2(0, 0), Vector2(w, out), whole, Color(chance, s, 0.5))


## All four sides covered, floor by floor. Nothing sticks out more than 14 cm: it's not a ledge.
func _tiny_houses(box: Vector3) -> void:
	_start(40)
	for n in SIDES:
		var u := Vector3.UP.cross(n)
		var y := 0.0
		while y < box.y - 0.7:
			var floor_h := _rng.randf_range(0.95, 1.65)
			if box.y - y - floor_h < 0.75:
				floor_h = box.y - y - 0.02
			var x := -box.x * 0.5
			while x < box.x * 0.5 - 0.3:
				var w := _rng.randf_range(0.95, 2.3)
				if box.x * 0.5 - x - w < 0.9:
					w = box.x * 0.5 - x
				var h := floor_h - (_rng.randf_range(0.0, 0.16) if _rng.randf() < 0.5 else 0.0)
				var gap := 0.10 if _rng.randf() < 0.22 else 0.0
				_wall_house(n * box.x * 0.5 + u * (x + w * 0.5) + Vector3.UP * y, u, n, w - gap, h, _rng.randf_range(0.03, 0.14), _rng.randf(), y == 0.0)
				x += w
			y += floor_h
	_save("tiny_houses")


## The neighborhood on top: houses to your ankle, standing on the blocks tiny_wall.gdshader draws (2.0 x 1.6 m).
func _tiny_roof(box: Vector3) -> void:
	_start(41)
	for bx in range(-4, 4):
		for bz in range(-5, 5):
			var mid := Vector2((bx + 0.5) * 2.0, (bz + 0.5) * 1.6)
			for hx in 3:
				for side: float in [-1.0, 1.0]:
					if _rng.randf() < 0.28:
						continue
					var at := mid + Vector2((hx - 1) * 0.52, side * 0.36)
					if absf(at.x) > box.x * 0.5 - 0.45 or absf(at.y) > box.z * 0.5 - 0.45:
						continue
					_roof_house(Vector3(at.x, box.y, at.y), _rng.randf_range(0.28, 0.40), _rng.randf_range(0.22, 0.30), _rng.randf_range(0.14, 0.24), _rng.randf(), side)
	_save("tiny_roof")


func _roof_house(at: Vector3, w: float, d: float, h: float, chance: float, front: float) -> void:
	var whole := Vector2(w, 0.5)
	for n in SIDES:
		var u := Vector3.UP.cross(n)
		var wide := w if absf(n.z) > 0.5 else d
		var out := d if absf(n.z) > 0.5 else w
		var l := at + n * out * 0.5 - u * wide * 0.5
		var r := at + n * out * 0.5 + u * wide * 0.5
		var kind := 0.0 if n.z * front > 0.5 else 0.5   # (windows on the side to its street)
		_face(l, r, r + Vector3.UP * h, l + Vector3.UP * h, Vector2(-wide * 0.5, 0.06), Vector2(wide * 0.5, 0.06 + h * 1.6), whole, Color(chance, 0.0, kind))
	var eave := 0.03
	var top := at + Vector3.UP * (h + d * 0.45)
	var x := Vector3(w * 0.5 + eave, 0, 0)
	var z := Vector3(0, 0, d * 0.5 + eave)
	var low := at + Vector3.UP * (h - 0.02)
	_face(low - x + z, low + x + z, top + x, top - x, Vector2(0, 0), Vector2(w, d * 0.7), whole, Color(chance, 0, 1))
	_face(low + x - z, low - x - z, top - x, top + x, Vector2(0, 0), Vector2(w, d * 0.7), whole, Color(chance, 0, 1))
	for s: float in [-1.0, 1.0]:
		var a := at + Vector3(s * w * 0.5, h, d * 0.5)
		var b := at + Vector3(s * w * 0.5, h, -d * 0.5)
		var c := at + Vector3(s * w * 0.5, h + d * 0.45, 0)
		for p: Vector3 in ([a, c, b] if s > 0.0 else [b, c, a]):
			_st.set_normal(Vector3(s, 0, 0))
			_st.set_uv(Vector2.ZERO)
			_st.set_uv2(whole)
			_st.set_color(Color(chance, 0, 0.5))
			_st.add_vertex(p)


# ---------------------------------------------------------------- what floats outside

## A round body along a line of points, as thick as `radii` says there. UV = metres round it and along it.
func _tube(points: PackedVector3Array, radii: PackedFloat32Array, colour: Color, around := 14, flat_by := 1.0) -> void:
	var rings: Array[PackedVector3Array] = []
	var along := PackedFloat32Array([0.0])
	var most := 0.0
	for r in radii:
		most = maxf(most, r)
	var side := Vector3.ZERO
	for i in points.size():
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
		side = (side - way * side.dot(way)).normalized()
		var up := side.cross(way)
		var ring := PackedVector3Array()
		for k in around + 1:
			var a := TAU * k / around
			ring.append(points[i] + (side * cos(a) + up * sin(a) * flat_by) * radii[i])
		rings.append(ring)
		if i > 0:
			along.append(along[i - 1] + points[i].distance_to(points[i - 1]) + absf(radii[i] - radii[i - 1]))
	var round_by := maxf(1.0, roundf(TAU * most / 1.6)) * 1.6
	for i in points.size() - 1:
		for k in around:
			var u0 := round_by * k / around
			var u1 := round_by * (k + 1) / around
			var q := [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]]
			var uv := [Vector2(u0, along[i]), Vector2(u1, along[i]), Vector2(u1, along[i + 1]), Vector2(u0, along[i + 1])]
			for j: int in [0, 1, 2, 0, 2, 3]:
				_st.set_smooth_group(0)
				_st.set_normal(Vector3.UP)
				_st.set_uv2(Vector2.ONE)
				_st.set_uv(uv[j])
				_st.set_color(colour)
				_st.add_vertex(q[j])


## Turned on a lathe round the upright through `at`: pairs of (radius, height).
func _lathe(at: Vector3, shape: PackedVector2Array, colour: Color, around := 28) -> void:
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for p in shape:
		points.append(at + Vector3.UP * p.y)
		radii.append(maxf(p.x, 0.001))
	_tube(points, radii, colour, around)


func _round(at: Vector3, r: float, colour: Color, squash := 1.0, around := 20) -> void:
	var shape := PackedVector2Array()
	for i in 13:
		var a := PI * i / 12.0 - PI * 0.5
		shape.append(Vector2(cos(a) * r, sin(a) * r * squash))
	_lathe(at, shape, colour, around)


func _block(at: Vector3, size: Vector3, colour: Color) -> void:   # (its origin: the middle of its bottom)
	for n in SIDES:
		var u := Vector3.UP.cross(n)
		var w := absf(u.dot(size))
		var mid := at + n * absf(n.dot(size)) * 0.5
		_face(mid - u * w * 0.5, mid + u * w * 0.5, mid + u * w * 0.5 + Vector3.UP * size.y, mid - u * w * 0.5 + Vector3.UP * size.y, Vector2(0, 0), Vector2(w, size.y), size_2(w, size.y), colour)
	var t := at + Vector3.UP * size.y
	var x := Vector3(size.x * 0.5, 0, 0)
	var z := Vector3(0, 0, size.z * 0.5)
	var plain := Color(0, colour.g, colour.b, 0)
	_face(t - x + z, t + x + z, t + x - z, t - x - z, Vector2.ZERO, Vector2(size.x, size.z), size_2(size.x, size.z), plain)
	_face(at - x - z, at + x - z, at + x + z, at - x + z, Vector2.ZERO, Vector2(size.x, size.z), size_2(size.x, size.z), plain)


static func size_2(a: float, b: float) -> Vector2:
	return Vector2(a, b)


## What hangs under something torn out of the ground.
func _roots(at: Vector3, wide: float, long: float, count: int) -> void:
	for i in count:
		var a := TAU * i / count + _rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a)) * wide * _rng.randf_range(0.2, 0.9)
		var points := PackedVector3Array()
		var radii := PackedFloat32Array()
		var l := long * _rng.randf_range(0.5, 1.0)
		for k in 7:
			var f := k / 6.0
			points.append(at + out * (1.0 - f * 0.5) + Vector3(sin(f * 5.0 + i) * 0.8, -l * f, cos(f * 4.0 + i) * 0.8) * Vector3(f * 1.5, 1, f * 1.5))
			radii.append(lerpf(0.55, 0.06, f) * wide * 0.12)
		_tube(points, radii, Color(0, 0, 0.8, 0), 6)


## A giant's hand out of the dark, holding up a block of flats.
func _hand() -> void:
	_start(50)
	var skin := Color(0, 0, 0.15, 0)
	_tube(PackedVector3Array([Vector3(2, -46, 5), Vector3(1.5, -30, 3), Vector3(0.5, -17, 0.5), Vector3(0, -10, 0), Vector3(0, -5, 0), Vector3(0, -1.8, 0), Vector3(0, -0.6, 0)]),
		PackedFloat32Array([5.6, 4.8, 3.9, 4.6, 7.2, 7.4, 4.5]), skin, 24, 0.72)
	for i in 5:   # (five and a thumb)
		var a := -1.15 + i * 0.52
		var out := Vector3(sin(a), 0, -cos(a))
		var l := 1.0 - 0.10 * absf(i - 2.0)
		_tube(PackedVector3Array([out * 4.5 + Vector3(0, -4.0, 0), out * 8.2 + Vector3(0, -2.6, 0), out * 10.6 * l + Vector3(0, 0.8, 0), out * 11.0 * l + Vector3(0, 4.4, 0), out * 9.8 * l + Vector3(0, 7.4 * l, 0), out * 9.3 * l + Vector3(0, 8.2 * l, 0)]),
			PackedFloat32Array([1.9, 1.75, 1.7, 1.45, 1.1, 0.2]), skin, 12)
	_tube(PackedVector3Array([Vector3(-4.5, -5, 3), Vector3(-8.0, -3.0, 5.2), Vector3(-9.4, 0.5, 5.6), Vector3(-8.4, 4.0, 4.8), Vector3(-7.9, 4.8, 4.5)]), PackedFloat32Array([2.4, 2.2, 1.9, 1.3, 0.2]), skin, 12)
	_block(Vector3(0, -1.5, 0), Vector3(8.0, 19.8, 6.4), Color(0.6, 0.1, 0.9, 0))
	_block(Vector3(5.2, -1.2, 0.4), Vector3(3.2, 11.0, 4.8), Color(0.5, 0.5, 0.4, 0))
	_block(Vector3(1.5, 18.3, 0), Vector3(3.2, 4.4, 3.2), Color(0.7, 0.3, 0.6, 0))
	_tube(PackedVector3Array([Vector3(-2, 18, 0), Vector3(-2, 25, 0)]), PackedFloat32Array([0.15, 0.06]), Color(0, 0.3, 0, 0), 6)
	_round(Vector3(-2, 25.2, 0), 0.35, Color(0, 0.3, 0, 1), 1.0, 8)
	_save("hand_of_flats", true)


## A tower that's a mushroom, balconies under its cap.
func _mushroom() -> void:
	_start(51)
	_lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.1, -5), Vector2(3.4, -3.6), Vector2(5.0, 0), Vector2(4.2, 4), Vector2(3.4, 10), Vector2(3.1, 17), Vector2(3.3, 23), Vector2(4.0, 27)]), Color(0.55, 0.0, 0.0, 0), 24)
	_lathe(Vector3(0, 25.5, 0), PackedVector2Array([Vector2(3.4, 1.2), Vector2(9.5, -0.8), Vector2(12.8, -1.9), Vector2(13.4, -0.6), Vector2(12.6, 2.4), Vector2(10.0, 5.6), Vector2(6.0, 8.0), Vector2(2.4, 9.2), Vector2(0.01, 9.5)]), Color(0.35, 0.45, 1.0, 0), 36)
	for i in 9:
		var a := TAU * i / 9.0
		_round(Vector3(cos(a) * 9.4, 24.0, sin(a) * 9.4), 0.55, Color(0, 0.3, 0, 1), 1.0, 8)
	for y: float in [6.0, 12.5, 19.0]:
		_lathe(Vector3(0, y, 0), PackedVector2Array([Vector2(3.0, -0.3), Vector2(5.2, -0.1), Vector2(5.3, 0.25), Vector2(3.0, 0.3)]), Color(0, 0, 0.7, 0), 24)
	_roots(Vector3(0, -3.5, 0), 4.0, 16.0, 9)
	_save("mushroom_tower", true)


## A ball with houses standing out of it every way, and a street lamp for a moon.
func _planet() -> void:
	_start(52)
	_round(Vector3.ZERO, 9.0, Color(0.12, 0.6, 0.2, 0), 1.0, 32)
	var count := 42
	for i in count:
		var y := 1.0 - 2.0 * (i + 0.5) / count
		var a := i * 2.399963
		var out := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var tall := _rng.randf_range(2.2, 6.5)
		var w := _rng.randf_range(1.1, 1.9)
		var light := _rng.randf()
		_tube(PackedVector3Array([out * 8.0, out * 8.8, out * (8.8 + tall), out * (8.8 + tall), out * (9.6 + tall + w)]), PackedFloat32Array([w, w, w, w * 1.25, 0.02]), Color(0.38, light, _rng.randf(), 0), 8)
	_save("ball_of_houses", true)


## A street of tall houses, upside down, hanging from nothing.
func _upside_down() -> void:
	_start(53)
	_lathe(Vector3(0, 0, 0), PackedVector2Array([Vector2(0.01, 5.5), Vector2(6.0, 4.6), Vector2(11.5, 2.4), Vector2(13.0, 0.2), Vector2(12.4, -0.5), Vector2(0.01, -0.5)]), Color(0, 0, 0.9, 0), 18)
	var x := -9.0
	while x < 8.5:
		var w := _rng.randf_range(3.2, 5.0)
		var tall := _rng.randf_range(9.0, 24.0)
		var at := Vector3(x + w * 0.5, -0.5 - tall, _rng.randf_range(-2.0, 2.0))
		_block(at, Vector3(w - 0.2, tall, 5.5), Color(_rng.randf_range(0.4, 0.8), _rng.randf(), _rng.randf(), 0))
		var tip := at - Vector3(0, 3.2, 0)   # (its roof, pointing down)
		var h := Vector3(w * 0.5 + 0.2, 0, 0)
		var z := Vector3(0, 0, 3.1)
		var roof := Color(0, 0, 1, 0)
		_face(tip - h, tip + h, at + h + z, at - h + z, Vector2.ZERO, Vector2(w, 4), Vector2(w, 4), roof)
		_face(tip + h, tip - h, at - h - z, at + h - z, Vector2.ZERO, Vector2(w, 4), Vector2(w, 4), roof)
		x += w
	_save("upside_down_street", true)


## The airship: a fat fish somebody tied a cabin to.
func _fish() -> void:
	_start(54)
	var skin := Color(0, 0.3, 0.1, 0)
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for p: Vector2 in [Vector2(-15.0, 0.05), Vector2(-14.6, 1.9), Vector2(-13.0, 3.7), Vector2(-9.5, 5.6), Vector2(-5.0, 6.5), Vector2(0.0, 6.2), Vector2(5.0, 4.8), Vector2(9.5, 2.9), Vector2(13.0, 1.5), Vector2(15.0, 1.1)]:
		points.append(Vector3(0, 0, p.x))
		radii.append(p.y)
	_tube(points, radii, skin, 28, 0.88)
	for s: float in [-1.0, 1.0]:
		_tube(PackedVector3Array([Vector3(0, 0, 14.0), Vector3(0, 2.6 * s, 17.5), Vector3(0, 6.2 * s, 21.0), Vector3(0, 8.0 * s, 22.0)]), PackedFloat32Array([1.0, 1.7, 1.5, 0.1]), Color(0, 0, 0.8, 0), 10, 0.25)
		_tube(PackedVector3Array([Vector3(4.2 * s, -3.6, -4.5), Vector3(7.5 * s, -6.0, -2.5), Vector3(10.5 * s, -7.6, 0.5), Vector3(11.6 * s, -7.9, 2.2)]), PackedFloat32Array([1.7, 2.1, 1.5, 0.1]), Color(0, 0, 0.8, 0), 10, 0.25)
		_round(Vector3(4.3 * s, 2.2, -11.2), 1.35, Color(0, 0.6, 0.0, 1), 1.0, 14)   # (its eyes glow)
		_round(Vector3(4.95 * s, 2.35, -11.85), 0.75, Color(0, 0, 0.0, 0), 1.0, 10)
		_tube(PackedVector3Array([Vector3(6.0 * s, 1.0, -4.0), Vector3(3.2 * s, -7.0, -4.0)]), PackedFloat32Array([0.10, 0.10]), Color(0, 0, 0.5, 0), 5)
		_tube(PackedVector3Array([Vector3(5.6 * s, 1.0, 3.0), Vector3(3.2 * s, -7.0, 2.0)]), PackedFloat32Array([0.10, 0.10]), Color(0, 0, 0.5, 0), 5)
	_block(Vector3(0, -9.6, -1.0), Vector3(5.0, 2.8, 10.5), Color(0.95, 0.0, 0.9, 0))
	_tube(PackedVector3Array([Vector3(0, 4.6, -12.5), Vector3(0, 8.0, -15.0), Vector3(0, 8.2, -18.5), Vector3(0, 6.4, -20.5)]), PackedFloat32Array([0.30, 0.22, 0.16, 0.10]), skin, 6)
	_round(Vector3(0, 5.9, -20.7), 0.7, Color(0, 0.3, 0, 1), 1.0, 12)   # (and its lamp)
	_save("fish_ship", true)


## One car of the tram: a pill with windows along it, a light at each end.
func _tram() -> void:
	_start(55)
	var points := PackedVector3Array()
	var radii := PackedFloat32Array()
	for p: Vector2 in [Vector2(-5.6, 0.05), Vector2(-5.4, 0.9), Vector2(-4.8, 1.4), Vector2(-4.0, 1.6), Vector2(4.0, 1.6), Vector2(4.8, 1.4), Vector2(5.4, 0.9), Vector2(5.6, 0.05)]:
		points.append(Vector3(0, 0, p.x))
		radii.append(p.y)
	_tube(points, radii, Color(0.92, 0.1, 0.9, 0), 16)
	_block(Vector3(0, -2.0, 0), Vector3(0.9, 0.5, 9.0), Color(0, 0, 0.2, 0))
	for z: float in [-5.5, 5.5]:
		_round(Vector3(0, -0.4, z), 0.30, Color(0, 0.1, 0, 1), 1.0, 10)
	_save("tram_car", true)
