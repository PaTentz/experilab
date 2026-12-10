class_name Mover
extends Node
## How a fighter gets around (docs/boss_kit.md, 4): a child named "Mover". The fighter says
## where it wants to be and how fast; the mover decides how (walking, flying, not at all).
## A swarm or a giant gets its own mover, never a new kind of fighter. This base one doesn't
## move (a turret, a rooted thing): it only falls.

@export var gravity := 24.0   ## how fast it falls, metres per second per second


## Head for `goal` at up to `speed` (metres per second). Sets the fighter's velocity; the
## fighter moves itself after.
func drive(f: CharacterBody3D, _goal: Vector3, _speed: float, delta: float) -> void:
	hold(f, delta)


## Stand still (it still falls).
func hold(f: CharacterBody3D, delta: float) -> void:
	f.velocity.x = 0.0
	f.velocity.z = 0.0
	fall(f, delta)


func fall(f: CharacterBody3D, delta: float) -> void:
	if f.is_on_floor():
		f.velocity.y = minf(f.velocity.y, 0.0)
	else:
		f.velocity.y -= gravity * delta
