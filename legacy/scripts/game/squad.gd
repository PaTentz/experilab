class_name Squad
extends Node3D
## A few enemies of different kinds sent together by the encounter director (its SQUADS:
## a brute with two chargers, three floaters, a sniper with a mortar...). They arrive as one,
## stand round the spot, and fight together: when one notices you, they all do. Gone when
## the last one is. Members are ordinary enemies (tuned by their own Lab sections).
## Sits at the world's origin, so its members' positions are world positions.

var kind := "squad"
var squad_name := ""                 ## which of Encounters.SQUADS it is
var members: Array[Critter] = []


func _physics_process(_delta: float) -> void:
	var live := alive()
	if live.is_empty():
		queue_free()
		return
	if live.any(func(m: Critter) -> bool: return m.aggro):
		for m: Critter in live:
			m.aggro = true


## The members still standing.
func alive() -> Array[Critter]:
	var out: Array[Critter] = []
	for m: Variant in members:   # untyped: a member may already be freed
		if is_instance_valid(m) and not (m as Critter).health.is_dead:
			out.append(m)
	return out
