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


## Works out how the blade is turned at each key, starting from how it is held now (`b`): carried from one key to the next.
func hold_from(b: Basis) -> void:
	for k in keys:
		b = BladePose.edge_on(k.dir, k.edge) if k.edge != Vector3.ZERO else BladePose.pointed(b, k.dir)
		k.held = b


## The blade `t` seconds into it.
func pose(t: float) -> Transform3D:
	for i in range(1, keys.size()):
		var b := keys[i]
		if t <= b.at or i == keys.size() - 1:
			var a := keys[i - 1]
			var u := smoothstep(0.0, 1.0, clampf((t - a.at) / maxf(b.at - a.at, 0.001), 0.0, 1.0))
			return Transform3D(a.held.slerp(b.held, u), a.hand.lerp(b.hand, u))
	return Transform3D(keys[0].held, keys[0].hand)
