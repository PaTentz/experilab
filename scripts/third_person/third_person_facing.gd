class_name ThirdPersonFacing
extends RefCounted
## Which way he faces, seen from outside: you in third person (ThirdPersonBody), a friend online (RemotePlayer). His feet are free from where he looks: he
## runs the way he goes, and turns to what he looks at when he attacks, guards, throws the hook or holds a gun. His head goes on looking (ThirdPersonFigure).

const TURN_SPEED := 14.0       ## 1/s: how quickly he turns the way he runs...
const AIM_TURN_SPEED := 32.0   ## ...and to what he looks at when he attacks or guards
const STAYS_TURNED := 0.7      ## seconds he stays turned to it after an attack

var yaw := 0.0            ## the way he faces (radians)
var aims_for := 0.0       ## seconds he stays turned to what he looks at
var climbs_to := 0.0      ## the way the ledge he climbs is

var _was := 0.0
var _slow_turn := 0.0
var _start := true


## (He was put somewhere) He stands as he looks, at once.
func fresh() -> void:
	_start = true


## He attacks: he turns to what he looks at, and stays turned for a while.
func attacks(seconds: float) -> void:
	aims_for = maxf(aims_for, seconds)


## He's turned that way at once, but for `most` radians.
func comes_within(most: float, look: float) -> void:
	var off := angle_difference(look, yaw)
	var goes := clampf(off, -most, most) - off
	yaw += goes
	_was += goes


## `look`, `pitch`: the way he looks. `aims`: he holds something out at what he looks at (a gun). It tells `s` how he turns and where his head goes.
func go(delta: float, s: ThirdPersonFigure.Doing, look: float, pitch: float, aims: bool, dashing: bool, turn_speed := TURN_SPEED, aim_turn_speed := AIM_TURN_SPEED) -> void:
	aims = aims or aims_for > 0.0 or s.guard or s.aim > 0.1 or s.rope != null or s.drinking
	var to := yaw
	var flat := Vector2(s.velocity.x, s.velocity.z)
	var cuts := s.act == "swing" and s.act_t < s.act_length
	var quick := aim_turn_speed if aims else turn_speed
	if s.dead:
		pass
	elif s.mantle:   # (to the ledge he climbs)
		to = climbs_to
		quick = maxf(quick, 45.0)
	elif dashing and flat.length() > 1.0 and not cuts and not s.guard:   # (all of him goes the way he dashes)
		to = atan2(-flat.x, -flat.y)
		quick = maxf(quick, 45.0)
	elif aims or s.lying:   # (down, he crawls the way he looks)
		to = look
		quick = maxf(quick, 60.0) if cuts else quick
	elif s.faces != Vector3.ZERO:
		to = atan2(-s.faces.x, -s.faces.z)
	elif flat.length() > 1.0:
		to = atan2(-flat.x, -flat.y)
	if _start:
		_start = false
		to = look
		yaw = look
	yaw = lerp_angle(yaw, to, 1.0 - exp(-quick * delta))
	_slow_turn = lerpf(_slow_turn, angle_difference(_was, yaw) / maxf(delta, 0.001), 1.0 - exp(-14.0 * delta)) if delta > 0.0 else _slow_turn
	_was = yaw
	s.turning = _slow_turn
	s.look = angle_difference(yaw, look)
	s.pitch = pitch * (1.0 if cuts else maxf(cos(s.look), 0.0))   # (turned away he doesn't look up or down with you)
