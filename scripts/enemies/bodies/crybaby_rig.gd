@tool
class_name CrybabyRig
extends FleshRig
## Crybaby's body: a fat marble cherub that sits like a baby, its fists in its eyes. It bawls with its head thrown back, wipes its nose, hangs under two wings that
## can't carry it, and lies on its back like a turtle. Its numbers below are what its moves turn up and down. With its health cracks open on it; a finger comes off,
## then a wing.

@export_group("Pose")
## It takes its big breath: fists off its eyes, head back, chest full. The tears come next.
@export_range(0.0, 1.0) var breath := 0.0
## It bawls: mouth square, legs kicking, fists shaking.
@export_range(0.0, 1.0) var bawl := 0.0
## It wipes its nose along its forearm: it's about to fly off.
@export_range(0.0, 1.0) var wipe := 0.0
## It hangs in the air under its wings.
@export_range(0.0, 1.0) var fly := 0.0
## It lies on its back (or falls that way).
@export_range(0.0, 1.0) var down := 0.0
## Its head knocked back for a moment.
@export_range(0.0, 1.0) var stagger := 0.0

@export_group("Coming apart")
## With this share of its health left a finger comes off (0.7 = 70%). 0 = never.
@export_range(0.0, 1.0, 0.05) var finger_off_at := 0.7
## With this share of its health left a wing comes off, and it flies with the other one. 0 = never.
@export_range(0.0, 1.0, 0.05) var wing_off_at := 0.4
## How far its cracks open as its health goes: 1 = all over it in the end, 0 = none.
@export_range(0.0, 1.0, 0.05) var cracks := 0.85
## Dead it breaks into its pieces, and they fly apart this fast, metres per second. More = messier; 0 = they fall where it was.
@export_range(0.0, 20.0, 0.5) var pieces_fly := 4.0
## Seconds a piece that came off lies there.
@export_range(1.0, 60.0, 1.0) var piece_lies_for := 12.0
## The sound of stone breaking off it.
@export var breaks_sound: SoundDef

const BELLY := Vector3(0, 0.70, 0.05)
const CHEST := Vector3(0, 1.58, 0.10)
const HEAD := Vector3(0, 2.36, 0.02)
const WAIST := Vector3(0, 1.16, 0.12)     # belly to chest: it bends there
const JAW := Vector3(0, 0.32, -0.04)      # from its neck
const WING := Vector3(0.23, 2.04, 0.66)
const FLAPS := 13.0                       # beats a second, going mad
const LIES_AT := 0.86                     # its belly this high over the floor, on its back
const HOLE_DEEP := 0.12                   # metres a hole in the dead one sits in under its skin
const CUT_FIRST := 0.4                    # seconds a cut through the dead one has to itself before the rest of it breaks

# belly: where it is (and how it's turned: x = tipped back, z = to the side); chest, head: turned on that; jaw: how far open. Hands and feet: where the wrist (the ankle) is, which way the
# elbow (the knee) goes, which way it points from there and which way its back (its top) faces. chest_hand, head_hand, belly_foot: how much it goes along with that piece. x: the right
# side; the left one is the same, or has its own (_l).
const SIT := {"at": Vector3(0, 0.70, 0.05), "belly": Vector3(0.0, 0, 0), "chest": Vector3(-0.12, 0, 0), "head": Vector3(-0.10, 0, 0), "jaw": 0.05, "lift": 0.45, "sweep": 0.55, "flap": 0.0,
	"hand": Vector3(0.40, 2.95, -0.98), "elbow": Vector3(1.2, -0.8, -0.3), "hand_way": Vector3(-0.30, 0.75, 0.55), "hand_back": Vector3(0.1, 0.4, -1), "chest_hand": 0.0, "head_hand": 1.0,
	"foot": Vector3(0.98, 0.26, -1.60), "knee": Vector3(0.3, 1, 0), "foot_way": Vector3(0.10, 0.80, -0.62), "foot_top": Vector3(0.10, 0.62, 0.80), "belly_foot": 0.0}
const BREATH := {"at": Vector3(0, 0.72, 0.10), "belly": Vector3(0.10, 0, 0), "chest": Vector3(0.24, 0, 0), "head": Vector3(0.34, 0, 0), "jaw": 0.22, "lift": 0.85, "sweep": 0.35,
	"hand": Vector3(1.24, 1.72, -0.52), "elbow": Vector3(0.6, -1, 0.7), "hand_way": Vector3(0.25, 0.8, -0.5), "hand_back": Vector3(0.4, 0, 1), "chest_hand": 1.0, "head_hand": 0.0,
	"foot": Vector3(1.02, 0.36, -1.52), "foot_way": Vector3(0.15, 0.95, -0.3), "foot_top": Vector3(0.10, 0.3, 0.95)}
const BAWL := {"at": Vector3(0, 0.70, 0.02), "belly": Vector3(-0.04, 0, 0), "chest": Vector3(0.10, 0, 0), "head": Vector3(0.30, 0, 0), "jaw": 0.46, "lift": 0.65, "sweep": 0.45, "flap": 0.12,
	"hand": Vector3(1.22, 1.22, -0.80), "elbow": Vector3(1.0, -0.2, 0.7), "hand_way": Vector3(0.05, 0.25, -1), "hand_back": Vector3(0.2, 1, 0.3), "chest_hand": 0.6, "head_hand": 0.0,
	"foot": Vector3(1.00, 0.34, -1.56), "foot_way": Vector3(0.12, 0.92, -0.42), "foot_top": Vector3(0.10, 0.42, 0.90)}
const WIPE := {"at": Vector3(0, 0.70, 0.02), "belly": Vector3(-0.06, 0, 0), "chest": Vector3(-0.10, 0.20, 0.06), "head": Vector3(-0.08, -0.34, 0.16), "jaw": 0.0, "lift": 0.75, "sweep": 0.30, "flap": 0.35,
	"hand": Vector3(-0.42, 3.02, -0.98), "elbow": Vector3(1, 0.35, -0.7), "hand_way": Vector3(-1, 0.25, 0.1), "hand_back": Vector3(0, 0.2, -1), "chest_hand": 0.0, "head_hand": 1.0,
	"hand_l": Vector3(0.98, 0.42, -0.42), "elbow_l": Vector3(1, 0, 0.8), "hand_way_l": Vector3(0.1, -1, -0.25), "hand_back_l": Vector3(0.2, 0, -1), "head_hand_l": 0.0}
const FLY := {"at": Vector3(0, 1.28, 0.05), "belly": Vector3(-0.30, 0, 0), "chest": Vector3(0.06, 0, 0), "head": Vector3(0.24, 0, 0), "jaw": 0.20, "lift": 0.62, "sweep": -0.12, "flap": 1.0,
	"hand": Vector3(1.55, 1.78, -0.42), "elbow": Vector3(0.3, -1, 0.5), "hand_way": Vector3(0.9, -0.15, -0.4), "hand_back": Vector3(0, 1, 0), "chest_hand": 1.0, "head_hand": 0.0,
	"foot": Vector3(0.62, -0.52, -0.62), "knee": Vector3(0.4, 0.3, -1), "foot_way": Vector3(0.1, -0.75, -0.65), "foot_top": Vector3(0.05, 0.6, -0.8), "belly_foot": 1.0}
const DOWN := {"at": Vector3(0, LIES_AT, 0.25), "belly": Vector3(1.46, 0, 0), "chest": Vector3(-0.06, 0, 0), "head": Vector3(-0.34, 0, 0), "jaw": 0.40, "lift": 0.15, "sweep": 0.10, "flap": 0.10,
	"hand": Vector3(1.40, 2.05, -0.72), "elbow": Vector3(1, -0.5, -0.2), "hand_way": Vector3(0.5, 0.35, -0.8), "hand_back": Vector3(0.2, 1, 0.3), "chest_hand": 1.0, "head_hand": 0.0,
	"foot": Vector3(1.02, 0.42, -1.42), "knee": Vector3(0.7, 0.9, -0.4), "foot_way": Vector3(0.25, 0.7, -0.7), "foot_top": Vector3(0.1, 0.7, 0.7), "belly_foot": 1.0}
const STAGGER := {"at": Vector3(0, 0.70, 0.16), "belly": Vector3(0.16, 0, 0.08), "chest": Vector3(0.18, 0.14, 0.06), "head": Vector3(0.42, 0.30, 0.22), "jaw": 0.30,
	"hand": Vector3(1.40, 1.90, -0.40), "elbow": Vector3(0.5, -1, 0.6), "hand_way": Vector3(0.7, 0.6, -0.3), "hand_back": Vector3(0, 0.6, 0.8), "chest_hand": 1.0, "head_hand": 0.0}
const EACH_SIDE: Array[String] = ["hand", "elbow", "hand_way", "hand_back", "chest_hand", "head_hand", "foot", "knee", "foot_way", "foot_top", "belly_foot"]

var finger_off := false
var wing_off := false
var _full := {}                # each pose with both its sides written out
var _is: Dictionary[String, float] = {"breath": 0.0, "bawl": 0.0, "wipe": 0.0, "fly": 0.0, "down": 0.0, "stagger": 0.0}   # what it shows of each number now: it gets there in its own time
var _arms: Array[Limb] = []    # [the right one, the left one]
var _legs: Array[Limb] = []
var _wings: Array[Node3D] = []
var _bounce := 0.0             # its fat after a landing: how far it's pressed together...
var _bounces := 0.0            # ...and how fast that changes
var _swing := Vector2.ZERO     # how it swings under its wings: forward, to the side
var _went := Vector3.ZERO
var _shown_cracks := -1.0

@onready var belly: Node3D = $Belly
@onready var chest: Node3D = $Belly/Chest
@onready var head: Node3D = $Belly/Chest/Head
@onready var jaw: Node3D = $Belly/Chest/Head/Jaw


func _ready() -> void:
	super()
	if _f != null:
		_f.landed.connect(func() -> void: _bounces = -9.0)
		_f.hit_taken.connect(func(_hit: HitInfo, _r: HitResult) -> void: _crack())
		_f.died.connect(_goes_to_pieces)


func _build() -> void:
	limbs.clear()
	_arms.clear()
	_legs.clear()
	_wings.clear()
	for s: float in [1.0, -1.0]:
		var r := "R" if s > 0.0 else "L"
		var a := Limb.new()
		a.upper = get_node("Arm" + r)
		a.lower = get_node("Forearm" + r)
		a.foot = get_node("Hand" + r)
		a.root = chest
		a.joint = Vector3(0.66 * s, 2.10, 0.04) - CHEST
		a.upper_length = 0.80
		a.lower_length = 0.70
		a.side = s
		_arms.append(a)
		var l := Limb.new()
		l.upper = get_node("Thigh" + r)
		l.lower = get_node("Shin" + r)
		l.foot = get_node("Foot" + r)
		l.root = belly
		l.joint = Vector3(0.46 * s, 0.50, -0.30) - BELLY
		l.upper_length = 0.82
		l.lower_length = 0.72
		l.side = s
		_legs.append(l)
		_wings.append(get_node("Belly/Chest/Wing" + r))
	limbs.append_array(_legs)
	limbs.append_array(_arms)
	for p: Array in [["sit", SIT], ["breath", BREATH], ["bawl", BAWL], ["wipe", WIPE], ["fly", FLY], ["down", DOWN], ["stagger", STAGGER]]:
		_full[p[0]] = _both_sides(p[1])


# The pose with each of what it has twice written out for the right (_r) and the left (_l).
static func _both_sides(p: Dictionary) -> Dictionary:
	var out := {}
	for k: String in p:
		if k in EACH_SIDE:
			out[k + "_r"] = p[k]
			if not p.has(k + "_l"):
				out[k + "_l"] = p[k]
		else:
			out[k] = p[k]
	return out


func _hips() -> Node3D:
	return belly


func _hips_rest() -> Vector3:
	return BELLY


func _eyes() -> Vector3:
	return _in_rig(head) * Vector3(0, 0.75, -0.55)


func _walks() -> bool:
	return false


func _stand() -> Dictionary:
	return (_full["sit"] as Dictionary).duplicate()


func _poses() -> Array:
	var out := []
	for k: String in ["breath", "bawl", "wipe", "stagger", "fly", "down"]:
		out.append([_is[k], _full[k]])
	return out


func _pose_body(delta: float) -> void:
	var still := Engine.is_editor_hint() or delta <= 0.0
	for p: Array in [["breath", breath, 9.0, 9.0], ["bawl", bawl, 12.0, 6.0], ["wipe", wipe, 9.0, 8.0], ["fly", fly, 5.0, 9.0], ["down", down, 13.0, 5.5], ["stagger", stagger, 26.0, 7.0]]:
		_is[p[0]] = p[1] if still else lerpf(_is[p[0]], p[1], 1.0 - exp(-(p[2] if p[1] > _is[p[0]] else p[3]) * delta))
	_spring(delta)
	super(delta)
	_place_wings()


# Its fat, a moment after it came down: it gives, and bounces back.
func _spring(delta: float) -> void:
	delta = minf(delta, 0.05)
	_bounces += (-_bounce * 260.0 - _bounces * 9.0) * delta
	_bounce = clampf(_bounce + _bounces * delta, -0.5, 0.5)
	var fast := _f.velocity if _f != null else Vector3.ZERO
	var pull := global_basis.orthonormalized().inverse() * (fast - _went) / maxf(delta, 0.001) if _f != null and delta > 0.0 else Vector3.ZERO
	_went = fast
	_swing = _swing.lerp(Vector2(pull.z, pull.x).limit_length(40.0) * 0.012 * _is["fly"], 1.0 - exp(-5.0 * delta))


# Sitting it faces you; in the air it faces where it goes, and turns back to you as it comes down.
func _turn(_posed: float, delta: float) -> void:
	var want := 0.0
	if _is["fly"] > 0.5 and _is["down"] < 0.2 and speed > 4.0:
		want = atan2(-_vel.x, -_vel.z)
	_heading = lerp_angle(_heading, want, 1.0 - exp(-5.0 * delta)) if delta > 0.0 else want
	rotation = Vector3(0.0, _heading, 0.0)


func _place_trunk(_gait: float, _delta: float) -> void:
	var at: Vector3 = now["at"]
	var b: Vector3 = now["belly"]
	var c: Vector3 = now["chest"]
	var h: Vector3 = now["head"]
	var air: float = _is["fly"]
	var lies: float = _is["down"]
	var cries: float = _is["bawl"]
	var sits := (1.0 - air) * (1.0 - lies)
	# (it sobs: two or three short pulls of breath, then a long one out; bawling it shakes all over)
	var s := fposmod(_t, 2.6)
	var sob := 0.0
	for i in 3:
		sob += exp(-absf(s - 0.16 - i * 0.27) * 13.0)
	sob *= sits * (1.0 - cries) * (1.0 - _is["breath"])
	var shakes := sin(_t * 47.0) * 0.012 * cries
	var heave := sin(_t * 7.4) * cries
	var rock := sin(_t * 5.6) * lies
	belly.position = at + Vector3(sin(_t * 1.1) * 0.02 * sits + shakes, sob * 0.035 + heave * 0.025 + _bounce * 0.55 + sin(_t * 8.0) * 0.05 * air, 0.0)
	belly.basis = Basis.from_euler(Vector3(b.x + _swing.x + rock * 0.05, b.y + rock * 0.10, b.z + _swing.y + sin(_t * 5.1) * 0.09 * air + rock * 0.13 + sin(_t * 1.1) * 0.02 * sits))
	var up := WAIST - BELLY
	var turned := Basis.from_euler(Vector3(c.x + sob * 0.07 + heave * 0.045, c.y, c.z + sin(_t * 5.1 + 0.8) * 0.06 * air))
	chest.transform = Transform3D(turned, up + turned * (CHEST - WAIST) + Vector3.UP * (_bounce * 0.35 + sob * 0.02))
	var watch := Vector2(look.x, look.y * 0.55) * (1.0 - _is["wipe"]) * (1.0 - lies)
	var nods := Vector3(h.x + watch.y - sob * 0.09 + heave * 0.05 + sin(_t * 47.0 + 1.0) * 0.02 * cries + sin(_t * 9.3) * 0.10 * lies, h.y + watch.x + sin(_t * 3.4) * 0.12 * lies, h.z + sin(_t * 0.8) * 0.04 * sits + sin(_t * 5.1 + 1.6) * 0.07 * air)
	head.transform = Transform3D(Basis.from_euler(nods), HEAD - CHEST + Vector3.UP * _bounce * 0.4)
	var open: float = now["jaw"] + cries * (0.05 * sin(_t * 31.0) + 0.07 * sin(_t * 7.4)) + sob * 0.12 + lies * 0.10 * sin(_t * 6.8)
	jaw.transform = Transform3D(Basis(Vector3.RIGHT, -maxf(open, 0.0)), JAW + Vector3(0, -0.10, 0.02) * maxf(open, 0.0))


func _place_wings() -> void:
	var mad: float = now["flap"]
	var beat := _t * TAU * FLAPS
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var limp := sin(_t * 1.6 + i) * 0.05
		var turn := Basis.from_euler(Vector3(0.0, -s * (float(now["sweep"]) + cos(beat) * 0.22 * mad), s * (float(now["lift"]) + limp + sin(beat + i * 0.35) * 0.72 * mad)))
		_wings[i].transform = Transform3D(turn.scaled(Vector3.ONE * (1.0 + 0.25 * mad)), Vector3((WING.x + 0.17 * mad) * s, WING.y, WING.z) - CHEST)   # (flying it stretches them as far as they go: still far too small)


# Its arms and legs: where its pose has them, and what they do by themselves.
func _move_limb(l: Limb, _posed: float, _delta: float) -> void:
	var s := l.side
	var k := "_r" if s > 0.0 else "_l"
	var mirror := Vector3(s, 1, 1)
	var arm := _arms.has(l)
	var word := "hand" if arm else "foot"
	var at: Vector3 = (now[word + k] as Vector3) * mirror
	var pole: Vector3 = (now[("elbow" if arm else "knee") + k] as Vector3) * mirror
	var out: Vector3 = (now[word + "_way" + k] as Vector3) * mirror
	var top: Vector3 = (now[("hand_back" if arm else "foot_top") + k] as Vector3) * mirror
	at += (_arm_does(s) if arm else _leg_does(s)) * mirror
	var goes := Transform3D.IDENTITY
	if arm:
		var c := _in_rig(chest) * Transform3D(Basis.IDENTITY, -CHEST)
		var h := _in_rig(head) * Transform3D(Basis.IDENTITY, -HEAD)
		goes = goes.interpolate_with(c, now["chest_hand" + k]).interpolate_with(h, now["head_hand" + k])
	else:
		goes = goes.interpolate_with(_in_rig(belly) * Transform3D(Basis.IDENTITY, -BELLY), now["belly_foot" + k])
	at = goes * at
	l.at = at
	l.pole = _in_rig(l.root).basis.inverse() * (goes.basis * pole)
	l.pole.x *= s   # (_reach mirrors it)
	_reach(l, at, 0.0)
	var wrist := l.foot.position
	var down_way := goes.basis * (out.normalized() if arm else -top.normalized())
	var front := goes.basis * (-top.normalized() if arm else out.normalized())
	_hang(l.foot, wrist, wrist + down_way, front)


# What its hand does by itself (metres, the right one's): rubs its eye, shakes, paddles, grabs at the air.
func _arm_does(s: float) -> Vector3:
	var a := _t * 9.5 + (0.0 if s > 0.0 else 1.9)
	var free: float = (1.0 - _is["fly"]) * (1.0 - _is["down"]) * (1.0 - _is["breath"])
	var rubs: float = free * (1.0 - _is["bawl"]) * (1.0 - _is["wipe"])
	var out := Vector3(cos(a) * 0.045, sin(a) * 0.055, -0.02 * sin(a)) * rubs
	out += Vector3(0.05 * sin(a * 1.7), 0.24 * sin(a * 1.35 + s), 0.06 * cos(a * 1.35)) * float(_is["bawl"]) * free
	if s > 0.0:
		out += Vector3(sin(_t * 8.5) * 0.16, 0.03 * sin(_t * 17.0), 0.0) * float(_is["wipe"]) * free
	out += Vector3(0.10 * sin(_t * 9.0 + s), 0.34 * sin(_t * 11.0 + s * 0.6), 0.16 * cos(_t * 11.0 + s * 0.6)) * float(_is["fly"]) * (1.0 - _is["down"])
	out += Vector3(0.22 * sin(_t * 7.0 + s * 1.7), 0.24 * sin(_t * 8.6 + s), 0.26 * cos(_t * 7.7 + s * 2.0)) * float(_is["down"])
	return out


# ...and its foot: kicks as it bawls, treads the air, waves over it on its back.
func _leg_does(s: float) -> Vector3:
	var a := _t * 15.0 + (0.0 if s > 0.0 else PI)
	var kick := maxf(sin(a), 0.0)
	var out := Vector3(0.0, 0.42 * kick, 0.10 * kick) * float(_is["bawl"]) * (1.0 - _is["fly"]) * (1.0 - _is["down"])
	out += Vector3(0.04 * sin(a * 0.6), 0.18 * sin(a * 0.62), 0.34 * cos(a * 0.62)) * float(_is["fly"]) * (1.0 - _is["down"])
	out += Vector3(0.16 * sin(a * 0.53), 0.30 * sin(a * 0.71 + s), 0.24 * cos(a * 0.71 + s)) * float(_is["down"])
	out += Vector3(0.0, maxf(-_bounce, 0.0) * 1.6, 0.0)
	return out


# ---------------------------------------------------------------- the stone gives

# What its health says about it now: how far its cracks are open, and what has come off.
func _crack() -> void:
	if _f.health.is_dead:
		return
	var left := _f.health.health / maxf(_f.health.max_health, 0.01)
	var open := snappedf((1.0 - left) * cracks, 0.02)
	if open != _shown_cracks:
		_shown_cracks = open
		for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
			m.set_instance_shader_parameter(&"cuts", open)
	if not finger_off and left <= finger_off_at and finger_off_at > 0.0:
		finger_off = true
		_comes_off($HandR/Finger, Vector3(0.10, 0.30, 0.12), Vector3(0.0, -0.28, -0.06), 5.0)
	if not wing_off and left <= wing_off_at and wing_off_at > 0.0:
		wing_off = true
		_comes_off(_wings[1], Vector3(0.90, 0.60, 0.14), Vector3(-0.50, 0.10, 0.0), 7.0)


# This piece of it breaks off, falls and lies there. `room`, `mid`: how big it is and where its middle is (its own space).
func _comes_off(m: MeshInstance3D, room: Vector3, mid: Vector3, fast: float) -> void:
	var at := m.global_transform
	var size := at.basis.get_scale().x
	var p := LoosePiece.make(at * Transform3D(Basis.IDENTITY, mid), 14.0, piece_lies_for, size, 0.12)
	var shown := p.carry(m, size, -mid * size)
	shown.set_instance_shader_parameter(&"cuts", _shown_cracks)
	var box := BoxShape3D.new()
	box.size = room * size
	p.shape(box)
	p.linear_velocity = (global_basis * Vector3(signf(mid.x) * 0.6, 0.9, 0.5)).normalized() * fast + _f.velocity * 0.5
	p.angular_velocity = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 7.0
	m.visible = false
	for c in m.get_children():
		if c is BodyPart:
			(c as BodyPart).set_shootable(false)
	Sfx.play_def(breaks_sound, at.origin)


# Dead: it's stone, it doesn't go limp. Its body that stays (DeadBody) comes apart at every joint; cut through by a blade, a moment after that.
func _goes_to_pieces() -> void:
	var me := _f.get_instance_id()
	var after := CUT_FIRST if _f.death.cut != null else 0.0
	for i in 60:
		await get_tree().physics_frame
		var it := DeadBodies.all.find_custom(func(b: DeadBody) -> bool: return b.was_alive == me)
		if it >= 0:
			if after > 0.0:
				get_tree().create_timer(after, false).timeout.connect(_falls_apart.bind(DeadBodies.all[it], pieces_fly, breaks_sound))
			else:
				_falls_apart(DeadBodies.all[it], pieces_fly, breaks_sound)
			return


# (The live one may be gone by now: nothing of it is asked here.)
static func _falls_apart(dead: DeadBody, fast: float, sound: SoundDef) -> void:
	if not is_instance_valid(dead) or dead.is_queued_for_deletion():
		return
	var mid := dead.first.middle()
	for p: DeadPiece in dead.pieces.duplicate():
		if p.on != null:
			var on := p.on
			dead._comes_off(p)
			var hole := on.extras[-1]   # (its joints are deep in the fat: the torn end that stays on it comes out to its skin)
			hole.global_position = on.on_skin(hole.global_position) - hole.global_basis.y.normalized() * HOLE_DEEP
		var away := p.middle() - mid
		away = away.normalized() if away.length() > 0.05 else Vector3.UP
		dead.push(p, (away + Vector3.UP * 0.5) * fast * randf_range(0.6, 1.2), Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * fast)
	Sfx.play_def(sound, mid)
