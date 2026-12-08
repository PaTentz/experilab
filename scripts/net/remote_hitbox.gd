class_name RemoteHitbox
extends StaticBody3D
## A friend's body for your gun's rays (RemotePlayer builds it). A bullet that finds it hands
## the hit to the friend, whose game takes it.

var friend: RemotePlayer


func take_hit(amount: float, at: Vector3) -> HitResult:
	return friend.take_hit(amount, at) if is_instance_valid(friend) else HitResult.new()
