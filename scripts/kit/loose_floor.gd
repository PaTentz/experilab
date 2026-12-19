class_name LooseFloor
extends Node3D
## A round hall's floor that can be cut loose and break (LastAct): put it in an arena at the middle of the floor, its top at the same height.
## The level's own floor (the part made of `floor_look`) is what you stand on until then; its pieces take its place as it drops. They break
## along the scars cut into it in the fight (CutSlit), and under it there's a shaft going down.

const GROUP := "loose_floors"
const THICK := 1.5          ## metres a piece is thick
const EDGE := 0.9           ## metres between two points of a broken edge
const RAGGED := 0.45        ## how far an edge wanders off its line, metres
const SMALLEST := 14.0      ## no piece smaller than this (square metres)
const SCARS_MOST := 8       ## the newest scars it breaks along
const OPENS := 0.993        ## a piece is this much of its place: the crack you see

## How far it is from the middle to the wall, metres.
@export var radius := 32.0
## How deep the shaft under it goes, metres.
@export var depth := 110.0
## What the level's floor is made of: its solid part with this surface is the one that goes.
@export var floor_look: Surface
## What the shaft is made of.
@export var wall_look: Surface

## One piece of it.
class Slab:
	var way: PackedVector2Array     ## its outline (as cut, before it's made ragged)
	var middle := Vector3.ZERO
	var mesh: MeshInstance3D
	var body: StaticBody3D
	var goes := 0.0                 ## seconds after it breaks that this one goes
	var pulls := 1.0                ## how fast it falls, times gravity
	var axis := Vector3.RIGHT
	var turns := 0.0                ## radians a second
	var sits := 0.0                 ## how much lower than the others it hangs
	var leans := 0.0

var slabs: Array[Slab] = []
var loose := false                  ## it dropped
var broken := false                 ## it's breaking
var _shaft: StaticBody3D
var _ring: MeshInstance3D
var _ring_at := 0.0
var _still: StaticBody3D            # (what you stand on while it hangs)
var _drop := 0.0
var _t := 0.0
var _pull := 24.0
var _tumble := 1.0
var _todo: Array[Slab] = []
var _noise := FastNoiseLite.new()


## The one of this arena, or null.
static func of(arena: Node) -> LooseFloor:
	if arena == null:
		return null
	for n in arena.find_children("*", "LooseFloor", true, false):
		return n as LooseFloor
	return null


func _ready() -> void:
	add_to_group(GROUP)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_noise.frequency = 0.23
	_make_shaft()
	var arena := FightArena.of(self)
	if arena != null:
		arena.ending.connect(keep_scars)


# ---------------------------------------------------------------- cutting it out

## Works out its pieces (`least` to `most`) along the scars in it, and starts making them, one a tick.
func plan(least: int, most: int) -> void:
	slabs.clear()
	var parts: Array[PackedVector2Array] = [_outline()]
	var scars := scar_lines()
	keep_scars()
	for s: Array in scars:
		parts = _split_along(parts, s[0], s[1], most)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + scars.size() * 131
	for again in 80:
		if parts.size() >= mini(least, most):
			break
		parts.sort_custom(func(a: PackedVector2Array, b: PackedVector2Array) -> bool: return _area(a) > _area(b))
		var big := parts[0]
		var mid := _middle(big)
		var far := mid
		for p in big:
			if p.distance_to(mid) > far.distance_to(mid):
				far = p
		var way := (far - mid).normalized().rotated(PI * 0.5 + rng.randf_range(-0.6, 0.6))   # (across its long side)
		var through := mid.lerp(far, rng.randf_range(-0.15, 0.2))
		var two := _cut_by(big, through, way)
		if two.size() == 2 and minf(_area(two[0]), _area(two[1])) >= SMALLEST * 0.5:
			parts.remove_at(0)
			parts.append_array(two)
	for p in parts:
		var s := Slab.new()
		s.way = p
		var mid := _middle(p)
		s.middle = Vector3(mid.x, -THICK * 0.5, mid.y)
		s.pulls = rng.randf_range(1.06, 1.45)
		s.axis = Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.25, 0.25), rng.randf_range(-1, 1)).normalized()
		s.turns = rng.randf_range(0.25, 0.9)
		s.sits = rng.randf_range(0.0, 0.16)
		s.leans = rng.randf_range(0.004, 0.014)
		slabs.append(s)
	_todo = slabs.duplicate()


# All of it, before it breaks (no hollows in it).
func _outline() -> PackedVector2Array:
	var whole := PackedVector2Array()
	for i in 72:
		whole.append(Vector2.from_angle(i * TAU / 72.0) * (radius + 0.05))
	return whole


## The scars in this floor, newest first: [from, to] on it.
func scar_lines() -> Array:
	var out := []
	var all := get_tree().get_nodes_in_group("cut_scars") + get_tree().get_nodes_in_group("cut_slits")
	all.reverse()
	for s: CutSlit in all:
		if s.is_queued_for_deletion():
			continue
		var on := s.on_floor()
		if on.size() < 2:
			continue
		var a := to_local(on[0])
		var b := to_local(on[-1])
		if absf(a.y) < 1.0 and Vector2(a.x - b.x, a.z - b.z).length() > 4.0:
			out.append([Vector2(a.x, a.z), Vector2(b.x, b.z)])
		if out.size() >= SCARS_MOST:
			break
	return out


## The scars in it now are kept with this arena's tries: the fall after it breaks along them (FallingFloor).
func keep_scars() -> void:
	var arena := FightArena.of(self)
	var all := scar_lines()
	if arena == null or all.is_empty():
		return
	kept_scars(arena.scene_file_path).assign(all.map(func(s: Array) -> Array: return [snappedf(s[0].x, 0.01), snappedf(s[0].y, 0.01), snappedf(s[1].x, 0.01), snappedf(s[1].y, 0.01)]))


static var _scripted := {}   # (a test run keeps them here, not with yours)
const KEPT := "floor_cuts"   # (their name in the arena's record)

## The scars the last fight in this arena (its scene's path) left in its floor: each [from x, from z, to x, to z], metres from its middle.
static func kept_scars(scene: String) -> Array:
	if FightArena.records_path == FightArena.RECORDS_PATH and OS.get_cmdline_user_args().has("--lab-defaults"):
		return _scripted.get_or_add(scene, [])
	var r := FightArena.record_of(scene)
	if not r.get(KEPT) is Array:
		r[KEPT] = []
	return r[KEPT]


# Every piece the line from `a` to `b` goes through, in two along it.
func _split_along(parts: Array[PackedVector2Array], a: Vector2, b: Vector2, most: int) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var way := (b - a).normalized()
	var n := parts.size()
	for p in parts:
		var inside := Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), p)
		var long := 0.0
		for l in inside:
			long += l[0].distance_to(l[-1])
		var two: Array[PackedVector2Array] = []
		if long > 2.0 and n < most:
			two = _cut_by(p, a, way)
		if two.size() == 2 and minf(_area(two[0]), _area(two[1])) >= SMALLEST:
			out.append_array(two)
			n += 1
		else:
			out.append(p)
	return out


# A shape without hollows, cut in two by a line.
static func _cut_by(p: PackedVector2Array, at: Vector2, way: Vector2) -> Array[PackedVector2Array]:
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		var da := way.cross(a - at)
		var db := way.cross(b - at)
		if da >= 0.0:
			left.append(a)
		if da <= 0.0:
			right.append(a)
		if (da > 0.0 and db < 0.0) or (da < 0.0 and db > 0.0):
			var x := a.lerp(b, da / (da - db))
			left.append(x)
			right.append(x)
	var out: Array[PackedVector2Array] = []
	if left.size() >= 3 and right.size() >= 3:
		out.append(left)
		out.append(right)
	return out


static func _area(p: PackedVector2Array) -> float:
	var sum := 0.0
	for i in p.size():
		sum += p[i].cross(p[(i + 1) % p.size()])
	return absf(sum) * 0.5


static func _middle(p: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for q in p:
		sum += q
	return sum / p.size()


# Where a point of an edge really is: the same for both pieces beside it, so they fit.
func _ragged(p: Vector2) -> Vector2:
	var k := RAGGED * clampf((radius - p.length()) / 1.5, 0.0, 1.0)
	return p + Vector2(_noise.get_noise_2d(p.x * 4.0, p.y * 4.0), _noise.get_noise_2d(p.y * 4.0 + 50.0, p.x * 4.0 - 90.0)) * k * 2.0


# A piece: its top as the floor was, its sides broken stone, its underside smaller and rough.
func _make(s: Slab) -> void:
	var line := PackedVector2Array()
	for i in s.way.size():
		var a := s.way[i]
		var b := s.way[(i + 1) % s.way.size()]
		var n := maxi(1, roundi(a.distance_to(b) / EDGE))
		for k in n:
			line.append(_ragged(_same_way(a, b, float(k) / n)))
	var mid := Vector2(s.middle.x, s.middle.z)
	for i in line.size():
		line[i] = mid + (line[i] - mid) * OPENS
	var tris := Geometry2D.triangulate_polygon(line)
	if tris.is_empty():   # (it crossed itself: plain, then)
		line = s.way
		tris = Geometry2D.triangulate_polygon(line)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[PackedVector3Array] = []
	for r: Array in [[0.0, 1.0, 0.0], [-0.28, 1.0, 0.12], [-0.85, 0.985, 0.3], [-THICK, 0.94, 0.25]]:   # (how deep, how big, how rough)
		var row := PackedVector3Array()
		for p in line:
			var q := mid + (p - mid) * float(r[1])
			q -= (p - mid).normalized() * absf(_noise.get_noise_3d(p.x * 9.0, float(r[0]) * 30.0, p.y * 9.0)) * float(r[2]) * 2.0
			row.append(global_transform * Vector3(q.x, r[0], q.y))
		rows.append(row)
	st.set_normal(Vector3.UP)
	st.set_color(Color(1, 0, 0))   # (open, not worn: as the level's floor is baked)
	for i in range(0, tris.size(), 3):
		var a := rows[0][tris[i]]
		var b := rows[0][tris[i + 1]]
		var c := rows[0][tris[i + 2]]
		for v: Vector3 in ([a, b, c] if (c - a).cross(b - a).y > 0.0 else [a, c, b]):
			st.add_vertex(v)
	for r in rows.size() - 1:
		for i in line.size():
			var j := (i + 1) % line.size()
			var q: Array[Vector3] = [rows[r][i], rows[r][j], rows[r + 1][j], rows[r + 1][i]]
			var n := (q[2] - q[0]).cross(q[1] - q[0]).normalized()
			if n.dot(q[0] - global_transform * s.middle) < 0.0:
				q = [q[1], q[0], q[3], q[2]]
				n = -n
			var worn := 0.75 if r == 0 else 0.15
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(n)
				st.set_color(Color(0.8, worn, 0.2))
				st.add_vertex(q[k])
	st.set_normal(Vector3.DOWN)
	st.set_color(Color(0.5, 0.0, 0.4))
	var under := rows[-1]
	for i in range(0, tris.size(), 3):
		var a := under[tris[i]]
		var b := under[tris[i + 1]]
		var c := under[tris[i + 2]]
		if (c - a).cross(b - a).y > 0.0:
			var t := b
			b = c
			c = t
		for v: Vector3 in [a, b, c]:
			st.add_vertex(v)
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = floor_look.look() if floor_look != null else null
	m.set_instance_shader_parameter(&"rides", 1.0)   # (its look goes with it: it's laid by where its points are, and those are the world's)
	m.top_level = true
	m.visible = false
	add_child(m)
	m.global_transform = Transform3D.IDENTITY
	s.mesh = m
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for p in s.way:
		pts.append(Vector3(p.x, 0.0, p.y))
		pts.append(Vector3(p.x, -THICK, p.y))
	hull.points = pts
	cs.shape = hull
	cs.disabled = true
	Surface.tag(cs, floor_look)
	body.add_child(cs)
	add_child(body)
	s.body = body


# A point between two corners, the same whichever of the two pieces asks.
static func _same_way(a: Vector2, b: Vector2, k: float) -> Vector2:
	return a.lerp(b, k) if a.x < b.x or (a.x == b.x and a.y < b.y) else b.lerp(a, 1.0 - k)


# The shaft: a rough round wall from the floor down.
func _make_shaft() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var round_ := 96
	var rows := maxi(2, ceili(depth / 3.0))
	for r in rows + 1:
		var y := 0.2 - r * depth / rows
		for i in round_ + 1:
			var a := (i % round_) * TAU / round_
			var at := Vector3(sin(a), 0, cos(a))
			var groove := absf(_noise.get_noise_2d(cos(a) * 90.0, sin(a) * 90.0)) + absf(_noise.get_noise_3d(at.x * 60.0, y * 1.2, at.z * 60.0)) * 0.7
			var out := radius + 0.1 + clampf(r / 2.0, 0.0, 1.0) * groove * 2.2
			st.set_color(Color(0.85, 0.1, 0.1))
			st.add_vertex(at * out + Vector3.UP * y)
	for r in rows:
		for i in round_:
			var a := r * (round_ + 1) + i
			for k: int in [a, a + round_ + 1, a + 1, a + 1, a + round_ + 1, a + round_ + 2]:
				st.add_index(k)
	st.generate_normals()
	var mesh := st.commit()
	_shaft = StaticBody3D.new()
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = wall_look.look() if wall_look != null else null
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shaft.add_child(m)
	var below := MeshInstance3D.new()   # (no sky under it: black)
	var lid := PlaneMesh.new()
	lid.size = Vector2.ONE * (radius + 4.0) * 2.0
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.disable_fog = true
	black.albedo_color = Color.BLACK
	lid.material = black
	below.mesh = lid
	below.position.y = -depth
	below.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	cs.disabled = true
	Surface.tag(cs, wall_look)
	_shaft.add_child(cs)
	_shaft.add_child(below)
	_shaft.visible = false
	add_child(_shaft)


# ---------------------------------------------------------------- what happens to it

## Cut round the wall so far: `far` radians from `from` on (the way it's going, seen from above: to the left along the wall).
func cut(from: float, far: float) -> void:
	if _ring == null:
		_ring = MeshInstance3D.new()
		_ring.mesh = _gash(from)
		var look := ShaderMaterial.new()
		look.shader = load("res://assets/shaders/cut_slit.gdshader")
		_ring.material_override = look
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ring)
		_ring.set_instance_shader_parameter(&"heat", 0.0)   # (black: nothing in it hurts)
		_ring.set_instance_shader_parameter(&"fill", 0.0)
		_ring.set_instance_shader_parameter(&"half_wide", 0.9)
		_ring.set_instance_shader_parameter(&"gash", 0.2)
	_ring_at = far
	_ring.set_instance_shader_parameter(&"ends_at", far * cut_at())


## How far from the middle it's cut.
func cut_at() -> float:
	return radius - 0.75


func _gash(from: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ids := PackedInt32Array()
	var n := 200
	for i in n + 1:
		var a := i * (TAU * 1.03) / n
		for k in 2:
			var r := cut_at() + (0.85 if k == 1 else -0.85)
			verts.append(Vector3(sin(from + a), 0, cos(from + a)) * r + Vector3.UP * 0.035)
			norms.append(Vector3.UP)
			uvs.append(Vector2(0.85 if k == 1 else -0.85, a * cut_at()))
		if i > 0:
			var v := i * 2
			ids.append_array(PackedInt32Array([v - 2, v - 1, v, v, v - 1, v + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = ids
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


## It comes loose: down by `by` metres, and there it hangs. You see where it will break.
func come_loose(by: float, pull: float) -> void:
	if loose:
		return
	loose = true
	_pull = pull
	_drop = by
	_t = 0.0
	while not _todo.is_empty():
		_make(_todo.pop_back())
	_levels_floor(false)
	for s in slabs:
		s.mesh.visible = true
	_shaft.visible = true
	(_shaft.get_child(1) as CollisionShape3D).set_deferred("disabled", false)
	for g: String in ["cut_scars", "cut_slits"]:
		for s: CutSlit in get_tree().get_nodes_in_group(g):
			s.floor_goes()
	_still = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var round_ := CylinderShape3D.new()
	round_.radius = radius + 1.0
	round_.height = THICK
	cs.shape = round_
	cs.position.y = -THICK * 0.5
	Surface.tag(cs, floor_look)
	_still.add_child(cs)
	_still.position.y = -by
	add_child(_still)
	_place()


## It breaks: the pieces go one after the other, from `from` (world) outwards over `over` seconds.
func break_up(from: Vector3, over: float, tumble: float) -> void:
	if broken:
		return
	broken = true
	_t = 0.0
	_tumble = tumble
	if _ring != null:
		_ring.visible = false
	if _still != null:
		_still.queue_free()
		_still = null
	var at := to_local(from) * Vector3(1, 0, 1)
	var farthest := 0.01
	for s in slabs:
		s.goes = _near(s, Vector2(at.x, at.z))
		farthest = maxf(farthest, s.goes)
	for s in slabs:
		s.goes = s.goes / farthest * over
		s.body.position.y = -_drop - s.sits
		(s.body.get_child(0) as CollisionShape3D).disabled = s.goes <= 0.0


# How far a piece is from a place: 0 = it's under it.
func _near(s: Slab, p: Vector2) -> float:
	if Geometry2D.is_point_in_polygon(p, s.way):
		return 0.0
	var best := INF
	for i in s.way.size():
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, s.way[i], s.way[(i + 1) % s.way.size()]).distance_to(p))
	return best


func _physics_process(_delta: float) -> void:
	if not _todo.is_empty():
		_make(_todo.pop_back())
	if broken:
		for s in slabs:
			if _t >= s.goes:
				(s.body.get_child(0) as CollisionShape3D).disabled = true


func _process(delta: float) -> void:
	if not loose:
		return
	_t += delta
	_place()


func _place() -> void:
	for s in slabs:
		var down := minf(0.5 * _pull * _t * _t, _drop + s.sits) if not broken else _drop + s.sits
		var lean := s.leans * clampf(down / maxf(_drop, 0.01), 0.0, 1.0)
		if not broken:
			lean += s.leans * _t * 0.8   # (it gives a little more while it hangs)
		else:
			var t := maxf(_t - s.goes, 0.0)
			down += 0.5 * _pull * s.pulls * t * t
			lean = s.leans * 1.6 + s.turns * _tumble * t * t * 0.9
			if down > depth * 0.9:
				s.mesh.visible = false
				continue
		var about := global_transform * s.middle
		var b := Basis(s.axis, lean)
		s.mesh.global_transform = Transform3D(b, about - b * about + Vector3.DOWN * down)


# The level's own floor: there or not.
func _levels_floor(there: bool) -> void:
	if floor_look == null:
		return
	var arena := FightArena.of(self)
	for n in (arena if arena != null else get_parent()).find_children("*", "Greybox", true, false):
		for c in n.find_children("*", "CollisionShape3D", true, false):
			if c.has_meta(&"surface") and c.get_meta(&"surface") == floor_look:
				(c as CollisionShape3D).set_deferred("disabled", not there)
		for m in n.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).material_override == floor_look.look():
				(m as MeshInstance3D).visible = there
