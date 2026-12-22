@tool
@icon("res://assets/editor_icons/enemy_spot.svg")
class_name PackEntry
extends Resource
## One kind of enemy in a group, and how many (EnemyGroup.pack): a mixed pack is a few of these.

## The enemy (a fighter scene: scenes/enemies/...). Empty = nothing comes.
@export var fighter: PackedScene:
	set(v):
		fighter = v
		emit_changed()
## Its data, if not the scene's own (another kind on the same body). Empty = the scene's.
@export var def: FighterDef
## How many come.
@export_range(1, 30) var count := 1
