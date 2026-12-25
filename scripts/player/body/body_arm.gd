class_name BodyArm
extends Node3D
## One of your arms, seen through your own eyes (scenes/player/body/arm_right.tscn, arm_left.tscn): upper arm, forearm
## and a hand in the pose of what it holds. It only follows: each frame PlayerBody tells it where the grip is (reach),
## and it bends so the hand is there. Everything here is in camera space, metres: -Z forward, +X right.

@export var left := false   ## the left arm (its hands are mirrored)
@export var shoulder := Vector3(0.2, -0.34, 0.16)   ## where it hangs from, behind the bottom corner of your view
@export var elbow_way := Vector3(0.55, -0.75, 0.7)   ## the way the elbow points
@export_range(0.5, 2.5, 0.05) var hand_size := 1.0   ## how big the hand is next to the arm (Keres's are drawn for 1.7: PlayerBody sets it from its Hand Size)
@export var fore_turns := true   ## the forearm turns with the hand. Off: its blade stays on the elbow's side (the punch: turned with the fist it would cover your view)

const UPPER := 0.300   ## (metres, his own: tools/bodies/player/view.js)
const FORE := 0.310
const SIDEWAYS := 24.0   ## how far a wrist bends toward the thumb or the little finger (degrees); further, and the elbow comes round instead
const FORWARD := 50.0   ## ...and toward the palm or the back of the hand
const TURN_RATE := 45.0   ## how fast the hand turns round a handle to follow the arm (1/s)

@onready var upper: Node3D = $Upper
@onready var fore: Node3D = $Fore
@onready var hands: Node3D = $Hands

var _turn := Vector3.ZERO   ## the way the wrist was last frame (turning hands)
var _poses := {}   ## a pose's name -> its hand (the nodes under Hands: Round is &"round")


func _ready() -> void:
	for h: Node3D in hands.get_children():
		_poses[StringName(String(h.name).to_snake_case())] = h
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for g: Node in find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	WeaponModel.mark_view(self)
	visible = false


## Away (nothing to hold): the next thing starts fresh.
func rest() -> void:
	visible = false
	_turn = Vector3.ZERO


## The hand in `pose` at `grip` (camera space; x = thumb side, y = toward the wrist), `size` times life-size. `turns`:
## it may turn round x. `squeeze`: what it holds is drawn with its own field of view (GunView), so the arm is too.
func reach(grip: Transform3D, pose: StringName, size: float, turns: bool, squeeze: float, delta: float) -> void:
	var hand: Node3D = _hand(pose)
	visible = hand != null
	if hand == null:
		return
	transform = Transform3D(Basis.from_scale(Vector3(squeeze, squeeze, 1.0)), Vector3.ZERO)
	var mid := (hand.get_node("Grip") as Node3D).position
	var x := grip.basis.x.normalized()
	var y := (grip.basis.y - x * grip.basis.y.dot(x)).normalized()
	if turns:
		var elbow := _elbow(grip.origin, size)
		var way := elbow - grip.origin
		var flat := way - x * way.dot(x)
		var sure := clampf(flat.length() / maxf(way.length(), 0.001) * 3.0, 0.0, 1.0)   # (the handle points at the elbow: any way round would do, so it stays as it was)
		var was := _turn - x * _turn.dot(x)
		y = flat.normalized() if flat.length() > 0.001 else y
		if was.length() > 0.05:
			y = was.normalized().slerp(y, (1.0 - exp(-TURN_RATE * delta)) * sure) if was.normalized().dot(y) > -0.999 else y
		y = (y - x * y.dot(x)).normalized()
		_turn = y
	var hx := -x if left else x
	var b := Basis(hx, y, hx.cross(y)).scaled_local(Vector3.ONE * size * hand_size)
	hand.transform = Transform3D(b, grip.origin - b * mid)
	var wrist := hand.position
	var el := wrist + _forearm(_elbow(wrist, size) - wrist, hand.transform.basis.orthonormalized()) * FORE * size
	var top := el + (_shoulder_for(wrist, size) - el).normalized() * UPPER * size
	var bend := (el - (wrist + top) * 0.5)
	if bend.length() < 0.01:
		bend = elbow_way
	fore.transform = limb(el, wrist, hand.transform.basis.z if fore_turns else bend, size)   # (it turns with the hand: its plates on the side of the back of the hand)
	upper.transform = limb(top, el, bend, size)


## The hand in this pose, the others put away (null: this arm has none like that, and says so once).
func _hand(pose: StringName) -> Node3D:
	if not _poses.has(pose):
		push_warning("%s has no hand '%s', so it isn't seen. It has: %s" % [name, pose, ", ".join(_poses.keys().filter(func(p: StringName) -> bool: return _poses[p] != null))])
		_poses[pose] = null
	for p: StringName in _poses:
		if _poses[p] != null:
			(_poses[p] as Node3D).visible = p == pose
	return _poses[pose]


## The way from the wrist to the elbow: `way`, but never further off the hand `h` than a wrist bends.
func _forearm(way: Vector3, h: Basis) -> Vector3:
	way = way.normalized()
	var off := Vector2(way.dot(h.x), way.dot(h.z))
	if off.length() < 0.001:
		return h.y
	var to := off.normalized()
	var most := 1.0 / sqrt(pow(to.x / deg_to_rad(SIDEWAYS), 2.0) + pow(to.y / deg_to_rad(FORWARD), 2.0))
	if acos(clampf(way.dot(h.y), -1.0, 1.0)) <= most:
		return way
	return h.y * cos(most) + (h.x * to.x + h.z * to.y) * sin(most)


## The elbow for a wrist there.
func _elbow(wrist: Vector3, size: float) -> Vector3:
	return bent(_shoulder_for(wrist, size), wrist, UPPER * size, FORE * size, elbow_way)


## The shoulder, pulled along when the hand is further off than the arm is long.
func _shoulder_for(wrist: Vector3, size: float) -> Vector3:
	var far := wrist - shoulder
	var most := (UPPER + FORE) * size * 0.985
	return shoulder if far.length() <= most else wrist - far.normalized() * most


## Where the joint between two bones (`a` and `b` long) is, from `from` to `to`, bending toward `way`.
static func bent(from: Vector3, to: Vector3, a: float, b: float, way: Vector3) -> Vector3:
	var along := to - from
	var d := clampf(along.length(), 0.001, (a + b) * 0.999)
	var w := along.normalized()
	var side := (way - w * way.dot(w)).normalized()
	var c := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	return from + w * a * c + side * a * sqrt(1.0 - c * c)


## A bone from `from` to `to`: down its -Y, its front (-Z) toward `front`.
static func limb(from: Vector3, to: Vector3, front: Vector3, size: float) -> Transform3D:
	var y := (from - to).normalized()
	var z := -(front - y * front.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z).scaled_local(Vector3.ONE * size), from)
