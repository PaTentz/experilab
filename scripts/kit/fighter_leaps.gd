class_name FighterLeaps
extends RefCounted
## A fighter's arena spots and leaps, split out of fighter.gd: which spots are free for it,
## which it can reach, how high an arc fits under the roof, whether a ray hits the level. The
## leap itself (its state, its tick) stays on the Fighter.

const ARC_STEPS := 8   ## points along an arc checked against walls and ceilings


## The kinds of arena spot free for it now (the picker skips moves that need one it hasn't).
static func free_spots(f: Fighter) -> Dictionary:
	var out := {}
	if f.arena == null:
		return out
	for a in f.arena.all_spots():
		if out.has(a.kind):
			continue
		if a.active and (a.taken_by == null or not is_instance_valid(a.taken_by)) and can_reach(f, a):   # (the one it stands on isn't free: no leap in place, as FightArena.pick_spot)
			out[a.kind] = true
	return out


## Can it get to this spot: a leap that clears the walls and ceilings on the way (indoors, a
## spot behind a wall or under a low roof it can't arc to is skipped).
static func can_reach(f: Fighter, a: ArenaSpot) -> bool:
	return leap_height(f, f.global_position, a.global_position, 3.0) >= 0.0   # (any arc up to the usual 3 m)


## The highest arc up to `want` metres (over the straight line, at its top) from `from` to `to`
## that its body fits through: lower under a ceiling; -1 when even a low one hits a wall.
static func leap_height(f: Fighter, from: Vector3, to: Vector3, want: float) -> float:
	if not f.is_inside_tree():
		return want
	var c := f.get_hit_capsule()
	var mid: Vector3 = (c[0] + c[1]) * 0.5
	var low := mid - f.global_position + Vector3.UP * 0.1   # (its middle, a little up off the floor)
	var top: Vector3 = c[1] + Vector3.UP * float(c[2]) - f.global_position   # (the top of its head)
	var space := f.get_world_3d().direct_space_state
	for h in [want, want * 0.6, want * 0.3, minf(want, 0.3)]:
		if arc_clear(f, space, from, to, h, [low, top]):
			return h
	return -1.0


## A ray hits the level (walls, floors, ceilings), not a body (it, you, other fighters).
static func hits_level(f: Fighter, space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	var skip: Array[RID] = [f.get_rid()]
	for i in 6:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return false
		if not (hit["collider"] is CharacterBody3D):
			return true
		skip.append(hit["rid"])
	return false


static func arc_clear(f: Fighter, space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, h: float, offsets: Array) -> bool:
	for off: Vector3 in offsets:
		var prev := from + off
		for i in range(1, ARC_STEPS + 1):
			var k := float(i) / ARC_STEPS
			var p := from.lerp(to, k) + Vector3.UP * h * 4.0 * k * (1.0 - k) + off
			if hits_level(f, space, prev, p):
				return false
			prev = p
	return true


const WAYS_ROUND: Array[float] = [0.5, 3.0, 6.0, -2.5]   ## arcs a leap through the open air tries, metres over the straight line: nearly straight, over what's in the way, under it

## The arc that has room for its whole body from where it is (or `off` from there) to `to`, with nothing in the way; NAN = none.
## Taking off (`now`) it takes the first its body really fits through.
static func air_way(f: Fighter, to: Vector3, off := Vector3.ZERO, now := false) -> float:
	var first := NAN
	var from := f.global_position + off
	var side := (to - from).cross(Vector3.UP).normalized() * 0.6
	var space := f.get_world_3d().direct_space_state
	for h in WAYS_ROUND:
		if arc_clear(f, space, from, to, h, [Vector3.UP * 0.5, Vector3.UP * 1.2 + side, Vector3.UP * 1.2 - side, Vector3.UP * 2.0]):
			if not now or body_fits(f, from, to, h):
				return h
			first = h if is_nan(first) else first
	return first


static func air_clear(f: Fighter, to: Vector3, off := Vector3.ZERO) -> bool:
	return not is_nan(air_way(f, to, off))


# ---------------------------------------------------------------- leaping at you

const UPHILL := 1.0   ## landing this much higher (metres) than it stands: it looks for an arc over the edge


## It takes off at where its target will be in `time` seconds (Fighter.leap_at_you).
static func at_you(f: Fighter, time: float, height: float) -> void:
	var t := maxf(time / maxf(f.attack_pace(), 0.05), 0.05)
	var from := f.global_position
	var to := lands_at(f, t)
	f.came_from = from
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	if f.move != null and f.move.leap_short > 0.0 and flat.length() > f.move.leap_short:
		to -= flat.normalized() * f.move.leap_short
	var face := atan2(-flat.x, -flat.z) if flat.length() > 0.1 else f.rotation.y
	if f.def.turn_ease <= 0.0:
		f.rotation.y = face
	var h := leap_height(f, from, to, height) if to.y - from.y < UPHILL else over_the_edge(f, from, to, height)
	h = h if h >= 0.0 else 0.3
	if f.move != null and f.move.through_air():
		var round_it := air_way(f, to, Vector3.ZERO, true)
		h = round_it if not is_nan(round_it) else h
	f._leap = {"free": true, "from": from, "to": to, "t": 0.0, "time": t, "h": h, "face": face}


## Up to you on a ledge: the lowest arc from `height` up that brings its whole body over the edge
## (the usual one hits it unless you stand right at the front). None does: the usual one.
static func over_the_edge(f: Fighter, from: Vector3, to: Vector3, height: float) -> float:
	for k: float in [1.0, 1.75, 2.5, 3.5]:
		if body_fits(f, from, to, height * k):
			return height * k
	return leap_height(f, from, to, height)


## Its body flown along an arc: nothing of the level in the way (floors it lands on don't count).
static func body_fits(f: Fighter, from: Vector3, to: Vector3, h: float) -> bool:
	var xf := f.global_transform
	xf.origin = from
	for i in range(1, ARC_STEPS * 2 + 1):
		var k := float(i) / (ARC_STEPS * 2)
		var p := from.lerp(to, k) + Vector3.UP * h * 4.0 * k * (1.0 - k)
		var hit := KinematicCollision3D.new()
		if f.test_move(xf, p - xf.origin, hit) and not (hit.get_collider() is CharacterBody3D) and hit.get_normal().y <= 0.5:
			return false
		xf.origin = p
	return true


## Where it aims: its target's place in `t` seconds at the speed it has now, no further than the
## move's leap_far and max_rise, not through a wall, on the floor if its target is.
static func lands_at(f: Fighter, t: float) -> Vector3:
	var m := f.move
	var who := f.target
	var at := who.global_position
	var v := (who as CharacterBody3D).velocity if who is CharacterBody3D else Vector3.ZERO
	var ahead := t * (m.leap_lead if m != null else 1.0)
	var lead := Vector3(v.x, 0.0, v.z) * ahead
	if f.def.aims_ahead > 0.0:   # (round the curve you're on)
		var soon := Foresight.at(who, ahead)
		lead = lead.lerp(Vector3(soon.x - at.x, 0.0, soon.z - at.z), f.def.aims_ahead)
	var space := f.get_world_3d().direct_space_state
	var wall := level_hit(f, space, at + Vector3.UP * 0.9, at + Vector3.UP * 0.9 + lead)
	if not wall.is_empty():
		lead = lead.normalized() * maxf(at.distance_to(Vector3(wall["position"].x, at.y, wall["position"].z)) - 0.5, 0.0)
	var to := at + lead
	var floored := who is CharacterBody3D and (who as CharacterBody3D).is_on_floor()
	if not floored:
		to.y += lerpf(clampf(v.y * t * 0.5, -3.0, 3.0), Foresight.at(who, t).y - at.y, m.leap_lead_up if m != null else 0.0)
	var under := level_hit(f, space, Vector3(to.x, at.y + 1.0, to.z), Vector3(to.x, minf(to.y, at.y) - 4.0, to.z))
	if not under.is_empty():
		to.y = float(under["position"].y) if floored else maxf(to.y, float(under["position"].y))
	var off := to - f.global_position
	var flat := Vector3(off.x, 0.0, off.z).limit_length((m.leap_far if m != null else 16.0) + f.gains() * t)
	var up := minf(off.y, m.max_rise) if m != null and m.max_rise > 0.0 else off.y
	return f.global_position + flat + Vector3.UP * up


## One tick of a leap at you: along its arc, stopped by the level.
static func fly(f: Fighter, delta: float) -> void:
	var l := f._leap
	l["t"] = float(l["t"]) + delta
	if f.move != null and f.move.leap_follows > 0.0 and f.target != null and is_instance_valid(f.target):
		_steer(f, l, delta)
	var k := clampf(float(l["t"]) / float(l["time"]), 0.0, 1.0)
	var want := (l["from"] as Vector3).lerp(l["to"], k) + Vector3.UP * float(l["h"]) * 4.0 * k * (1.0 - k)
	f.velocity = Vector3.ZERO
	var hit := f.move_and_collide(want - f.global_position)
	if hit != null:
		if hit.get_collider() is CharacterBody3D:   # (another fighter: past it, not stuck on it)
			f.global_position = want
		elif hit.get_normal().y > 0.5:   # (the floor: along it)
			f.move_and_collide(hit.get_remainder().slide(hit.get_normal()))
		elif not _over_lip(f, l, hit, want):   # (a wall: it drops there)
			f._leap.clear()
			return
	if k >= 1.0:
		var way := _way(l)   # (before the leap is cleared: it's the same dictionary)
		f._leap.clear()
		f._shove = way * (f.move.leap_skid if f.move != null else 0.0)


const LIP := 2.0   ## an edge at most this much over its feet (metres) doesn't stop a leap that comes after you

## It came in just under the edge of a floor (you dropped a little as you crossed a gap): over it and on.
static func _over_lip(f: Fighter, l: Dictionary, hit: KinematicCollision3D, want: Vector3) -> bool:
	if f.move == null or f.move.leap_follows <= 0.0:
		return false
	var feet := f.global_position.y
	var on := hit.get_position() - Vector3(hit.get_normal().x, 0.0, hit.get_normal().z).normalized() * 0.2
	var top := level_hit(f, f.get_world_3d().direct_space_state, Vector3(on.x, feet + LIP, on.z), Vector3(on.x, feet - 0.1, on.z))
	if top.is_empty() or (top["normal"] as Vector3).y <= 0.5:
		return false
	var y := float(top["position"].y) + 0.05
	if f.test_move(f.global_transform, Vector3.UP * maxf(y - feet, 0.0)):
		return false
	f.global_position.y = maxf(y, feet)
	l["to"] = Vector3(l["to"].x, maxf(l["to"].y, y), l["to"].z)
	f.move_and_collide(Vector3(want.x - f.global_position.x, 0.0, want.z - f.global_position.z))
	return true


const FALLS_WITH_YOU := 25.0   ## once it has glinted it only still comes down as you fall, this fast (metres a second)


## It comes round to where you'll be now (MoveDef.leap_follows): the rest of its way bends, it never jumps. Once it glints it's
## set on its place, only its blade still turns to you: a dash then gets you away.
static func _steer(f: Fighter, l: Dictionary, delta: float) -> void:
	var you := f.target.global_position - f.global_position
	if Vector2(you.x, you.z).length() > 0.5:
		l["face"] = atan2(-you.x, -you.z)
	if f.has_glinted():   # (falling off an edge is no dodge)
		var feet := f.target.global_position.y
		if feet < (l["to"] as Vector3).y:
			l["to"] = Vector3(l["to"].x, move_toward(l["to"].y, feet, FALLS_WITH_YOU * delta), l["to"].z)
		return
	var from: Vector3 = l["from"]
	var to := lands_at(f, maxf(float(l["time"]) - float(l["t"]), 0.0))
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	if flat.length() > f.move.leap_short:
		to -= flat.normalized() * f.move.leap_short
	l["to"] = (l["to"] as Vector3).move_toward(to, f.move.leap_follows * f.attack_pace() * delta)


## It hit you in the air: off you, back the way it came.
static func bounce_off(f: Fighter) -> void:
	var way := _way(f._leap)
	f._leap.clear()
	f._shove = -way * (f.move.leap_bounce if f.move != null else 0.0)


static func _way(l: Dictionary) -> Vector3:
	var d: Vector3 = l["to"] - l["from"]
	d.y = 0.0
	return d.normalized() if d.length() > 0.01 else Vector3.ZERO


## The first thing of the level (not a body) a ray meets, or empty.
static func level_hit(f: Fighter, space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	var skip: Array[RID] = [f.get_rid()]
	for i in 6:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty() or not (hit["collider"] is CharacterBody3D):
			return hit
		skip.append(hit["rid"])
	return {}
