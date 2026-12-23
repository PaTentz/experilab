class_name LevelTuning
extends Node
## What goes for every level at once: the doors between them and the rules of their surfaces (the Lab's World > Doors and
## Surfaces). The Lab makes one of these (Lab.level_tuning); the doors (Portal) and the run read it.

@export_group("All doors")
@export var doors_unlocked := false:   ## opens every gated door too. Not in the Lab: no door is gated now (tests use it)
	set(v):
		doors_unlocked = v
		_refresh_doors()

@export var doors_on_touch := false   ## doors open as soon as you touch them (off: walk up and press E)

@export var door_back_in_fights := false   ## a door back to VERTIGO stands behind you in a boss fight you came into through a door (off: you go back with "leave" on the win or death screen)

@export var door_beacons := true:   ## a beam of light in each boss door's colour rises into the sky above it in VERTIGO, so you can spot the doors from anywhere; grey = still locked (off: find them by looking around)
	set(v):
		door_beacons = v
		_refresh_doors()

@export_range(0.05, 1.0, 0.05) var door_beacon_strength := 0.1:   ## how strongly the door beams show: low = a faint hint you notice when you look for it, high = bold coloured pillars
	set(v):
		door_beacon_strength = v
		_refresh_doors()

@export var door_windows := true:   ## each door is a window into the world behind it: you see that place's sky through it, calm once its boss is beaten (off: a plain glowing pane in the door's colour)
	set(v):
		door_windows = v
		_refresh_doors()

@export_group("Surfaces")
@export var surface_rules := true:   ## surfaces keep their rules (no hook, no wall-run: docs/level_pieces.md); off = you can hook and wall-run on every surface, to compare (their marks stay)
	set(v):
		surface_rules = v
		Surface.rules_on = v


# In the Lab (LabKnobs): what only does something with its switch on, and what isn't there.
func lab_needs() -> Dictionary:
	return {"door_beacon_strength": {"door_beacons": [true]}}


func lab_leaves_out() -> Array:
	return ["doors_unlocked"]


func _refresh_doors() -> void:
	for door: Node in get_tree().get_nodes_in_group("portals") if is_inside_tree() else []:
		door.call("_refresh")
