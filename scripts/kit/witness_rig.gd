class_name WitnessRig
extends Node3D
## The Witness's body: gold rings turning inside each other, their eyes wandering. Let it watch something
## and the rings slow down and every eye turns to it.

## How fast its rings turn, degrees a second, the outermost first.
@export var ring_speeds := PackedFloat32Array([14.0, -23.0, 34.0, -48.0])
## How much slower they turn while it watches you (0 = they stand still).
@export_range(0.0, 1.0, 0.05) var watching_speed := 0.25
## How far it floats up and down, metres.
@export_range(0.0, 2.0, 0.05) var float_height := 0.25
## 0 = its eyes look anywhere, 1 = all of them look at `target`.
@export_range(0.0, 1.0, 0.01) var watch := 0.0
## What it looks at, in the world.
@export var target := Vector3.ZERO
## Its eyes light up, 0..1 (just before its gaze burns).
@export_range(0.0, 1.0, 0.01) var burn := 0.0

var _rings: Array[Node3D] = []
var _axes: Array[Vector3] = []   # (what each turns round besides itself, so the gaps between them keep changing)
var _eyes: Array[GeometryInstance3D] = []
var _middle: Node3D
var _home := Vector3.ZERO
var _t := 0.0


func _ready() -> void:
	_home = position
	_t = global_position.dot(Vector3(1.3, 2.1, 1.7))
	for i in 4:
		_rings.append(get_node("Ring%d" % (i + 1)))
		_axes.append(Vector3(sin(i * 2.4), 0.6 * cos(i * 1.7), cos(i * 2.4)).normalized())
		_eyes.append(_rings[i].get_node("Eyes"))
	_middle = get_node("Middle")
	_eyes.append(_middle.get_node("Eye"))


func _process(delta: float) -> void:
	_t += delta
	var slow := lerpf(1.0, watching_speed, watch)
	for i in _rings.size():
		var step := deg_to_rad(ring_speeds[i % ring_speeds.size()]) * slow * delta
		_rings[i].rotate_object_local(Vector3.UP, step)
		_rings[i].rotate(_axes[i], step * 0.7)
	position = _home + Vector3(0, sin(_t * 0.9) * float_height, 0)
	if watch > 0.0 and _middle.global_position.distance_squared_to(target) > 0.5:
		var to := Basis.looking_at(target - _middle.global_position, Vector3.UP if absf((target - _middle.global_position).normalized().y) < 0.98 else Vector3.RIGHT)
		_middle.global_basis = _middle.global_basis.orthonormalized().slerp(to, 1.0 - exp(-6.0 * watch * delta))
	for e in _eyes:
		e.set_instance_shader_parameter(&"watch", watch)
		e.set_instance_shader_parameter(&"target", target)
		e.set_instance_shader_parameter(&"burn", burn)
