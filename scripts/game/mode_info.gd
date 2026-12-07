class_name ModeInfo
extends Resource
## One way to play (a boss fight, a hub level, the practice arena), one .tres in
## res://resources/modes/. Modes lists them; the run, Lab, menu, console, recorder and the
## hubs' doors read them. Editable in the Inspector.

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
@export var menu_first := false         ## goes to the top of the main menu (the hubs)
## A level you roam, with doors to the bosses (CIRCUIT, VERTIGO). Its level script extends
## HubLevel and says where each boss's door stands; a boss entered through one sends you
## back to the hub you came from.
@export var hub := false

@export_group("Arena")
@export var arena_name := ""            ## node name of the built level; "" = the classic box
@export_file("*.gd") var arena_script := ""

@export_group("Door")
## How this boss's door looks in every hub (where it stands is up to each hub level).
@export var door_color := Color.WHITE
@export var door_gate := false          ## its door stays locked until the four tutorial bosses are beaten (for the hard bosses)
@export var tutorial := false           ## one of the four tutorial bosses: beating all of them opens the gated doors


func is_boss() -> bool:
	return boss != ""


## [node name, level script] for a built arena, [] for the classic box.
func arena() -> Array:
	return [arena_name, arena_script] if arena_name != "" else []
