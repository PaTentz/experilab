extends "res://tests/data/lab_part_base.gd"
## The second part (lab_part_base.gd): it has a group of the same name as the first one's, a switch, and says it changes the fight.

@export_group("Reach")
@export var two_grows := false   ## the second part grows
@export_range(0.0, 10.0, 0.5) var two_reach := 3.0   ## how far the second part reaches

var lab_fight := true


func lab_needs() -> Dictionary:
	return {"two_reach": {"two_grows": [true]}}


func lab_readout() -> String:
	return "the second part reaches %.1f m" % two_reach
