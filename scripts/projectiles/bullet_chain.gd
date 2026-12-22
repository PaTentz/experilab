class_name BulletChain
## Tossed bullets of yours (TossDef: the hand cannon's): hit one in the air and it ignites. What flies out of it goes at the next bullet in
## the air, and that one ignites too, stronger each time; with none left it goes at the enemy nearest your crosshair. Shot flies them.


## `shot`, a tossed bullet, was hit: it ignites. `links`: how many bullets it bounced off before this one.
static func ignite(shot: Shot, links := 0) -> void:
	shot.ended = true
	shot.queue_free()
	var t := shot.def as TossDef
	if t.ignites == null or not is_instance_valid(shot.by_player):
		return
	var at := shot.global_position
	var next := next_for(shot, t)
	var way := -shot.by_player.camera.global_basis.z
	if next != null:
		way = (spot_on(shot, next, t) - at).normalized()
	Telemetry.count("bullets_ignited" if links == 0 else "bullets_chained")
	Fx.hitstop(t.hit_freeze if links == 0 else t.chain_freeze)
	Fx.impact(at, t.ignites.color.lightened(0.3), 1.6)
	var burning := Shot.fire_yours(t.ignites, shot.by_player, shot.weapon, at, way, shot.handler, next, 1.0,
		shot.damage_k * (1.0 + t.chain_damage * links), shot.head_mult)
	if burning != null:
		burning.action = shot.action
		burning.toss = t
		burning.links = links


## Where a burning bullet goes from where `shot` is: the nearest other one in the air; with none, the enemy nearest your crosshair. Only what
## it can see, and null when there's nothing.
static func next_for(shot: Shot, t: TossDef) -> Node3D:
	var at := shot.global_position
	var space := shot.get_world_3d().direct_space_state
	var best: Node3D = null
	var best_d := t.chain_range
	for n: Node in shot.get_tree().get_nodes_in_group("shots"):
		var s := n as Shot
		if s == null or s == shot or not s.yours or s.cosmetic or s.ended or not s.def is TossDef:
			continue
		var d := s.global_position.distance_to(at)
		if d < best_d and not Combat.level_between(space, at, s.global_position):
			best = s
			best_d = d
	return best if best != null else _enemy_you_look_at(shot, t, space)


static func _enemy_you_look_at(shot: Shot, t: TossDef, space: PhysicsDirectSpaceState3D) -> Node3D:
	var at := shot.global_position
	var eye := shot.by_player.camera.global_position
	var look_way := -shot.by_player.camera.global_basis.z
	var best: Node3D = null
	var best_dot := -2.0
	for e: Node in Combat.enemies(shot.get_tree()):
		if not e is Node3D or not Combat.can_hurt(e):
			continue
		var c := Combat.center(e)
		var dot := (c - eye).normalized().dot(look_way)
		if dot > best_dot and c.distance_to(at) <= t.find_range and not Combat.level_between(space, at, c, e):
			best = e
			best_dot = dot
	return best


## Where on `n` a burning bullet flies: another bullet, an enemy's weak spot, or its middle.
static func spot_on(shot: Shot, n: Node3D, t: TossDef) -> Vector3:
	if n is Shot:
		return n.global_position
	return Combat.weak_spot(n, shot.global_position, t.ignites.tags, shot.head_mult) if t.weak_aim else Combat.center(n)


## The way `shot` (burning) flies this tick, `dir` until now: straight at the next bullet; when that one landed, or something else set it
## off, on to the next.
static func steer(shot: Shot, dir: Vector3) -> Vector3:
	if not is_instance_valid(shot.by_player):
		return dir
	if shot.chasing and (not shot.target_ok() or (shot.target is Shot and (shot.target as Shot).ended)):
		shot.target = next_for(shot, shot.toss)
		if shot.target != null:
			dir = _way_to(shot)
	shot.chasing = shot.target != null
	return _way_to(shot) if shot.target is Shot else dir


static func _way_to(shot: Shot) -> Vector3:
	return (spot_on(shot, shot.target, shot.toss) - shot.global_position).normalized()


## On its way to the next bullet, past everything else: did it get there this tick (then that one ignites)?
static func reaches_next(shot: Shot, from: Vector3, to: Vector3) -> bool:
	var next := shot.target as Shot
	if next.ended or Projectile.between(from, to, next.global_position, next.global_position) > maxf(next.def.shoot_size, shot.radius):
		return false
	shot.ended = true
	shot.queue_free()
	shot.show_way(next.global_position)
	ignite(next, shot.links + 1)
	return true
