@tool
class_name ArenaSpot
extends Marker3D
## A place in a fight arena that means something (docs/boss_kit.md, 4): where you start,
## where its fighters come in, a perch it can leap to, a hook point, cover, where things drop,
## where healing orbs can appear. Moves ask for spots ("leap to the nearest perch":
## MoveDef.spot); the arena lists them.

enum Kind { START, SPAWN, PERCH, HOOK, COVER, DROP, ORB, LAND }

## What it is: START (you begin here, looking the way it faces), SPAWN (a fighter comes in
## here), PERCH (somewhere up it can leap to), HOOK (a good grapple point), COVER (somewhere
## to hide), DROP (where things fall), ORB (where a healing orb can appear), LAND (where a fighter that lives on the wall comes
## down when you knock it off: WallMover).
@export var kind := Kind.PERCH:
	set(v):
		kind = v
		gizmo_extents = 0.6 if kind == Kind.PERCH or kind == Kind.SPAWN else 0.35
## Off: nothing uses it (an arena event can switch it: a perch that crumbles).
@export var active := true

var taken_by: Node = null   ## a fighter standing on it (others pick another)


func _enter_tree() -> void:
	_tell_arena()


func _exit_tree() -> void:
	_tell_arena()


## The arena above it lists its spots again (spots come and go with pieces of an arena).
func _tell_arena() -> void:
	var n := get_parent()
	while n != null:
		if n.has_method("spots_changed"):
			n.call("spots_changed")
			return
		n = n.get_parent()


func _ready() -> void:
	add_to_group("arena_spots")
