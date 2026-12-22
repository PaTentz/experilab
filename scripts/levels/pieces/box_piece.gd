@tool
class_name BoxPiece
extends Piece
## A box: a block, a platform, a pillar, a beam (turn it), a post. Origin: middle of its bottom.

## How big it is: along x, up, along z.
@export_custom(PROPERTY_HINT_RANGE, "0.1,400,0.5,or_greater,suffix:m") var size := Vector3(4, 1, 4):
	set(v):
		size = v
		_changed()


func boxes() -> Array:
	return [[Transform3D(Basis(), Vector3(0, size.y * 0.5, 0)), size]]
