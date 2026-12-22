@tool
class_name StairsPiece
extends Piece
## Stairs: `steps` steps rising `height` metres over `depth` metres toward -z, `width` wide.
## Origin: the middle of the bottom of the first step.

## How wide they are.
@export_custom(PROPERTY_HINT_RANGE, "0.5,100,0.5,or_greater,suffix:m") var width := 3.0:
	set(v):
		width = v
		_changed()
## How high they climb.
@export_custom(PROPERTY_HINT_RANGE, "0.5,100,0.5,or_greater,suffix:m") var height := 3.0:
	set(v):
		height = v
		_changed()
## How long they are along the ground.
@export_custom(PROPERTY_HINT_RANGE, "0.5,200,0.5,or_greater,suffix:m") var depth := 6.0:
	set(v):
		depth = v
		_changed()
## How many steps.
@export_range(1, 100) var steps := 10:
	set(v):
		steps = maxi(1, v)
		_changed()


func boxes() -> Array:
	var out: Array = []
	for i in steps:
		var top := height * (i + 1) / steps
		out.append(Piece.box_between(Vector3(-width * 0.5, 0, -depth * (i + 1) / steps), Vector3(width * 0.5, top, -depth * i / steps)))
	return out
