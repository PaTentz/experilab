class_name PairWayOut
extends RefCounted
## How the two of a Pair go once their phase is won: each of them past the altar to where the way out begins, her hand back at his arm, then
## side by side down it. The Pair makes one as they go and asks it every tick (goes).

const FORMS := 0.62       ## he walks this far to the right of the way out, she this far to its left (metres)
const HURRIES := 17.0     ## how fast they get to it, metres a second...
const WITHIN := 2.4       ## ...or as fast as it takes to be there in this many seconds
const WALKS := 2.8        ## how fast they walk down it
const JOINS := 0.7        ## seconds before they go, her hand back at his arm

var leg := 0              ## 0 = each on its way to where it begins, 1 = down it, together

var _pair: Pair
var _path: Array[Vector3] = []
var _beside := Vector3.INF     # (where the first of them passes the altar; the second on the other side)
var _past := [false, false]    # (each of them past it)
var _t := 0.0                  # (seconds in this leg)


func _init(pair: Pair) -> void:
	_pair = pair
	var w := pair.get_node_or_null(pair.way_out)
	if w == null:
		return
	for m in w.get_children():
		if not m is Node3D:
			continue
		if m.name == &"Beside":
			_beside = (m as Node3D).global_position
		else:
			_path.append((m as Node3D).global_position)


## Is there a way out here? (Else they're gone at once.)
func is_there() -> bool:
	return _path.size() >= 2


## One tick of it. True: they're at its end.
func goes(delta: float) -> bool:
	_t += delta
	var way := Pair.flat(_path[1] - _path[0]).normalized()
	if leg == 0:
		if _get_there(way, delta):
			_join()
		return false
	if _t < JOINS:
		for f in _pair.both:
			_face(f, way, delta * 7.0)
		return false
	var walked := (_t - JOINS) * WALKS
	var at := _along(walked)
	var dir := Pair.flat(at[1])
	for i in 2:
		var f := _pair.both[i]
		_face(f, dir, delta * 5.0)
		f.global_position = f.global_position.lerp(_place_of(i, at[0], dir.normalized()), 1.0 - exp(-12.0 * delta))
	return walked >= _long()


# Each to its place at the start of the way, past the altar on its own side. True: both are there.
func _get_there(way: Vector3, delta: float) -> bool:
	var there := true
	for i in 2:
		var f := _pair.both[i]
		var to := _place_of(i, _path[0], way)
		if (to - f.global_position).length() <= 0.05:
			_face(f, way, delta * 7.0)
			continue
		there = false
		var via := _via(i, to, way)
		var long := Pair.flat(via - f.global_position).length() + (Pair.flat(to - via).length() if via != to else 0.0)
		var fast := maxf(HURRIES, long / maxf(WITHIN - _t, 0.3))
		f.global_position = f.global_position.move_toward(via, fast * delta)
		var on := Pair.flat(via - f.global_position)
		_face(f, on if on.length() > 0.2 else way, delta * 9.0)
	return there


# Where it goes first: beside the altar, until it's past it; then to its place.
func _via(i: int, to: Vector3, way: Vector3) -> Vector3:
	if _past[i] or _beside == Vector3.INF:
		return to
	var at := _pair.both[i].global_position
	var side := way.cross(Vector3.UP).normalized()
	var off := (_beside - _path[0]).dot(side)
	var via := _beside if i == 0 else _beside - side * 2.0 * off
	if (at - via).dot(way) > -0.1 and absf((at - _path[0]).dot(side)) > absf(off) - 0.8:   # (it's there, or stood behind it already)
		_past[i] = true
		return to
	return via


# They're together: down the way from here.
func _join() -> void:
	leg = 1
	_t = 0.0
	_pair.hold_hands(true)
	if _pair.arena != null and _pair.way_out_event != "":
		_pair.arena.fire(_pair.way_out_event)
	for f in _pair.both:   # (they don't look at you any more)
		var r := Pair.rig_of(f)
		if r != null:
			r.look_turn = 0.0


# Where one of them walks: beside the way at `p`, going `way`.
static func _place_of(i: int, p: Vector3, way: Vector3) -> Vector3:
	return p + way.cross(Vector3.UP).normalized() * FORMS * (1.0 if i == 0 else -1.0)


func _long() -> float:
	var l := 0.0
	for i in _path.size() - 1:
		l += _path[i].distance_to(_path[i + 1])
	return l


# Where the way is after `d` metres, and which way it goes there.
func _along(d: float) -> Array[Vector3]:
	for i in _path.size() - 1:
		var l := _path[i].distance_to(_path[i + 1])
		if d <= l or i == _path.size() - 2:
			return [_path[i].lerp(_path[i + 1], clampf(d / maxf(l, 0.01), 0.0, 1.0)), (_path[i + 1] - _path[i]).normalized()]
		d -= l
	return [_path[-1], Vector3.FORWARD]


static func _face(f: Fighter, way: Vector3, k: float) -> void:
	if Pair.flat(way).length() > 0.01:
		f.rotation.y = lerp_angle(f.rotation.y, atan2(-way.x, -way.z), clampf(k, 0.0, 1.0))
