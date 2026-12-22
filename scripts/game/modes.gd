class_name Modes
extends RefCounted
## Everything you can play, found by its id or by its console word. The modes are ModeInfo files in resources/modes/, listed
## in mode_list.tres there. To add one: make its .tres (the next free id, never a retired one: ids are saved) and put it in
## that list; a fight also needs its FightArena scene and its FighterDef.

const FILE: ModeList = preload("res://resources/modes/mode_list.tres")
const ARENA := 1     ## the practice place
const VERTIGO := 7

static var LIST: Array[ModeInfo] = FILE.modes


## The mode with this id (null: none, an old save's maybe).
static func get_mode(id: int) -> ModeInfo:
	for m in LIST:
		if m.id == id:
			return m
	return null


static func has(id: int) -> bool:
	return get_mode(id) != null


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


## The bosses a gated door waits for (ModeInfo.tutorial). None is marked now, and no door is gated.
static func gate_needs() -> Array[String]:
	var out: Array[String] = []
	for m in LIST:
		if m.is_fight() and m.tutorial:
			out.append(m.boss)
	return out


## The Lab's PLAY list: "Label:id,Label:id,..." (an enum hint string).
static func lab_hint() -> String:
	return ",".join(LIST.map(func(m: ModeInfo) -> String: return "%s:%d" % [m.lab_label, m.id]))
