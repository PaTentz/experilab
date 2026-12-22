@tool
@icon("res://assets/editor_icons/enemy_part.svg")
class_name UndertakerRig
extends Node3D
## The Undertaker's body: a lump of broken floor with hands sticking out of it, and, when it comes up, a
## column of the people it swallowed with a mouth of five petals. It comes out of and sinks into the floor
## by itself, from what its fighter does.

@export_group("Pose")
## Out of the floor (only to look at it here: in the game its fighter decides).
@export_range(0.0, 1.0) var up := 0.0
## Its petals open, the one in its mouth reaching out.
@export_range(0.0, 1.0) var open := 0.0
## The floor swelling: it's about to come up here.
@export_range(0.0, 1.0) var bulge := 0.0
## Pulled out, lying over on its side.
@export_range(0.0, 1.0) var limp := 0.0
@export_group("Digging")
## How long it takes to burst out, seconds.
@export var rise_time := 0.11
## How long it takes to sink back, seconds.
@export var sink_time := 0.5
## Bits of floor thrown up: as it comes up, and behind it as it goes. Off = only the lump.
@export var dirt := true
## The sound of it digging along, again every few metres (empty = none).
@export var dig_sound: SoundDef
## How many metres it goes between two of those.
@export var dig_every := 2.4

const DEEP := 4.4     ## how far down it is when it's under
const MOUTH := 2.15   ## where its petals sit on the column
const PETALS := 5

var _out := 0.0
var _t := 0.0
var _was := Vector3.INF
var _vel := Vector3.ZERO
var _gone := 0.0
var _f: Fighter
var _mover: BurrowMover
var _since := 9.0     ## seconds since it burst out

@onready var column: Node3D = $Column
@onready var mound: Node3D = $Mound
@onready var eaten: Node3D = $Column/Eaten
@onready var head: Node3D = $Column/Eaten/Head
@onready var burst: GPUParticles3D = $Burst
@onready var trail: GPUParticles3D = $Trail
var _petals: Array[Node3D] = []
var _meat: Array[MeshInstance3D] = []


func _ready() -> void:
	_t = randf() * 10.0
	set_physics_process(not Engine.is_editor_hint())
	set_process(Engine.is_editor_hint())
	process_physics_priority = 1   # (after its fighter moved)
	for i in PETALS:
		_petals.append(get_node("Column/Petal%d" % i))
	if Engine.is_editor_hint():
		return
	var n := get_parent()
	while n != null and not n is Fighter:
		n = n.get_parent()
	_f = n as Fighter
	if _f != null:
		_mover = _f.get_node_or_null("Mover") as BurrowMover
	for m in column.find_children("*", "MeshInstance3D", true, false):
		_meat.append(m as MeshInstance3D)
		(m as MeshInstance3D).set_instance_shader_parameter(&"shift", _t)


func _process(delta: float) -> void:
	_pose(delta)


func _physics_process(delta: float) -> void:
	if _f != null:   # (far off it moves less often: FighterBody.step)
		delta = _f.body.step(delta)
		if delta <= 0.0:
			return
	_pose(delta)


func _pose(delta: float) -> void:
	_t += delta
	_since += delta
	var want := up
	if _mover != null:
		want = 1.0 if _mover.is_out(_f) else 0.0
	if want > 0.5 and _out < 0.02:
		_since = 0.0
		if dirt and not Engine.is_editor_hint():
			burst.restart()
	_out = want if Engine.is_editor_hint() or _mover == null else move_toward(_out, want, delta / maxf(rise_time if want > _out else sink_time, 0.02))
	_measure(delta)
	var shake := exp(-_since * 5.0) * sin(_since * 38.0)
	var sway := (1.0 - limp) * _out
	column.visible = _out > 0.005
	column.position.y = -DEEP * (1.0 - smoothstep(0.0, 1.0, _out)) + shake * 0.12
	column.rotation = Vector3(sin(_t * 1.7) * 0.05 * sway - limp * 0.35 + shake * 0.05, 0.0, cos(_t * 1.3) * 0.06 * sway + limp * 1.12)
	for i in PETALS:
		var a := TAU * i / PETALS   # (a gap to the front: you see who sits in it)
		var wide := lerpf(-0.18, 1.02, open) + limp * (0.35 + 0.25 * sin(i * 2.3)) + sin(_t * 2.6 + i * 1.9) * 0.05 + shake * 0.15
		_petals[i].transform = Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, wide), Vector3(sin(a) * 0.40, MOUTH, cos(a) * 0.40))
	eaten.position = Vector3(0.0, lerpf(MOUTH - 0.95, MOUTH + 0.42, open), 0.0)
	eaten.rotation = Vector3(-0.18 - 0.25 * open + sin(_t * 3.1) * 0.06, sin(_t * 1.1) * 0.15, sin(_t * 2.3) * 0.07)
	head.rotation = Vector3(0.15 * sin(_t * 4.0) + 0.15, sin(_t * 2.7) * 0.2, sin(_t * 5.1) * 0.12)
	_place_mound(delta)
	for m in _meat:
		m.set_instance_shader_parameter(&"floor_y", global_position.y - 0.03)


func _place_mound(delta: float) -> void:
	var speed := _vel.length()
	var go := clampf(speed / 8.0, 0.0, 1.0)
	var tall := lerpf(0.75, 1.0, go) + bulge * 1.15 + bulge * 0.18 * sin(_t * 41.0) + sin(_t * 9.0) * 0.06 * go
	mound.scale = Vector3(1.0 + bulge * 0.45 + _out * 0.15, lerpf(tall, 0.7, _out), 1.0 + bulge * 0.45 + _out * 0.15)
	if speed > 1.0:
		var way := global_basis.inverse() * _vel
		mound.rotation.y = lerp_angle(mound.rotation.y, atan2(-way.x, -way.z), 1.0 - exp(-10.0 * delta))
	if Engine.is_editor_hint():
		return
	trail.emitting = dirt and _out < 0.5 and (speed > 2.0 or bulge > 0.2)
	if _out < 0.1 and speed > 2.0:
		_gone += speed * delta
		if _gone > dig_every:
			_gone = 0.0
			Sfx.play_def(dig_sound, global_position)


func _measure(delta: float) -> void:
	if delta <= 0.0 or Engine.is_editor_hint():
		return
	var at := global_position
	if _was == Vector3.INF or at.distance_to(_was) > 3.0:
		_was = at
		_vel = Vector3.ZERO
	_vel = _vel.lerp((at - _was) / delta * Vector3(1, 0, 1), 1.0 - exp(-12.0 * delta))
	_was = at
