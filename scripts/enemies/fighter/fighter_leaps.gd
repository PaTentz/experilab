class_name FighterLeaps
extends RefCounted
## A fighter's leaps (Fighter.flight is the one it's in the air on): to a spot of its arena, at you, or to the floor you're on
## (FighterFloors starts that one). Which spots are free for it, how high an arc fits under the roof, and how it flies.

const ARC_STEPS := 8   ## points along an arc checked against walls and ceilings
const UPHILL := 1.0    ## landing this much higher (metres) than it stands: it looks for an arc over the edge
const TURNS := 1500.0  ## degrees a second it comes round to the way it leaps


## One leap: an arc from where it took off to where it lands.
class Leap:
	extends RefCounted
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var time := 1.0      ## how long it takes (seconds)...
	var t := 0.0         ## ...and how long it has been in the air
	var height := 0.0    ## the top of it, metres over the straight line
	var face := INF      ## it comes round to this as it flies (radians; INF: it stays as it is)
	var at_you := false  ## aimed at you: a wall stops it, and it bounces off you. (Else to a place it knows it can get to.)
	var to_floor := false   ## to the floor you're on (FighterFloors): no attack

	func _init(from_: Vector3, to_: Vector3, time_: float, height_: float) -> void:
		from = from_
		to = to_
		time = time_
		height = height_

	## Which way it goes, flat.
	func way() -> Vector3:
		var d := to - from
		d.y = 0.0
		return d.normalized() if d.length() > 0.01 else Vector3.ZERO


## Where an arc `h` metres high is at `k` (0..1) of its way.
static func on_arc(from: Vector3, to: Vector3, h: float, k: float) -> Vector3:
	return from.lerp(to, k) + Vector3.UP * h * 4.0 * k * (1.0 - k)


# ---------------------------------------------------------------- where it can go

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
	for h: float in [want, want * 0.6, want * 0.3, minf(want, 0.3)]:
		if arc_clear(f, space, from, to, h, [low, top]):
			return h
	return -1.0


## Nothing of the level along that arc, for any of these points of its body (`offsets` from its feet).
static func arc_clear(f: Fighter, space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, h: float, offsets: Array) -> bool:
	for off: Vector3 in offsets:
		var prev := from + off
		for i in range(1, ARC_STEPS + 1):
			var k := float(i) / ARC_STEPS
			var p := on_arc(from, to, h, k) + off
			if LevelRay.blocked(f, space, prev, p):
				return false
			prev = p
	return true


# ---------------------------------------------------------------- leaping

## It leaps to its move's spot (Fighter.leap): nobody else goes there meanwhile.
static func to_spot(f: Fighter, time: float, height: float) -> void:
	f.leave_spot()
	f.stands_on = f.spot
	f.spot.taken_by = f
	var to := f.spot.global_position
	var h := leap_height(f, f.global_position, to, height)   # (lower under a ceiling)
	f.flight = Leap.new(f.global_position, to, _seconds(f, time), maxf(h, 0.0))


## It leaps at where its target will be in `time` seconds (Fighter.leap_at_you).
static func at_you(f: Fighter, time: float, height: float) -> void:
	var t := _seconds(f, time)
	var from := f.global_position
	var to := lands_at(f, t)
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var face := atan2(-flat.x, -flat.z) if flat.length() > 0.1 else f.rotation.y
	if f.def.turn_ease <= 0.0:
		f.rotation.y = face
	var h := leap_height(f, from, to, height) if to.y - from.y < UPHILL else over_the_edge(f, from, to, height)
	f.flight = Leap.new(from, to, t, h if h >= 0.0 else 0.3)
	f.flight.at_you = true
	f.flight.face = face


# A leap of `time` seconds in its animation, as fast as it goes now.
static func _seconds(f: Fighter, time: float) -> float:
	return maxf(time / maxf(f.attack_pace(), 0.05), 0.05)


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
		var p := on_arc(from, to, h, k)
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
	var wall := LevelRay.hit(f, space, at + Vector3.UP * 0.9, at + Vector3.UP * 0.9 + lead)
	if not wall.is_empty():
		lead = lead.normalized() * maxf(at.distance_to(Vector3(wall["position"].x, at.y, wall["position"].z)) - 0.5, 0.0)
	var to := at + lead
	var floored := who is CharacterBody3D and (who as CharacterBody3D).is_on_floor()
	if not floored:
		to.y += lerpf(clampf(v.y * t * 0.5, -3.0, 3.0), Foresight.at(who, t).y - at.y, m.leap_lead_up if m != null else 0.0)
	var under := LevelRay.hit(f, space, Vector3(to.x, at.y + 1.0, to.z), Vector3(to.x, minf(to.y, at.y) - 4.0, to.z))
	if not under.is_empty():
		to.y = float(under["position"].y) if floored else maxf(to.y, float(under["position"].y))
	var off := to - f.global_position
	var flat := Vector3(off.x, 0.0, off.z).limit_length((m.leap_far if m != null else 16.0) + f.gains() * t)
	var up := minf(off.y, m.max_rise) if m != null and m.max_rise > 0.0 else off.y
	return f.global_position + flat + Vector3.UP * up


# ---------------------------------------------------------------- in the air

## One tick of the leap it's on.
static func fly(f: Fighter, delta: float) -> void:
	var l := f.flight
	if l.face != INF and not f.aim.has_turned():   # (it comes round to where it flies, not in one tick)
		f.aim.turn_round(l.face, TURNS, delta)
	l.t += delta
	var k := clampf(l.t / l.time, 0.0, 1.0)
	var want := on_arc(l.from, l.to, l.height, k)
	f.velocity = Vector3.ZERO
	if not l.at_you:
		f.global_position = want
	elif not _flies_on(f, want):
		f.flight = null
		return
	if k >= 1.0:
		f.flight = null
		if l.at_you:   # (it missed: it slides on)
			f.push.slide(l.way() * (f.move.leap_skid if f.move != null else 0.0))


# On to `want`, stopped by the level. False: a wall, it drops there.
static func _flies_on(f: Fighter, want: Vector3) -> bool:
	var hit := f.move_and_collide(want - f.global_position)
	if hit == null:
		return true
	if hit.get_collider() is CharacterBody3D:   # (another fighter: past it, not stuck on it)
		f.global_position = want
	elif hit.get_normal().y > 0.5:   # (the floor: along it)
		f.move_and_collide(hit.get_remainder().slide(hit.get_normal()))
	else:
		return false
	return true


## It hit you in the air: off you, back the way it came.
static func bounce_off(f: Fighter) -> void:
	f.push.slide(-f.flight.way() * (f.move.leap_bounce if f.move != null else 0.0))
	f.flight = null
