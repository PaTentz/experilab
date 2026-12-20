class_name Mover
extends Node
## How a fighter gets around (docs/boss_kit.md, 4): a child named "Mover". The fighter says
## where it wants to be and how fast; the mover decides how (walking, flying, not at all).
## A swarm or a giant gets its own mover, never a new kind of fighter. This base one doesn't
## move (a turret, a rooted thing): it only falls.

@export var gravity := 24.0   ## how fast it falls, metres per second per second

const FLOAT_DEPTH := 0.9   ## in deep water it floats with its feet this far under the surface


## Head for `goal` at up to `speed` (metres per second). Sets the fighter's velocity; the
## fighter moves itself after.
func drive(f: CharacterBody3D, _goal: Vector3, _speed: float, delta: float) -> void:
	hold(f, delta)


## Between two thoughts (Fighter.think_gap): on as it was going, without working the way out again. False (and nothing
## done): it has to think again now - it's there, or it's a mover that always does.
func keep_going(_f: CharacterBody3D, _delta: float) -> bool:
	return false


## Stand still (it still falls).
func hold(f: CharacterBody3D, delta: float) -> void:
	f.velocity.x = 0.0
	f.velocity.z = 0.0
	fall(f, delta)


## Falls (gravity). In deep water it floats instead: it bobs up until its middle is at the
## surface (docs/liquids.md).
func fall(f: CharacterBody3D, delta: float) -> void:
	var l := Liquid.under(f.global_position)
	if l != null and l.kind.swim and Liquid.affects(f, l) and l.surface_y() - f.global_position.y > FLOAT_DEPTH - 0.15:
		var rise := clampf((l.surface_y() - FLOAT_DEPTH - f.global_position.y) * 2.0, -2.0, 2.0)
		f.velocity.y = move_toward(f.velocity.y, rise, 30.0 * delta)
		return
	if f.is_on_floor():
		f.velocity.y = minf(f.velocity.y, 0.0)
	else:
		f.velocity.y -= gravity * delta


## Which way it looks between its moves (radians), or NAN: at you.
func faces(_f: CharacterBody3D) -> float:
	return NAN


## Is nothing in the way of this shot from `from` to where it would meet you (or to `_at`)? Only one that lives among pieces asks (WallMover).
func clear_shot(_f: CharacterBody3D, _v: VolleyDef, _from: Vector3, _at := Vector3.INF) -> bool:
	return true


## How fast it goes by itself, steadily, where you could send something ahead of it (a cut sent back: Sword). Zero: aim right at it.
func runs_at(_f: CharacterBody3D) -> Vector3:
	return Vector3.ZERO


## Does this hit take it off where it holds on (a wall: WallMover)? Then it's open.
func comes_off(_f: CharacterBody3D, _hit: HitInfo) -> bool:
	return false


## Knocked down: it drops from where it holds on. Seconds until it lies on the ground (0: it was on it).
func knocked_off(_f: CharacterBody3D) -> float:
	return 0.0


## Does a hit reach it where it is now? (Under the floor: only what shakes the floor, BurrowMover.)
func lets_hit(_f: CharacterBody3D, _hit: HitInfo) -> bool:
	return true


## How high over where it's told to go it keeps itself (a flyer; 0 = on the ground).
func flies_at() -> float:
	return 0.0


## It gets to another floor on foot, or leaping (FighterFloors). Not what flies, stands still, or has its own way.
func walks() -> bool:
	return false


## It can do nothing from where it is: somewhere else next (DoorMover).
func leave(_f: CharacterBody3D) -> void:
	pass


## Is it where it can attack from? (One that lives in doors first gets to one: DoorMover.)
func settled(_f: CharacterBody3D) -> bool:
	return true


## Can't hold itself up: knocked down, or it just attacked and hasn't got its breath back.
static func spent(f: CharacterBody3D) -> bool:
	var who := f as Fighter
	return who != null and (who.is_down() or (who.move != null and who.move.is_attack() and who.stage == Fighter.Stage.RECOVER))


## Is it off the ground the way that counts in a fight (launched, falling, jumping)? A walker
## or a rooted one: not on the floor. A flyer: never just for flying (FlyMover).
func airborne(f: CharacterBody3D) -> bool:
	return not f.is_on_floor()


## How far `to` is for it: on the ground, along the ground (height left out: you on a ledge
## above it are as near as straight ahead); a flyer counts height too.
func distance(f: CharacterBody3D, to: Vector3) -> float:
	var d := to - f.global_position
	d.y = 0.0
	return d.length()


## A move's own step (Fighter._step: metres a second forward, and to its right), this tick. False = it steps along the ground as usual.
func steps(_f: CharacterBody3D, _step: Vector2, _delta: float) -> bool:
	return false
