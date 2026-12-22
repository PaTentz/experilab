@tool
class_name HeadsmanRig
extends FleshRig
## The Headsman's body: two heavy legs, a trunk that turns into its swing, a blade in its right hand and
## its own head hanging from the left one (that's what looks at you).

@export_group("Pose")
## Its blade down by the floor: the swing you jump over.
@export_range(0.0, 1.0) var low := 0.0
## Its blade up at its shoulder: the swing you slide under.
@export_range(0.0, 1.0) var high := 0.0
## Where its blade is on its way round: -1 = wound up behind its right, 1 = all the way round to its left.
@export_range(-1.0, 1.0) var swing := 0.0
## On its knees, folded over: open.
@export_range(0.0, 1.0) var kneel := 0.0
## Knocked back for a moment.
@export_range(0.0, 1.0) var stagger := 0.0
@export_group("Swing")
## How far round its blade goes to each side, degrees from straight ahead.
@export_range(30.0, 179.0, 1.0) var round_to := 128.0
## How high the end of its blade is on the low swing, metres.
@export var low_at := 0.28
## ...and on the high one.
@export var high_at := 1.72

const HIPS := Vector3(0, 1.80, 0)
const BELLY := Vector3(0, 1.95, 0.02)
const CHEST := Vector3(0, 2.45, 0.05)
const BLADE_LONG := 2.9
const ARM := 0.86
const FOREARM := 0.84

const LOW := {"y": -0.42, "pitch": -0.30, "belly": -0.16, "chest": -0.20, "leg": Vector3(0.58, 0.14, -0.10)}
const HIGH := {"y": -0.14, "pitch": 0.04, "belly": 0.04, "chest": 0.02, "leg": Vector3(0.50, 0.14, -0.04)}
const KNEEL := {"y": -0.98, "pitch": -0.40, "belly": -0.22, "chest": -0.34, "leg": Vector3(0.42, 0.10, 0.62), "leg_tip": -1.2}
const STAGGER := {"y": -0.10, "pitch": 0.20, "belly": 0.14, "chest": 0.16, "leg": Vector3(0.44, 0.14, 0.20)}

var _arms: Array[Limb] = []
var _blade_way := Vector3(0.2, 0.75, 0.6)
var _sway := Vector2.ZERO
var _sway_v := Vector2.ZERO
var _hand_was := Vector3.ZERO

@onready var hips: Node3D = $Hips
@onready var belly: Node3D = $Hips/Belly
@onready var chest: Node3D = $Hips/Belly/Chest
@onready var blade: Node3D = $Blade
@onready var held_head: Node3D = $Head


func _build() -> void:
	limbs.clear()
	_arms.clear()
	for s: float in [1.0, -1.0]:
		var r := "R" if s > 0.0 else "L"
		var l := Limb.new()
		l.upper = get_node("Thigh" + r)
		l.lower = get_node("Shin" + r)
		l.foot = get_node("Foot" + r)
		l.root = hips
		l.joint = Vector3(0.28 * s, 1.72, 0.0) - HIPS
		l.upper_length = 0.86
		l.lower_length = 0.80
		l.rest = Vector3(0.40, 0.14, 0.0)
		l.pole = Vector3(0.25, 0.0, -1.0)
		l.pose = &"leg"
		l.side = s
		l.run = 0.0 if s > 0.0 else 0.5
		l.walk = l.run
		limbs.append(l)
		var a := Limb.new()
		a.upper = get_node("Arm" + r)
		a.lower = get_node("Forearm" + r)
		a.foot = get_node("Fist" + r)
		a.root = chest
		a.joint = Vector3(0.76 * s, 3.16, 0.02) - CHEST
		a.upper_length = ARM
		a.lower_length = FOREARM
		a.pole = Vector3(0.7, -0.5, 0.7)
		a.side = s
		_arms.append(a)


func _hips() -> Node3D:
	return hips


func _hips_rest() -> Vector3:
	return HIPS


func _eyes() -> Vector3:
	return held_head.position + Vector3.DOWN * 0.6


func _stand() -> Dictionary:
	return {"y": -0.06, "pitch": -0.05, "belly": -0.05, "chest": -0.10, "leg": Vector3(0.40, 0.14, 0.0), "leg_tip": 0.0, "toes_out": 0.3}


func _poses() -> Array:
	return [[low, LOW], [high, HIGH], [stagger, STAGGER], [kneel, KNEEL]]


func _place_trunk(gait: float, delta: float) -> void:
	var a := phase * TAU
	var breath := sin(_t * 1.6)
	var armed := clampf(low + high, 0.0, 1.0)
	var turn := -swing * deg_to_rad(round_to) * 0.42 * armed
	hips.position = HIPS + Vector3(sin(a) * 0.10 * gait, float(now["y"]) - absf(cos(a)) * 0.09 * gait + breath * 0.012, 0.0)
	hips.rotation = Vector3(float(now["pitch"]) - 0.10 * gait, -turn * 0.45 + sin(a) * 0.16 * gait, sin(a) * 0.07 * gait)
	belly.position = BELLY - HIPS
	belly.rotation = Vector3(float(now["belly"]), -turn * 0.35, -sin(a) * 0.05 * gait)
	chest.position = CHEST - BELLY
	chest.rotation = Vector3(float(now["chest"]) + breath * 0.02, -turn * 0.9 - sin(a) * 0.22 * gait, -sin(a) * 0.05 * gait)
	_place_blade(armed, delta)
	_place_head(armed, delta)


# The blade: resting on its shoulder; or out from its body, going round.
func _place_blade(armed: float, delta: float) -> void:
	var turned := -swing * deg_to_rad(round_to)
	var out := Vector3(sin(turned), 0.0, -cos(turned))
	var hand := Vector3(0.86, 2.42, -0.42) + Vector3(0.0, sin(phase * TAU) * 0.05, 0.0)
	var way := Vector3(0.10, 0.62, 0.78).normalized()
	if armed > 0.0:
		var share := high / maxf(low + high, 0.001)
		var hand_at := out * 1.15 + Vector3.UP * lerpf(0.98, 1.95, share)
		var tip := out * (1.1 + BLADE_LONG) + Vector3.UP * lerpf(low_at, high_at, share)
		hand = hand.lerp(hand_at, armed)
		way = way.slerp((tip - hand_at).normalized(), armed)
	if kneel > 0.0:
		hand = hand.lerp(Vector3(0.95, 0.30, -0.75), kneel)
		way = way.slerp(Vector3(0.35, -0.04, -0.93).normalized(), kneel)
	_blade_way = _blade_way.slerp(way, 1.0 - exp(-30.0 * delta)).normalized() if delta > 0.0 and _blade_way.dot(way) > -0.99 else way
	var arm := _arms[0]
	_reach(arm, hand, 0.0)
	var up := Vector3.UP if absf(_blade_way.y) < 0.9 else Vector3.BACK
	var face := Basis.looking_at(_blade_way, up)
	blade.transform = Transform3D(face * Basis(Vector3.BACK, 0.75 * (1.0 - low * 0.5)), arm.foot.position)
	_close_fist(arm, _blade_way)


# Its head: held out so it sees you, swinging on its hair as it moves.
func _place_head(armed: float, delta: float) -> void:
	var hold := Vector3(-0.62, 2.50, -0.95) + Vector3(0.0, -sin(phase * TAU) * 0.06, 0.0)
	hold = hold.lerp(Vector3(-1.15, 2.35, -0.25), armed)
	hold = hold.lerp(Vector3(-0.85, 1.05, -0.95), kneel)
	var arm := _arms[1]
	_reach(arm, hold, 0.0)
	var at := arm.foot.position + Vector3.DOWN * 0.2
	if delta > 0.0:
		var pull := (at - _hand_was) / delta
		_hand_was = at
		_sway_v += (-_sway * 42.0 - _sway_v * 4.0 + Vector2(clampf(pull.x, -8.0, 8.0), clampf(pull.z, -8.0, 8.0)) * 1.6) * delta
		_sway = (_sway + _sway_v * delta).limit_length(0.9)
	held_head.transform = Transform3D(Basis.from_euler(Vector3(_sway.y + look.y * 0.5, look.x, -_sway.x)), at)
	_close_fist(arm, Vector3(1, 0, 0.3).normalized())


# A fist closed round something that runs along `way`.
func _close_fist(l: Limb, way: Vector3) -> void:
	var y := (l.lower.position - l.foot.position)
	y = (y - way * y.dot(way))
	y = y.normalized() if y.length() > 0.02 else Vector3.UP
	var x := way * (1.0 if way.x >= 0.0 else -1.0)
	l.foot.transform = Transform3D(Basis(x, y, x.cross(y)), l.foot.position)
