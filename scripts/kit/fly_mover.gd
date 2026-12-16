class_name FlyMover
extends Mover
## A fighter that flies (docs/boss_kit.md, 4): straight at where it wants to be, at its
## `height` above it, no gravity, a slow bob. Flying isn't "in the air" for the fight (rip x2,
## launches): only a hit's throw is, and falling when it's knocked down.

@export var height := 3.0   ## how high above where it heads (you, its spot) it flies, metres. More = out of reach overhead; less = at your face
@export var accel := 14.0   ## how fast it gets up to speed and stops, metres per second per second (less = floatier, drifts past)
@export var arrive := 0.4   ## closer than this (metres) to where it's going counts as there
@export var bob := 0.25     ## how far it bobs up and down as it hovers, metres (0 = dead still)

## Under a floor or a roof its feet stay at least this far below it, metres. More for a tall one, or its head goes into it.
@export var room := 1.4

var way := AirPath.Way.new()   ## its way round what's between it and where it's going

## After an attack it comes down and lies on the floor until it's over (your chance). Off = it stays in the air.
@export var falls_after_attack := false


func drive(f: CharacterBody3D, goal: Vector3, speed: float, delta: float) -> void:
	var at := AirPath.over(f as Fighter, goal, height, room) if f is Fighter else goal + Vector3.UP * height
	_steer(f, way.next(f as Fighter, at, delta) if f is Fighter else at, speed, delta)


## It hovers where it is (it keeps its height, bobbing).
func hold(f: CharacterBody3D, delta: float) -> void:
	if _dropped(f):   # (knocked down: it can't hold itself up)
		super.hold(f, delta)
		return
	f.velocity.x = move_toward(f.velocity.x, 0.0, accel * delta)
	f.velocity.z = move_toward(f.velocity.z, 0.0, accel * delta)
	f.velocity.y = move_toward(f.velocity.y, _bob_speed(f), accel * delta)


func _steer(f: CharacterBody3D, at: Vector3, speed: float, delta: float) -> void:
	var to := at - f.global_position
	var want := to.normalized() * speed if to.length() > arrive else Vector3.ZERO
	want.y += _bob_speed(f)
	f.velocity = f.velocity.move_toward(want, accel * delta)


func _bob_speed(f: CharacterBody3D) -> float:
	if bob <= 0.0:
		return 0.0
	var t := Time.get_ticks_msec() / 1000.0 + float(f.get_instance_id() % 997) * 0.1   # (each its own beat)
	return cos(t * 2.0) * bob * 2.0   # (the speed of a bob of `bob` metres, a cycle every ~3 s)


func fall(f: CharacterBody3D, delta: float) -> void:
	if _dropped(f):   # (else it flies: no gravity, no floating in water)
		super.fall(f, delta)


## Knocked down: it falls like anything else until it gets up.
func _dropped(f: CharacterBody3D) -> bool:
	return f is Fighter and ((f as Fighter).is_down() or (falls_after_attack and spent(f)))


func flies_at() -> float:
	return height


func airborne(f: CharacterBody3D) -> bool:
	return _dropped(f) and not f.is_on_floor()


func distance(f: CharacterBody3D, to: Vector3) -> float:
	return f.global_position.distance_to(to)   # (straight through the air: you below it are as far as you really are)
