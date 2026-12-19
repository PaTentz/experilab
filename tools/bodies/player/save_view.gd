extends SceneTree
## The second half of view.js: <folder>/view.json into the mesh files your own view uses (assets/models/player/), each
## part one mesh with a surface per material (assets/materials/player/), lighter versions of it for smaller on screen.
##   godot --headless --path . -s res://tools/bodies/player/save_view.gd -- --lab-defaults <folder>/view.json


func _init() -> void:
	var file := ""
	for a in OS.get_cmdline_user_args():
		if a.ends_with(".json"):
			file = a
	DirAccess.make_dir_recursive_absolute("res://assets/models/player")
	var parts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))["parts"]
	for part: String in parts:
		var im := ImporterMesh.new()
		for kind: String in parts[part]:
			var d: Dictionary = parts[part][kind]
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			a[Mesh.ARRAY_VERTEX] = _v3(d["p"])
			a[Mesh.ARRAY_NORMAL] = _v3(d["n"])
			var uv := PackedVector2Array()
			for i in range(0, d["uv"].size(), 2):
				uv.append(Vector2(d["uv"][i], d["uv"][i + 1]))
			a[Mesh.ARRAY_TEX_UV] = uv
			var col := PackedColorArray()
			for i in range(0, d["c"].size(), 4):
				col.append(Color(d["c"][i], d["c"][i + 1], d["c"][i + 2], d["c"][i + 3]))
			a[Mesh.ARRAY_COLOR] = col
			if part.begins_with("boot"):   # (two bones, both at the ankle: the foot, and the shaft, which goes with the shin)
				var bones := PackedInt32Array()
				var weights := PackedFloat32Array()
				for i in range(0, d["p"].size(), 3):
					var shaft := smoothstep(-0.03, 0.045, float(d["p"][i + 1]))
					bones.append_array([0, 1, 0, 0])
					weights.append_array([1.0 - shaft, shaft, 0.0, 0.0])
				a[Mesh.ARRAY_BONES] = bones
				a[Mesh.ARRAY_WEIGHTS] = weights
			a[Mesh.ARRAY_INDEX] = PackedInt32Array(d["i"])
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, load("res://assets/materials/player/%s.tres" % kind), kind)
		im.generate_lods(60.0, 25.0, [])
		var m := im.get_mesh()
		m.resource_name = part
		var to := "res://assets/models/player/%s.res" % part
		m.take_over_path(to)
		print(part, " surfaces ", m.get_surface_count(), " ", error_string(ResourceSaver.save(m, to, ResourceSaver.FLAG_COMPRESS)))
	quit()


func _v3(f: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, f.size(), 3):
		out.append(Vector3(f[i], f[i + 1], f[i + 2]))
	return out
