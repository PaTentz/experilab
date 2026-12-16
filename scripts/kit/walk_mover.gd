class_name WalkMover
extends Mover
## A fighter that walks (docs/boss_kit.md, 4). It goes round walls and cover on the level's
## navmesh when there is one (NavPath), straight at the goal otherwise.

@export var accel := 30.0   ## how fast it gets up to speed and stops, metres per second per second (less = heavier, slidier)
@export var arrive := 0.3   ## closer than this (metres) to where it's going counts as there

var nav := NavPath.new()
var _layers_set := false


func drive(f: CharacterBody3D, goal: Vector3, speed: float, delta: float) -> void:
	if not _layers_set:
		_layers_set = true
		_set_layers(f)
	var step := nav.next(f, goal, delta)
	if nav.leap:   # (the way goes over an enemy jump it can't take: it heads straight at the goal instead of waiting at the take-off)
		step = goal
	var to := step - f.global_position
	to.y = 0.0
	speed *= Liquid.wade_mult(f.global_position, f)   # (wading: slower)
	var want := to.normalized() * speed if to.length() > arrive else Vector3.ZERO
	f.velocity.x = move_toward(f.velocity.x, want.x, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, want.z, accel * delta)
	fall(f, delta)


func walks() -> bool:
	return true


func hold(f: CharacterBody3D, delta: float) -> void:
	f.velocity.x = move_toward(f.velocity.x, 0.0, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, 0.0, accel * delta)
	fall(f, delta)


# Lava (or another liquid you stand on) listed in its data's unaffected_by: its paths go
# across it (Greybox.nav_layers_for). Checked on its first step (its level is there by then).
func _set_layers(f: CharacterBody3D) -> void:
	var d: Variant = f.get("def")
	if d is FighterDef and not (d as FighterDef).unaffected_by.is_empty():
		nav.layers = Greybox.nav_layers_for(f)
