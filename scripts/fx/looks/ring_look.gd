class_name RingLook
extends Resource
## How a ring along the ground looks (Fx.shockwave): a slam's, a double jump's, a parry's, a
## jump pad's... (resources/fx/): one file each, its own section of the Lab with the thing that makes it.

## How solid the ring is: 1 = solid, 0 = gone.
@export_range(0.0, 1.0, 0.05) var opacity := 1.0
## How far it goes: 1 = normal (a slam's: as far as it hits), 2 = twice as far. Only the look.
@export_range(0.1, 20.0, 0.05) var size := 1.0
## How wide the ring is, as a share of its size: 0.02 = a thin line, 0.15 = normal, 1 = filled to the middle.
@export_range(0.01, 1.0, 0.01) var width := 0.15
## How long it takes to get there, in seconds.
@export_range(0.02, 5.0, 0.01) var grow_time := 0.25
## How long it takes to fade out, in seconds.
@export_range(0.02, 10.0, 0.01) var fade_out := 0.3
## How solid the puff of dust in the middle is. 0 = none.
@export_range(0.0, 1.0, 0.05) var dust := 1.0
## Off: it has the colour of what made it. On: the colour below.
@export var own_color := false
## Its colour, with Own Color on.
@export var color := Color(1.0, 0.8, 0.4)


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	return {color = {own_color = [true]}}
