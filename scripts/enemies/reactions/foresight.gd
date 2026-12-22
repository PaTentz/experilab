class_name Foresight
extends RefCounted
## Where somebody will be in a moment (docs/boss_kit.md, "Your speed"): the enemies' one answer to it. It keeps
## the last seconds of the way each one went, worked out once a tick however many ask:
##   soon     along the curve they're on, climbing and falling as they do now
##   later    if they keep running the same lap, where they were that far into it last time
## Enemies use it to get in front of you (FighterDef.gets_ahead), to start an attack in time
## (aims_ahead) and to lead their leaps and shots.

const STEP := 0.1        ## a point of the way every this many seconds
const KEEP := 160        ## ...and this many of them (16 s)
const LAP_FROM := 2.0    ## a lap takes at least this long (seconds)
const LAP_NEAR := 7.0    ## back within this many metres of where they were, going the same way: a lap
const LAP_LOOK := 0.25   ## it looks for one this often (seconds)
const SOON := 1.0        ## up to this far ahead (seconds) the curve counts, not the lap
const JUMPED := 4.0      ## moved this much further in a tick than their speed says (metres): put somewhere else, the way starts again
const UNSEEN := 6        ## nobody looked for more ticks than this: no telling whether they turned
const SAME_WAY := 0.95   ## going within this much of the way they went last time (1 = exactly): the lap counts for the next second too
const MOST_TURN := 1.6   ## a curve is followed this far round at most (radians)

class Track:
	extends RefCounted
	var trail: Array[Vector3] = []   ## newest last
	var tick := -1
	var at := Vector3.ZERO
	var v := Vector3.ZERO
	var speed := 0.0        ## along the ground, evened out (a dash doesn't count at once)
	var turn := 0.0         ## radians a second, evened out
	var fall := 0.0         ## how their climbing changes, m/s per second (gravity, or nothing on a wall or a rope)
	var lap := 0.0          ## seconds one lap takes; 0 = they don't run laps
	var step_in := 0.0
	var look_in := 0.0
	var way := PackedVector3Array()   ## (Foresight.way)
	var way_tick := -1000


static var _tracks := {}   # instance id -> Track


## What's known of `who` now (worked out the first time somebody asks in a tick).
static func of(who: Node3D) -> Track:
	var id := who.get_instance_id()
	var t := _tracks.get(id) as Track
	var now := Engine.get_physics_frames()
	if t == null:
		for k: int in _tracks.keys():   # (the ones that are gone)
			if not is_instance_id_valid(k):
				_tracks.erase(k)
		t = Track.new()
		_tracks[id] = t
	if t.tick != now:
		_watch(t, who, now)
	return t


static func _watch(t: Track, who: Node3D, now: int) -> void:
	var dt := 1.0 / Engine.physics_ticks_per_second
	var missed := now - t.tick
	var at := who.global_position
	var v := (who as CharacterBody3D).velocity if who is CharacterBody3D else Vector3.ZERO
	var a := Vector2(t.v.x, t.v.z)
	var b := Vector2(v.x, v.z)
	if t.tick < 0 or missed > 30 or at.distance_to(t.at) > v.length() * dt * missed + JUMPED:
		t.trail.clear()
		t.lap = 0.0
		t.turn = 0.0
		t.fall = 0.0
		t.speed = Vector2(v.x, v.z).length()
	else:
		if missed > UNSEEN:
			a = b
			t.turn = 0.0
		dt *= missed
		t.speed = lerpf(t.speed, b.length(), 1.0 - exp(-dt / 0.25))
		t.turn = lerpf(t.turn, clampf(a.angle_to(b) / dt, -8.0, 8.0) if a.length() > 3.0 and b.length() > 3.0 else 0.0, 1.0 - exp(-dt / 0.3))
		t.fall = lerpf(t.fall, clampf((v.y - t.v.y) / dt, -80.0, 0.0), 1.0 - exp(-dt / 0.05))
	t.tick = now
	t.at = at
	t.v = v
	t.step_in -= dt
	if t.step_in <= 0.0:
		t.step_in = maxf(t.step_in + STEP, 0.0)
		t.trail.append(at)
		if t.trail.size() > KEEP:
			t.trail.pop_front()
	t.look_in -= dt
	if t.look_in <= 0.0:
		t.look_in = LAP_LOOK
		t.lap = _lap(t)


# How long ago they were last here, going the same way (0 = not in the seconds it remembers).
static func _lap(t: Track) -> float:
	var n := t.trail.size()
	var way := Vector3(t.v.x, 0.0, t.v.z)
	if way.length() < 3.0:
		return 0.0
	way = way.normalized()
	var best := 0.0
	var best_d := LAP_NEAR
	for back in range(int(LAP_FROM / STEP), n - 2):
		var p := t.trail[n - 1 - back]
		var d := p.distance_to(t.at)
		if d < best_d:
			var went := t.trail[n - back] - p
			went.y = 0.0
			if went.normalized().dot(way) > 0.6:
				best_d = d
				best = back * STEP
		elif best > 0.0 and d > LAP_NEAR * 1.5:   # (the lap before that one doesn't matter)
			break
	return best


# Are they going the way they went here last time (not just near it)?
static func _as_last_time(t: Track) -> bool:
	var i := t.trail.size() - 1 - int(t.lap / STEP)
	if i < 0 or i + 1 >= t.trail.size():
		return false
	var went := t.trail[i + 1] - t.trail[i]
	var now := Vector3(t.v.x, 0.0, t.v.z)
	went.y = 0.0
	return went.normalized().dot(now.normalized()) > SAME_WAY


## How fast `who` goes along the ground, evened out (m/s).
static func speed(who: Node3D) -> float:
	return of(who).speed


## Where `who` will be in `time` seconds. Nothing of the level in between counts: see way() for that.
static func at(who: Node3D, time: float) -> Vector3:
	var t := of(who)
	if t.lap > time and (time > SOON or _as_last_time(t)):
		var i := t.trail.size() - 1 - int((t.lap - time) / STEP)
		if i >= 0:
			var there := t.trail[mini(i, t.trail.size() - 1)]
			if time <= SOON:   # (as far on from here as it was then)
				there += (t.at - t.trail[maxi(t.trail.size() - 1 - int(t.lap / STEP), 0)]) * (1.0 - time / SOON)
			return there
	var to := t.at
	var flat := Vector3(t.v.x, 0.0, t.v.z)
	var bend := clampf(t.turn * time, -MOST_TURN, MOST_TURN)   # (Vector2's angles turn the other way round than Vector3's about UP)
	if absf(bend) > 0.05:
		var l := flat.length() * time
		to += flat.normalized().rotated(Vector3.UP, -bend * 0.5) * l * sin(bend * 0.5) / (bend * 0.5)
	else:
		to += flat * time
	if not (who is CharacterBody3D and (who as CharacterBody3D).is_on_floor()):
		to.y += t.v.y * time + 0.5 * t.fall * time * time
	return to


## `p` (where `who` is thought to be in a moment), or on the floor there if that's under it: falling, they stop where they land.
static func over_floor(who: Node3D, p: Vector3) -> Vector3:
	var from := who.global_position.y
	if p.y >= from or not who.is_inside_tree():
		return p
	var space := who.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, from + 0.9, p.z), p, Layers.SOLID)
	var skip: Array[RID] = []
	for i in 6:
		q.exclude = skip
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return p
		if not hit["collider"] is CharacterBody3D:   # (somebody standing there is no floor)
			return Vector3(p.x, minf(float(hit["position"].y), from), p.z)
		skip.append(hit["rid"])
	return p


const LAND_LOOK := 3.0   ## it looks this many seconds ahead for where they land

## Seconds until `who`, in the air, is back on a floor, going on as now. 0 = it's on one already; below 0 = not in the next seconds.
static func lands_in(who: Node3D) -> float:
	var body := who as CharacterBody3D
	if body == null or body.is_on_floor():
		return 0.0
	var from := body.global_position
	var v := body.velocity
	var g: float = who.get("gravity") if "gravity" in who else 20.0
	var down: float = who.get("fall_gravity") if "fall_gravity" in who else 1.0
	var space := body.get_world_3d().direct_space_state
	var dt := 0.05
	var p := from
	for i in int(LAND_LOOK / dt):
		v.y -= g * (down if v.y < 0.0 else 1.0) * dt
		var next := p + v * dt
		if v.y < 0.0:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.3, next, Layers.SOLID, [body.get_rid()]))
			if not hit.is_empty():
				if (hit["normal"] as Vector3).y > 0.6:
					return (i + clampf(inverse_lerp(p.y, next.y, hit["position"].y), 0.0, 1.0)) * dt
				v.x = 0.0   # (a wall: straight down along it)
				v.z = 0.0
				next = p + v * dt
		p = next
	return -1.0


const WAY_STEP := 0.25    ## their way ahead is worked out in steps this long (seconds)...
const WAY_POINTS := 33    ## ...this many of them (8 s)...
const WAY_AGAIN := 0.1    ## ...again this often, once for everybody who asks

## Their way ahead, a point every WAY_STEP seconds from now on. It ends in front of what's in their way (a wall, a floor).
static func way(f: Fighter, who: Node3D) -> PackedVector3Array:
	var t := of(who)
	if not t.way.is_empty() and t.tick - t.way_tick < WAY_AGAIN * Engine.physics_ticks_per_second:
		return t.way
	t.way_tick = t.tick
	t.way = PackedVector3Array()
	var up := Vector3.UP * 0.9
	var space := f.get_world_3d().direct_space_state
	var last := who.global_position
	var ended := false
	for i in WAY_POINTS:
		var p := last
		if not ended:
			p = at(who, i * WAY_STEP)
			if t.lap <= i * WAY_STEP or i * WAY_STEP <= SOON:   # (where they've been before there's a way)
				var hit := FighterLeaps.level_hit(f, space, last + up, p + up)
				if not hit.is_empty():
					p = last + (p - last).normalized() * maxf((hit["position"] as Vector3).distance_to(last + up) - 0.8, 0.0)
					ended = true
		t.way.append(p)
		last = p
	return t.way


## The nearest place on their way where `f`, going `pace` m/s, is before them: looking up to `most` seconds
## ahead, from `first` on; it only sets off in `wait` seconds. Vector3.INF: there's none, they're gone before it gets
## anywhere.
static func meet(f: Fighter, who: Node3D, pace: float, first: float, most: float, wait := 0.0) -> Vector3:
	var from := f.global_position
	var ahead := way(f, who)
	var round_about := 1.15 if wait == 0.0 else 1.0   # (its way there is rarely straight; a charge's is)
	var time := first
	while time <= most:
		var k := (time + wait) / WAY_STEP
		var i := mini(int(k), WAY_POINTS - 2)
		var p := ahead[i].lerp(ahead[i + 1], minf(k - i, 1.0))
		if Vector2(p.x - from.x, p.z - from.z).length() * round_about <= pace * time:
			return p
		time += 0.1
	return Vector3.INF
