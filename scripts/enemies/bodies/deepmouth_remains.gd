class_name DeepmouthRemains
extends Node3D
## What's left of a Deepmouth besides its stones: its eels let go and slide off, each its own way, and its water lies on
## the floor, still as deep as it was. What was in there looks up out of it once more, shuts its eye, and it drains away.

const SLIDE := 3.2    ## how far the eels get, metres (before its size)

var _eels: MeshInstance3D
var _pool: MeshInstance3D
var _t := 0.0


func take(eels: MeshInstance3D, water: MeshInstance3D, floor_at: Vector3, spills: bool, slide: bool) -> void:
	var k := eels.global_basis.get_scale().x
	if slide:
		_eels = _copy(eels)
		_eels.global_transform = eels.global_transform
		_eels.global_position.y = floor_at.y
		for p: StringName in [&"gait", &"lift", &"wriggle"]:
			_eels.set_instance_shader_parameter(p, eels.get_instance_shader_parameter(p))
		_eels.set_instance_shader_parameter(&"stride", Vector3.ZERO)
	if spills:
		_pool = _copy(water)
		_pool.global_transform = Transform3D(Basis(Vector3.UP, eels.global_rotation.y).scaled(Vector3(2.5, 1.5, 2.5) * k), floor_at + Vector3.UP * 0.05)
		_pool.set_instance_shader_parameter(&"shift", water.get_instance_shader_parameter(&"shift"))
		_pool.set_instance_shader_parameter(&"edge", 0.01)
		_pool.set_instance_shader_parameter(&"deep", 1.3)
	_process(0.0)


func _copy(from: MeshInstance3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = from.mesh
	m.material_override = from.material_override
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.custom_aabb = AABB(Vector3(-7, -2, -7), Vector3(14, 5, 14))
	add_child(m)
	return m


func _process(delta: float) -> void:
	_t += delta
	if _eels != null:
		var go := 1.0 - pow(1.0 - clampf(_t / 2.6, 0.0, 1.0), 1.7)
		_eels.set_instance_shader_parameter(&"spread", go * SLIDE)
		var gone := smoothstep(1.7, 2.7, _t)
		_eels.position.y -= delta * 0.35 * gone   # (into the cracks)
		_eels.visible = _t < 3.0
	if _pool != null:
		var wide := smoothstep(0.05, 0.9, _t) * (1.0 - smoothstep(3.2, 4.6, _t))
		_pool.set_instance_shader_parameter(&"edge", maxf(wide, 0.01))
		_pool.set_instance_shader_parameter(&"shut", smoothstep(2.5, 3.0, _t))
		_pool.set_instance_shader_parameter(&"deep", 1.3 + smoothstep(2.8, 4.4, _t) * 2.5)
	if _t > 4.7:
		queue_free()
