@icon("res://assets/editor_icons/pickup.svg")
class_name LoadoutRack
extends Node3D
## A loadout rack: walk up and press E to change your loadout here (the pause menu's LOADOUT
## page). With the Lab's "only at a rack" rule (Carrying > change_where), racks are the only
## place you can change it. Place as many as you like (scenes/level_kit/gameplay/loadout_rack.tscn).


func _ready() -> void:
	add_to_group("interactables")


func interact_point() -> Vector3:
	return global_position + Vector3.UP * 1.1


func interact_prompt() -> String:
	return "change loadout"


func interact(_by: Node = null) -> void:
	Pause.open_loadout(true)
