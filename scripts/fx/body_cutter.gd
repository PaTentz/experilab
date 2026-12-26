class_name BodyCutter
extends RefCounted
## Cuts a body in two along a plane and lets the halves fall (Fx.cut_apart). Works on any body made of
## simple closed shapes (boxes, cylinders, capsules, balls: what our enemies are built from): a mesh the
## plane goes through is really cut and its inside closed with a glowing face; the others go whole to
## their side. The body itself is left as it was. A hollow or bent mesh would get a wrong inside.
## The cutting is done on other threads while a copy of the body still stands there (a frame or two: it
## waits for CleanCutLook.wait anyway), so the game never stops for it.

const INSIDE := preload("res://assets/shaders/cut_face.gdshader")
## The cut passes at least this far in from either end of the body (a share of it), or a swing over its
## head would only take a sliver off.
const KEEP_IN := 0.3
const LONGEST := 0.1   ## real seconds the threads get; then it's waited for, however busy the PC is
const AT_ONCE := 3.0   ## milliseconds a frame may spend putting cut bodies together: many killed by one swing take a few frames


## Everything it falls into (in `root`): the upper half and the lower one, each in as many bodies as it has
## parts that don't touch any more (two legs cut off under a core). The list is empty at first: it fills a
## frame or two later, as they're made (never: nothing there to cut).
static func cut(root: Node3D, body: Node3D, blade: BladeCut, look: CleanCutLook, way: Vector3, opacity: float) -> Array[RigidBody3D]:
	var out: Array[RigidBody3D] = []
	var meshes := _meshes_of(body)
	if meshes.is_empty():
		return out
	var plane := through(meshes, blade.plane)
	var inside := ShaderMaterial.new()
	inside.shader = INSIDE
	inside.set_shader_parameter("glow_color", look.color if look.own_color else blade.color)
	inside.set_shader_parameter("inside_color", look.inside_color)
	inside.set_shader_parameter("width", look.glow_width)
	inside.set_shader_parameter("glow", look.glow)

	var work := Work.new()
	root.add_child(work)
	var stand: Array[MeshInstance3D] = []   # (the body as it was, until the halves are there)
	for m in meshes:
		var c := _copy(m, opacity)
		work.add_child(c)
		c.global_transform = m.global_transform
		stand.append(c)
	var cuts := []
	work.starts(_cut_all(stand, plane, look.line * 0.01, cuts), func(waited: float) -> void:
		_come_apart(root, stand, cuts, plane, blade, look, way, opacity, inside, waited, out))
	return out


# Its halves, made of what the threads worked out, and on their way. `waited`: how long it has stood already (game seconds).
static func _come_apart(root: Node3D, stand: Array[MeshInstance3D], cuts: Array, plane: Plane, blade: BladeCut, look: CleanCutLook, way: Vector3,
		opacity: float, inside: ShaderMaterial, waited: float, out: Array[RigidBody3D]) -> void:
	var sides: Array[Array] = [[], []]   # (of CutPart: over the cut, under it)
	for i in stand.size():
		_share(stand[i], plane, sides, inside, opacity, cuts[i])
	var wait := maxf(look.wait - waited, 0.0)
	var down := plane.normal.cross(Vector3.DOWN).cross(plane.normal)   # (downhill along the cut; none if it's flat)
	var slide := (down + blade.travel * 0.6).normalized()
	for side in 2:
		var up := side == 0
		var speed := slide * look.slide_speed * (1.0 if up else -0.15) + plane.normal * look.part_speed * (1.0 if up else -0.4) \
			+ way.normalized() * look.throw_speed
		var turn := plane.normal.cross(slide) * look.tumble * (1.0 if up else -1.0)
		for group: Array in _touching(sides[side]):
			var rb := _fall(root, group, look.gravity)
			_run(rb, speed, turn, look, wait)
			out.append(rb)
	var cool := root.create_tween()
	cool.tween_interval(wait)
	cool.tween_property(inside, "shader_parameter/glow", 0.0, look.cool_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


## A body being cut: it stands there as it was until the threads are done.
class Work extends Node3D:
	static var _frame := -1     ## the frame that last put one together...
	static var _spent := 0.0    ## ...and how long it took over it so far, milliseconds
	var _task := -1
	var _then := Callable()     ## what's done with it (given how long it waited)
	var _since := 0
	var _waited := 0.0

	func starts(task: int, then: Callable) -> void:
		_task = task
		_then = then
		_since = Time.get_ticks_msec()

	func _init() -> void:
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	func _process(delta: float) -> void:
		_waited += delta
		if Time.get_ticks_msec() - _since < LONGEST * 1000.0:
			if _task != -1 and not WorkerThreadPool.is_group_task_completed(_task):
				return
			if _frame == Engine.get_process_frames() and _spent > AT_ONCE:   # (its turn comes next frame)
				return
		_done()
		if _frame != Engine.get_process_frames():
			_frame = Engine.get_process_frames()
			_spent = 0.0
		var began := Time.get_ticks_usec()
		_then.call(_waited)
		_spent += (Time.get_ticks_usec() - began) / 1000.0
		visible = false
		queue_free()
		set_process(false)

	func _exit_tree() -> void:   # (cleared away before it was done)
		_done()

	func _done() -> void:
		if _task != -1:
			WorkerThreadPool.wait_for_group_task_completion(_task)
			_task = -1


## A copy of the whole body in one piece (in `root`), held still until it's launched, as `as_` (a fresh ThrownBody, BurntBody...); null: nothing there.
static func whole(root: Node3D, body: Node3D, gravity: float, opacity: float, as_: RigidBody3D) -> RigidBody3D:
	var parts: Array = []
	for m in _meshes_of(body):
		parts.append(_uncut(m, opacity))
	if parts.is_empty():
		as_.free()
		return null
	return _fall(root, parts, gravity, as_)


## Keeps what cutting or burning this body needs ready, so nothing waits for the graphics card when it dies. (`redrawn_too`: the shapes the comic
## has others for as well. It can be switched off.)
static func warm(body: Node, redrawn_too := false) -> void:
	for n in body.find_children("*", "MeshInstance3D", true, false):
		var mesh := (n as MeshInstance3D).mesh
		if mesh != null and (redrawn_too or not ComicLook.redraws(mesh)):   # (else it's the comic's shape that gets cut)
			points_of(mesh)


## A mesh's points and triangles, read from the graphics card once and kept with it: for each surface
## {v, n, uv, col, idx}. A sculpted one: only its rougher skin. (The comic's shapes have them in their files: tools/comic/drawings/into_game.gd.)
static func points_of(mesh: Mesh) -> Array:
	var shape: Variant = _shape_of(mesh)
	if mesh.has_meta(&"cut_points") and mesh.get_meta(&"cut_shape") == shape:
		return mesh.get_meta(&"cut_points")
	var out := []
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var col: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		if idx.is_empty():
			idx = PackedInt32Array(range(v.size()))
		if n.size() != v.size():
			n.resize(v.size())
		if uv.size() != v.size():
			uv.resize(v.size())
		if mesh.has_meta(&"rough"):   # (a sculpted one: its rougher skin is enough for a body falling apart, and only the points that skin uses)
			var of: PackedInt32Array = mesh.get_meta(&"rough")
			var went := PackedInt32Array()
			went.resize(v.size())
			went.fill(-1)
			var keep := PackedInt32Array()
			idx = of.duplicate()
			for k in of.size():
				if went[of[k]] < 0:
					went[of[k]] = keep.size()
					keep.append(of[k])
				idx[k] = went[of[k]]
			var v2 := PackedVector3Array()
			var n2 := PackedVector3Array()
			var uv2 := PackedVector2Array()
			var col2 := PackedColorArray()
			for i in keep:
				v2.append(v[i])
				n2.append(n[i])
				uv2.append(uv[i])
				if not col.is_empty():
					col2.append(col[i])
			v = v2
			n = n2
			uv = uv2
			col = col2
		out.append({"v": v, "n": n, "uv": uv, "col": col, "idx": idx})
	mesh.set_meta(&"cut_points", out)
	mesh.set_meta(&"cut_shape", shape)
	return out


static var _numbers := {}   # (a kind of simple shape -> the names of its sizes)

# What a box, a ball, a cylinder... is like now: another size is read again (it doesn't say so when it changes). Others never change: 0.
static func _shape_of(mesh: Mesh) -> Variant:
	if not mesh is PrimitiveMesh:
		return 0
	var kind := mesh.get_class()
	if not _numbers.has(kind):
		_numbers[kind] = ClassDB.class_get_property_list(kind, true).filter(func(p: Dictionary) -> bool:
			return p["usage"] & PROPERTY_USAGE_STORAGE and p["type"] != TYPE_OBJECT).map(func(p: Dictionary) -> StringName: return p["name"])
	return _numbers[kind].map(func(n: StringName) -> Variant: return mesh.get(n))


# Every mesh the plane goes through gets cut, all at once on several threads: the task (-1: none to cut). `out` fills
# with what each came to (an empty one: the plane misses it).
static func _cut_all(meshes: Array[MeshInstance3D], plane: Plane, line: float, out: Array) -> int:
	out.resize(meshes.size())
	var todo: Array = []   # (which, its points, the plane in its own space)
	for i in meshes.size():
		out[i] = {}
		if _crosses(meshes[i], plane) == 0:
			todo.append([i, points_of(meshes[i].mesh), meshes[i].global_transform])
	if todo.is_empty():
		return -1
	var work := func(k: int) -> void:
		out[todo[k][0]] = cut_mesh(todo[k][1], todo[k][2], plane, line)
	return WorkerThreadPool.add_group_task(work, todo.size())   # (not a hurried one: drawing waits for those, and would end up doing it)


## A mesh, given by its points (points_of), cut along `plane`: {"sides", "from", "rim"} as slice() says, and "faces": the closed inside of each
## side, with a glowing line `line` metres wide round it (below 0: no inside). `xf`: where the mesh is; the plane and the faces are in the space
## that's in. Nothing of the scene in it: it runs on threads.
static func cut_mesh(points: Array, xf: Transform3D, plane: Plane, line: float) -> Dictionary:
	var made := _made(_cut_points(points, xf.affine_inverse() * plane))
	var ring := _ring(made["rim"], xf, plane) if line >= 0.0 else PackedVector3Array()
	if ring.size() >= 3:
		made["faces"] = [_face(ring, plane.normal, line), _face(ring, -plane.normal, line)]
	return made


# 1: all of it is over the plane, -1: under it, 0: the plane goes through.
static func _crosses(m: MeshInstance3D, plane: Plane) -> int:
	var a := m.mesh.get_aabb()
	var over := 0
	for i in 8:
		over += 1 if plane.is_point_over(m.global_transform * a.get_endpoint(i)) else 0
	return 1 if over == 8 else (-1 if over == 0 else 0)


static func _meshes_of(body: Node3D) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n in body.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh != null and m.is_visible_in_tree() and absf(m.global_basis.determinant()) > 1e-9:
			out.append(m)
	return out


## One part of a half: a mesh (whole or cut), its box to collide with, the inside of its cut.
class CutPart:
	var box: AABB           ## the room it takes (world)
	var nodes: Array[Node3D] = []
	var at: Array[Transform3D] = []   ## where each of them goes (world)

	func add(n: Node3D, xf: Transform3D) -> void:
		nodes.append(n)
		at.append(xf)


# The pieces that still touch each other, group by group.
static func _touching(pieces: Array) -> Array[Array]:
	var groups: Array[Array] = []
	for p: CutPart in pieces:
		var mine: Array = [p]
		for i in range(groups.size() - 1, -1, -1):
			if groups[i].any(func(o: CutPart) -> bool: return o.box.grow(0.02).intersects(p.box)):
				mine.append_array(groups[i])
				groups.remove_at(i)
		groups.append(mine)
	return groups


static func _fall(root: Node3D, group: Array, gravity: float, rb := RigidBody3D.new()) -> RigidBody3D:
	var box: AABB = (group[0] as CutPart).box
	for p: CutPart in group:
		box = box.merge(p.box)
	rb.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	rb.collision_layer = Layers.DEBRIS   # (as the spent shells: nothing walks into them)
	rb.collision_mask = Layers.SOLID
	rb.mass = 5.0
	rb.gravity_scale = gravity
	rb.freeze = true
	root.add_child(rb)
	rb.global_position = box.get_center()
	for p: CutPart in group:
		for i in p.nodes.size():
			rb.add_child(p.nodes[i])
			p.nodes[i].global_transform = p.at[i]
	rb.reset_physics_interpolation()
	return rb


# It hangs there for the wait, then goes; later it fades away.
static func _run(rb: RigidBody3D, speed: Vector3, turn: Vector3, look: CleanCutLook, wait: float) -> void:
	var go := func() -> void:
		rb.freeze = false
		rb.linear_velocity = speed
		rb.angular_velocity = turn
	var tw := rb.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tw.tween_interval(maxf(wait, 0.001))
	tw.tween_callback(go)
	var fade := func(k: float) -> void:
		for n in rb.get_children():
			if n is MeshInstance3D:
				(n as MeshInstance3D).transparency = maxf((n as MeshInstance3D).transparency, k)
	var end := rb.create_tween()
	end.tween_interval(maxf(look.stay_time, look.wait))
	end.tween_method(fade, 0.0, 1.0, maxf(look.fade_out, 0.001))
	end.tween_callback(rb.queue_free)


## `plane` moved, if it has to be, so it goes through the body and not past its end.
static func through(meshes: Array[MeshInstance3D], plane: Plane) -> Plane:
	var e := _ends(meshes, plane)
	var lo: float = lerpf(e[0], e[1], KEEP_IN)
	var hi: float = lerpf(e[1], e[0], KEEP_IN)
	return Plane(plane.normal, clampf(plane.d, lo, hi))


# How far along the plane's normal the body starts and ends (world).
static func _ends(meshes: Array[MeshInstance3D], plane: Plane) -> Array:
	var lo := INF
	var hi := -INF
	for m in meshes:
		var a := m.mesh.get_aabb()
		for i in 8:
			var p := m.global_transform * a.get_endpoint(i)
			lo = minf(lo, plane.normal.dot(p))
			hi = maxf(hi, plane.normal.dot(p))
	return [lo, hi]


# One mesh of the body: to the side it's on, or cut and shared between them.
static func _share(from: MeshInstance3D, plane: Plane, sides: Array[Array], inside: Material, opacity: float, made: Dictionary) -> void:
	if made.is_empty():
		sides[0 if _crosses(from, plane) > 0 else 1].append(_uncut(from, opacity))
		return
	for side in 2:
		var mesh: ArrayMesh = made["sides"][side]
		if mesh.get_surface_count() == 0:
			continue
		var p := _piece(from, mesh, mesh.get_aabb(), opacity)
		for s in mesh.get_surface_count():
			(p.nodes[0] as MeshInstance3D).set_surface_override_material(s, from.get_active_material(made["from"][side][s]))
		PixelLook.part_of(p.nodes[0] as MeshInstance3D, from, made["from"][side])
		if made.has("faces"):
			var f := MeshInstance3D.new()
			f.mesh = made["faces"][side]
			f.material_override = inside
			f.transparency = 1.0 - opacity
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.add(f, Transform3D.IDENTITY)
		sides[side].append(p)


# A mesh as it is, with its own materials.
static func _uncut(from: MeshInstance3D, opacity: float) -> CutPart:
	return _piece(from, from.mesh, from.mesh.get_aabb(), opacity, _copy(from, opacity))


# A mesh of the body again, with its own materials.
static func _copy(from: MeshInstance3D, opacity: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = from.mesh
	m.transparency = 1.0 - opacity
	m.cast_shadow = from.cast_shadow
	m.material_override = from.material_override
	for s in from.mesh.get_surface_count():
		m.set_surface_override_material(s, from.get_surface_override_material(s))
	PixelLook.part_of(m, from)
	return m


static func _piece(from: MeshInstance3D, mesh: Mesh, box: AABB, opacity: float, m := MeshInstance3D.new()) -> CutPart:
	var p := CutPart.new()
	var xf := from.global_transform
	m.mesh = mesh
	m.transparency = 1.0 - opacity
	m.cast_shadow = from.cast_shadow
	p.add(m, xf)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = (box.size * xf.basis.get_scale().abs()).max(Vector3.ONE * 0.06)
	col.shape = shape
	p.add(col, Transform3D(xf.basis.orthonormalized(), xf * box.get_center()))
	p.box = xf * box
	return p


## Cuts `mesh` along `plane` (both in the mesh's own space): {"sides": [over, under] (each an ArrayMesh),
## "from": for each side, which surface of `mesh` each of its surfaces was, "rim": where the cut
## crosses its skin (points, pairs)}.
static func slice(mesh: Mesh, plane: Plane) -> Dictionary:
	return _made(_cut_points(points_of(mesh), plane))


# The two sides of a cut as meshes.
static func _made(cut_: Dictionary) -> Dictionary:
	var sides: Array[ArrayMesh] = [ArrayMesh.new(), ArrayMesh.new()]
	for side in 2:
		var points := []   # (kept with it, as points_of does: one that's cut again isn't read back from the graphics card)
		for a: Array in cut_["arrays"][side]:
			sides[side].add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			points.append({"v": a[Mesh.ARRAY_VERTEX], "n": a[Mesh.ARRAY_NORMAL], "uv": a[Mesh.ARRAY_TEX_UV],
				"col": a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray(), "idx": a[Mesh.ARRAY_INDEX]})
		sides[side].set_meta(&"cut_points", points)
		sides[side].set_meta(&"cut_shape", 0)
	return {"sides": sides, "from": cut_["from"], "rim": cut_["rim"]}


# The cutting itself, with nothing of the scene in it (it runs on threads): {"arrays": for each side, its surfaces,
# "from", "rim"}.
static func _cut_points(surfaces: Array, plane: Plane) -> Dictionary:
	var arrays := [[], []]
	var from := [PackedInt32Array(), PackedInt32Array()]
	var rim := PackedVector3Array()
	for s in surfaces.size():
		var v: PackedVector3Array = surfaces[s]["v"]
		var n: PackedVector3Array = surfaces[s]["n"]
		var uv: PackedVector2Array = surfaces[s]["uv"]
		var col: PackedColorArray = surfaces[s]["col"]
		var idx: PackedInt32Array = surfaces[s]["idx"]
		var dist := PackedFloat32Array()
		dist.resize(v.size())
		for i in v.size():
			dist[i] = plane.distance_to(v[i])
		for side in 2:
			var sg := 1.0 if side == 0 else -1.0
			var pick := PackedInt32Array()   # (its corners: each a point of the mesh, or, below 0, one the cut made)
			var cut_a := PackedInt32Array()
			var cut_b := PackedInt32Array()
			for t in range(0, idx.size() - 2, 3):
				var i0 := idx[t]
				var i1 := idx[t + 1]
				var i2 := idx[t + 2]
				var in0 := dist[i0] * sg >= 0.0
				var in1 := dist[i1] * sg >= 0.0
				var in2 := dist[i2] * sg >= 0.0
				if in0 and in1 and in2:
					pick.append(i0)
					pick.append(i1)
					pick.append(i2)
				elif in0 or in1 or in2:
					var tri := [i0, i1, i2]
					var pv := PackedInt32Array()   # (the part of the triangle on this side: 3 or 4 corners)
					for k in 3:
						var i: int = tri[k]
						var j: int = tri[(k + 1) % 3]
						var here := dist[i] * sg >= 0.0
						if here:
							pv.append(i)
						if here != (dist[j] * sg >= 0.0):
							cut_a.append(i)
							cut_b.append(j)
							pv.append(-cut_a.size())
							if side == 0:
								rim.append(v[i].lerp(v[j], dist[i] / (dist[i] - dist[j])))
					for k in range(1, pv.size() - 1):
						pick.append(pv[0])
						pick.append(pv[k])
						pick.append(pv[k + 1])
			if pick.is_empty():
				continue
			var sv := PackedVector3Array()
			var sn := PackedVector3Array()
			var su := PackedVector2Array()
			var sc := PackedColorArray()
			var si := PackedInt32Array()
			var new_at := PackedInt32Array()   # (where each point of the mesh went)
			new_at.resize(v.size())
			new_at.fill(-1)
			for k in cut_a.size():
				var i := cut_a[k]
				var j := cut_b[k]
				var w := dist[i] / (dist[i] - dist[j])
				sv.append(v[i].lerp(v[j], w))
				sn.append(n[i].lerp(n[j], w))
				su.append(uv[i].lerp(uv[j], w))
				if not col.is_empty():
					sc.append(col[i].lerp(col[j], w))
			for i in pick:
				if i < 0:
					si.append(-i - 1)
					continue
				if new_at[i] < 0:
					new_at[i] = sv.size()
					sv.append(v[i])
					sn.append(n[i])
					su.append(uv[i])
					if not col.is_empty():
						sc.append(col[i])
				si.append(new_at[i])
			var made := []
			made.resize(Mesh.ARRAY_MAX)
			made[Mesh.ARRAY_VERTEX] = sv
			made[Mesh.ARRAY_NORMAL] = sn
			made[Mesh.ARRAY_TEX_UV] = su
			if not col.is_empty():
				made[Mesh.ARRAY_COLOR] = sc
			made[Mesh.ARRAY_INDEX] = si
			arrays[side].append(made)
			from[side].append(s)
	return {"arrays": arrays, "from": from, "rim": rim}


# Where a cut crosses the skin, in order round it (world).
static func _ring(rim: PackedVector3Array, xf: Transform3D, plane: Plane) -> PackedVector3Array:
	var ring := PackedVector3Array()
	if rim.size() < 3:
		return ring
	var mid := Vector3.ZERO
	for p in rim:
		mid += xf * p / rim.size()
	var x := plane.normal.cross(Vector3.RIGHT if absf(plane.normal.x) < 0.9 else Vector3.UP).normalized()
	var y := plane.normal.cross(x)
	var by_angle: Array = []
	for p in rim:
		var w := xf * p
		by_angle.append([atan2((w - mid).dot(y), (w - mid).dot(x)), w])
	if by_angle.size() > 400:   # (sculpted meat, cut through folds and hollows: only how far out it goes each way)
		var out := {}
		for e: Array in by_angle:
			var k := floori((float(e[0]) + PI) / TAU * 72.0)
			if not out.has(k) or (e[1] as Vector3).distance_squared_to(mid) > (out[k][1] as Vector3).distance_squared_to(mid):
				out[k] = e
		by_angle = out.values()
	by_angle.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for e: Array in by_angle:
		if ring.is_empty() or ring[-1].distance_to(e[1]) > 0.0005:
			ring.append(e[1])
	if ring.size() > 1 and ring[0].distance_to(ring[-1]) <= 0.0005:
		ring.resize(ring.size() - 1)
	return ring


# The closed inside of a cut (world): a fan from its middle out to the skin, and the glowing line round
# the outside, `line` metres up the skin toward `own` (its own side of the cut). UV.x: 0 in the middle,
# 1 at the skin.
static func _face(ring: PackedVector3Array, own: Vector3, line: float) -> ArrayMesh:
	var mid := Vector3.ZERO
	for p in ring:
		mid += p / ring.size()
	var v := PackedVector3Array()
	var u := PackedVector2Array()
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		v.append_array([mid, a, b])
		u.append_array([Vector2.ZERO, Vector2.RIGHT, Vector2.RIGHT])
		if line > 0.0:
			var a1 := a + (a - mid).normalized() * 0.006   # (just off the skin, or they'd flicker into each other)
			var b1 := b + (b - mid).normalized() * 0.006
			v.append_array([a1, b1, b1 + own * line, a1, b1 + own * line, a1 + own * line])
			for k in 6:
				u.append(Vector2.RIGHT)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = u
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var none := PackedVector3Array()
	none.resize(v.size())
	m.set_meta(&"cut_points", [{"v": v, "n": none, "uv": u, "col": PackedColorArray(), "idx": PackedInt32Array(range(v.size()))}])   # (as in _made)
	m.set_meta(&"cut_shape", 0)
	return m
