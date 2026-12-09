class_name FriendRopeBody
extends AnimatableBody3D
## A friend's body for your grappling hook (RemotePlayer builds it): a player-sized capsule on
## its own layer (RemotePlayer.HOOK_LAYER) that only the hook looks for. Nothing walks into it
## and no weapon sees it, so you can hook friends whether or not friendly fire is on.
## While your rope is on it, it answers the grapple the way DROMO does: a friend running fast
## tows you (tows / tow_quality / tow_bonus), and you arrive braked beside them, not inside them.
## What the rope does is decided by your grapple (Grapple.friend_mode); see NetRope for the
## friend's side.

var friend: RemotePlayer


## Your rope is on this friend and they're running: you trail behind them (Grapple: towing).
func tows() -> bool:
	var g := _your_hook()
	return g != null and g.friend_mode == "tow"


## While it tows, the rope doesn't reel you in to them.
func holds_rope() -> bool:
	return tows()


## 0..1: how built-up letting go of the tow is now.
func tow_quality() -> float:
	var g := _your_hook()
	return g.tow_quality() if g != null else 0.0


func tow_bonus() -> float:
	var g := _your_hook()
	return g.friend_tow_boost if g != null else 0.0


## Their body, feet to head (how close you've got when the rope brings you to them).
func get_hit_capsule() -> Array:
	return friend.get_hit_capsule() if is_instance_valid(friend) else [global_position, global_position, 0.4]


func _your_hook() -> Grapple:
	var p := Players.local()
	if p == null or p.grapple == null or p.grapple.hooked_thing() != self:
		return null
	return p.grapple
