extends SceneTree
## What carve.js made, into mesh files (with lighter versions for far away).
##   godot --headless --path . -s res://tools/park/save.gd -- --lab-defaults <folder>/<file>.<piece>.json ...
func _init() -> void:
	for file: String in OS.get_cmdline_user_args():
		if not file.ends_with(".json"):
			continue
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v3(d["p"])
		a[Mesh.ARRAY_NORMAL] = _v3(d["n"])
		a[Mesh.ARRAY_TEX_UV] = _v2(d["uv"])
		a[Mesh.ARRAY_TEX_UV2] = _v2(d["k"])
		var col := PackedColorArray()
		for i in range(0, d["c"].size(), 4):
			col.append(Color(d["c"][i], d["c"][i + 1], d["c"][i + 2], d["c"][i + 3]))
		a[Mesh.ARRAY_COLOR] = col
		a[Mesh.ARRAY_INDEX] = PackedInt32Array(d["i"])
		if d["bend"] != null:   # (two bones: what's below the bend goes with the second)
			var bones := PackedInt32Array()
			var weights := PackedFloat32Array()
			for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
				var w := smoothstep(d["bend"][0], d["bend"][1], p.y)
				bones.append_array([0, 1, 0, 0])
				weights.append_array([1.0 - w, w, 0.0, 0.0])
			a[Mesh.ARRAY_BONES] = bones
			a[Mesh.ARRAY_WEIGHTS] = weights
		var im := ImporterMesh.new()
		var own := 0
		if d.has("f") and d["f"] != null:   # (each leaf's stalk, and a number of its own)
			a[Mesh.ARRAY_CUSTOM0] = PackedFloat32Array(d["f"])
			own = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", own)
		if not d["plain"]:
			im.generate_lods(60.0, 25.0, [])
		var m := im.get_mesh()
		if d.get("solids") != null:   # (a rock: what's solid of it, a few simple bodies: RockPiece)
			m.set_meta(&"solids", (d["solids"] as Array).map(func(h: Array) -> PackedVector3Array: return _v3(h)))
		var to := "res://assets/models/park/%s.res" % file.get_file().trim_suffix(".json").replace(".", "_")
		var e := ResourceSaver.save(m, to, ResourceSaver.FLAG_COMPRESS)
		print(to.get_file(), " ", d["i"].size() / 3, " faces, lighter ", im.get_surface_lod_count(0), " ", error_string(e))
	quit()


func _v3(f: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, f.size(), 3):
		out.append(Vector3(f[i], f[i + 1], f[i + 2]))
	return out


func _v2(f: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, f.size(), 2):
		out.append(Vector2(f[i], f[i + 1]))
	return out
