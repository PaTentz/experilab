class_name BurntKillLook
extends Resource
## How an enemy killed by an explosion burns away whole, like paper (Fx.burn_away;
## KillLook.burn). Each enemy has its own: its section "Explosion kill" of the Lab.

## On: an enemy killed by an explosion (your grenade, a barrel...) stays in one piece and burns away like paper, starting where the blast hit it. Off: it bursts into pieces, like with any other weapon.
@export var enabled := true
## On: the normal burst of a kill (flash, ring, sparks, chunks) plays as well. Off: only the explosion and the burning.
@export var burst_too := false

@export_group("The burning")
## How long it takes to burn away completely, in seconds.
@export_range(0.1, 30.0, 0.05) var burn_time := 1.8
## How long after the explosion it catches fire, in seconds. More = the explosion's flash is gone before it starts.
@export_range(0.0, 10.0, 0.05) var wait := 0.15
## In how many places it catches fire. 1 = only where the blast hit it; more = also from its far ends, like paper burning in from its sides.
@export_range(1, 8, 1) var starts := 4
## How ragged the burning edge is. 0 = smooth and round, more = it eats in with deep bites and holes.
@export_range(0.0, 3.0, 0.05) var ragged := 0.5
## How fine those bites are. Less = a few big ones, more = many small ones.
@export_range(0.5, 50.0, 0.5) var grain := 6.0

@export_group("How it looks")
## How thick the glowing edge is, in centimetres.
@export_range(0.0, 50.0, 0.5) var edge := 3.5
## How wide the burnt black strip ahead of it is, in centimetres.
@export_range(0.0, 100.0, 1.0) var scorch := 16.0
## How brightly the edge and the flakes glow.
@export_range(0.0, 50.0, 0.5) var glow := 6.0
## The colour of the fire.
@export var color := Color(1.0, 0.36, 0.06)
## How strongly the burning body lights up the place around it. 0 = not at all.
@export_range(0.0, 30.0, 0.1) var light := 1.5
## How solid the burning body is. 0 = gone.
@export_range(0.0, 1.0, 0.05) var opacity := 1.0

@export_group("Flakes")
## How many glowing flakes come off it while it burns. 0 = none.
@export_range(0, 2000, 10) var flakes := 160
## How big the flakes are, in centimetres.
@export_range(0.1, 50.0, 0.1) var flake_size := 4.0
## How long a flake floats before it's gone, in seconds.
@export_range(0.1, 20.0, 0.1) var flake_time := 1.1
## How fast the flakes rise (m/s). 0 = they hang where they came off.
@export_range(0.0, 20.0, 0.1) var flake_rise := 0.9

@export_group("The body")
## How hard the blast throws the burning body away from it (m/s). 0 = it stays over the spot where it died.
@export_range(0.0, 100.0, 0.1) var push := 1.2
## How hard it's thrown up (m/s).
@export_range(0.0, 50.0, 0.1) var lift := 1.8
## How much the air slows it down, like a sheet of paper. 0 = it keeps flying, more = it soon hangs still.
@export_range(0.0, 20.0, 0.1) var drag := 1.5
## How fast it turns over. 0 = it stays as it was.
@export_range(0.0, 50.0, 0.1) var tumble := 1.5
## How fast it falls: 1 = it drops like a stone, less = it hangs in the air while it burns, like paper, 0 = it never comes down.
@export_range(0.0, 5.0, 0.05) var gravity := 0.2


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	return LabKnobs.all_behind(self, {enabled = [true]})
