@tool
class_name ArchPiece
extends FieldPiece
## A rib or an arch over a way. You go through along z. Origin: the middle between its feet.

## How wide the way through is.
@export_custom(PROPERTY_HINT_RANGE, "1,60,0.5,or_greater,suffix:m") var width := 8.0:
	set(v):
		width = v
		_changed()
## How high the way through is in the middle.
@export_custom(PROPERTY_HINT_RANGE, "1,60,0.5,or_greater,suffix:m") var height := 7.0:
	set(v):
		height = v
		_changed()
## How thick it is at its feet.
@export_custom(PROPERTY_HINT_RANGE, "0.1,10,0.5,or_greater,suffix:m") var feet := 1.5:
	set(v):
		feet = v
		_changed()
## How thick it is at its top.
@export_custom(PROPERTY_HINT_RANGE, "0.1,10,0.5,or_greater,suffix:m") var top := 0.8:
	set(v):
		top = v
		_changed()
## How deep it is, along the way through.
@export_custom(PROPERTY_HINT_RANGE, "0.1,20,0.5,or_greater,suffix:m") var deep := 1.2:
	set(v):
		deep = v
		_changed()
## 0 = a flat band of stone, 1 = round like a bone.
@export_range(0.0, 1.0, 0.05) var roundness := 0.0:
	set(v):
		roundness = v
		_changed()


func fields() -> Array[Field]:
	return [Field.arch_of(Transform3D(), width, height, feet, top, deep, roundness)]
