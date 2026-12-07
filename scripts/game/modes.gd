class_name Modes
extends RefCounted
## Every way to play, in ONE list: the five bosses, CIRCUIT and the practice arena.
## The run, the Lab's PLAY list, the main menu, the console, CIRCUIT's doors, the
## recorder, the codex test and the sound groups all read it. Adding a boss = one entry
## here (+ its scene, codex page and arena script).
##
## IDS ARE STABLE: they are saved (Lab tuning "play_mode", door trips, recordings). Never
## renumber or reuse one; a new mode takes the next free number. Order in LIST is only
## display order (Lab list; the menu puts CIRCUIT first).

const BONK := 0
const ARENA := 1
const SPINDL := 2
const MOLTO := 3
const GLOOP := 4
const PIQUE := 5
const CIRCUIT := 6

const BOSS_SPAWN := Vector3(0, 0, -20)

## id, key (console / recordings), title (menu), boss (boss_name, "" = none), scene (boss),
## note (menu line), lab (Lab label), arena ([node name, level script] or [] = classic box),
## door (CIRCUIT door: at, yaw, exit, color; gate = opens once every other boss is beaten).
const LIST := [
	{"id": BONK, "key": "bonk", "aliases": ["boss"], "title": "BONK", "boss": "BONK",
		"scene": "res://scenes/enemies/boss0.tscn", "note": "tutorial", "lab": "Boss 1 — BONK (tutorial)", "arena": [],
		"door": {"at": Vector3(0, 0, 81.5), "yaw": PI, "exit": 3.0, "color": Color(1.0, 0.5, 0.7)}},
	{"id": SPINDL, "key": "spindl", "title": "SPINDL", "boss": "SPINDL",
		"scene": "res://scenes/enemies/spindl.tscn", "note": "parry boss", "lab": "Boss 2 — SPINDL (parry boss)",
		"arena": ["Ring", "res://scripts/levels/arenas/ring.gd"],
		"door": {"at": Vector3(0, 14.4, -1.4), "yaw": 0.0, "exit": 1.6, "color": Color(0.3, 0.95, 1.0)}},
	{"id": MOLTO, "key": "molto", "title": "MOLTO", "boss": "MOLTO",
		"scene": "res://scenes/enemies/molto.tscn", "note": "floor is lava", "lab": "Boss 3 — MOLTO (floor is lava)",
		"arena": ["Caldera", "res://scripts/levels/arenas/caldera.gd"],
		"door": {"at": Vector3(83, 8, 40), "yaw": PI, "exit": 3.0, "color": Color(1.0, 0.55, 0.2)}},
	{"id": GLOOP, "key": "gloop", "title": "GLOOP", "boss": "GLOOP",
		"scene": "res://scenes/enemies/gloop.tscn", "note": "splitter", "lab": "Boss 4 — GLOOP (splitter)",
		"arena": ["Yard", "res://scripts/levels/arenas/yard.gd"],
		"door": {"at": Vector3(-75.3, -6, -22), "yaw": PI * 0.5, "exit": 2.5, "color": Color(0.45, 1.0, 0.5)}},
	{"id": PIQUE, "key": "pique", "aliases": ["duelist"], "title": "PIQUE", "boss": "PIQUE",
		"scene": "res://scenes/enemies/duelist.tscn", "note": "duelist, hard", "lab": "Boss 5 — PIQUE (duelist — HARD)",
		"arena": ["Courtyard", "res://scripts/levels/arenas/courtyard.gd"],
		"door": {"at": Vector3(82, 5, -80.5), "yaw": 0.0, "exit": 3.0, "color": Color(1.0, 0.85, 0.3), "gate": true}},
	{"id": CIRCUIT, "key": "circuit", "title": "CIRCUIT", "boss": "", "menu_first": true,
		"note": "big arena, enemies, every move", "lab": "Circuit (big arena — every move)",
		"arena": ["Circuit", "res://scripts/levels/circuit.gd"]},
	{"id": ARENA, "key": "arena", "title": "ARENA", "boss": "",
		"note": "practice, no boss", "lab": "Arena (practice — no boss)", "arena": []},
]


## The entry for an id ({} if there's none: an old or unknown saved id).
static func get_mode(id: int) -> Dictionary:
	for m: Dictionary in LIST:
		if m["id"] == id:
			return m
	return {}


static func has(id: int) -> bool:
	return not get_mode(id).is_empty()


## Which boss this mode fights ("" for none).
static func boss_of(id: int) -> String:
	return String(get_mode(id).get("boss", ""))


static func key_of(id: int) -> String:
	return String(get_mode(id).get("key", "?"))


## Id for a console word ("pique", "duelist"...), -1 if unknown.
static func id_for_key(word: String) -> int:
	for m: Dictionary in LIST:
		if m["key"] == word or (m.get("aliases", []) as Array).has(word):
			return m["id"]
	return -1


static func keys() -> Array:
	return LIST.map(func(m: Dictionary) -> String: return m["key"])


## Boss names in fight order (BONK first).
static func boss_names() -> Array:
	return LIST.filter(func(m: Dictionary) -> bool: return m["boss"] != "").map(func(m: Dictionary) -> String: return m["boss"])


## The bosses a gated door (PIQUE's) waits for: every boss without a gate of its own.
static func gate_needs() -> Array:
	return LIST.filter(func(m: Dictionary) -> bool: return m["boss"] != "" and not (m.get("door", {}) as Dictionary).get("gate", false)) \
		.map(func(m: Dictionary) -> String: return m["boss"])


## The Lab's PLAY list: "Label:id,Label:id,..." (an enum hint string).
static func lab_hint() -> String:
	return ",".join(LIST.map(func(m: Dictionary) -> String: return "%s:%d" % [m["lab"], m["id"]]))


## The main menu's order: CIRCUIT first, then the rest as listed.
static func menu_order() -> Array:
	var first := LIST.filter(func(m: Dictionary) -> bool: return m.get("menu_first", false))
	return first + LIST.filter(func(m: Dictionary) -> bool: return not m.get("menu_first", false))
