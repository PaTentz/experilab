class_name RisingWall
extends StaticBody3D
## A wall that goes up past you (or you fall past it): run on it and it takes you up with it, for as long as it does (Wallrun). A hook
## in it goes up with it (Grapple). It stands still itself, only its look goes by: what you stand on stays still for everybody else.

var speed := 0.0          ## how fast it goes up, metres a second
var full_to := 1.0e6      ## up to this height (world, metres) it takes you along at full speed...
var gone_at := 1.0e6      ## ...and from this height on not at all: you run on it like on any wall

const LEAST := 0.5        ## slower than this (m/s) it's a wall like any other


## How fast it takes you up at this height, metres a second.
func lift_at(y: float) -> float:
	var k := 1.0 if y <= full_to else clampf((gone_at - y) / maxf(gone_at - full_to, 0.01), 0.0, 1.0)
	return speed * k if speed * k >= LEAST else 0.0
