@tool
class_name VowRig
extends FleshRig
## The two of THE VOW, one rig for both: Body says whose it is (his: the bell's iron clapper on its chain in his right hand, his left
## arm a stump; hers: the bone spike on her left hand, his hand still round her right wrist). Their moves' animations turn the numbers
## under Pose; "its weapon's side" is his right and her left, so the same numbers are the same swing for both.

@export_group("Pose")
## How much its weapon does what the numbers below say. 0 = it carries it: he drags the clapper, she holds the spike low, its point at you.
@export_range(0.0, 1.0) var armed := 0.0
## Which way round its weapon points, degrees: 0 = straight ahead, 90 = out to its weapon's side, -90 = across to the other, 150 = wound up behind it.
@export_range(-720.0, 720.0, 1.0) var yaw := 40.0
## How far up its weapon points, degrees: 0 = level, 90 = straight up, 130 = back over its head, below 0 = down at the floor.
@export_range(-90.0, 180.0, 1.0) var pitch := -15.0
## How far from its middle its hand is, the way the weapon points (metres). Below 0 = drawn back.
@export_range(-1.6, 2.0, 0.01) var hand_out := 0.5
## How high its hand is (metres).
@export_range(0.2, 4.4, 0.01) var hand_up := 1.6
## How far in front of it its hand is (metres), whichever way the weapon points.
@export_range(-1.0, 1.5, 0.01) var hand_fwd := 0.0
## How far out to its weapon's side its hand is (metres), whichever way the weapon points.
@export_range(-1.0, 1.0, 0.01) var hand_side := 0.0
## Its weapon points at you, however high or low you are, until its blow leaves. 0 = where yaw and pitch say.
@export_range(0.0, 1.0) var aim := 0.0
## Metres of chain between his hand and the clapper.
@export_range(0.0, 8.0, 0.01) var chain := 0.0
## The clapper thrown at you on its chain: 1 = it's where you were when it left his hand.
@export_range(0.0, 1.2) var thrown := 0.0
## Its trunk wound up toward its weapon's side.
@export_range(-1.0, 1.0) var coil := 0.0
## Down on its legs. Below 0 = up on its toes.
@export_range(-0.5, 1.0) var crouch := 0.0
## Leaning into it. Below 0 = leaning back.
@export_range(-1.0, 1.0) var lean := 0.0
## How far apart its feet are, one forward, one back.
@export_range(0.0, 1.0) var lunge := 0.0
## Its other arm thrown out to the side, against the swing.
@export_range(0.0, 1.0) var arm_out := 0.0
## How red its weapon burns: only what you can only dodge.
@export_range(0.0, 1.0) var heat := 0.0
## Thrown back by your parry.
@export_range(0.0, 1.0) var stagger := 0.0

@export_group("Moving")
## Seconds it takes to get from the end of one move into the start of the next. More = softer, less clear.
@export_range(0.0, 0.5, 0.01) var settle := 0.12
## How much its body comes after its weapon, each part a moment later and a little too far. 0 = all of it turns at once (stiff).
@export_range(0.0, 2.0, 0.05) var dragged := 1.0
## How far its clothes blow back as it runs. 0 = they hang still.
@export_range(0.0, 3.0, 0.05) var blown := 1.0

@export_group("Weapon")
## How bright its weapon burns, wound up for something you can only dodge.
@export_range(0.0, 3.0, 0.05) var burns := 1.0
## How much light that throws on the floor and walls. 0 = none.
@export_range(0.0, 10.0, 0.1) var lamp_power := 3.0

@export_group("Body")
## Which hand its weapon is in: 1 = its right, -1 = its left.
@export var weapon_side := 1.0
## Its weapon hangs on a chain (his), or grows out of its hand (hers).
@export var chained := true
@export var hips_at := Vector3(0, 1.50, 0)
@export var belly_at := Vector3(0, 1.62, 0.01)
@export var chest_at := Vector3(0, 2.02, 0.02)
@export var head_at := Vector3(0, 2.62, -0.06)
## Its right shoulder and hip (the left ones are mirrored).
@export var shoulder_at := Vector3(0.56, 2.48, 0.02)
@export var hip_at := Vector3(0.20, 1.46, 0.0)
@export var arm := 0.76
@export var forearm := 0.74
## How long its other forearm is (his: a stump).
@export var other_forearm := 0.42
@export var thigh := 0.72
@export var shin := 0.68
## Where its weapon's hand is when it only carries it (its weapon's side = +X), and which way the weapon points then.
@export var carries_at := Vector3(0.78, 1.26, 0.10)
@export var carries_way := Vector3(0.22, -0.60, 0.72)
## How far apart its feet stand.
@export var stands := 0.24

const KEYS: Array[StringName] = [&"armed", &"yaw", &"pitch", &"hand_out", &"hand_up", &"hand_fwd", &"hand_side", &"aim", &"chain", &"thrown", &"coil", &"crouch", &"lean", &"lunge", &"arm_out",
	&"heat", &"stagger"]
const LINK := 0.105   ## one link of his chain covers this much of it, metres
const LINKS := 260

var takes_arm: Node3D        ## its other hand holds on to this (the end of a phase: she takes his arm); null = it hangs
var _shown := {}             # (the pose numbers as they are now, on their way from the last move into this one)
var _from := {}
var _since := 10.0
var _doing := &""
var _trails := {}            # what -> Vector2(where it is, how fast it goes)
var _weapon_arm: Limb
var _other_arm: Limb
var _dangle := Vector3.ZERO
var _dangle_v := Vector3.ZERO
var _nod := Vector2.ZERO
var _nod_v := Vector2.ZERO
var _chest_was := 0.0
var _hand_at := Vector3.ZERO     # (its weapon's hand, this rig's space)
var _way := Vector3.FORWARD      # (which way its weapon points, this rig's space)
var _up := Vector3.UP            # (its weapon's upper side: kept as it turns, so it never flips)
var _fist_up := Vector3.UP
var _aim_at := Vector3.INF       # (where its weapon points while aim is on, world)
var _thrown_from := 0.0          # (how far off that was as it let go, metres)
var _blow := Vector3.ZERO
var _blow_v := Vector3.ZERO
var _links: MultiMesh
var _moves: AnimationPlayer
var _cloth: Array[MeshInstance3D] = []
var _glows: Array[MeshInstance3D] = []   # (all of its cloth)
var _hot: Array[MeshInstance3D] = []

@onready var hips: Node3D = $Hips
@onready var belly: Node3D = $Hips/Belly
@onready var chest: Node3D = $Hips/Belly/Chest
@onready var head: Node3D = $Hips/Belly/Chest/Head
@onready var weapon: Node3D = $Weapon
@onready var lamp: OmniLight3D = $Weapon/Lamp
@onready var low: Node3D = $Low


func _ready() -> void:
	super()
	_moves = owner.get_parent().get_node_or_null("Moves") as AnimationPlayer if owner != null and owner.get_parent() != null else null
	for m: Node in find_children("*", "MeshInstance3D", true, false):
		var mat := (m as MeshInstance3D).get_active_material(0) as ShaderMaterial
		if mat != null and mat.shader != null and mat.shader.resource_path.ends_with("wedding_cloth.gdshader"):   # (it moves in its shader: it glows there too)
			m.add_to_group(&"own_glow")
			_glows.append(m)
		if m.is_in_group("vow_cloth"):
			_cloth.append(m)
		elif m.is_in_group("vow_hot"):
			_hot.append(m)
	var c := get_node_or_null("Chain") as MultiMeshInstance3D
	if c != null and c.multimesh != null:
		_links = c.multimesh.duplicate() as MultiMesh   # (its own: the scene's is shared)
		_links.instance_count = LINKS
		_links.visible_instance_count = 0
		c.multimesh = _links


func _build() -> void:
	limbs.clear()
	for s: float in [1.0, -1.0]:
		var r := "R" if s > 0.0 else "L"
		var l := Limb.new()
		l.upper = get_node("Thigh" + r)
		l.lower = get_node("Shin" + r)
		l.foot = get_node("Foot" + r)
		l.root = hips
		l.joint = Vector3(hip_at.x * s, hip_at.y, hip_at.z) - hips_at
		l.upper_length = thigh
		l.lower_length = shin
		l.rest = Vector3(stands, 0.12, 0.0)
		l.pole = Vector3(0.18, 0.0, -1.0)
		l.pose = &"right" if s > 0.0 else &"left"
		l.side = s
		l.run = 0.0 if s > 0.0 else 0.5
		l.walk = l.run
		limbs.append(l)
	_weapon_arm = _an_arm("W", weapon_side, forearm)
	_other_arm = _an_arm("O", -weapon_side, other_forearm)


func _an_arm(n: String, s: float, long: float) -> Limb:
	var l := Limb.new()
	l.upper = get_node("Arm" + n)
	l.lower = get_node("Forearm" + n)
	l.foot = get_node_or_null("Hand" + n)
	l.root = chest
	l.joint = Vector3(shoulder_at.x * s, shoulder_at.y, shoulder_at.z) - chest_at
	l.upper_length = arm
	l.lower_length = long
	l.pole = Vector3(0.7, -0.5, 0.7)
	l.side = s
	return l


func _hips() -> Node3D:
	return hips


func _hips_rest() -> Vector3:
	return hips_at


func _eyes() -> Vector3:
	return Vector3(0.0, head_at.y + 0.2, -0.1)


func _stand() -> Dictionary:
	return {"right": Vector3(stands, 0.12, 0.0), "left": Vector3(stands, 0.12, 0.0), "right_tip": 0.0, "left_tip": 0.0, "toes_out": 0.2}


func _poses() -> Array:
	_settle()
	var back_foot := &"right" if weapon_side > 0.0 else &"left"   # (the foot on its weapon's side stays back, the other goes in)
	var front_foot := &"left" if weapon_side > 0.0 else &"right"
	var k := hips_at.y / 1.5
	var wide := {back_foot: Vector3(stands + 0.14, 0.12, 0.54 * k), front_foot: Vector3(stands + 0.05, 0.12, -0.62 * k), String(back_foot) + "_tip": -0.5, String(front_foot) + "_tip": 0.0}
	var thrown_back := {back_foot: Vector3(stands + 0.10, 0.12, 0.62 * k), front_foot: Vector3(stands + 0.10, 0.12, -0.18), String(back_foot) + "_tip": -0.35, String(front_foot) + "_tip": 0.35}
	var step: float = (_trails["lunge"] as Vector2).x if dragged > 0.0 and _trails.has("lunge") else float(_shown["lunge"])
	return [[clampf(step, 0.0, 1.0), wide], [_shown["stagger"], thrown_back]]


# The pose's numbers, carried over softly from whatever it was doing.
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
		_from["yaw"] = wrapf(float(_from["yaw"]), -180.0, 180.0)   # (once round is where it was)
		_since = 0.0
	_since += dt
	var w := smoothstep(0.0, 1.0, clampf(_since / maxf(settle, 0.001), 0.0, 1.0))
	for k in KEYS:
		_shown[k] = lerpf(_from[k], float(get(k)), w)


func _place_trunk(gait: float, delta: float) -> void:
	var live := dragged > 0.0 and not Engine.is_editor_hint()
	if live:
		gait = clampf(_trail("gait", gait, 14.0, 1.0, delta), 0.0, 1.0)
	var up := smoothstep(0.0, 1.0, clampf(_shown["armed"], 0.0, 1.0))
	var stag := clampf(_shown["stagger"], 0.0, 1.0)
	var turned := deg_to_rad(float(_shown["yaw"]))
	var with_it := lerpf(clampf(turned, -2.62, 2.62) * 0.40, sin(turned) * 0.75, smoothstep(2.6, 4.0, absf(turned)))   # (a swing all the way round: the body goes with it and comes back)
	var round_ := -with_it * weapon_side * up * (1.0 - float(_shown["aim"])) - float(_shown["coil"]) * 0.75 * weapon_side
	if live:
		var chest_to := _trail("chest", round_, 23.0, 0.55, delta)
		var belly_to := _trail("belly", chest_to, 18.0, 0.55, delta)
		var hips_to := _trail("hips", belly_to, 14.0, 0.55, delta)
		_set_trunk(gait, up, stag, hips_to, belly_to, chest_to, _trail("crouch", _shown["crouch"], 15.0, 0.6, delta), _trail("lean", _shown["lean"], 17.0, 0.55, delta),
			_trail("lunge", _shown["lunge"], 16.0, 0.65, delta))
	else:
		_set_trunk(gait, up, stag, round_, round_, round_, _shown["crouch"], _shown["lean"], _shown["lunge"])
	_take_aim()
	_place_weapon(up, gait, stag)
	_place_other(delta)
	_place_head(delta)
	_draw_chain()
	_blow_cloth(delta)
	_burn()


# `want`, followed a moment later and a little too far: a weight on a spring (`quick` = how soon, `damp` = how little it overshoots).
func _trail(what: String, want: float, quick: float, damp: float, delta: float) -> float:
	var s: Vector2 = _trails.get(what, Vector2(want, 0.0))
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 1.0 / 120.0)
		s.y += ((want - s.x) * quick * quick - s.y * 2.0 * damp * quick) * dt
		s.x += s.y * dt
		left -= dt
	_trails[what] = s
	return lerpf(want, s.x, dragged)


func _set_trunk(gait: float, up: float, stag: float, hips_round: float, belly_round: float, chest_round: float, down: float, lean_: float, lunge_: float) -> void:
	var a := phase * TAU
	var k := hips_at.y / 1.5
	var breath := sin(_t * 1.1) * 0.5 + sin(_t * 2.9) * 0.2
	var fwd := -0.05 - 0.36 * lean_ - 0.18 * maxf(down, 0.0) - 0.24 * gait * (1.0 - up * 0.6) + stag * 0.55
	hips.position = hips_at + Vector3(sin(a) * 0.05 * gait, (-0.05 - down * 0.50 - absf(cos(a)) * 0.06 * gait - 0.12 * lunge_ - stag * 0.10) * k + breath * 0.006, stag * 0.18 - 0.10 * lunge_ * k)
	hips.rotation = Vector3(fwd * 0.30, hips_round * 0.30 + sin(a) * 0.14 * gait, sin(a) * 0.05 * gait)
	belly.position = belly_at - hips_at
	belly.rotation = Vector3(fwd * 0.35, belly_round * 0.32, -sin(a) * 0.04 * gait)
	chest.position = chest_at - belly_at
	chest.rotation = Vector3(fwd * 0.55 + breath * 0.02, chest_round * 0.38 - sin(a) * 0.20 * gait, -sin(a) * 0.03 * gait)


# The way a weapon points, from its two numbers.
static func way_of(yaw_: float, pitch_: float) -> Vector3:
	var y := deg_to_rad(yaw_)
	var p := deg_to_rad(pitch_)
	return Vector3(sin(y) * cos(p), sin(p), -cos(y) * cos(p))


# Where you are, for a weapon that points at you: it goes on watching until its blow leaves (a thrown one: where you'll be when it gets there).
func _take_aim() -> void:
	if _f == null or _f.target == null or not is_instance_valid(_f.target):
		_aim_at = Vector3.INF
		return
	if _f.stage == Fighter.Stage.STRIKE or float(_shown["thrown"]) > 0.0:   # (it has left)
		return
	var who := _f.target
	var soon := 0.0
	if chained and _doing == &"throw":
		soon = clampf(global_position.distance_to(who.global_position) / 60.0, 0.0, 0.35)
	_aim_at = (Foresight.at(who, soon) if soon > 0.0 else who.global_position) + Vector3.UP * 0.95
	_thrown_from = to_local(_aim_at).distance_to(_hand_at)


func _shoulder(s: float) -> Vector3:
	return _in_rig(chest) * (Vector3(shoulder_at.x * s, shoulder_at.y, shoulder_at.z) - chest_at)


func _place_weapon(up: float, gait: float, stag: float) -> void:
	var a := phase * TAU
	var s := weapon_side
	var shoulder := _shoulder(s)
	var moved := hips.position - hips_at
	var hand := Vector3(carries_at.x * s, carries_at.y, carries_at.z) + moved * 0.7 + Vector3(0.0, sin(a * 2.0) * 0.03, sin(a + PI) * 0.16 * s) * gait
	var way := Vector3(carries_way.x * s, carries_way.y, carries_way.z).normalized()
	if up > 0.0:
		var there := way_of(float(_shown["yaw"]) * s, _shown["pitch"])
		var flat := way_of(float(_shown["yaw"]) * s, 0.0)
		var from := Vector3(float(_shown["hand_side"]) * s, _shown["hand_up"], -float(_shown["hand_fwd"])) + Vector3(moved.x, moved.y * 0.6, moved.z)
		var k := clampf(_shown["aim"], 0.0, 1.0)
		if k > 0.0 and _aim_at != Vector3.INF:
			var to := to_local(_aim_at) - from
			if to.length() > 0.5:
				to = to.normalized()
				to.y = clampf(to.y, -0.75, 0.85)
				to = to.normalized()
				there = _slerp(there, to, k)
				flat = _slerp(flat, to, k)
		hand = hand.lerp(from + flat * float(_shown["hand_out"]), up)
		way = _slerp(way, there, up)
	if stag > 0.0:   # (thrown up and back by your parry)
		hand = hand.lerp(shoulder + Vector3(0.40 * s, 0.30, 0.42), stag)
		way = _slerp(way, Vector3(0.55 * s, 0.62, 0.56).normalized(), stag)
	var d := hand - shoulder
	hand = shoulder + d.normalized() * clampf(d.length(), absf(arm - forearm) + 0.18, (arm + forearm) * 0.99)
	_hand_at = hand
	_way = way
	_weapon_arm.pole = Vector3(0.8, -0.55, 0.6)
	_reach(_weapon_arm, hand, 0.0)
	var fore := _weapon_arm.lower.transform.basis
	var fist := _weapon_arm.foot
	_up = _kept(_up, way, Vector3.UP if chained else Vector3.RIGHT)
	if chained:
		_fist_up = _kept(_fist_up, way, fore.y)
		if fist != null:
			fist.transform = Transform3D(Basis(way, _fist_up, way.cross(_fist_up)), hand)
		var out := float(_shown["chain"])
		if float(_shown["thrown"]) > 0.0:
			out = maxf(out, float(_shown["thrown"]) * maxf(_thrown_from - 1.3, 0.5))
		weapon.transform = Transform3D(Basis.looking_at(way, _up), hand - _fist_up * 0.17 + way * out)
		low.rotation.y = atan2(-way.x, -way.z)
		low.position = Vector3(hand.x, 0.0, hand.z)
	else:
		if fist != null:   # (her hand goes on from her arm, turned half of the way to where the spike points)
			var turn := Quaternion(-fore.y, _slerp(-fore.y, way, 0.45))
			fist.transform = Transform3D(Basis(turn) * fore, hand)
			fore = fist.transform.basis
		weapon.transform = Transform3D(Basis.looking_at(way, _up), hand + fore * Vector3(0.018 * s, -0.125, 0.0) - way * 0.06)


static func _slerp(a: Vector3, b: Vector3, k: float) -> Vector3:
	return a.slerp(b, k) if a.dot(b) > -0.995 else b


# `v` turned as little as it takes to stand square to `way`, drifting back to `want`.
func _kept(v: Vector3, way: Vector3, want: Vector3) -> Vector3:
	var k := v - way * v.dot(way)
	var w := want - way * want.dot(way)
	if k.length() < 0.05:
		k = w if w.length() > 0.05 else way.cross(Vector3.RIGHT)
	k = k.normalized()
	if w.length() > 0.2:
		w = w.normalized()
		k = k.slerp(w, 0.18) if k.dot(w) > -0.98 else k.rotated(way, 0.3)
	return k.normalized()


# Its other arm hangs and swings (his stump, his hand on her wrist); it goes out against a swing, or takes hold of the other's arm.
func _place_other(delta: float) -> void:
	var s := -weapon_side
	var long := arm + other_forearm
	var shoulder := _shoulder(s)
	var rest := shoulder + Vector3(0.20 * s, -long * 0.93, -0.12) + Vector3(0.0, 0.0, sin(phase * TAU) * 0.26 * s * clampf(speed / maxf(run_at, 0.1), 0.0, 1.0))
	var out := smoothstep(0.0, 1.0, clampf(_shown["arm_out"], 0.0, 1.0))
	rest = rest.lerp(shoulder + Vector3(0.72 * s, -0.12, 0.30).normalized() * long * 0.94, out)
	rest = rest.lerp(shoulder + Vector3(0.62 * s, -0.10, -0.55).normalized() * long * 0.9, clampf(_shown["stagger"], 0.0, 1.0))
	if takes_arm != null and is_instance_valid(takes_arm):
		rest = to_local(takes_arm.global_position)
	if _dangle == Vector3.ZERO or delta <= 0.0 or Engine.is_editor_hint():
		_dangle = rest
	else:
		var left := minf(delta, 0.1)
		while left > 0.0:
			var dt := minf(left, 1.0 / 120.0)
			_dangle_v += ((rest - _dangle) * 90.0 - _dangle_v * 12.0) * dt
			_dangle += _dangle_v * dt
			left -= dt
		_dangle = rest + (_dangle - rest).limit_length(0.5)
	_other_arm.pole = Vector3(0.6, -0.4, 0.8)
	_reach(_other_arm, _dangle, 0.0)
	if _other_arm.foot != null:
		_other_arm.foot.transform = Transform3D(_other_arm.lower.transform.basis, _other_arm.foot.position)


# It never takes its eyes off you: the head stays on you whatever the body does, a moment late.
func _place_head(delta: float) -> void:
	var now_at := chest.global_rotation.y if chest.is_inside_tree() else 0.0
	if delta > 0.0 and not Engine.is_editor_hint():
		var jerk := clampf(angle_difference(_chest_was, now_at) / delta, -10.0, 10.0)
		_nod_v += (-_nod * 70.0 - _nod_v * 9.0 + Vector2(jerk * 2.5, speed * 0.2)) * delta
		_nod = (_nod + _nod_v * delta).limit_length(0.5)
	_chest_was = now_at
	var back := -(hips.rotation.y + belly.rotation.y + chest.rotation.y)
	head.position = head_at - chest_at
	head.rotation = Vector3(look.y * 0.7 - (hips.rotation.x + belly.rotation.x + chest.rotation.x) * 0.85 - _nod.y * 0.12 + float(_shown["stagger"]) * 0.4, clampf(look.x + back, -1.6, 1.6), _nod.x * 0.35)


# His chain, link by link from his fist to the clapper's eye, hanging through a little when it's long.
func _draw_chain() -> void:
	if _links == null:
		return
	var from := _hand_at - _fist_up * 0.17
	var to := weapon.position
	var d := to - from
	var long := d.length()
	if long < 0.12:
		_links.visible_instance_count = 0
		return
	var way := d / long
	var n := clampi(int(long / LINK), 1, LINKS)
	var side := _kept(_up, way, Vector3.UP)
	var sag := minf(long * 0.02, 0.18) * (1.0 - clampf(_shown["thrown"], 0.0, 1.0) * 0.6)
	for i in n:
		var k := (i + 0.5) / n
		var p := from + d * k + Vector3.DOWN * sag * sin(k * PI)
		_links.set_instance_transform(i, Transform3D(Basis.looking_at(way, side.rotated(way, PI * 0.5 * (i % 2))), p))
	_links.visible_instance_count = n


# Its clothes: blown back as it goes, swinging round as it turns, lying on the floor where they reach it.
func _blow_cloth(delta: float) -> void:
	if _cloth.is_empty():
		return
	var want := (-(Basis(Vector3.UP, -rotation.y) * _vel) / 15.0 * blown).limit_length(1.2)
	if delta > 0.0:
		var left := minf(delta, 0.1)
		while left > 0.0:
			var dt := minf(left, 1.0 / 120.0)
			_blow_v += ((want - _blow) * 60.0 - _blow_v * 9.0) * dt
			_blow += _blow_v * dt
			left -= dt
	var flies := _f != null and _f.in_air()
	for m in _cloth:
		var t := _in_rig(m)
		m.set_instance_shader_parameter(&"blow", t.basis.inverse() * _blow)
		m.set_instance_shader_parameter(&"ground", -1000.0 if flies else -t.origin.y + 0.02)
	for m in _glows:
		var mat: BaseMaterial3D = m.get_meta(&"glow") if m.has_meta(&"glow") else null
		m.set_instance_shader_parameter(&"glow", mat.albedo_color if mat != null else Color(0, 0, 0, 0))


func _burn() -> void:
	var h := clampf(_shown["heat"], 0.0, 1.0)
	var flick := 1.0 + 0.08 * sin(_t * 31.0) + 0.06 * sin(_t * 17.3)
	var red := AttackColors.LOOK.only_dodge if not Engine.is_editor_hint() else Color(1, 0.05, 0.03)
	for m in _hot:
		m.set_instance_shader_parameter(&"inner_light", h * flick * burns)
		m.set_instance_shader_parameter(&"inner_now", red)
	lamp.light_energy = lamp_power * h * flick
	lamp.light_color = red
	lamp.visible = h > 0.02 and lamp_power > 0.0


## The end of its other arm: his stump, where her hand belongs.
func stump() -> Node3D:
	var end := get_node_or_null("ForearmO/End") as Node3D
	return end if end != null else _other_arm.lower
