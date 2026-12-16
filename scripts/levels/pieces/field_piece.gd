@tool
class_name FieldPiece
extends Piece
## A piece that's round in ways boxes aren't (a tunnel, a round room, a rib, a buttress): it only says its
## fields(), and is drawn and made solid from those. Meant for a Whole; it works on its own too (a tunnel or
## a room is then a solid block of that shape: they're made to be carved).

var _made: ArrayMesh


func _changed() -> void:
	_made = null
	super._changed()


func shapes() -> Array:
	var f := fields()
	if f.is_empty():
		return []
	if _made == null:
		for x in f:
			x.blend = 0.0
		_made = Whole.mesh_of(f, clampf(f[0].box.get_longest_axis_size() / 40.0, 0.2, 1.0))
	if _made.get_surface_count() == 0:
		return []
	return [{"xf": Transform3D(), "mesh": _made, "shape": _made.create_trimesh_shape()}]
