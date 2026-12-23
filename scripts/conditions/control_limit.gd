class_name ControlLimit
extends RefCounted
## Keeps one body from being locked down for good. Each condition that takes control away (ConditionDef.control:
## frozen, shocked, launched) makes the next one's meter bigger, and after a few in a row none can land for a while
## (the Lab's Status effects tab: Conditions.control_grow, control_limit, control_rest, control_window). Conditions
## has one per body.

var rest_until := -100.0   ## none can land before this (Fx.now)
var _in_a_row := 0
var _last := -100.0        ## when the last one landed


## None can land now.
func resting() -> bool:
	return Fx.now() < rest_until


## One lands now, for `time` seconds.
func landed(time: float) -> void:
	var now := Fx.now()
	if now - _last > Conditions.control_window:
		_in_a_row = 0
	_in_a_row += 1
	_last = now
	if _in_a_row >= Conditions.control_limit:
		rest_until = now + time + Conditions.control_rest
		_in_a_row = 0


## How much bigger the next one's meter is. (Long enough since the last one, and it's as it was.)
func meter_mult() -> float:
	if Fx.now() - _last > Conditions.control_window:
		return 1.0
	return 1.0 + Conditions.control_grow * float(_in_a_row)
