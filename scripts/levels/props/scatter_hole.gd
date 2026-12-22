@tool
@icon("res://assets/editor_icons/decor.svg")
class_name ScatterHole
extends Node3D
## Keeps part of a Scatter clear (put it under the Scatter): a circle (radius) or, with radius
## 0, a rectangle (size, x and z, turned with the node). Shown in the editor as a pale red patch.

## The clear circle's radius. 0 = a rectangle instead (size).
@export_custom(PROPERTY_HINT_RANGE, "0,200,0.5,or_greater,suffix:m") var radius := 2.0:
	set(v):
		radius = v
		_changed()
## The clear rectangle (x, z), when radius is 0.
@export_custom(PROPERTY_HINT_NONE, "suffix:m") var size := Vector2(4, 4):
	set(v):
		size = v
		_changed()

var _look: MeshInstance3D


func covers(p: Vector3) -> bool:
	var l := global_transform.affine_inverse() * p
	if radius > 0.0:
		return Vector2(l.x, l.z).length() < radius
	return absf(l.x) < size.x * 0.5 and absf(l.z) < size.y * 0.5


func _get_configuration_warnings() -> PackedStringArray:
	return PackedStringArray(["It only does something under a Scatter (grass, flowers)."]) if owner != null and not get_parent() is Scatter else PackedStringArray()


func _ready() -> void:
	set_notify_transform(true)
	_draw_look()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and Engine.is_editor_hint():
		_tell_scatter()


func _changed() -> void:
	if is_inside_tree():
		_draw_look()
		_tell_scatter()


func _tell_scatter() -> void:
	if get_parent() is Scatter:
		(get_parent() as Scatter)._changed()


func _draw_look() -> void:
	if not Engine.is_editor_hint():
		return
	if _look != null:
		_look.queue_free()
	_look = MeshInstance3D.new()
	if radius > 0.0:
		var c := CylinderMesh.new()
		c.top_radius = radius
		c.bottom_radius = radius
		c.height = 0.03
		_look.mesh = c
	else:
		_look.mesh = Piece.box_mesh(Vector3(size.x, 0.03, size.y))
	_look.material_override = EditorView.see_through(Color(1, 0.3, 0.3, 0.25))
	_look.position.y = 0.03
	add_child(_look, false, Node.INTERNAL_MODE_BACK)
