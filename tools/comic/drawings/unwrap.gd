extends SceneTree
## Flattens each piece of the Blade onto a sheet of its own (UV2), so it can be drawn on (draw.js).
##   Godot --headless --path . -s res://tools/comic/drawings/unwrap.gd -- --lab-defaults out=<folder for the raw numbers>
const FROM := "res://assets/models/blade/"
var TO := OS.get_environment("OUT") + "/"
const TEXEL := {"steel": 0.0011, "chest": 0.0010}


func _init() -> void:
	var out := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
	var only := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.trim_prefix("only=")
	for f: String in DirAccess.get_files_at(FROM):   # (worn = the bodies that hang in his hall and are sunk in the shaft's wall)
		var name := f.get_basename()
		if not f.ends_with(".res") or (only != "" and name != only):
			continue
		var from: ArrayMesh = load(FROM + f)
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, from.surface_get_arrays(0))
		var err := m.lightmap_unwrap(Transform3D.IDENTITY, TEXEL.get(name, 0.0010))
		var a := m.surface_get_arrays(0)
		ResourceSaver.save(m, TO + name + ".res")
		var file := FileAccess.open(out + "/" + name + ".bin", FileAccess.WRITE)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		file.store_32(a[0].size())
		file.store_32(idx.size())
		file.store_32(m.lightmap_size_hint.x)
		file.store_32(m.lightmap_size_hint.y)
		file.store_buffer((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array())
		file.store_buffer((a[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array())
		file.store_buffer((a[Mesh.ARRAY_COLOR] as PackedColorArray).to_byte_array())
		file.store_buffer((a[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).to_byte_array())
		file.store_buffer(idx.to_byte_array())
		file.close()
		print("SHEET %s %s v%d %s" % [name, error_string(err), a[0].size(), m.lightmap_size_hint])
	quit()
