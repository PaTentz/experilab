@tool
class_name EnemySpot
extends Marker3D
## Where an enemy of an EnemyGroup stands as it comes in: put it under the group, one per enemy
## (scenes/level_kit/enemies/enemy_spot.tscn; docs/level_parts.md). A Path3D under it is walked by
## whoever stands there. On its own it does nothing, except in VERTIGO: online players who die come
## back at its spots; and in a layout of the endless mode (ArenaLayout): enemies come in at them.

## What fits here: "ground" = walkers, "roof" = whoever shoots from up high, "air" = flyers. A group with
## keep_off set sends an enemy only to another spot of the same slot.
@export_enum("ground", "roof", "air") var slot := "ground"
## The part of the city it's in ("plaza", "alley", "pit"...). Empty = the plaza. Only a note for now.
@export var district := ""


func _get_configuration_warnings() -> PackedStringArray:
	if owner == null or get_parent() is EnemyGroup or owner is ArenaLayout or owner.has_method(&"respawn_spots"):   # (VERTIGO: VertigoLevel.respawn_spots)
		return PackedStringArray()
	return PackedStringArray(["No enemy comes here: put it under an EnemyGroup."])


## As a level lists it: {pos, slot, district}.
func as_point() -> Dictionary:
	return {"pos": global_position, "slot": slot, "district": district if district != "" else "plaza"}
