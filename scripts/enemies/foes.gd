class_name Foes
## Every kind of small enemy, in order (FoeDef files, Foes.all()). A kind's position here is its number
## online, so add new kinds at the END. Net, the encounter director and the Lab ask this
## instead of naming kinds.
##
## What every kind's node has (Critter gives all of it; a scene like the turret writes its own):
## `kind` (= its FoeDef id), the groups "foes" and kind + "s", `puppet` and `net_id` (online),
## net_status() -> Vector3(dead 0/1, health left 0..1, glow 0..1), net_apply(dead, health, glow),
## net_extra() / net_show(extra) for whatever else its copies need, and take_hit() if it can
## be hurt (your hits on a friend's copy go to the host).

## (Paths, loaded the first time they're asked for: the kinds' scripts use Net and Fx, which use
## this list, so loading them while this compiles would go round in a circle.)
const FILES: Array[String] = [
	"res://resources/foes/turret_foe.tres",
	"res://resources/foes/rusher_foe.tres",
	"res://resources/foes/lancer_foe.tres",
	"res://resources/foes/wisp_foe.tres",
	"res://resources/foes/bulwark_foe.tres",
	"res://resources/foes/mortar_foe.tres",
	"res://resources/foes/hunter_foe.tres",
]

static var _list: Array[FoeDef] = []


## Every kind, in order.
static func all() -> Array[FoeDef]:
	if _list.size() != FILES.size():
		_list.clear()
		for f in FILES:
			_list.append(load(f) as FoeDef)
	return _list


static func count() -> int:
	return FILES.size()


## The kind with this number (null past the list).
static func def(n: int) -> FoeDef:
	return all()[n] if n >= 0 and n < FILES.size() else null


## A node's kind number (-1: not one of these).
static func number_of(e: Node) -> int:
	if e == null:
		return -1
	var k := StringName(str(e.get("kind")))
	var l := all()
	for i in l.size():
		if l[i].id == k:
			return i
	return -1


## The kind the encounter pools call this name ("charger"), or null.
static func by_encounter_name(n: String) -> FoeDef:
	for d in all():
		if d.encounter_name == n:
			return d
	return null


## The Lab tab a section sits in, if it's one of these kinds' (or their groups'); else `fallback`.
static func tab_of_section(section: String, fallback: String) -> String:
	for d in all():
		if d.lab_section == section or (d.group_lab_section != "" and d.group_lab_section == section):
			return d.lab_tab
	return fallback
