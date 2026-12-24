class_name LooseFloor
extends Node3D
## A round hall's floor that can be cut out in one piece and go down with you on it (LastAct): put it in an arena at the middle of the floor, its
## top at the same height. The level's own floor (the part made of `floor_look`) is what you stand on until then; this takes its place as it
## comes loose: the round piece, the rim that stays at the wall, and under it a shaft going down.

const THICK := 2.0          ## metres the piece is thick
const CRACK := 0.12         ## metres between it and the rim
const ROUND := 128          ## corners round its edge
const GAINS := 12.0         ## how much faster it goes every second as it falls, metres a second
const SHAFT_ROUND := 96     ## corners round the shaft
const GASH_ROUND := 200     ## ...and round the cut
const GASH_HALF := 0.85     ## half of how wide the cut is drawn, metres
const GASH_SHADER := preload("res://assets/shaders/cut_slit.gdshader")

## How far it is from the middle to the wall, metres.
@export var radius := 32.0
## How far from the middle it's cut out, metres.
@export var cut_radius := 30.0
## How deep the shaft under it goes, metres.
@export var depth := 110.0
## What the level's floor is made of: its solid part with this surface is the one that goes.
@export var floor_look: Surface
## What the shaft is made of.
@export var wall_look: Surface

var loose := false                  ## it dropped, and hangs
var falling := false                ## it goes down
var speed := 0.0                    ## how fast, metres a second

var _piece: StaticBody3D            # (what goes down...)
var _rim: StaticBody3D              # (...what stays at the wall...)
var _shaft: StaticBody3D            # (...and the hole under it)
var _ring: MeshInstance3D           # (the cut)
var _scars: Array[MeshInstance3D] = []   # (what the fight cut into it, going down with it)
var _drop := 0.0                    # (how far it drops before it hangs, metres)
var _noise := FastNoiseLite.new()   # (how rough the shaft is)


## The one of this arena, or null.
static func of(arena: Node) -> LooseFloor:
	if arena == null:
		return null
	for n in arena.find_children("*", "LooseFloor", true, false):
		return n as LooseFloor
	return null


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_noise.frequency = 0.23
	_piece = solid(self, 0.0, cut_radius - CRACK, floor_look)
	_piece.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	_rim = solid(self, cut_radius, radius + 0.6, floor_look)
	_make_shaft()
	for b: StaticBody3D in [_piece, _rim, _shaft]:
		_there(b, false)


# There or not: what you see and what you stand on.
static func _there(b: StaticBody3D, on: bool) -> void:
	b.visible = on
	for c in b.find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).set_deferred("disabled", not on)


# ---------------------------------------------------------------- what it's made of

## A round piece of floor (or a ring of it: `from` metres from the middle), its top at the height of `by`, under which it's put: what you see and
## what you stand on.
static func solid(by: Node3D, from: float, to: float, look: Surface) -> StaticBody3D:
	var mesh := round_mesh(by.global_position, from, to)
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	if from <= 0.0:
		var flat := CylinderShape3D.new()
		flat.radius = to
		flat.height = THICK
		cs.shape = flat
		cs.position.y = -THICK * 0.5
	else:
		cs.shape = mesh.create_trimesh_shape()
		cs.position = -by.global_position
	Surface.tag(cs, look)
	b.add_child(cs)
	by.add_child(b)
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = look.look() if look != null else null
	m.set_instance_shader_parameter(&"rides", 1.0)   # (its look goes with it: it's laid by where its points are, and those are the world's)
	b.add_child(m)
	m.global_transform = Transform3D.IDENTITY
	return b


## The mesh of one, its points where they are in the world (`mid`: the middle of its top): the top as the level's floor is, the edge broken stone.
static func round_mesh(mid: Vector3, from: float, to: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rough := FastNoiseLite.new()
	rough.frequency = 0.23
	var at := func(i: int, r: float, y: float) -> Vector3: return mid + Vector3(sin(i * TAU / ROUND), 0, cos(i * TAU / ROUND)) * r + Vector3.UP * y
	for i in ROUND:
		st.set_color(Color(1, 0, 0))   # (open, not worn: as the level's floor is baked)
		_tri(st, at.call(i, from, 0.0), at.call(i, to, 0.0), at.call(i + 1, to, 0.0), Vector3.UP)
		if from > 0.0:
			_tri(st, at.call(i, from, 0.0), at.call(i + 1, to, 0.0), at.call(i + 1, from, 0.0), Vector3.UP)
	for side: Array in ([[to, 1.0], [from, -1.0]] if from > 0.0 else [[to, 1.0]]):
		var rows := [[0.0, 0.0], [-0.25, 0.10], [-0.9, 0.45], [-THICK, 0.35]]   # (how deep, how rough)
		var edge := func(i: int, row: Array) -> Vector3:
			var a := float(i % ROUND)
			return at.call(i, float(side[0]) - float(side[1]) * absf(rough.get_noise_2d(a * 9.0, float(row[0]) * 30.0)) * float(row[1]) * 2.0, row[0])
		for r in rows.size() - 1:
			for i in ROUND:
				var out: Vector3 = (at.call(i, 1.0, 0.0) - mid) * float(side[1])
				st.set_color(Color(0.8, 0.75 if r == 0 else 0.15, 0.2))
				_tri(st, edge.call(i, rows[r]), edge.call(i + 1, rows[r]), edge.call(i + 1, rows[r + 1]), out)
				_tri(st, edge.call(i, rows[r]), edge.call(i + 1, rows[r + 1]), edge.call(i, rows[r + 1]), out)
	return st.commit()


# A triangle seen from the side `out` points to.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	var n := (c - a).cross(b - a).normalized()
	if n.dot(out) < 0.0:
		n = -n
		var t := b
		b = c
		c = t
	for v: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.add_vertex(v)


# The shaft: a rough round wall from under the rim down.
func _make_shaft() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := maxi(2, ceili(depth / 3.0))
	for r in rows + 1:
		var y := -THICK * 0.8 - r * depth / rows
		for i in SHAFT_ROUND + 1:
			var a := (i % SHAFT_ROUND) * TAU / SHAFT_ROUND
			var at := Vector3(sin(a), 0, cos(a))
			var groove := absf(_noise.get_noise_2d(cos(a) * 90.0, sin(a) * 90.0)) + absf(_noise.get_noise_3d(at.x * 60.0, y * 1.2, at.z * 60.0)) * 0.7
			st.set_color(Color(0.85, 0.1, 0.1))
			st.add_vertex(at * (cut_radius + 0.1 + groove * 1.2) + Vector3.UP * y)
	for r in rows:
		for i in SHAFT_ROUND:
			var a := r * (SHAFT_ROUND + 1) + i
			for k: int in [a, a + SHAFT_ROUND + 1, a + 1, a + 1, a + SHAFT_ROUND + 1, a + SHAFT_ROUND + 2]:
				st.add_index(k)
	st.generate_normals()
	var mesh := st.commit()
	_shaft = StaticBody3D.new()
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = wall_look.look() if wall_look != null else null
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shaft.add_child(m)
	var cs := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	Surface.tag(cs, wall_look)
	_shaft.add_child(cs)
	_shaft.add_child(_black_under())
	add_child(_shaft)


# No sky under it: it ends in black.
func _black_under() -> MeshInstance3D:
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.disable_fog = true
	black.albedo_color = Color.BLACK
	var lid := PlaneMesh.new()
	lid.size = Vector2.ONE * (radius + 4.0) * 2.0
	lid.material = black
	var m := MeshInstance3D.new()
	m.mesh = lid
	m.position.y = -depth
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


# ---------------------------------------------------------------- what happens to it

## Cut so far: `far` radians from `from` on (the way it's going, seen from above: to the left along the wall).
func cut(from: float, far: float) -> void:
	if _ring == null:
		_ring = MeshInstance3D.new()
		_ring.mesh = _gash(from)
		var look := ShaderMaterial.new()
		look.shader = GASH_SHADER
		_ring.material_override = look
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ring)
		_ring.set_instance_shader_parameter(&"heat", 0.0)   # (black: nothing in it hurts)
		_ring.set_instance_shader_parameter(&"fill", 0.0)
		_ring.set_instance_shader_parameter(&"half_wide", 0.9)
		_ring.set_instance_shader_parameter(&"gash", 0.2)
	_ring.set_instance_shader_parameter(&"ends_at", far * cut_radius)


# The cut all the way round, from `from` on (its shader shows it as far as it's cut).
func _gash(from: float) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ids := PackedInt32Array()
	for i in GASH_ROUND + 1:
		var a := i * (TAU * 1.03) / GASH_ROUND
		for k in 2:
			var side := GASH_HALF if k == 1 else -GASH_HALF
			var r := cut_radius + side
			verts.append(Vector3(sin(from + a), 0, cos(from + a)) * r + Vector3.UP * 0.035)
			norms.append(Vector3.UP)
			uvs.append(Vector2(side, a * cut_radius))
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


## It comes loose: down by `by` metres, and there it hangs.
func come_loose(by: float) -> void:
	if loose:
		return
	loose = true
	_drop = by
	_levels_floor(false)
	for b: StaticBody3D in [_piece, _rim, _shaft]:
		_there(b, true)
	Fx.blood.floor_goes(_piece, cut_radius)
	for m in take_scars():
		_piece.add_child(m)
		m.global_transform = Transform3D.IDENTITY
		_scars.append(m)


## Down it goes, all of it.
func falls() -> void:
	falling = true
	if _ring != null:
		_ring.visible = false


## This tick of it: how many metres it went down (what stands on it goes with it: LastAct). It gets no faster than `most`.
func moves(delta: float, most: float) -> float:
	if not loose:
		return 0.0
	speed = minf(speed + GAINS * delta, most)
	var by := speed * delta
	if not falling:
		by = minf(by, _drop + _piece.position.y)
		if by <= 0.0:
			speed = 0.0
			return 0.0
	_piece.position.y -= by
	_piece.force_update_transform()
	return by


## The middle of its top, now.
func top() -> Vector3:
	return _piece.global_position


## The scars the fight cut into it, to take along where it goes (their points are the world's, where it lay).
func take_scars() -> Array[MeshInstance3D]:
	if not _scars.is_empty():
		for m in _scars:
			m.get_parent().remove_child(m)
		var had := _scars
		_scars = []
		return had
	var out: Array[MeshInstance3D] = []
	for s: CutSlit in get_tree().get_nodes_in_group("cut_scars") + get_tree().get_nodes_in_group("cut_slits"):
		var m := s.floor_goes(global_position, cut_radius)
		if m != null:
			out.append(m)
	return out


# The level's own floor: there or not.
func _levels_floor(there: bool) -> void:
	if floor_look == null:
		return
	var arena := FightArena.of(self)
	var found := false
	for n in (arena if arena != null else get_parent()).find_children("*", "Level", true, false):
		for c in n.find_children("*", "CollisionShape3D", true, false):
			if c.has_meta(&"surface") and c.get_meta(&"surface") == floor_look:
				(c as CollisionShape3D).set_deferred("disabled", not there)
				found = true
		for m in n.find_children("*", "MeshInstance3D", true, false):
			if PixelLook.own((m as MeshInstance3D).material_override) == floor_look.look():
				(m as MeshInstance3D).visible = there
	if not found:
		push_warning("%s: no floor of the level is made of %s (floor_look): you go on standing on it as it falls" % [get_path(), floor_look.resource_path.get_file()])
