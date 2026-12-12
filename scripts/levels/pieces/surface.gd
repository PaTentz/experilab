@tool
class_name Surface
extends Resource
## What a level piece is made of: one file per kind (res://resources/surfaces/). Every piece
## with this surface looks the same and follows the same rules, so changing the file changes
## all of them at once (docs/level_pieces.md, Surface rules).
##
## Rules: what you can't do on it (the hook, wall-running...). Each rule has its own mark
## drawn over the look, so a surface with a rule on can be told apart from across the room.
## A new rule = a "no_<move>" switch and its "no_<move>_look" here, its name in RULES, and
## the move asking allows(&"<move>") (or Surface.allows_hit) about what it touched.

const RULES: Array[StringName] = [&"hook", &"wall_run"]

## How it looks (the grid materials are world-aligned: pieces line up seamlessly).
@export var material: Material:
	set(v):
		material = v
		_look = null
		emit_changed()
## A tall box made of it (1.9 m or more) is a hook post: its top goes in the level's hook
## points (the tests and the debug view find the posts by this).
@export var hook_post := false

@export_group("Rules")
## The grappling hook can't catch it (the hook aims past it, and a throw at it misses).
@export var no_hook := false:
	set(v):
		no_hook = v
		_look = null
		emit_changed()
## The mark drawn over it while no_hook is on (dark diagonal stripes). Empty: no mark.
@export var no_hook_look: Material = preload("res://assets/materials/markers/no_hook.tres"):
	set(v):
		no_hook_look = v
		_look = null
		emit_changed()
## You can't wall-run on it or kick off it: you slide down it like any wall you touch while
## falling.
@export var no_wall_run := false:
	set(v):
		no_wall_run = v
		_look = null
		emit_changed()
## The mark drawn over it while no_wall_run is on (thin level lines). Empty: no mark.
@export var no_wall_run_look: Material = preload("res://assets/materials/markers/no_wall_run.tres"):
	set(v):
		no_wall_run_look = v
		_look = null
		emit_changed()

## Lab > Lab > surface_rules: off = every surface allows everything (to compare).
static var rules_on := true

var _look: Material   # the material with its rule marks (made when first asked)


## Can you do `move` (&"hook", &"wall_run") on it?
func allows(move: StringName) -> bool:
	return not rules_on or not bool(get("no_" + move))


## Its look as drawn: the material, with the marks of the rules that are on over it.
func look() -> Material:
	if material == null:
		return null
	if _look != null:
		return _look
	var marks: Array[Material] = []
	for r: StringName in RULES:
		var mark: Variant = get("no_%s_look" % r)
		if bool(get("no_" + r)) and mark is Material:
			marks.append(mark)
	if marks.is_empty():
		_look = material
		return _look
	_look = material.duplicate()
	var last := _look
	while last.next_pass != null:   # (its own passes stay: copies, so the original is untouched)
		last.next_pass = last.next_pass.duplicate()
		last = last.next_pass
	for m: Material in marks:
		last.next_pass = m.duplicate()
		last = last.next_pass
	return _look


## The surface of what a ray or a move touched: `collider` and its shape index (a ray result's
## "collider" and "shape"), or null (not a piece: something code built, an enemy).
static func of(collider: Object, shape: int) -> Surface:
	var co := collider as CollisionObject3D
	if co == null or shape < 0:
		return null
	var owner_id := co.shape_find_owner(shape)
	if owner_id < 0:
		return null
	var o := co.shape_owner_get_owner(owner_id)
	if o == null or not o.has_meta(&"surface"):
		return null
	return o.get_meta(&"surface") as Surface


## Does the surface a ray result (collider + shape) is on allow `move`? Nothing known: yes.
static func allows_hit(hit: Dictionary, move: StringName) -> bool:
	if hit.is_empty():
		return true
	var s := of(hit.get("collider"), int(hit.get("shape", -1)))
	return s == null or s.allows(move)


## Mark a collision shape as made of `s` (whoever turns a piece into solid shapes does this).
static func tag(cs: CollisionShape3D, s: Surface) -> void:
	if cs != null and s != null:
		cs.set_meta(&"surface", s)
