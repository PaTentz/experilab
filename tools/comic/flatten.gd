extends SceneTree
## Lays each piece of a body flat on a sheet of its own, to be drawn on (tools/comic/make.js). Run by tools/comic/make.sh.
##   godot --headless --path . -s res://tools/comic/flatten.gd -- --lab-defaults dir=<folder with shape.json>
const BIG := 100.0   ## (the unwrapper throws away triangles as small as some of these)


func _init() -> void:
	var dir := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.trim_prefix("dir=")
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/shape.json"))
	var flat := {}
	for name: String in all["pieces"]:
		var d: Dictionary = all["pieces"][name]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		for i in range(0, d["p"].size(), 3):
			p.append(Vector3(d["p"][i], d["p"][i + 1], d["p"][i + 2]) * BIG)
			n.append(Vector3(d["n"][i], d["n"][i + 1], d["n"][i + 2]))
		for i in range(0, d["c"].size(), 4):
			c.append(Color(d["c"][i], d["c"][i + 1], d["c"][i + 2], d["c"][i + 3]))
		a[Mesh.ARRAY_VERTEX] = p
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = PackedInt32Array(d["i"])
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var err := m.lightmap_unwrap(Transform3D.IDENTITY, float(all["texel"]) * BIG)
		a = m.surface_get_arrays(0)
		if err != OK or a[Mesh.ARRAY_TEX_UV2] == null:
			printerr("NOT FLATTENED ", name, " ", error_string(err))
			quit(1)
			return
		p = a[Mesh.ARRAY_VERTEX]
		for i in p.size():
			p[i] /= BIG
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var file := FileAccess.open(dir + "/" + name + ".bin", FileAccess.WRITE)
		file.store_32(p.size())
		file.store_32(idx.size())
		file.store_32(m.lightmap_size_hint.x)
		file.store_32(m.lightmap_size_hint.y)
		file.store_buffer(p.to_byte_array())
		file.store_buffer((a[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array())
		file.store_buffer((a[Mesh.ARRAY_COLOR] as PackedColorArray).to_byte_array())
		file.store_buffer((a[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).to_byte_array())
		file.store_buffer(idx.to_byte_array())
		file.close()
		flat[name] = {"w": m.lightmap_size_hint.x, "h": m.lightmap_size_hint.y}
	var f := FileAccess.open(dir + "/flat.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(flat))
	f.close()
	quit()
