class_name CrybabyTears
extends Node3D
## The black ropes of tears between a crybaby's eyes and the floor: one for each tear it throws, along the way that one flies, a little longer than the time to the next, so they
## hang together. Only what you see of them: what hits you is the tear itself (its Shot), whose own look (CrybabyTear) tells this one that it's off.

## How long the rope behind each tear is, in seconds of its flight. More = one thick stream; less = drops one after the other.
@export_range(0.02, 1.5, 0.01) var rope := 0.36
@export var mesh: Mesh
@export var material: Material

const MOST := 16   ## ropes at once

var _ropes: Array[MeshInstance3D] = []
var _tears: Array[Shot] = []           # whose each of them is (null: it's done with it)
var _age := PackedFloat32Array()       # seconds since that one was thrown
var _ended := PackedFloat32Array()     # how old it was when it was over (-1: it still flies)


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	for i in MOST:
		var m := MeshInstance3D.new()
		m.name = "Tear%d" % i
		m.mesh = mesh
		m.material_override = material
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
		m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		m.visible = false
		add_child(m)
		_ropes.append(m)
		_tears.append(null)
	_age.resize(MOST)
	_ended.resize(MOST)


## This tear is off: a rope follows it.
func follow(shot: Shot) -> void:
	var i := _ropes.find_custom(func(one: MeshInstance3D) -> bool: return not one.visible)
	if i < 0:
		return
	_tears[i] = shot
	_age[i] = 0.0
	_ended[i] = -1.0
	var m := _ropes[i]
	m.global_position = shot.spawn_at
	m.set_instance_shader_parameter(&"way", shot.velocity)
	m.set_instance_shader_parameter(&"falls", shot.def.gravity)
	m.set_instance_shader_parameter(&"from", 0.0)
	m.set_instance_shader_parameter(&"to", 0.0)
	m.visible = true


func _process(delta: float) -> void:
	for i in MOST:
		var m := _ropes[i]
		if not m.visible:
			continue
		_age[i] += delta
		if _ended[i] < 0.0:
			var s: Variant = _tears[i]
			if not is_instance_valid(s) or (s as Shot).ended or (s as Shot).is_parried:   # (it's down, or you sent it back: what's left of the rope still falls)
				_ended[i] = _age[i]
				_tears[i] = null
		var last := _age[i] if _ended[i] < 0.0 else _ended[i]
		var first := maxf(_age[i] - rope, 0.0)
		if first >= last:
			m.visible = _ended[i] < 0.0
			continue
		m.set_instance_shader_parameter(&"from", first)
		m.set_instance_shader_parameter(&"to", last)
