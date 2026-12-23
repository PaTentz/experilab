class_name SparkLook
extends Resource
## How a burst of sparks looks and flies (explosions, kills, hits, parries: resources/fx/). Fx.spray
## throws it, on the graphics card, so thousands cost next to nothing. Each is a section of the
## Lab's Hits & kills tab.

enum Pattern { ALL_AROUND, DOME, JET, FLAT_RING }

@export_group("Sparks")
## How many sparks fly out. 0 = none. Type any number: thousands are fine.
@export_range(0, 5000, 1) var count := 100
## How thick a spark is: 1 = about 8 cm.
@export_range(0.05, 20.0, 0.05) var size := 1.0
## How different they are in size: 0 = all the same, 1 = from tiny to full size.
@export_range(0.0, 1.0, 0.05) var size_variation := 0.5
## How long they're stretched along their flight, in seconds of it: 0 = little cubes that tumble, 0.03 = short streaks, 0.2 = long lines. Faster ones are longer.
@export_range(0.0, 1.0, 0.005) var streak := 0.0
## How fast the cubes tumble (only without streaks). 0 = they don't turn.
@export_range(0.0, 60.0, 0.5) var spin := 10.0
## How solid they are: 1 = solid, 0.5 = you see through them, 0 = gone.
@export_range(0.0, 1.0, 0.05) var opacity := 1.0
## How brightly they shine. 1 = their plain colour, more = they glow.
@export_range(0.0, 20.0, 0.1) var brightness := 1.0
## Off: they take the colour of what made them. On: the two colours below.
@export var own_colors := false
## One of their two colours, with Own Colors on.
@export var color_1 := Color(1.0, 0.85, 0.4)
## The other one.
@export var color_2 := Color(1.0, 0.4, 0.1)

## On: thin splinters, pointed at both ends. Off: little blocks.
@export var splinters := false
## How far they cool down as they fly: from what they are at the start through dark red to black. 0 = they keep their colour, 1 = black at the end.
@export_range(0.0, 1.0, 0.05) var cools := 0.0

@export_group("How they fly out")
## Which way they go. All around: a ball of sparks. Dome: the upper half of it. Jet: one way (up for explosions and kills, the way your hit went for hits), as wide as Spread. Flat ring: outward along the ground.
@export var pattern := Pattern.ALL_AROUND
## How wide a jet is, or how far a flat ring strays from flat, in degrees. Small = tight, 90 = very wide. (All around and Dome don't use it.)
@export_range(0.0, 180.0, 1.0) var spread := 45.0
## How fast they fly out, in metres per second.
@export_range(0.0, 200.0, 0.5) var speed := 20.0
## How different their speeds are: 0 = all the same, so they make a clean shell; 1 = from standing still to full speed, so they fill the middle too.
@export_range(0.0, 1.0, 0.05) var speed_variation := 0.6
## An extra throw upward, in metres per second. Below 0 = downward.
@export_range(-50.0, 100.0, 0.5) var upward := 0.0
## How far from the middle they start, as a share of the explosion's size (for the rest, in metres). 0 = all from one point.
@export_range(0.0, 2.0, 0.05) var start_distance := 0.0
## How long they keep coming out, in seconds. 0 = all at once.
@export_range(0.0, 5.0, 0.05) var spray_time := 0.0

@export_group("Flight")
## How long a spark lasts, in seconds.
@export_range(0.05, 10.0, 0.05) var time := 0.6
## How far out they can go, in metres: they shrink away as they get there. 0 = no limit, they go as far as their speed and time take them.
@export_range(0.0, 200.0, 0.1) var max_distance := 0.0
## How different that is from spark to spark: 0 = they all go at once, 1 = some go right away.
@export_range(0.0, 1.0, 0.05) var time_variation := 0.4
## When they start to shrink away: 0 = from the start, 0.9 = full size almost to the end.
@export_range(0.0, 0.95, 0.05) var shrink_from := 0.0
## How hard they fall. 10 = like real things, 0 = they fly straight, below 0 = they float up.
@export_range(-30.0, 100.0, 0.5) var gravity := 12.0
## How fast the air slows them down. 0 = not at all, 3 = they shoot out and then hang there.
@export_range(0.0, 20.0, 0.1) var slow_down := 0.0
## How much they bounce off the ground under them. 0 = they fall through it, 0.5 = they hop, 1 = they keep all their speed.
@export_range(0.0, 1.0, 0.05) var bounce := 0.0

## What of another section it needs to do anything at all (LabKnobs lab_needs); set by who puts it in the Lab.
var only_with := {}
var lumps := false   ## it throws lumps of stone, never streaks (EffectBook)


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var out := LabKnobs.all_behind(self, only_with) if not only_with.is_empty() else {}
	var own := {color_1 = {own_colors = [true]}, color_2 = {own_colors = [true]}, spread = {pattern = [Pattern.JET, Pattern.FLAT_RING]}}
	if not lumps:
		own["spin"] = {streak = [0.0]}
	for setting: String in own:
		out[setting] = (own[setting] as Dictionary).merged(only_with)
	return out
