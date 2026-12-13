@tool
class_name TagBook
extends Resource
## The one list of known tags (resources/tags.tres, weapons_plan 14c+ 18): every tag a file may
## use, with what it means in plain words. A tag not in here is a typo ("lancher") that would
## quietly match nothing, so the weapon check test fails on it. Add a tag here first, then use it.
##
## Hit tags say what a HIT is (a weapon's hit_tags, a projectile's or swing's tags, the words
## enemies' weak spots, armour and posture answer). Weapon tags say what a WEAPON is (its family:
## what upgrades, loadout rules and enemies reading you may ask for).

## Hit tag -> what it means.
@export var hit_tags: Dictionary[String, String] = {}
## Weapon tag -> what it means.
@export var weapon_tags: Dictionary[String, String] = {}

const PATH := "res://resources/tags.tres"
static var _book: TagBook


## The book (loaded once).
static func get_book() -> TagBook:
	if _book == null:
		_book = load(PATH) as TagBook
	return _book


## The ones in `tags` that aren't known hit tags.
static func unknown_hit(tags: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for t in tags:
		if not get_book().hit_tags.has(t):
			out.append(t)
	return out


## The ones in `tags` that aren't known weapon tags.
static func unknown_weapon(tags: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for t in tags:
		if not get_book().weapon_tags.has(t):
			out.append(t)
	return out
