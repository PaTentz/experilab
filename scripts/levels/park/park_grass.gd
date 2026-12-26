class_name ParkGrass
extends Node3D
## Real grass for the park (ParkLook): tufts of bent blades all over the lawn, longer along the paths, the pond, the hedges and round the trees, clover in patches, ferns by the trunks and
## the hedges, flowers where the park's flower beds are placed. In squares of 9 m, each drawn in one go; it gets shorter with the distance and is gone at 38 m, where the lawn's own colour
## is left. It is sown a little every frame, the squares by the gate first: all of it at once would hold the game up.

const PAINT := preload("res://assets/materials/park/park_grass.tres")
const LAWN := preload("res://assets/materials/grass.tres")   ## what it stands on: at its foot, and from afar, it has the lawn's own colour
const SQUARE := 9.0        ## metres
const STEP := 0.37         ## one tuft in every square of this size
const BUDGET := 3000       ## microseconds of sowing a frame
const NONE := 0.03         ## closer than this to a path, a wall or a trunk nothing grows
const CELL := 1.5          ## the lawn is looked over in pieces this big: only where something stands every single plant has to look for its ground


## Something flat and straight on the ground that grass keeps off: a path, a hedge, a blanket.
class Patch:
	var inv: Transform3D
	var half: Vector2
	func _init(at: Transform3D, half_size: Vector2) -> void:
		inv = at.affine_inverse()
		half = half_size
	func away(p: Vector3) -> float:
		var l := inv * p
		return maxf(absf(l.x) - half.x, absf(l.z) - half.y)


var lawn := Rect2()
var pond := Rect2()
var paths: Array[Patch] = []
var hedges: Array[Patch] = []
var rocks: Array[Patch] = []       ## about where each one is: ferns grow round it
var trees: Array[Vector3] = []     ## x, z: where; y: how thick
var ring_middle := Vector3.ZERO    ## the path round the statue...
var ring := Vector2.ZERO           ## ...from this far out to this far
var hills: Array[HillPiece.Land] = []
var flowers := []                  ## what grows in the park's own beds (Scatter.points)
var space: PhysicsDirectSpaceState3D
var walkers: Array[RID] = []       ## who only happens to stand there (no bald spot under a leprechaun)
var plants := 0                    ## how many it has sown
var done := false

static var _plants: Array = []     # the shapes of what grows, made once: they're the same every time you come back
static var _blooms: Array = []

var _rng := RandomNumberGenerator.new()
var _wild := FastNoiseLite.new()
var _near: Array[Patch] = []       # what lies in or by the square it's at
var _near_trees: Array[Vector3] = []
var _beds := {}                    # [square, mesh, how far it's seen, how big the square] -> [places, numbers]
var _until := 0
var _bare := {}                    # cell -> nothing stands there: plain flat lawn
var _at := Vector3.ZERO            # what _down() found there
var _slope := Vector3.UP


func _init() -> void:
	name = "Grass"
	top_level = true   # (its places are the world's)


func sow() -> void:
	_rng.seed = 5
	_wild.seed = 11
	_wild.frequency = 0.11
	PAINT.set_shader_parameter(&"lawn", LAWN.albedo_texture)
	var beds := _flowers()
	var spots := _spots()
	if _plants.is_empty():
		_plants = [_tuft(1, 48), _tuft(2, 48), _tuft(3, 48), _tuft(4, 26), _tuft(5, 26), _tuft(6, 60, 4), _tuft(7, 60, 4), _clover(), _fern()]
	var tufts := _plants.slice(0, 3)   # near
	var few := _plants.slice(3, 5)     # these are seen from farther
	var close := _plants.slice(5, 7)   # these only right by you
	var clover: Mesh = _plants[7]
	var fern: Mesh = _plants[8]
	await get_tree().physics_frame   # (what's solid has to be there: rays look for it)
	await get_tree().physics_frame
	for sq: Vector2i in _squares():
		var part := Rect2(Vector2(sq) * SQUARE, Vector2.ONE * SQUARE).intersection(lawn)
		_look_round(part)
		var many := roundi(part.get_area() / (STEP * STEP))
		var across := maxi(roundi(part.size.x / STEP), 1)
		for i in many:
			if await _is_late():
				return
			@warning_ignore("integer_division")
			var p := Vector3(part.position.x + (i % across + _rng.randf()) * STEP, 0.0, part.position.y + (i / across + _rng.randf()) * STEP)
			var edge := _edge(p)
			if edge < NONE or not _down(p):
				continue
			var lush := smoothstep(-0.15, 0.55, _wild.get_noise_2d(p.x, p.z))
			var long := maxf(1.0 - edge / 0.55, 0.0)
			var tall := (0.095 + 0.080 * lush + 0.080 * long) * _rng.randf_range(0.75, 1.3)   # (never up to a leprechaun's hips)
			var wide := _rng.randf_range(0.85, 1.25)
			var stays := _rng.randf() < 0.45
			_put(few[_rng.randi() % 2] if stays else tufts[_rng.randi() % 3], Vector3(wide, tall, wide), 38.0 if stays else 21.0)
		for i in roundi(many * 1.25):
			if await _is_late():
				return
			var p := Vector3(_rng.randf_range(part.position.x, part.end.x), 0.0, _rng.randf_range(part.position.y, part.end.y))
			if _edge(p) > NONE and _down(p):
				_put(close[_rng.randi() % 2], Vector3(1.0, _rng.randf_range(0.07, 0.15), 1.0), 9.0)
		for s: Array in spots.get(sq, []):
			if await _is_late():
				return
			if _edge(s[0]) > 0.10 and _down(s[0]):
				var size := _rng.randf_range(0.75, 1.3)
				if s[1]:
					_put(fern, Vector3(size, size * _rng.randf_range(0.85, 1.2), size), 26.0)
				else:
					_put(clover, Vector3.ONE * size, 21.0)
		for f: Array in beds.get(sq, []):
			_at = f[0]
			_slope = Vector3.UP
			if _at.y > 0.01 and (_edge(_at) <= NONE or not _down(_at)):   # (on a hill: not on its path or its rocks)
				continue
			_put(f[1], Vector3.ONE * f[2], 60.0, 2.0 + f[3])
		_draw()
	done = true


## Would anything grow at this spot (on the ground)?
func grows_at(p: Vector3) -> bool:
	_look_round(Rect2(p.x, p.z, 0, 0))
	return lawn.has_point(Vector2(p.x, p.z)) and _edge(p) > NONE and _down(p)


# Used up this frame's time: goes on in the next. True: the place is gone.
func _is_late() -> bool:
	if Time.get_ticks_usec() < _until:
		return false
	if _until > 0:
		await get_tree().physics_frame
	_until = Time.get_ticks_usec() + BUDGET
	return not is_inside_tree()


# The squares the lawn lies on, from the gate (north) in.
func _squares() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for z in range(floori(lawn.position.y / SQUARE), ceili(lawn.end.y / SQUARE)):
		for x in range(floori(lawn.position.x / SQUARE), ceili(lawn.end.x / SQUARE)):
			out.append(Vector2i(x, z))
	return out


static func _square(p: Vector3, size := SQUARE) -> Vector2i:
	return Vector2i(floori(p.x / size), floori(p.z / size))


# Where the flowers of the park's beds go, by square: [where, which mesh, how big, which kind].
func _flowers() -> Dictionary:
	if _blooms.is_empty():
		_blooms = ParkFlowers.new().all()
	var kinds := _blooms
	var out := {}
	for e: Array in flowers:
		var kind: int = e[1][3] % kinds.size()
		_note(out, e[0], [e[0], kinds[kind][int(e[1][2] * 1.99)], lerpf(0.85, 1.25, e[1][0]), kind])
	return out


# Where clover and ferns could go, by square: [where, a fern?].
func _spots() -> Dictionary:
	var out := {}
	for i in roundi(lawn.get_area() / 56.0):   # clover: a patch at a time
		var c := Vector3(_rng.randf_range(lawn.position.x, lawn.end.x), 0.0, _rng.randf_range(lawn.position.y, lawn.end.y))
		var r := _rng.randf_range(0.4, 1.3)
		for k in int(r * r * 26.0):
			var p := c + Vector3(r * sqrt(_rng.randf()), 0, 0).rotated(Vector3.UP, _rng.randf() * TAU)
			_note(out, p, [p, false])
	for t: Vector3 in trees:
		for k in _rng.randi_range(3, 6):
			var p := Vector3(t.x, 0, t.z) + Vector3(t.y * 1.6 + _rng.randf_range(0.15, 0.60), 0, 0).rotated(Vector3.UP, _rng.randf() * TAU)
			_note(out, p, [p, true])
	for h: Patch in rocks:
		for k in int((h.half.x + h.half.y) * 1.5):   # (those that end up in the rock have no ground there)
			var way := Vector2.RIGHT.rotated(_rng.randf() * TAU) * _rng.randf_range(0.75, 1.15)
			var p := h.inv.affine_inverse() * Vector3(way.x * h.half.x, 0, way.y * h.half.y)
			_note(out, p, [p * Vector3(1, 0, 1), true])
	for h: Patch in hedges:
		var at := h.inv.affine_inverse()
		for k in int((h.half.x + h.half.y) * 0.9):
			var a := _rng.randf_range(-1.0, 1.0)
			var side := -1.0 if _rng.randf() < 0.5 else 1.0
			var p := at * (Vector3(a * h.half.x, 0, side * (h.half.y + 0.3)) if h.half.x > h.half.y else Vector3(side * (h.half.x + 0.3), 0, a * h.half.y)) * Vector3(1, 0, 1)
			_note(out, p, [p, true])
	return out


func _note(to: Dictionary, p: Vector3, what: Array) -> void:
	if lawn.has_point(Vector2(p.x, p.z)):
		var sq := _square(p)
		if not to.has(sq):
			to[sq] = []
		to[sq].append(what)


# A plant where _down() was.
func _put(mesh: Mesh, size: Vector3, far: float, colour := 1.0) -> void:
	var square := SQUARE if far > 10.0 else SQUARE / 2.0
	var k := [_square(_at, square), mesh, far, square]
	if not _beds.has(k):
		_beds[k] = [[], []]
	_beds[k][0].append(Transform3D(Basis(Quaternion(Vector3.UP, _slope)) * Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(size), _at))
	_beds[k][1].append(Color(_rng.randf(), far / 40.0, _rng.randf(), colour))


func _draw() -> void:
	for k: Array in _beds:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = k[1]
		mm.instance_count = _beds[k][0].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, _beds[k][0][i])
			mm.set_instance_custom_data(i, _beds[k][1][i])
		plants += mm.instance_count
		var g := MultiMeshInstance3D.new()
		g.multimesh = mm
		g.material_override = PAINT
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = k[2] + k[3] * 0.75
		add_child(g)
	_beds.clear()


# ---------------------------------------------------------------- where it can grow

func _look_round(part: Rect2) -> void:
	var c := part.get_center()
	var p := Vector3(c.x, 0, c.y)
	var reach := part.size.length() * 0.5 + 0.7   # (the grass is longer up to 0.55 m from an edge)
	_near.assign((paths + hedges).filter(func(h: Patch) -> bool: return h.away(p) < reach))
	_near_trees.assign(trees.filter(func(t: Vector3) -> bool: return Vector2(t.x, t.z).distance_to(c) - t.y * 1.35 < reach))


# How far it is from the nearest edge of the lawn (below 0: no lawn there).
func _edge(p: Vector3) -> float:
	var d := 99.0
	if ring.y > 0.0:
		d = absf(Vector2(p.x - ring_middle.x, p.z - ring_middle.z).length() - (ring.x + ring.y) * 0.5) - (ring.y - ring.x) * 0.5
	if pond.has_area():
		var c := pond.get_center()
		d = minf(d, maxf(absf(p.x - c.x) - pond.size.x * 0.5, absf(p.z - c.y) - pond.size.y * 0.5))
	for h: Patch in _near:
		d = minf(d, h.away(p))
	for l in hills:   # (the path up a hill)
		d = minf(d, l.off_way(p.x, p.z))
	for t: Vector3 in _near_trees:
		d = minf(d, Vector2(p.x - t.x, p.z - t.z).length() - t.y * 1.35)
	return d


# Is there lawn there, with nothing on it? (A hill is lawn too.)
func _down(p: Vector3) -> bool:
	var cell := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	if not _bare.has(cell):
		_bare[cell] = _is_bare(cell)
	if _bare[cell]:
		_at = p
		_slope = Vector3.UP
		return true
	var y := 0.0
	for l in hills:
		y = maxf(y, l.top_at(p.x, p.z))
	var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 1.1, p.z), Vector3(p.x, y - 0.5, p.z), Layers.SOLID, walkers)
	ray.hit_from_inside = true
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or absf(hit["position"].y - y) > 0.12:
		return false
	_at = hit["position"]
	_slope = (hit["normal"] as Vector3).normalized() if hit["normal"].y > 0.5 else Vector3.UP
	return true


func _is_bare(cell: Vector2i) -> bool:
	for l in hills:
		if l.is_by((cell.x + 0.5) * CELL, (cell.y + 0.5) * CELL):
			return false
	var box := BoxShape3D.new()
	box.size = Vector3(CELL, 1.0, CELL)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform.origin = Vector3((cell.x + 0.5) * CELL, 0.6, (cell.y + 0.5) * CELL)
	q.collision_mask = Layers.SOLID
	q.exclude = walkers
	return space.intersect_shape(q, 1).is_empty()


# ---------------------------------------------------------------- what grows

# Blades: NORMAL is the way they get wider (the shader keeps them no thinner than a pixel), UV.x how wide there, UV.y how high up it, COLOR.r a number of its own.
func _strip(t: SurfaceTool, root: Vector3, way: Vector3, side: Vector3, wide: float, high: float, bend: float, own: float, steps := 3) -> void:
	var last: Array = []
	for i in steps + 1:
		var f := float(i) / steps
		var p := root + Vector3(way.x, 0, way.z) * bend * f * f + Vector3.UP * high * (f - 0.18 * bend * f * f)
		var w := wide * (1.0 - f * f) * (0.5 if i > 0 else 0.22)   # (thin at its foot too)
		var now := [p, w, f]
		if i > 0:
			for q: Array in ([[last, -1.0], [last, 1.0], [now, -1.0], [last, 1.0], [now, 1.0], [now, -1.0]] if i < steps else [[last, -1.0], [last, 1.0], [now, 0.0]]):
				t.set_color(Color(own, 0, 0))
				t.set_uv(Vector2(q[0][1], q[0][2]))
				t.set_normal(side * q[1])
				t.add_vertex(q[0][0] + side * q[0][1] * q[1])
		last = now


## Done: corners that are the same are there once. (There are tens of millions of them in the park, and the card works each one out as often as it is there: 0.85 ms a frame.)
static func shared(t: SurfaceTool) -> Mesh:
	t.index()
	return t.commit()


func _tuft(seed_: int, many: int, steps := 2) -> Mesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = seed_ * 77
	for i in many:   # (a clump, two hands wide)
		var a := i * 2.39996 + r.randf() * 0.7
		var out := Vector3(sin(a), 0, cos(a))
		_strip(t, out * 0.25 * sqrt((i + 0.5) / many), out.rotated(Vector3.UP, r.randf_range(-0.9, 0.9)), out.rotated(Vector3.UP, r.randf() * TAU), r.randf_range(0.009, 0.015), r.randf_range(0.5, 1.0) * (1.0 - 0.2 * i / many), r.randf_range(0.01, 0.10), r.randf(), steps)
	return shared(t)


func _clover() -> Mesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 31
	for i in 6:
		var at := Vector3(r.randf_range(0.0, 0.13), 0, 0).rotated(Vector3.UP, r.randf() * TAU)
		var high := r.randf_range(0.045, 0.085)
		var turn := r.randf() * TAU
		var own := r.randf()
		for leaf in 3:
			var way := Vector3(0, 0.10, 1).normalized().rotated(Vector3.UP, turn + leaf * TAU / 3.0)
			var side := Vector3.UP.cross(way).normalized()
			var heart: Array[Vector3] = []   # (a heart: its notch at the outer end)
			for q: Vector2 in [Vector2(0, 0), Vector2(0.60, 0.55), Vector2(0.55, 0.95), Vector2(0.26, 1.08), Vector2(0, 0.92), Vector2(-0.26, 1.08), Vector2(-0.55, 0.95), Vector2(-0.60, 0.55)]:
				heart.append(at + Vector3.UP * high + (way * q.y + side * q.x) * 0.024)
			for k in range(1, 7):
				for v: Vector3 in [heart[0], heart[k], heart[k + 1]]:
					t.set_color(Color(own, 1, 0))
					t.set_uv(Vector2(0.02, 0.35 if v == heart[0] else 0.95))
					t.set_normal(Vector3.ZERO)
					t.add_vertex(v)
	return shared(t)


func _fern() -> Mesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 9:
		var a := (i + r.randf() * 0.6) / 9.0 * TAU
		var out := Vector3(sin(a), 0, cos(a))
		var side := out.rotated(Vector3.UP, PI / 2.0)
		var long := r.randf_range(0.26, 0.42)
		var own := r.randf()
		var at := func(f: float) -> Vector3: return out * (0.02 + long * f * (0.50 + 0.50 * f)) + Vector3.UP * long * (1.95 * f - 1.35 * f * f)
		var wide := func(f: float) -> float: return long * 0.34 * pow(sin(PI * pow(clampf(f, 0.03, 0.985), 0.62)), 0.9)
		const PAIRS := 9
		for k in PAIRS:   # a leaf in one piece down its middle, with teeth on both sides, longest a third of the way out
			var f := (k + 0.8) / (PAIRS + 0.8)
			var g := (k + 1.8) / (PAIRS + 0.8)
			var p: Vector3 = at.call(f)
			var q: Vector3 = at.call(g)
			var w: float = wide.call(f)
			var v: float = wide.call(g)
			for s: float in [-1.0, 1.0]:
				var a1 := p + side * s * w * 0.42 - Vector3.UP * w * 0.10
				var a2 := q + side * s * v * 0.42 - Vector3.UP * v * 0.10
				var tooth := p.lerp(q, 0.75) + side * s * w * r.randf_range(1.1, 1.35) + out * w * 0.40 - Vector3.UP * w * 0.34
				for c: Array in [[p, 0.35], [a1, 0.55], [a2, 0.55], [p, 0.35], [a2, 0.55], [q, 0.35], [a1, 0.55], [tooth, 1.0], [a2, 0.55]]:
					t.set_color(Color(own, 0.5, 0))
					t.set_uv(Vector2(0.02, c[1] * (0.55 + 0.45 * f)))
					t.set_normal(Vector3.ZERO)
					t.add_vertex(c[0])
	return shared(t)
