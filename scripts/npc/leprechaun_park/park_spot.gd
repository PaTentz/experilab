@tool
@icon("res://assets/editor_icons/person.svg")
class_name ParkSpot
extends Marker3D
## A place in the park where a leprechaun spends its time (the Leprechaun says which is its):
## what it does there, facing the node's way. Give it an "Exit" Marker3D child for where it steps
## off to when it leaves (a bench, the bandstand, a swing).

@export_enum("picnic", "fish", "jig", "swing", "nap", "wander") var act := "wander"   ## what it does here
@export var swing: Node3D   ## (swing spots) the swing it sits on, from the park's Swings


## As the leprechaun keeps it (home): {act, pos, yaw, exit?, swing?}.
func as_spot() -> Dictionary:
	var d := {"act": act, "pos": global_position, "yaw": global_rotation.y}
	var e := get_node_or_null("Exit") as Node3D
	if e != null:
		d["exit"] = e.global_position
	if swing != null:
		d["swing"] = swing
	return d
