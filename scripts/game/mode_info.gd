class_name ModeInfo
extends Resource
## One way to play (a boss fight, CIRCUIT, the practice arena), one .tres in
## res://resources/modes/. Modes lists them; the run, Lab, menu, console, recorder and
## CIRCUIT's doors read them. Editable in the Inspector.

## Saved (Lab tuning, door trips, recordings): never change or reuse one. A new mode
## takes the next free number. A test checks they match Run.Mode.
@export var id := 0
@export var key := ""                   ## console word / recording name ("pique")
@export var aliases := PackedStringArray()   ## other console words ("duelist")
@export var title := ""                 ## menu name ("PIQUE")
@export var boss := ""                  ## the boss's boss_name; "" = no boss
## Path, not the scene itself: listing the modes must not load every boss.
@export_file("*.tscn") var boss_scene := ""
@export var menu_note := ""             ## menu line ("duelist, hard")
@export var lab_label := ""             ## Lab PLAY list entry
@export var menu_first := false         ## goes to the top of the main menu (CIRCUIT)

@export_group("Arena")
@export var arena_name := ""            ## node name of the built level; "" = the classic box
@export_file("*.gd") var arena_script := ""

@export_group("CIRCUIT door")
@export var has_door := false
@export var door_at := Vector3.ZERO
@export_range(-360, 360, 0.1, "radians_as_degrees") var door_yaw := 0.0
@export var door_exit := 3.0            ## how far in front of the door you come back out
@export var door_color := Color.WHITE
@export var door_gate := false          ## opens once every boss without a gate is beaten


func is_boss() -> bool:
	return boss != ""


## [node name, level script] for a built arena, [] for the classic box.
func arena() -> Array:
	return [arena_name, arena_script] if arena_name != "" else []
