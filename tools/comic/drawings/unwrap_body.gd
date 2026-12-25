extends SceneTree
## Flattens all of you (the body you see in third person, and your friends see online) onto one sheet, to be drawn on (body.js). It stays one mesh
## with the same surfaces and bones; which material a point is made of is in its colour's alpha. Cloth, cables, laces and lights get no place on the sheet: the shader paints them.
##   Godot --headless --path . -s res://tools/comic/drawings/unwrap_body.gd -- --lab-defaults out=<folder for the raw numbers>
const FROM := "res://assets/models/player/whole_body.res"
var TO := OS.get_environment("OUT") + "/you/"
const TEXEL := 0.0011    # metres a dot
const BIG := 100.0       # (unwrapped this many times bigger: the unwrapper throws away triangles as small as these)
const APART := 2.0       # metres: each limb is made at 0, 0, 0; here they lie next to each other
const KINDS: PackedStringArray = ["armour", "alloy", "steel", "dark", "boot", "leather", "rubber", "suit", "vest", "cloth", "cable", "lace", "ember", "eyes"]   # (a point's alpha: its place here / 15)
const UNDRAWN := 9       # from here on: no place on the sheet


func _init() -> void:
	var out := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
	DirAccess.make_dir_recursive_absolute(TO)
	var from: ArrayMesh = load(FROM)
	var flat := ArrayMesh.new()
	var all := []       # each surface's points
	var kinds: PackedInt32Array = []
	var bones := {}     # a point's place -> [its bones, how much of each]
	for s: int in from.get_surface_count():
		var a := from.surface_get_arrays(s)
		var kind := KINDS.find(from.surface_get_material(s).resource_path.get_file().get_basename())
		kinds.append(kind)
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		@warning_ignore("integer_division")
		var per := (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() / at.size()
		for i: int in at.size():
			at[i] = (at[i] + Vector3.RIGHT * _place(a, i, per) * APART) * BIG
			c[i].a = kind / 15.0
			bones[_key(at[i])] = [a[Mesh.ARRAY_BONES].slice(i * per, i * per + per), a[Mesh.ARRAY_WEIGHTS].slice(i * per, i * per + per)]
		a[Mesh.ARRAY_VERTEX] = at
		a[Mesh.ARRAY_COLOR] = c
		all.append(a)
		if kind < UNDRAWN:
			var b := a.duplicate()
			for k: int in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV]:
				b[k] = null
			flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	var t := Time.get_ticks_msec()
	var err := flat.lightmap_unwrap(Transform3D.IDENTITY, TEXEL * BIG)
	var size := flat.lightmap_size_hint
	print("UNWRAP %s %s, %d ms" % [error_string(err), size, Time.get_ticks_msec() - t])
	# put together again, and lighter versions for further away
	var apart := ImporterMesh.new()
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var I := PackedInt32Array()
	var drawn := 0
	var lost := 0
	for s: int in all.size():
		var a: Array = all[s]
		if kinds[s] < UNDRAWN:
			a = flat.surface_get_arrays(drawn)
			drawn += 1
			var bs := PackedInt32Array()
			var w := PackedFloat32Array()
			for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
				var of: Variant = bones.get(_key(v))
				if of == null:
					lost += 1
					of = [PackedInt32Array([0, 0, 0, 0]), PackedFloat32Array([1, 0, 0, 0])]
				bs.append_array(of[0])
				w.append_array(of[1])
			a[Mesh.ARRAY_BONES] = bs
			a[Mesh.ARRAY_WEIGHTS] = w
			var base := P.size()
			for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
				P.append(v / BIG)
			N.append_array(a[Mesh.ARRAY_NORMAL])
			C.append_array(a[Mesh.ARRAY_COLOR])
			U.append_array(a[Mesh.ARRAY_TEX_UV2])
			for i: int in a[Mesh.ARRAY_INDEX]:
				I.append(i + base)
		all[s] = a
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		for k: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX, Mesh.ARRAY_TEX_UV2 if kinds[s] < UNDRAWN else Mesh.ARRAY_TEX_UV]:
			b[k] = a[k]
		apart.add_surface(Mesh.PRIMITIVE_TRIANGLES, b)
	apart.generate_lods(60.0, 25.0, [])
	var done := ImporterMesh.new()
	var said := ""
	for s: int in all.size():
		var a: Array = all[s]
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i: int in at.size():
			at[i] /= BIG
			at[i].x -= roundf(at[i].x / APART) * APART
		a[Mesh.ARRAY_VERTEX] = at
		a[Mesh.ARRAY_TANGENT] = null
		var lods := {}
		var n := [a[Mesh.ARRAY_INDEX].size() / 3]
		for l: int in apart.get_surface_lod_count(s):
			lods[apart.get_surface_lod_size(s, l) / BIG] = apart.get_surface_lod_indices(s, l)
			@warning_ignore("integer_division")
			n.append(apart.get_surface_lod_indices(s, l).size() / 3)
		done.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, from.surface_get_material(s), KINDS[kinds[s]])
		said += " %s %s" % [KINDS[kinds[s]], n]
	print("SAVED %s | points without bones %d |%s" % [error_string(ResourceSaver.save(done.get_mesh(), TO + "whole_body.res", ResourceSaver.FLAG_COMPRESS)), lost, said])
	var file := FileAccess.open(out + "/whole_body.bin", FileAccess.WRITE)
	for n: int in [P.size(), I.size(), size.x, size.y]:
		file.store_32(n)
	for b: PackedByteArray in [P.to_byte_array(), N.to_byte_array(), C.to_byte_array(), U.to_byte_array(), I.to_byte_array()]:
		file.store_buffer(b)
	file.close()
	@warning_ignore("integer_division")
	print("RAW points %d triangles %d" % [P.size(), I.size() / 3])
	quit()


# Where a point's limb lies: his trunk and head 0, then each limb next to it (a boot's two bones stay together).
func _place(a: Array, i: int, per: int) -> int:
	var most := i * per
	for k: int in per:
		if a[Mesh.ARRAY_WEIGHTS][i * per + k] > a[Mesh.ARRAY_WEIGHTS][most]:
			most = i * per + k
	var bone: int = a[Mesh.ARRAY_BONES][most]
	return 0 if bone < 4 else bone - 3 - (1 if bone in [11, 15] else 0)


func _key(v: Vector3) -> Vector3i:
	return Vector3i((v * 400.0).round())
