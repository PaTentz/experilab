class_name FriendTarget
extends StaticBody3D
## Online, on the game that runs the place: what the enemies and bosses see of a friend. It
## stands where the friend's figure is (it's a child of their RemotePlayer), on the player's
## physics layer so sight checks find it, and answers everything a boss asks a player: where,
## how fast, on the floor, crouching, where they look (camera), what's in their hands and
## when they last punched, slashed or fired (sword, melee, gun), and the same signals (dashed,
## landed, slammed). Hits and shoves land here and go to the friend's game (Net), which takes
## them like any hit: dodges, the guard and i-frames count there.
## A new boss that asks a player something new: add it here too (the look test fights a
## stand-in with every boss and fails on anything it can't answer).

signal dashed
signal landed(fall_speed: float)
signal slammed(fall_speed: float)

var friend: RemotePlayer
var health := 100.0          ## (unknown here: their game keeps it)
var max_health := 100.0
var grapple = null           ## (their rope isn't here: enemies that grab ropes leave them be)
var souls_rules := false     ## (their game keeps its own fight rules)
var gravity := 24.0          ## (the player's default: what a boss's throw arcs use)
var camera: Node3D           ## where they look from, turned the way they look
var sword := FriendSword.new()
var melee := FriendMelee.new()
var gun := FriendGun.new()
var arsenal := FriendArsenal.new()   ## what they hold (Player.arsenal's shape: weapon, def())
var slam := FriendSlam.new()

var _was_dash := false
var _was_floor := true
var _fall := 0.0
var _shoved_at := -1000


## ... their slam: when it last landed (bosses tell a slam hit from a shot by the frame).
## Mid-dive is on their game, so here it never reads as diving.
class FriendSlam:
	var last_slam_frame := -1
	func active() -> bool:
		return false


## What a boss asks about the sword in a friend's hands.
class FriendSword:
	signal swung(step: int, power: float)
	var held := false
	var since_swing := 99.0
	var arc := 0.3
	var speed := 0.0
	func in_hand() -> bool:
		return held
	func recent_speed() -> float:
		return speed
	func power_at(_speed: float) -> float:
		return 1.0
	func glow_color(_p := -1.0) -> Color:
		return Color(0.4, 0.95, 1.0)


## ... their fists.
class FriendMelee:
	signal punched
	var enabled := true
	var since_punch := 99.0
	var cone := 0.55


## ... their gun (when it fires).
class FriendGun:
	signal fired


## ... what they hold (-1: their hands are empty).
class FriendArsenal:
	var weapon := 0
	func def() -> WeaponDef:
		return Weapons.def(weapon) if weapon >= 0 else null


func _ready() -> void:
	collision_layer = 4   # the player's layer: enemies' line of sight looks for it
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = RemotePlayer.HEIGHT
	shape.shape = cap
	shape.position.y = RemotePlayer.HEIGHT * 0.5
	add_child(shape)
	camera = Node3D.new()
	camera.name = "Eye"
	camera.position.y = RemotePlayer.HEIGHT * 0.9
	add_child(camera)
	add_to_group("friend_targets")
	Players.add_stand_in(self)


func _exit_tree() -> void:
	Players.remove_stand_in(self)


var velocity: Vector3:   ## (setting it, like a boss does to your player, throws them: at most 10 a second)
	get:
		return friend._vel if is_instance_valid(friend) else Vector3.ZERO
	set(v):
		var now := Time.get_ticks_msec()
		if now - _shoved_at >= 100 and v.is_finite() and is_instance_valid(friend) and v.distance_to(friend._vel) > 0.5:
			_shoved_at = now
			launch(v)


var crouching: bool:
	get:
		return is_instance_valid(friend) and friend.flags & RemotePlayer.F_LOW != 0


func is_on_floor() -> bool:
	return is_instance_valid(friend) and friend.flags & RemotePlayer.F_FLOOR != 0


## Down in the fight (NetDown): bosses leave them be while anyone else is standing.
func is_down() -> bool:
	return is_instance_valid(friend) and friend.flags2 & RemotePlayer.G_DOWN != 0


func is_using_item() -> bool:   ## drinking a heal (their game says so: the item byte)
	return is_instance_valid(friend) and friend.using_item != &""


## Standing on the boss (ARGOSY's deck), on their screen.
func stands_on_boss() -> bool:
	return is_instance_valid(friend) and friend.flags2 & RemotePlayer.G_ON_BOSS != 0


## Their grapple is hooked into the boss.
func roped_to_boss() -> bool:
	return is_instance_valid(friend) and friend.flags2 & RemotePlayer.G_ROPE_BOSS != 0


## (A player's slide collisions: a friend's aren't here.)
func get_slide_collision_count() -> int:
	return 0



func _physics_process(delta: float) -> void:
	sword.since_swing += delta
	melee.since_punch += delta
	if not is_instance_valid(friend):
		return
	camera.global_basis = Basis.from_euler(Vector3(friend._pitch, friend._root.rotation.y, 0.0))
	sword.held = Weapons.def(friend.weapon) != null and Weapons.def(friend.weapon).is_close()   # (a close weapon out: what bosses read as "the sword")
	sword.speed = friend._vel.length()
	arsenal.weapon = friend.weapon
	var dash := friend.flags & RemotePlayer.F_DASH != 0
	if dash and not _was_dash:
		dashed.emit()
	_was_dash = dash
	var on_floor := is_on_floor()
	if not on_floor:
		_fall = maxf(_fall, -friend._vel.y)
	elif not _was_floor:
		landed.emit(_fall)
		_fall = 0.0
	_was_floor = on_floor


## A move their game made (their figure got it from Net): bosses see it like a player's.
func act(kind: String, power := 1.0, step := 0) -> void:
	match kind:
		"swing":
			sword.since_swing = 0.0
			sword.swung.emit(step, power)
		"punch":
			melee.since_punch = 0.0
			melee.punched.emit()
		"kick":   # (a shot)
			gun.fired.emit()
		"slam":
			slam.last_slam_frame = Engine.get_physics_frames()
			slammed.emit(20.0)


## An enemy hit them (charger, sniper, shot...).
func take_hit(amount: float, from_dir: Vector3, source := "unknown") -> void:
	if is_instance_valid(friend):
		Net.enemy_hit(friend.peer_id, amount, from_dir, source)


## A blast that shoves them as well as hurting them (the shove only if the hit lands).
func take_hit_and_launch(amount: float, from_dir: Vector3, source: String, launch: Vector3) -> void:
	if is_instance_valid(friend):
		Net.enemy_hit(friend.peer_id, amount, from_dir, source, launch)


## A boss throws them (no damage): their game sets their speed to this.
func launch(v: Vector3) -> void:
	if is_instance_valid(friend):
		Net.enemy_hit(friend.peer_id, 0.0, Vector3.ZERO, "shove", v)
