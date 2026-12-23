class_name FloorBreakLook
extends Resource
## How the floor breaks where something heavy lands (Fx.break_floor): cracks that shoot out, glow and cool down, and
## fade away after a while. The pieces that jump out of it are a SparkLook of their own (Fx.slam_pieces).

## The floor cracks. Off: it stays whole.
@export var enabled := true
## How solid the cracks are: 1 = solid, 0 = gone.
@export_range(0.0, 1.0, 0.05) var opacity := 1.0

@export_group("How far they go")
## How far the cracks go after a high fall: 1 = as far as the slam hits, 2 = twice as far. Only the look.
@export_range(0.1, 5.0, 0.05) var size := 1.3
## How big it is after the shortest fall, as a share of that. 1 = every slam looks the same, 0.2 = a low one barely marks the floor. The pieces follow it too.
@export_range(0.1, 1.0, 0.05) var low_fall := 0.45
## How high you have to fall from for the biggest one, in metres. Less = big ones come sooner.
@export_range(2.0, 150.0, 1.0) var full_fall := 25.0

@export_group("Time")
## How long the cracks take to shoot out, in seconds. 0 = they're there at once.
@export_range(0.0, 1.0, 0.01) var grow_time := 0.08
## How long they stay before they start to fade, in seconds.
@export_range(0.0, 60.0, 0.5) var stay := 4.0
## How long they take to fade away, in seconds.
@export_range(0.05, 10.0, 0.05) var fade_out := 1.5
## The most broken spots at once; the oldest goes when a new one comes.
@export_range(1, 40) var most := 8

@export_group("Glow")
## How brightly the cracks glow as they open (in the Slam Color). 0 = just dark cracks.
@export_range(0.0, 20.0, 0.1) var glow := 5.0
## How long they take to cool down to dark, in seconds.
@export_range(0.05, 10.0, 0.05) var glow_time := 1.2


## How big a break after a fall of `height` metres is: low_fall for the shortest, 1 from full_fall on.
func share(height: float) -> float:
	return lerpf(low_fall, 1.0, sqrt(clampf(height / maxf(full_fall, 0.1), 0.0, 1.0)))


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	return LabKnobs.all_behind(self, {enabled = [true]})
