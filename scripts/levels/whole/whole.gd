@tool
@icon("res://assets/editor_icons/piece.svg")
class_name Whole
extends Node3D
## Melts the pieces under it into one surface, like something carved or grown (docs/level_pieces.md, "Whole").
## Put pieces under it, press Bake. Pieces count from the top of the tree to the bottom: each is added, or
## (its `carves` on) cut out of what's there so far. The pieces stay: move one, bake again.
## Floors stay exactly flat, however rough the walls are.
## In the game only the baked surface is used: its Level, or the LevelMover it rides on, takes it
## (anywhere else it builds its own body).

const CHUNK := 12          ## cells along one side of what one thread makes at a time
const PATCH := 24.0        ## metres: one mesh and one solid shape per patch
const FAR := 1.0e5
const SHIFT := Vector3(0.3717, 0.4143, 0.2931)   ## (of a cell: round numbers, like a floor's height, never fall on the grid)

## Melts its pieces into one surface again, and saves it.
@export_tool_button("Bake", "MeshInstance3D") var bake_button: Callable = bake_and_save
## On: solid rock everywhere, and only what its pieces carve is empty. Off: empty, and only its pieces are solid.
@export var rock := true
## How fine it is, metres. Less = sharper edges and more detail, slower to bake and to draw.
@export_range(0.2, 2.0, 0.05) var cell := 0.5
## How softly its pieces run into each other, metres. 0 = hard corners. (A piece can have its own.)
@export_range(0.0, 4.0, 0.05) var blend := 0.8
## How far its walls wander sideways, metres. 0 = straight. Floors stay flat.
@export_range(0.0, 2.0, 0.05) var wander := 0.3
## How long one bend of the walls is, metres. More = slow, wide bends.
@export_range(1.0, 40.0, 0.5) var wander_size := 9.0
## Where it's left open: nothing of its surface is made inside these boxes (its own space). A doorway into
## another Whole next to it, or no roof at all.
@export var openings: Array[AABB] = []
## Show its pieces in the editor instead of what they were baked into.
@export var show_pieces := false:
	set(v):
		show_pieces = v
		_show()
## What it was baked into (made by Bake).
@export var baked: WholeBake:
	set(v):
		baked = v
		_show()
		update_configuration_warnings()

var taken := false   ## (in the game) its surface is part of a level or a mover now
var _fields: Array[Field] = []
var _looks: Array[Surface] = []
var _noise: FastNoiseLite
var _out: Array = []   # (per chunk: what its thread made)
var _chunks: Array[Vector3i] = []
var _view: Node3D
var _looks_soon := false   # (editor: warn_again() is on its way)


func _ready() -> void:
	_show()
	if not Engine.is_editor_hint() and Piece.builds_itself(self):
		var body := StaticBody3D.new()
		body.name = "Body"
		add_child(body)
		add_to(body, Transform3D())


func _get_configuration_warnings() -> PackedStringArray:
	if pieces().is_empty():
		return PackedStringArray(["Nothing to melt: put level pieces under it, then press Bake."])
	if baked == null:
		return PackedStringArray(["It was never baked: press Bake."])
	if baked.made_from != state():
		return PackedStringArray(["Its pieces changed since it was baked, and the game only uses what was baked: press Bake again."])
	return PackedStringArray()


## (Editor) One of its pieces changed: look at its warning again, in a moment (you may still be dragging it).
func warn_again() -> void:
	if _looks_soon or not is_inside_tree():
		return
	_looks_soon = true
	get_tree().create_timer(0.5).timeout.connect(_look_at_warning)   # (not await: that's an error if the level is closed meanwhile)


func _look_at_warning() -> void:
	_looks_soon = false
	update_configuration_warnings()


## Its pieces, in the order they count.
func pieces() -> Array[Piece]:
	var out: Array[Piece] = []
	for n in find_children("*", "Piece", true, false):
		out.append(n as Piece)
	return out


## Its baked surface, solid and drawn, straight onto `body` at `at` in the body's space. `rides`: the
## body moves, so the rock's grain lies on it and not on the world.
func add_to(body: Node3D, at: Transform3D, rides := false) -> void:
	taken = true
	if baked == null:
		push_warning("Whole %s was never baked: baking it now (press its Bake button)" % get_path())
		baked = bake()
	for i in baked.meshes.size():
		body.add_child(Piece.shape_node(baked.shapes[i], at, baked.surfaces[i]))
		var mi := Piece.mesh_node(baked.meshes[i], at, baked.surfaces[i].look())
		body.add_child(mi)
		if rides:
			mi.set_instance_shader_parameter(&"rides", 1.0)


## A number for how its pieces are now (compare with baked.made_from).
func state() -> int:
	var all := [rock, cell, blend, wander, wander_size]
	if not openings.is_empty():
		all.append(openings)
	for p in pieces():
		all.append([_in_whole(p), p.carves, p.joint, p.solid, p.surface.resource_path if p.surface != null else ""])
		for f in p.fields():
			all.append([f.kind, f.xf, f.a, f.b, f.path])
	return hash(var_to_str(all))


func _in_whole(p: Node3D) -> Transform3D:
	var t := p.transform
	var n := p.get_parent()
	while n != null and n != self:
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


# ---------------------------------------------------------------- baking

## Bake it, and save what came out next to the other level models.
func bake_and_save() -> void:
	var t0 := Time.get_ticks_msec()
	var made := bake()
	var scene := owner if owner != null else self
	var path := baked.resource_path if baked != null and baked.resource_path.ends_with(".res") else \
		"res://assets/models/levels/%s_%s.res" % [scene.name.to_snake_case(), name.to_snake_case()]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var err := ResourceSaver.save(made, path, ResourceSaver.FLAG_COMPRESS)
	if err != OK:
		push_error("Whole: could not save %s (%s)" % [path, error_string(err)])
		return
	made.take_over_path(path)
	show_pieces = false
	baked = made
	var tris := 0
	for s in made.shapes:
		@warning_ignore("integer_division")
		tris += s.get_faces().size() / 3
	print("Whole: %s baked in %.1f s, %d triangles" % [path, (Time.get_ticks_msec() - t0) / 1000.0, tris])


## Melt its pieces now.
func bake() -> WholeBake:
	_fields.clear()
	_looks.clear()
	var around := AABB()
	for p in pieces():
		if not p.solid:
			continue
		var at := _in_whole(p)
		var s := p.surface if p.surface != null else Piece.DEFAULT_SURFACE
		if not _looks.has(s):
			_looks.append(s)
		for f in p.fields():
			f.place(at)
			f.carves = p.carves
			f.blend = p.joint if p.joint >= 0.0 else blend
			f.look = _looks.find(s)
			_fields.append(f)
			if f.carves or not rock:
				around = f.box if around.size == Vector3.ZERO else around.merge(f.box)
	return _mesh(around)


## The surface of some fields on their own (a piece's look before it's baked into anything).
static func mesh_of(fields: Array[Field], fine := 0.5) -> ArrayMesh:
	var w := Whole.new()
	w.rock = false
	w.cell = fine
	w.wander = 0.0
	w._looks = [Piece.DEFAULT_SURFACE]
	w._fields = fields
	var around := AABB()
	for f in fields:
		around = f.box if around.size == Vector3.ZERO else around.merge(f.box)
	var made := w._mesh(around, 1.0e6)
	w.free()
	return made.meshes[0] if not made.meshes.is_empty() else ArrayMesh.new()


func _mesh(around: AABB, patch := PATCH) -> WholeBake:
	_noise = FastNoiseLite.new()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0 / wander_size
	_noise.fractal_octaves = 2
	around = around.grow(wander + blend + cell * 2.0)
	var size := cell * CHUNK
	var lo := Vector3i((around.position / size).floor())
	var hi := Vector3i((around.end / size).floor())
	_chunks.clear()
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				_chunks.append(Vector3i(x, y, z))
	_out.clear()
	_out.resize(_chunks.size())
	var task := WorkerThreadPool.add_group_task(_chunk, _chunks.size(), -1, true, "Whole")
	WorkerThreadPool.wait_for_group_task_completion(task)
	return _gather(patch)


# The fields that reach into a box.
func _near(box: AABB) -> Array[Field]:
	var out: Array[Field] = []
	for f in _fields:
		if f.box.grow(f.blend + wander * 1.5 + 0.01).intersects(box):
			out.append(f)
	return out


# How far a point is from the surface (below 0: in the solid).
func _at(p: Vector3, near: Array[Field]) -> float:
	if wander > 0.0:   # (only ever sideways: a floor stays flat)
		p.x += _noise.get_noise_3d(p.x, p.y, p.z) * wander * 1.6
		p.z += _noise.get_noise_3d(p.z + 91.7, p.y + 13.1, p.x - 47.3) * wander * 1.6
	var d := -FAR if rock else FAR
	for f in near:
		var e := f.dist(p)
		var k := f.blend
		if f.carves:
			e = -e
			if k > 0.0 and absf(d - e) < k:
				var h := (k - absf(d - e)) / k
				d = maxf(d, e) + h * h * k * 0.25
			else:
				d = maxf(d, e)
		elif k > 0.0 and absf(d - e) < k:
			var h := (k - absf(d - e)) / k
			d = minf(d, e) - h * h * k * 0.25
		else:
			d = minf(d, e)
	return d


# How near a point of its skin is to where another surface begins, metres.
func _border(p: Vector3, near: Array[Field]) -> float:
	if wander > 0.0:
		p.x += _noise.get_noise_3d(p.x, p.y, p.z) * wander * 1.6
		p.z += _noise.get_noise_3d(p.z + 91.7, p.y + 13.1, p.x - 47.3) * wander * 1.6
	var d := -FAR if rock else FAR
	var out := -1
	var gap := FAR
	for f in near:
		var e := -f.dist(p) if f.carves else f.dist(p)
		var wins := e > d if f.carves else e < d
		if f.look == out:
			if wins:   # (it moved away from the other one by that much)
				gap += absf(e - d)
				d = e
			continue
		gap = absf(d - e) if wins else minf(absf(d - e), gap)
		if wins:
			d = e
			out = f.look
	return gap


# Which surface it's made of at a point of its skin: the last piece that shaped it there.
func _look_at(p: Vector3, near: Array[Field]) -> int:
	if wander > 0.0:
		p.x += _noise.get_noise_3d(p.x, p.y, p.z) * wander * 1.6
		p.z += _noise.get_noise_3d(p.z + 91.7, p.y + 13.1, p.x - 47.3) * wander * 1.6
	var d := -FAR if rock else FAR
	var out := 0
	for f in near:
		var e := f.dist(p)
		if f.carves and -e > d:
			d = -e
			out = f.look
		elif not f.carves and e < d:
			d = e
			out = f.look
	return out


# One chunk, on a thread: a point in every cell the surface goes through, joined to its neighbours.
func _chunk(index: int) -> void:
	var n := CHUNK
	var w := n + 2
	var first := _chunks[index] * n
	var origin := (Vector3(first) + SHIFT) * cell
	var half := cell * (n + 2) * 0.5
	var mid := origin + Vector3.ONE * (cell * n * 0.5)
	var near := _near(AABB(mid - Vector3.ONE * half, Vector3.ONE * half * 2.0))
	if near.is_empty():
		return
	var reach := half * 1.75 * 1.5
	if absf(_at(mid, _near(AABB(mid - Vector3.ONE * reach, Vector3.ONE * reach * 2.0)))) > reach:
		return
	var v := PackedFloat32Array()   # (the distance at every corner, from one before the chunk to one past it)
	v.resize(w * w * w)
	var any_in := false
	var any_out := false
	var i := 0
	for x in w:
		for y in w:
			for z in w:
				var d := _at((Vector3(first.x + x - 1, first.y + y - 1, first.z + z - 1) + SHIFT) * cell, near)   # (the very same numbers as in the chunk next door)
				v[i] = d
				any_in = any_in or d < 0.0
				any_out = any_out or d >= 0.0
				i += 1
	if not any_in or not any_out:
		return
	var pts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var of_cell := PackedInt32Array()
	of_cell.resize(w * w * w)
	of_cell.fill(-1)
	var sx := w * w
	var corners := PackedInt32Array([0, sx, w, sx + w, 1, sx + 1, w + 1, sx + w + 1])
	var c := PackedFloat32Array()
	c.resize(8)
	for x in n + 1:
		for y in n + 1:
			for z in n + 1:
				var at := x * sx + y * w + z
				var inside := 0
				for k in 8:
					c[k] = v[at + corners[k]]
					if c[k] < 0.0:
						inside += 1
				if inside == 0 or inside == 8:
					continue
				var sum := Vector3.ZERO
				var count := 0
				for k in 8:   # (its twelve edges: corner k and the one a step along each way)
					for bit: int in [1, 2, 4]:
						if k & bit or (c[k] < 0.0) == (c[k | bit] < 0.0):
							continue
						var t := c[k] / (c[k] - c[k | bit])
						var q := Vector3(k & 1, (k >> 1) & 1, (k >> 2) & 1)
						if bit == 1:
							q.x = t
						elif bit == 2:
							q.y = t
						else:
							q.z = t
						sum += q
						count += 1
				var p := (Vector3(first.x + x - 1, first.y + y - 1, first.z + z - 1) + SHIFT + sum / count) * cell
				of_cell[at] = pts.size()
				var g := _slope(p, near)
				var off := _at(p, near)
				p -= g * clampf(off, -cell * 0.35, cell * 0.35)   # (onto the surface: corners stay crisper)
				g = _slope(p, near)
				if _looks.size() > 1:   # (near where two surfaces meet: onto that line, so it isn't a saw's edge)
					var gap := _border(p, near)
					if gap < cell * 0.6:
						var one := g.cross(Vector3.UP if absf(g.y) < 0.9 else Vector3.RIGHT).normalized()
						var two := g.cross(one)
						var e := cell * 0.1
						var to := one * (_border(p + one * e, near) - _border(p - one * e, near)) + two * (_border(p + two * e, near) - _border(p - two * e, near))
						to /= 2.0 * e
						if to.length_squared() > 0.04:
							var was := p
							p -= to.normalized() * minf(gap / to.length(), cell * 0.3)
							p -= _slope(p, near) * clampf(_at(p, near), -cell * 0.35, cell * 0.35)
							if absf(_at(p, near)) > cell * 0.06 or p.distance_to(was) > cell * 0.4 or _slope(p, near).dot(g) < 0.8:
								p = was   # (it would stand out of the surface as a thorn: better a small step in the line)
							g = _slope(p, near)
				var dark := 0.0
				for far: float in [0.35, 0.9, 2.0]:
					dark += clampf(1.0 - _at(p + g * far, near) / far, 0.0, 1.0)
				var worn := clampf(1.0 + _at(p - g * 0.5, near) / 0.5, 0.0, 1.0)
				pts.append(p)
				normals.append(g)
				colors.append(Color(clampf(1.0 - dark / 2.4, 0.0, 1.0), worn, clampf(1.0 - _at(p + g * 5.0, near) / 5.0, 0.0, 1.0)))
	var tris := {}   # look -> PackedInt32Array
	for x in range(1, n + 1):
		for y in range(1, n + 1):
			for z in range(1, n + 1):
				var at := x * sx + y * w + z
				var here := v[at] < 0.0
				if here != (v[at + sx] < 0.0):
					_quad(tris, near, pts, of_cell[at], of_cell[at - w], of_cell[at - w - 1], of_cell[at - 1], here)
				if here != (v[at + w] < 0.0):
					_quad(tris, near, pts, of_cell[at], of_cell[at - 1], of_cell[at - 1 - sx], of_cell[at - sx], here)
				if here != (v[at + 1] < 0.0):
					_quad(tris, near, pts, of_cell[at], of_cell[at - sx], of_cell[at - sx - w], of_cell[at - w], here)
	if tris.size() > 1:
		tris = _no_teeth(tris)
	if not tris.is_empty():
		_out[index] = [pts, normals, colors, tris]


func _quad(tris: Dictionary, near: Array[Field], pts: PackedVector3Array, p0: int, p1: int, p2: int, p3: int, here: bool) -> void:
	if p0 < 0 or p1 < 0 or p2 < 0 or p3 < 0:
		return
	if here:   # (which side is empty)
		var t := p1
		p1 = p3
		p3 = t
	if pts[p0].distance_squared_to(pts[p2]) <= pts[p1].distance_squared_to(pts[p3]):
		_tri(tris, near, pts, p0, p1, p2)
		_tri(tris, near, pts, p0, p2, p3)
	else:
		_tri(tris, near, pts, p0, p1, p3)
		_tri(tris, near, pts, p1, p2, p3)


func _tri(tris: Dictionary, near: Array[Field], pts: PackedVector3Array, p0: int, p1: int, p2: int) -> void:
	for o in openings:
		if o.has_point((pts[p0] + pts[p1] + pts[p2]) / 3.0):
			return
	var l := _look_at((pts[p0] + pts[p1] + pts[p2]) / 3.0, near) if _looks.size() > 1 else 0
	var out: PackedInt32Array = tris.get(l, PackedInt32Array())
	out.append_array([p0, p1, p2])
	tris[l] = out


# A triangle that sticks out of its own surface into another one (two of its three neighbours are of that one)
# goes over to it: without this, the line between two surfaces has teeth.
static func _no_teeth(tris: Dictionary) -> Dictionary:
	var all := PackedInt32Array()
	var looks := PackedInt32Array()
	for l: int in tris:
		all.append_array(tris[l])
		@warning_ignore("integer_division")
		for t in (tris[l] as PackedInt32Array).size() / 3:
			looks.append(l)
	var of_edge := {}   # an edge -> the triangles on it
	for i in all.size():
		var a := all[i]
		var b := all[i - 2 if i % 3 == 2 else i + 1]
		var edge := Vector2i(mini(a, b), maxi(a, b))
		if not of_edge.has(edge):
			of_edge[edge] = PackedInt32Array()
		@warning_ignore("integer_division")
		of_edge[edge].append(i / 3)
	var beside: Array[PackedInt32Array] = []
	beside.resize(looks.size())
	for edge: Vector2i in of_edge:
		var on: PackedInt32Array = of_edge[edge]
		if on.size() == 2:
			beside[on[0]].append(on[1])
			beside[on[1]].append(on[0])
	for again in 3:
		var moved := false
		for t in looks.size():
			var b := beside[t]
			for i in b.size():
				var other := looks[b[i]]
				if other != looks[t] and (looks[b[(i + 1) % b.size()]] == other and b.size() > 1):
					looks[t] = other
					moved = true
					break
		if not moved:
			break
	var out := {}
	for t in looks.size():
		var l := looks[t]
		var to: PackedInt32Array = out.get(l, PackedInt32Array())
		to.append_array([all[t * 3], all[t * 3 + 1], all[t * 3 + 2]])
		out[l] = to
	return out


# The way out of the solid at a point.
func _slope(p: Vector3, near: Array[Field]) -> Vector3:
	var e := cell * 0.12
	var q := Vector3(1, -1, -1) * _at(p + Vector3(e, -e, -e), near) + Vector3(-1, -1, 1) * _at(p + Vector3(-e, -e, e), near) \
		+ Vector3(-1, 1, -1) * _at(p + Vector3(-e, e, -e), near) + Vector3(1, 1, 1) * _at(p + Vector3(e, e, e), near)
	return q.normalized() if q.length_squared() > 1e-12 else Vector3.UP


func _gather(patch: float) -> WholeBake:
	var groups := {}   # [patch, look] -> [points, normals, colours, indices]
	for i in _chunks.size():
		if _out[i] == null:
			continue
		var pts: PackedVector3Array = _out[i][0]
		var where := Vector3i((Vector3(_chunks[i]) * (cell * CHUNK) / patch).floor()) if patch < 1.0e5 else Vector3i.ZERO
		for l: int in _out[i][3]:
			var key := [where, l]
			if not groups.has(key):
				groups[key] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
			var g: Array = groups[key]
			var from: PackedInt32Array = _out[i][3][l]
			var moved := {}   # (only the points this surface uses)
			for k in from:
				if not moved.has(k):
					moved[k] = g[0].size()
					g[0].append(pts[k])
					g[1].append(_out[i][1][k])
					g[2].append(_out[i][2][k])
				g[3].append(moved[k])
	var made := WholeBake.new()
	made.made_from = state()
	for key: Array in groups:
		var g: Array = groups[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g[0]
		arrays[Mesh.ARRAY_NORMAL] = g[1]
		arrays[Mesh.ARRAY_COLOR] = g[2]
		arrays[Mesh.ARRAY_INDEX] = g[3]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var faces := PackedVector3Array()
		for k: int in g[3]:
			faces.append(g[0][k])
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		made.meshes.append(mesh)
		made.shapes.append(shape)
		made.surfaces.append(_looks[key[1]])
		made.bounds = mesh.get_aabb() if made.bounds.size == Vector3.ZERO else made.bounds.merge(mesh.get_aabb())
	_out.clear()
	return made


# ---------------------------------------------------------------- in the editor

## (Editor) What it was baked into is on screen, not its pieces.
func shows_baked() -> bool:
	return baked != null and not show_pieces


func _show() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _view != null:
		_view.queue_free()
		_view = null
	for p in pieces():
		p.melted = shows_baked() and p.is_melted_in()
	if not shows_baked():
		return
	_view = Node3D.new()
	add_child(_view, false, Node.INTERNAL_MODE_BACK)
	for i in baked.meshes.size():
		_view.add_child(Piece.mesh_node(baked.meshes[i], Transform3D(), baked.surfaces[i].look()))
