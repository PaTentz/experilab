class_name TriplineBox
extends StaticBody3D
## What your shots find of a thread (Tripline): thicker than it looks, on the layer only shots look for.

var line: Tripline


func receive_hit(hit: HitInfo) -> HitResult:
	return line.receive_hit(hit)


func take_hit(amount: float, at: Vector3) -> HitResult:
	return line.take_hit(amount, at)
