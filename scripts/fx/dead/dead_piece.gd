class_name DeadPiece
extends RigidBody3D
## One piece of a dead body (DeadBody): the chest, a forearm, half a head. It hangs on the next one by a loose joint until it comes off.

var whole: DeadBody          ## the body it's of
var called := ""             ## the part it's made from ("Chest", "ArmR")
var made_of: MeshInstance3D  ## that part, on the living one (gone with it)
var on: DeadPiece            ## the piece it hangs on (null: it's the first one, or it came off)
var joint: Joint3D           ## what holds it there
var pivot := Vector3.ZERO    ## where (in its own space)
var limb := false            ## an arm or a leg: it swings further than the trunk bends
var thick := 0.2             ## half as wide as it is, metres
var box := AABB()            ## the room it takes (its own space)
var hurt := 0.0              ## damage from shots so far (DeadBodyLook.part_off_damage)
var skins: Array[MeshInstance3D] = []    ## what you see of it: its mesh and what rides on it (a hand on a forearm), insides of cuts
var extras: Array[Node3D] = []   ## torn ends and holes on it
var rest := {}               ## its skins -> where they belong, while something bends them out of there (JackBounces)
var cuts: Array = []         ## the cuts that made it what it is: [the plane, which side of it is left] (the space of its first skin)
var was := Vector3.ZERO      ## how fast it went a step ago
var last := Vector3.INF      ## where its middle was a step ago (INF: not known)
var cutting := false         ## it's being cut right now
var trunk := false           ## what the arms and legs hang on: a shot never takes it off
var go := Vector3.ZERO       ## how fast it goes, and turns, once it's let go (DeadBody.push)
var spin := Vector3.ZERO
var crashed := Vector3.ZERO  ## how fast it went into the wall it just hit
var marked := 0              ## stains it left where it hit something, coming loose
var tipped := 0              ## how often it was tipped over, since it last flew (tips_over)


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	collision_layer = Layers.DEAD
	collision_mask = Layers.SOLID
	continuous_cd = true   # (fast: never through a wall)
	linear_damp = 0.15
	angular_damp = 2.5


## The middle of it (world).
func middle() -> Vector3:
	return global_transform * box.get_center()


## The point of it nearest to `p` (world).
func nearest(p: Vector3) -> Vector3:
	var l := global_transform.affine_inverse() * p
	return global_transform * l.clamp(box.position, box.end)


## `p` moved onto its skin, if it's off it (world).
func on_skin(p: Vector3) -> Vector3:
	for c in get_children():
		if c is CollisionShape3D:
			var cs := c as CollisionShape3D
			var l := cs.global_transform.affine_inverse() * p
			for i in 4:   # (straight in toward its middle: a step at a time, its nearest point isn't always that way)
				var off := ShapeMath.distance(cs.shape, l)
				if off <= 0.01 or off == INF:
					break
				l -= l.normalized() * off
			return cs.global_transform * l
	return p


## Too small to be cut again.
func is_small() -> bool:
	return box.get_longest_axis_size() < 0.45


## Something wide and flat (an empty skin) that came to rest standing on its edge falls over, to the side it leans to.
func tips_over() -> void:
	var size := box.size
	var thin := size.min_axis_index()
	var up := global_basis[thin].normalized()
	if linear_velocity.length() > 2.0 or absf(up.y) > 0.7:
		tipped = 0
	elif tipped < 5 and linear_velocity.length() < 0.6 and angular_velocity.length() < 0.5 and (sleeping or get_contact_count() > 0) \
			and size[thin] < 0.3 * minf(size[(thin + 1) % 3], size[(thin + 2) % 3]):   # (wedged in somewhere, it stays as it is after a few)
		tipped += 1
		sleeping = false
		angular_velocity += up.cross(Vector3.UP if up.y >= 0.0 else Vector3.DOWN).normalized() * 1.5


## Its skins back where they belong.
func unbent() -> void:
	for s: Variant in rest:
		if is_instance_valid(s):
			(s as MeshInstance3D).transform = rest[s]
	rest.clear()


## All that hangs together with it.
func group() -> Array[DeadPiece]:
	var out: Array[DeadPiece] = [self]
	var i := 0
	while i < out.size():
		for p in whole.pieces:
			if not out.has(p) and (p.on == out[i] or out[i].on == p):
				out.append(p)
		i += 1
	return out


## What it collides with and is hit as: a new shape round `room` (its own space).
func fit(room: AABB, shape: Shape3D = null, at := Transform3D.IDENTITY) -> void:
	for c in get_children():
		if c is CollisionShape3D:
			c.free()
	box = room
	var cs := CollisionShape3D.new()
	if shape == null:
		var b := BoxShape3D.new()
		b.size = room.size.max(Vector3.ONE * 0.08)
		shape = b
		at = Transform3D(Basis.IDENTITY, room.get_center())
	cs.shape = shape
	cs.transform = at
	add_child(cs)
	var size := room.size
	mass = clampf(30.0 * sqrt(size.x * size.y * size.z), 1.5, 50.0)


## The room its skins take (its own space).
func room_of_skins() -> AABB:
	var out := AABB()
	for s in skins:
		var a := s.transform * s.mesh.get_aabb()
		out = a if out.size == Vector3.ZERO else out.merge(a)
	return out
