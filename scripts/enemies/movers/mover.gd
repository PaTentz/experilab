class_name Mover
extends Node
## How a fighter gets around (docs/boss_kit.md, "Getting around"): a child named "Mover". The fighter says
## where it wants to be and how fast; the mover decides how (walking, flying, not at all).
## A swarm or a giant gets its own mover, never a new kind of fighter. This base one doesn't
## move (a turret, a rooted thing): it only falls.

@export var gravity := 24.0   ## how fast it falls, metres per second per second

const FLOAT_DEPTH := 0.9   ## in deep water it floats with its feet this far under the surface


## Head for `goal` at up to `speed` (metres per second). Sets the fighter's velocity; the
## fighter moves itself after.
func drive(f: Fighter, _goal: Vector3, _speed: float, delta: float) -> void:
	hold(f, delta)


## Head for just that point: one that flies comes down (or up) to it, instead of its height over it.
func drive_at(f: Fighter, point: Vector3, speed: float, delta: float) -> void:
	drive(f, point, speed, delta)


## Between two thoughts (Fighter.think_gap): on as it was going, without working the way out again. False (and nothing
## done): it has to think again now - it's there, or it's a mover that always does.
func keep_going(_f: Fighter, _delta: float) -> bool:
	return false


## Stand still (it still falls).
func hold(f: Fighter, delta: float) -> void:
	f.velocity.x = 0.0
	f.velocity.z = 0.0
	fall(f, delta)


## Falls (gravity). In deep water it floats instead: it bobs up until its middle is at the
## surface (docs/liquids.md).
func fall(f: Fighter, delta: float) -> void:
	var l := Liquid.under(f.global_position)
	if l != null and l.kind.swim and Liquid.affects(f, l) and l.surface_y() - f.global_position.y > FLOAT_DEPTH - 0.15:
		var rise := clampf((l.surface_y() - FLOAT_DEPTH - f.global_position.y) * 2.0, -2.0, 2.0)
		f.velocity.y = move_toward(f.velocity.y, rise, 30.0 * delta)
		return
	if f.is_on_floor():
		f.velocity.y = minf(f.velocity.y, 0.0)
	else:
		f.velocity.y -= gravity * delta


## Does a hit reach it where it is now? (Under the floor: only what shakes the floor, BurrowMover.)
func lets_hit(_f: Fighter, _hit: HitInfo) -> bool:
	return true


## How high over where it's told to go it keeps itself (a flyer; 0 = on the ground).
func flies_at() -> float:
	return 0.0


## It gets to another floor on foot, or leaping (FighterFloors). Not what flies, stands still, or has its own way.
func walks() -> bool:
	return false


## It takes off, or comes down to land (WalkFlyMover: from its moves). Did it?
func take_off(_f: Fighter) -> bool:
	return false


func land(_f: Fighter) -> bool:
	return false


## The animation that shows how it stands with nothing to do.
func pose() -> StringName:
	return &"RESET"


## How long it has been where it is now, on the ground or in the air (seconds).
func been(f: Fighter) -> float:
	return f.clock


## Can it do this move from where it is now (MoveDef.only_from, a take-off with a roof right over it...)?
func allows(_f: Fighter, m: MoveDef) -> bool:
	return from_here(m)


## Is it on the ground, or in the air, as this move needs (MoveDef.only_from)?
func from_here(m: MoveDef) -> bool:
	return m.only_from == MoveDef.From.ANYWHERE or (m.only_from == MoveDef.From.AIR) == (flies_at() > 0.0)


## Not fighting and far from everybody, may it sleep where it is now?
func can_rest(f: Fighter) -> bool:
	return not airborne(f)


## The height of a place it goes to beside itself (circling you, a step back from you).
func level(f: Fighter) -> float:
	return f.global_position.y


## How far `to` is, as it keeps its distance (FighterDef.keep_distance).
func spacing(f: Fighter, to: Vector3) -> float:
	return distance(f, to)


## How fast it gets up to speed, metres per second per second.
func picks_up() -> float:
	return 1000.0


## It was put somewhere else (Fighter.place_at).
func placed(_f: Fighter) -> void:
	pass


## It can do nothing from where it is: somewhere else next (DoorMover).
func leave(_f: Fighter) -> void:
	pass


## Is it where it can attack from? (One that lives in doors first gets to one: DoorMover.)
func settled(_f: Fighter) -> bool:
	return true


## Can't hold itself up: knocked down, or it just attacked and hasn't got its breath back.
static func spent(f: Fighter) -> bool:
	return f.is_down() or (f.move != null and f.move.is_attack() and f.stage == Fighter.Stage.RECOVER)


## Is it off the ground the way that counts in a fight (launched, falling, jumping)? A walker
## or a rooted one: not on the floor. A flyer: never just for flying (FlyMover).
func airborne(f: Fighter) -> bool:
	return not f.is_on_floor()


## How far `to` is for it: on the ground, along the ground (height left out: you on a ledge
## above it are as near as straight ahead); a flyer counts height too.
func distance(f: Fighter, to: Vector3) -> float:
	var d := to - f.global_position
	d.y = 0.0
	return d.length()
