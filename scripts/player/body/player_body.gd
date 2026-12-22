@icon("res://assets/editor_icons/player_part.svg")
class_name PlayerBody
extends Node3D
## What you see of yourself (scenes/player/body/player_body.tscn, on the Player): the arm that holds your weapon, the
## left one that punches and holds the hook, your legs. Looks only: it goes where the weapons, the fist and the hook
## already are, after they moved (docs/design/player_body.md). A weapon is held where its scene has a HandHold named "Hand";
## one without it has no arm.

@export var arms := true   ## you see your own arms: one holds your weapon, the left one punches and holds the hook's launcher. Off: no arm on the sword or the pistol, and the punch is the plain block arm again
@export var legs := false   ## you see your own boots and shins when you look down
@export var legs_in_slide := false   ## your boots are out in front of you while you slide

var lab_section := "Your body"   ## its section in the Lab (F1)
var lab_tab := "Camera & controls"   ## the Lab tab that section sits in

const PUNCH_SIZE := 1.9   ## how big the fist is next to the old block's own growing (1 to 1.4)

@onready var player: Player = get_parent() as Player
@onready var weapon_arm: BodyArm = $WeaponArm
@onready var punch_arm: BodyArm = $PunchArm
@onready var hook_arm: BodyArm = $HookArm
@onready var lower: BodyLegs = $Legs


func _init() -> void:
	add_to_group(LabKnobs.GROUP)
	process_priority = 60   # (after the camera, what's in your hands and the hook's launcher: HookGear is 50)
	process_mode = Node.PROCESS_MODE_ALWAYS   # (the Lab open: a switch shows at once; no time passes)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true   # (like the camera: hanging from the player, the smoothing between his steps moved the arms a second time, and they shook)


func _process(delta: float) -> void:
	if player == null or player.camera == null or player.fist == null:
		return
	if get_tree().paused:
		delta = 0.0
	global_transform = player.camera.global_transform
	_hold_weapon(delta)
	_punch(delta)
	_hold_hook(delta)
	_legs(delta)


func _hold_weapon(delta: float) -> void:
	var by := player.held_handler()
	var hold: HandHold = by.hand_hold() if arms and by != null else null
	if hold == null or not hold.is_visible_in_tree():
		weapon_arm.rest()
		return
	_reach(weapon_arm, hold, by.view_squeeze(), delta)


func _hold_hook(delta: float) -> void:
	var gear := player.grapple.gear if player.grapple != null else null
	if gear == null or not is_instance_valid(gear.launcher):
		hook_arm.rest()
		return
	(gear.launcher.get_node("Fist") as Node3D).visible = not arms   # (its own grey glove)
	var hold := gear.launcher.get_node("Hand") as HandHold
	if not arms or not hold.is_visible_in_tree():
		hook_arm.rest()
		return
	_reach(hook_arm, hold, gear.squeeze, delta)


## An arm to a HandHold, wherever it is now.
func _reach(arm: BodyArm, hold: HandHold, squeeze: float, delta: float) -> void:
	var flat := Transform3D(Basis.from_scale(Vector3(1.0 / squeeze, 1.0 / squeeze, 1.0)), Vector3.ZERO)   # (out of its own field of view)
	var at := flat * global_transform.affine_inverse() * hold.global_transform
	if hold.reverse:
		at.basis = at.basis * Basis(Vector3.UP, PI)
	arm.reach(at, hold.pose, hold.size * at.basis.x.length(), hold.turns, squeeze, delta)


## The fist where the punch is (Fist moves it): it turns over as it goes out. A rip: the hand opens, then holds it.
func _punch(delta: float) -> void:
	var m := player.fist
	m.plain_arm = not arms
	if not arms or not m.arm_out():
		punch_arm.rest()
		return
	var b := m.fist_at()
	var fwd := -b.basis.z.normalized()
	var out := clampf(inverse_lerp(1.0, 1.4, b.basis.x.length()), 0.0, 1.0)
	var thumb := Vector3.UP.rotated(fwd, lerpf(0.1, 1.15, out))
	punch_arm.reach(Transform3D(Basis(thumb, -fwd, thumb.cross(-fwd)), b.origin), &"claw" if m.ripping() else &"fist", PUNCH_SIZE * b.basis.x.length(), false, 1.0, delta)


func _legs(delta: float) -> void:
	var low := rad_to_deg(player.camera.global_rotation.x) - player.camera.fov * 0.5   # (how far down the bottom of your view looks)
	var out := player.sliding and legs_in_slide
	if not (out or (legs and low < -50.0 and not player.sliding) or (legs and player.sliding and low < -70.0)) or player.crawling:
		lower.away()
		return
	lower.follow(player, delta)
