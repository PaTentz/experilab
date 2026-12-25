extends SceneTree
## The second half of hair.js: <folder>/<name>.json into assets/models/keres/<name>.res (a StrandSet, its mesh inside it). The mesh's points say which strands
## they go along and where beside them; the shader (strands.gdshaderinc) puts them there.
##   godot --headless --path . -s res://tools/bodies/keres/save_hair.gd -- --lab-defaults <folder>/hair.json


func _init() -> void:
	for file in OS.get_cmdline_user_args():
		if file.ends_with(".json"):
			_save(file)
	quit()


func _save(file: String) -> void:
	var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	var d: Dictionary = js["mesh"]
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v3(d["p"])
	var flat := PackedVector3Array()
	flat.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	flat.fill(Vector3.UP)
	a[Mesh.ARRAY_NORMAL] = flat
	var uv := PackedVector2Array()
	for i in range(0, d["uv"].size(), 2):
		uv.append(Vector2(d["uv"][i], d["uv"][i + 1]))
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_CUSTOM0] = PackedFloat32Array(d["a"])
	a[Mesh.ARRAY_CUSTOM1] = PackedFloat32Array(d["b"])
	a[Mesh.ARRAY_CUSTOM2] = PackedFloat32Array(d["c"])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array(d["i"])
	var mesh := ArrayMesh.new()
	var whole := Mesh.ARRAY_CUSTOM_RGBA_FLOAT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {},
			whole << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | whole << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | whole << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	mesh.custom_aabb = AABB(Vector3.ONE * -2.0, Vector3.ONE * 4.0)   # (its points are all at the middle till the shader moves them)
	var s := StrandSet.new()
	s.mesh = mesh
	s.per = int(js["per"])
	s.points = _v3(js["points"])
	s.holds = PackedFloat32Array(js["holds"])
	s.outward = _v3(js["out"])
	var to := "res://assets/models/keres/%s.res" % file.get_file().get_basename()
	print(to, " ", error_string(ResourceSaver.save(s, to, ResourceSaver.FLAG_COMPRESS)))


func _v3(f: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, f.size(), 3):
		out.append(Vector3(f[i], f[i + 1], f[i + 2]))
	return out
