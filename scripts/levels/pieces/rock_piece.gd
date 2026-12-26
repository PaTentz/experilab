@tool
class_name RockPiece
extends Piece
## A rock: one of the carved ones (assets/models/park/rocks_*.res; tools/park/rocks.js carves them). Its origin is where it comes out of flat ground; it goes on under that, so it
## can be sunk into a slope. Its face is toward -z: turn it with the node's rotation. You can stand on it and hook it like anything solid.

## Which rock.
@export var model: Mesh:
	set(v):
		model = v
		_changed()
## How big: 1 = as it was carved, 2 = twice that.
@export_range(0.2, 4.0, 0.05, "or_greater") var size := 1.0:
	set(v):
		size = v
		_changed()


func shapes() -> Array:
	if model == null:
		return []
	var out: Array = [{"xf": Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO), "mesh": model}]
	if Engine.is_editor_hint():   # (there it's only drawn: what's solid would lie over it as a pale shell)
		return out
	for points: PackedVector3Array in model.get_meta(&"solids", []):
		var hull := ConvexPolygonShape3D.new()
		hull.points = Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO) * points
		out.append({"xf": Transform3D(), "shape": hull})
	return out


## Is this spot (world; its height doesn't matter) in it, about? (Scatter: no grass comes out of a rock.)
func covers(p: Vector3) -> bool:
	if model == null:
		return false
	var box := model.get_aabb()
	var l := global_transform.affine_inverse() * p / size - box.get_center()
	return Vector2(l.x / box.size.x, l.z / box.size.z).length() < 0.4


func _get_configuration_warnings() -> PackedStringArray:
	var out := super()
	if model == null:
		out.append("Choose its Model: one of assets/models/park/rocks_*.res.")
	if is_melted_in():
		out.append("A Whole can't melt it in: put it beside the Whole, not under it.")
	return out
