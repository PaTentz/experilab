class_name BladePose
extends RefCounted
## One way of holding the blade: where the hand is, the way the blade points from it, the way its edge faces. Camera
## space, metres: -Z is forward, +X right, +Y up. SwordPath works them out, SwordView draws them.

var hand := Vector3.ZERO
var dir := Vector3.UP
var edge := Vector3.ZERO   ## (needs no length, nor to be square to the blade)


func _init(hand_: Vector3, dir_: Vector3, edge_ := Vector3.ZERO) -> void:
	hand = hand_
	dir = dir_
	edge = edge_


func transform() -> Transform3D:
	return Transform3D(edge_on(dir, edge), hand)


## The spot this far along the blade.
func point(metres: float) -> Vector3:
	return hand + dir * metres


## A blade along `dir`, its edge leading along `way`.
static func edge_on(dir_: Vector3, way: Vector3) -> Basis:
	var y := dir_.normalized()
	var x := way - y * way.dot(y)
	if x.length() < 0.001:
		x = Vector3.RIGHT - y * y.x
	x = x.normalized()
	return Basis(x, y, x.cross(y))


## A blade held as `b`, pointed along `dir_` the short way, not rolled on its own length.
static func pointed(b: Basis, dir_: Vector3) -> Basis:
	var y := b.y.normalized()
	var d := dir_.normalized()
	if y.dot(d) < -0.999:
		return Basis(b.x.normalized(), PI) * b
	return (Basis(Quaternion(y, d)) * b).orthonormalized()
