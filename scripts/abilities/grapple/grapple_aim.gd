class_name GrappleAim
extends RefCounted
## What the hook would catch: looks along rays from your eye and picks the best thing near your crosshair. It moves nothing.
## Grapple asks it at every press and for the HUD; a hook that missed asks it what it brushes past (snag). Its settings are the
## Grapple's (Lab: Movement > Grapple hook > Aim help).

const RINGS := [[0.34, 6], [0.67, 10], [1.0, 14]]   ## the directions searched round the crosshair: [share of aim_assist_deg, how many]

var too_close := false   ## what you aimed at in the last look is nearer than Minimum Range: the hook doesn't shoot
var _hook: Grapple
var _player: Player
var _ball: SphereShape3D   ## what a missed hook sweeps along (snag)


func _init(hook: Grapple) -> void:
	_hook = hook
	_player = hook.player


## What the hook would catch now, like a ray's result (position, normal, collider) plus "how": aim (dead under the
## crosshair), enemy, assist (near the crosshair) or ledge (a ledge top; "out": the way off it). {} = nothing, also when it's
## under Minimum Range (too_close). Only things you can see from your eye count.
func find() -> Dictionary:
	too_close = false
	var nearest := _hook.min_range
	if nearest > 0.0:
		var cam := _player.camera.global_transform
		var under := _ray(cam.origin, cam.origin - cam.basis.z * nearest, _mask())
		if not under.is_empty():   # (anything solid under the crosshair that close: no shot)
			too_close = true
			return {}
	var hit := _pick()
	if nearest > 0.0 and not hit.is_empty() and _player.camera.global_position.distance_to(hit["position"]) < nearest:
		too_close = true
		return {}
	return hit


## The order: an enemy dead under the crosshair, else the one nearest it (enemy_first). Then what's dead under the crosshair,
## unless there's a ledge near it, much closer. Dead on a wall just under its top: that top. Nothing dead under it: the
## nearest thing in the cone of aim_assist_deg.
func _pick() -> Dictionary:
	var cam := _player.camera.global_transform
	var eye := cam.origin
	var fwd := -cam.basis.z
	var straight := _ray(eye, eye + fwd * _hook.grapple_range, _mask())
	if not Surface.allows_hit(straight, &"hook"):
		straight = {}   # (a no-hook surface under the crosshair: nothing to catch there)
	if not straight.is_empty():
		straight["how"] = "aim"
	var coarse := Pad.grapple_assist_mult if Pad.using_pad else 1.0   # a stick aims coarser
	if not straight.is_empty() and would_parry(straight["collider"]):   # (right at it: that's what you meant)
		return straight
	if _hook.enemy_first and (straight.is_empty() or not _is_good(straight["collider"])):
		var foe := _enemy_near(eye, fwd, deg_to_rad(_hook.enemy_first_deg * coarse))
		if not foe.is_empty():
			return foe
	var cone := deg_to_rad(_hook.aim_assist_deg * coarse)
	if cone <= 0.0 or (not straight.is_empty() and not _hook.ledge_pick):
		return straight
	var around := _look_around(cam, cone)
	var feet := _player.global_position.y
	var best := _nearest_in_cone(eye, around, feet) if straight.is_empty() else straight
	if _hook.ledge_pick and not best.is_empty() and best["how"] != "ledge" and not _is_good(best["collider"]):
		var top := _ledge_instead(eye, best, around, feet)
		if not top.is_empty():
			return top
	return best


## Everything seen in the cone round the crosshair: [angle off it, hit], nearest the crosshair first.
func _look_around(cam: Transform3D, cone: float) -> Array:
	var eye := cam.origin
	var fwd := -cam.basis.z
	var found := []
	for r in RINGS.size():
		var a: float = cone * float(RINGS[r][0])
		var n: int = RINGS[r][1]
		for i in n:
			var t := TAU * (float(i) + 0.5 * float(r % 2)) / float(n)   # rings staggered: no gaps lined up
			var d := fwd.rotated((cam.basis.x * cos(t) + cam.basis.y * sin(t)).normalized(), a)
			var h := _ray(eye, eye + d * _hook.grapple_range, _mask())
			# (A surface the ray only grazes - the wall you run along - isn't something you were
			# aiming near: help never pulls you sideways onto it.)
			if not h.is_empty() and absf((h["normal"] as Vector3).dot(d)) > 0.2 and not would_parry(h["collider"]):
				found.append([a, h])
	return found


## The living enemy whose body is nearest the crosshair, within `cone` (radians), in reach and in
## view: the catch point on it, or {}. (Asked of the enemies themselves: the rings' rays slip past
## a thin one.)
func _enemy_near(eye: Vector3, fwd: Vector3, cone: float) -> Dictionary:
	var reach := _hook.grapple_range
	var near := []   # [angle off its body's edge, enemy, the point of its body nearest the crosshair]
	for e: Node in _player.get_tree().get_nodes_in_group("enemies"):
		if not e is Node3D or not Combat.is_alive(e) or would_parry(e):
			continue
		var c := Combat.hit_capsule(e)
		var p := Geometry3D.get_closest_points_between_segments(eye, eye + fwd * reach, c[0], c[1])[1]
		var dist := eye.distance_to(p)
		if dist < 0.1 or dist > reach + float(c[2]):
			continue
		var off := maxf(fwd.angle_to(p - eye) - atan(float(c[2]) / dist), 0.0)
		if off <= cone:
			near.append([off, e, p])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for n: Array in near:
		for p: Vector3 in [n[2], Combat.center(n[1])]:   # (that point behind a low wall: its middle may still show)
			var h := _ray(eye, eye + (p - eye).normalized() * reach)
			if h.is_empty() or not Surface.allows_hit(h, &"hook"):
				continue
			var col := h["collider"] as Node
			if col != null and (col == n[1] or (n[1] as Node).is_ancestor_of(col)):
				h["how"] = "enemy"
				return h
	return {}


## Nothing dead under the crosshair: the best thing in the cone, nearest the crosshair, where
## a ledge top or an enemy counts as ledge_weight as far off.
func _nearest_in_cone(eye: Vector3, around: Array, feet: float) -> Dictionary:
	var best := {}
	var best_score := INF
	for f: Array in around:
		var a: float = f[0]
		if a * (_hook.ledge_weight if _hook.ledge_pick else 1.0) >= best_score:
			break   # nothing further out can win any more
		var h: Dictionary = f[1]
		var good := {}
		if _hook.ledge_pick:
			good = h.duplicate() if _is_good(h["collider"]) else ledge(eye, h, feet)
		if good.is_empty() and not Surface.allows_hit(h, &"hook"):
			continue   # a no-hook surface (its top might still be a ledge: above)
		var score := a * _hook.ledge_weight if not good.is_empty() else a
		if score < best_score:
			best_score = score
			best = good if not good.is_empty() else h
			if not good.has("how"):   # (plain, or an enemy near the crosshair)
				best["how"] = "assist"
	return best


## The ledge you were going for when the pick is a plain wall or floor, or {}: one in the cone at less than near_ledge of its
## distance (you aimed just past it), or the pick's own top when you're dead on a wall just under it.
func _ledge_instead(eye: Vector3, pick: Dictionary, around: Array, feet: float) -> Dictionary:
	var near := eye.distance_to(pick["position"]) * _hook.near_ledge
	for f: Array in around:
		var h: Dictionary = f[1]
		if eye.distance_to(h["position"]) < near:
			var top := ledge(eye, h, feet)
			if not top.is_empty():
				return top
	if pick["how"] == "aim" and absf((pick["normal"] as Vector3).y) < 0.5:
		return ledge(eye, pick, feet)
	return {}


## If this hit is on a ledge you'd want (a walkable top above your feet, or a wall face just
## under one), the catch point on that top, ledge_in in from the rim; else {}. The point has
## to be in view from your eye (never through a wall, never under a roof).
func ledge(eye: Vector3, h: Dictionary, feet: float) -> Dictionary:
	var n: Vector3 = h["normal"]
	var top := {}
	var out := Vector3.ZERO   # (which way is off the ledge, for the way up over its rim)
	if n.y > 0.7:
		top = h   # the top itself (seen: a ray from your eye found it)
	elif absf(n.y) < 0.5:
		out = Vector3(n.x, 0.0, n.z).normalized()
		top = _top_of_wall(eye, h["position"], out)
	if top.is_empty() or not Surface.allows_hit(top, &"hook"):
		return {}
	var at: Vector3 = top["position"]
	if at.y < feet + 0.5 or eye.distance_to(at) > _hook.grapple_range:
		return {}   # a floor at your level (or out of reach): not a ledge to go for
	return {"position": at, "normal": Vector3.UP, "collider": top["collider"], "shape": top.get("shape", -1), "how": "ledge", "out": out}


## The walkable top just above this point of a wall, a little way in, or {}. `out`: the way off the wall, flat.
func _top_of_wall(eye: Vector3, p: Vector3, out: Vector3) -> Dictionary:
	var from := p - out * _hook.ledge_in + Vector3.UP * (_hook.ledge_up + 0.1)
	var top := _ray(from, from + Vector3.DOWN * (_hook.ledge_up + 0.2))
	if top.is_empty() or (top["normal"] as Vector3).y <= 0.7 or (top["position"] as Vector3).y < p.y - 0.05:
		return {}
	# The wall really ends there: open air over the top from just outside the rim (not a
	# floor behind a wall that goes on up), and that spot is in view from your eye.
	var top_y: float = (top["position"] as Vector3).y + 0.1
	var rim := Vector3(p.x, top_y, p.z) + out * 0.1
	if not _ray(rim, Vector3(p.x, top_y, p.z) - out * _hook.ledge_in).is_empty():
		return {}
	var seen := _ray(eye, rim)
	if not seen.is_empty() and (seen["position"] as Vector3).distance_to(rim) > 0.15:
		return {}
	return top


## A miss flying from `from` to `to`, on its way to `aimed_at`: the first edge or wall it passes within snag_distance of (a
## ledge it brushes: its top), with "frac" = how far along it was, or {}. Not right by your hand (the wall you run along).
func snag(from: Vector3, to: Vector3, aimed_at: Vector3) -> Dictionary:
	var eye := _player.camera.global_position
	if _hook.snag_distance <= 0.0 or to.distance_to(eye) < 3.0:
		return {}
	if _ball == null:
		_ball = SphereShape3D.new()
	_ball.radius = _hook.snag_distance
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball
	q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = to - from
	q.collision_mask = _mask()
	q.exclude = [_player.get_rid()]
	var frac := _space().cast_motion(q)
	if frac.is_empty() or frac[1] >= 1.0:
		return {}
	q.transform = Transform3D(Basis.IDENTITY, from + q.motion * frac[1])
	q.motion = Vector3.ZERO
	var info := _space().get_rest_info(q)
	if info.is_empty():
		return {}
	# Only what's ahead of it facing back (a wall in front, a block's face) or an edge/top it
	# passes over: never a wall running alongside you, never the underside of something.
	var n: Vector3 = info["normal"]
	if n.dot(-(aimed_at - from).normalized()) < 0.35 and n.y < 0.6:
		return {}
	var hit := {"position": info["point"], "normal": n, "collider": instance_from_id(info["collider_id"]), "shape": info.get("shape", -1)}
	var top := ledge(eye, hit, _player.global_position.y)
	if top.is_empty() and not Surface.allows_hit(hit, &"hook"):
		return {}   # brushed a no-hook surface: flies on
	var caught := top if not top.is_empty() else hit
	caught["frac"] = frac[1]
	return caught


## An enemy that would knock the hook away now: the aim help doesn't go for it (what you aim past it at is what you want).
func would_parry(n: Variant) -> bool:   # (Variant: what was in reach a tick ago may be gone)
	if not is_instance_valid(n):
		return false
	var f := fighter_of(n)
	return f != null and f.guard.would_parry_hook()


static func fighter_of(n: Object) -> Fighter:
	var node := n as Node
	for i in 4:
		if node == null or node is Fighter:
			break
		node = node.get_parent()
	return node as Fighter


static func is_enemy(n: Object) -> bool:
	var node := n as Node
	for i in 3:
		if node == null:
			return false
		if node.is_in_group("enemies"):
			return true
		node = node.get_parent()
	return false


## An enemy or a friend (online): a catch worth more than plain wall, like a ledge.
func _is_good(n: Object) -> bool:
	return n is FriendRopeBody or is_enemy(n)


## What the hook catches on: the level and enemies, and friends online (their rope bodies), but not where one of you fights a boss and the rest only watch.
func _mask() -> int:
	return Layers.SOLID | (Layers.FRIEND_ROPE if _hook.friend_hook and not Net.fights.watched_place() else 0)


func _space() -> PhysicsDirectSpaceState3D:
	return _player.get_world_3d().direct_space_state


func _ray(from: Vector3, to: Vector3, mask := Layers.SOLID) -> Dictionary:
	return _space().intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask, [_player.get_rid()]))
