class_name EnemySpot
extends Marker3D
## A place enemies come from (a level part: scenes/parts/enemy_spot.tscn; see docs/level_parts.md).
## The level's Encounters picks up every one in the scene when it starts.
##   - `kind` empty: now and then an enemy from this district's mix is sent here, out of your
##     sight (only ones that fit `slot`).
##   - `kind` set: a set piece: that enemy waits here from the start and comes back after dying.

## What fits here: "ground" = walkers, "roof" = snipers, mortars, chargers, "air" = floaters.
@export_enum("ground", "roof", "air") var slot := "ground"
## Whose enemy mix it sends ("plaza", "alley", "pit"...: Encounters.POOLS). Empty = the plaza's.
@export var district := ""
## A set piece: this enemy kind waits here ("charger", "turret", "sniper": a FoeDef's
## encounter_name). Empty = not a set piece: enemies are sent here now and then.
@export var kind := ""
## (set pieces) It notices you only this near (metres); a turret shoots only this far. 0 = its own.
@export var notice_range := 0.0


func _ready() -> void:
	add_to_group("enemy_spots")


## As Encounters takes it: a spot {pos, slot, district}, or a set piece {kind, pos (, range)}.
func as_point() -> Dictionary:
	return {"pos": global_position, "slot": slot, "district": district if district != "" else "plaza"}


func as_set_piece() -> Dictionary:
	var f := {"kind": kind, "pos": global_position}
	if notice_range > 0.0:
		f["range"] = notice_range
	return f
