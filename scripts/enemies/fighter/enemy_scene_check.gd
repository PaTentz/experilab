@tool
@icon("res://assets/editor_icons/enemy_part.svg")
class_name EnemySceneCheck
extends Node
## The "Check" in every enemy's scene: in Godot it wears a yellow triangle as long as something about that enemy is wrong; hold the mouse over
## it to read what (FighterCheck). It looks again each time you save the scene. In the game it does nothing.


func _notification(what: int) -> void:
	if what == NOTIFICATION_EDITOR_POST_SAVE:
		update_configuration_warnings()


func _get_configuration_warnings() -> PackedStringArray:
	return FighterCheck.problems(owner) if owner != null else PackedStringArray()
