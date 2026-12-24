@tool
class_name SidekickRig
extends FleshRig
## Sidekick's body: a man upside down. He runs on his hands, his legs up in the air; his neck is a wrung strap that holds his face the right way
## up, turned to you. The kick goes out of his hip to the side you're on.

@export_group("Pose")
## His leg drawn up to his chest: the kick is coming.
@export_range(0.0, 1.0) var draw := 0.0
## His leg shot out to the side.
@export_range(0.0, 1.0) var kick := 0.0
## His hands went from under him: he lies on his back, his legs any way they fell.
@export_range(0.0, 1.0) var down := 0.0
## How far he still has to roll before he lies there, in turns.
@export_range(-4.0, 4.0) var roll := 0.0
## Knocked back for a moment.
@export_range(0.0, 1.0) var stagger := 0.0

const CHEST := Vector3(0, 1.95, 0.02)
const BELLY := Vector3(0, 2.44, 0)
const HIPS := Vector3(0, 2.72, 0)
const LOW_JOINT := Vector3(0, 2.38, 0)    # chest to belly
const HIGH_JOINT := Vector3(0, 2.58, 0)   # belly to hips
const NECK := Vector3(0, 1.50, 0)
const NECK_LONG := 0.24
const REIN_LONG := 0.30
const REINS := 4                          # pieces in each

# trunk: where the chest is, and how it, the belly and the hips are turned (x = back, y = round, z = to the side). Legs: where the ankles are and which way the
# knees and the soles go. x of the legs: the leg that kicks is "a", the other "b"; as if he kicks to his right.
const STAND := {"at": Vector3(0, 1.86, 0), "chest": Vector3(0.10, 0, 0), "half": Vector3(0.05, 0, 0), "waist": Vector3(0.05, 0, 0), "hand": Vector3(0.52, 0.125, -0.10),
	"a": Vector3(0.46, 4.05, 0.42), "a_knee": Vector3(0.2, 0.4, -1), "a_sole": Vector3(0.1, 1, 0.25), "a_toes": Vector3(0.1, 0.3, -1),
	"b": Vector3(-0.50, 3.78, 0.62), "b_knee": Vector3(-0.3, 0.5, -1), "b_sole": Vector3(-0.1, 1, 0.4), "b_toes": Vector3(-0.2, 0.4, -1), "hand_tip": 0.0, "toes_out": 0.15}
const RUN := {"at": Vector3(0, 1.80, -0.10), "chest": Vector3(0.42, 0, 0), "half": Vector3(0.16, 0, 0), "waist": Vector3(0.34, 0, 0),
	"a": Vector3(0.36, 3.05, 1.90), "a_knee": Vector3(0.15, 1, -0.7), "a_sole": Vector3(0.05, 0.1, 1), "a_toes": Vector3(0, 1, 0.15),
	"b": Vector3(-0.42, 3.55, 1.15), "b_knee": Vector3(-0.2, 1, -0.2), "b_sole": Vector3(0, 0.5, 1), "b_toes": Vector3(0, 1, -0.5), "over": true}
const DRAW := {"at": Vector3(-0.22, 1.72, 0), "chest": Vector3(0.12, 0, 0.16), "half": Vector3(0.05, 0, 0.10), "waist": Vector3(0.05, 0, 0.06),
	"a": Vector3(0.72, 2.62, -0.62), "a_knee": Vector3(0.5, 1, -0.25), "a_sole": Vector3(1, 0.25, -0.15), "a_toes": Vector3(0.15, 1, -0.4),
	"b": Vector3(-0.85, 3.85, 0.70), "b_knee": Vector3(-0.2, 0.6, -1), "b_sole": Vector3(-0.4, 0.9, 0.5), "b_toes": Vector3(-0.3, 0.5, -0.9), "over": true}
const KICK := {"at": Vector3(0.10, 1.78, 0), "chest": Vector3(0.10, 0, -0.34), "half": Vector3(0, 0, -0.14), "waist": Vector3(0.05, 0, -0.16),
	"a": Vector3(2.62, 1.62, -0.05), "a_knee": Vector3(0.2, 1, 0.1), "a_sole": Vector3(1, -0.25, -0.05), "a_toes": Vector3(0.3, 1, -0.10),
	"b": Vector3(-0.70, 4.10, 0.55), "b_knee": Vector3(-0.2, 0.6, -1), "b_sole": Vector3(-0.6, 0.8, 0.5), "b_toes": Vector3(-0.4, 0.6, -0.8), "over": true}
const STAGGER := {"at": Vector3(0.12, 1.66, 0.12), "chest": Vector3(0.46, 0.3, 0.16), "half": Vector3(0.2, 0, 0.1), "waist": Vector3(0.3, 0, -0.2),
	"a": Vector3(0.95, 3.6, 0.9), "b": Vector3(-0.9, 3.3, 1.2), "over": true}
const DOWN := {"at": Vector3(0, 0.46, 0), "chest": Vector3(1.50, 0, 0.10), "half": Vector3(0.10, 0, 0), "waist": Vector3(-0.06, 0, 0), "hand": Vector3(1.05, 0.16, -0.62), "hand_tip": 0.3, "toes_out": 0.8,
	"a": Vector3(0.95, 0.22, 2.35), "a_knee": Vector3(0.4, 1, 0), "a_sole": Vector3(0.4, -0.3, 1), "a_toes": Vector3(0.5, 1, 0.1),
	"b": Vector3(-0.50, 0.20, 2.62), "b_knee": Vector3(-0.3, 1, 0), "b_sole": Vector3(-0.3, 0.1, 1), "b_toes": Vector3(-0.8, 0.8, 0)}

var side := 1.0                ## the side you're on: 1 = his right (he kicks with that leg)
var _legs: Array[Limb] = []    # [the right one, the left one]
var _neck: Array[Node3D] = []
var _reins: Array = []         # [string, its pieces, its stirrup, the side it hangs on]
var _lies := 0.0               # how far he lies there now (he gets up in his own time)
var _head_at := Vector3(0.4, 0.8, 0)
var _bend := 0.0

@onready var chest: Node3D = $Chest
@onready var belly: Node3D = $Chest/Belly
@onready var hips: Node3D = $Chest/Belly/Hips
@onready var head: Node3D = $Head


func _build() -> void:
	limbs.clear()
	_legs.clear()
	_neck.clear()
	_reins.clear()
	for s: float in [1.0, -1.0]:
		var r := "R" if s > 0.0 else "L"
		var l := Limb.new()   # (he walks on these)
		l.upper = get_node("Arm" + r)
		l.lower = get_node("Forearm" + r)
		l.foot = get_node("Hand" + r)
		l.root = chest
		l.joint = Vector3(0.50 * s, 1.63, 0.0) - CHEST
		l.upper_length = 0.82
		l.lower_length = 0.74
		l.rest = Vector3(0.50, 0.125, -0.04)
		l.pole = Vector3(0.45, 0.0, 1.0)
		l.pose = &"hand"
		l.side = s
		l.run = 0.0 if s > 0.0 else 0.5
		l.walk = l.run
		limbs.append(l)
		var g := Limb.new()
		g.upper = get_node("Thigh" + r)
		g.lower = get_node("Shin" + r)
		g.foot = get_node("Foot" + r)
		g.root = hips
		g.joint = Vector3(0.25 * s, 2.80, 0.0) - HIPS
		g.upper_length = 0.98
		g.lower_length = 0.95
		g.side = s
		_legs.append(g)
		var bits: Array[Node3D] = []
		for i in REINS:
			bits.append(get_node("Rein%s%d" % [r, i + 1]))
		_reins.append([LooseString.new(REINS + 2, REINS * REIN_LONG), bits, get_node("Stirrup" + r), s])
	for i in 4:
		_neck.append(get_node("Neck%d" % (i + 1)))


func _hips() -> Node3D:
	return chest


func _hips_rest() -> Vector3:
	return CHEST


func _eyes() -> Vector3:
	return _head_at


func _walks() -> bool:
	return _lies < 0.5


func _stand() -> Dictionary:
	return STAND.duplicate()


func _poses() -> Array:
	return [[_run_share() * (1.0 - _lies), RUN], [draw, DRAW], [kick, KICK], [stagger, STAGGER], [_lies, DOWN]]


func _pose_body(delta: float) -> void:
	_lies = down if down > _lies or Engine.is_editor_hint() else move_toward(_lies, down, delta * 3.2)
	if _f != null and _f.target != null and is_instance_valid(_f.target) and draw + kick < 0.05 and _lies <= 0.0:   # (he chooses his leg before he draws it up)
		var to := global_basis.orthonormalized().inverse() * (_f.target.global_position - global_position)
		if absf(to.x) > 0.4:
			side = signf(to.x)
	super(delta)
	_roll_over()


# He turns the way he runs; for the kick, so that his side is to you.
func _turn(posed: float, delta: float) -> void:
	var aims := maxf(draw * 0.7, kick)
	var want := 0.0
	if speed > 2.5 and _vel.z < speed * 0.75:
		want = atan2(-_vel.x, -_vel.z)
	want = lerp_angle(want, side * PI * 0.5, aims)   # (its fighter faces you: his right side to you is a quarter turn)
	_heading = lerp_angle(_heading, want, 1.0 - exp(-(9.0 + 22.0 * maxf(aims, posed)) * delta))
	rotation = Vector3(0.0, _heading, 0.0)
	position = Vector3.ZERO


func _place_trunk(gait: float, delta: float) -> void:
	var a := phase * TAU
	var breath := sin(_t * 2.1)
	var up := 1.0 - _lies
	var c: Vector3 = now["chest"]
	var h: Vector3 = now["half"]
	var w: Vector3 = now["waist"]
	var s := side if draw + kick > 0.01 else 1.0
	_bend = lerpf(_bend, clampf(_vel.length() * 0.012, 0.0, 0.25), 1.0 - exp(-6.0 * delta))
	chest.position = Vector3(now["at"].x * s, now["at"].y - absf(cos(a)) * 0.10 * gait * up + breath * 0.015 * up, now["at"].z)
	chest.basis = Basis.from_euler(Vector3(c.x + sin(a * 2.0) * 0.05 * gait, c.y + sin(a) * 0.16 * gait * up, c.z * s + sin(a) * 0.09 * gait * up + sin(_t * 1.3) * 0.03 * up))
	var half := Basis.from_euler(Vector3(h.x + sin(a * 2.0 + 0.7) * 0.06 * gait, 0, h.z * s - sin(a) * 0.05 * gait))
	belly.transform = Transform3D(half, LOW_JOINT - CHEST + half * (BELLY - LOW_JOINT))
	var waist := Basis.from_euler(Vector3(w.x + sin(a * 2.0 + 1.4) * 0.07 * gait, -sin(a) * 0.14 * gait, w.z * s + sin(_t * 1.3 + 0.8) * 0.05 * up))
	hips.transform = Transform3D(waist, HIGH_JOINT - BELLY + waist * (HIPS - HIGH_JOINT))
	_place_legs(s, a, gait * up)
	_place_head(delta)
	_place_reins(delta)


# His legs, up in the air: the one that kicks, the one that keeps his balance.
func _place_legs(s: float, a: float, gait: float) -> void:
	for l in _legs:
		var which := "a" if l.side == s else "b"
		var own := 1.0 if which == "a" else -1.0
		var flip := Vector3(s, 1, 1)
		var still := 1.0 - maxf(kick, _lies) if which == "a" else 1.0 - _lies
		var ankle: Vector3 = now[which] * flip
		ankle += Vector3(sin(_t * 1.7 + own) * 0.05, sin(a + own * 0.8) * 0.22 * gait + sin(_t * 1.3 + own * 2.0) * 0.04, cos(a + own * 0.8) * 0.30 * gait) * still
		l.pole = Vector3.ZERO
		var root := _in_rig(l.root)
		var pole: Vector3 = (now[which + "_knee"] as Vector3) * flip
		l.pole = root.basis.inverse() * pole
		l.pole.x *= l.side   # (_reach mirrors it)
		_reach(l, ankle, 0.0)
		var y := -(now[which + "_sole"] as Vector3 * flip).normalized()
		var z := -(now[which + "_toes"] as Vector3 * flip)
		z = (z - y * z.dot(y)).normalized()
		l.foot.transform = Transform3D(Basis(y.cross(z), y, z), l.foot.position)


# His face, the right way up, always at you; the neck goes to it wherever it is.
func _place_head(delta: float) -> void:
	var to := Vector3(0.75, 0, -0.65)
	var rise := 0.0
	if _f != null and _f.target != null and is_instance_valid(_f.target):
		var d := global_basis.orthonormalized().inverse() * (_f.target.global_position + Vector3.UP * 1.3 - to_global(_head_at))
		rise = clampf(atan2(d.y, maxf(Vector2(d.x, d.z).length(), 0.1)), -0.6, 1.3)
		to = Vector3(d.x, 0, d.z)
	to = to.normalized() if to.length() > 0.05 else Vector3.FORWARD
	var at := Vector3(to.x * 0.56, 0.80 + absf(cos(phase * TAU)) * 0.05, to.z * 0.42 - 0.05).lerp(Vector3(0.12, 0.42, -0.95), _lies)
	at.y -= clampf(rise, 0.0, 1.0) * 0.10
	_head_at = _head_at.lerp(at, 1.0 - exp(-12.0 * delta)) if delta > 0.0 else at
	var face := Basis.looking_at(to.rotated(to.cross(Vector3.UP).normalized(), rise), Vector3.UP)
	face = face * Basis(Vector3.BACK, sin(_t * 0.9) * 0.10 + stagger * 0.5 + _lies * 0.9)
	head.transform = Transform3D(head.basis.orthonormalized().slerp(face.orthonormalized(), 1.0 - exp(-16.0 * delta)) if delta > 0.0 else face, _head_at)
	var from := chest.transform * (NECK - CHEST)
	var into := head.transform * Vector3(0, 0.10, 0.27)
	var out := chest.basis * Vector3.DOWN
	string_along(_neck, curve(from, out * 0.34, head.basis * Vector3(0, 0.06, 0.34), into, 9), NECK_LONG)


func _place_reins(delta: float) -> void:
	var g := global_transform
	var back := g.affine_inverse()
	for r: Array in _reins:
		var string: LooseString = r[0]
		var top := _in_rig(hips) * (Vector3(0.40 * float(r[3]), 2.74, 0.02) - HIPS)
		string.floor_y = _f.global_position.y + 0.05 if _f != null else -INF
		string.step(g * top, delta)
		var pts := PackedVector3Array()
		for p in string.points:
			pts.append(back * p)
		string_along(r[1], pts, REIN_LONG, Vector3.RIGHT)
		var n := pts.size()
		_hang(r[2], pts[n - 1], pts[n - 1] + (pts[n - 1] - pts[n - 2]), Vector3.RIGHT)


# Rolling over and over, all of him in one piece.
func _roll_over() -> void:
	if absf(roll) < 0.001 or _lies <= 0.0:
		return
	var middle := Vector3(0, 0.75, 0.6)
	var b := Basis(Vector3.UP, _heading)
	var over := Basis(Vector3.RIGHT, -roll * TAU)
	basis = b * over
	position = b * (middle - over * middle) + Vector3.UP * absf(sin(roll * TAU)) * 0.35
