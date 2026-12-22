@tool
class_name FencePiece
extends Piece
## A picket fence: a run of thin boards with two rails, along its x (turn it to point it).
## Origin: the middle of its bottom. Solid as one plain slab (you can't squeeze between the
## boards; you can jump it if it's low).

## How long it runs.
@export_custom(PROPERTY_HINT_RANGE, "0.2,200,0.5,or_greater,suffix:m") var length := 4.0:
	set(v):
		length = v
		_changed()
## How tall its boards are.
@export_custom(PROPERTY_HINT_RANGE, "0.2,10,0.05,or_greater,suffix:m") var height := 1.0:
	set(v):
		height = v
		_changed()
## How far apart the boards are (from the middle of one to the next).
@export_custom(PROPERTY_HINT_RANGE, "0.1,2,0.01,or_greater,suffix:m") var spacing := 0.22:
	set(v):
		spacing = v
		_changed()


func shapes() -> Array:
	var out: Array = []
	var ph := maxf(height - 0.05, 0.05)
	var board := Piece.box_mesh(Vector3(0.09, ph, 0.04))
	var n := maxi(int(length / maxf(spacing, 0.05)), 1)
	for i in n + 1:
		out.append({"xf": Transform3D(Basis(), Vector3(-length * 0.5 + length * i / n, ph * 0.5, 0)), "mesh": board})
	var rail := Piece.box_mesh(Vector3(length, 0.07, 0.03))
	for y: float in [0.3, 0.72]:
		out.append({"xf": Transform3D(Basis(), Vector3(0, height * y, 0)), "mesh": rail})
	var slab := BoxShape3D.new()
	slab.size = Vector3(length, height, 0.12)
	out.append({"xf": Transform3D(Basis(), Vector3(0, height * 0.5, 0)), "shape": slab})
	return out
