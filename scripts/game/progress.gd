class_name Progress
extends RefCounted
## What you have done, kept between sessions (user://progress.json): which bosses you have beaten at least once, and what
## the NPCs remember. (Best times are FightRecords'.) The doors, the console and the NPCs ask here.

const PATH := "user://progress.json"
const SAVE_VERSION := 1   ## bump when the save's shape changes, and convert older saves in load_once
static var GATE_NEEDS: Array = Modes.gate_needs()   ## the bosses to beat before a gated door opens (none now: every door is open)

static var beaten := {}          ## boss name -> true
static var npcs := {}           ## NPC id -> what it remembers (its own to_dict)
static var last_fight := {}     ## the last boss fight this session: {"boss", "won"} (NPCs talk about it, then clear it)
static var _loaded := false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	if SafeFile.scripted_run():
		return
	var data: Variant = SafeFile.read_json(PATH)
	if data is Dictionary and data.get("beaten") is Array:
		for b: Variant in data["beaten"]:
			beaten[String(b)] = true
	if data is Dictionary and data.get("npcs") is Dictionary:
		npcs = (data["npcs"] as Dictionary).duplicate(true)


## Read the file again before the next answer: what was done since doesn't count (PlayAlone).
static func forget() -> void:
	_loaded = false
	beaten.clear()
	npcs.clear()
	last_fight.clear()


static func has_beaten(boss: String) -> bool:
	load_once()
	return beaten.has(boss)


static func mark_beaten(boss: String) -> void:
	load_once()
	if boss == "" or beaten.has(boss):
		return
	beaten[boss] = true
	_save()


## How many of the bosses in GATE_NEEDS you have beaten (a gated door opens at all of them).
static func gate_count() -> int:
	load_once()
	return GATE_NEEDS.filter(func(b: String) -> bool: return beaten.has(b)).size()


static func reset() -> void:
	load_once()
	beaten.clear()
	_save()


static func _save() -> void:
	if SafeFile.keeps_fights(PATH, PATH):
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
