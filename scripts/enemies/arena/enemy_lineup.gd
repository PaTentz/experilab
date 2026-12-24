@tool
class_name EnemyLineup
extends Resource
## Who comes in together in a hall where you choose who you fight (PickArena.lineups).

## Its name on the screen.
@export var title := ""
## One line about it, under the name.
@export var about := ""
## Who comes: one entry per kind of enemy, and how many.
@export var who: Array[PackEntry] = []
