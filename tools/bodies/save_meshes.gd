extends SceneTree
## The second half of the sculptor (tools/bodies/sculpt.js): an enemy's json into the mesh files the game
## uses, with lighter versions of each for when it's far away.
##   godot --headless --path . -s tools/bodies/save_meshes.gd -- --lab-defaults <folder>/<enemy>.json

func _init() -> void:
	var file := ""
	for a in OS.get_cmdline_user_args():
		if a.ends_with(".json"):
			file = a
	var who := file.get_file().get_basename()
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	for piece: String in all:
		var d: Dictionary = all[piece]
		var skin: Material = null   # (its own material, else its enemy's, else flesh of its name)
		for path: String in ["res://assets/materials/%s/%s.tres" % [who, piece], "res://assets/materials/%s/%s.tres" % [who, who], "res://assets/materials/flesh/%s.tres" % who]:
			if skin == null and ResourceLoader.exists(path):
				skin = load(path)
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
		a[Mesh.ARRAY_INDEX] = PackedInt32Array(d["i"])
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, skin, piece)
		if not d.has("plain"):
			im.generate_lods(60.0, 25.0, [])
		var m := im.get_mesh()
		m.resource_name = piece
		if im.get_surface_lod_count(0) > 0:   # (a rougher skin for what has to read every face: the sword's cut, the fire)
			m.set_meta(&"rough", im.get_surface_lod_indices(0, 0))
		var to := "res://assets/models/%s/%s.res" % [who, piece]
		m.take_over_path(to)
		var e := ResourceSaver.save(m, to, ResourceSaver.FLAG_COMPRESS)
		@warning_ignore("integer_division")
		print(piece, " ", m.surface_get_array_index_len(0) / 3, " lods ", im.get_surface_lod_count(0), " ", error_string(e))
	quit()


func _v3(f: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, f.size(), 3):
		out.append(Vector3(f[i], f[i + 1], f[i + 2]))
	return out
