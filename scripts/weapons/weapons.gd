class_name Weapons
extends RefCounted
## Every weapon you can carry, in ONE list (WeaponDef .tres files). The position in the list
## is the weapon's slot: its number online and in saved things (both games run the same
## build). Add new ones at the END; never reorder (tests and saved things count on the slots).
## ORDER is how they line up for you: number keys (1, 2, 3...), the HUD list, the mouse
## wheel. Keys stay put whatever you carry: a weapon you don't carry leaves its key unused.

const LIST: Array[WeaponDef] = [
	preload("res://resources/weapons/rifle_def.tres"),
	preload("res://resources/weapons/shotgun_def.tres"),
	preload("res://resources/weapons/rail_def.tres"),   # (in the freezer: off by default, Lab "Rail" turns it back on)
	preload("res://resources/weapons/sword_def.tres"),
	preload("res://resources/weapons/sniper_def.tres"),
	preload("res://resources/weapons/fire_bow_def.tres"),
	preload("res://resources/weapons/bomb_launcher_def.tres"),
	preload("res://resources/weapons/pistol_def.tres"),
	preload("res://resources/weapons/hammer_def.tres"),
	preload("res://resources/weapons/plasma_whip_def.tres"),
	preload("res://resources/weapons/chainsaw_def.tres"),
	preload("res://resources/weapons/boomerang_def.tres"),
]

## Key order by id: 1 sword, 2 rifle, 3 shotgun, 4 sniper, 5 rail, 6 fire bow, 7 bomb launcher, 8 pistol, 9 hammer; the plasma whip, chainsaw and boomerang (10th-12th) have no number key: the weapon wheel or the mouse wheel (weapons_plan 14b 13). A weapon left out goes last.
const ORDER: Array[StringName] = [&"sword", &"rifle", &"shotgun", &"sniper", &"rail", &"fire_bow", &"bomb_launcher", &"pistol", &"hammer", &"plasma_whip", &"chainsaw", &"boomerang"]


static func count() -> int:
	return LIST.size()


static var _ordered: Array[int] = []   # (worked out once: LIST and ORDER never change)


## Every slot in key order (first = key 1). (A copy: change it freely.)
static func ordered() -> Array[int]:
	if not _ordered.is_empty():
		return _ordered.duplicate()
	var out: Array[int] = []
	for id in ORDER:
		var s := slot_of(id)
		if s >= 0:
			out.append(s)
	for i in LIST.size():
		if not out.has(i):
			out.append(i)
	_ordered = out.duplicate()
	return out


## The number key of a slot (1 = the first in ORDER), 0 if none: past the ninth there are no
## number keys (weapons_plan 14b 13: the weapon wheel and the mouse wheel reach those).
static func key_of(slot: int) -> int:
	if _ordered.is_empty():
		ordered()
	var k := _ordered.find(slot) + 1
	return k if k <= 9 else 0


## The weapon in a slot (null for a slot that doesn't exist).
static func def(slot: int) -> WeaponDef:
	return LIST[slot] if slot >= 0 and slot < LIST.size() else null


## The slot of a weapon by id (-1 if there's none).
static func slot_of(id: StringName) -> int:
	for i in LIST.size():
		if LIST[i].id == id:
			return i
	return -1


static func title_of(slot: int) -> String:
	var d := def(slot)
	return d.title if d != null else "?"
