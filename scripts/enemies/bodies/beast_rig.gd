@tool
class_name BeastRig
extends FleshRig
## The beast's body: four legs, a back that bends as it runs, a jaw that opens too far, a tail of bones.

@export_group("Pose")
## Up on its hind legs, claws out: it's about to leap.
@export_range(0.0, 1.0) var rear := 0.0
## Low on its haunches.
@export_range(0.0, 1.0) var crouch := 0.0
## Stretched out in the air.
@export_range(0.0, 1.0) var stretch_out := 0.0
## Braking, its front claws dug in.
@export_range(0.0, 1.0) var skid := 0.0
## On its back.
@export_range(0.0, 1.0) var on_back := 0.0
## Legs pulled in, leaning: a jump to its left (-1) or right (1).
@export_range(-1.0, 1.0) var side_jump := 0.0
## Its jaw: 0 = shut, 1 = open much too far.
@export_range(0.0, 1.0) var jaw := 0.0
## Its head thrown up and back (a howl, the moment before the bite).
@export_range(-1.0, 1.0) var head_back := 0.0

const HIPS := Vector3(0, 1.28, 0.72)
const WAIST := Vector3(0, 1.36, 0.6)
const CHEST := Vector3(0, 1.42, 0.12)
const NECK := Vector3(0, 1.72, -0.72)
const HEAD := Vector3(0, 1.82, -1.22)
const JAW := Vector3(0, -0.03, -0.06)
const TAIL := Vector3(0, 0.02, 0.36)

const REAR := {"y": -0.04, "z": 0.16, "pitch": 1.0, "waist": 0.14, "chest": 0.10, "neck": -0.50, "head": -0.72, "roll": 0.0,
	"front": Vector3(0.92, 2.02, -0.55), "hind": Vector3(0.42, 0.40, 0.92), "front_tip": -0.75, "hind_tip": 0.0, "tail": -0.5}
const CROUCH := {"y": -0.42, "z": 0.18, "pitch": -0.06, "waist": 0.10, "chest": -0.16, "neck": 0.22, "head": 0.05, "roll": 0.0,
	"front": Vector3(0.56, 0.17, -0.86), "hind": Vector3(0.44, 0.40, 0.72), "front_tip": 0.0, "hind_tip": 0.0, "tail": 0.35}
const STRETCH := {"y": 0.0, "z": 0.0, "pitch": 0.12, "waist": -0.05, "chest": 0.05, "neck": -0.16, "head": 0.10, "roll": 0.0,
	"front": Vector3(0.42, 1.28, -1.62), "hind": Vector3(0.30, 0.95, 1.86), "front_tip": 0.25, "hind_tip": -1.0, "tail": 0.1}
const SKID := {"y": -0.36, "z": 0.22, "pitch": -0.16, "waist": -0.12, "chest": -0.10, "neck": 0.10, "head": 0.16, "roll": 0.0,
	"front": Vector3(0.70, 0.17, -1.05), "hind": Vector3(0.50, 0.40, 0.46), "front_tip": 0.0, "hind_tip": 0.0, "tail": 0.6}
const ON_BACK := {"y": -0.82, "z": 0.0, "pitch": 0.0, "waist": -0.14, "chest": -0.16, "neck": 0.35, "head": 0.45, "roll": PI,
	"front": Vector3(0.72, 0.62, -0.78), "hind": Vector3(0.52, 0.66, 0.82), "front_tip": -0.8, "hind_tip": -0.8, "feet_in_trunk": 1.0, "tail": 0.0}
const JUMP := {"y": 0.0, "z": 0.0, "pitch": 0.05, "waist": 0.16, "chest": -0.12, "neck": 0.12, "head": 0.0, "roll": 0.0,
	"front": Vector3(0.46, 0.62, -0.62), "hind": Vector3(0.38, 0.72, 0.72), "front_tip": -0.7, "hind_tip": -0.6, "tail": 0.3}

var _tail: Array[Node3D] = []
var _tail_at := Vector2.ZERO
var _strands: Array[Node3D] = []

@onready var hips: Node3D = $Hips
@onready var waist: Node3D = $Hips/Waist
@onready var chest: Node3D = $Hips/Waist/Chest
@onready var neck: Node3D = $Hips/Waist/Chest/Neck
@onready var head: Node3D = $Hips/Waist/Chest/Neck/Head
@onready var jaw_bone: Node3D = $Hips/Waist/Chest/Neck/Head/Jaw


func _build() -> void:
	limbs.clear()
	for s: float in [1.0, -1.0]:
		var r := "R" if s > 0.0 else "L"
		var f := Limb.new()
		f.upper = get_node("Arm" + r)
		f.lower = get_node("Forearm" + r)
		f.foot = get_node("Hand" + r)
		f.root = chest
		f.joint = Vector3(0.42 * s, 1.50, -0.46) - CHEST
		f.upper_length = 0.64
		f.lower_length = 0.66
		f.rest = Vector3(0.50, 0.17, -0.62)
		f.pole = Vector3(0.35, -0.2, 1.0)
		f.pose = &"front"
		f.side = s
		f.run = 0.52 if s > 0.0 else 0.64
		f.walk = 0.25 if s > 0.0 else 0.75
		var h := Limb.new()
		h.upper = get_node("Thigh" + r)
		h.lower = get_node("Shin" + r)
		h.foot = get_node("Foot" + r)
		h.root = hips
		h.joint = Vector3(0.24 * s, 1.22, 0.80) - HIPS
		h.upper_length = 0.56
		h.lower_length = 0.54
		h.rest = Vector3(0.36, 0.40, 1.02)
		h.pole = Vector3(0.28, 0.1, -1.0)
		h.pose = &"hind"
		h.side = s
		h.run = 0.02 if s > 0.0 else 0.12
		h.walk = 0.5 if s > 0.0 else 0.0
		limbs.append(f)
		limbs.append(h)
	_tail.clear()
	var t := hips.get_node_or_null("Tail") as Node3D
	while t != null:
		_tail.append(t)
		t = t.get_node_or_null("Tail") as Node3D
	_strands.clear()
	for n in find_children("Strand*", "MeshInstance3D", false, false):
		_strands.append(n as Node3D)


func _hips() -> Node3D:
	return hips


func _hips_rest() -> Vector3:
	return HIPS


func _eyes() -> Vector3:
	return Vector3(0.0, 1.75, -1.3)


func _stand() -> Dictionary:
	return {"y": -0.13, "z": 0.0, "pitch": 0.02, "waist": -0.04, "chest": -0.02, "neck": -0.10, "head": -0.10, "roll": 0.0,
		"front": Vector3(0.50, 0.17, -0.62), "hind": Vector3(0.36, 0.40, 1.02), "front_tip": 0.0, "hind_tip": 0.0, "feet_in_trunk": 0.0, "tail": 0.0}


func _poses() -> Array:
	var out := [[crouch, CROUCH], [rear, REAR], [stretch_out, STRETCH], [skid, SKID], [on_back, ON_BACK]]
	if side_jump != 0.0:
		out.append([absf(side_jump), JUMP])
	elif _f != null and _f.in_air() and not _f.leaping() and _f.situation != &"dead":   # (falling)
		out.append([0.7, JUMP])
	return out


func _place_trunk(gait: float, delta: float) -> void:
	var a := phase * TAU
	var breath := sin(_t * (2.2 + gait * 3.0))
	var run := gait * _run_share()
	var bend := sin(a - 0.6) * 0.30 * run   # (its back: folds as the hind legs come under, stretches as they push)
	var walk := gait * (1.0 - _run_share())
	hips.position = HIPS + Vector3(sin(a) * 0.03 * walk, float(now["y"]) - 0.12 * gait + sin(a + 1.2) * 0.12 * run + breath * 0.008, float(now["z"]))
	hips.rotation = Vector3(float(now["pitch"]) - sin(a + 0.4) * 0.13 * run, sin(a) * 0.05 * walk, float(now["roll"]) + sin(a) * 0.04 * walk - side_jump * 0.35)
	waist.position = WAIST - HIPS
	waist.rotation = Vector3(float(now["waist"]) - bend, 0.0, 0.0)
	chest.position = CHEST - WAIST
	chest.rotation = Vector3(float(now["chest"]) - bend * 0.35 + breath * 0.012, look.x * 0.12, 0.0)
	neck.position = NECK - CHEST
	head.position = HEAD - NECK
	var up := float(now["neck"]) + 0.10 * run + head_back * 0.45
	neck.rotation = Vector3(up + bend * 0.5 + look.y * 0.35 + breath * 0.015, look.x * 0.42, 0.0)
	head.rotation = Vector3(float(now["head"]) + bend * 0.6 + look.y * 0.5 + head_back * 0.45, look.x * 0.42, sin(_t * 0.9) * 0.03)
	jaw_bone.position = JAW
	jaw_bone.rotation = Vector3(-(0.05 + jaw * 1.28 + (0.03 + breath * 0.03) * (1.0 - jaw)), 0.0, 0.0)
	_swing_tail(delta, float(now["tail"]), run)
	_place_strands()


# Its tail trails behind what its body does.
func _swing_tail(delta: float, up: float, run: float) -> void:
	var want := Vector2(sin(_t * 1.7) * 0.22 + sin(phase * TAU) * 0.18 * run - look.x * 0.2, up + 0.10 * run + sin(phase * TAU + 1.0) * 0.14 * run)
	_tail_at = _tail_at.lerp(want, 1.0 - exp(-6.0 * delta)) if delta > 0.0 else want
	for i in _tail.size():
		var n := _tail[i]
		n.position = TAIL if i == 0 else Vector3(0, 0, 0.27)
		var late := sin(_t * 1.7 - i * 0.7) * 0.10
		n.rotation = Vector3(-(0.5 if i == 0 else -0.10) + _tail_at.y * (0.9 if i == 0 else 0.22), _tail_at.x * 0.45 + late, 0.0)


# Strings of flesh between its jaws, stretched when they open.
func _place_strands() -> void:
	var h := _in_rig(head)
	var j := h * jaw_bone.transform
	for i in _strands.size():
		var s := 1.0 if i % 2 == 0 else -1.0
		@warning_ignore("integer_division")
		var k := float(i / 2)
		var a := h * Vector3(s * (0.122 - k * 0.010), -0.050, -0.13 - k * 0.062)
		var b := j * Vector3(s * (0.122 - k * 0.012), -0.025, -0.08 - k * 0.066)
		stretch(_strands[i], a, b, 0.09)
