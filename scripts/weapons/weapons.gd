class_name Weapons
extends RefCounted
## Every weapon you can carry, in ONE list (WeaponDef .tres files). The position in the list
## is the weapon's slot: its number key (1, 2, 3...), its place on the HUD, the wheel and the
## scroll order, and its number online (both games run the same build). Add new ones at the
## END; never reorder (tests and saved things count on the slots).

const LIST: Array[WeaponDef] = [
	preload("res://resources/weapons/rifle_def.tres"),
	preload("res://resources/weapons/shotgun_def.tres"),
	preload("res://resources/weapons/rail_def.tres"),
	preload("res://resources/weapons/sword_def.tres"),
]


static func count() -> int:
	return LIST.size()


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


static func is_blade(slot: int) -> bool:
	var d := def(slot)
	return d != null and d.is_blade()
