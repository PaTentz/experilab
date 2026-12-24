extends SceneTree
## Writes the meshes of a drawn body (tools/comic/make.js) for the game: assets/models/<enemy>/<piece>.res, with lighter ones for far away, each with its enemy's own material.
## Run by tools/comic/make.sh.
##   godot --headless --path . -s res://tools/comic/save.gd -- --lab-defaults dir=<folder> who=<enemy>
var dir := ""
var who := ""


func _init() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.trim_prefix("dir=")
		elif a.begins_with("who="):
			who = a.trim_prefix("who=")
	var where: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/where.json"))
	var mirrored: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/mirrored.json"))
	DirAccess.make_dir_recursive_absolute("res://assets/models/" + who)
	var skin: Material = load("res://assets/materials/comic/%s.tres" % who)
	var said := PackedStringArray()
	for name: String in where:
		said.append(_write(name, name, where[name], false, skin))
	for name: String in mirrored:
		said.append(_write(name, mirrored[name], where[mirrored[name]], true, skin))
	print("meshes: ", ", ".join(said))
	quit()


func _write(name: String, from: String, at: Array, flip: bool, skin: Material) -> String:
	var b := FileAccess.get_file_as_bytes(dir + "/" + from + ".bin")
	var n := b.decode_u32(0)
	var ni := b.decode_u32(4)
	var o := 16
	var p := b.slice(o, o + n * 12).to_vector3_array()
	o += n * 12
	var nor := b.slice(o, o + n * 12).to_vector3_array()
	o += n * 12
	var c := b.slice(o, o + n * 16).to_color_array()
	o += n * 16
	var uv := b.slice(o, o + n * 8).to_vector2_array()
	o += n * 8
	var idx := b.slice(o, o + ni * 4).to_int32_array()
	for i in n:
		uv[i] = Vector2(at[0] + uv[i].x * at[2], at[1] + uv[i].y * at[3])
		if flip:
			p[i].x = -p[i].x
			nor[i].x = -nor[i].x
	if flip:
		for i in range(0, ni, 3):
			var k := idx[i + 1]
			idx[i + 1] = idx[i + 2]
			idx[i + 2] = k
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_NORMAL] = nor
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, skin, name)
	if ni > 600:
		im.generate_lods(60.0, 25.0, [])
	var m := im.get_mesh()
	m.resource_name = name
	if im.get_surface_lod_count(0) > 0:   # (a rougher skin for what has to read every face: the sword's cut, the fire)
		m.set_meta(&"rough", im.get_surface_lod_indices(0, 0))
	var to := "res://assets/models/%s/%s.res" % [who, name]
	m.take_over_path(to)
	var e := ResourceSaver.save(m, to, ResourceSaver.FLAG_COMPRESS)
	@warning_ignore("integer_division")
	return "%s %d%s" % [name, ni / 3, "" if e == OK else " " + error_string(e)]
