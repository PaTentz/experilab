class_name RisingWall
extends StaticBody3D
## A wall that goes up past you (or you fall past it): run on it and it takes you up with it, for as long as it does (Wallrun). A hook
## in it goes up with it (Grapple). It stands still itself, only its look goes by: what you stand on stays still for everybody else.

var speed := 0.0          ## how fast it goes up, metres a second
var full_to := 1.0e6      ## up to this height (world, metres) it takes you along at full speed...
var gone_at := 1.0e6      ## ...and from this height on not at all: you run on it like on any wall

var radius := 0.0         ## it goes all the way round its middle, this far from it, metres (0: it's no round wall): a fighter can live on it (WallMover)
var floor_y := 0.0        ## how high you are in there (world, metres): a fighter that lives on it goes by this

const LEAST := 0.5        ## slower than this (m/s) it's a wall like any other


## The round wall of this arena, or null.
static func round_in(arena: Node) -> RisingWall:
	for n in arena.find_children("*", "RisingWall", true, false):
		if (n as RisingWall).radius > 0.0:
			return n as RisingWall
	return null


## How fast it takes you up at this height, metres a second.
func lift_at(y: float) -> float:
	var k := 1.0 if y <= full_to else clampf((gone_at - y) / maxf(gone_at - full_to, 0.01), 0.0, 1.0)
	return speed * k if speed * k >= LEAST else 0.0
