@tool
@icon("res://assets/editor_icons/shot_data.svg")
class_name SlitDef
extends HitPayload
## What a flying cut (ShotDef.slit) cuts open in the floor and the wall when it misses you (docs/boss_kit.md, "Shots, floor blades and burning lines"): a burning line where it
## went. A moment later blades come up through all of it at once, and a dark scar stays. It burns in the colour of what you can only dodge
## (AttackColors) and fills up until they come, as the floor does before a floor stab. If the cut gets you, or you open its fighter, the line
## goes out and nothing comes. What it does when it gets you is the shared HitPayload.

## Off = the cut leaves nothing behind.
@export var on := true
## Its name for you ("Killed by: the blade burning line").
@export var label := "burning line"

@export_group("Where")
## How far to each side of the line it hurts, metres. More = you have to get further away from it.
@export_range(0.2, 5.0, 0.05) var radius := 0.9
## How high the blades reach out of the floor (and how far out of the wall), metres: a jump over this is out of it.
@export_range(0.3, 10.0, 0.1) var height := 1.8

@export_group("When")
## Seconds the line burns before the blades come, from when the cut has reached the wall. More = more time to get off it.
@export_range(0.1, 10.0, 0.05) var warn := 1.0
## Seconds they can hurt you as they come up.
@export_range(0.02, 1.0, 0.01) var hurts_for := 0.12
## Seconds they stay up after that; then they sink back.
@export_range(0.0, 5.0, 0.05) var stays := 0.3

@export_group("The scar it leaves")
## How many scars stay in the floor and walls at most: then the oldest closes. More = the place looks more cut up, 0 = none stays. They never hurt.
@export_range(0, 60) var scars := 24
## How wide a scar is, metres. Only a look.
@export_range(0.02, 1.0, 0.01) var scar_width := 0.16

@export_group("Look and sound")
## What comes up: its point along -Z, its root at its origin.
@export var mesh: Mesh
## Metres from one blade to the next. Less = a denser row. Only a look: it hurts all along the line.
@export_range(0.3, 5.0, 0.05) var spacing := 0.6
## The sound as the line starts burning.
@export var warn_sound: SoundDef
## The sound of them coming up.
@export var up_sound: SoundDef


## The Lab leaves out what does nothing on it: it isn't thrown at you from anywhere, so it can't drag you there.
func lab_leaves_out() -> Array:
	return ["pull"]
