@tool
class_name TagBook
extends Resource
## The one list of known tags (resources/tags.tres): every word that says what a hit or a weapon IS, with what it means.
## A word that isn't in here is a typo ("lancher") that would quietly match nothing: the Inspector offers these words
## where a file wants a tag, and the tests fail on any other. Add a tag here first, then use it.

const PATH := "res://resources/tags.tres"

## Hit tag -> what it means: what a HIT is (a weapon's hit_tags, a projectile's or swing's tags, the words enemies' weak
## spots, armour and posture answer).
@export var hit_tags: Dictionary[String, String] = {}
## Weapon tag -> what it means: what a WEAPON is (its family: what upgrades, loadout rules and enemies reading you ask for).
@export var weapon_tags: Dictionary[String, String] = {}
## Tag -> what it means: words only the code puts on a hit, at the moment it lands (a shot sent back on time). They
## change the rules, so they don't belong in a weapon's or an enemy's file: the tests don't let them in there.
@export var code_tags: Dictionary[String, String] = {}

static var _book: TagBook


## The book (loaded once).
static func get_book() -> TagBook:
	if _book == null:
		_book = load(PATH) as TagBook
	return _book


## The ones in `tags` that aren't known hit tags.
static func unknown_hit(tags: PackedStringArray) -> PackedStringArray:
	return _not_in(tags, get_book().hit_tags)


## The ones in `tags` that aren't known weapon tags.
static func unknown_weapon(tags: PackedStringArray) -> PackedStringArray:
	return _not_in(tags, get_book().weapon_tags)


## In the Inspector this setting offers the known hit tags (a @tool script's _validate_property calls it).
static func suggest_hit_tags(property: Dictionary) -> void:
	suggest(property, PackedStringArray(get_book().hit_tags.keys()))


## In the Inspector this setting (a word, or a list of words) offers these to pick from; any other word can still be typed.
static func suggest(property: Dictionary, words: PackedStringArray) -> void:
	var list := ",".join(words)
	if property["type"] == TYPE_PACKED_STRING_ARRAY:
		property["hint"] = PROPERTY_HINT_TYPE_STRING
		property["hint_string"] = "%d/%d:%s" % [TYPE_STRING, PROPERTY_HINT_ENUM_SUGGESTION, list]
	else:
		property["hint"] = PROPERTY_HINT_ENUM_SUGGESTION
		property["hint_string"] = list


static func _not_in(tags: PackedStringArray, known: Dictionary[String, String]) -> PackedStringArray:
	var out := PackedStringArray()
	for t in tags:
		if not known.has(t):
			out.append(t)
	return out
