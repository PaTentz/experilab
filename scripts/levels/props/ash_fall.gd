@tool
class_name AshFall
extends LevelZone
## Ash coming down out of the sky, all round you while you're in this box. Never indoors: it stops at the box's
## edge. Lab > World > Falling ash.

@export_group("Placed")
## Its colour.
@export var color := Color(0.80, 0.83, 0.88)
## How fast it comes down, metres a second.
@export_range(0.1, 20.0, 0.1) var fall := 2.2
## Which way the wind takes it, metres a second.
@export var wind := Vector3(3.0, 0.0, 1.0)
@export_group("")
# The same for every one of them: the Lab (F1) sets these.
@export var enabled := true:   ## ash falls where a place has it (off: clear air)
	set(v):
		enabled = v
		_on()
## How much of it there is. 1 = as made, 2 = twice as much, 0 = none.
@export_range(0.0, 3.0, 0.05) var thickness := 1.0:
	set(v):
		thickness = v
		if _ash != null:
			_ash.amount_ratio = clampf(v / 3.0, 0.0, 1.0)
		_on()

const ROUND := Vector3(26.0, 15.0, 26.0)   ## it fills this much round your eyes (half sizes, metres)
const MOST := 2400   ## flakes at thickness 3

var _ash: GPUParticles3D


func zone_color() -> Color:
	return Color(0.85, 0.87, 0.9)


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	LabKnobs.join(self)   # (its knobs in the Lab: lab_section below)
	_ash = GPUParticles3D.new()
	_ash.amount = MOST
	_ash.amount_ratio = clampf(thickness / 3.0, 0.0, 1.0)
	_ash.lifetime = 7.0
	_ash.preprocess = 7.0
	_ash.local_coords = false
	_ash.visibility_aabb = AABB(-ROUND * 2.0, ROUND * 4.0)
	_ash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = ROUND
	m.direction = (wind + Vector3.DOWN * fall).normalized()
	m.spread = 14.0
	m.initial_velocity_min = (wind + Vector3.DOWN * fall).length() * 0.6
	m.initial_velocity_max = (wind + Vector3.DOWN * fall).length() * 1.3
	m.gravity = Vector3.ZERO
	m.angle_min = -180.0
	m.angle_max = 180.0
	m.scale_min = 0.35
	m.scale_max = 1.3
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 1.1
	m.turbulence_noise_scale = 4.0
	m.turbulence_influence_min = 0.03
	m.turbulence_influence_max = 0.09
	_ash.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.075, 0.055)
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	look.albedo_color = Color(color, 0.8)
	look.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	look.distance_fade_min_distance = 0.4
	look.distance_fade_max_distance = 1.6
	q.material = look
	_ash.draw_pass_1 = q
	add_child(_ash)
	_on()


func _process(_delta: float) -> void:
	if Engine.is_editor_hint() or _ash == null or not _ash.emitting:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var p := Players.local()
		_ash.global_position = cam.global_position + (p.velocity * Vector3(1, 0.3, 1) * 0.5 if p != null else Vector3.ZERO)   # (ahead of you, or you run out of it)


func _on_enter(p: Player) -> void:
	if p == Players.local():
		_on()


func _on_leave(p: Player) -> void:
	if p == Players.local():
		_on()


func _on() -> void:
	if _ash == null:
		return
	var here := enabled and thickness > 0.0 and not inside.is_empty()
	if here and not _ash.emitting:
		_ash.restart()
	_ash.emitting = here
	_ash.visible = here


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Falling ash"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in


## The settings that only do something with a switch set: the Lab shows each only then.
func lab_needs() -> Dictionary:
	return {"thickness": {"enabled": [true]}}
