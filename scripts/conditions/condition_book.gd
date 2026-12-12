@tool
class_name ConditionBook
extends Resource
## Every condition and reaction in the game (res://resources/conditions/book.tres). The Lab, the
## codex, online and the tests read this list; a new condition or reaction = its file + a line
## here. Order matters only for show (the codex, the Lab's tabs).

const PATH := "res://resources/conditions/book.tres"

@export var conditions: Array[ConditionDef] = []
@export var reactions: Array[ReactionDef] = []

static var _main: ConditionBook


## The game's book (loaded once).
static func main() -> ConditionBook:
	if _main == null:
		_main = load(PATH) as ConditionBook
		if _main == null:
			_main = ConditionBook.new()
	return _main


## A condition by its id, or null.
func find(id: StringName) -> ConditionDef:
	for c in conditions:
		if c != null and c.id == id:
			return c
	return null


## A reaction by its id, or null.
func find_reaction(id: StringName) -> ReactionDef:
	for r in reactions:
		if r != null and r.id == id:
			return r
	return null


## The reactions `c` can set off when it starts on a body that has the other one.
func meeting(c: ConditionDef) -> Array[ReactionDef]:
	var out: Array[ReactionDef] = []
	for r in reactions:
		if r != null and r.meets != null and r.has != null and (r.meets == c or r.has == c):
			out.append(r)
	return out


## The reactions a hit can set off on a body with `c` (by its tags).
func by_hit(c: ConditionDef) -> Array[ReactionDef]:
	var out: Array[ReactionDef] = []
	for r in reactions:
		if r != null and r.meets == null and r.has == c and not r.hit_tags.is_empty():
			out.append(r)
	return out


## The condition sent online in this slot (0..5), or null.
func in_slot(slot: int) -> ConditionDef:
	for c in conditions:
		if c != null and c.net_slot == slot:
			return c
	return null
