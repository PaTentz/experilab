class_name ShotOfYours
## A shot on your side landing on an enemy. One you fired (Shot.fire_yours) hits what you'd hit with a gun, through the same ray (heads, weak
## spots, body parts, friends online), as your weapon: its words, conditions and effects, with what you were doing when you fired it; and
## enemies see it coming. One of theirs you sent back hits them too, the one who fired it first of all.

const WARN_EVERY := 0.1   ## seconds from one warning to the next


## What's on its path this tick: first the ray a gun's bullet uses, then a body it only grazes with its size (no head bonus for a graze).
## `open`: no wall ends its path here. True when it ended on something.
static func hit(shot: Shot, from: Vector3, to: Vector3, open: bool) -> bool:
	if shot.by_player == null or not is_instance_valid(shot.by_player):
		return false
	var landed := _straight_on(shot, from, to, open) or _graze(shot, from, to)
	if DeadBodies.any():   # (after the living; the dead never stop it)
		DeadBodies.shot(shot.get_world_3d(), PackedVector3Array([from, to]), shot.ended_at if landed else to, func(_d: float) -> float: return shot.damage, shot.by_player, same(shot), shot.dead_hit, shot.radius)
	return landed


## Which hit on the dead this is (DeadBody.take): a shot and its blast are one, a boomerang coming back is another.
static func same(shot: Shot) -> int:
	return shot.get_instance_id() * (-1 if shot.coming_back else 1)


# (The ray reaches its size ahead, unless a wall stops it there: head-on, the precise hit comes before the graze.)
static func _straight_on(shot: Shot, from: Vector3, to: Vector3, open: bool) -> bool:
	if from.distance_to(to) <= 0.0001:
		return false
	PartBox.asked()
	var q := PhysicsRayQueryParameters3D.create(from, to + (to - from).normalized() * (shot.radius if open else 0.0), Layers.SHOT_HITS)
	var skip: Array[RID] = [shot.by_player.get_rid()]
	var space := shot.get_world_3d().direct_space_state
	for i in 8:
		q.exclude = skip
		var found := space.intersect_ray(q)
		if found.is_empty():
			return false
		var c: Object = found["collider"]
		if not Combat.shots_pass(c):   # (its standing shape lets them through: only its body parts take shots)
			if c.has_method("take_hit") and not (c is Node and not Combat.can_hurt(c as Node)):
				if not shot.def.pierce:
					_strike(shot, c, found["position"], true)
					return true
				_pierce(shot, c, found["position"], true)
			elif not (c is CharacterBody3D or c is RigidBody3D):   # (a body that takes no hits: past it)
				return false   # the level: Shot ends it there
		skip.append(found["rid"])
	return false


static func _graze(shot: Shot, from: Vector3, to: Vector3) -> bool:
	for t: Node in Combat.enemies(shot.get_tree()):
		if not Combat.can_hurt(t):
			continue
		var cap := Combat.hit_capsule(t)
		if Projectile.between(from, to, cap[0], cap[1]) >= shot.radius + float(cap[2]):
			continue
		var at := Geometry3D.get_closest_point_to_segment(Combat.center(t), from, to)
		if not shot.def.pierce:
			_strike(shot, t, at, false)
			return true
		_pierce(shot, t, at, false)
	return false


# A piercing shot's hit: it lands (once per thing per leg: a body part and its body count as one) and the shot flies on.
static func _pierce(shot: Shot, t: Object, at: Vector3, precise: bool) -> void:
	var body: Object = WeaponEffect.body_of(t)
	var key: Object = body if body != null else t
	if shot.hit_this_leg.has(key):
		return
	shot.hit_this_leg.append(key)
	deal(shot, t, shot.damage, at, shot.def.builds, shot.head_mult if precise else 1.0)


# The hit it ends on.
static func _strike(shot: Shot, t: Object, at: Vector3, precise: bool) -> void:
	var toss := shot.toss
	if toss != null and toss.weak_aim and shot.target_ok() and (t == shot.target or WeaponEffect.body_of(t) == shot.target):
		var f := shot.target as Fighter
		var part := f.part_at(at) if f != null else null
		if part == null or part.kind != BodyPart.Kind.ARMOUR:   # (it lands on the spot it flew at, unless armour caught it)
			t = shot.target
			at = BulletChain.spot_on(shot, shot.target, toss)
			precise = true
	var r := deal(shot, t, shot.damage, at, shot.def.builds, shot.head_mult if precise else 1.0)
	if toss != null and r != null and r.damage > 0.0 and is_instance_valid(shot.by_player):
		shot.by_player.did.emit(&"ignited")
		for i in shot.links:   # (points for every bullet it bounced off)
			shot.by_player.did.emit(&"bullet_chain")
	shot.end(at, Vector3.ZERO, true)


## A hit of yours through the one place all hits go, armed as your weapon: its words and conditions with the file's. The hitmarker is yours.
## `direct`: it struck (its push, lift and pull go with it); false = its blast reached (no shove).
static func deal(shot: Shot, t: Object, amount: float, at: Vector3, builds: Dictionary, head: float, direct := true) -> HitResult:
	var def := shot.def
	var s := Strike.of(shot.weapon, shot.action).head(head)
	for w: String in def.tags:
		if w != "shot":   # ("shot" is how your side reads an enemy's shot)
			s.tag(w)
	for c: Variant in builds:
		s.builds[c] = float(s.builds.get(c, 0.0)) + float(builds[c])
	s.moves = shot.moves
	if direct:
		s.push = def.push
		s.lift = def.lift
		s.pull = def.pull
	s.travel = shot.velocity if shot.velocity.length() > 0.01 else Vector3.ZERO
	s.back_then = shot.back_then
	s.hit_sparks = def.air_hit_sparks if shot.shot_down and def.air_hit_sparks != null else def.hit_sparks
	var r := Combat.strike(t, &"hit", amount, at, s)
	if r != null:
		if r.damage > 0.0 and is_instance_valid(shot.by_player):
			shot.by_player.hit_confirmed.emit(r)
		if shot.handler != null and is_instance_valid(shot.handler):
			shot.handler.tell_landed(shot.weapon, shot.action, r)
	return r


## Enemies about to be hit see it coming (ThreatReader SHOT), a few times a second. One that falls (an arrow, a bomb) is also LOB round
## where it is; one that blasts, BLAST as far as its blast reaches in its last moments (a bomb's fuse running out).
static func warn(shot: Shot, delta: float) -> void:
	shot.warn_in -= delta
	if shot.warn_in > 0.0:
		return
	shot.warn_in = WARN_EVERY
	var reader := ThreatReader.find(shot.get_tree())
	if reader == null:
		return
	reader.incoming(shot.global_position, shot.velocity, shot.radius)
	if shot.def.gravity > 0.0:
		reader.announce(ThreatReader.LOB, shot.global_position, 3.0, 0.25)
	if shot.def.blast_radius > 0.0 and shot.life < 0.6:
		reader.announce(ThreatReader.BLAST, shot.global_position, shot.def.blast_radius, 0.25)


# ---------------------------------------------------------------- one of theirs, sent back

## Did it get an enemy on its way from `from` to `to`? Then it ends there.
static func hit_sent_back(shot: Shot, from: Vector3, to: Vector3) -> bool:
	for t: Node in Combat.enemies(shot.get_tree()):
		var cap := Combat.hit_capsule(t)   # (the cheap test first: most are nowhere near)
		var near := ShotShape.near(shot, from, to, cap[0], cap[1])
		if near[0] < shot.radius + float(cap[2]) and Combat.can_hurt(t):
			_strike_sent_back(shot, t, Geometry3D.get_closest_point_to_segment(Combat.center(t), from + near[1], to + near[1]))
			return true
	return false


static func _strike_sent_back(shot: Shot, t: Node, at: Vector3) -> void:
	var s := Strike.new()
	s.builds = shot.def.builds.duplicate()
	s.hit_sparks = Fx.parried_shot_hits
	if shot.sent_well:
		s.tag("sent well")
	elif is_instance_valid(shot.shooter) and shot.shooter is Fighter:   # (only bounced off your guard: that's no parry)
		(shot.shooter as Fighter).rally.missed(shot.swing)
	var amount := shot.slash_damage if shot.slash_damage >= 0.0 else Combat.on_enemy(shot.damage)   # (its own damage is counted in your health)
	var result := Combat.strike_bare(t, &"parry", amount, at, s)
	var you := shot.parried_by if is_instance_valid(shot.parried_by) else null
	if you != null and result != null and result.damage > 0.0:
		you.hit_confirmed.emit(result)
	if shot.def.hatches != "" and t == shot.shooter:   # (back where it came from: it hatches in there)
		for c in t.get_children():
			if c is HatchedInside:
				(c as HatchedInside).back_in(you)
	shot.end(at, Vector3.ZERO, true)
