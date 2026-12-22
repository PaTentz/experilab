@icon("res://assets/editor_icons/enemy_data.svg")
class_name PhaseDef
extends Resource
## A phase of a fighter after its first (docs/boss_kit.md, "Phases"): the FighterDef lists them in
## order. When its health falls to `at_health`, the rules change: moves come and go, it gets
## faster, it opens with a move, the arena changes (events), it starts answering how you fight.

## Starts when its health falls to this share of its full health (0.5 = half).
@export_range(0.0, 1.0) var at_health := 0.5
## Moves it gets from now on (each needs its animation in the Moves player, like any move).
@export var add_moves: Array[MoveDef] = []
## Moves it stops using from now on (picked, as follow-ups, by its reflexes, as openings).
@export var remove_moves: Array[StringName] = []
## How fast it is from now on: its moves' animations and its walking, times this (1.2 = 20%
## faster: shorter wind-ups, less time to read them).
@export_range(0.1, 3.0, 0.05) var speed := 1.0
## How it gets there: it cuts the floor out of the hall and you both fall into the arena's next place (FightArena.places). Nothing takes it
## under its mark before that. In an arena without that place the phase never comes. Empty = it just begins.
@export var last_act: LastActDef
## How it gets there: it stands, sheds its hide and drinks the light of the place (ShedDef); from then on it's dark, and what was under the
## hide hangs dead off its blade. Nothing takes it under its mark before that. Empty = it just begins.
@export var sheds: ShedDef
## From now on a parry doesn't open it at once: it answers, faster each time, and opens when you win that (RallyDef). Empty = a parry opens it.
@export var rally: RallyDef
## The move it opens the phase with (a roar, a leap away); empty = none.
@export var opening_move := &""
## Named changes it asks of its arena ("floor_falls"); the arena kit answers them.
@export var events := PackedStringArray()
## From now on its moves made for one of your habits come more often when you have that
## habit (MoveDef.habit): it adapts to how you fight.
@export var answers_habits := false
## Music from this phase on (the fight's track changes: louder, faster). Empty = no change.
@export var music: AudioStream
## A new name from this phase on, on its bar ("the hollow king" becomes "the king
## unbound"); empty = it keeps its name.
@export var title := ""
