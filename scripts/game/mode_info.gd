class_name ModeInfo
extends Resource
## One way to play (a Fight Kit fight, a hub level, the weapon range, the practice arena), one .tres in
## res://resources/modes/. Modes lists them; the run, Lab, menu, console, recorder and the
## hubs' doors read them. Editable in the Inspector.

## Saved (Lab tuning, door trips, recordings): never change or reuse one. A new mode
## takes the next free number. A test checks they stay put (the constants in Modes).
@export var id := 0
@export var key := ""                   ## console word / recording name ("dummy")
@export var aliases := PackedStringArray()   ## other console words ("weapons")
@export var title := ""                 ## menu name ("TEST DUMMY")
@export var boss := ""                  ## the name of the fight's boss (its main fighter); "" = no boss
@export var lab_label := ""             ## Lab PLAY list entry
## A level you roam, with doors to the bosses (VERTIGO). Its level script extends
## HubLevel and says where each boss's door stands; a boss entered through one sends you
## back to the hub you came from.
@export var hub := false

@export_group("Fight Kit")
## A Fight Kit arena (a FightArena scene): the run builds it instead of the classic box or a
## built level, and its main fighter is this mode's boss. Empty = not a fight (a hub, the range, the box).
@export_file("*.tscn") var fight_arena := ""
## That main fighter's FighterDef: the codex page, the death line and the door read it (a
## test checks the arena's main fighter uses this one).
@export var fighter: FighterDef
## Two that are one boss (Pair): the other one's FighterDef. The codex page has both.
@export var fighter_2: FighterDef
## Every try starts at this phase of it (to test one): practice, it isn't saved. 1 = from the beginning.
@export var start_phase := 1

@export_group("Arena")
@export var arena_name := ""            ## node name of the built level; "" = the classic box
@export_file("*.tscn") var arena_scene := ""   ## the level as a scene (built in the editor: pieces)

@export_group("Door")
## How this boss's door looks in every hub (where it stands is up to each hub level).
@export var door_color := Color.WHITE
@export var door_gate := false          ## its door stays locked until the four tutorial bosses are beaten (no boss uses this now: every door is open, the user's call 2026-12-09)
@export var tutorial := false           ## one of the four tutorial bosses: beating all of them opens the gated doors
@export var sky: SkyLook                ## its world's sky and light (resources/skies/); bosses of the same world share one. None: the plain sky


func is_boss() -> bool:
	return boss != ""


## A Fight Kit mode (its fight runs in a FightArena).
func is_kit() -> bool:
	return fight_arena != ""


## [node name, level scene] for a built level, [] for the classic box.
func arena() -> Array:
	return [arena_name, arena_scene] if arena_name != "" else []
