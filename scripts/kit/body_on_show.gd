class_name BodyOnShow
extends Node3D
## An enemy's body put somewhere only to be looked at: no fight, nothing solid. Near you, it does what it can
## do (its rig's numbers go from 0 to 1), and it looks at you if it can.

## How near you have to be, metres.
@export_range(1.0, 60.0, 0.5) var near := 14.0
## Which of its rig's numbers go up then (watch, open, reach...), one after another.
@export var does := PackedStringArray()
## How long each takes, seconds.
@export_range(0.1, 5.0, 0.1) var takes := 0.8

@onready var _rig: Node = find_child("Rig", true, false)
var _t := 0.0


func _process(delta: float) -> void:
	var you := get_viewport().get_camera_3d()
	if you == null or _rig == null:
		return
	var on := you.global_position.distance_to((_rig as Node3D).global_position) < near
	_t = move_toward(_t, float(does.size()) if on else 0.0, delta / takes)
	for i in does.size():
		_rig.set(does[i], smoothstep(0.0, 1.0, clampf(_t - i, 0.0, 1.0)))
	if &"target" in _rig:
		_rig.set(&"target", you.global_position)
