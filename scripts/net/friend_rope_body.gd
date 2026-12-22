class_name FriendRopeBody
extends AnimatableBody3D
## A friend's body for your grappling hook (RemotePlayer builds it): a player-sized capsule on
## its own layer (Layers.FRIEND_ROPE) that only the hook looks for. Nothing walks into it
## and no weapon sees it, so you can hook friends whether or not friendly fire is on.
## What the rope does with them is decided by your grapple (Grapple.friend_mode); see NetRope for the
## friend's side.

var friend: RemotePlayer


## Their body, feet to head (how close you've got when the rope brings you to them).
func get_hit_capsule() -> Array:
	return friend.get_hit_capsule() if is_instance_valid(friend) else [global_position, global_position, 0.4]
