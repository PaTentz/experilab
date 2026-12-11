class_name WalkMover
extends Mover
## A fighter that walks (docs/boss_kit.md, 4). It goes round walls and cover on the level's
## navmesh when there is one (NavPath), straight at the goal otherwise.

@export var accel := 30.0   ## how fast it gets up to speed and stops, metres per second per second (less = heavier, slidier)
@export var arrive := 0.3   ## closer than this (metres) to where it's going counts as there

var nav := NavPath.new()


func drive(f: CharacterBody3D, goal: Vector3, speed: float, delta: float) -> void:
	var to := nav.next(f, goal, delta) - f.global_position
	to.y = 0.0
	speed *= Liquid.wade_mult(f.global_position)   # (wading: slower)
	var want := to.normalized() * speed if to.length() > arrive else Vector3.ZERO
	f.velocity.x = move_toward(f.velocity.x, want.x, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, want.z, accel * delta)
	fall(f, delta)


func hold(f: CharacterBody3D, delta: float) -> void:
	f.velocity.x = move_toward(f.velocity.x, 0.0, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, 0.0, accel * delta)
	fall(f, delta)
