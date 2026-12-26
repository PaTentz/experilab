@tool
class_name CityCover
extends Node3D
## A new skin for the level's plain blocks (docs/design/vertigo_look.md): every box of the level inside this
## node's area that's made of `instead_of` is drawn with `material`. Only the look: the blocks stay as
## solid, as big and where they were. Put it under a CityLook, whose switch brings the squares back.
## Origin: the middle of the area's bottom. In the editor its area is a faint box; the skin itself shows
## in the game.
##
## What it draws knows its own block, so a look can fit it (a door in the middle, a trim on the edges):
## UV = metres from the middle of a face's bottom edge (a top: from its middle), UV2 = the face's size,
## colour = red: which block (by chance), green: which face (SIDES / 10).

const SIDES: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.UP, Vector3.DOWN]

const OUTLINE := Color(0.55, 0.85, 1.0, 0.3)   ## (VERTIGO has over a hundred of these: faint, or you see nothing else)

@export var size := Vector3(10, 10, 10):   ## the area it covers (metres)
	set(v):
		size = v
		_preview()
## Only blocks made of this. Empty: all of them.
@export var instead_of: Surface
@export var material: Material:   ## what they're drawn with
	set(v):
		material = v
		update_configuration_warnings()
## A second look over the same faces (the glass between a window's irons). Empty: none.
@export var over: Material
## On: a block that sticks out of the area (the street, a long wall) is only covered inside it. Off: a
## block counts when its middle is in the area, and is covered whole.
@export var cut := false
## The faces are cut into squares this big (metres), for a look that moves them. 0 = not cut.
@export_range(0.0, 4.0, 0.1) var fine := 0.0
@export var shadows := true   ## it throws a shadow

var covered := 0   ## how many blocks it covers (tests)
var _outline: MeshInstance3D


func _get_configuration_warnings() -> PackedStringArray:
	var out := PackedStringArray()
	if material == null:
		out.append("It has no material: the blocks it covers would be drawn plain white.")
	if not basis.is_equal_approx(Basis()):
		out.append("It's turned or scaled, and its area isn't: set Size, and leave its rotation at 0.")
	var up := get_parent()
	while up != null and not up is CityLook:
		if up is Level:
			out.append("It covers nothing: put it under a CityLook.")
			break
		up = up.get_parent()
	return out


func _ready() -> void:
	if Engine.is_editor_hint():
		set_notify_local_transform(true)
		_preview()


func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED and Engine.is_editor_hint():
		update_configuration_warnings()


# In the editor: its area, as a faint box of lines.
func _preview() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _outline != null:
		_outline.queue_free()
	var half := Vector3(size.x, 0.0, size.z) * 0.5
	_outline = EditorView.lines(EditorView.box(-half, half + Vector3.UP * size.y), OUTLINE)
	add_child(_outline, false, Node.INTERNAL_MODE_BACK)


## Its area, in the level.
func area(level: Node3D) -> AABB:
	var at := level.global_transform.affine_inverse() * global_position
	return AABB(at - Vector3(size.x * 0.5, 0.0, size.z * 0.5), size)


## The faces of one box as a mesh (see the top: what its UVs and colour say).
static func add_box(arrays: Dictionary, xf: Transform3D, box: Vector3, chance: float, squares := 0.0) -> void:
	var at: PackedVector3Array = arrays.at   # (asked for once: VERTIGO has over 500 of these boxes)
	var normals: PackedVector3Array = arrays.normal
	var tangents: PackedFloat32Array = arrays.tangent
	var uvs: PackedVector2Array = arrays.uv
	var uvs2: PackedVector2Array = arrays.uv2
	var colours: PackedColorArray = arrays.colour
	var faces: PackedInt32Array = arrays.index
	for i in SIDES.size():
		var n := SIDES[i]
		var u := Vector3.UP.cross(n) if i < 4 else Vector3.RIGHT
		var v := Vector3.UP if i < 4 else (Vector3.FORWARD if i == 4 else Vector3.BACK)
		var w := absf(u.dot(box))
		var h := absf(v.dot(box))
		var mid := n * absf(n.dot(box)) * 0.5
		var nx := maxi(1, roundi(w / squares)) if squares > 0.0 else 1
		var ny := maxi(1, roundi(h / squares)) if squares > 0.0 else 1
		var first := at.size()
		var normal := (xf.basis * n).normalized()
		var along := (xf.basis * u).normalized()
		var along_4 := PackedFloat32Array([along.x, along.y, along.z, 1.0])
		var size_here := Vector2(w, h)
		var colour := Color(chance, i / 10.0, 0.0, 1.0)
		for y in ny + 1:
			for x in nx + 1:
				var a := (float(x) / nx - 0.5) * w
				var b := (float(y) / ny - 0.5) * h
				at.append(xf * (mid + u * a + v * b))
				normals.append(normal)
				tangents.append_array(along_4)
				uvs.append(Vector2(a, b + h * 0.5) if i < 4 else Vector2(a, b))
				uvs2.append(size_here)
				colours.append(colour)
		for y in ny:
			for x in nx:
				var c := first + y * (nx + 1) + x
				faces.append(c)
				faces.append(c + nx + 2)
				faces.append(c + 1)
				faces.append(c)
				faces.append(c + nx + 1)
				faces.append(c + nx + 2)


static func empty() -> Dictionary:
	return {"at": PackedVector3Array(), "normal": PackedVector3Array(), "tangent": PackedFloat32Array(), "uv": PackedVector2Array(),
		"uv2": PackedVector2Array(), "colour": PackedColorArray(), "index": PackedInt32Array()}


static func mesh_of(arrays: Dictionary) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = arrays.at
	a[Mesh.ARRAY_NORMAL] = arrays.normal
	a[Mesh.ARRAY_TANGENT] = arrays.tangent
	a[Mesh.ARRAY_TEX_UV] = arrays.uv
	a[Mesh.ARRAY_TEX_UV2] = arrays.uv2
	a[Mesh.ARRAY_COLOR] = arrays.colour
	a[Mesh.ARRAY_INDEX] = arrays.index
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
