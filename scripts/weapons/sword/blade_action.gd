class_name BladeAction
extends RefCounted
## A one-off move of the blade, played over whatever it was doing: the flick of a perfect guard, a knock on the guard, the
## raise and the landing of a dive, a bounce off a wall. Keys in time, eased between; SwordView plays it (SwordView.play).
##   BladeAction.new(kick).key(0.0, hand, dir).key(0.08, other_hand, other_dir)
## The blade doesn't roll in the fist on the way (only a cut turns its edge to where it goes): a key that has to end
## edge-on somewhere says so.

var kick := Vector3.ZERO    ## how the view jolts at its start, fading over it (degrees: pitch, yaw, roll)
var trails := false         ## the blade leaves its arc
var recovers := false       ## the blade arcs back to rest after it, as after a slash (else it goes back by smoothing)
var parries := false        ## it's the flick of a perfect guard
var keys: Array[Keyframe] = []   ## in time, the first at 0


class Keyframe:
	var at := 0.0             ## seconds in
	var hand := Vector3.ZERO
	var dir := Vector3.UP
	var edge := Vector3.ZERO  ## the way the edge faces (zero: however it comes)
	var held := Basis()       ## how the blade is turned there (hold_from works it out)


func _init(kick_ := Vector3.ZERO, trails_ := false, recovers_ := false) -> void:
	kick = kick_
	trails = trails_
	recovers = recovers_


## (chained) A key more: the first one at 0 seconds.
func key(at: float, hand: Vector3, dir: Vector3, edge := Vector3.ZERO) -> BladeAction:
	var k := Keyframe.new()
	k.at = at
	k.hand = hand
	k.dir = dir
	k.edge = edge
	keys.append(k)
	return self


## (chained) The same from a pose.
func key_pose(at: float, p: BladePose) -> BladeAction:
	return key(at, p.hand, p.dir, p.edge)


## How long it takes (seconds).
func length() -> float:
	return keys[-1].at


## All of it as a list, to tell friends online (heard() reads it back).
func told() -> Array:
	var times := PackedFloat32Array()
	var ways := PackedVector3Array()   # (hand, dir, edge of each key)
	for k in keys:
		times.append(k.at)
		ways.append_array([k.hand, k.dir, k.edge])
	return [kick, parries, times, ways]


## What a friend's game told (null: it doesn't read right). Held from its first key.
static func heard(said: Array) -> BladeAction:
	if said.size() < 4 or not (said[0] is Vector3 and said[1] is bool and said[2] is PackedFloat32Array and said[3] is PackedVector3Array):
		return null
	var times: PackedFloat32Array = said[2]
	var ways: PackedVector3Array = said[3]
	if times.size() < 2 or times.size() > MOST_KEYS or ways.size() != times.size() * 3 or not (said[0] as Vector3).is_finite():
		return null
	var a := BladeAction.new((said[0] as Vector3).limit_length(30.0))
	a.parries = said[1]
	var was := 0.0
	for i in times.size():
		var hand := ways[i * 3]
		var dir := ways[i * 3 + 1]
		var edge := ways[i * 3 + 2]
		if not hand.is_finite() or not (dir.length() > 0.01 and dir.length() < 10.0) or not edge.length() < 10.0 or not (times[i] >= was and times[i] <= LONGEST):
			return null
		was = times[i]
		a.key(was, hand.limit_length(3.0), dir, edge)
	a.hold_from(BladePose.edge_on(a.keys[0].dir, SwordPath.EDGE_AHEAD))
	return a

const MOST_KEYS := 8
const LONGEST := 5.0   ## seconds


## Works out how the blade is turned at each key, starting from how it is held now (`b`): carried from one key to the next.
func hold_from(b: Basis) -> void:
	for k in keys:
		b = BladePose.edge_on(k.dir, k.edge) if k.edge != Vector3.ZERO else BladePose.pointed(b, k.dir)
		k.held = b


## The same as a pose.
func held_at(t: float) -> BladePose:
	var at := pose(t)
	return BladePose.new(at.origin, at.basis.y, at.basis.x)


## The blade `t` seconds into it.
func pose(t: float) -> Transform3D:
	for i in range(1, keys.size()):
		var b := keys[i]
		if t <= b.at or i == keys.size() - 1:
			var a := keys[i - 1]
			var u := smoothstep(0.0, 1.0, clampf((t - a.at) / maxf(b.at - a.at, 0.001), 0.0, 1.0))
			return Transform3D(a.held.slerp(b.held, u), a.hand.lerp(b.hand, u))
	return Transform3D(keys[0].held, keys[0].hand)
