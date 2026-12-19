class_name Weapons
extends RefCounted
## Every weapon you can carry and their key order, from ONE file you edit in the Inspector:
## resources/weapons/roster.tres (WeaponRoster). Its `weapons` list gives each weapon its slot
## (its number online and in saved things: add new ones at the END, never reorder); its
## `key_order` is how they line up for you: number keys (1, 2, 3...), the HUD list, the mouse
## wheel (reorder freely; one left out goes last; past the ninth no number key).

const ROSTER: WeaponRoster = preload("res://resources/weapons/roster.tres")
static var LIST: Array[WeaponDef] = ROSTER.weapons   ## every weapon, by slot (the roster's)


static func count() -> int:
	return LIST.size()


static var _ordered: Array[int] = []   # (worked out once: the roster doesn't change while you play)


## Every slot in key order (first = key 1). (A copy: change it freely.)
static func ordered() -> Array[int]:
	if not _ordered.is_empty():
		return _ordered.duplicate()
	var out: Array[int] = []
	for d: WeaponDef in ROSTER.key_order:
		var s := LIST.find(d)
		if s >= 0:
			out.append(s)
	for i in LIST.size():
		if not out.has(i):
			out.append(i)
	_ordered = out.duplicate()
	return out


## The number key of a slot as the game starts (1 = the first in the roster's key order; one that doesn't exist has none
## and leaves no gap), 0 if none: past the ninth there are no number keys (the weapon wheel and the mouse wheel reach
## those). While you play, the Loadout says (Loadout.key_of: what the Lab turned off is gone there).
static func key_of(slot: int) -> int:
	var k := ordered().filter(func(s: int) -> bool: return LIST[s].starts_carried()).find(slot) + 1
	return k if k <= 9 else 0


## The weapon in a slot (null for a slot that doesn't exist).
static func def(slot: int) -> WeaponDef:
	return LIST[slot] if slot >= 0 and slot < LIST.size() else null


## The slot of a weapon by id (-1 if there's none).
## The slot you start with: the roster's start_weapon (the sword), else the first.
static func start_slot() -> int:
	return maxi(LIST.find(ROSTER.start_weapon), 0) if ROSTER.start_weapon != null else 0


static func slot_of(id: StringName) -> int:
	for i in LIST.size():
		if LIST[i].id == id:
			return i
	return -1


static func title_of(slot: int) -> String:
	var d := def(slot)
	return d.title if d != null else "?"
