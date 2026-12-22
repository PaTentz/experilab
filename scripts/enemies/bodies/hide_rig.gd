@tool
@icon("res://assets/editor_icons/enemy_part.svg")
class_name HideRig
extends Node3D
## The Hide's body: an empty skin. It flies flat like a ray, rears up with its raw inside to you, folds
## shut round you, and lies crumpled on the floor when it missed or you caught it. The waving itself is in
## its shader (hide.gdshader).

@export_group("Pose")
## Reared up behind you, spread wide: it's about to come.
@export_range(0.0, 1.0) var rear := 0.0
## Folding shut.
@warning_ignore("shadowed_global_identifier")   # (its animations say this name)
@export_range(0.0, 1.0) var wrap := 0.0
## Crumpled on the floor: open.
@export_range(0.0, 1.0) var flop := 0.0
@export_group("Flying")
## How far it leans into where it flies (degrees for each metre a second).
@export var lean := 2.0
## How high over its feet it hangs (metres).
@export var hang := 0.7

var _t := 0.0
var _was := Vector3.INF
var _vel := Vector3.ZERO
var _tilt := Vector3.ZERO
var _meshes: Array[MeshInstance3D] = []

@onready var sheet: Node3D = $Sheet
@onready var eyes: Node3D = $Sheet/Eyes


var _f: Fighter   # (whose body it is)


func _ready() -> void:
	_t = randf() * 10.0
	var n := get_parent()
	while n != null and not n is Fighter:
		n = n.get_parent()
	_f = n as Fighter
	set_physics_process(not Engine.is_editor_hint())
	set_process(Engine.is_editor_hint())
	process_physics_priority = 1   # (after its fighter moved)
	for m in find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).name != &"Eyes":
			_meshes.append(m as MeshInstance3D)
			(m as MeshInstance3D).set_instance_shader_parameter(&"shift", _t)


func _process(delta: float) -> void:
	_pose(delta)


func _physics_process(delta: float) -> void:
	if _f != null:   # (far off it moves less often: FighterBody.step)
		delta = _f.body.step(delta)
		if delta <= 0.0:
			return
	var at := global_position
	if _was == Vector3.INF or at.distance_to(_was) > 4.0:
		_was = at
	_vel = _vel.lerp((get_parent() as Node3D).global_basis.inverse() * ((at - _was) / maxf(delta, 0.001)), 1.0 - exp(-10.0 * delta))
	_was = at
	_pose(delta)


func _pose(delta: float) -> void:
	_t += delta
	var up := clampf(1.0 - flop, 0.0, 1.0)
	var flat := Vector3(_vel.x, 0.0, _vel.z)
	var want := Vector3(clampf(_vel.y * 0.06, -0.7, 0.7) + 0.12, 0.0, clampf(-_vel.x * deg_to_rad(lean) * 2.0, -0.8, 0.8))
	_tilt = _tilt.lerp(want, 1.0 - exp(-8.0 * delta))
	var shiver := sin(_t * 33.0) * 0.04 * rear
	var pitch := lerpf(_tilt.x * up, 1.42, rear) + shiver
	sheet.rotation = Vector3(pitch, 0.0, _tilt.z * up * (1.0 - rear))
	sheet.position = Vector3(0.0, lerpf(lerpf(hang + sin(_t * 2.1) * 0.08, 1.55, rear), 0.10, flop), 0.0)
	eyes.visible = flop < 0.3   # (nobody in there)
	for m in _meshes:
		m.set_instance_shader_parameter(&"wave", lerpf(0.75 + clampf(flat.length() * 0.03, 0.0, 0.5), 0.45, rear))
		m.set_instance_shader_parameter(&"wrap", wrap)
		m.set_instance_shader_parameter(&"flop", flop)
