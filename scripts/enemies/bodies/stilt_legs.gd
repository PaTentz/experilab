@tool
@icon("res://assets/editor_icons/enemy_part.svg")
class_name StiltLegs
extends Node3D
## Two very long legs with a body (its core) hung between them, for any fighter on stilts: put it
## under the fighter's Body, with the four leg meshes as children (ThighL, ShinL, ThighR, ShinR:
## boxes standing up along y, as long as the numbers here) and the core node beside it.
##
## Walking needs no animation: each foot stays planted where it stands and steps when the body
## has moved on, so it never glides. Moves pose it with the numbers under Pose, which their
## animations turn up and down on the timeline (0 = not at all, 1 = fully).

@export_group("Pose")
## Ready to leap: the body drops between its knees, which shoot up.
@export_range(0.0, 1.0) var fold := 0.0
## In the air: both legs trail out behind it.
@export_range(0.0, 1.0) var trail := 0.0
## Knocked down or skidding: the legs slide out flat, the body nearly on the floor.
@export_range(0.0, 1.0) var splay := 0.0
## Its right leg: -1 = pulled back for a kick, 1 = kicked out in front.
@export_range(-1.0, 1.0) var kick := 0.0

@export_group("Build")
## What hangs between the legs (its height follows the pose; its turning is the animations').
@export var core: NodePath = ^"../Core"
## Length of the upper leg (hip to knee), metres.
@export var thigh := 0.75
## Length of the lower leg (knee to foot), metres.
@export var shin := 1.95
## How high the core hangs standing, metres.
@export var stand_height := 1.3
## How high the core hangs folded, metres.
@export var fold_height := 0.55
## How high the core lies splayed, metres.
@export var splay_height := 0.32
## Half the distance between its feet standing, metres.
@export var stance := 0.55

@export_group("Walking")
## A foot steps once it's this far (metres) from where it should stand. More = long slow strides.
@export var stride := 0.5
## Seconds one step takes (quicker when it hurries).
@export var step_time := 0.2
## How high a foot is lifted in a step, metres. More = a picky crane.
@export var step_lift := 0.45
## The sound of a foot coming down.
@export var step_sound: SoundDef

var _foot: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   # (where each foot stands, world)
var _from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   # (where its step started)
var _step: Array[float] = [1.0, 1.0]                       # (how far through its step: 1 = down)
var _set := false
var _f: Fighter
var _was := Vector3.INF


func _ready() -> void:
	set_physics_process(not Engine.is_editor_hint())
	set_process(Engine.is_editor_hint())   # (in the editor: the pose, live, as you move the numbers)
	if Engine.is_editor_hint():
		return
	var n := get_parent()
	while n != null and not n is Fighter:
		n = n.get_parent()
	_f = n as Fighter


func _process(_delta: float) -> void:
	_set = false
	_place(0.0)


func _physics_process(delta: float) -> void:
	_place(delta)


## Where each foot is now (world): left, right (tests).
func feet() -> Array[Vector3]:
	return [_foot[0], _foot[1]]


## How far the body has gone from standing, 0..1 (the strongest pose).
func posed() -> float:
	return maxf(fold, maxf(trail, splay))


func _place(delta: float) -> void:
	var at := global_position
	if _was != Vector3.INF and at.distance_to(_was) > 4.0:   # (put somewhere else: its feet come along)
		_set = false
	var moved := (at - _was) if _was != Vector3.INF and delta > 0.0 and _set else Vector3.ZERO
	_was = at
	var w := posed()
	var air := _f != null and _f.in_air()
	var c := get_node_or_null(core) as Node3D
	var h := stand_height
	h = lerpf(h, fold_height, fold)
	h = lerpf(h, splay_height, splay)
	h = lerpf(h, 0.95, trail)
	if c != null:
		c.position = Vector3(0.0, h, 0.0)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var rest := Vector3(s * stance, 0.0, 0.0)
		if not _set:
			_foot[i] = to_global(rest)
			_step[i] = 1.0
		_walk_foot(i, to_global(rest), moved, delta)
		var foot := to_local(_foot[i])
		if air and w < 0.5:   # (falling: they hang)
			foot = Vector3(s * stance * 0.8, h - 1.5, 0.2)
		foot = foot.lerp(Vector3(s * 1.35, 0.0, 0.75), fold)
		foot = foot.lerp(Vector3(s * 1.7, 0.0, 0.35 * s), splay)
		foot = foot.lerp(Vector3(s * 0.35, h + 0.15, 2.3), trail)
		if i == 1 and kick != 0.0:
			foot = foot.lerp(Vector3(0.75, 1.0, 1.2) if kick < 0.0 else Vector3(0.1, 0.9, -2.1), absf(kick))
		if w > 0.5 or air:   # (where the pose leaves them is where they stand after)
			var g := to_global(Vector3(foot.x, 0.0, foot.z))
			_foot[i] = g
			_step[i] = 1.0
		_leg(i, s, Vector3(s * 0.14, h, 0.0), foot)
	_set = true


# A planted foot stays; once it's a stride off it steps ahead of where the body is going (never
# both at once).
func _walk_foot(i: int, rest: Vector3, moved: Vector3, delta: float) -> void:
	if delta <= 0.0:
		return
	var v := moved / delta
	v.y = 0.0
	var pace := step_time / maxf(1.0, v.length() / 2.5)
	if _step[i] < 1.0:
		_step[i] = minf(_step[i] + delta / pace, 1.0)
		var k := _step[i]
		var to := rest + (v * pace).limit_length(0.8)
		_foot[i] = _from[i].lerp(to, smoothstep(0.0, 1.0, k)) + Vector3.UP * step_lift * sin(k * PI)
		if k >= 1.0:
			_foot[i].y = rest.y
			if step_sound != null and posed() < 0.1 and (_f == null or not _f.in_air()):
				Sfx.play_def(step_sound, _foot[i])
	elif _step[1 - i] >= 1.0 and Vector2(_foot[i].x - rest.x, _foot[i].z - rest.z).length() > stride * 0.5 \
			and _off(i, rest) >= _off(1 - i, to_global(Vector3(-stance if i == 1 else stance, 0.0, 0.0))):
		_from[i] = _foot[i]
		_step[i] = 0.0
	else:
		_foot[i].y = rest.y


func _off(i: int, rest: Vector3) -> float:
	return Vector2(_foot[i].x - rest.x, _foot[i].z - rest.z).length()


# Hip to foot with a knee that points up and out (two bones).
func _leg(i: int, s: float, hip: Vector3, foot: Vector3) -> void:
	var d := foot - hip
	var l := clampf(d.length(), absf(shin - thigh) + 0.02, shin + thigh - 0.02)
	var way := d.normalized() if d.length() > 0.01 else Vector3.DOWN
	foot = hip + way * l
	var a := (thigh * thigh + l * l - shin * shin) / (2.0 * l)
	var b := sqrt(maxf(thigh * thigh - a * a, 0.0))
	var pole := Vector3(s * 0.45, 1.0, 0.0)
	pole = pole - way * pole.dot(way)
	var knee := hip + way * a + (pole.normalized() if pole.length() > 0.01 else Vector3.RIGHT * s) * b
	_bone("Thigh" + ("L" if i == 0 else "R"), hip, knee)
	_bone("Shin" + ("L" if i == 0 else "R"), knee, foot)


func _bone(part: String, from: Vector3, to: Vector3) -> void:
	var n := get_node_or_null(part) as Node3D
	if n == null:
		return
	var y := (to - from).normalized()
	var x := y.cross(Vector3.BACK)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	n.transform = Transform3D(Basis(x, y, x.cross(y)), (from + to) * 0.5)
