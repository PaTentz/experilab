@icon("res://assets/editor_icons/decor.svg")
class_name EditorOnly
extends Node3D
## A level part's look in the editor only: a rough stand-in shape, so you can see and place the
## part (a door frame, an enemy marker, a cabinet box). In the game it's taken away at once and
## the part builds its real look.


func _ready() -> void:
	queue_free()
