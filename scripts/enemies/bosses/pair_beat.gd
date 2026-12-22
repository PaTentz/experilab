@icon("res://assets/editor_icons/move_data.svg")
class_name PairBeat
extends Resource
## One blow of a string two fighters share (PairString): who does it, with what, and how long after the blow before it.

enum Who { FIRST, SECOND, NEAR, BOTH }   ## (NEAR: whichever stands nearest to you)

## Which of the two: the first (its bar is the upper one), the second, whichever stands nearest to you, or both at the same moment.
@export var who := Who.FIRST
## The move it does. Several: one of them, at random.
@export var moves: Array[StringName] = []
## What it does instead when you're far off or up high (Pair's far_from, high_from). Empty = the same move.
@export var far_move := &""
## Seconds after the blow before it lands until this one does. More = you have longer to turn round.
@export_range(0.0, 5.0, 0.05) var after := 0.9
## You're in the air: it falls as you come down, not before.
@export var at_your_landing := false
