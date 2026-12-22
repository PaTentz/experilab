@icon("res://assets/editor_icons/decor.svg")
class_name FlameLight
extends OmniLight3D
## A light that burns: it flickers and leans about like a fire's (torches, fire bowls). Turn it on and off like
## any light.

## How much its brightness jumps about (0 = a steady light).
@export_range(0.0, 1.0, 0.05) var flicker := 0.35
## How fast it does.
@export_range(0.1, 5.0, 0.1) var speed := 1.0
## How far the light wanders round its place, metres: the shadows move with it.
@export_range(0.0, 0.5, 0.01) var sway := 0.08

var _own := 0.0
var _full := 1.0
var _home := Vector3.ZERO


func _ready() -> void:
	_own = global_position.dot(Vector3(3.7, 7.1, 5.3))
	_full = light_energy
	_home = position


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001 * speed + _own
	var beat := sin(t * 11.0) * 0.35 + sin(t * 17.3 + 1.7) * 0.25 + sin(t * 5.1 + 0.4) * 0.4
	light_energy = _full * (1.0 - flicker * (0.5 - 0.5 * beat))
	position = _home + Vector3(sin(t * 6.3), sin(t * 9.1) * 0.6, cos(t * 7.7)) * sway
