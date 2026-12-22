@tool
@icon("res://assets/editor_icons/look_data.svg")
class_name HazardLook
extends Resource
## What a hazard looks like and how that shape behaves (resources/hazards/looks/, one file each):
## a saw, spikes, a barrel... A new look is a new file (and its scene), no code.

enum Shape {
	BOX,       ## a box of the hazard's size, centred on it (a blade, a block, a rock)
	ON_FLOOR,  ## a box of its size standing on its origin (spikes, fire)
	DISC,      ## a flat disc of its radius, facing along its z (a saw)
	CYLINDER,  ## a fixed upright cylinder (body_radius, body_height): a barrel, a mine
}
enum Motion {
	NONE,   ## it just sits there
	SPIN,   ## its Spin part turns: fast when on, slowly while warning (a saw)
	RISE,   ## its Spin part rises out of the floor when on, peeks out while warning; harmless until up (spikes)
	BURN,   ## its Flames burn when on, its Sparks while warning, its Light glows (fire)
	BLINK,  ## its Light blinks while warning (a barrel, a mine about to go)
}

## Its name in code (what the Lab and recordings say).
@export var id := &""
## What killed you, in the death message ("saw", "falling rock").
@export var kill_word := "hazard"
## Its look (scenes/level_kit/hazards/looks/: LookParts that fit the hazard's size and radius). Empty: none
## (a blast with no look shows only its shadow).
@export var scene: PackedScene
## Where it touches you, its warning zone and its shootable body.
@export var shape := Shape.BOX
## (CYLINDER) Its body's radius, metres.
@export var body_radius := 0.45
## (CYLINDER) Its body's height, metres.
@export var body_height := 1.2
## You can stand on it and it blocks you (a barrel, a block). Else only shots stop on it.
@export var solid := false
## It always has a body your shots land on (a barrel, a mine: shoot it and it goes off), not only
## when it's set to go off when shot.
@export var shootable := false
## How it moves.
@export var motion := Motion.NONE


## Does it size by its radius (a disc) rather than its size?
func uses_radius() -> bool:
	return shape == Shape.DISC


## Does it ignore both (a fixed body)?
func fixed_size() -> bool:
	return shape == Shape.CYLINDER
