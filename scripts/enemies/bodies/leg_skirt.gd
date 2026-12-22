@tool
@icon("res://assets/editor_icons/enemy_part.svg")
class_name LegSkirt
extends MeshInstance3D
## Many legs in one mesh that walk with whatever they carry (shaders with many_legs.gdshaderinc: eels, a hatchling's
## legs). A foot on the floor stays where it is; the others swing ahead. Put it in a fighter's body.

## How far a foot reaches ahead and behind, in metres. More = long slow steps, less = quick small ones.
@export_range(0.02, 2.0, 0.01) var reach := 0.4
## How high a foot comes up, in metres.
@export_range(0.0, 1.0, 0.01) var lift := 0.28:
	set(v):
		lift = v
		set_instance_shader_parameter(&"lift", v)
## How much they wriggle by themselves, in metres. 0 = only their steps move them.
@export_range(0.0, 0.4, 0.005) var wriggle := 0.05:
	set(v):
		wriggle = v
		set_instance_shader_parameter(&"wriggle", v)
@export_group("Placed")
## It walks on the spot at this speed, in metres a second, while nobody fights (in Godot: to look at it). 0 = it stands.
@export_range(0.0, 20.0, 0.5) var test_speed := 0.0

const ON_FLOOR := 0.6   ## (the share of a step a foot is down: as in the shader)

var gait := 0.0
var _f: Fighter
var _go := Vector3.ZERO


func _ready() -> void:
	gait = randf()
	var n := get_parent()
	while n != null and not n is Fighter:
		n = n.get_parent()
	_f = n as Fighter
	set_instance_shader_parameter(&"lift", lift)
	set_instance_shader_parameter(&"wriggle", wriggle)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var v := Vector3(0, 0, -test_speed)
	if _f != null and _f.situation != &"dead":
		var b := global_basis
		v = b.inverse() * _f.velocity if absf(b.determinant()) > 0.0001 else Vector3.ZERO   # (in its own metres)
		v.y = 0.0
		if not _f.is_on_floor():   # (in the air they run on nothing)
			v *= 0.5
	_go = _go.lerp(v, 1.0 - exp(-12.0 * delta))
	var fast := _go.length()
	var far := reach * clampf(fast / maxf(reach * 2.0, 0.01), 0.0, 1.0)
	gait = fposmod(gait + fast * delta * ON_FLOOR / (2.0 * maxf(far, 0.02)) if fast > 0.05 else gait, 1.0)
	set_instance_shader_parameter(&"gait", gait)
	set_instance_shader_parameter(&"stride", _go / fast * far if fast > 0.05 else Vector3.ZERO)
