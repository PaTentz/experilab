class_name ClimbMover
extends Mover
## A fighter that walks on walls and ceilings (docs/boss_kit.md, 4). In a fight it picks a place on a wall or a ceiling
## near where it wants to be, one it sees you from, and walks there over whatever is in between: floors, corners, edges.
## Is the way over the surfaces too long, it lets go and throws itself across. Knocked down, it falls like anything else.
## Its middle is its place in the world; `normal` says which way its feet aren't.

@export var stand := 1.5         ## how far its middle keeps from the wall it's on, metres (at size 1: a bigger one stands further out)
@export var accel := 70.0        ## how fast it gets up to speed and stops, metres per second per second
@export var above_you := 7.0     ## it looks for walls this high over you, metres. More = harder to reach with the sword
@export var looks_for := 26.0    ## how far from where it wants to be a wall may be, metres
@export var throws_from := 16.0  ## further than this to go (metres), with nothing in between: it throws itself across. More = it walks more
@export var throw_speed := 30.0  ## how fast it flies then, metres per second

const LOOK := 0.5                ## it looks for a better place this often (seconds)
const BETTER := 4.0              ## ...and takes it if it's this much better (metres)
const WAITS := 3.0               ## it attacks from anywhere after this long on its way (seconds)
const STUCK := 0.5               ## got nowhere for this long (seconds): it throws itself
const WIDE: Array[Vector3] = [Vector3(1, 0, 0), Vector3(0.7, 0, 0.7), Vector3(0, 0, 1), Vector3(-0.7, 0, 0.7), Vector3(-1, 0, 0), Vector3(-0.7, 0, -0.7), Vector3(0, 0, -1), Vector3(0.7, 0, -0.7)]

var normal := Vector3.UP         ## out of the wall it's on
var on := false                  ## it has hold of something
var flying := false              ## it threw itself at another wall
var place := Vector3.INF         ## where it's going: its middle there (INF = nowhere)
var place_normal := Vector3.UP
var way := AirPath.Way.new()     ## its way through the air when it throws itself

var _stand := 1.5                # (stand, at its size)
var _look_in := 0.0
var _for := Vector3.INF          # (where it wanted to be when it chose its place)
var _stuck := 0.0
var _since := 0.0                # (seconds it has been on its way in a fight)
var _round := Vector3.INF        # (going round an edge: to here first)
var _round_t := 0.0
var _air_t := 0.0
var _left := Vector3.INF         # (where it could do nothing from)
var _left_t := 0.0


func drive(f: CharacterBody3D, goal: Vector3, speed: float, delta: float) -> void:
	var who := f as Fighter
	if _loose(f) or who == null:
		_let_go(f, delta)
		return
	_stand = stand * who.size
	_look_in -= delta
	_left_t -= delta
	_since += delta
	if who.situation == &"fight" or who.situation == &"move":
		if not flying and (_look_in <= 0.0 or place == Vector3.INF or goal.distance_to(_for) > 8.0):
			_look_in = LOOK
			_for = goal
			_choose(who, goal)
	else:   # (walking home, or its round: right there)
		place = goal
	_go(who, speed, delta)


func hold(f: CharacterBody3D, delta: float) -> void:
	if _loose(f) or not f is Fighter:
		_let_go(f, delta)
		return
	_stand = stand * (f as Fighter).size
	if not flying:
		place = Vector3.INF
	_since = 0.0
	_go(f as Fighter, 0.0, delta)


func fall(f: CharacterBody3D, delta: float) -> void:
	if _loose(f):
		super.fall(f, delta)


func airborne(f: CharacterBody3D) -> bool:
	return _loose(f) and not f.is_on_floor()


func distance(f: CharacterBody3D, to: Vector3) -> float:
	return f.global_position.distance_to(to)


## `a` turned a share `k` of the way to `b` (both 1 long; right opposite each other: `b` at once).
static func toward(a: Vector3, b: Vector3, k: float) -> Vector3:
	var m := a.lerp(b, k)
	return m.normalized() if m.length() > 0.1 else b


## Asleep far away it doesn't move, but it holds its wall all the same.
func grab(f: Fighter) -> void:
	if not on and not flying and not _loose(f):
		_cling(f, f.get_world_3d().direct_space_state, 4.0)


## Nothing to be done from here: it looks for a place further off, and stays away from here for a while.
func leave(f: CharacterBody3D) -> void:
	_left = f.global_position
	_left_t = 8.0
	place = Vector3.INF
	_look_in = 0.0


## It attacks from its place on a wall, not on the way there (unless it has been looking for one for long).
func settled(f: CharacterBody3D) -> bool:
	return on and not flying and (_since > WAITS or (place != Vector3.INF and f.global_position.distance_to(place) < 2.5 and normal.y < 0.6))


# Nothing holds it now: it's knocked down.
func _loose(f: CharacterBody3D) -> bool:
	return f is Fighter and (f as Fighter).is_down()


func _let_go(f: CharacterBody3D, delta: float) -> void:
	on = false
	flying = false
	place = Vector3.INF
	_round = Vector3.INF
	f.velocity.x = move_toward(f.velocity.x, 0.0, 6.0 * delta)
	f.velocity.z = move_toward(f.velocity.z, 0.0, 6.0 * delta)
	if f.is_on_floor():
		f.velocity.x = 0.0
		f.velocity.z = 0.0
	super.fall(f, delta)


func _go(f: Fighter, speed: float, delta: float) -> void:
	var space := f.get_world_3d().direct_space_state
	var p := f.global_position
	if flying:
		_fly(f, space, delta)
		return
	if not on:
		if not _cling(f, space, 3.5):
			_air_t += delta
			if _cling_far(f, space):
				flying = true
			else:   # (nothing anywhere near: it falls until there is)
				super.fall(f, delta)
			return
	_air_t = 0.0
	var to := place if place != Vector3.INF else p
	var d := to - p
	if speed > 0.0 and place != Vector3.INF and (d.length() > throws_from or (absf(d.dot(normal)) > 5.0 and d.slide(normal).length() < 4.0) or _stuck > STUCK):
		if _stuck > STUCK or AirPath.Way.clear(f, p, to - d.normalized() * minf(_stand, d.length() * 0.5)):
			_stuck = 0.0
			flying = true
			_air_t = 0.0
			_fly(f, space, delta)
			return
	if _round != Vector3.INF:   # (round an edge)
		_round_t -= delta
		var r := _round - p
		f.velocity = f.velocity.move_toward(r.normalized() * maxf(speed, 6.0), accel * 2.0 * delta)
		if r.length() < 0.5 or _round_t <= 0.0:
			_round = Vector3.INF
		return
	var flat := d.slide(normal)
	var go := flat.normalized() if speed > 0.0 and flat.length() > 0.6 else Vector3.ZERO
	if go != Vector3.ZERO:
		var front := FighterLeaps.level_hit(f, space, p, p + go * (_stand + 0.4))
		if not front.is_empty() and (front["normal"] as Vector3).dot(go) < -0.3:   # (a wall ahead: up it)
			normal = front["normal"]
			go = go.slide(normal)
			go = go.normalized() if go.length() > 0.3 else _along(to - p)
		_stuck = _stuck + delta if f.get_real_velocity().length() < speed * 0.25 else 0.0
	else:
		_stuck = 0.0
	var under := FighterLeaps.level_hit(f, space, p, p - normal * (_stand + 1.3))
	var want := go * speed * clampf(flat.length() / 1.5, 0.3, 1.0)
	if not under.is_empty():
		normal = toward(normal, under["normal"], 1.0 - exp(-14.0 * delta))
		want -= normal * ((p - (under["position"] as Vector3)).dot(normal) - _stand) * 9.0
	elif go != Vector3.ZERO:   # (past its edge: is there another side to it?)
		var low := p - normal * (_stand + 0.7) + go * 0.4
		var side := FighterLeaps.level_hit(f, space, low, low - go * 4.0)
		if side.is_empty():
			on = false
		else:
			_round = (side["position"] as Vector3) + (side["normal"] as Vector3) * _stand - normal * 0.6
			_round_t = 0.6
			normal = side["normal"]
	else:
		on = false
	f.velocity = f.velocity.move_toward(want, accel * delta)


# Any way along the wall it just came to: the one nearest to where it's going, or up.
func _along(d: Vector3) -> Vector3:
	var a := d.slide(normal)
	if a.length() < 0.3:
		a = Vector3.UP.slide(normal)
	return a.normalized() if a.length() > 0.05 else normal.cross(Vector3.RIGHT).normalized()


func _fly(f: Fighter, space: PhysicsDirectSpaceState3D, delta: float) -> void:
	_air_t += delta
	var p := f.global_position
	if place == Vector3.INF or _air_t > 4.0:
		flying = false
		on = false
		return
	var d := place - p
	if d.length() < 1.2 or (d.length() < 5.0 and _air_t > 0.4 and f.get_real_velocity().length() < 2.0):
		flying = false
		on = _cling(f, space, 4.0)
		return
	var at := way.next(f, place, delta)
	var v := (at - p).normalized() * minf(throw_speed * maxf(f.pace(), 0.1), maxf(d.length() * 7.0, 6.0))
	f.velocity = f.velocity.move_toward(v, accel * 2.5 * delta)


## Hold on to the nearest thing within `far` metres. False: there's nothing.
func _cling(f: Fighter, space: PhysicsDirectSpaceState3D, far: float) -> bool:
	var p := f.global_position
	var best := far
	on = false
	for v: Vector3 in WIDE + [Vector3.UP, Vector3.DOWN]:
		var hit := FighterLeaps.level_hit(f, space, p, p + v * far)
		if not hit.is_empty() and p.distance_to(hit["position"]) < best:
			best = p.distance_to(hit["position"])
			normal = hit["normal"]
			on = true
	return on


func _cling_far(f: Fighter, space: PhysicsDirectSpaceState3D) -> bool:
	var p := f.global_position
	var best := 60.0
	place = Vector3.INF
	for v: Vector3 in WIDE + [Vector3.UP, Vector3.DOWN]:
		var hit := FighterLeaps.level_hit(f, space, p, p + v * 60.0)
		if not hit.is_empty() and p.distance_to(hit["position"]) < best:
			best = p.distance_to(hit["position"])
			place = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * _stand
			place_normal = hit["normal"]
	_for = place
	_look_in = LOOK
	return place != Vector3.INF


# A place on a wall or a ceiling for it: near `goal`, high over you, seeing you, not far from where it is. None: the floor.
func _choose(f: Fighter, goal: Vector3) -> void:
	var space := f.get_world_3d().direct_space_state
	var you := f.target.global_position + Vector3.UP * 0.9 if f.target != null else goal
	if f.target != null:
		goal.y = f.target.global_position.y
	var low := goal + Vector3.UP
	var roof := FighterLeaps.level_hit(f, space, low, low + Vector3.UP * (above_you + looks_for))
	var up := above_you if roof.is_empty() else minf(above_you, maxf((roof["position"] as Vector3).y - low.y - _stand, 0.0))
	var from := low + Vector3.UP * up
	var found: Array = []
	if not roof.is_empty():
		_count(f, found, roof, goal)
	for v in WIDE:
		for tilt: float in [0.0, 0.9]:
			var hit := FighterLeaps.level_hit(f, space, from, from + (v + Vector3.UP * tilt).normalized() * looks_for)
			if not hit.is_empty() and (hit["normal"] as Vector3).y < 0.6:
				_count(f, found, hit, goal)
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var now := _worth(f, place, goal) if place != Vector3.INF else INF
	if place != Vector3.INF and FighterLeaps.hits_level(f, space, place, you):
		now += 20.0
	for k in mini(found.size(), 5):
		var at: Vector3 = found[k][1]
		if FighterLeaps.hits_level(f, space, at, you):
			continue
		if float(found[k][0]) < now - BETTER:
			place = at
			place_normal = found[k][2]
		return
	if now == INF:
		if found.is_empty():   # (no walls here: along the floor)
			place = goal + Vector3.UP * _stand
			place_normal = Vector3.UP
		else:
			place = found[0][1]
			place_normal = found[0][2]


func _count(f: Fighter, found: Array, hit: Dictionary, goal: Vector3) -> void:
	var at := (hit["position"] as Vector3) + (hit["normal"] as Vector3) * _stand
	found.append([_worth(f, at, goal), at, hit["normal"]])


func _worth(f: Fighter, at: Vector3, goal: Vector3) -> float:
	var w := at.distance_to(goal) + at.distance_to(f.global_position) * 0.5
	for o in Fighters.near(at, 6.0):   # (not where another one sits)
		if o != f:
			w += 8.0
	if _left_t > 0.0:
		w += maxf(14.0 - at.distance_to(_left), 0.0) * 2.0
	if f.target != null:   # (not in your face)
		w += maxf(f.def.keep_distance * 0.6 - at.distance_to(f.target.global_position), 0.0) * 2.0
	return w
