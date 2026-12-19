@tool
class_name BladeRig
extends FleshRig
## The first boss's body: thin legs, a trunk the blade drags round, a left arm that hangs until it takes hold of the
## blade too, and a right forearm that is the blade. Its moves' animations turn the numbers under Pose; where the blade
## points is written down as it is (degrees round it, degrees up), so a swing is two numbers going from one side to the other.

@export_group("Pose")
## How much the blade does what the numbers below say. 0 = it drags behind as it walks.
@export_range(0.0, 1.0) var armed := 0.0
## Which way round its blade points, degrees: 0 = straight ahead, 90 = out to its right, -90 = its left, 150 = wound up behind it.
@export_range(-240.0, 240.0, 1.0) var yaw := 60.0
## How far up its blade points, degrees: 0 = level, 90 = straight up, 130 = back over its head, below 0 = down at the floor.
@export_range(-90.0, 180.0, 1.0) var pitch := -15.0
## How far from its middle its elbow is, the way the blade points (metres).
@export_range(-1.0, 1.0, 0.01) var elbow_out := 0.35
## How high its elbow is (metres).
@export_range(0.4, 3.4, 0.01) var elbow_up := 1.95
## How far in front of it its elbow is (metres), whichever way the blade points: its guard, the blade across its body.
@export_range(-0.5, 1.0, 0.01) var elbow_fwd := 0.0
## Which way the edge is turned, degrees: 0 = flat, for a swing from side to side; 90 = upright, for one that comes down.
@export_range(-180.0, 180.0, 1.0) var edge := 0.0
## Its left hand holds the blade too: only the swings you can't parry.
@export_range(0.0, 1.0) var both := 0.0
## Its trunk wound up, away from you: 1 = its back nearly to you.
@export_range(-1.0, 1.0) var coil := 0.0
## Down on its legs. Below 0 = up on its toes.
@export_range(-0.5, 1.0) var crouch := 0.0
## Leaning into it. Below 0 = leaning back.
@export_range(-1.0, 1.0) var lean := 0.0
## How far apart its feet are, one forward, one back.
@export_range(0.0, 1.0) var lunge := 0.0
## How hot the nerves in its blade burn.
@export_range(0.0, 1.0) var heat := 0.0
## Thrown back by your parry: open.
@export_range(0.0, 1.0) var stagger := 0.0

@export_group("Moving")
## Seconds it takes to get from the end of one move into the start of the next. More = softer, less clear.
@export_range(0.0, 0.5, 0.01) var settle := 0.12
## How much its left arm and head swing about as the blade drags it round. 0 = stiff.
@export_range(0.0, 3.0, 0.05) var limp := 1.0
@export_group("Blade")
## How bright the nerves in its blade are when it does nothing.
@export_range(0.0, 2.0, 0.05) var nerves := 0.12
## How bright they get, wound up for a swing you can't parry.
@export_range(0.0, 10.0, 0.1) var nerves_hot := 5.0
## How much light they throw on the floor and walls then. 0 = none.
@export_range(0.0, 10.0, 0.1) var lamp_power := 3.0

const HIPS := Vector3(0, 1.52, 0)
const BELLY := Vector3(0, 1.62, 0.01)
const CHEST := Vector3(0, 2.02, 0.02)
const HEAD := Vector3(0, 2.60, 0.0)
const SHOULDER := Vector3(0.30, 2.50, 0.03)
const ARM := 0.70
const FOREARM := 0.70
const KEYS: Array[StringName] = [&"armed", &"yaw", &"pitch", &"elbow_out", &"elbow_up", &"elbow_fwd", &"edge", &"both", &"coil", &"crouch", &"lean", &"lunge", &"heat", &"stagger"]

var _shown := {}      # (the pose numbers as they are now, on their way from the last move into this one)
var _from := {}
var _since := 10.0
var _doing := &""
var _left: Limb
var _dangle := Vector3.ZERO     # (where its left hand swings, and how fast)
var _dangle_v := Vector3.ZERO
var _nod := Vector2.ZERO
var _nod_v := Vector2.ZERO
var _chest_was := 0.0
var _moves: AnimationPlayer

@onready var hips: Node3D = $Hips
@onready var belly: Node3D = $Hips/Belly
@onready var chest: Node3D = $Hips/Belly/Chest
@onready var head: Node3D = $Hips/Belly/Chest/Head
@onready var arm: Node3D = $ArmR
@onready var blade: Node3D = $Blade
@onready var steel: MeshInstance3D = $Blade/Steel
@onready var lamp: OmniLight3D = $Blade/Lamp


func _ready() -> void:
	super()
	_moves = owner.get_parent().get_node_or_null("Moves") as AnimationPlayer if owner != null and owner.get_parent() != null else null


func _build() -> void:
	limbs.clear()
	for s: float in [1.0, -1.0]:
		var r := "R" if s > 0.0 else "L"
		var l := Limb.new()
		l.upper = get_node("Thigh" + r)
		l.lower = get_node("Shin" + r)
		l.foot = get_node("Foot" + r)
		l.root = hips
		l.joint = Vector3(0.12 * s, 1.48, 0.0) - HIPS
		l.upper_length = 0.70
		l.lower_length = 0.68
		l.rest = Vector3(0.17, 0.12, 0.0)
		l.pole = Vector3(0.18, 0.0, -1.0)
		l.pose = &"right" if s > 0.0 else &"left"
		l.side = s
		l.run = 0.0 if s > 0.0 else 0.5
		l.walk = l.run
		limbs.append(l)
	_left = Limb.new()
	_left.upper = $ArmL
	_left.lower = $ForearmL
	_left.foot = $HandL
	_left.root = chest
	_left.joint = Vector3(-SHOULDER.x, SHOULDER.y, SHOULDER.z) - CHEST
	_left.upper_length = ARM
	_left.lower_length = FOREARM
	_left.pole = Vector3(0.6, -0.4, 0.8)
	_left.side = -1.0


func _hips() -> Node3D:
	return hips


func _hips_rest() -> Vector3:
	return HIPS


func _eyes() -> Vector3:
	return Vector3(0.0, 2.75, -0.1)


func _stand() -> Dictionary:
	return {"right": Vector3(0.17, 0.12, 0.0), "left": Vector3(0.17, 0.12, 0.0), "right_tip": 0.0, "left_tip": 0.0, "toes_out": 0.15}


func _poses() -> Array:
	_settle()
	var wide := {"right": Vector3(0.34, 0.12, 0.52), "left": Vector3(0.26, 0.12, -0.62), "right_tip": -0.5, "left_tip": 0.0}
	var back := {"right": Vector3(0.30, 0.12, 0.62), "left": Vector3(0.34, 0.12, -0.20), "right_tip": -0.35, "left_tip": 0.35}
	return [[_shown["lunge"], wide], [_shown["stagger"], back]]


# The pose's numbers, carried over softly from whatever it was doing: a string goes on from where the last swing ended.
func _settle() -> void:
	var dt := get_physics_process_delta_time()
	var doing := StringName(_moves.current_animation) if _moves != null else &""
	if _shown.is_empty():
		for k in KEYS:
			_shown[k] = float(get(k))
		_from = _shown.duplicate()
	if doing != _doing:
		_doing = doing
		_from = _shown.duplicate()
		_since = 0.0
	_since += dt
	var w := smoothstep(0.0, 1.0, clampf(_since / maxf(settle, 0.001), 0.0, 1.0))
	for k in KEYS:
		_shown[k] = lerpf(_from[k], float(get(k)), w)


func _place_trunk(gait: float, delta: float) -> void:
	var a := phase * TAU
	var up := clampf(_shown["armed"], 0.0, 1.0)
	var down: float = _shown["crouch"]
	var stag: float = _shown["stagger"]
	var breath := sin(_t * 1.1) * 0.5 + sin(_t * 2.9) * 0.2
	# Its trunk goes round with the blade, and the drag of it when it only carries it.
	var round := -deg_to_rad(clampf(_shown["yaw"], -150.0, 150.0)) * 0.42 * up - float(_shown["coil"]) * 0.75
	var drag := (1.0 - up) * (0.10 + 0.10 * gait)
	var fwd := -0.10 - 0.34 * float(_shown["lean"]) - 0.20 * maxf(down, 0.0) - 0.28 * gait * (1.0 - up * 0.6) + stag * 0.62
	hips.position = HIPS + Vector3(sin(a) * 0.05 * gait, -0.06 - down * 0.52 - absf(cos(a)) * 0.07 * gait - 0.10 * float(_shown["lunge"]) - stag * 0.10 + breath * 0.006, stag * 0.18)
	hips.rotation = Vector3(fwd * 0.35, round * 0.30 + sin(a) * 0.20 * gait, sin(a) * 0.07 * gait - drag * 0.5)
	belly.position = BELLY - HIPS
	belly.rotation = Vector3(fwd * 0.35, round * 0.32, -sin(a) * 0.05 * gait - drag * 0.4)
	chest.position = CHEST - BELLY
	chest.rotation = Vector3(fwd * 0.55 + breath * 0.02, round * 0.38 - sin(a) * 0.28 * gait, -drag * 0.9 - sin(a) * 0.04 * gait)
	_place_blade(up, gait, stag)
	_place_head(delta)
	_place_left(delta)
	_burn()


var _swat_at := Vector3.INF   # (where your hook came in, world)
var _swat_from := -10.0

## Its blade flicks across there, whatever it's doing, and is back in a third of a second (it parries your hook).
func swat(at: Vector3) -> void:
	_swat_at = at
	_swat_from = _t


# The way a blade points, from its two numbers.
static func way_of(yaw_: float, pitch_: float) -> Vector3:
	var y := deg_to_rad(yaw_)
	var p := deg_to_rad(pitch_)
	return Vector3(sin(y) * cos(p), sin(p), -cos(y) * cos(p))


func _place_blade(up: float, gait: float, stag: float) -> void:
	var a := phase * TAU
	var shoulder := _in_rig(chest) * (SHOULDER - CHEST)
	# carried: behind it, its point just over the floor, jerking a little with each step
	var elbow := shoulder + Vector3(0.10, -0.64, 0.16 + 0.10 * gait)
	var way := Vector3(0.10 + sin(a) * 0.05 * gait, -0.42 + 0.05 * absf(cos(a)) * gait, 0.90).normalized()
	var turned := deg_to_rad(90.0)
	if up > 0.0:
		var flat := way_of(_shown["yaw"], 0.0)
		var to := flat * float(_shown["elbow_out"]) + Vector3.UP * float(_shown["elbow_up"]) + Vector3.FORWARD * float(_shown["elbow_fwd"])
		to += Vector3(hips.position.x, (hips.position.y - HIPS.y) * 0.6, hips.position.z)
		elbow = elbow.lerp(to, up)
		var there := way_of(_shown["yaw"], _shown["pitch"])
		way = way.slerp(there, up) if way.dot(there) > -0.995 else there
		turned = lerpf(turned, deg_to_rad(_shown["edge"]), up)
	if stag > 0.0:
		elbow = elbow.lerp(shoulder + Vector3(0.42, 0.34, 0.30), stag)
		way = way.slerp(Vector3(0.55, 0.62, 0.56).normalized(), stag)
	var since := _t - _swat_from
	if since < 0.34 and _swat_at != Vector3.INF:
		var k := smoothstep(-0.02, 0.03, since) * (1.0 - smoothstep(0.17, 0.34, since))
		var high := clampf((global_transform.affine_inverse() * _swat_at).y, 1.5, 2.5)   # (across the front of it, through where the hook came in)
		elbow = elbow.lerp(Vector3(0.30, high, -0.42), k)
		way = way.slerp(way_of(lerpf(65.0, -100.0, clampf(since / 0.15, 0.0, 1.0)), 14.0), k)
		turned = lerp_angle(turned, 0.0, k)
	var d := elbow - shoulder
	elbow = shoulder + d.limit_length(ARM * 1.04)
	_hang_arm(arm, shoulder, elbow)
	# its edge (-Y of the blade) goes first: level = turned on its side
	var side := way.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.08 else Vector3.RIGHT
	var top := side.cross(way).normalized()
	blade.transform = Transform3D(Basis(side, top, -way) * Basis(Vector3.BACK, turned - PI * 0.5), elbow)


# The upper arm, from the shoulder to wherever the blade has pulled the elbow.
func _hang_arm(n: Node3D, from: Vector3, to: Vector3) -> void:
	var d := from - to
	var far := maxf(d.length(), 0.05)
	var y := d / far
	var z := Vector3.BACK - y * y.z
	z = z.normalized() if z.length() > 0.05 else Vector3.RIGHT
	n.transform = Transform3D(Basis(y.cross(z), y * clampf(far / ARM, 0.4, 1.1), z), from)


# Its head: nothing holds it up but the cord. It turns to you late, and nods over as the body is dragged.
func _place_head(delta: float) -> void:
	var now_at := chest.global_rotation.y if chest.is_inside_tree() else 0.0
	if delta > 0.0 and not Engine.is_editor_hint():
		var jerk := clampf(angle_difference(_chest_was, now_at) / delta, -12.0, 12.0)
		_nod_v += (-_nod * 60.0 - _nod_v * 5.5 + Vector2(jerk * 5.0, speed * 0.25) * limp) * delta
		_nod = (_nod + _nod_v * delta).limit_length(0.75)
	_chest_was = now_at
	var back := -(hips.rotation.y + belly.rotation.y + chest.rotation.y)   # (it keeps looking at you as the trunk winds up)
	head.position = HEAD - CHEST
	head.rotation = Vector3(look.y * 0.5 - (hips.rotation.x + belly.rotation.x + chest.rotation.x) * 0.5 - _nod.y * 0.3 + float(_shown["stagger"]) * 0.5,
		clampf(look.x + back * 0.85, -1.5, 1.5), _nod.x * 0.6 + 0.16)


# Its left arm hangs and swings; for what you can't parry it takes hold of the blade.
func _place_left(delta: float) -> void:
	var shoulder := _in_rig(chest) * _left.joint
	var rest := shoulder + Vector3(-0.16, -1.30, -0.04) + Vector3(0.0, 0.0, -sin(phase * TAU) * 0.28 * clampf(speed / maxf(run_at, 0.1), 0.0, 1.0))
	if _dangle == Vector3.ZERO or delta <= 0.0:
		_dangle = rest
	else:
		_dangle_v += ((rest - _dangle) * 70.0 - _dangle_v * 7.0) * delta
		_dangle += _dangle_v * delta
		_dangle = rest + (_dangle - rest).limit_length(0.8 * limp + 0.01)
	var hold := blade.transform * Vector3(0.0, 0.04, -0.62)
	var hand := _dangle.lerp(hold, smoothstep(0.0, 1.0, _shown["both"]))
	_left.pole = Vector3(0.6, -0.4, 0.8).lerp(Vector3(0.9, -0.6, -0.2), _shown["both"])
	_reach(_left, hand, 0.0)
	var l := _left
	if l.foot != null:   # (the hand goes on from the forearm)
		l.foot.transform = Transform3D(l.lower.transform.basis, l.foot.position)


func _burn() -> void:
	var h: float = _shown["heat"]
	var flick := 1.0 + 0.12 * sin(_t * 31.0) + 0.10 * sin(_t * 17.3)
	var beat := 0.75 + 0.25 * sin(_t * 4.4)
	steel.set_instance_shader_parameter(&"inner_light", lerpf(nerves * beat, nerves_hot * flick, h))
	lamp.light_energy = lamp_power * h * flick
	if not Engine.is_editor_hint():   # (they burn in the colour of what you can only dodge)
		lamp.light_color = AttackColors.LOOK.only_dodge
	lamp.visible = h > 0.02 and lamp_power > 0.0
