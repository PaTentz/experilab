@tool
class_name ButtressPiece
extends FieldPiece
## A support that swells out of the wall behind it, toward -z. Origin: the middle of its foot, on the wall.

## How wide it is at its foot.
@export_custom(PROPERTY_HINT_RANGE, "0.5,30,0.5,or_greater,suffix:m") var width := 3.0:
	set(v):
		width = v
		_changed()
## How high it goes.
@export_custom(PROPERTY_HINT_RANGE, "1,100,0.5,or_greater,suffix:m") var height := 10.0:
	set(v):
		height = v
		_changed()
## How far it comes out of the wall at its foot.
@export_custom(PROPERTY_HINT_RANGE, "0.1,20,0.5,or_greater,suffix:m") var bottom := 3.0:
	set(v):
		bottom = v
		_changed()
## How far it still comes out at its top.
@export_custom(PROPERTY_HINT_RANGE, "0,20,0.5,or_greater,suffix:m") var top := 0.5:
	set(v):
		top = v
		_changed()


func fields() -> Array[Field]:
	return [Field.buttress_of(Transform3D(), width, height, bottom, top)]
