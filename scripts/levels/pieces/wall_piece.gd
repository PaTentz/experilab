@tool
class_name WallPiece
extends Piece
## A wall with openings (doors, windows, a vent). Origin: middle of its bottom; it runs along
## x. Openings are rectangles on its face: x from its middle, y up from its bottom, in metres.

## How long it runs.
@export_custom(PROPERTY_HINT_RANGE, "0.1,400,0.5,or_greater,suffix:m") var length := 10.0:
	set(v):
		length = v
		_changed()
## How tall it is.
@export_custom(PROPERTY_HINT_RANGE, "0.1,200,0.5,or_greater,suffix:m") var height := 4.0:
	set(v):
		height = v
		_changed()
## How thick it is.
@export_custom(PROPERTY_HINT_RANGE, "0.1,20,0.5,or_greater,suffix:m") var thickness := 1.0:
	set(v):
		thickness = v
		_changed()
## Its doors and windows: x of a side and y of its bottom, then how wide and how high. A door starts at y 0.
@export var openings: Array[Rect2] = []:
	set(v):
		openings = v
		_changed()


func boxes() -> Array:
	var face := Rect2(-length * 0.5, 0, length, height)
	var out: Array = []
	for r: Rect2 in rects_minus(face, openings):
		out.append(Piece.box_between(Vector3(r.position.x, r.position.y, -thickness * 0.5), Vector3(r.end.x, r.end.y, thickness * 0.5)))
	return out
