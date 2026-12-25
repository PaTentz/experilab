class_name DeadBodies
extends RefCounted
## The dead bodies that lie around (DeadBody), and how your hits find them. Whatever of yours hits calls this after it's done with the
## living: they always come first, and a dead one never stops a shot, takes a hit from someone alive or gets in your way.

## What else lies about from an enemy and isn't a body (PotluckThings): a node in this group goes when the bodies go (clear), and each explosion calls its blown(at, radius).
const LEFTOVERS := &"dead_leftovers"

static var all: Array[DeadBody] = []   ## the ones you can hit, the oldest first


static func any() -> bool:
	return not all.is_empty()


## None left (another try, the main menu): the place they lay in is gone.
static func clear() -> void:
	for b: DeadBody in all.duplicate():
		b.queue_free()
	all.clear()
	Fx.get_tree().call_group(LEFTOVERS, &"queue_free")


## One more: too many (Fx.max_dead_bodies), and the oldest that's down on the floor sinks away (none is: the oldest).
static func add(b: DeadBody) -> void:
	all.append(b)
	thin_out()


## Too many of them: see add(). One that may fly out first (DeadBodyLook.flies_out) only goes once it has come to rest (DeadBody asks again then).
static func thin_out() -> void:
	while all.size() > maxi(Fx.max_dead_bodies, 1):
		var goes := all.find_custom(func(d: DeadBody) -> bool: return d.is_down and (d.is_still() or not d.look.flies_out))
		if goes < 0:
			goes = all.find_custom(func(d: DeadBody) -> bool: return not d.look.flies_out)
		if goes < 0:
			return
		all[goes].sink()


## A shot of yours went along `way` (points) and ended at `end`: it goes through every dead body before that. `damage`: how much it does that far
## out (given metres). `same`: which shot it is (the pellets of one blast count as one hit). `went_through`: the ones it hit already.
## `wide`: half as wide as it is (one you see fly), it hits what it only touches with its side too.
static func shot(world: World3D, way: PackedVector3Array, end: Vector3, damage: Callable, by: Player, same: int, went_through: Array = [], wide := 0.0) -> void:
	if all.is_empty():
		return
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = Layers.DEAD
	var skip: Array[RID] = []
	for b: Variant in went_through:   # (some may be gone by now)
		if is_instance_valid(b):
			skip.append_array((b as DeadBody).rids())
	var far := way[0].distance_to(end)
	for i in way.size() - 1:
		q.from = way[i]
		q.to = way[i + 1]
		var last := way[0].distance_to(q.to) >= far
		if last:
			q.to = end
		while true:
			q.exclude = skip
			var hit := world.direct_space_state.intersect_ray(q)
			if hit.is_empty():
				break
			var piece := hit["collider"] as DeadPiece
			skip.append(hit["rid"])   # (its own too: one that just went to lumps isn't its body's any more, but still there till the frame ends)
			if piece.is_queued_for_deletion():
				continue
			skip.append_array(piece.whole.rids())
			went_through.append(piece.whole)
			_shot_in(piece, hit["position"], way[0], q, damage, by, same)
		if wide > 0.0:
			for b: DeadBody in all.duplicate():
				if went_through.has(b):
					continue
				for p in b.pieces:
					var at := p.nearest(Geometry3D.get_closest_point_to_segment(p.middle(), q.from, q.to))
					var on_way := Geometry3D.get_closest_point_to_segment(at, q.from, q.to)
					if at.distance_to(on_way) <= wide and not Combat.level_between(world.direct_space_state, on_way, at):
						went_through.append(b)
						_shot_in(p, at, way[0], q, damage, by, same)
						break
		if last:
			return


static func _shot_in(piece: DeadPiece, at: Vector3, from: Vector3, q: PhysicsRayQueryParameters3D, damage: Callable, by: Player, same: int) -> void:
	var hit := HitInfo.make(damage.call(from.distance_to(at)), (q.to - q.from).normalized(), "shot")
	hit.at = at
	land(piece, hit, by, same)


## A blow of yours lands on `piece`.
static func land(piece: DeadPiece, hit: HitInfo, by: Player, same := 0) -> void:
	if by != null and is_instance_valid(by):
		by.healing.hit_dead(hit.amount)
	piece.whole.take(hit, piece, same)


## The piece of `b` nearest to `eye`, where on it, and how well it's in your view (more = better): what lies right in the middle of it first.
## [null, zero, -INF]: none within `reach`.
static func in_reach(b: DeadBody, eye: Vector3, fwd: Vector3, reach: float) -> Array:
	var q := PhysicsRayQueryParameters3D.create(eye, eye + fwd * reach, Layers.DEAD)
	var hit := b.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and (hit["collider"] as DeadPiece).whole == b:
		return [hit["collider"], hit["position"], 2.0]
	var best: DeadPiece = null
	var at := Vector3.ZERO
	var most := -INF
	for p in b.pieces:
		var near := p.nearest(eye)
		var d := near.distance_to(eye)
		if d > reach:
			continue
		var score := (near - eye).normalized().dot(fwd) - d / maxf(reach, 0.1) * 0.3
		if score > most:
			most = score
			best = p
			at = near
	return [best, at, most]


## Something of yours lands on the ground at `at` (a slam, a dive): what lies within `radius` is thrown up.
## (The sword's dive is a slam too, and both land in the same step: together they're one hit.)
static func slammed(at: Vector3, radius: float, damage: float, by: Player, cut: BladeCut = null) -> void:
	for b: DeadBody in all.duplicate():
		var p := b.nearest_piece(at)
		if p == null or p.nearest(at).distance_to(at) > radius or Combat.level_between(b.get_world_3d().direct_space_state, at + Vector3.UP * 0.4, p.middle() + Vector3.UP * 0.2):
			continue
		var hit := HitInfo.make(damage, Vector3.UP, "slam", 0, PackedStringArray(["slam"]))
		hit.at = p.nearest(at)
		hit.cut = cut
		b.ground = radius
		land(p, hit, by, -Engine.get_physics_frames())


## An explosion, whoever's: it tears apart what lies in it. Yours (`by`): `damage` is what it does in its middle, `same` the shot it came out of (one
## that went through it and then blew up beside it is one hit).
static func blasted(at: Vector3, radius: float, by: Player = null, damage := 0.0, same := 0) -> void:
	Fx.get_tree().call_group(LEFTOVERS, &"blown", at, radius)
	for b: DeadBody in all.duplicate():
		if Fx.now() - b.born < 0.2:   # (what it killed: that has its own)
			continue
		var p := b.nearest_piece(at)
		if p == null or p.nearest(at).distance_to(at) > radius or Combat.level_between(b.get_world_3d().direct_space_state, at + Vector3.UP * 0.1, p.middle() + Vector3.UP * 0.2):
			continue
		var left := lerpf(1.0, ShotEnding.BLAST_EDGE, clampf(p.nearest(at).distance_to(at) / maxf(radius, 0.1), 0.0, 1.0))
		var hit := HitInfo.make(damage * left, (p.middle() - at).normalized(), "explosion", 0, PackedStringArray(["explosive"]))
		hit.at = at
		b.ground = radius
		land(p, hit, by, same)
