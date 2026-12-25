class_name DeadCut
extends RefCounted
## Your blade going through a dead body: every piece in its way is really cut in two, the insides closed with meat and bone. The cutting is done
## on other threads (as BodyCutter does); go_on() puts the halves in their place, from a step or two later on.

const INSIDE := preload("res://assets/shaders/cut_meat.gdshader")
const AT_ONCE := 2.0   ## milliseconds a step may spend putting halves in their place: many bodies cut by one swing take a few steps

static var _step := -1      # the step that last put some there...
static var _spent := 0.0    # ...and how long it took over it so far, milliseconds

var plane: Plane         ## world, where it went through
var _b: DeadBody
var _cut: BladeCut
var _push := Vector3.ZERO
var _apart := 1.0        # how fast its halves come away from each other, how much they turn over (m/s)
var _tumble := 0.0
var _pieces: Array[DeadPiece] = []
var _planes: Array[Plane] = []       # the cut in each piece's own space
var _kills := false
var _todo: Array = []                # [which piece, which of its skins, its points, where it is in the piece, does it get a closed inside]
var _out: Array = []
var _task := -1
var _inside: ShaderMaterial          # what all its halves are closed with
var _next := 0                       # the piece whose turn it is


## Starts cutting `pieces` along `plane_` (world). `push`: what the halves get on top of coming apart. `kills`: it's the cut that killed it, so it
## goes by its Sword kill (CleanCutLook); any later one by its Dead body. Null: it goes through none of them.
static func start(b: DeadBody, pieces: Array[DeadPiece], plane_: Plane, cut: BladeCut, push: Vector3, kills: bool) -> DeadCut:
	var c := DeadCut.new()
	c._b = b
	c._cut = cut
	c._push = push
	c._kills = kills
	c._apart = b.dies.cut.part_speed if kills else b.look.cut_part_speed
	c._tumble = b.dies.cut.tumble if kills else b.look.cut_tumble
	var line := b.dies.cut.line * 0.01 if kills else 0.0
	c.plane = plane_
	for p in pieces:
		if p.cutting or p.is_small():
			continue
		p.unbent()
		var own := p.global_transform.affine_inverse() * plane_
		var before := c._todo.size()
		for i in p.skins.size():
			var s := p.skins[i]
			if _crosses(s.transform * s.mesh.get_aabb(), own) == 0:
				c._todo.append([c._pieces.size(), i, BodyCutter.points_of(s.mesh), s.transform, not s.has_meta(&"inside"), own])
		if c._todo.size() > before:
			p.cutting = true
			c._pieces.append(p)
			c._planes.append(own)
	if c._todo.is_empty():
		return null
	c._out.resize(c._todo.size())
	c._task = WorkerThreadPool.add_group_task(func(k: int) -> void:
		var t: Array = c._todo[k]
		c._out[k] = BodyCutter.cut_mesh(t[2], t[3], t[5], line if t[4] else -1.0), c._todo.size())
	return c


func is_ready() -> bool:
	return _task == -1 or WorkerThreadPool.is_group_task_completed(_task)


## Its body is cleared away: it only waits for the threads.
func give_up() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1


## Its halves come apart, as many as this step has time for. True: that was the last of them.
func go_on() -> bool:
	if _step != Engine.get_physics_frames():
		_step = Engine.get_physics_frames()
		_spent = 0.0
	if _inside == null:
		give_up()
		_inside = _made_inside()
	while _next < _pieces.size():
		if _spent > AT_ONCE:
			return false
		var began := Time.get_ticks_usec()
		var p := _pieces[_next]
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			p.cutting = false
			_part(p, _next, _inside)
		_next += 1
		_spent += (Time.get_ticks_usec() - began) / 1000.0
	return true


func _made_inside() -> ShaderMaterial:
	var inside := ShaderMaterial.new()
	inside.shader = INSIDE
	var cools := _b.look.cut_cool_time
	if _kills:
		var look := _b.dies.cut
		inside.set_shader_parameter(&"glow_color", look.color if look.own_color else _cut.color)
		inside.set_shader_parameter(&"width", look.glow_width)
		inside.set_shader_parameter(&"glow", look.glow)
		inside.set_shader_parameter(&"inside_color", look.inside_color)
		cools = look.cool_time
	else:
		inside.set_shader_parameter(&"glow_color", _b.look.cut_glow_color)
		inside.set_shader_parameter(&"glow", _b.look.cut_glow)
		inside.set_shader_parameter(&"inside_color", _b.look.inside_color)
	_b.create_tween().tween_property(inside, "shader_parameter/glow", 0.0, cools).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	return inside


# One piece becomes two: it stays the half its joint is on, the other half is a new piece that comes off with whatever hangs on that half.
func _part(p: DeadPiece, which: int, inside: Material) -> void:
	var own := _planes[which]
	var made := {}
	for k in _todo.size():
		if _todo[k][0] == which:
			made[_todo[k][1]] = _out[k]
	var halves: Array[Array] = [[], []]   # (over the cut, under it: the skins of each)
	for i in p.skins.size():
		var s := p.skins[i]
		if not made.has(i):
			halves[0 if own.is_point_over(s.transform * s.mesh.get_aabb().get_center()) else 1].append(s)
			continue
		var m: Dictionary = made[i]
		for side in 2:
			var mesh: ArrayMesh = m["sides"][side]
			if mesh.get_surface_count() == 0:
				continue
			var half := MeshInstance3D.new()
			half.mesh = mesh
			half.transform = s.transform
			half.material_override = s.material_override
			for f in mesh.get_surface_count():
				half.set_surface_override_material(f, s.get_active_material(m["from"][side][f]))
			PixelLook.part_of(half, s, m["from"][side])
			half.set_instance_shader_parameter(&"shift", s.get_instance_shader_parameter(&"shift"))
			if s.has_meta(&"inside"):
				half.set_meta(&"inside", true)
			halves[side].append(half)
			if m.has("faces"):
				var face := MeshInstance3D.new()
				face.mesh = m["faces"][side]   # (in the piece's space)
				face.material_override = inside
				face.set_meta(&"inside", true)
				halves[side].append(face)
	if halves[0].is_empty() or halves[1].is_empty():
		for h: MeshInstance3D in halves[0] + halves[1]:
			if h.get_parent() == null:
				h.free()
		return
	var stays := 0 if own.is_point_over(p.pivot) else 1
	var n := _b.new_piece(p.called, p.global_transform)
	n.limb = p.limb
	n.trunk = p.trunk
	n.thick = p.thick
	n.linear_velocity = p.linear_velocity
	n.angular_velocity = p.angular_velocity
	n.go = p.go   # (still held: how fast it goes once it's let go)
	n.spin = p.spin
	n.pivot = own.project(p.box.get_center())
	var first := p.skins[0]
	var in_first := first.transform.affine_inverse() * own
	var cut_first: bool = made.has(0)
	for s in p.skins:
		p.remove_child(s)
	var gone := p.skins
	p.skins = _wear(p, halves[stays])
	n.skins = _wear(n, halves[1 - stays])
	for s in gone:
		if s.get_parent() == null:
			s.free()
	n.cuts = p.cuts.duplicate()
	if cut_first:
		p.cuts.append([in_first, stays])
		n.cuts.append([in_first, 1 - stays])
	for e: Node3D in p.extras.duplicate():
		if (0 if own.is_point_over(e.position) else 1) != stays:
			p.extras.erase(e)
			e.reparent(n, false)
			n.extras.append(e)
	p.fit(p.room_of_skins())
	n.fit(n.room_of_skins())
	for c in _b.pieces:
		if c.on == p and (0 if own.is_point_over(p.to_local(c.to_global(c.pivot))) else 1) != stays:
			_b.hang(c, n, c.pivot)
	var out := p.global_basis * own.normal
	_b.push(p, out * (1.0 if stays == 0 else -1.0) * _apart + _push * 0.4, Vector3.ZERO)
	_b.push(n, out * (-1.0 if stays == 0 else 1.0) * _apart + _push, _cut.travel.cross(out) * _tumble)
	_b.bleeds_from(p, own.project(p.box.get_center()), own.normal * (-1.0 if stays == 0 else 1.0))
	_b.bleeds_from(n, own.project(n.box.get_center()), own.normal * (1.0 if stays == 0 else -1.0))


static func _wear(p: DeadPiece, some: Array) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for s: MeshInstance3D in some:
		p.add_child(s)
		out.append(s)
	return out


# 1: all of `a` is over the plane, -1: under it, 0: it goes through.
static func _crosses(a: AABB, plane_: Plane) -> int:
	var over := 0
	for i in 8:
		over += 1 if plane_.is_point_over(a.get_endpoint(i)) else 0
	return 1 if over == 8 else (-1 if over == 0 else 0)


## `mesh`'s points with `cuts` done to it again (DeadPiece.cuts): what's left of it. For a body that opens up after it was cut.
static func again(points: Array, cuts: Array) -> ArrayMesh:
	var mesh: ArrayMesh = null
	for c: Array in cuts:
		mesh = BodyCutter.cut_mesh(points, Transform3D.IDENTITY, c[0], -1.0)["sides"][c[1]]
		points = mesh.get_meta(&"cut_points")
	return mesh
