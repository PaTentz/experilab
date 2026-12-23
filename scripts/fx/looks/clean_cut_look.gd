class_name CleanCutLook
extends Resource
## How a sword kill cuts the body in two (Fx.cut_apart; KillLook.cut). Each enemy has its
## own: its section "Sword kill" of the Lab.

## On: an enemy you kill with the sword is cut in two, along the swing that killed it. Off: it bursts like with any other weapon.
@export var enabled := true
## On: the normal burst (flash, ring, sparks, chunks) plays too. Off: only the cut, quiet.
@export var burst_too := false

@export_group("How the halves move")
## How long the body still stands there, already cut, before the halves start to move, in seconds. 0 = at once, more = the "wait for it" moment.
@export_range(0.0, 2.0, 0.01) var wait := 0.12
## How fast the upper half slides off along the cut (m/s). More = it shoots off, less = it slips down slowly.
@export_range(0.0, 30.0, 0.1) var slide_speed := 2.2
## How fast the halves come away from each other (m/s), so you see into the cut. 0 = they only slide.
@export_range(0.0, 30.0, 0.1) var part_speed := 1.0
## How hard your swing throws both halves away from you (m/s). 0 = they drop where they stand.
@export_range(0.0, 30.0, 0.1) var throw_speed := 0.8
## How much the halves turn over as they fall. 0 = they stay upright until they hit something.
@export_range(0.0, 30.0, 0.1) var tumble := 2.6
## How fast the halves fall: 1 = normal, 0.5 = half the gravity, 0 = they float.
@export_range(0.0, 5.0, 0.05) var gravity := 1.0

@export_group("The glowing cut")
## How brightly the cut glows. 0 = no glow, just the dark inside.
@export_range(0.0, 20.0, 0.1) var glow := 4.0
## How far the glow reaches in from the edge: 0.1 = a thin hot rim, 1 = the whole cut glows.
@export_range(0.02, 1.0, 0.01) var glow_width := 0.45
## How thick the glowing line round the outside of the cut is, in centimetres (on each half). It's what you see before the halves move. 0 = none.
@export_range(0.0, 10.0, 0.1) var line := 1.2
## How long the cut takes to cool down to dark, in seconds.
@export_range(0.05, 30.0, 0.05) var cool_time := 1.6
## Off: it glows in the colour your blade has at that moment. On: the colour below.
@export var own_color := false
## The glow's colour, with Own Color on.
@export var color := Color(1.0, 0.45, 0.1)
## The colour inside the body once it has cooled.
@export var inside_color := Color(0.03, 0.03, 0.035)

@export_group("How long they stay")
## How long the halves lie there before they start to fade, in seconds (from the cut).
@export_range(0.1, 120.0, 0.1) var stay_time := 3.5
## How long they take to fade away, in seconds.
@export_range(0.0, 20.0, 0.05) var fade_out := 0.8
## How solid the halves are. 0 = gone.
@export_range(0.0, 1.0, 0.05) var opacity := 1.0


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	var out := LabKnobs.all_behind(self, {enabled = [true]})
	out["color"] = {enabled = [true], own_color = [true]}
	return out
