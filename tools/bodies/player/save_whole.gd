extends SceneTree
## The second half of whole.js: <folder>/whole.json into assets/models/player/ (whole_body.res, coat_strips.res): a surface
## for each material, a bone for each part of him, and lighter versions for smaller on screen.
##   godot --headless --path . -s res://tools/bodies/player/save_whole.gd -- --lab-defaults <folder>/whole.json


func _init() -> void:
	var file := ""
	for a in OS.get_cmdline_user_args():
		if a.ends_with(".json"):
			file = a
	var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	for part: String in js["parts"]:
		var im := ImporterMesh.new()
		var apart := ImporterMesh.new()   # (each limb is made at 0, 0, 0: to make the lighter versions they lie apart, else the left one grows into the right one)
		var whole := []
		for kind: String in js["parts"][part]:
			var d: Dictionary = js["parts"][part][kind]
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
			if part == "whole_body":
				var bones := PackedInt32Array()
				var weights := PackedFloat32Array()
				for i: int in d["w"].size():
					var w := float(d["w"][i])
					bones.append_array([int(d["b"][i * 2]), int(d["b"][i * 2 + 1]), 0, 0])
					weights.append_array([1.0 - w, w, 0.0, 0.0])
				a[Mesh.ARRAY_BONES] = bones
				a[Mesh.ARRAY_WEIGHTS] = weights
			a[Mesh.ARRAY_INDEX] = PackedInt32Array(d["i"])
			var b := a.duplicate()
			if part == "whole_body":
				var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX].duplicate()
				for i in at.size():
					var bone := int(d["b"][i * 2])
					at[i].x += maxi(bone - (1 if bone in [11, 15] else 0) - 3, 0) * 2.0   # (his trunk stays whole, and so do a boot's two bones)
				b[Mesh.ARRAY_VERTEX] = at
			b[Mesh.ARRAY_BONES] = null
			b[Mesh.ARRAY_WEIGHTS] = null
			apart.add_surface(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, null, kind)
			whole.append(a)
		apart.generate_lods(60.0, 25.0, [])
		for s in apart.get_surface_count():
			var lods := {}
			for l in apart.get_surface_lod_count(s):
				lods[apart.get_surface_lod_size(s, l)] = apart.get_surface_lod_indices(s, l)
			var kind := apart.get_surface_name(s)
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, whole[s], [], lods, load("res://assets/materials/player/%s.tres" % kind), kind)
		var line := ""
		for s in im.get_surface_count():
			var n := []
			for l in im.get_surface_lod_count(s):
				@warning_ignore("integer_division")
				n.append(im.get_surface_lod_indices(s, l).size() / 3)
			line += " %s %s" % [im.get_surface_name(s), n]
		var m := im.get_mesh()
		m.resource_name = part
		var to := "res://assets/models/player/%s.res" % part
		m.take_over_path(to)
		print(part, line, " ", error_string(ResourceSaver.save(m, to, ResourceSaver.FLAG_COMPRESS)))
	quit()


func _v3(f: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, f.size(), 3):
		out.append(Vector3(f[i], f[i + 1], f[i + 2]))
	return out
