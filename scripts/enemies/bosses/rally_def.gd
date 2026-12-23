class_name RallyDef
extends Resource
## The rally of a phase (PhaseDef.rally; docs/bosses.md, "The rally"): you parry it, or send its cut back, and instead of lying open it catches that and
## answers at once, faster each time, until one of you misses. Win it and it's open. Its answers are moves it already has (Rally plays it).

## Off = your parry opens it at once, as before this phase.
@export var on := true
## How many parries in a row open it. 1 = the first one does (no rally); more = a longer exchange.
@export_range(1, 10) var parries := 3
## Seconds from your parry to the blow it answers with. Less = it's back at you sooner.
@export_range(0.2, 2.0, 0.01) var first_answer := 0.5
## How much sooner each answer after that comes. 0 = all the same, 0.2 = each a fifth sooner than the one before.
@export_range(0.0, 0.6, 0.01) var faster_each_time := 0.15
## Nearer than this (metres) it answers with its blade; further off it sends your cut back and comes running.
@export_range(0.0, 30.0, 0.5) var up_close := 7.0

## What it answers with up close, and from further off (moves of its own; empty = no rally from there, it opens).
@export var near_move := &""
@export var far_move := &""


## (The Lab) What does nothing with it switched off.
func lab_needs() -> Dictionary:
	var out := {}
	for k: String in ["parries", "first_answer", "faster_each_time", "up_close"]:
		out[k] = {"on": [true]}
	return out
