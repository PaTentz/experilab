class_name MeshJoin
extends RefCounted
## Many shapes as one mesh: add() each, then commit(). For what a level draws in one go (its blocks, the model city).
## SurfaceTool.append_from reads every shape back from the graphics card and waits for it each time: the model city alone, 500 boxes,
## held VERTIGO up for 0.17 s. So a box is read once ever, and every other one is that one, stretched; a pillar once for each size.

static var _read := {}               # a pillar's numbers (a box: none, it's 1 x 1 x 1) -> its arrays

var _points := PackedVector3Array()
var _leans := PackedVector3Array()
var _along := PackedFloat32Array()   # (tangents: which way the picture on it runs)
var _uvs := PackedVector2Array()
var _faces := PackedInt32Array()
var _others: Array = []              # what's no plain box or pillar: [mesh, where]


func add(mesh: Mesh, at: Transform3D) -> void:
	var box := mesh as BoxMesh
	var pillar := mesh as CylinderMesh
	var numbers: Array = []
	if pillar != null and not pillar.add_uv2:
		numbers = [pillar.top_radius, pillar.bottom_radius, pillar.height, pillar.radial_segments, pillar.rings, pillar.cap_top, pillar.cap_bottom, pillar.flip_faces]
	elif box == null or box.add_uv2 or box.flip_faces or box.subdivide_width + box.subdivide_height + box.subdivide_depth > 0:
		_others.append([mesh, at])
		return
	if not _read.has(numbers):
		_read[numbers] = (BoxMesh.new() if pillar == null else pillar).get_mesh_arrays()
	var shape: Array = _read[numbers]
	var from := _points.size()
	_points.append_array((at if box == null else at * Transform3D(Basis.from_scale(box.size), Vector3.ZERO)) * (shape[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	_leans.append_array(Transform3D(at.basis, Vector3.ZERO) * (shape[Mesh.ARRAY_NORMAL] as PackedVector3Array))
	_uvs.append_array(shape[Mesh.ARRAY_TEX_UV])
	var along: PackedFloat32Array = shape[Mesh.ARRAY_TANGENT]
	if at.basis != Basis():
		along = along.duplicate()
		for i in range(0, along.size(), 4):
			var v := at.basis * Vector3(along[i], along[i + 1], along[i + 2])
			along[i] = v.x
			along[i + 1] = v.y
			along[i + 2] = v.z
	_along.append_array(along)
	for i: int in shape[Mesh.ARRAY_INDEX]:
		_faces.append(from + i)


func commit() -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _points
	a[Mesh.ARRAY_NORMAL] = _leans
	a[Mesh.ARRAY_TANGENT] = _along
	a[Mesh.ARRAY_TEX_UV] = _uvs
	a[Mesh.ARRAY_INDEX] = _faces
	if _others.is_empty():
		var out := ArrayMesh.new()
		if not _points.is_empty():
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return out
	var t := SurfaceTool.new()
	if not _points.is_empty():
		t.create_from_arrays(a)
	for o: Array in _others:
		for s in (o[0] as Mesh).get_surface_count():
			t.append_from(o[0], s, o[1])
	return t.commit()
