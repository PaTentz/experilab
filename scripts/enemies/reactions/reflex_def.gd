@icon("res://assets/editor_icons/move_data.svg")
class_name ReflexDef
extends Resource
## One reflex of a fighter (docs/boss_kit.md, "Answering you"): when it sees you do something (a threat
## from the threat reader), it answers with a move - a sidestep when you aim, a backstep when
## you close in, a punish when you heal. Like a person: it needs a moment to read it, it
## doesn't always react, and it can't react to everything (the Reflexes node's budget).
## The fighter's Reflexes node lists them.

## What it reacts to (any of these).
@export_flags("Aiming at it", "Aiming at its weak spot", "Charging a shot", "Shooting near it",
	"Closing in", "Swinging", "Dashing", "Slamming", "Hooked", "Healing", "Above it",
	"Something lobbed", "A blast coming", "A blink", "You land", "You dash (any way)",
	"You hook anything") var threats := 0
## The move it answers with (one of its moves; usually weight 0, a reflex only).
@export var move := &""
## Seconds it has to see the threat before it reacts (its reaction time: less = sharper).
@export var read_time := 0.2
## The chance (0..1) it reacts, once per time it sees the threat.
@export_range(0.0, 1.0) var chance := 0.5
## Seconds before this reflex can fire again.
@export var cooldown := 3.0
## Only when you're within this many metres (0 = any distance).
@export var max_range := 0.0
## It plays by the rules of its own attacks: only in the move's range, when it can see you, off
## cooldown, and when it's its turn (attack tickets). Off = it answers no matter what (a dodge).
@export var waits_turn := false
