class_name StyleFreshDef
extends Resource
## One level of freshness (docs/style_meter.md, "Freshness"): how worn out a weapon action or a verb
## (hook punch, slam, parry...) is, and what that does to the points it earns. Using a thing wears
## it; using other things and time rest it. Lives in the style book, freshest first.

## Its name (shown as a small tag on the feed line when `tagged`).
@export var word := "FRESH"
## Everything a worn thing earns is multiplied by this (1.5 = half again, 0 = nothing).
@export_range(0.0, 3.0, 0.05, "or_greater") var mult := 1.0
## A thing is at this level while its wear is below this (the last level catches the rest).
@export_range(0.0, 20.0, 0.1, "or_greater") var wear_below := 1.0
## Show the word on the feed line (STALE, DEAD), so you know why it pays less.
@export var tagged := false
## The tag's colour.
@export var color := Color.WHITE
