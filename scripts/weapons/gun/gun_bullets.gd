class_name GunBullets
extends RefCounted
## What a gun's bullets do. A bullet has no travel time: the whole way is worked out as it leaves, bent
## for a gun with bullet drop, and it hits what it meets. Also the streak it draws, and the enemy shots
## a blast pops. The Gun fires these; Net draws a friend's streaks with the same function.

const BURNING: ConditionDef = preload("res://resources/conditions/burning.tres")


## One bullet (or one pellet) of `s`: from your eyes along `dir`. It goes on through `s.pierce` enemies;
## walls stop it.
static func fire(gun: Gun, origin: Vector3, dir: Vector3, s: GunShot) -> void:
	PartBox.asked()
	var space := gun.get_world_3d().direct_space_state
	var way := path(origin, dir, gun.stats)
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = Layers.SHOT_HITS   # world + targets + friends online + kit enemies' body parts, not casings
	var skip: Array[RID] = [gun.player.get_rid()]
	var end := way[way.size() - 1]
	var left := s.pierce
	var hit_target := false
	var hit_world := false
	var done := false
	for i in way.size() - 1:
		query.from = way[i]
		query.to = way[i + 1]
		var mine := Shot.shootable_on(gun.get_tree(), query.from, query.to)   # (your own grenade in the air)
		if mine != null:
			query.to = Geometry3D.get_closest_point_to_segment(mine.global_position, query.from, query.to)
		while not done:
			query.exclude = skip
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				if mine != null:   # (nothing in front of it: the bullet sets it off and stops there)
					end = mine.global_position
					mine.set_off()
					done = true
				break
			var what: Object = hit["collider"]
			if Combat.shots_pass(what):   # (its standing shape: only its body parts take shots)
				skip.append(hit["rid"])
				continue
			end = hit["position"]
			if not what.has_method("take_hit") or (what is Node and not Combat.can_hurt(what as Node)):   # (the countdown: it glances off)
				_mark_wall(gun, end, hit["normal"], hit["collider"])
				hit_world = true
				done = true
				break
			_hit(gun, s, what, end, origin.distance_to(end))
			hit_target = true
			if left <= 0:
				done = true
				break
			left -= 1
			skip.append(hit["rid"])
			if what.has_method("also_skip"):   # (a body part: not its fighter again either)
				skip.append_array(what.call("also_skip"))
			elif what.has_method("shot_skips"):   # (a fighter: not its parts either)
				skip.append_array(what.call("shot_skips"))
			end = way[way.size() - 1]   # (carries on until the next thing)
		if done:
			break
	if DeadBodies.any():   # (after the living: the dead never stop it)
		DeadBodies.shot(gun.get_world_3d(), way, end, func(d: float) -> float: return s.damage * falloff(gun.stats, d), gun.player, s.get_instance_id())
	gun.shot.emit(origin, end, hit_target, hit_world)
	var out_of_the_gun := s.seen_from == Vector3.INF
	draw_streak(gun.view.muzzle_at() if out_of_the_gun else s.seen_from, end, gun.def(), gun.stats, 1.0 if s.charged() else s.charge, s.boosted,
		gun.view.barrel() if out_of_the_gun else null, s.look)


## It met something it can hurt.
static func _hit(gun: Gun, s: GunShot, what: Object, at: Vector3, dist: float) -> void:
	var stats := gun.stats
	var damage := s.damage * falloff(stats, dist)
	if stats.close_range > 0.0 and dist <= stats.close_range:   # point blank
		damage *= stats.close_mult
		s.close_hits += 1
	var blow := Strike.of(gun.def(), s.id).head(stats.head_mult)   # (what its hits are: tags, posture, head bonus)
	if s.second:   # (and what this action's hits build up)
		for c: ConditionDef in s.action.builds:
			blow.builds[c] = float(blow.builds.get(c, 0.0)) + s.action.builds[c]
		if s.burns() and stats.burn_builds > 0.0:
			blow.builds[BURNING] = float(blow.builds.get(BURNING, 0.0)) + stats.burn_builds
	if s.cut != null:
		blow.cut = BladeCut.make(at, s.cut.plane.normal, s.cut.travel, s.cut.color)
		blow.cut.by_bullet = true
	var result := Combat.strike(what, &"hit", damage, at, blow)
	var freeze := GunFeel.head_freeze(stats.shot_weight) * gun.head_freeze
	if result != null and result.crit and freeze > 0.002:   # (a head hit lands hard: heavy guns)
		Fx.hitstop(freeze)
	var look := gun.def().streak_now()
	Fx.impact(at, look.hit_look(), look.hit_size)
	if result != null:
		gun.tell_landed(gun.def(), s.id, result)
		gun.player.hit_confirmed.emit(result)   # (every hit of yours, whatever landed it: the HUD marker, healing, your state, the hook)


static func _mark_wall(gun: Gun, at: Vector3, normal: Vector3, wall: Object) -> void:
	var look := gun.def().streak_now()
	Fx.impact(at, Color(1.0, 1.0, 0.85, look.hit_opacity), look.wall_size)
	Fx.bullet_hole(at, normal, wall)


## Where a bullet goes, as points to cast between: straight from `origin` along `dir`, then (bullet drop)
## bending down past s.drop_start.
static func path(origin: Vector3, dir: Vector3, s: WeaponStats) -> PackedVector3Array:
	var pts := PackedVector3Array([origin])
	if s.drop_start <= 0.0 or s.drop_at_200 <= 0.0 or s.drop_start >= s.max_range:
		pts.append(origin + dir * s.max_range)
		return pts
	pts.append(origin + dir * s.drop_start)
	var d := s.drop_start
	while d < s.max_range:
		d = minf(d + 10.0, s.max_range)
		pts.append(origin + dir * d + Vector3.DOWN * s.drop_at(d))
	return pts


## How much of its damage is left at this distance (1 = all of it).
static func falloff(s: WeaponStats, dist: float) -> float:
	if s.falloff_start <= 0.0 or s.falloff_end <= s.falloff_start:
		return 1.0
	return lerpf(1.0, s.falloff_min_mult, clampf((dist - s.falloff_start) / (s.falloff_end - s.falloff_start), 0.0, 1.0))


## The streak (StreakDef) of a shot of `d` from `from` to where it ended: straight, or bent like the shot
## (bullet drop, by the numbers `s` it was fired with) over the same distance. `charge`: a charged shot's is
## wider; `boosted`: after a perfect reload; `own`: a look of its own instead of the gun's.
static func draw_streak(from: Vector3, to: Vector3, d: WeaponDef, s: WeaponStats, charge := 0.0, boosted := false, barrel: Node3D = null, own: StreakDef = null) -> void:
	var look := own if own != null else d.streak_now()
	var color := look.boosted_color if boosted else look.color
	var width := look.width * (1.0 + charge * 3.0 if look.by_charge else 1.0)
	var way := PackedVector3Array([from])
	var total := from.distance_to(to)
	var end_drop := s.drop_at(total)
	if end_drop <= 0.0:
		way.append(to)
	else:   # (it sits above the straight line between its ends by drop(d) short of the even share)
		var n := clampi(int(total / 12.0), 3, 24)
		for i in range(1, n + 1):
			var t := float(i) / float(n)
			way.append(from.lerp(to, t) + Vector3.UP * (end_drop * t - s.drop_at(total * t)))
	Fx.streak(way, look, color, width, barrel)


## A gun of many pellets, aimed straight at your own grenade in the air: it goes off even when every
## pellet happened to spread past it.
static func shoot_mine(gun: Gun, origin: Vector3, dir: Vector3) -> void:
	var mine := Shot.shootable_on(gun.get_tree(), origin, origin + dir * gun.stats.max_range)
	if mine == null:
		return
	PartBox.asked()
	var q := PhysicsRayQueryParameters3D.create(origin, mine.global_position, Layers.SOLID | Layers.PARTS, [gun.player.get_rid()])
	if gun.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		mine.set_off()


## Pop the enemy shots in front of you (WeaponStats "Clear Shots", the shotgun's job): within
## clear_shots_range of `from`, inside clear_shots_cone of `dir`, not behind a wall. Shots on your side
## and ones that can't be blocked stay. Returns how many it popped.
static func clear_shots(gun: Gun, from: Vector3, dir: Vector3) -> int:
	var reach := gun.stats.clear_shots_range
	var cos_cone := cos(deg_to_rad(gun.stats.clear_shots_cone))
	var space := gun.get_world_3d().direct_space_state
	var gets := func(at: Vector3, size: float, shot: ShotDef) -> bool:
		var to := at - from
		var d := to.length()
		if d > reach + size or (d > 0.01 and dir.dot(to / d) < cos_cone) or shot.flags & HitInfo.UNBLOCKABLE != 0:
			return false
		return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at, Layers.SOLID)).is_empty()
	var n := ShotField.pop(gets)
	for node: Node in gun.get_tree().get_nodes_in_group("shots"):
		var k := node as Shot
		if k == null or k.on_your_side() or k.cosmetic or k.is_queued_for_deletion() or not gets.call(k.global_position, k.radius, k.def):
			continue
		k.pop()
		n += 1
	if n > 0:
		Sfx.play("pop", from + dir * 2.0)
		gun.shots_cleared.emit(n)
	return n
