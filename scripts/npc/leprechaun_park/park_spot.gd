@tool
class_name ParkSpot
extends Marker3D
## A place a leprechaun spends its time in the park (see ParkGrounds): what it
## does there (act), facing the node's way. Give it an "Exit" Marker3D child for where it steps
## off to when it leaves (a bench, the bandstand, a swing). A swing spot says which swing.

@export_enum("picnic", "fish", "jig", "swing", "nap", "wander") var act := "wander"
## (swing spots) which swing in the park's Swings, counting from 0.
@export var swing := -1


## As ParkGrounds keeps it: {act, pos, yaw, exit?, swing?}.
func as_spot() -> Dictionary:
	var d := {"act": act, "pos": global_position, "yaw": global_rotation.y}
	var e := get_node_or_null("Exit") as Node3D
	if e != null:
		d["exit"] = e.global_position
	if swing >= 0:
		d["swing"] = swing
	return d
