extends SceneTree
## Writes Windbag's skin for the game: assets/models/windbag/skin.res. The mesh itself is the empty skin; "rest" and "full" are its other shapes (blend shapes), and
## its meta "places" says where his face, his hands and his feet are in each. Run by tools/bodies/windbag_skin.sh.
##   godot --headless --path . -s res://tools/bodies/windbag_skin.gd -- --lab-defaults dir=<folder>
const TO := "res://assets/models/windbag/skin.res"


func _init() -> void:
	var dir := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.trim_prefix("dir=")
	var at: Array = JSON.parse_string(FileAccess.get_file_as_string(dir + "/where.json"))["skin"]
	var shapes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/shapes.json"))
	var drawn: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/shape.json"))["pieces"]["skin"]
	var b := FileAccess.get_file_as_bytes(dir + "/skin.bin")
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
	# (laid flat, its points were split and mixed up: each is found again by where it is)
	var by_place := {}
	@warning_ignore("integer_division")
	for i: int in drawn["p"].size() / 3:
		var k := _key(Vector3(drawn["p"][i * 3], drawn["p"][i * 3 + 1], drawn["p"][i * 3 + 2]))
		if not by_place.has(k):
			by_place[k] = []
		by_place[k].append(i)
	var from := PackedInt32Array()
	var lost := 0
	for i in n:
		var best := -1
		var near := INF
		for x: int in [0, -1, 1]:
			for y: int in [0, -1, 1]:
				for z: int in [0, -1, 1]:
					for j: int in by_place.get(_key(p[i]) + Vector3i(x, y, z), []):
						var d := p[i].distance_to(Vector3(drawn["p"][j * 3], drawn["p"][j * 3 + 1], drawn["p"][j * 3 + 2])) * 100.0 + nor[i].distance_to(Vector3(drawn["n"][j * 3], drawn["n"][j * 3 + 1], drawn["n"][j * 3 + 2]))
						if d < near:
							near = d
							best = j
		if best < 0:
			lost += 1
			best = 0
		from.append(best)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = p
	a[Mesh.ARRAY_NORMAL] = nor
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var im := ImporterMesh.new()   # (its lighter ones for far away, made from how it stands, not from how it lies)
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	var lods := {}
	for i in im.get_surface_lod_count(0):
		lods[im.get_surface_lod_size(0, i)] = im.get_surface_lod_indices(0, i)
	var said := {}
	for how: String in ["empty", "rest", "full"]:
		var q := PackedVector3Array()
		var m := PackedVector3Array()
		for j in from:
			q.append(_v(shapes[how]["P"][j]))
			m.append(_v(shapes[how]["N"][j]).normalized())
		said[how] = [q, m]
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape(&"rest")
	mesh.add_blend_shape(&"full")
	a[Mesh.ARRAY_VERTEX] = said["empty"][0]
	a[Mesh.ARRAY_NORMAL] = said["empty"][1]
	var blend: Array[Array] = []
	for how: String in ["rest", "full"]:
		var s := []
		s.resize(Mesh.ARRAY_MAX)
		s[Mesh.ARRAY_VERTEX] = said[how][0]
		s[Mesh.ARRAY_NORMAL] = said[how][1]
		blend.append(s)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, blend, lods)
	mesh.surface_set_material(0, load("res://assets/materials/comic/windbag_skin.tres"))
	mesh.surface_set_name(0, "skin")
	mesh.resource_name = "skin"
	if not lods.is_empty():
		mesh.set_meta(&"rough", im.get_surface_lod_indices(0, 0))
	var places := {}
	for who: String in shapes["places"]:
		places[who] = {}
		for how: String in shapes["places"][who]:
			var s: Dictionary = shapes["places"][who][how]
			places[who][how] = [_v(s["p"]), _v(s["n"])]
	mesh.set_meta(&"places", places)
	DirAccess.make_dir_recursive_absolute(TO.get_base_dir())
	mesh.take_over_path(TO)
	var e := ResourceSaver.save(mesh, TO, ResourceSaver.FLAG_COMPRESS)
	@warning_ignore("integer_division")
	print("skin: ", ni / 3, " triangles, ", n, " points, ", lost, " lost, ", lods.size(), " lighter ones ", error_string(e))
	quit()


func _key(v: Vector3) -> Vector3i:
	return Vector3i((v * 2000.0).round())


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
