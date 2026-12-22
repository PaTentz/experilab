@tool
class_name RampPiece
extends Piece
## A ramp: a slope you walk or slide up. Its low end is at its origin, it rises `rise` metres
## over `run` metres toward -z (the way the node faces), `width` wide.

## How wide it is.
@export_custom(PROPERTY_HINT_RANGE, "0.5,100,0.5,or_greater,suffix:m") var width := 4.0:
	set(v):
		width = v
		_changed()
## How high it climbs.
@export_custom(PROPERTY_HINT_RANGE, "0,100,0.5,or_greater,suffix:m") var rise := 3.0:
	set(v):
		rise = v
		_changed()
## How long it is along the ground. Longer = gentler; over 50 degrees you can't walk up it.
@export_custom(PROPERTY_HINT_RANGE, "0.5,200,0.5,or_greater,suffix:m") var run := 8.0:
	set(v):
		run = v
		_changed()
## How thick the slope is.
@export_custom(PROPERTY_HINT_RANGE, "0.1,5,0.05,or_greater,suffix:m") var thickness := 0.5:
	set(v):
		thickness = v
		_changed()


func boxes() -> Array:
	var a := Vector3.ZERO
	var b := Vector3(0, rise, -run)
	var fwd := (b - a).normalized()
	var side := fwd.cross(Vector3.UP).normalized()
	var up := side.cross(fwd).normalized()
	return [[Transform3D(Basis(side, up, -fwd), (a + b) * 0.5 - up * thickness * 0.5), Vector3(width, thickness, (b - a).length())]]
