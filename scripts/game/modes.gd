class_name Modes
extends RefCounted
## Every way to play, in ONE list: the hub level (VERTIGO), the Fight Kit fights, the weapon
## range and the practice arena. The run, the Lab's PLAY list, the main menu, the console, the
## hubs' doors, the recorder and the codex test all read it. Adding a fight = one ModeInfo .tres
## in resources/modes/ and a line in LIST (+ its FightArena scene and FighterDef).
##
## IDS ARE STABLE: they are saved (Lab tuning "play_mode", door trips, recordings). Never
## renumber or reuse one; a new mode takes the next free number. Order in LIST is only
## display order (the Lab list). The main menu only offers VERTIGO (its doors lead to the rest).

const ARENA := 1
## Retired ids, never reused: 6 was CIRCUIT (removed 2026-12-09; VERTIGO has all of it); 0, 2-5
## and 8-11 were the old bosses (BONK, SPINDL, MOLTO, GLOOP, PIQUE, DROMO, MURMUR, ARGOSY,
## SHRIKE), moved to legacy/ on 2026-12-13 (the user: every old boss and enemy replaced by the kit);
## 19 was the CHANDELIER and 26 the KNOT (removed 2026-12-19, the user: "remove the chandelier enemy", "REMOVE knot").
const RETIRED: Array[int] = [0, 2, 3, 4, 5, 6, 8, 9, 10, 11, 19, 26]
const VERTIGO := 7
const DUMMY := 12   ## the Fight Kit's test fight (no door in VERTIGO)
const GUNNER := 13  ## the Fight Kit's projectile test fight (no door in VERTIGO)
const HASP := 15   ## the first new enemy, in its own test arena (no door in VERTIGO yet)
const WINCH := 16  ## the second new enemy, with HASPs, in HASP's room (no door in VERTIGO yet)
const BEAST := 17  ## RAWHIDE, the skinless beasts (no door in VERTIGO yet)
const HEADSMAN := 18  ## the Headsman: jump the low cut, slide under the high one (no door in VERTIGO yet)
const REUNION := 20  ## the Family Reunion: a wheel of people that runs you over (no door in VERTIGO yet)
const UNDERTAKER := 21  ## the Undertaker: under the floor, up under your feet (no door in VERTIGO yet)
const HIDE := 22  ## the Hide: it comes while you look somewhere else (no door in VERTIGO yet)
const THROAT := 23  ## THE THROAT: the dark level you climb, out of the Pit (no door in VERTIGO yet)
const CHOIR := 24  ## the Choir: glass bells that take turns singing at you (no door in VERTIGO yet)
const WITNESS := 25  ## the Witness: gold rings full of eyes, and the gaze that burns you (no door in VERTIGO yet)
const DEEPMOUTH := 27  ## the Deepmouth: a well that walks and throws egg sacks ahead of you (no door in VERTIGO yet)
const KNOCK := 28  ## the Knock: a door in whatever surface you're about to pass, and an arm out of it (no door in VERTIGO yet)
const BLADE := 29  ## the first boss: his hall, then the fall (its door: VERTIGO's plaza, for the time being)
const BLADEFALL := 30  ## the first boss again, from its second phase (the fall), to test it (no door in VERTIGO: Lab PLAY list, console "bladefall")
const BLADEDARK := 31  ## the first boss again, from its third phase (the fall in the dark), to test it (no door in VERTIGO: Lab PLAY list, console "bladedark")
const VOW := 32  ## THE VOW: the bride and the groom, phase 1, the chapel (no door in VERTIGO: Lab PLAY list, console "vow")
const RANGE := 14   ## the weapon test range (no door in VERTIGO: Lab PLAY list, console "range")

## The modes themselves are ModeInfo resources (res://resources/modes/, Inspector-editable);
## this is their display order.
const LIST: Array[ModeInfo] = [
	preload("res://resources/modes/vertigo.tres"),
	preload("res://resources/modes/dummy.tres"),
	preload("res://resources/modes/hasp.tres"),
	preload("res://resources/modes/winch.tres"),
	preload("res://resources/modes/beast.tres"),
	preload("res://resources/modes/headsman.tres"),
	preload("res://resources/modes/reunion.tres"),
	preload("res://resources/modes/undertaker.tres"),
	preload("res://resources/modes/hide.tres"),
	preload("res://resources/modes/choir.tres"),
	preload("res://resources/modes/witness.tres"),
	preload("res://resources/modes/deepmouth.tres"),
	preload("res://resources/modes/knock.tres"),
	preload("res://resources/modes/blade.tres"),
	preload("res://resources/modes/blade_fall.tres"),
	preload("res://resources/modes/blade_dark.tres"),
	preload("res://resources/modes/vow.tres"),
	preload("res://resources/modes/throat.tres"),
	preload("res://resources/modes/gunner.tres"),
	preload("res://resources/modes/weapon_range.tres"),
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


## A level you roam, with doors to fights (VERTIGO).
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


## Id for a console word ("range", "dummy"...), -1 if unknown.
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



## The bosses a gated door waits for: the ones marked tutorial (ModeInfo.tutorial). None is
## marked now and no door is gated (every door open: the user's call 2026-12-09); kept for later.
static func gate_needs() -> Array[String]:
	var out: Array[String] = []
	for m in LIST:
		if m.is_boss() and m.tutorial:
			out.append(m.boss)
	return out


## The Lab's PLAY list: "Label:id,Label:id,..." (an enum hint string).
static func lab_hint() -> String:
	return ",".join(LIST.map(func(m: ModeInfo) -> String: return "%s:%d" % [m.lab_label, m.id]))
