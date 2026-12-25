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


## The room it needs over the floor to stand somewhere, metres (a very tall one: TallMover; 0 = as everybody).
func needs_room() -> float:
	var s := scene.get_state()
	for n in s.get_node_count():
		if s.get_node_name(n) == &"Mover":
			for p in s.get_node_property_count(n):
				if s.get_node_property_name(n, p) == &"needs_room":
					return s.get_node_property_value(n, p)
	return 0.0
