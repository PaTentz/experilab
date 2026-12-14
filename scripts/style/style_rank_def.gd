class_name StyleRankDef
extends Resource
## One rank of the style meter (docs/style_meter.md, section 5): a letter grade first (what you
## read at a glance, mid-fight), its word second (the flavour; starts with the letter).

## The grade: D, C, B, A, S, SS, SSS, X.
@export var letter := "D"
## Its words, each starting with the letter. Several: one is picked at random each time you reach
## the rank (inside jokes welcome).
@export var words := PackedStringArray()
## The letter's colour (the rank's colour lives in its letter only: the screen edges are for danger).
@export var color := Color.WHITE
## Style points you need to reach it.
@export_range(0.0, 10000.0, 1.0, "or_greater") var points := 100.0
## How many points it loses per second while you're at it. Higher ranks lose more: harder to keep.
@export_range(0.0, 500.0, 0.5, "or_greater") var drain := 10.0
## The life good play gives back at this rank, times this (rally, parries: the meter's
## "boosted" heals). The lowest rank stays at 1 (never less than normal: no death spiral).
@export_range(1.0, 5.0, 0.05, "or_greater") var heal_mult := 1.0
