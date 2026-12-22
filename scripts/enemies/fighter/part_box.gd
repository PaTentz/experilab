class_name PartBox
extends StaticBody3D
## A body part's shape for your shots (BodyPart builds it): only gun rays look for its layer,
## nothing walks into it, so an arm or a tail sticking out of the body can be shot. A shot
## that finds it hands the hit to the fighter, which picks the part by where it landed.

const LAYER := 64   ## physics layer value of kit body parts: only shots look for it

var fighter: Node   ## (the Fighter it belongs to)


func receive_hit(hit: HitInfo) -> HitResult:
	return fighter.receive_hit(hit) if is_instance_valid(fighter) else HitResult.new()


func take_hit(amount: float, at: Vector3) -> HitResult:
	return fighter.take_hit(amount, at) if is_instance_valid(fighter) else HitResult.new()


## What a shot that went through it shouldn't hit again: its fighter (body and every part).
func also_skip() -> Array[RID]:
	return fighter.shot_skips() if is_instance_valid(fighter) and fighter.has_method("shot_skips") else []
