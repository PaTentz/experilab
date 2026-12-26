class_name StyleModDef
extends Resource
## A modifier on any style move (docs/style_meter.md, "Points"): how you did it. AIRBORNE, ON THE
## WALL, ON THE ROPE, POINT BLANK... Its word goes in front of the move ("AIRBORNE + KILL") and
## its multiplier on the points. Several stack: their multipliers multiply.

## Its name in the book.
@export var id := &""
## What the feed says.
@export var word := ""
## Points times this when it applies.
@export_range(1.0, 5.0, 0.05, "or_greater") var mult := 1.5
## When it applies, about you (in the air, wall-running, low on health, just after a perfect
## dodge...). For a shot or a throw: what you were doing when it left you. Empty: always.
@export var when: StateCheck
## Only when what you hit is at least this far (m). 0 = any. Needs a target (hits, kills).
@export_range(0.0, 200.0, 0.5, "or_greater", "suffix:m") var min_distance := 0.0
## Only when what you hit is at most this close (m). 0 = any. Needs a target (hits, kills).
@export_range(0.0, 200.0, 0.5, "or_greater", "suffix:m") var max_distance := 0.0
## Moves it never stacks on (LAST SECOND, "just after a perfect dodge", says nothing new on the
## perfect dodge itself).
@export var skip_moves: Array[StringName] = []
## It pays for plain hits too, not only for named moves (moving: in the air, on a wall, on the rope, sliding). With Different Things on.
@export var on_hits := false
## When it applies, in plain words (the style book in the Codex).
@export_multiline var hint := ""


## Does it apply? `state`: your PlayerState; `flags`: what you were doing back then (-1: now);
## `dist`: how far what you hit is (-1: no target); `move_ids`: the moves it would stack on.
func applies(state: Variant, flags := -1, dist := -1.0, move_ids: Array = []) -> bool:
	for move: Variant in move_ids:
		if skip_moves.has(move):
			return false
	if min_distance > 0.0 or max_distance > 0.0:
		if dist < 0.0:
			return false
		if min_distance > 0.0 and dist < min_distance:
			return false
		if max_distance > 0.0 and dist > max_distance:
			return false
	return when == null or when.test(state, flags)
