class_name ConditionReactions
extends RefCounted
## What happens on one body when two things meet on it (ReactionDef: wet + shocked, frozen + a slam). Conditions says
## which one is set off; this does what its file says, in this order: what it ends, what it does to the body, to those
## around it, what it leaves behind, how it looks.

static var _reached := {}   ## in the chain going on now: [ReactionDef, Conditions] it was at, so a shock running through the wet ones hurts each once

var _on: Conditions   ## the body it happens on
var _last := {}       ## ReactionDef -> when it last went off here


func _init(on: Conditions) -> void:
	_on = on


## `r` goes off here, set off by `hit` (null: by two conditions meeting), `depth` bodies away from where it began.
## False: it just did (Conditions.reaction_rest), nothing happens.
func set_off(r: ReactionDef, hit: HitInfo, depth: int) -> bool:
	var now := Fx.now()
	if now - float(_last.get(r, -100.0)) < Conditions.reaction_rest:
		return false
	_last[r] = now
	var outer := _reached
	if depth == 0:   # (a chain begins here)
		_reached = {}
	_reached[[r, _on]] = true
	var by := _author(r, hit)
	if hit != null and r.crit:   # (the hit that set it off shows as a critical)
		hit.crit = true
	if r.removes_has:
		_on.remove(r.has)
	if r.removes_meets:
		_on.remove(r.meets)
	var at := Combat.center(_on.body)
	_on_body(r, by, depth)
	if r.radius > 0.0 and depth < Conditions.chain_depth:
		_around(r, by, depth, at)
	if r.leave != null:
		_leave_behind(r.leave, by, at)
	_show(r, at)
	if depth == 0:
		_reached = outer
	return true


## Who it counts as: whoever dealt the hit, else whoever started the condition it met, else the one that was there.
func _author(r: ReactionDef, hit: HitInfo) -> Node:
	var by: Node = hit.by if hit != null else _on.started_by(r.meets if r.meets != null else r.has)
	return by if by != null else _on.started_by(r.has)


func _on_body(r: ReactionDef, by: Node, depth: int) -> void:
	if r.damage > 0.0:
		_on.hurt(r.damage * _strength(_on, by), r.label().to_lower(), r.crit, by)
	if r.posture > 0.0 and _on.body is Fighter and (_on.body as Fighter).posture != null:
		(_on.body as Fighter).posture.push(r.posture, PackedStringArray(["condition"]))
	if r.adds != null:
		_on.apply(r.adds, by, 1.0, depth)


func _around(r: ReactionDef, by: Node, depth: int, at: Vector3) -> void:
	for o in Conditions.near(at, r.radius):
		if o == _on or (r.reaches_with != null and not o.has(r.reaches_with)):
			continue
		var first := r.reaches_with == null or not _reached.has([r, o])   # (a flare doesn't run along anything: each is a burst of its own)
		_reached[[r, o]] = true   # (before what it gives: the chain can come back here from there)
		if r.reaches_give != null:
			o.apply(r.reaches_give, by, 1.0, depth + 1)
		if r.reach_damage > 0.0 and first:
			o.hurt(r.reach_damage * _strength(o, by), r.label().to_lower(), false, by)
		Fx.tracer(at, Combat.center(o.body), r.color, 2.0, 0.12)


## How strong it is on that body: your own on yourself is weaker (Conditions.own_reactions).
func _strength(o: Conditions, by: Node) -> float:
	return o.strength() * (Conditions.own_reactions if o.body is Player and by is Player else 1.0)


## A cloud of steam, burning ground: on the floor under it.
func _leave_behind(scene: PackedScene, by: Node, at: Vector3) -> void:
	var body := _on.body
	var world: Node = body.get_parent() if body.get_parent() is Node3D else Fx.world()   # (in the level: it pauses with it)
	if world == null:
		return
	var left: Node3D = scene.instantiate()
	world.add_child(left)
	left.global_position = _floor_under(at)
	if left is ConditionCloud:
		(left as ConditionCloud).by = by


## The floor under `at` (not the head of whoever stands there), or `at` if there's none close.
func _floor_under(at: Vector3) -> Vector3:
	if not _on.body.is_inside_tree():
		return at
	var hit := Combat.level_hit(_on.body.get_world_3d().direct_space_state, at, at + Vector3.DOWN * 6.0)
	return hit["position"] if not hit.is_empty() else at


func _show(r: ReactionDef, at: Vector3) -> void:
	if r.word != "":
		Fx.word(at + Vector3.UP * 0.9, r.word, r.color)
	if r.burst:
		Fx.shockwave(at, r.radius if r.radius > 0.0 else 1.5, r.color, r.ring)
	if r.sound != "":
		Sfx.play(r.sound, at)
