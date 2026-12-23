class_name ShotEnding
## How a shot ends (Shot.end): its blast, the volley it splits into, what it leaves on the floor or hatches, its sound and its puff.
## Whose it is by then counts. An enemy's hurts you. Sent back (parried) it's yours: its blast hurts enemies, not you, and it neither splits
## nor leaves anything. Yours (fired by you): its blast hurts enemies, its split is yours too, and what it leaves never hurts you. A friend's
## copy: the looks only.

const BLAST_EDGE := 0.4      ## what's left of a blast's damage at its edge (1 = all of it, its middle)
const DEEPEST_SPLIT := 3     ## splits of splits stop here


## All of it, at `at`. `normal`: away from what it met (zero: none); `struck`: it hit something (not just its time running out).
static func play(shot: Shot, at: Vector3, normal: Vector3, struck: bool) -> void:
	var def := shot.def
	if blast_radius(shot) > 0.0:
		if not shot.cosmetic:
			_blast(shot, at + normal * 0.1)
		var yours := shot.by_player if shot.yours and not shot.cosmetic and is_instance_valid(shot.by_player) else null
		DeadBodies.blasted(at + normal * 0.1, blast_radius(shot), yours, _blast_damage(shot) * shot.damage_k, ShotOfYours.same(shot))
		Fx.explosion(at, blast_radius(shot), shot.shown_color(), def.air_explosion if shot.shot_down and def.air_explosion != null else def.explosion)
	if not shot.is_parried:
		if def.split != null and shot.depth < DEEPEST_SPLIT and (struck or def.split_in_air):
			_split(shot, at, normal)
		if def.leave != "":
			_leave(shot, at)
		if def.spreads != null and not shot.yours:
			Spread.start(def.spreads, shot, at)
		if def.raises != null and not shot.cosmetic:
			Solid.start(def.raises, shot, at, normal)
		if def.hatches != "" and struck and not shot.shot_down and not shot.yours and not shot.cosmetic and is_instance_valid(shot.shooter):
			Brood.hatch(def, shot.shooter as Fighter, at, normal, shot.shooter.get_parent())
	if def.end_sound != null:
		Sfx.play_def(def.end_sound, at, 1.3 if shot.shot_down else 1.0, 0.8 if shot.shot_down else 1.0)   # (the bigger one: louder, lower)
	if def.bursts != null:
		Fx.kill_burst(at, shot.shown_color(), def.bursts)
	else:
		Fx.impact(at, shot.shown_color().lightened(0.3), maxf(shot.radius * 4.0, 0.8 if not shot.is_parried else 1.6))


## How far its blast reaches: bigger when you shot it in the air.
static func blast_radius(shot: Shot) -> float:
	return shot.def.air_blast_radius if shot.shot_down else shot.def.blast_radius


static func _split(shot: Shot, at: Vector3, normal: Vector3) -> void:
	var fwd := shot.velocity.normalized() if shot.velocity.length() > 0.01 else Vector3.FORWARD
	if normal != Vector3.ZERO and fwd.dot(normal) < 0.0:
		fwd = fwd.bounce(normal)
	Volley.start(shot.def.split, shot.shooter if is_instance_valid(shot.shooter) else null, null, shot.target if shot.target_ok() else null, null,
		at + normal * (shot.radius + 0.05), fwd, shot.place(), shot.depth + 1, shot.side())


# ---------------------------------------------------------------- the blast

# Less toward its edge, stopped by walls. It wears down breakable cover whosever it is.
static func _blast(shot: Shot, at: Vector3) -> void:
	if shot.yours:
		_blast_yours(shot, at)
	elif shot.is_parried:
		_blast_sent_back(shot, at)
	else:
		_blast_you(shot, at)
	_blast_cover(shot, at)


static func _blast_damage(shot: Shot) -> float:
	return shot.def.air_hit_damage if shot.shot_down else shot.def.blast_damage


# How much of it is left this far from its middle, 0.4..1.
static func _left(shot: Shot, away: float) -> float:
	return lerpf(1.0, BLAST_EDGE, clampf(away / blast_radius(shot), 0.0, 1.0))


static func _blast_yours(shot: Shot, at: Vector3) -> void:
	var def := shot.def
	var r := blast_radius(shot)
	Shot.ignite_where(shot.get_tree(), at, func(p: Vector3, size: float) -> bool: return p.distance_to(at) <= r + size)
	var reached := 0
	for t: Node in Combat.enemies(shot.get_tree()):
		if not _reaches(shot, at, t):
			continue
		reached += 1
		ShotOfYours.deal(shot, t, _blast_damage(shot) * shot.damage_k * _left(shot, Combat.center(t).distance_to(at)), Combat.closest_point(t, at), _half_builds(def), 1.0, false)
	if not is_instance_valid(shot.by_player):
		return
	var whose := "your " + def.title()   # (it throws you too, if its file says so: a blast jump)
	if shot.shot_down:
		shot.by_player.own_blast(at, r, def.air_self_push, def.air_self_push_up, def.air_self_damage, whose)
		if reached > 0:
			shot.by_player.did.emit(&"airburst")
	else:
		shot.by_player.own_blast(at, r, def.self_push, def.self_push_up, def.self_damage, whose)


static func _blast_sent_back(shot: Shot, at: Vector3) -> void:
	for t: Node in Combat.enemies(shot.get_tree()):
		if not _reaches(shot, at, t):
			continue
		var s := Strike.new()
		s.builds = _half_builds(shot.def)
		s.hit_sparks = Fx.parried_shot_hits
		var amount := Combat.on_enemy(shot.def.blast_damage * _left(shot, Combat.center(t).distance_to(at)))
		var result := Combat.strike_bare(t, &"parry", amount, Combat.closest_point(t, at), s)
		if is_instance_valid(shot.parried_by) and result != null and result.damage > 0.0:
			shot.parried_by.hit_confirmed.emit(result)


# (Asked one enemy at a time as it goes: the blast on one can take others with it.)
static func _reaches(shot: Shot, at: Vector3, t: Node) -> bool:
	return Combat.can_hurt(t) and Combat.reaches(at, t) and Combat.center(t).distance_to(at) <= blast_radius(shot) + 1.0


static func _blast_you(shot: Shot, at: Vector3) -> void:
	var space := shot.get_world_3d().direct_space_state
	for p: Node3D in Players.targets():
		var c := p.global_position + Vector3.UP * 0.9
		var d := maxf(c.distance_to(at) - Projectile.PLAYER_RADIUS, 0.0)
		if d > blast_radius(shot) or Combat.level_between(space, at, c, p) or not p.has_method("receive_hit"):
			continue
		var dir := (c - at).normalized() if c.distance_to(at) > 0.05 else Vector3.UP
		var h := HitInfo.make(shot.def.blast_damage * Fighter.damage_scale * _left(shot, d), dir, shot.killer(), shot.def.flags, _blast_tags(shot.def))
		h.at = c
		h.by = shot.shooter if is_instance_valid(shot.shooter) else null
		h.build = _half_builds(shot.def)
		p.call("receive_hit", h)


static func _blast_cover(shot: Shot, at: Vector3) -> void:
	var space := shot.get_world_3d().direct_space_state
	var most := _blast_damage(shot) if shot.yours else Combat.on_enemy(_blast_damage(shot))
	for n: Node in shot.get_tree().get_nodes_in_group("arena_pieces"):
		var piece := n as ArenaPiece
		if piece == null or not piece.breakable or piece.is_broken:
			continue
		var d := piece.global_position.distance_to(at)
		if d <= blast_radius(shot) + 1.5 and not Combat.level_between(space, at, piece.global_position, piece):
			piece.receive_hit(HitInfo.make(most * _left(shot, d), Vector3.ZERO, shot.killer(), 0, _blast_tags(shot.def)))


static func _blast_tags(def: ShotDef) -> PackedStringArray:
	var tags := def.tags.duplicate()
	if not tags.has("explosive"):
		tags.append("explosive")
	return tags


# Its conditions at half (what its blast gives what it reaches).
static func _half_builds(def: ShotDef) -> Dictionary:
	var out := {}
	for c: Variant in def.builds:
		out[c] = float(def.builds[c]) * 0.5
	return out


# ---------------------------------------------------------------- what it leaves

# On the floor under where it ended (a fire patch; not on the head of whoever it hit), for leave_time.
static func _leave(shot: Shot, at: Vector3) -> void:
	var floor_at := Combat.level_hit(shot.get_world_3d().direct_space_state, at + Vector3.UP * 0.2, at + Vector3.DOWN * 6.0)
	if floor_at.is_empty():
		return
	var scene := BackgroundReader.here(shot.def.leave) as PackedScene if ResourceLoader.exists(shot.def.leave) else null
	var n := scene.instantiate() as Node3D if scene != null else null
	if n == null:
		return
	shot.place().add_child(n)
	n.global_position = floor_at["position"]
	n.add_to_group("projectiles_left")
	if not shot.yours:
		if shot.shooter_lost:
			n.set_meta(&"from", &"gone")
		else:
			n.set_meta(&"from", shot.shooter)   # (whose: a fight's end clears only its own fighters', and those of one that's gone)
	else:   # (it never hurts you; a friend's copy hurts nobody, their game does that)
		if "spare" in n:
			n.set("spare", shot.by_player)
		if "by" in n:
			n.set("by", shot.by_player)
		if shot.cosmetic and "harmless" in n:
			n.set("harmless", true)
	var t := Timer.new()   # (on it: cleared early, its timer goes with it)
	t.one_shot = true
	t.wait_time = shot.def.leave_time
	t.autostart = true
	t.timeout.connect(n.queue_free)
	n.add_child(t)
