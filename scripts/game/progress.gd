class_name Progress
extends RefCounted
## What the player has done, kept between scenes (static) and between sessions
## (user://progress.json): which bosses were beaten at least once, what NPCs remember, and the door trip in
## progress (which hub and which door you walked into, so you come back out of it).
## No file I/O when the game runs with --lab-defaults (tests).

const PATH := "user://progress.json"
const SAVE_VERSION := 1   ## bump when the save's shape changes, and convert older saves in load_once
static var GATE_NEEDS: Array = Modes.gate_needs()   ## the four tutorial bosses: beat them to open every gated door (no boss is gated now: every door is open)

static var beaten := {}          ## boss name -> true
static var trip_mode := -1       ## boss mode reached through a hub's door (-1 = not on a trip)
static var trip_from := -1       ## the hub that door is in (VERTIGO)
static var return_to := ""       ## the door to come back out of
static var fight_left := -1      ## the fight you last left by a WayThrough (its ceiling): falling back in is that fight again
static var out_of := ""          ## the WayThrough you come out of in the place being loaded ("" = its normal start)
static var npcs := {}           ## NPC id -> what it remembers (its own to_dict)
static var last_fight := {}     ## the last boss fight this session: {"boss", "won"} (NPCs talk about it, then clear it)
static var _loaded := false


static func _files() -> bool:
	return not OS.get_cmdline_user_args().has("--lab-defaults")


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	if not _files() or not FileAccess.file_exists(PATH):
		return
	var data: Variant = SafeFile.read_json(PATH)
	if data is Dictionary and data.get("beaten") is Array:
		for b: Variant in data["beaten"]:
			beaten[String(b)] = true
	if data is Dictionary and data.get("npcs") is Dictionary:
		npcs = (data["npcs"] as Dictionary).duplicate(true)


static func has_beaten(boss: String) -> bool:
	load_once()
	return beaten.has(boss)


static func mark_beaten(boss: String) -> void:
	load_once()
	if boss == "" or beaten.has(boss):
		return
	beaten[boss] = true
	_save()


## How many of the four tutorial bosses are beaten (gated doors open at all four).
static func gate_count() -> int:
	load_once()
	return GATE_NEEDS.filter(func(b: String) -> bool: return beaten.has(b)).size()


static func reset() -> void:
	load_once()
	beaten.clear()
	_save()


static func clear_trip() -> void:
	trip_mode = -1
	trip_from = -1
	return_to = ""


static func _save() -> void:
	if not _files():
		return
	SafeFile.write_text(PATH, JSON.stringify({"version": SAVE_VERSION, "beaten": beaten.keys(), "npcs": npcs}, "  "))


## What an NPC remembers ({} the first time).
static func npc(id: String) -> Dictionary:
	load_once()
	return (npcs.get(id, {}) as Dictionary).duplicate(true)


static func save_npc(id: String, data: Dictionary) -> void:
	load_once()
	npcs[id] = data
	_save()


## A boss fight just ended (won or lost): NPCs back in the hub can bring it up.
static func note_fight(boss: String, won: bool) -> void:
	if boss != "":
		last_fight = {"boss": boss, "won": won}
