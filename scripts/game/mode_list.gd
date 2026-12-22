@icon("res://assets/editor_icons/place_data.svg")
class_name ModeList
extends Resource
## The list of everything you can play: resources/modes/mode_list.tres. Scripts ask Modes, which reads this file.

@export var modes: Array[ModeInfo] = []          ## in the order the Lab's PLAY list shows them
## Ids of modes that are gone. They are in old saves and recordings, so a new mode never gets one of them.
@export var retired_ids := PackedInt32Array()
