@tool
@icon("res://assets/editor_icons/enemy_part.svg")
class_name ReunionRig
extends Node3D
## The Family Reunion's body: a wheel that rolls exactly as fast as it goes over the floor, leans into
## its turns, shakes itself up before it charges, and falls flat when it hits something.

@export_group("Pose")
## Digging in, spinning on the spot: it's about to come.
@export_range(0.0, 1.0) var rev := 0.0
## Flat on its side, its heart up: open.
@export_range(0.0, 1.0) var flat := 0.0
@export_group("Heart")
## How bright its heart glows as it beats. More = easier to find from the side.
@export var heart_light := 2.2
@export_group("Rolling")
## Half its height, metres (its hands reach the floor here).
@export var radius := 1.78
## How far it leans into a turn. More = it looks heavier and faster.
@export var lean := 2.2
## How fast it spins on the spot before it charges, turns a second.
@export var rev_speed := 2.4
## The sound of its hands slapping down as it rolls, one for each sixth of a turn (empty = none).
@export var step_sound: SoundDef

var _was := Vector3.INF
var _spin := 0.0
var _heading := 0.0
var _lean := 0.0
var _vel := Vector3.ZERO
var _t := 0.0
var _side := 1.0

@onready var wheel: Node3D = $Wheel
@onready var heart: Node3D = $Heart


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
	if not Engine.is_editor_hint():
		for m in find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).set_instance_shader_parameter(&"shift", _t + float(m.get_index()) * 1.7)


func _process(delta: float) -> void:
	_pose(delta)


func _physics_process(delta: float) -> void:
	if _f != null:   # (far off it moves less often: FighterBody.step)
		delta = _f.body.step(delta)
		if delta <= 0.0:
			return
	var at := global_position
	if _was == Vector3.INF or at.distance_to(_was) > 4.0:   # (put somewhere else)
		_was = at
	var v := (get_parent() as Node3D).global_basis.inverse() * ((at - _was) / maxf(delta, 0.001))
	_was = at
	v.y = 0.0
	_vel = _vel.lerp(v, 1.0 - exp(-16.0 * delta))
	_pose(delta)


func _pose(delta: float) -> void:
	_t += delta
	var speed := _vel.length()
	var want := _heading
	if speed > 1.5:   # (it rolls whichever way round is nearer: a wheel has no back)
		want = _nearer(atan2(-_vel.x, -_vel.z))
	if rev > 0.0:   # (straight at you)
		want = lerp_angle(want, _nearer(0.0), rev)
	var turn := angle_difference(_heading, want)
	_heading += turn * (1.0 - exp(-7.0 * delta))
	var ahead := Vector3(-sin(_heading), 0.0, -cos(_heading))
	var roll := _vel.dot(ahead) / radius * (1.0 - flat) + rev * rev_speed * TAU * (1.0 if ahead.z <= 0.0 else -1.0)
	var before := _spin
	_spin += roll * delta
	if step_sound != null and not Engine.is_editor_hint() and floori(before * 6.0 / TAU) != floori(_spin * 6.0 / TAU):
		Sfx.play_def(step_sound, global_position)
	_lean = lerpf(_lean, clampf(deg_to_rad(lean) * turn * speed * 2.0, -0.5, 0.5), 1.0 - exp(-5.0 * delta))
	if flat < 0.05:
		_side = 1.0 if _lean >= 0.0 else -1.0
	rotation.y = _heading
	var wobble := (sin(_t * 2.3) * 0.05 + sin(_t * 31.0) * 0.03 * rev) * (1.0 - flat)
	var tilt := Basis(Vector3.BACK, _lean * (1.0 - flat) + wobble + flat * PI * 0.5 * _side)
	var middle := Vector3(0.0, lerpf(radius, 0.46, flat) + absf(sin(_t * 27.0)) * 0.05 * rev, 0.0)
	wheel.transform = Transform3D(tilt * Basis(Vector3.RIGHT, -_spin), middle)
	var beat := pow(maxf(sin(_t * 5.0), 0.0), 6.0) + 0.6 * pow(maxf(sin(_t * 5.0 - 0.9), 0.0), 6.0)
	heart.set_instance_shader_parameter(&"lit", heart_light * (0.5 + beat) * lerpf(1.0, 1.8, flat))
	heart.transform = Transform3D(tilt.scaled(Vector3.ONE * (1.0 + beat * 0.10)), middle)


func _nearer(angle: float) -> float:
	return angle if absf(angle_difference(_heading, angle)) <= PI * 0.5 else angle + PI
