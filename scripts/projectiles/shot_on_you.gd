class_name ShotOnYou
## An enemy's shot getting to you (Shot, while it's still theirs): whether it touches you, what happens when it does (you're hit, you dash
## through it, your fist or guard sends it back), and the glint of one you can parry. Sent back, it's no longer here: Shot does the rest.

const OFF_THE_BLADE := 4.5   ## a swing's cut that gets you with its fighter this close (metres) counts as the swing itself for your fist

enum Met { HIT, DODGED, SENT_BACK }


## It flew from `from` to `to` this tick. True when that was the end of its way to you (it hit someone, or was sent back).
static func hit(shot: Shot, from: Vector3, to: Vector3) -> bool:
	for p: Node3D in Players.targets():
		if shot.passed.has(p):   # (dodged through it already: it flies on past you)
			continue
		var by := _touches(shot, p, from, to)
		if by == Vector3.INF:
			continue
		var feet := p.global_position
		var at := Geometry3D.get_closest_point_to_segment(feet + Vector3.UP * 0.9, from + by, to + by)
		var dir := shot.velocity.normalized() if shot.velocity.length() > 0.01 else (feet - from).normalized()
		if p.has_method("receive_hit"):
			match _meet(shot, p, at, dir):
				Met.DODGED:
					shot.passed[p] = true
					continue
				Met.SENT_BACK:
					return true
		else:
			_plain_hit(shot, p, dir)
		shot.end(at, Vector3.ZERO, true)
		return true
	return false


# Which part of it touches them on its way (from its middle), or INF: none does.
static func _touches(shot: Shot, p: Node3D, from: Vector3, to: Vector3) -> Vector3:
	var feet := p.global_position
	var reach := shot.radius + Projectile.PLAYER_RADIUS
	if shot.def.long <= 0.0:
		return Vector3.ZERO if Projectile.between(from, to, feet + Vector3.UP * 0.45, feet + Vector3.UP * 1.35) < reach else Vector3.INF
	var high := tall(p)   # (a long one is there to be slid under: it meets you as tall as you are now)
	var near := ShotShape.near(shot, from, to, feet + Vector3.UP * minf(0.45, high * 0.5), feet + Vector3.UP * maxf(high - 0.45, high * 0.5))
	var by: Vector3 = near[1]
	if near[0] >= reach or (by != Vector3.ZERO and Combat.level_between(shot.get_world_3d().direct_space_state, to, to + by, p)):
		return Vector3.INF
	return by


## How tall they are now, metres: sliding makes you low.
static func tall(p: Node3D) -> float:
	var shape := p.get_node_or_null("CollisionShape3D") as CollisionShape3D
	var cap := shape.shape as CapsuleShape3D if shape != null else null
	return cap.height if cap != null else 1.8


# The hit, as you take it: a dash goes through it, a fist in time or your guard sends it back.
static func _meet(shot: Shot, p: Node3D, at: Vector3, dir: Vector3) -> Met:
	var h := shot.def.info(shot.def.damage * Fighter.damage_scale, dir, shot.killer())
	h.at = at
	h.by = shot.shooter if is_instance_valid(shot.shooter) else null
	var swinger := shot.shooter as Fighter if shot.swing > 0 and is_instance_valid(shot.shooter) else null
	if swinger != null and swinger.global_position.distance_to(p.global_position) < OFF_THE_BLADE:
		h.tags = h.tags.duplicate()
		h.tags.append("off the blade")   # (as good as the blade itself: a punch in time, or a moment late, stops the swing)
	var abilities: Variant = p.get("abilities")
	if abilities != null and abilities.evades(h):   # a dash through it: it goes on (a dodge roll through a bullet)
		return Met.DODGED
	var fist := p.get("fist") as Fist
	if swinger != null and not h.has("off the blade") and fist != null and fist.sends_back(shot):
		return Met.SENT_BACK
	p.call("receive_hit", h)
	if swinger == null:
		return Met.HIT
	if h.parried:   # (right up against you: your guard met it as it landed)
		shot.parry(-dir, 1.5, 1.0, p as Player)
		shot.sent_well = true
		shot.slash_damage = h.slash_damage
		return Met.SENT_BACK
	swinger.cut_landed(shot.swing)
	if not h.met:
		swinger.rally.missed(shot.swing)
	return Met.HIT


# Someone who only takes plain hits (a friend's stand-in): shoved from here.
static func _plain_hit(shot: Shot, p: Node3D, dir: Vector3) -> void:
	var before: float = p.get("health")
	p.call("take_hit", shot.def.damage * Fighter.damage_scale, dir, shot.killer())
	if shot.def.push > 0.0 and p is CharacterBody3D and float(p.get("health")) < before:
		(p as CharacterBody3D).velocity += dir * shot.def.push


## A swing's cut on its way to you: it glints as you can parry it (the blade did, if you were close), and once it's past you without
## touching you, its fighter knows you got out of its way.
static func watch(shot: Shot) -> void:
	if not shot.target_ok() or shot.velocity.length() < 0.5:
		return
	var middle := shot.target.global_position + Vector3.UP * 0.9
	var ahead := (middle - shot.global_position).dot(shot.velocity.normalized())
	var swinger := shot.shooter as Fighter if is_instance_valid(shot.shooter) else null
	if not shot.glinted and Fighter.parry_lead > 0.0 and shot.parryable() and ahead > 0.0:
		var left := maxf(ahead - shot.radius - Projectile.PLAYER_RADIUS, 0.0) / shot.velocity.length()
		if left <= Fighter.parry_lead:
			shot.glinted = true
			if Fighter.glint_on and swinger != null and shot.nearest(middle).distance_to(middle) < ahead + 1.5:
				Fighters.events.glint.emit(swinger, shot, left)
	if ahead < 0.0 and not shot.judged and not shot.aside:
		shot.judged = true
		if swinger != null:
			swinger.rally.missed(shot.swing)
			if swinger.global_position.distance_to(shot.target.global_position) < 20.0:
				swinger.habits.answered("dodges")
