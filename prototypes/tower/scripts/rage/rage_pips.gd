class_name RagePips
extends Node2D

# THE DRY FLOOR's fuel gauge: one pip per fling charge, drawn just above the knight, so the player
# and a stream viewer can read the fuel at a glance (a rule the player cannot see would be unfair).
# Redraws only when the count changes; the manager moves it with the knight.

const GAP := 5.0
const R := 1.5
const FULL := Color(1.0, 0.86, 0.35)
const EMPTY := Color(1.0, 1.0, 1.0, 0.25)
const SLOTS := 3   # Player.FUEL_CHARGES

var _count := -1


func _init() -> void:
	top_level = true
	z_index = 2


func show_count(n: int) -> void:
	if n != _count:
		_count = n
		queue_redraw()


func _draw() -> void:
	if _count < 0:
		return
	var slots := maxi(SLOTS, _count)
	var x0 := -(slots - 1) * GAP * 0.5
	for k in slots:
		draw_circle(Vector2(x0 + k * GAP, 0.0), R, FULL if k < _count else EMPTY)
