@tool
class_name TunnelPiece
extends FieldPiece
## A passage to carve: a flat floor you run on, straight walls, a round top. From its origin to `to`, bending
## by `bend` on the way. Origin: the middle of its floor where it starts.

## How wide its floor is.
@export_custom(PROPERTY_HINT_RANGE, "1,40,0.5,or_greater,suffix:m") var width := 6.0:
	set(v):
		width = v
		_changed()
## How high the walls go straight up before the top rounds over.
@export_custom(PROPERTY_HINT_RANGE, "0,40,0.5,or_greater,suffix:m") var walls := 3.0:
	set(v):
		walls = v
		_changed()
## How high the round top is over the walls.
@export_custom(PROPERTY_HINT_RANGE, "0,30,0.5,or_greater,suffix:m") var dome := 3.0:
	set(v):
		dome = v
		_changed()
## Where it ends, seen from where it starts, metres (up or down = it climbs or drops).
@export var to := Vector3(0, 0, -12):
	set(v):
		to = v
		_changed()
## How far its middle is pulled aside, metres: a curve. 0 = straight.
@export var bend := Vector3.ZERO:
	set(v):
		bend = v
		_changed()


func fields() -> Array[Field]:
	var along := PackedVector3Array()
	var mid := to * 0.5 + bend
	var n := 1 if bend.length() < 0.05 else 10
	for i in n + 1:
		var t := float(i) / n
		along.append((Vector3.ZERO.lerp(mid, t)).lerp(mid.lerp(to, t), t))
	return [Field.tube_of(Transform3D(), along, width, walls, dome)]
