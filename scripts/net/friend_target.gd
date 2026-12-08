class_name FriendTarget
extends StaticBody3D
## Online, on the host: what the enemies see of a friend. It stands where the friend's
## figure is (it's a child of their RemotePlayer), on the player's physics layer so the
## enemies' sight checks find it, and answers what enemies ask a player (where, how fast,
## on the floor). Hits land here and go to the friend's game (Net), which takes them like
## any hit: dodges, the guard and i-frames count there.

var friend: RemotePlayer
var health := 100.0          ## (unknown here: their game keeps it)
var grapple = null           ## (their rope isn't here: enemies that grab ropes leave them be)
var last_slam_frame := -1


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
	add_to_group("friend_targets")
	Players.add_stand_in(self)


func _exit_tree() -> void:
	Players.remove_stand_in(self)


var velocity: Vector3:
	get:
		return friend._vel if is_instance_valid(friend) else Vector3.ZERO


func is_on_floor() -> bool:
	return is_instance_valid(friend) and friend.flags & RemotePlayer.F_FLOOR != 0


## An enemy hit them (charger, sniper, shot...).
func take_hit(amount: float, from_dir: Vector3, source := "unknown") -> void:
	if is_instance_valid(friend):
		Net.enemy_hit(friend.peer_id, amount, from_dir, source)


## A blast that shoves them as well as hurting them (the shove only if the hit lands).
func take_hit_and_launch(amount: float, from_dir: Vector3, source: String, launch: Vector3) -> void:
	if is_instance_valid(friend):
		Net.enemy_hit(friend.peer_id, amount, from_dir, source, launch)
