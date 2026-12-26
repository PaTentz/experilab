class_name MirroredMesh
extends RefCounted
## What hangs in a mirror (a node scaled -1 across: the arm that holds the weapon in your left hand), with its shapes
## really turned round. In the mirror alone every surface counts as seen from behind: paint that shows another side there
## (the inside of Keres's plates) would show that side all over.

const MIRROR := Transform3D(Vector3.LEFT, Vector3.UP, Vector3.BACK, Vector3.ZERO)   ## left for right

static var _made := {}   # mesh -> the same the other way round


## Every mesh under `root`, which hangs in a mirror: it looks the same from now on, seen from its right side. (Each gets a
## child that shows it: whoever moves the nodes themselves goes on as before.)
static func set_right(root: Node) -> void:
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null:
			continue
		var shown := MeshInstance3D.new()
		shown.name = "Shown"
		shown.mesh = of(m.mesh)
		shown.transform = MIRROR
		shown.material_override = m.material_override
		for i in m.get_surface_override_material_count():
			shown.set_surface_override_material(i, m.get_surface_override_material(i))
		m.mesh = null
		m.add_child(shown)


static func of(mesh: Mesh) -> ArrayMesh:
	if _made.has(mesh):
		return _made[mesh]
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(i)
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		for v in at.size():
			at[v].x = -at[v].x
		for v in normals.size():
			normals[v].x = -normals[v].x
		a[Mesh.ARRAY_VERTEX] = at
		if not normals.is_empty():
			a[Mesh.ARRAY_NORMAL] = normals
		if a[Mesh.ARRAY_TANGENT] != null:
			var tangents: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
			for t in range(0, tangents.size(), 4):
				tangents[t] = -tangents[t]
				tangents[t + 3] = -tangents[t + 3]
			a[Mesh.ARRAY_TANGENT] = tangents
		var corners: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(at.size()))
		for c in range(0, corners.size() - 2, 3):   # (the other way round each triangle: it faces outward again)
			var was := corners[c]
			corners[c] = corners[c + 1]
			corners[c + 1] = was
		a[Mesh.ARRAY_INDEX] = corners
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(i, mesh.surface_get_material(i))
	_made[mesh] = out
	return out
