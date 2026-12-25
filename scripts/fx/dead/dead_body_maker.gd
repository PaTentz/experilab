class_name DeadBodyMaker
extends RefCounted
## Makes a dead body (DeadBody) out of a living one's: every body part your hits could land on (BodyPart) becomes a piece with that shape,
## what has none (a hand, a jaw, a tail) rides on the piece it belongs to, and loose joints hold them together. Works for any body: one with no
## body parts falls as a single piece.

const TRUNK_BENDS := 24.0     ## degrees a joint of the trunk gives, from how it died
const LIMB_BENDS := 80.0
const TWISTS := 25.0

var _b: DeadBody
var _holds := {}    # a leg's or an arm's own mesh -> what it hangs on (under a rig they lie beside each other, not in each other)
var _made := {}     # a mesh -> the piece it ended up in


static func build(b: DeadBody, body: Node3D) -> void:
	var m := DeadBodyMaker.new()
	m._b = b
	m._build(body)


func _build(body: Node3D) -> void:
	for r: Node in body.find_children("*", "FleshRig", true, false):
		for l in (r as FleshRig).limbs:
			_holds[l.upper] = l.root
			_holds[l.lower] = l.upper
			if l.foot != null:
				_holds[l.foot] = l.lower
	var meshes: Array[MeshInstance3D] = []
	for n: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if n.mesh != null and n.is_visible_in_tree() and absf(n.global_basis.determinant()) > 1e-9 and not _left_out(n.name):
			meshes.append(n)
	if meshes.is_empty():
		return
	if not meshes.any(func(m: MeshInstance3D) -> bool: return _shape_of(m) != null):
		_b.first = _new_piece(meshes[0])
		for m in meshes:
			_put_on(m, _b.first)
		_b.first.fit(_b.first.room_of_skins())
	else:
		for m in meshes:
			_piece_of(m, meshes)
	for p in _b.pieces:   # (what an arm or a leg hangs on, all the way in, is trunk: that never comes off a shot)
		if p.limb and p.on != null and not p.on.limb:
			var t := p.on
			while t != null:
				t.trunk = true
				t = t.on
	_b.first.trunk = true
	_b.flesh = _b.look.gore if _b.look.gore != null else PixelLook.own(_b.first.skins[0].get_active_material(0))


func _left_out(called: String) -> bool:
	for pattern in _b.look.leaves_out:
		if called.match(pattern):
			return true
	return false


# What it hangs on: named by its rig, else the first mesh it's in.
func _holder(m: MeshInstance3D, among: Array[MeshInstance3D]) -> MeshInstance3D:
	if _holds.has(m):
		return _holds[m] as MeshInstance3D
	var up := m.get_parent()
	while up != null:
		if up is MeshInstance3D and among.has(up):
			return up as MeshInstance3D
		up = up.get_parent()
	return null


func _shape_of(m: MeshInstance3D) -> CollisionShape3D:
	for c in m.get_children():
		if c is BodyPart:
			for s in c.get_children():
				if s is CollisionShape3D and (s as CollisionShape3D).shape != null:
					return s as CollisionShape3D
	return null


func _piece_of(m: MeshInstance3D, among: Array[MeshInstance3D]) -> DeadPiece:
	if _made.has(m):
		return _made[m]
	var holder := _holder(m, among)
	var on := _piece_of(holder, among) if holder != null else _b.first
	var shape := _shape_of(m)
	if shape == null and on != null:   # (it rides along)
		_put_on(m, on)
		return on
	var p := _new_piece(m)
	p.limb = _holds.has(m)
	_put_on(m, p)
	if shape != null:
		var big := m.global_basis.get_scale().x
		var at := shape.transform
		at.origin *= big
		var s := _bigger(shape.shape, big)
		var h := ShapeMath.half(s)
		p.fit(at * AABB(-h, h * 2.0), s, at)
		p.thick = minf(h.x, minf(h.y, h.z))
	else:
		p.fit(p.room_of_skins())
		p.thick = p.box.get_shortest_axis_size() * 0.5
	if _b.first == null:
		_b.first = p
	elif on != null:
		_b.hang(p, on)
	return p


func _new_piece(m: MeshInstance3D) -> DeadPiece:
	var p := _b.new_piece(String(m.name), m.global_transform.orthonormalized())
	p.made_of = m
	_made[m] = p
	return p


func _put_on(m: MeshInstance3D, p: DeadPiece) -> void:
	var c := MeshInstance3D.new()
	c.mesh = m.mesh
	c.material_override = m.material_override
	for s in m.mesh.get_surface_count():
		c.set_surface_override_material(s, m.get_surface_override_material(s))
	PixelLook.part_of(c, m)
	p.add_child(c)
	c.global_transform = m.global_transform
	c.set_instance_shader_parameter(&"shift", m.get_instance_shader_parameter(&"shift"))
	p.skins.append(c)
	_made[m] = p


# (A rigid body can't be scaled: its shape is made that big.)
static func _bigger(s: Shape3D, k: float) -> Shape3D:
	var out := s.duplicate() as Shape3D
	if out is BoxShape3D:
		(out as BoxShape3D).size *= k
	elif out is SphereShape3D:
		(out as SphereShape3D).radius *= k
	elif out is CapsuleShape3D or out is CylinderShape3D:
		var h: float = out.get("height")
		var r: float = out.get("radius")
		if out is CapsuleShape3D:   # (its height is never less than its two ends)
			(out as CapsuleShape3D).height = maxf(h * k, r * k * 2.0)
		else:
			(out as CylinderShape3D).height = h * k
		out.set("radius", r * k)
	return out
