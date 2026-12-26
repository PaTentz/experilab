extends SceneTree
## Writes Keres's meshes for the game out of what keres.js drew: assets/models/keres/keres_body.res (one mesh, a bone for each part of her, lighter versions for smaller on
## screen), hand_*.res, and upper_arm_*.res and forearm_*.res (first person). Run by keres.sh.
##   godot --headless --path . -s res://tools/bodies/keres/save_keres.gd -- --lab-defaults dir=<folder> [try: they are written into that folder instead]
const HANDS := {"hand_round_r": ["r", "l"], "hand_gun_r": ["r", "l"], "hand_wide_r": ["l"], "hand_open_r": ["r", "l"], "hand_fist_r": ["r", "l"], "hand_claw_r": ["l"]}   ## which sides of each hand are used
const OWN_EYES := {"upper_r": "upper_arm", "fore_r": "forearm"}   ## these alone, too: her arms as you see them yourself
const ARMS := 4   ## (the first of her limbs' bones; upper_r, fore_r, then the left ones)
const LEGS := 8
var dir := ""


func _init() -> void:
	var to := "res://assets/models/keres"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("dir="):
			dir = a.trim_prefix("dir=")
		elif a == "try":
			to = "try"
	if to == "try":
		to = dir
	var skin: Material = load("res://assets/materials/keres/body.tres") if to != dir else null
	var where: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/where.json"))
	var body := _nothing()
	for name: String in where:
		if name.begins_with("hand_"):
			for side: String in HANDS[name]:
				var hand := _nothing()
				_add(hand, name, where[name], side == "l")
				_save(hand, "%s/%s_%s.res" % [to, name.trim_suffix("_r"), side], skin, false)
			continue
		if OWN_EYES.has(name):
			for side: String in ["r", "l"]:
				var arm := _nothing()
				_add(arm, name, where[name], side == "l")
				_save(arm, "%s/%s_%s.res" % [to, OWN_EYES[name], side], skin, false)
		_add(body, name, where[name], false)
		if name.ends_with("_r"):
			_add(body, name, where[name], true)
	_save(body, to + "/keres_body.res", skin, true)
	quit()


func _nothing() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	a[Mesh.ARRAY_COLOR] = PackedColorArray()
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
	a[Mesh.ARRAY_BONES] = PackedInt32Array()
	a[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array()
	a[Mesh.ARRAY_INDEX] = PackedInt32Array()
	return a


# One piece laid to what's there already; left = as its mirror.
func _add(a: Array, name: String, at: Array, left: bool) -> void:
	var b := FileAccess.get_file_as_bytes(dir + "/" + name + ".bin")
	var bones := FileAccess.get_file_as_bytes(dir + "/" + name + ".bones")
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
	var first: int = a[Mesh.ARRAY_VERTEX].size()
	var which := PackedInt32Array()
	var much := PackedFloat32Array()
	for i in n:
		uv[i] = Vector2(at[0] + uv[i].x * at[2], at[1] + uv[i].y * at[3])
		c[i] = Color(1.0, c[i].g, 0.0, c[i].a)
		var one := bones.decode_s32(i * 12)
		var two := bones.decode_s32(i * 12 + 4)
		if left:
			p[i].x = -p[i].x
			nor[i].x = -nor[i].x
			one += 0 if one < ARMS else (2 if one < LEGS else 4)
			two += 0 if two < ARMS else (2 if two < LEGS else 4)
		var w := bones.decode_float(i * 12 + 8)
		which.append_array([one, two, 0, 0])
		much.append_array([1.0 - w, w, 0.0, 0.0])
	for i in range(0, ni, 3):
		var j := idx[i + 1]
		idx[i] += first
		idx[i + 1] = (idx[i + 2] if left else j) + first
		idx[i + 2] = (j if left else idx[i + 2]) + first
	var more := {Mesh.ARRAY_VERTEX: p, Mesh.ARRAY_NORMAL: nor, Mesh.ARRAY_COLOR: c, Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_BONES: which, Mesh.ARRAY_WEIGHTS: much, Mesh.ARRAY_INDEX: idx}
	for k: int in more:
		a[k].append_array(more[k])


func _save(a: Array, to: String, skin: Material, boned: bool) -> void:
	var apart := a.duplicate()   # (each limb is made at 0, 0, 0: to make the lighter versions they lie apart, else the left one grows into the right one)
	if boned:
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX].duplicate()
		for i in at.size():
			var limb := maxi(a[Mesh.ARRAY_BONES][i * 4], a[Mesh.ARRAY_BONES][i * 4 + 1])
			at[i].x += maxi(limb - (1 if limb in [11, 15] else 0) - 3, 0) * 2.0   # (her trunk stays whole, and so do a boot's two bones)
		apart[Mesh.ARRAY_VERTEX] = at
	else:
		for k: int in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
			a[k] = null
			apart[k] = null
	var far := ImporterMesh.new()
	far.add_surface(Mesh.PRIMITIVE_TRIANGLES, apart)
	far.generate_lods(60.0, 25.0, [])
	var lods := {}
	var said := []
	for l in far.get_surface_lod_count(0):
		lods[far.get_surface_lod_size(0, l)] = far.get_surface_lod_indices(0, l)
		@warning_ignore("integer_division")
		said.append(far.get_surface_lod_indices(0, l).size() / 3)
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, skin, "body")
	var m := im.get_mesh()
	m.resource_name = to.get_file().get_basename()
	if to.begins_with("res://"):
		m.take_over_path(to)
	@warning_ignore("integer_division")
	print(to.get_file(), " ", a[Mesh.ARRAY_INDEX].size() / 3, " triangles, lighter: ", said, " ", error_string(ResourceSaver.save(m, to, ResourceSaver.FLAG_COMPRESS)))
