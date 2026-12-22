@tool
class_name SlabPiece
extends Piece
## A floor or a roof with holes in it (a pit, a skylight, a sewer hole). Origin: middle of its
## bottom. Holes are rectangles on its top, x/z in metres from its middle (they may overlap
## each other or the edge).

## How big it is: along x, how thick, along z.
@export_custom(PROPERTY_HINT_RANGE, "0.1,400,0.5,or_greater,suffix:m") var size := Vector3(10, 1, 10):
	set(v):
		size = v
		_changed()
## Its holes: x and z of a corner, then how big, in metres from its middle.
@export var holes: Array[Rect2] = []:
	set(v):
		holes = v
		_changed()


func boxes() -> Array:
	var area := Rect2(-size.x * 0.5, -size.z * 0.5, size.x, size.z)
	var out: Array = []
	for r: Rect2 in rects_minus(area, holes):
		out.append(Piece.box_between(Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, size.y, r.end.y)))
	return out
