@tool
class_name CityWatchLight
extends CitySpotlight
## A spotlight that comes after you (Neighbourhood Watch). It can't keep up while you run; stand still and it's
## got you, and its circle closes round you. Out of its sight it goes over the street, looking for you: round
## its first aim (a point on the ground, metres from the lamp). Only a look: nothing happens when it has you.

@export_group("Follows")
@export_range(5.0, 120.0, 1.0, "suffix:m") var sees := 42.0   ## how far off it notices you
@export_range(1.0, 60.0, 0.5, "suffix:m/s") var speed := 9.0   ## how fast its circle goes over the ground (you run at 10 to 15)
@export_range(0.5, 10.0, 0.1, "suffix:m") var circle := 3.2   ## its circle while it looks for you (from its middle)
@export_range(0.5, 10.0, 0.1, "suffix:m") var circle_on_you := 2.0   ## and once it has you
@export_range(0.0, 20.0, 0.5, "suffix:m") var looks_round := 7.0   ## how far round its point it looks while it can't see you
@export_range(0.0, 4.0, 0.05) var ground_glow := 0.9   ## how bright its circle on the ground is (the street is too dark to show the light alone)

const WORLD := 1

var at := Vector3.ZERO     ## where its circle is now (in the world)
var has_you := false
var sees_you := false
var _round := 3.2
var _circle: Decal


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	_round = circle
	_mat.set_shader_parameter("end_power", 0.35)
	at = global_position + _first_aim()
	var fade := Gradient.new()   # (a filled patch of light with a soft edge: a bright ring would look like an attack's mark)
	fade.offsets = PackedFloat32Array([0.0, 0.7, 0.88, 1.0])
	fade.colors = PackedColorArray([Color(0.42, 0.42, 0.42), Color(0.34, 0.34, 0.34), Color(0.22, 0.22, 0.22), Color(0, 0, 0)])
	var ring := GradientTexture2D.new()
	ring.gradient = fade
	ring.fill = GradientTexture2D.FILL_RADIAL
	ring.fill_from = Vector2(0.5, 0.5)
	ring.fill_to = Vector2(1.0, 0.5)
	ring.width = 256
	ring.height = 256
	_circle = Decal.new()
	_circle.texture_emission = ring
	_circle.modulate = color
	_circle.emission_energy = ground_glow
	_circle.albedo_mix = 0.0
	_circle.normal_fade = 0.3   # (on the ground, not up the walls)
	_circle.top_level = true
	add_child(_circle, false, Node.INTERNAL_MODE_BACK)


func _process(_delta: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += delta
	var p := Players.local()
	var you := p.global_position if p != null else Vector3.ZERO
	sees_you = p != null and you.distance_to(global_position) < sees and _clear(you + Vector3.UP)
	var to := you if sees_you else global_position + _first_aim() + Vector3(cos(_t * 0.5), 0, sin(_t * 0.8)) * looks_round
	var gap := at.distance_to(to)
	at = at.move_toward(to, minf(speed, gap * 4.0) * delta)   # (the last bit slower, so it doesn't twitch)
	has_you = sees_you and gap < circle_on_you
	_round = lerpf(_round, circle_on_you if has_you else circle, 1.0 - exp(-3.0 * delta))
	var way_there := at - global_position
	point(global_basis.inverse() * way_there)
	var hit := _ray(global_position, global_position + way_there.normalized() * reach)   # (on to what's behind you, when you're in the air)
	_size(global_position.distance_to(hit["position"]) + 0.3 if not hit.is_empty() else reach, _round)
	_circle.visible = not hit.is_empty()
	if _circle.visible:
		_circle.global_transform = Transform3D(Basis(), hit["position"])
		_circle.size = Vector3(_round * 2.0, 1.6, _round * 2.0)


func _first_aim() -> Vector3:
	return aims[0] if not aims.is_empty() else Vector3(0, -10, 10)


func _clear(to: Vector3) -> bool:
	return _ray(global_position, to).is_empty()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WORLD))
