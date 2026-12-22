@icon("res://assets/editor_icons/move_data.svg")
class_name PairString
extends Resource
## A string of blows two fighters share (PairDef): its beats, one after the other, never two at the same moment.

## What it's called in the Lab.
@export var label := ""
## How often they pick it, next to the others. 0 = never.
@export_range(0.0, 10.0, 0.05) var weight := 1.0
## Seconds before they can pick it again.
@export_range(0.0, 60.0, 0.5) var cooldown := 0.0
## Its blows, in order.
@export var beats: Array[PairBeat] = []
