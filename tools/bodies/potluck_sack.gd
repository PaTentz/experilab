extends SceneTree
## Writes Potluck's sack for the game: assets/models/potluck/sack.res. The mesh itself is the empty sack lying flat; "thin" and "fat" are its other shapes (blend
## shapes), and its meta "lie" says how wide and how high it is, so far down the cloth. Run by tools/bodies/potluck_sack.sh.
##   godot --headless --path . -s res://tools/bodies/potluck_sack.gd -- --lab-defaults dir=<folder>
const TO := "res://assets/models/potluck/sack.res"


func _init() -> void:
	var dir := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.trim_prefix("dir=")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/sack.json"))
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	for i: int in d["c"].size():
		uv.append(Vector2(d["uv"][i * 2], d["uv"][i * 2 + 1]))
		c.append(Color(1, 1, 0, d["c"][i]))
	var a := _shape(d["fat"])
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = PackedInt32Array(d["i"])
	var im := ImporterMesh.new()   # (its lighter ones for far away, made from how it stands, not from how it lies)
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	var lods := {}
	for i in im.get_surface_lod_count(0):
		lods[im.get_surface_lod_size(0, i)] = im.get_surface_lod_indices(0, i)
	var flat := _shape(d["flat"])
	a[Mesh.ARRAY_VERTEX] = flat[Mesh.ARRAY_VERTEX]
	a[Mesh.ARRAY_NORMAL] = flat[Mesh.ARRAY_NORMAL]
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape(&"thin")
	mesh.add_blend_shape(&"fat")
	var blend: Array[Array] = [_shape(d["thin"]), _shape(d["fat"])]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, blend, lods)
	mesh.surface_set_material(0, load("res://assets/materials/comic/potluck_sack.tres"))
	mesh.surface_set_name(0, "sack")
	mesh.resource_name = "sack"
	if not lods.is_empty():   # (a rougher skin for what has to read every face)
		mesh.set_meta(&"rough", im.get_surface_lod_indices(0, 0))
	var lie := []
	for row: Array in d["lie"]:
		lie.append(PackedFloat32Array(row))
	mesh.set_meta(&"lie", lie)
	DirAccess.make_dir_recursive_absolute(TO.get_base_dir())
	mesh.take_over_path(TO)
	print("sack.res: ", error_string(ResourceSaver.save(mesh, TO, ResourceSaver.FLAG_COMPRESS)), ", ", lods.size(), " lighter ones")
	quit()


func _shape(s: Dictionary) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _list(s["p"])
	a[Mesh.ARRAY_NORMAL] = _list(s["n"])
	return a


func _list(l: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, l.size(), 3):
		out.append(Vector3(l[i], l[i + 1], l[i + 2]))
	return out
