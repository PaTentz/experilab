extends SceneTree
## Makes the shapes of VERTIGO's city look (docs/design/vertigo_look.md) and saves them in assets/models/city/: the
## tiny houses on the tiny people's building, what floats outside the glass walls, who sits in the
## lava baths, and the mouths the street breathes with. Only looks: nothing here is solid. Run it again after changing a number:
##   Godot --headless --path . -s tools/city_shapes.gd -- --lab-defaults

const OUT := "res://assets/models/city/"
const SIDES: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]

var _rng := RandomNumberGenerator.new()
var _st: SurfaceTool
var _colour := Color.BLACK


var _which := 1.0   # (which of the lost things this is: riding_up.gdshader moves each on its own)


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
	_bathers()
	_duck()
	_lanterns()
	_giant_bather()
	_street_mouth()
	_lost_things()
	_sleeper()
	_balloon()
	_last_hairs()
	_archaeologist()
	_inspector()
	_shed()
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
		_st.set_uv2(whole if _which == 1.0 else Vector2(_which, 1.0))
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
			_st.set_uv2(whole if _which == 1.0 else Vector2(_which, 1.0))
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
				_st.set_uv2(Vector2(_which, 1.0))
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


# ---------------------------------------------------------------- the lava baths (their colour = the colour it is, alpha 1 = it glows)

const BONE := Color(0.62, 0.54, 0.38, 0)
const TOWEL := Color(0.60, 0.56, 0.50, 0)
const DARK := Color(0.01, 0.01, 0.012, 0)


## A part of somebody, put where they sit: `xf` = them.
func _limb(xf: Transform3D, points: Array, radii: Array, colour: Color, around := 7) -> void:
	var there := PackedVector3Array()
	for p: Vector3 in points:
		there.append(xf * p)
	_tube(there, PackedFloat32Array(radii), colour, around)


func _ball(xf: Transform3D, at: Vector3, r: float, colour: Color, around := 10) -> void:
	_round(xf * at, r * xf.basis.get_scale().x, colour, 1.0, around)


## A folded towel on a head.
func _towel(xf: Transform3D, at: Vector3, wide: float) -> void:
	for i in 2:
		_limb(xf, [at + Vector3(-wide, 0.035 + i * 0.06, 0), at + Vector3(-wide * 0.97, 0.035 + i * 0.06, 0), at + Vector3(wide * 0.97, 0.035 + i * 0.06, 0), at + Vector3(wide, 0.035 + i * 0.06, 0)], [0.01, 0.045, 0.045, 0.01], TOWEL if i == 0 else Color(0.05, 0.40, 0.38, 0), 8)


## A glass with an umbrella in it.
func _cocktail(xf: Transform3D, at: Vector3) -> void:
	_limb(xf, [at, at + Vector3(0, 0.10, 0), at + Vector3(0, 0.22, 0)], [0.012, 0.015, 0.10], Color(0.05, 0.75, 0.45, 1), 9)
	_limb(xf, [at + Vector3(0.02, 0.15, 0), at + Vector3(0.09, 0.36, 0)], [0.006, 0.006], BONE, 4)
	_limb(xf, [at + Vector3(0.07, 0.31, 0), at + Vector3(0.095, 0.38, 0)], [0.11, 0.004], Color(0.85, 0.12, 0.40, 0), 9)


## Here longer than they meant to: bones, leaning back with both arms on the edge behind them (their back: +Z).
func _bony(xf: Transform3D, drink: bool) -> void:
	_limb(xf, [Vector3(0, -0.3, -0.10), Vector3(0, 0.15, 0.02), Vector3(0, 0.52, 0.10), Vector3(0, 0.66, 0.08)], [0.04, 0.04, 0.04, 0.03], BONE)
	for i in 4:   # ribs
		var y := 0.08 + i * 0.11
		var w := 0.15 + 0.03 * sin(i * 1.0)
		for s: float in [-1.0, 1.0]:
			_limb(xf, [Vector3(0, y + 0.05, 0.06), Vector3(w * s, y + 0.03, 0.03), Vector3(w * 0.95 * s, y - 0.02, -0.09), Vector3(0.03 * s, y - 0.03, -0.14)], [0.018, 0.02, 0.018, 0.014], BONE, 5)
	for s: float in [-1.0, 1.0]:
		_limb(xf, [Vector3(0, 0.53, 0.07), Vector3(0.21 * s, 0.53, 0.08), Vector3(0.45 * s, 0.50, 0.16), Vector3(0.70 * s, 0.55 if not drink or s < 0.0 else 0.78, 0.02)], [0.025, 0.04, 0.028, 0.03], BONE, 6)
	_ball(xf, Vector3(0, 0.80, 0.07), 0.135, BONE, 12)
	_limb(xf, [Vector3(0, 0.74, 0.0), Vector3(0, 0.68, -0.05)], [0.085, 0.06], BONE, 8)   # jaw
	for s: float in [-1.0, 1.0]:
		_ball(xf, Vector3(0.05 * s, 0.80, -0.045), 0.036, DARK, 7)
	_towel(xf, Vector3(0, 0.91, 0.07), 0.13)
	if drink:
		_cocktail(xf, Vector3(0.71, 0.76, 0.0))


## A local, all head: skin like a toad, three eyes shut with pleasure, two arms on the edge.
func _toad(xf: Transform3D, skin: Color) -> void:
	_limb(xf, [Vector3(0, -0.4, 0.05), Vector3(0, -0.05, 0.05), Vector3(0, 0.30, 0.05), Vector3(0, 0.62, 0.06), Vector3(0, 0.80, 0.07), Vector3(0, 0.86, 0.07)], [0.40, 0.46, 0.44, 0.36, 0.20, 0.01], skin, 14)
	for i in 3:
		_ball(xf, Vector3(-0.17 + 0.17 * i, 0.58, -0.24), 0.085, skin.lightened(0.25), 9)
		_limb(xf, [Vector3(-0.24 + 0.17 * i, 0.565, -0.315), Vector3(-0.17 + 0.17 * i, 0.55, -0.335), Vector3(-0.10 + 0.17 * i, 0.565, -0.315)], [0.008, 0.012, 0.008], DARK, 5)
	_limb(xf, [Vector3(-0.22, 0.36, -0.33), Vector3(0, 0.30, -0.40), Vector3(0.22, 0.36, -0.33)], [0.012, 0.02, 0.012], DARK, 5)
	for s: float in [-1.0, 1.0]:
		_limb(xf, [Vector3(0.36 * s, 0.22, 0.05), Vector3(0.68 * s, 0.30, 0.12), Vector3(0.90 * s, 0.42, 0.16), Vector3(0.98 * s, 0.40, 0.10)], [0.11, 0.09, 0.08, 0.02], skin, 8)
	_towel(xf, Vector3(0, 0.83, 0.07), 0.20)


## Two eyes on stalks and a snorkel: the rest is under.
func _diver(xf: Transform3D) -> void:
	var skin := Color(0.08, 0.30, 0.36, 0)
	_ball(xf, Vector3(0, -0.05, 0), 0.26, skin, 12)
	for s: float in [-1.0, 1.0]:
		_limb(xf, [Vector3(0.08 * s, 0.1, 0), Vector3(0.14 * s, 0.34, 0), Vector3(0.13 * s, 0.48, -0.02)], [0.05, 0.035, 0.04], skin, 7)
		_ball(xf, Vector3(0.13 * s, 0.53, -0.02), 0.10, Color(0.75, 0.68, 0.45, 0), 10)
		_ball(xf, Vector3(0.13 * s, 0.53, -0.095), 0.045, DARK, 8)
	_limb(xf, [Vector3(0.2, 0.0, -0.05), Vector3(0.30, 0.25, 0.05), Vector3(0.30, 0.66, 0.05)], [0.03, 0.03, 0.03], Color(0.9, 0.40, 0.03, 0), 7)


## Everybody in the baths, sitting where nobody jumps: against the walls, the blocks and the posts.
func _bathers() -> void:
	_start(56)
	var toads := [Color(0.10, 0.28, 0.08, 0), Color(0.30, 0.10, 0.30, 0), Color(0.34, 0.20, 0.06, 0)]
	var i := 0
	# x, z, which way their back is (degrees: 0 = south, 90 = east, 180 = north, 270 = west), what they are
	for b: Array in [[47.0, 87.5, 0, "bony"], [49.0, 87.5, 0, "bony"], [54.5, 87.45, 0, "toad"], [69.5, 87.5, 0, "bony"], [79.5, 87.45, 0, "toad"],
			[89.5, 34.5, 90, "bony"], [89.45, 47.0, 90, "toad"], [89.45, 49.6, 90, "toad"], [89.5, 52.5, 90, "bony"], [89.5, 68.5, 90, "bony"], [89.5, 79.0, 90, "bony"],
			[41.0, 27.5, 0, "bony"], [43.6, 30.0, 270, "toad"], [59.9, 41.5, 90, "bony"], [39.0, 82.5, 0, "toad"], [28.0, 82.5, 0, "bony"], [62.0, 70.0, 0, "diver"], [42.0, 57.0, 0, "diver"],
			[86.5, 56.0, 0, "diver"], [52.0, 64.0, 90, "diver"], [27.0, 63.5, 200, "diver"], [74.0, 41.0, 140, "diver"], [30.5, 41.5, 60, "diver"]]:
		var size := 1.35 if b[3] == "bony" else 1.2
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(b[2])).scaled(Vector3.ONE * size), Vector3(b[0], 0.0, b[1]))
		match b[3]:
			"bony":
				_bony(xf, i % 2 == 0)
			"toad":
				_toad(xf, toads[i % 3])
			"diver":
				_diver(xf)
		i += 1
	_save("bathers", true)


## The duck, nose to -Z, one metre long.
func _duck() -> void:
	_start(57)
	var yellow := Color(0.85, 0.50, 0.02, 0)
	var me := Transform3D()
	_limb(me, [Vector3(0, 0.12, -0.46), Vector3(0, 0.10, -0.38), Vector3(0, 0.12, -0.10), Vector3(0, 0.16, 0.20), Vector3(0, 0.27, 0.42), Vector3(0, 0.38, 0.54)], [0.02, 0.18, 0.30, 0.27, 0.13, 0.01], yellow, 16)
	_round(Vector3(0, 0.56, -0.22), 0.22, yellow, 1.0, 16)
	_limb(me, [Vector3(0, 0.53, -0.38), Vector3(0, 0.52, -0.50), Vector3(0, 0.53, -0.56)], [0.10, 0.08, 0.01], Color(0.95, 0.25, 0.02, 0), 10)
	for s: float in [-1.0, 1.0]:
		_round(Vector3(0.12 * s, 0.63, -0.385), 0.035, DARK, 1.0, 8)
		_limb(me, [Vector3(0.25 * s, 0.20, -0.14), Vector3(0.31 * s, 0.22, 0.06), Vector3(0.27 * s, 0.32, 0.28)], [0.03, 0.10, 0.01], yellow.darkened(0.12), 8)
	_save("duck", true)


## Paper lanterns under the decks' edges. Each deck: its middle (x, z), how far out its edges are, how high its underside.
func _lanterns() -> void:
	_start(58)
	var lights := [Color(1.0, 0.45, 0.06, 1), Color(1.0, 0.16, 0.44, 1), Color(1.0, 0.55, 0.12, 1), Color(0.05, 0.85, 0.50, 1)]
	for d: Array in [[30, 30, 8.6], [30, 52, 14.6], [30, 74, 5.6], [52, 30, 14.6], [52, 52, 17.6], [52, 74, 8.6], [74, 30, 11.6], [74, 52, 14.6], [74, 74, 5.6]]:
		for s in 4:
			for k in 4:
				var a := -5.1 + k * 3.4
				var at := Vector3(a, 0, 6.8).rotated(Vector3.UP, s * PI * 0.5) + Vector3(d[0], d[2], d[1])
				var low := 0.28 + 0.10 * (k % 2)
				_tube(PackedVector3Array([at, at - Vector3(0, low, 0)]), PackedFloat32Array([0.012, 0.012]), DARK, 4)
				var r := 0.20
				_tube(PackedVector3Array([at - Vector3(0, low, 0), at - Vector3(0, low + 0.05, 0), at - Vector3(0, low + 0.22, 0), at - Vector3(0, low + 0.39, 0), at - Vector3(0, low + 0.44, 0)]),
					PackedFloat32Array([0.02, r * 0.6, r, r * 0.6, 0.02]), lights[_rng.randi() % 4], 9)
	_save("bath_lanterns", true)


## Outside: somebody the size of a hill, in a tub that floats, with their own duck.
func _giant_bather() -> void:
	_start(59)
	var tin := Color(0.10, 0.22, 0.22, 0)
	var skin := Color(0.34, 0.14, 0.28, 0)
	var far := Transform3D()
	_lathe(Vector3.ZERO, PackedVector2Array([Vector2(0.1, -9), Vector2(9.0, -8.4), Vector2(14.5, -4.0), Vector2(16.5, 2.0), Vector2(17.6, 5.2), Vector2(18.8, 5.8), Vector2(18.8, 6.8), Vector2(17.0, 6.6), Vector2(16.2, 4.4)]), tin, 40)
	_lathe(Vector3.ZERO, PackedVector2Array([Vector2(16.4, 4.6), Vector2(8.0, 4.9), Vector2(0.01, 5.0)]), Color(1.0, 0.33, 0.04, 1), 32)   # (their bath's the same)
	for i in 4:   # its feet
		var a := TAU * (i + 0.5) / 4.0
		var out := Vector3(cos(a), 0, sin(a))
		_limb(far, [out * 10.0 + Vector3(0, -7.0, 0), out * 13.5 + Vector3(0, -10.0, 0), out * 12.5 + Vector3(0, -13.0, 0), out * 15.0 + Vector3(0, -14.5, 0)], [2.2, 1.6, 1.1, 1.7], Color(0.45, 0.26, 0.05, 0), 10)
	for a: float in [2.5, 2.9, 4.0, 5.6]:   # it spills
		var out := Vector3(cos(a), 0, sin(a)) * 18.9
		_limb(far, [out + Vector3(0, 6.6, 0), out + Vector3(0, 2.0, 0), out + Vector3(0, -6.0 - a * 2.0, 0)], [0.8, 0.45, 0.05], Color(1.0, 0.33, 0.04, 1), 7)
	# them, looking west into the city (-X)
	_limb(far, [Vector3(5, 0, 0), Vector3(5, 8, 0), Vector3(4.5, 15, 0), Vector3(3.5, 19, 0), Vector3(2.5, 23, 0), Vector3(2.2, 29, 0), Vector3(2.6, 33, 0), Vector3(2.8, 34.6, 0)], [11.5, 11.0, 8.5, 6.2, 7.8, 8.2, 5.0, 0.1], skin, 26)
	for i in 3:
		var z := -4.2 + i * 4.2
		_round(Vector3(-5.0 + absf(z) * 0.22, 27.5 + (1.4 if i == 1 else 0.0), z), 1.9, Color(0.80, 0.70, 0.42, 0), 1.0, 16)
		_round(Vector3(-6.4 + absf(z) * 0.24, 27.2 + (1.4 if i == 1 else 0.0), z), 0.85, DARK, 1.0, 12)
	_limb(far, [Vector3(-3.9, 22.0, -4.2), Vector3(-5.6, 21.0, 0), Vector3(-3.9, 22.0, 4.2)], [0.25, 0.5, 0.25], DARK, 7)
	for s: float in [-1.0, 1.0]:
		_limb(far, [Vector3(4, 15, 7.5 * s), Vector3(1, 12, 13.0 * s), Vector3(-4, 8.6, 15.8 * s), Vector3(-8.5, 7.6, 15.6 * s), Vector3(-10.5, 5.0, 15.5 * s)], [3.0, 2.6, 2.1, 2.2, 0.3], skin, 14)
	for i in 2:   # the towel
		_limb(far, [Vector3(2.7, 34.2 + i * 1.9, -5.6), Vector3(2.7, 34.2 + i * 1.9, -5.3), Vector3(2.7, 34.2 + i * 1.9, 5.3), Vector3(2.7, 34.2 + i * 1.9, 5.6)], [0.4, 1.5, 1.5, 0.4], TOWEL if i == 0 else Color(0.05, 0.40, 0.38, 0), 12)
	for i in 26:   # foam
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(10.0, 15.5)
		_round(Vector3(cos(a) * r, 5.4 + _rng.randf() * 1.0, sin(a) * r), _rng.randf_range(0.8, 2.0), Color(0.55, 0.42, 0.46, 0), 1.0, 10)
	_save("giant_bather", true)


# ---------------------------------------------------------------- the street breathes

## A mouth in the street round an air column (1.8 m wide): lips, teeth that lie outwards. Nearly flat.
func _street_mouth() -> void:
	_start(60)
	var lip := Color(0.36, 0.13, 0.16, 0)
	var ring := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 41:
		var a := TAU * i / 40.0
		var r := 2.35 + 0.16 * sin(a * 2.0 + 0.6)
		ring.append(Vector3(cos(a) * r * 1.10, 0.0, sin(a) * r * 0.96))
		radii.append(0.30 + 0.09 * sin(a * 3.0))
	_tube(ring, radii, lip, 10, 1.0)
	for i in 40:   # the lips' folds
		if i % 2 == 0:
			var a := TAU * i / 40.0
			_tube(PackedVector3Array([Vector3(cos(a) * 2.2, 0.22, sin(a) * 1.95), Vector3(cos(a) * 2.75, 0.24, sin(a) * 2.4), Vector3(cos(a) * 3.1, 0.02, sin(a) * 2.7)]), PackedFloat32Array([0.02, 0.07, 0.02]), lip.darkened(0.3), 5)
	for i in 22:
		var a := TAU * (i + 0.5) / 22.0
		var at := Vector3(cos(a) * 2.10, 0.02, sin(a) * 1.85)
		var big := _rng.randf_range(0.14, 0.22)
		_tube(PackedVector3Array([at, at * 0.97 + Vector3(0, big, 0), at * 0.93 + Vector3(0, big * 1.5, 0)]), PackedFloat32Array([big * 0.9, big * 0.8, 0.02]), BONE.darkened(_rng.randf() * 0.35), 6)
	_lathe(Vector3(0, 0.02, 0), PackedVector2Array([Vector2(2.1, 0.0), Vector2(0.01, 0.0)]), DARK, 24)
	_save("street_mouth", true)


## What rides up in the columns: each thing round its own middle, its number in UV2.x.
func _lost_things() -> void:
	_start(61)
	var me := Transform3D()
	var things := 14
	for i in things:
		_which = (i + 0.5) / things
		var warm := Color.from_hsv(_rng.randf_range(0.05, 0.55), 0.6, 0.55, 0)
		match i % 7:
			0:   # a sock
				_limb(me, [Vector3(0, 0.24, 0), Vector3(0, 0.22, 0), Vector3(0, 0, 0), Vector3(0.10, -0.10, 0), Vector3(0.24, -0.11, 0), Vector3(0.29, -0.11, 0)], [0.01, 0.075, 0.07, 0.08, 0.065, 0.01], warm, 8)
			1:   # a hat
				_lathe(Vector3(0, -0.1, 0), PackedVector2Array([Vector2(0.01, 0), Vector2(0.28, 0), Vector2(0.28, 0.025), Vector2(0.16, 0.03), Vector2(0.15, 0.27), Vector2(0.01, 0.28)]), Color(0.05, 0.05, 0.07, 0), 14)
				_lathe(Vector3(0, -0.06, 0), PackedVector2Array([Vector2(0.165, 0), Vector2(0.165, 0.06)]), Color(0.45, 0.22, 0.04, 0), 14)
			2:   # a letter
				_block(Vector3(0, -0.12, 0), Vector3(0.36, 0.24, 0.015), Color(0.55, 0.48, 0.33, 0))
				_block(Vector3(0, -0.02, 0), Vector3(0.06, 0.06, 0.03), Color(0.35, 0.10, 0.03, 0))
			3:   # a fish
				_limb(me, [Vector3(-0.28, 0, 0), Vector3(-0.2, 0, 0), Vector3(0, 0, 0), Vector3(0.18, 0, 0), Vector3(0.22, 0, 0), Vector3(0.34, 0, 0)], [0.01, 0.07, 0.11, 0.03, 0.03, 0.11], Color(0.10, 0.36, 0.36, 0), 8)
				_round(Vector3(-0.18, 0.04, 0.075), 0.03, BONE, 1.0, 6)
			4:   # somebody's teeth
				for k in 7:
					var a := PI * (k + 0.5) / 7.0
					_block(Vector3(cos(a) * 0.16, 0.02, sin(a) * 0.16), Vector3(0.05, 0.08, 0.05), BONE)
					_block(Vector3(cos(a) * 0.16, -0.10, sin(a) * 0.16), Vector3(0.05, 0.08, 0.05), BONE)
				_limb(me, [Vector3(-0.17, 0.12, 0), Vector3(-0.10, 0.12, 0.14), Vector3(0.10, 0.12, 0.14), Vector3(0.17, 0.12, 0)], [0.04, 0.05, 0.05, 0.04], Color(0.45, 0.14, 0.18, 0), 6)
			5:   # an umbrella
				_lathe(Vector3(0, 0, 0), PackedVector2Array([Vector2(0.34, 0), Vector2(0.26, 0.12), Vector2(0.12, 0.19), Vector2(0.01, 0.22)]), warm, 9)
				_limb(me, [Vector3(0, 0.2, 0), Vector3(0, -0.28, 0), Vector3(0.04, -0.33, 0), Vector3(0.08, -0.28, 0)], [0.012, 0.012, 0.012, 0.012], DARK, 5)
			6:   # a duck, all the way from the baths
				_round(Vector3(0, 0, 0), 0.14, Color(0.85, 0.50, 0.02, 0), 0.8, 12)
				_round(Vector3(0, 0.16, -0.08), 0.09, Color(0.85, 0.50, 0.02, 0), 1.0, 10)
				_limb(me, [Vector3(0, 0.15, -0.15), Vector3(0, 0.14, -0.23)], [0.04, 0.01], Color(0.95, 0.25, 0.02, 0), 6)
	_which = 1.0
	_save("lost_things", true)


## Outside, north: whose breath it is. A head as big as a hill, asleep on a pillow, blowing (it looks south: +Z).
func _sleeper() -> void:
	_start(62)
	var far := Transform3D()
	var skin := Color(0.16, 0.30, 0.30, 0)
	var dark := skin.darkened(0.55)
	_limb(far, [Vector3(0, -21, 0), Vector3(0, -20, 0), Vector3(0, -12, 1), Vector3(0, 0, 0), Vector3(0, 12, -1), Vector3(0, 20, -2), Vector3(0, 23, -2)], [1.0, 12.0, 20.0, 22.0, 19.0, 10.0, 0.1], skin, 34)
	for s: float in [-1.0, 1.0]:
		_limb(far, [Vector3(16.5 * s, -8, 8), Vector3(13.0 * s, -8.5, 13)], [6.0, 6.5], skin, 16)   # cheeks, full
		_limb(far, [Vector3(3.2 * s, 4.0, 20.6), Vector3(7.0 * s, 2.2, 20.4), Vector3(11.0 * s, 2.4, 18.4), Vector3(14.5 * s, 4.4, 15.2)], [0.5, 0.9, 0.9, 0.4], dark, 8)   # eyes shut
		for k in 4:
			var at := Vector3((5.0 + k * 2.6) * s, 2.8 + 0.15 * k * k, 20.8 - k * k * 0.45)
			_limb(far, [at, at + Vector3(0.6 * s, -2.0, 0.9)], [0.28, 0.05], dark, 5)
		_limb(far, [Vector3(4.0 * s, 10.5, 18.5), Vector3(9.0 * s, 12.0, 16.6), Vector3(14.0 * s, 10.5, 13.8)], [0.8, 1.3, 0.4], Color(0.30, 0.16, 0.05, 0), 8)
		_limb(far, [Vector3(21.0 * s, 4, -2), Vector3(24.5 * s, 6, -3), Vector3(25.0 * s, -2, -3), Vector3(21.0 * s, -5, -2)], [2.0, 2.6, 2.2, 1.0], skin, 10)
	_limb(far, [Vector3(0, 6, 20.5), Vector3(0, 1, 24.0), Vector3(0, -2.5, 25.0), Vector3(0, -4.5, 22.5)], [1.2, 2.6, 3.4, 1.4], skin.lightened(0.06), 14)
	var lips := PackedVector3Array()
	var fat := PackedFloat32Array()
	for i in 25:
		var a := TAU * i / 24.0
		lips.append(Vector3(cos(a) * 3.2, -10.5 + sin(a) * 2.8, 22.4 + 0.4 * sin(a)))
		fat.append(1.25)
	_tube(lips, fat, Color(0.40, 0.16, 0.20, 0), 10)
	_round(Vector3(0, -10.5, 20.6), 3.4, DARK, 0.9, 16)
	_limb(far, [Vector3(3.4, -12.2, 23.4), Vector3(4.0, -16.0, 23.0), Vector3(4.2, -18.5, 22.5), Vector3(4.2, -20.5, 22.2), Vector3(4.2, -22.2, 22.0), Vector3(4.2, -23.0, 22.0)], [0.5, 0.35, 0.4, 1.0, 1.0, 0.05], Color(0.10, 0.55, 0.50, 1), 7)   # drool
	# the nightcap, its end hanging down with a lamp in it
	var cap := Color(0.30, 0.10, 0.20, 0)
	_limb(far, [Vector3(0, 15.0, -1.5), Vector3(0, 19.0, -2), Vector3(3, 29, -3), Vector3(11, 37, -3), Vector3(21, 36, -1), Vector3(28, 27, 2), Vector3(30, 17, 4)], [18.2, 16.5, 11.0, 7.0, 4.2, 2.4, 1.2], cap, 24)
	_limb(far, [Vector3(0, 12.6, -1.2), Vector3(0, 13.6, -1.4), Vector3(0, 16.0, -1.6), Vector3(0, 17.0, -1.8)], [18.4, 20.6, 20.2, 17.0], Color(0.50, 0.44, 0.32, 0), 34)
	_round(Vector3(30, 15.2, 4), 2.8, Color(1.0, 0.45, 0.06, 1), 1.0, 14)
	# the pillow
	_limb(far, [Vector3(-36, -23, -2), Vector3(-34, -23, -2), Vector3(-18, -25, -2), Vector3(0, -27, -2), Vector3(18, -25, -2), Vector3(34, -23, -2), Vector3(36, -23, -2)], [1.0, 8.0, 11.0, 11.5, 11.0, 8.0, 1.0], Color(0.40, 0.35, 0.27, 0), 20)
	_save("sleeper", true)


## Outside, west: somebody who's been blown up, and the people who hired them. It looks east (+X).
func _balloon() -> void:
	_start(63)
	var far := Transform3D()
	var skin := Color(0.50, 0.26, 0.14, 0)
	var vest := Color(0.05, 0.28, 0.26, 0)
	_round(Vector3.ZERO, 12.0, skin, 0.95, 30)
	_limb(far, [Vector3(0, -7.5, 0), Vector3(0, -6.5, 0), Vector3(0, 0, 0), Vector3(0, 4.0, 0), Vector3(0, 4.3, 0)], [9.0, 10.4, 12.25, 11.4, 11.0], vest, 30)
	_round(Vector3(1.5, 12.5, 0), 3.6, skin, 1.0, 18)   # the head, and how it feels about it
	for s: float in [-1.0, 1.0]:
		_round(Vector3(4.6, 13.6, 1.3 * s), 0.95, Color(0.78, 0.70, 0.46, 0), 1.0, 12)
		_round(Vector3(5.45, 13.7, 1.35 * s), 0.38, DARK, 1.0, 8)
		_round(Vector3(3.6, 11.4, 2.5 * s), 1.5, Color(0.55, 0.20, 0.14, 0), 1.0, 12)
		_limb(far, [Vector3(1, 5, 10.0 * s), Vector3(1.5, 6.5, 13.5 * s), Vector3(2, 8.5, 16.0 * s)], [2.4, 1.6, 1.2], skin, 12)
		for k in 4:
			_limb(far, [Vector3(2, 8.5, 16.0 * s), Vector3(2.0 + (k - 1.5) * 0.9, 10.6, 17.2 * s)], [0.7, 0.3], skin, 6)
		_limb(far, [Vector3(1, -9.5, 4.5 * s), Vector3(1.5, -12.5, 6.0 * s), Vector3(1.6, -14.0, 6.2 * s)], [2.6, 1.7, 1.3], Color(0.10, 0.07, 0.14, 0), 12)
		_limb(far, [Vector3(1.0, -14.6, 6.2 * s), Vector3(3.8, -14.8, 6.4 * s)], [1.2, 0.9], DARK, 8)
	_limb(far, [Vector3(4.6, 11.0, -0.8), Vector3(5.2, 10.8, 0), Vector3(4.6, 11.0, 0.8)], [0.3, 0.65, 0.3], DARK, 8)
	_limb(far, [Vector3(11.8, -1.0, 0), Vector3(13.0, -1.0, 0), Vector3(13.2, -1.0, 0)], [0.8, 0.6, 0.9], Color(0.35, 0.30, 0.08, 0), 8)   # (the valve)
	for a in 8:
		var out := Vector3(cos(TAU * a / 8.0), 0, sin(TAU * a / 8.0))
		_limb(far, [out * 11.9 + Vector3(0, -2.5, 0), out * 3.0 + Vector3(0, -21.5, 0)], [0.12, 0.12], Color(0.30, 0.24, 0.12, 0), 4)
	_lathe(Vector3(0, -25.5, 0), PackedVector2Array([Vector2(0.01, 0), Vector2(2.6, 0), Vector2(3.1, 3.8), Vector2(3.4, 4.0), Vector2(3.0, 4.2), Vector2(2.8, 3.6)]), Color(0.30, 0.15, 0.05, 0), 18)
	for a in 3:
		var out := Vector3(cos(TAU * a / 3.0 + 0.4), 0, sin(TAU * a / 3.0 + 0.4)) * 1.4
		_limb(far, [out + Vector3(0, -24, 0), out + Vector3(0, -20.2, 0), out + Vector3(0, -19.2, 0)], [0.8, 0.6, 0.5], Color(0.07, 0.10, 0.12, 0), 8)
		_round(out + Vector3(0, -18.6, 0), 0.75, Color(0.22, 0.38, 0.16, 0), 1.0, 10)
	_round(Vector3(3.2, -23.0, 0), 0.6, Color(1.0, 0.45, 0.06, 1), 1.0, 10)
	_save("balloon", true)


# ---------------------------------------------------------------- the spire

## The last hairs on top of the Welcome Committee: five curls at the corners of a 6 x 6 m head, out of the way.
func _last_hairs() -> void:
	_start(71)
	var far := Transform3D()
	for i in 5:
		var corner: Vector3 = [Vector3(2.6, 0, 2.6), Vector3(-2.6, 0, 2.6), Vector3(2.6, 0, -2.6), Vector3(-2.6, 0, -2.6), Vector3(-2.7, 0, 1.6)][i]
		var out := corner.normalized()
		var points := []
		var radii := []
		var tall := _rng.randf_range(3.6, 6.4)
		var start := _rng.randf_range(0.0, TAU)
		for k in 22:
			var t := k / 21.0
			var curl := 0.75 * t * t
			var a := start + t * 9.0
			points.append(corner + out * 1.6 * t * t + Vector3(cos(a) * curl, tall * sin(t * 1.9) / sin(1.9) - 0.1, sin(a) * curl))
			radii.append(lerpf(0.17, 0.05, t))
		_limb(far, points, radii, Color(0.50, 0.17, 0.03, 0), 7)
	_save("last_hairs", true)


# ---------------------------------------------------------------- the dig

## Outside, behind the east glass: who the museum belongs to, looking in (-X) through a magnifying glass.
func _archaeologist() -> void:
	_start(81)
	var far := Transform3D()
	var skin := Color(0.10, 0.22, 0.03, 0)
	var coat := Color(0.17, 0.075, 0.022, 0)
	var hat := Color(0.30, 0.22, 0.10, 0)
	var brass := Color(0.42, 0.21, 0.02, 0)
	_limb(far, [Vector3(7, -34, 0), Vector3(7, -12, 0), Vector3(6, 2, 0), Vector3(4.5, 11, 0), Vector3(3, 15, 0), Vector3(2.5, 17, 0)], [15.0, 14.0, 12.0, 9.0, 5.0, 3.5], coat, 28)
	for s: float in [-1.0, 1.0]:   # the coat's pockets, full
		_round(Vector3(-5.5, -3.0, 6.0 * s), 2.6, Color(0.28, 0.18, 0.07, 0), 1.1, 12)
		_limb(far, [Vector3(-7.5, -2.0, 6.0 * s), Vector3(-8.0, 2.6, 7.2 * s)], [0.5, 0.7], BONE, 7)
	_round(Vector3(0, 23, 0), 8.6, skin, 1.08, 28)
	_lathe(Vector3(0.6, 27.6, 0), PackedVector2Array([Vector2(8.0, 0.2), Vector2(13.2, -0.4), Vector2(13.4, 0.2), Vector2(9.2, 1.6), Vector2(8.8, 3.2), Vector2(7.6, 6.6), Vector2(4.2, 8.9), Vector2(0.9, 9.4), Vector2(0.8, 10.2), Vector2(0.01, 10.4)]), hat, 30)
	_lathe(Vector3(0.6, 29.0, 0), PackedVector2Array([Vector2(8.9, 0.0), Vector2(9.5, 0.1), Vector2(9.3, 1.6), Vector2(8.7, 1.7)]), Color(0.10, 0.28, 0.26, 0), 30)
	# the eye in the glass, and the one that isn't
	_round(Vector3(-8.6, 22.5, 4.4), 6.0, Color(0.78, 0.70, 0.46, 0), 1.0, 26)
	_round(Vector3(-12.6, 22.2, 4.2), 2.7, Color(0.85, 0.40, 0.04, 0), 1.0, 18)
	_round(Vector3(-14.1, 22.1, 4.1), 1.5, DARK, 1.0, 14)
	_round(Vector3(-7.0, 24.0, -4.4), 1.9, Color(0.78, 0.70, 0.46, 0), 1.0, 14)
	_round(Vector3(-8.5, 23.9, -4.4), 0.75, DARK, 1.0, 10)
	_limb(far, [Vector3(-6.4, 26.2, -6.2), Vector3(-7.6, 27.0, -4.4), Vector3(-6.8, 26.6, -2.4)], [0.3, 0.55, 0.3], BONE, 7)
	_limb(far, [Vector3(-7.6, 22.0, -1.0), Vector3(-10.2, 19.4, -1.2), Vector3(-10.6, 16.8, -1.2)], [1.1, 1.5, 1.9], skin, 12)
	for s: float in [-1.0, 1.0]:
		_limb(far, [Vector3(-9.6, 15.8, -1.0), Vector3(-8.4, 15.2, -1.0 + 3.4 * s), Vector3(-6.4, 12.4, -1.0 + 6.2 * s)], [0.9, 1.3, 0.2], BONE, 9)
	var ring := PackedVector3Array()
	var thick := PackedFloat32Array()
	for k in 37:
		var a := TAU * k / 36.0
		ring.append(Vector3(-14.8, 22.5 + cos(a) * 8.2, 4.4 + sin(a) * 8.2))
		thick.append(0.75)
	_tube(ring, thick, brass, 9)
	_limb(far, [Vector3(-14.8, 14.6, 5.2), Vector3(-14.8, 12.8, 5.6), Vector3(-14.8, 12.6, 5.6), Vector3(-14.8, 4.0, 7.4)], [0.6, 0.7, 1.1, 1.2], Color(0.12, 0.05, 0.02, 0), 10)
	_round(Vector3(-14.0, 8.6, 6.6), 2.3, skin, 1.0, 12)
	for k in 4:
		_limb(far, [Vector3(-12.8, 10.4 - k * 1.3, 7.8), Vector3(-15.9, 10.2 - k * 1.3, 8.0), Vector3(-16.3, 10.0 - k * 1.3, 5.4)], [0.75, 0.75, 0.6], skin, 8)
	_limb(far, [Vector3(5, 9, 8.0), Vector3(1.0, 1.0, 14.0), Vector3(-6.0, 1.5, 12.5), Vector3(-13.4, 7.8, 7.0)], [4.2, 3.4, 2.7, 1.9], coat, 16)
	# the brush
	_limb(far, [Vector3(5, 9, -8.0), Vector3(0.0, 0.5, -15.0), Vector3(-8.0, 3.0, -16.0), Vector3(-14.0, 9.5, -15.0)], [4.2, 3.4, 2.7, 1.9], coat, 16)
	_round(Vector3(-14.6, 10.6, -15.0), 2.3, skin, 1.0, 12)
	_limb(far, [Vector3(-14.8, 7.0, -14.2), Vector3(-15.2, 17.5, -16.2)], [0.6, 0.8], Color(0.12, 0.05, 0.02, 0), 9)
	_limb(far, [Vector3(-15.2, 17.4, -16.2), Vector3(-15.25, 19.4, -16.6)], [1.3, 1.5], brass, 10)
	_limb(far, [Vector3(-15.25, 19.2, -16.6), Vector3(-15.4, 22.0, -17.1), Vector3(-15.5, 25.0, -17.6)], [1.4, 2.0, 0.3], hat, 12)
	_save("archaeologist", true)


# ---------------------------------------------------------------- the tall towers

## Outside, behind the north glass: whoever decides which one is the tallest. Its neck goes up out of sight and
## comes down again to look in (+Z), with a tape measure.
func _inspector() -> void:
	_start(82)
	var far := Transform3D()
	var skin := Color(0.34, 0.155, 0.025, 0)
	var spot := Color(0.115, 0.045, 0.012, 0)
	var coat := Color(0.035, 0.12, 0.14, 0)
	_limb(far, [Vector3(0, -50, 0), Vector3(0, -22, 0), Vector3(0, -8, -1), Vector3(0, 0, -2), Vector3(0, 5, -3)], [17.0, 16.0, 13.0, 8.5, 5.4], coat, 26)
	var neck: Array[Vector3] = [Vector3(0, 2, -3), Vector3(0, 20, -6), Vector3(0, 45, -7), Vector3(0, 68, -5), Vector3(0, 80, 0), Vector3(0, 85, 8), Vector3(0, 82, 17), Vector3(0, 70, 22), Vector3(0, 56, 23), Vector3(0, 47, 23)]
	_limb(far, neck, [4.8, 4.2, 3.8, 3.6, 3.5, 3.5, 3.4, 3.2, 3.0, 2.8], skin, 22)
	for k in neck.size() - 1:
		for i in 5:
			var a := _rng.randf() * TAU
			var at := neck[k].lerp(neck[k + 1], (i + _rng.randf()) / 5.0)
			var along := (neck[k + 1] - neck[k]).normalized()
			var out := Vector3.RIGHT.rotated(along, a)
			_round(at + out * 2.9, _rng.randf_range(0.9, 1.5), spot, 1.0, 9)
	_lathe(Vector3(0, 3.5, -3), PackedVector2Array([Vector2(5.0, -1.5), Vector2(6.4, -1.0), Vector2(5.6, 2.6), Vector2(4.9, 2.2)]), Color(0.55, 0.50, 0.40, 0), 24)
	# the head: long, with half-moon glasses low on it
	_limb(far, [Vector3(0, 49, 22), Vector3(0, 47, 24), Vector3(0, 43.5, 28), Vector3(0, 40.5, 32), Vector3(0, 39.6, 34.2)], [3.2, 4.6, 4.2, 3.6, 1.6], skin, 20)
	for s: float in [-1.0, 1.0]:
		_limb(far, [Vector3(2.6 * s, 50.5, 22.5), Vector3(3.2 * s, 54.5, 22.0)], [0.55, 0.45], skin, 8)
		_round(Vector3(3.2 * s, 55.2, 22.0), 1.05, spot, 1.0, 10)
		_limb(far, [Vector3(4.0 * s, 49.0, 23.0), Vector3(7.2 * s, 49.8, 23.5), Vector3(8.8 * s, 48.0, 24.0)], [0.9, 1.5, 0.3], skin, 9)
		_round(Vector3(3.1 * s, 47.6, 27.6), 2.1, Color(0.78, 0.70, 0.46, 0), 1.0, 18)
		_round(Vector3(3.5 * s, 46.9, 29.2), 0.85, DARK, 1.0, 12)
		_limb(far, [Vector3(4.9 * s, 49.5, 27.4), Vector3(3.2 * s, 50.0, 28.6), Vector3(1.5 * s, 48.9, 28.4)], [0.35, 0.6, 0.35], spot, 7)
		_round(Vector3(1.0 * s, 41.2, 34.6), 0.55, DARK, 1.0, 8)
		var ring := PackedVector3Array()
		var thick := PackedFloat32Array()
		for k in 21:
			var a := TAU * k / 20.0
			ring.append(Vector3(2.7 * s + cos(a) * 2.0, 43.6 + sin(a) * 1.5, 33.2 - sin(a) * 0.6))
			thick.append(0.24)
		_tube(ring, thick, Color(0.42, 0.21, 0.02, 0), 7)
	# the arm that holds the tape, all the way down
	_limb(far, [Vector3(9, 0, 1), Vector3(17, 6, 10), Vector3(18, 24, 20), Vector3(13, 40, 28)], [4.6, 3.6, 2.6, 1.7], coat, 14)
	_round(Vector3(12.4, 41.6, 28.8), 2.2, skin, 1.0, 12)
	for k in 3:
		_limb(far, [Vector3(11.8, 42.8 - k * 1.2, 29.4), Vector3(10.2, 42.4 - k * 1.2, 31.6), Vector3(11.4, 41.8 - k * 1.2, 32.4)], [0.7, 0.65, 0.5], skin, 7)
	_block(Vector3(11.0, 40.0, 32.6), Vector3(3.2, 3.4, 1.6), Color(0.05, 0.28, 0.26, 0))
	for k in 24:
		_block(Vector3(11.0, 38.0 - k * 2.0, 32.6), Vector3(1.5, 2.0, 0.2), Color(0.55, 0.36, 0.05, 0) if k % 2 == 0 else Color(0.42, 0.25, 0.03, 0))
	_save("inspector", true)


## Outside, in the corner: no top, no bottom. Its sign says SHED.
func _shed() -> void:
	_start(83)
	var y := -130.0
	for k in 16:
		var wide := 26.0 - absf(k % 4 - 1.5) * 1.6
		_block(Vector3(0, y, 0), Vector3(wide, 28.0, wide), Color(0.62, _rng.randf(), _rng.randf_range(0.1, 0.8), 0))
		_block(Vector3(0, y + 27.2, 0), Vector3(wide + 2.4, 1.2, wide + 2.4), Color(0, 0, 0.5, 0))
		if k % 3 == 1:   # what they built onto it when that wasn't enough
			_block(Vector3(wide * 0.5 + 2.5, y + 8.0, _rng.randf_range(-6, 6)), Vector3(6.0, 9.0, 8.0), Color(0.8, _rng.randf(), 0.9, 0))
		y += 28.0
	_save("shed")
