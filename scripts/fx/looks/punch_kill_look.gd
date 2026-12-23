class_name PunchKillLook
extends Resource
## How an enemy killed with your fist flies off whole and breaks on what it hits (Fx.throw_body;
## KillLook.punch). Each enemy has its own: its section "Punch kill" of the Lab.

## On: an enemy you kill with a punch (or a parry with your fist) flies off in one piece, the way you look, and breaks on what it hits. Off: it bursts where it stands, like with any other weapon.
@export var enabled := true

@export_group("The flight")
## How fast the body flies off your fist (m/s). More = it shoots across the room.
@export_range(0.0, 100.0, 0.5) var speed := 22.0
## How much faster it flies after a hook punch (hook an enemy, punch as you arrive): 1 = the same, 2 = twice as fast.
@export_range(0.1, 5.0, 0.05) var hook_punch_mult := 1.5
## How hard it's also thrown upward (m/s). More = a higher arc, 0 = straight the way you look.
@export_range(0.0, 50.0, 0.5) var lift := 3.0
## How fast it turns over as it flies. 0 = it flies stiff.
@export_range(0.0, 50.0, 0.5) var tumble := 9.0
## How fast it falls: 1 = normal, 0.5 = half the gravity (it flies further), 0 = a straight line.
@export_range(0.0, 5.0, 0.05) var gravity := 1.0
## How solid the flying body is. 0 = gone.
@export_range(0.0, 1.0, 0.05) var opacity := 1.0

@export_group("Breaking")
## How hard it has to hit a wall or the floor to break (m/s lost in the hit). Less = it breaks at the first touch, more = it bounces and rolls first. Once it has nearly stopped, it breaks anyway.
@export_range(0.0, 50.0, 0.5) var break_at := 5.0
## How fast its pieces fly when it breaks (m/s).
@export_range(0.0, 50.0, 0.5) var pieces_speed := 9.0
## On: the normal burst of a kill (flash, ring, sparks, chunks) plays where it breaks. Off: only its pieces.
@export var burst := true
## In the open, with nothing to hit: it breaks in the air once it's this far from where you punched it, in metres.
@export_range(1.0, 500.0, 1.0) var farthest := 40.0
## The same by time: it breaks in the air after this many seconds (a body thrown straight up, or falling off the map).
@export_range(0.2, 30.0, 0.1) var longest_flight := 3.0


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	return LabKnobs.all_behind(self, {enabled = [true]})
