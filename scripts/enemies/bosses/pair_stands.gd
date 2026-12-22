class_name PairStands
extends RefCounted
## Where the two of a Pair stand between their blows: the near one in front of you, the other round behind you, or in line behind the near one
## for a moment after you got past it. The Pair asks it for each of them (Pair.leads).

const TURNS_ROUND := 2.4     ## further round you than this (radians) it keeps to one way round, not one and then the other
const TRIES: Array[float] = [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]   ## right across from the near one, else this much to a side (radians)

var _pair: Pair
var _round := {}             # fighter -> which way round you it runs (-1, 1)
var _behind := {}            # fighter -> [the bearing from you it goes to, when that was worked out]


func _init(pair: Pair) -> void:
	_pair = pair


## One tick of this one, between its attacks: to its place, or it stands there.
func leads(f: Fighter, delta: float) -> void:
	var def := _pair.def
	var o := _pair.other(f)
	var you := _pair.you_for(f)
	if Foresight.speed(f.target) > 5.0 and _pair.clock - _pair.dashed_at > 0.12:   # (not where a dash would take you: it's over in a moment, and it would run along with you)
		you = Foresight.at(f.target, def.cuts_off)
	you.y = f.global_position.y
	var off := Pair.flat(f.global_position - you)
	var far := off.length()
	var way := off / far if far > 0.1 else f.global_basis.z
	if f == _pair._anchor or not Pair.fit(o):
		_stand_near(f, you, way, far, delta)
	elif float(_pair._late[f]) > 0.0:   # (you got past the other one: it's in line, for this long)
		if far > def.line_far * 0.6:
			f._walk(you + way * def.line_far * 0.5, f.top_speed(f.def.walk_speed), delta)
		else:
			f._hold(delta)
	else:
		_go_behind(f, you, off, delta)


# In front of you: `way` is where it is from you, `far` how far.
func _stand_near(f: Fighter, you: Vector3, way: Vector3, far: float, delta: float) -> void:
	var near_at := _pair.def.near_at
	var o := _pair.other(f)
	var lines := Pair.fit(o) and float(_pair._late[o]) > 0.0
	if lines:   # (you got past it: it steps in front of the other one, wherever you stopped)
		var on := Pair.flat(o.global_position - you)
		way = on.normalized() if on.length() > near_at else way
	var goal := you + way * near_at
	if absf(far - near_at) > 0.5 or lines and Pair.flat(goal - f.global_position).length() > 0.8:
		f._walk(goal, f.top_speed(f.def.walk_speed) * (1.0 if far > near_at or lines else 0.55), delta)
	else:
		f._hold(delta)


# Round you, to behind you: `off` is where it is from you.
func _go_behind(f: Fighter, you: Vector3, off: Vector3, delta: float) -> void:
	var def := _pair.def
	var far := off.length()
	var at := atan2(off.x, off.z)
	var left := angle_difference(at, _bearing_behind(f, you))
	if absf(left) > TURNS_ROUND:
		if not _round.has(f):
			_round[f] = signf(left) if left != 0.0 else 1.0
		left = absf(left) * float(_round[f])
	else:
		_round.erase(f)
	if absf(left) < 0.2 and absf(far - def.behind_at) < 0.8:
		f._hold(delta)
		return
	var r := lerpf(def.behind_at, clampf(far, 4.0, def.behind_at + 1.5), clampf(absf(left) / 1.2, 0.0, 1.0))
	var next := at + clampf(left, -0.85, 0.85)
	var base := (def.first_goes_round if f == _pair.both[0] else def.second_goes_round) if absf(left) > 0.4 else f.def.walk_speed
	f._walk(you + Vector3(sin(next), 0.0, cos(next)) * r, f.top_speed(base), delta)


# The bearing from you the far one goes to: right across from the near one, or as near to that as there's room (you with your back to a wall).
func _bearing_behind(f: Fighter, you: Vector3) -> float:
	var known: Array = _behind.get(f, [0.0, -1.0])
	if _pair.clock - float(known[1]) < 0.1:
		return known[0]
	var a := Pair.flat(_pair._anchor.global_position - you)
	var across := atan2(-a.x, -a.z)
	var best := across
	for k in TRIES:
		if _room(you, across + k, _pair.def.behind_at * 0.75):
			best = across + k
			break
	_behind[f] = [best, _pair.clock]
	return best


# Nothing solid that way from you, this far?
func _room(you: Vector3, bearing: float, far: float) -> bool:
	var from := you + Vector3.UP * 1.2
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(sin(bearing), 0.0, cos(bearing)) * far, Layers.SOLID)
	var skip: Array[RID] = [_pair.both[0].get_rid(), _pair.both[1].get_rid()]
	for p in Players.all():
		skip.append(p.get_rid())
	q.exclude = skip
	return _pair.both[0].get_world_3d().direct_space_state.intersect_ray(q).is_empty()
