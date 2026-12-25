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
## How many of them may attack you at the same time, in tickets (most enemies take 2 each, a few 1 or 3). More = a crowd that's all over you, less = they
## take turns. 0 = as the hall's own At Once says.
@export_range(0, 40) var at_once := 0
