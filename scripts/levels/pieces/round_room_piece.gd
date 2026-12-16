@tool
class_name RoundRoomPiece
extends FieldPiece
## A round room to carve: a flat floor, straight walls, a dome. Origin: the middle of its floor.

## From the middle of the room to its wall.
@export_custom(PROPERTY_HINT_RANGE, "0.5,60,0.5,or_greater,suffix:m") var radius := 8.0:
	set(v):
		radius = v
		_changed()
## How high the walls go straight up before the dome starts.
@export_custom(PROPERTY_HINT_RANGE, "0,100,0.5,or_greater,suffix:m") var walls := 4.0:
	set(v):
		walls = v
		_changed()
## How high the dome is over the walls. The same as the radius = half a ball.
@export_custom(PROPERTY_HINT_RANGE, "0,60,0.5,or_greater,suffix:m") var dome := 6.0:
	set(v):
		dome = v
		_changed()


func fields() -> Array[Field]:
	return [Field.vault_of(Transform3D(), radius, walls, dome)]
