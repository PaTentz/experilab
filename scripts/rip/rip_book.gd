@icon("res://assets/editor_icons/weapon_data.svg")
class_name RipBook
extends Resource
## Rip it out's data (docs/rip_it_out.md): which hits tear health out of enemies and how much,
## and how much each enemy holds. All editable in the Inspector: resources/rip/rip_book.tres.

## The rows (a weapon row wins over a hit-kind row when both answer).
@export var rows: Array[RipDef] = []
## How much of your health an enemy holds for each 1 of its own health (4: an Undertaker, 10,
## holds 40, before the cap). A fighter's file can set its own (FighterDef.rip_supply).
@export_range(0.0, 20.0, 0.1, "or_greater") var supply_share := 4.0
## The most one enemy holds, whatever its health (so a big one isn't a fountain).
@export_range(0.0, 500.0, 1.0, "or_greater") var supply_cap := 40.0
## When an enemy dies, what it still holds spills at the body: one shard per this much health.
@export_range(1.0, 50.0, 0.5, "or_greater") var burst_shard_health := 4.0


## The row for this hit, or null (it rips nothing: a gun, a burn...).
func find(kind: StringName, weapon_id: StringName, action_id: StringName, tags := PackedStringArray()) -> RipDef:
	var by_kind: RipDef = null
	for r: RipDef in rows:
		if r == null or not r.matches(kind, weapon_id, action_id, tags):
			continue
		if r.weapon != &"":
			return r
		if by_kind == null:
			by_kind = r
	return by_kind
