class_name BladeCut
extends RefCounted
## The cut a blade is making, carried by its hit (Strike.cut, then HitInfo.cut): if the hit kills, the
## body comes apart along it (Fx.cut_apart). Any weapon that slices can give its hits one.

var plane: Plane          ## the flat the blade moves in (world)
var travel: Vector3       ## the way the blade goes through it (world, along the plane)
var color: Color          ## the blade's glow at that moment
var together: Together    ## what it kills stays standing until this opens, then all of it comes apart at once (null: right away)
var by_bullet := false    ## half a bullet makes it (CutBullet), not the blade itself: what it kills comes apart, but it wounds like a bullet


## Everything one move kills, waiting to come apart together.
class Together:
	signal opened
	var open := false

	func now() -> void:
		if not open:
			open = true
			opened.emit()


## `at`: a point the blade passes through; `normal`: across its swing; `travel_`: the way it goes.
static func make(at: Vector3, normal: Vector3, travel_: Vector3, color_: Color) -> BladeCut:
	var c := BladeCut.new()
	var n := normal.normalized()
	if n.y < 0.0:   # (its upper side is always the same one)
		n = -n
	c.plane = Plane(n, at)
	c.travel = c.plane.normal.cross(travel_).cross(c.plane.normal).normalized()
	c.color = color_
	return c
