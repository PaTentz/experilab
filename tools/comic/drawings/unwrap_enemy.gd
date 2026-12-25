extends SceneTree
## Flattens each piece of an enemy onto a sheet of its own, so it can be drawn on (raw flesh: raw.js; everything else: things.js, what's in things.json), and says which way it grew (up its UV).
##   Godot --headless --path . -s res://tools/comic/drawings/unwrap_enemy.gd -- --lab-defaults who=headsman out=<folder for the raw numbers>
const TEXEL := {"headsman": 0.0025, "beast": 0.0020, "reunion": 0.0024, "undertaker": 0.0030}   # metres a dot
const FLAT := 4.2   # metres an empty skin's sheet covers


func _init() -> void:
	var said := {}
	for a: String in OS.get_cmdline_user_args():
		if a.contains("="):
			said[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var who: String = said["who"]
	var to := OS.get_environment("OUT") + "/enemies/%s/" % who
	DirAccess.make_dir_recursive_absolute(to)
	var things: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/comic/drawings/things.json"))
	var stuff: Dictionary = {} if TEXEL.has(who) and not said.has("things") else things[who]
	var only: PackedStringArray = said.get("only", "").split(",", false)
	for f: String in DirAccess.get_files_at("res://assets/models/%s" % who):
		if not f.ends_with(".res") or (not stuff.is_empty() and not stuff["pieces"].has(f.get_basename())) or (not only.is_empty() and not only.has(f.get_basename())):
			continue
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, load("res://assets/models/%s/%s" % [who, f]).surface_get_arrays(0))
		var texel: float = stuff["texel"] if not stuff.is_empty() else TEXEL[who]
		var flat: bool = stuff.get("pieces", {}).get(f.get_basename()) == "skin"   # (an empty skin lies flat already: its UV, metres, is its sheet, both sides of it)
		var err := OK if flat else m.lightmap_unwrap(Transform3D.IDENTITY, texel)
		var a := m.surface_get_arrays(0)
		var size := m.lightmap_size_hint
		if flat:
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			for i: int in uv.size():
				uv[i] = uv[i] / FLAT + Vector2(0.5, 0.5)
			a[Mesh.ARRAY_TEX_UV2] = uv
			size = Vector2i.ONE * int(FLAT / texel)
		var file := FileAccess.open("%s/%s_%s.bin" % [said["out"], who, f.get_basename()], FileAccess.WRITE)
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for n: int in [a[0].size(), idx.size(), size.x, size.y]:
			file.store_32(n)
		var parts: Array = [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_COLOR], a[Mesh.ARRAY_TEX_UV2], idx, _grain(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_TEX_UV], idx), a[Mesh.ARRAY_TEX_UV]]
		for p: Variant in parts:
			file.store_buffer(p.to_byte_array())
		file.close()
		a[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV2]   # (its place on the sheet is its only UV: the game drops a second one when it cuts a body in two)
		a[Mesh.ARRAY_TEX_UV2] = null
		var done := ArrayMesh.new()
		done.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		ResourceSaver.save(done, to + f)
		print("SHEET %s %s v%d %s" % [f, error_string(err), a[0].size(), size])
	quit()


# Which way V grows over the skin at every point.
func _grain(at: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(at.size())
	for t: int in range(0, idx.size(), 3):
		var i := [idx[t], idx[t + 1], idx[t + 2]]
		var e1 := at[i[1]] - at[i[0]]
		var e2 := at[i[2]] - at[i[0]]
		var u1 := uv[i[1]] - uv[i[0]]
		var u2 := uv[i[2]] - uv[i[0]]
		var d := u1.x * u2.y - u2.x * u1.y
		if absf(d) < 1e-12 or absf(u1.x) > 0.5 or absf(u2.x) > 0.5:
			continue
		var way := ((e2 * u1.x - e1 * u2.x) / d).normalized() * e1.cross(e2).length()
		for k: int in i:
			out[k] += way
	for k: int in out.size():
		out[k] = out[k].normalized()
	return out
