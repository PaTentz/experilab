class_name WaveEnemy
extends Resource
## One kind of enemy the endless mode can bring (WavePlan; docs/endless_mode.md).

## Who comes.
@export var scene: PackedScene
## What one of them costs of the wave's points (a pack: all of it together). More = there are fewer of them. Give the harder ones a higher price.
@export_range(1.0, 100.0, 0.5, "or_greater") var price := 4.0
## This many of them come for that price, one after the other: a pack. 1 = one by one.
@export_range(1, 40) var how_many := 1
## The first wave it can come in. In that wave at least one of them comes.
@export_range(1, 50, 1, "or_greater") var from_wave := 1
## At most this many of them alive at the same time; the rest wait. 0 = as many as there are.
@export_range(0, 40) var most := 0
## Where it comes in: "ground" for walkers, "air" for flyers (the EnemySpots of the layout).
@export_enum("ground", "air") var slot := "ground"
## It does nothing without another enemy near it: it only comes with others, and never first.
@export var needs_others := false
