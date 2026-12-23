class_name EnemyThing
extends Node3D
## What an enemy made and that hurts you without flying: a laser (Beam), something that spreads over the floor (Spread). Whose it is, that it goes
## when the fight ends (Volley.clear_all), how it hits you, and what the ring round the crosshair says about it (ThreatRing) are the same for all.

const GROUP := "enemy_things"

var shooter: Node3D       ## whose it is (may be gone by now)


func _enter_tree() -> void:
	add_to_group(GROUP)


## Whose it is. (`lost`: whoever that was is no longer there.)
func made_by(who: Node3D, lost := false) -> void:
	shooter = who
	set_meta(&"from", &"gone" if lost else who)


## "Killed by": the enemy's name and this one's.
func killer(called: String) -> String:
	var who: String = shooter.get("title") if is_instance_valid(shooter) and shooter.get("title") != null else ""
	return ("%s %s" % [who.to_lower(), called]).strip_edges()


## The place of it that's about to get you, seen from `feet`, or INF: none is near.
func threatens(_feet: Vector3) -> Vector3:
	return Vector3.INF


## What it allows (HitInfo's flags): the colour of its mark.
func flags_now() -> int:
	return 0


## It gets `p` at `at`, going `dir`: the hit as you take it (a dash is out of it, Enemy Damage counts).
func hurt(p: Node3D, what: HitPayload, called: String, at: Vector3, dir: Vector3) -> void:
	var amount := what.damage * Fighter.damage_scale
	if not p.has_method("receive_hit"):   # (someone who only takes plain hits)
		p.call("take_hit", amount, dir, killer(called))
		return
	var h := what.info(amount, dir, killer(called))
	h.at = at
	h.by = shooter if is_instance_valid(shooter) else null
	var abilities: Variant = p.get("abilities")
	if abilities != null and abilities.evades(h):
		return
	p.call("receive_hit", h)
