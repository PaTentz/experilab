@tool
@icon("res://assets/editor_icons/player.svg")
class_name PlayerStart
extends Marker3D
## Where you appear in a level (and come back when no checkpoint is yours), facing the way the
## arrow points (its -Z). Drag scenes/level_kit/gameplay/player_start.tscn into a level and move and turn
## it there: it wins over the level's own spawn numbers. One per level (the first one counts).


func _get_configuration_warnings() -> PackedStringArray:
	if owner is Level:
		var first := owner.find_children("*", "PlayerStart", true, false)[0]
		if first != self:
			return PackedStringArray(["This level already starts at %s (the first one in the tree counts): delete one of them." % first.name])
	return PackedStringArray()
