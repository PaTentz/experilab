class_name PlayerBody
extends Node3D
## Who you are, and what you see of yourself (scenes/player/body/player_body.tscn, on the Player): the arm that holds your weapon, the
## left one that punches and holds the hook, your legs. Looks only: it goes where the weapons, the fist and the hook
## already are, after they moved (docs/design/player_body.md). A weapon is held where its scene has a HandHold named "Hand";
## one without it has no arm. A weapon in each hand (Arsenal.two_weapons): the left one is held by the right arm seen in a mirror.

signal became   ## you play another one now (`who`)
signal another_arm   ## you have one arm more to see: the left one for a weapon, made the first time you hold one there

@export_enum("The hunter", "Keres") var who := KERES:   ## who you play: Keres, or the hunter. Your own arms and, in third person, all of you: how they look and move. What you can do is the same
	set(v):
		var was := who
		who = clampi(v, 0, ARMS.size() - 1)
		if who != was and is_node_ready():
			_become()
			became.emit()
@export_range(0.5, 2.5, 0.05) var hand_size := 1.5   ## how big her hands are next to her arms. More = like a cartoon: you see from far what they do, but what she holds looks smaller in them
@export var arms := true   ## you see your own arms: one holds your weapon, the left one punches, and holds the hook's launcher while you use it. Off: no arm on the sword or the pistol, and the punch is the plain block arm again
@export var legs := false   ## you see your own boots and shins when you look down
@export var legs_in_slide := false   ## your boots are out in front of you while you slide

var lab_section := "Your body"   ## its section in the Lab (F1)
var lab_tab := "Camera & controls"   ## the Lab tab that section sits in

## The hunter is in the freezer (the user, 2026-12-25: "i wont be playing him for the time being"): he's kept whole and the tests still run him, but nothing
## in the Lab is about him. false: he's back, Who and all.
const HUNTER_FROZEN := true
const HUNTER := 0
const KERES := 1
const ARMS: Array[String] = ["res://scenes/player/body/arms_hunter.tscn", "res://scenes/player/body/arms_keres.tscn"]   ## (as `who` counts them; the scene has hers already)
const PUNCH_SIZE := 1.9   ## how big the fist is next to the old block's own growing (1 to 1.4)

@onready var player: Player = get_parent() as Player
@onready var lower: BodyLegs = $Legs

var weapon_arm: BodyArm
var left_weapon_arm: BodyArm   ## (two weapons) holds the one in your left hand; made the first time there is one
var punch_arm: BodyArm
var hook_arm: BodyArm


func _init() -> void:
	LabKnobs.join(self)
	process_priority = 60   # (after the camera, what's in your hands and the hook's launcher: HookGear is 50)
	process_mode = Node.PROCESS_MODE_ALWAYS   # (the Lab open: a switch shows at once; no time passes)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true   # (like the camera: hanging from the player, the smoothing between his steps moved the arms a second time, and they shook)


func _ready() -> void:
	_take($Arms)
	if who != KERES:
		_become()


## (Lab) Who you play, and what is only the hunter's: his legs (she has none here).
func lab_leaves_out() -> Array:
	return ["who", "legs", "legs_in_slide"] if HUNTER_FROZEN else []


## (Lab, once he's back) Her hands are the ones that can be bigger, the legs are his.
func lab_needs() -> Dictionary:
	return {} if HUNTER_FROZEN else {"hand_size": {"who": [KERES]}, "legs": {"who": [HUNTER]}, "legs_in_slide": {"who": [HUNTER]}}


## The arms of the one you play now, in the place of the ones before.
func _become() -> void:
	var old := $Arms
	remove_child(old)
	old.queue_free()
	var new := (BackgroundReader.here(ARMS[who]) as PackedScene).instantiate()
	new.name = "Arms"
	add_child(new)
	move_child(new, 0)
	_take(new)


func _take(set_of_arms: Node) -> void:
	weapon_arm = set_of_arms.get_node("WeaponArm")
	punch_arm = set_of_arms.get_node("PunchArm")
	hook_arm = set_of_arms.get_node("HookArm")
	left_weapon_arm = null   # (it hung on the arms before)


## The arm that holds a weapon, the other way round: what it holds is drawn like that too (Sword, GunView).
func _make_left_weapon_arm() -> void:
	var mirror := Node3D.new()
	mirror.name = "Mirror"
	mirror.transform = MirroredMesh.MIRROR
	weapon_arm.get_parent().add_child(mirror)
	left_weapon_arm = (BackgroundReader.here(weapon_arm.scene_file_path) as PackedScene).instantiate()
	left_weapon_arm.name = "LeftWeaponArm"
	MirroredMesh.set_right(left_weapon_arm)
	mirror.add_child(left_weapon_arm)   # (last: as it's added it marks all its meshes as drawn in front of the world)
	another_arm.emit()


func _process(delta: float) -> void:
	if player == null or player.camera == null or player.fist == null:
		return
	if get_tree().paused:
		delta = 0.0
	global_transform = player.camera.global_transform
	if who == KERES:
		for arm: BodyArm in [weapon_arm, left_weapon_arm, punch_arm, hook_arm]:
			if arm != null:
				arm.hand_size = hand_size
	_hold_weapon(delta)
	_punch(delta)
	_hold_hook(delta)
	_legs(delta)


func _hold_weapon(delta: float) -> void:
	var right := false
	var left := false
	for by in player.hands():
		var hold: HandHold = by.hand_hold() if arms else null
		if hold == null or not hold.is_visible_in_tree():
			continue
		if not by.in_left():
			right = true
			_reach(weapon_arm, hold, by.view_squeeze(), delta)
			continue
		left = true
		if left_weapon_arm == null:
			_make_left_weapon_arm()
		_reach(left_weapon_arm, hold, by.view_squeeze(), delta, MirroredMesh.MIRROR)
	if not right:
		weapon_arm.rest()
	if not left and left_weapon_arm != null:
		left_weapon_arm.rest()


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


## An arm to a HandHold, wherever it is now. `mirror`: the arm hangs in it, and so does what it holds.
func _reach(arm: BodyArm, hold: HandHold, squeeze: float, delta: float, mirror := Transform3D.IDENTITY) -> void:
	var flat := Transform3D(Basis.from_scale(Vector3(1.0 / squeeze, 1.0 / squeeze, 1.0)), Vector3.ZERO)   # (out of its own field of view)
	var at := mirror * flat * global_transform.affine_inverse() * hold.global_transform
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
	var out := clampf(inverse_lerp(1.0, 1.4, b.basis.x.length()), 0.0, 1.5)
	var thumb := Vector3.UP.rotated(fwd, lerpf(0.1, 1.15, out))
	punch_arm.reach(Transform3D(Basis(thumb, -fwd, thumb.cross(-fwd)), b.origin), &"claw" if m.ripping() else &"fist", PUNCH_SIZE * b.basis.x.length(), false, 1.0, delta)


func _legs(delta: float) -> void:
	var low := rad_to_deg(player.camera.global_rotation.x) - player.camera.fov * 0.5   # (how far down the bottom of your view looks)
	var out := player.sliding and legs_in_slide
	if not (out or (legs and low < -50.0 and not player.sliding) or (legs and player.sliding and low < -70.0)) or player.crawling or who != HUNTER:
		lower.away()
		return
	lower.follow(player, delta)
