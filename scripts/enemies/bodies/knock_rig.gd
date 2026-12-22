@icon("res://assets/editor_icons/enemy_part.svg")
class_name KnockRig
extends Node3D
## Knock's body: a rotten door in a surface, the black sky behind it, and an arm with five elbows that comes out of there
## and finds its own way to where its hand should be. Dead, the door slams on the arm, and there was never anything
## behind it.

## How far it opens, degrees.
@export_range(10.0, 170.0, 1.0) var opens_to := 118.0
## How much the arm moves about by itself.
@export_range(0.0, 1.0, 0.05) var restless := 0.35
@export_group("Its breath")
## Dust flies into the open door. Off = you only feel it pull.
@export var dust := true
@export_group("Its death")
## The door slams on its arm and cuts it off; it lies there in lengths. Off = no arm is left.
@export var loses_arm := true
## The door falls out of the wall. Off = it's just gone.
@export var falls_out := true
## Seconds what's left lies there.
@export_range(0.2, 30.0, 0.1) var lies_for := 4.0
## The sound of the wood and the arm hitting the floor.
@export var thud: SoundDef

const LENGTHS := 6
const HAND := 0.8
const SHOULDER := Vector3(0.15, 1.65, 0.45)
const INSIDE := 7.5      ## the whole arm is this far behind the door when it's in (metres, at size 1)

var open := 0.0          ## 0 = shut, 1 = as far as it goes
var reach := 0.0         ## 0 = the arm is in there, 1 = out
var glow := 0.0          ## the light under the door
var rattle := 0.0        ## it was knocked on: it jumps (it calms down by itself)
var pinched := 0.0       ## 0..1: the door is shut on its arm
var breath := 0.0        ## 0..1: it breathes in
var frame := Transform3D.IDENTITY   ## where the door stands, when it has no fighter
var out := 1.0                      ## ...and how far out of the surface it is
var tip := Vector3.INF              ## where its hand goes (the world); INF = it waves about in front of the door
var joints := PackedVector3Array()  ## the arm, in the world: where it comes from, its elbows, its wrist, its fingertips

var _f: Fighter
var _mover: DoorMover
var _arm: Array[Node3D] = []
var _hand: Node3D
var _leaf: Node3D
var _room: MeshInstance3D
var _under: Node3D
var _light: OmniLight3D
var _dust: GPUParticles3D
var _bright := 1.0
var _t := randf() * 30.0


func _ready() -> void:
	var p := get_parent()
	while p != null and not p is Fighter:
		p = p.get_parent()
	_f = p as Fighter
	if _f != null:
		_mover = _f.get_node_or_null("Mover") as DoorMover
		_f.died.connect(fall)
	_leaf = get_node("Leaf")
	_room = get_node("Room")
	_light = get_node("Light")
	_under = get_node_or_null("Under")
	_dust = get_node_or_null("Dust")
	_bright = _light.light_energy
	if _f == null and frame == Transform3D.IDENTITY:   # (only put somewhere to look at)
		frame = (p if p != null else get_parent() as Node3D).global_transform
	for i in LENGTHS:
		_arm.append(get_node("Arm%d" % (i + 1)))
	_hand = get_node("Hand")
	joints.resize(LENGTHS + 2)
	_process(0.0)


func size_now() -> float:
	return _f.size if _f != null else frame.basis.get_scale().x


func _process(delta: float) -> void:
	if _f != null and _f.situation == &"dead":
		return
	_t += delta
	if _mover != null:
		frame = Transform3D(_mover.frame.basis.orthonormalized().scaled(Vector3.ONE * _f.size), _mover.frame.origin)
		out = _mover.out if _mover.here else 0.0
	visible = out > 0.01
	if not visible:
		if _dust != null:
			_dust.emitting = false
		reach = 0.0 if _f == null else reach
		return
	rattle = move_toward(rattle, 0.0, delta * 5.0)
	var shake := Vector3(sin(_t * 97.0), sin(_t * 83.0), 0.0) * 0.035 * rattle
	var at := frame * Transform3D(Basis(Vector3.BACK, sin(_t * 71.0) * 0.012 * rattle), shake + Vector3(0.0, 0.0, (1.0 - out) * 1.1))
	global_transform = at
	var ajar := deg_to_rad(opens_to) * open * (1.0 + sin(_t * 0.7) * 0.015) + pinched * (0.16 + 0.03 * sin(_t * 31.0)) - 0.03 * rattle * absf(sin(_t * 60.0))
	_leaf.rotation.y = maxf(ajar, 0.0)
	_light.light_energy = _bright * (glow * 0.5 + open * 1.3 + pinched * 0.4) * (1.0 + 0.6 * rattle) * out
	_light.visible = _light.light_energy > 0.02
	if _under != null:
		_under.visible = glow > 0.02 and open < 0.3
		for c in _under.get_children():
			(c as GeometryInstance3D).set_instance_shader_parameter(&"lit", glow * (0.6 + 1.6 * rattle))
	if _dust != null:
		_dust.emitting = dust and breath > 0.1
	_move_arm(delta)


func _move_arm(delta: float) -> void:
	var k := frame.basis.get_scale().x
	var shown := reach > 0.02
	if not shown:
		for a in _arm:
			a.visible = false
		_hand.visible = false
		joints[0] = Vector3.INF
		return
	var root := global_transform * Vector3(SHOULDER.x - 0.75 * pinched, SHOULDER.y - 0.3 * pinched, lerpf(INSIDE, SHOULDER.z, smoothstep(0.0, 1.0, reach)))
	if joints[0] == Vector3.INF:   # (it was in there: folded up behind the door)
		for i in joints.size():
			joints[i] = root + global_basis * Vector3(0.22 * (1 if i % 2 == 0 else -1), 0.1 * sin(i * 2.0), -0.95 * i)
	var want := tip
	if want == Vector3.INF:
		want = global_transform * Vector3(0.9 + 0.8 * sin(_t * 1.1), 1.5 + 0.7 * sin(_t * 1.7), -2.6 - 0.8 * sin(_t * 0.8))
	if pinched > 0.0:   # (stuck: it scratches at the floor and the frame to get back in)
		want = want.lerp(global_transform * Vector3(1.0 + 0.7 * sin(_t * 9.0), 0.5 + 0.45 * sin(_t * 13.0), -2.0 - 0.6 * sin(_t * 11.0)), pinched)
	want += (frame.basis.x * sin(_t * 2.3) + frame.basis.y * sin(_t * 3.1)) * 0.18 * restless
	if reach < 1.0:
		want = joints[joints.size() - 1].lerp(want, smoothstep(0.1, 1.0, reach))
	var inv := global_transform.affine_inverse()
	for i in range(1, LENGTHS + 1):   # (its elbows stick out, each the other way)
		var side := 1.0 if i % 2 == 0 else -1.0
		joints[i] += (frame.basis.x * side * cos(_t * 0.9 + i) + frame.basis.y * side * (0.8 if tip == Vector3.INF else 0.12)) * 0.35 * minf(delta * 6.0, 1.0)
	for n in 4:
		joints[joints.size() - 1] = want
		for i in range(LENGTHS, -1, -1):
			joints[i] = joints[i + 1] + _way(joints[i] - joints[i + 1]) * _long(i) * k
		joints[0] = root
		if tip != Vector3.INF and reach >= 1.0:   # (swung: its far half goes level, so there's an over and an under)
			for i in range(3, LENGTHS + 1):
				joints[i].y = lerpf(joints[i].y, want.y, 0.75)
		for i in LENGTHS + 1:
			var q := joints[i] + _way(joints[i + 1] - joints[i]) * _long(i) * k
			if i > 0:   # (never through the wall it comes out of)
				var l := inv * q
				if l.z > -0.25:
					l.z = lerpf(l.z, -0.25, smoothstep(0.6, 1.0, reach))
					q = joints[i] + _way(global_transform * l - joints[i]) * _long(i) * k
			joints[i + 1] = q
	var hint := frame.basis.y.normalized()
	for i in LENGTHS + 1:
		var node: Node3D = _hand if i == LENGTHS else _arm[i]
		var d := _way(joints[i + 1] - joints[i])
		if absf(d.dot(hint)) > 0.98:
			hint = frame.basis.x.normalized()
		var b := Basis.looking_at(d, hint)
		hint = b.y
		node.global_transform = Transform3D(b.scaled(Vector3.ONE * k), joints[i])
		node.visible = (inv * joints[i + 1]).z < 0.25


static func _way(v: Vector3) -> Vector3:
	return v.normalized() if v.length_squared() > 0.000001 else Vector3.UP


static func _long(i: int) -> float:
	return HAND if i == LENGTHS else 1.0


## How far its hand gets from its sill's middle, metres.
func far() -> float:
	return (LENGTHS + HAND - 0.6) * size_now()


## Dead: the door slams shut on its arm, then falls out of the surface. Behind it there's only wall.
func fall() -> void:
	if not is_inside_tree() or out < 0.3:
		return
	var k := size_now()
	var n := -global_basis.z.normalized()
	if loses_arm and reach > 0.3 and joints[0] != Vector3.INF:
		for pair: Array in [[1, 2], [3, 4], [5, 6]]:
			var mid := (joints[pair[0]] + joints[pair[1] + 1]) * 0.5
			var d := _way(joints[pair[1] + 1] - joints[pair[0]])
			var rb := LoosePiece.make(Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT), mid), 4.0, lies_for, k, 0.05)
			for i: int in pair:
				var from: Node3D = _hand if i == LENGTHS else _arm[i]
				var skin := from.get_node("Skin") as MeshInstance3D
				var m := rb.carry(skin, k)
				m.global_transform = from.global_transform
				var c := CapsuleShape3D.new()
				c.radius = 0.11 * k
				c.height = _long(i) * k
				rb.shape(c, rb.global_transform.affine_inverse() * Transform3D(from.global_basis.orthonormalized() * Basis(Vector3.RIGHT, PI * 0.5), (joints[i] + joints[i + 1]) * 0.5))
			rb.linear_velocity = n * randf_range(1.0, 3.5) + Vector3.UP * randf_range(0.0, 2.0)
			rb.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
			rb.clangs(thud, randf_range(1.3, 1.7))
	if falls_out:
		var shut := global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, 1.6, 0.0))
		var wood := LoosePiece.make(Transform3D(shut.basis, shut.origin + n * 0.3), 40.0, lies_for, k, 0.02)
		for path: String in ["Leaf/Wood", "Leaf/Iron"]:
			wood.carry(get_node(path), k, Vector3(-0.95, -1.57, -0.06) * k)
		var slab := BoxShape3D.new()
		slab.size = Vector3(1.9, 3.06, 0.16) * k
		wood.shape(slab)
		wood.linear_velocity = n * 2.4
		wood.angular_velocity = wood.global_basis.x * -1.1
		wood.clangs(thud, 0.8)
		var bars := LoosePiece.make(Transform3D(shut.basis, shut.origin + n * 0.55 + shut.basis.y.normalized() * 0.2), 30.0, lies_for, k, 0.02)
		bars.carry(get_node("Frame"), k, Vector3(0.0, -1.8, -0.15) * k)
		for bar: Array in [[Vector3(0.3, 3.3, 0.6), Vector3(-1.14, -0.2, 0.0)], [Vector3(0.3, 3.3, 0.6), Vector3(1.14, -0.2, 0.0)], [Vector3(2.9, 0.4, 0.6), Vector3(0.0, 1.5, 0.0)]]:
			var b := BoxShape3D.new()
			b.size = (bar[0] as Vector3) * k
			bars.shape(b, Transform3D(Basis.IDENTITY, (bar[1] as Vector3) * k))
		bars.linear_velocity = n * 1.6
		bars.angular_velocity = bars.global_basis.x * -0.6
		bars.clangs(thud, 1.1)
		bars.add_collision_exception_with(wood)
	# (its sky goes out last, to a point)
	var left := _room.duplicate() as MeshInstance3D
	left.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Fx.world().add_child(left)
	left.global_transform = _room.global_transform
	var tw := left.create_tween()
	tw.tween_property(left, "scale", Vector3(0.02, 0.02, 1.0) * k, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(left.queue_free)
