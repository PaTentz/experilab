class_name Modes
extends RefCounted
## Every way to play, in ONE list: the bosses, the hub level (VERTIGO) and the
## practice arena. The run, the Lab's PLAY list, the main menu, the console, the hubs' doors, the
## recorder, the codex test and the sound groups all read it. Adding a boss = one ModeInfo
## .tres in resources/modes/ and a line in LIST (+ its scene, codex page and arena script).
##
## IDS ARE STABLE: they are saved (Lab tuning "play_mode", door trips, recordings). Never
## renumber or reuse one; a new mode takes the next free number. Order in LIST is only
## display order (the Lab list). The main menu only offers VERTIGO (its doors lead to the rest).

const BONK := 0
const ARENA := 1
const SPINDL := 2
const MOLTO := 3
const GLOOP := 4
const PIQUE := 5
## 6 was CIRCUIT (removed 2026-12-09; VERTIGO has all of it). Retired ids are never reused.
const RETIRED: Array[int] = [6]
const VERTIGO := 7
const DROMO := 8
const MURMUR := 9
const ARGOSY := 10
const SHRIKE := 11
const DUMMY := 12   ## the Fight Kit's test fight (no door in VERTIGO)
const GUNNER := 13  ## the Fight Kit's projectile test fight (no door in VERTIGO)
const RANGE := 14   ## the weapon test range (no door in VERTIGO: Lab PLAY list, console "range")

const BOSS_SPAWN := Vector3(0, 0, -20)

## The modes themselves are ModeInfo resources (res://resources/modes/, Inspector-editable);
## this is their display order.
const LIST: Array[ModeInfo] = [
	preload("res://resources/modes/bonk.tres"),
	preload("res://resources/modes/spindl.tres"),
	preload("res://resources/modes/molto.tres"),
	preload("res://resources/modes/gloop.tres"),
	preload("res://resources/modes/pique.tres"),
	preload("res://resources/modes/dromo.tres"),
	preload("res://resources/modes/murmur.tres"),
	preload("res://resources/modes/argosy.tres"),
	preload("res://resources/modes/shrike.tres"),
	preload("res://resources/modes/dummy.tres"),
	preload("res://resources/modes/gunner.tres"),
	preload("res://resources/modes/weapon_range.tres"),
	preload("res://resources/modes/vertigo.tres"),
	preload("res://resources/modes/arena.tres"),
]


## The mode for an id (null if there's none: an old or unknown saved id).
static func get_mode(id: int) -> ModeInfo:
	for m in LIST:
		if m.id == id:
			return m
	return null


static func has(id: int) -> bool:
	return get_mode(id) != null


## A level you roam, with boss doors (VERTIGO).
static func is_hub(id: int) -> bool:
	var m := get_mode(id)
	return m != null and m.hub


## Which boss this mode fights ("" for none).
static func boss_of(id: int) -> String:
	var m := get_mode(id)
	return m.boss if m != null else ""


static func key_of(id: int) -> String:
	var m := get_mode(id)
	return m.key if m != null else "?"


## Id for a console word ("pique", "duelist"...), -1 if unknown.
static func id_for_key(word: String) -> int:
	for m in LIST:
		if m.key == word or m.aliases.has(word):
			return m.id
	return -1


static func keys() -> Array[String]:
	var out: Array[String] = []
	for m in LIST:
		out.append(m.key)
	return out


## Boss names in fight order (BONK first).
static func boss_names() -> Array[String]:
	var out: Array[String] = []
	for m in LIST:
		if m.is_boss():
			out.append(m.boss)
	return out


## The bosses a gated door waits for: the four tutorial bosses (ModeInfo.tutorial). A gated
## door (ModeInfo.door_gate) waits for just these four. No boss is gated now: every door is open.
static func gate_needs() -> Array[String]:
	var out: Array[String] = []
	for m in LIST:
		if m.is_boss() and m.tutorial:
			out.append(m.boss)
	return out


## The Lab's PLAY list: "Label:id,Label:id,..." (an enum hint string).
static func lab_hint() -> String:
	return ",".join(LIST.map(func(m: ModeInfo) -> String: return "%s:%d" % [m.lab_label, m.id]))
