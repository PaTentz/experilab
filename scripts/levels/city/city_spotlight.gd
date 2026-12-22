@tool
@icon("res://assets/editor_icons/decor.svg")
class_name CitySpotlight
extends Node3D
## A spotlight in the city: a lamp, its beam, and (if it throws light) what it lights up. It swings round
## where it points, or goes from one point to the next. Only a look, nothing solid. No red, white or purple
## ones (those colors tell you about attacks and hooks), and none that stand straight up (air columns do).

@export var color := Color(1.0, 0.62, 0.12):   ## the light's color
	set(v):
		color = v
		_dress()
@export_range(0.0, 2.0, 0.05) var power := 0.55:   ## how bright the beam is
	set(v):
		power = v
		_dress()
@export_range(5.0, 200.0, 1.0, "suffix:m") var reach := 75.0:   ## how long the beam is
	set(v):
		reach = v
		_dress()
@export_range(0.5, 20.0, 0.1, "suffix:m") var wide := 5.5:   ## how wide it gets at its far end (from its middle)
	set(v):
		wide = v
		_dress()
@export_range(0.2, 2.0, 0.05, "suffix:m") var lamp := 0.45:   ## how big the lamp is (from its middle)
	set(v):
		lamp = v
		_dress()
@export_range(0.0, 40.0, 0.5) var throws := 0.0   ## how much light it puts on what it hits (0 = none: for beams into the sky)

@export_group("Moves")
## The points it goes to, one after the other and round again, metres from the lamp. One = it stays on it.
@export var aims := PackedVector3Array([Vector3(0, 10, -5)]):
	set(v):
		aims = v
		if is_inside_tree():
			point(_way(0.0))
@export_range(0.0, 60.0, 0.5, "suffix:s") var stays := 4.0   ## how long it stays on each point
@export_range(0.5, 60.0, 0.5, "suffix:s") var travels := 8.0   ## how long it takes to the next one
@export var swings := Vector2.ZERO   ## how far it swings round its point: sideways, up and down (degrees)
@export_range(1.0, 120.0, 0.5, "suffix:s") var swing_time := 16.0   ## once there and back
@export_range(0.0, 1.0, 0.01) var start := 0.0   ## where in all that it begins (so two don't move as one)

const BEAM := preload("res://assets/shaders/city/light_beam.gdshader")

var _t := 0.0
var _head: Node3D      # turns: the beam goes along its -Z
var _beam: MeshInstance3D
var _mat: ShaderMaterial
var _glass: StandardMaterial3D
var _light: SpotLight3D


func _ready() -> void:
	_build()
	point(_way(0.0))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	point(_way(_t))


## Which way it points now (its own space).
func way() -> Vector3:
	return -_head.transform.basis.z


func point(to: Vector3) -> void:
	if _head == null or to.is_zero_approx():
		return
	var up := Vector3.FORWARD if absf(to.normalized().y) > 0.99 else Vector3.UP
	_head.transform.basis = Basis.looking_at(to, up)


# Where it points after t seconds.
func _way(t: float) -> Vector3:
	if aims.is_empty():
		return Vector3.FORWARD
	var leg := stays + travels
	var at := fposmod(t + start * leg * aims.size(), leg * aims.size())
	var i := mini(int(at / leg), aims.size() - 1)
	var on := smoothstep(0.0, 1.0, (at - i * leg - stays) / travels)
	var to := aims[i].normalized().slerp(aims[(i + 1) % aims.size()].normalized(), on) if aims.size() > 1 else aims[0].normalized()
	if swings == Vector2.ZERO:
		return to
	var turn := TAU * (t / swing_time + start)
	var up := Vector3.FORWARD if absf(to.y) > 0.99 else Vector3.UP
	return Basis.looking_at(to, up) * Basis.from_euler(Vector3(deg_to_rad(swings.y) * sin(turn * 1.7), deg_to_rad(swings.x) * sin(turn), 0)) * Vector3.FORWARD


func _build() -> void:
	_head = Node3D.new()
	add_child(_head, false, Node.INTERNAL_MODE_BACK)
	var pipe := CylinderMesh.new()
	pipe.top_radius = 1.0
	pipe.bottom_radius = 1.0
	pipe.height = 1.0
	pipe.cap_top = false
	pipe.cap_bottom = false
	pipe.radial_segments = 48
	pipe.rings = 3
	_mat = ShaderMaterial.new()
	_mat.shader = BEAM
	_beam = _part(pipe, _mat, Transform3D())
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.10, 0.10, 0.115)
	iron.metallic = 0.4
	iron.roughness = 0.6
	_glass = StandardMaterial3D.new()
	_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var can := CylinderMesh.new()   # (the lamp's can, its glass in front, the post it stands on)
	can.top_radius = 0.78
	can.bottom_radius = 1.08
	can.height = 1.7
	can.radial_segments = 20
	var lying := Basis(Vector3.RIGHT, PI * 0.5)
	_part(can, iron, Transform3D(lying, Vector3(0, 0, 0.87)), true)
	var glass := CylinderMesh.new()
	glass.top_radius = 0.96
	glass.bottom_radius = 0.96
	glass.height = 0.04
	glass.radial_segments = 20
	_part(glass, _glass, Transform3D(lying, Vector3(0, 0, 0.01)), true)
	var post := CylinderMesh.new()
	post.top_radius = 0.28
	post.bottom_radius = 0.7
	post.height = 2.4
	post.radial_segments = 12
	var foot := MeshInstance3D.new()
	foot.mesh = post
	foot.material_override = iron
	foot.position.y = -1.2
	foot.set_meta("lamp", true)
	add_child(foot, false, Node.INTERNAL_MODE_BACK)
	if throws > 0.0 and not Engine.is_editor_hint():
		_light = SpotLight3D.new()
		_light.light_energy = throws
		_light.light_specular = 0.0   # (a white spot on wet stone looks like a parry's glint)
		_light.spot_attenuation = 0.4
		_light.spot_angle_attenuation = 5.0
		_light.distance_fade_enabled = true
		_light.distance_fade_begin = 90.0
		_head.add_child(_light)
	_dress()


func _part(mesh: Mesh, mat: Material, at: Transform3D, of_lamp := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if of_lamp:
		mi.set_meta("lamp", true)
	_head.add_child(mi)
	return mi


# Its numbers into what's drawn.
func _dress() -> void:
	if _beam == null:
		return
	_mat.set_shader_parameter("tint", color)
	_mat.set_shader_parameter("power", power)
	_mat.set_shader_parameter("lamp", lamp)
	_glass.albedo_color = color.lerp(Color.WHITE, 0.15)
	for n: Node in _head.get_children() + get_children(true):
		if n.has_meta("lamp"):
			var mi := n as MeshInstance3D
			mi.scale = Vector3.ONE * lamp
			mi.position = mi.position.normalized() * mi.position.length() / float(mi.get_meta("was", 1.0)) * lamp
			mi.set_meta("was", lamp)
	_size(reach, wide)


# The beam this long and this wide at its end, and its light with it.
func _size(far: float, end_wide: float) -> void:
	_mat.set_shader_parameter("reach", far)
	_mat.set_shader_parameter("wide", end_wide)
	var w := maxf(end_wide, lamp)
	_beam.custom_aabb = AABB(Vector3(-w, -w, -far), Vector3(w * 2.0, w * 2.0, far))
	if _light != null:
		_light.light_color = color
		_light.spot_range = far * 1.4
		_light.spot_angle = clampf(rad_to_deg(atan(end_wide / far)), 1.0, 80.0)
