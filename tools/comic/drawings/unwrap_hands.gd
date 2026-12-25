extends SceneTree
## Flattens your arms, hands, sword, pistol, AR and hook onto sheets of their own (UV2), to be drawn on (hands.js). All surfaces of a piece share one sheet.
##   Godot --headless --path . -s res://tools/comic/drawings/unwrap_hands.gd -- --lab-defaults out=<folder for the raw numbers>
var TO := OS.get_environment("OUT") + "/hands/"
const PLAYER := "res://assets/models/player/"
const SWORD := "res://assets/models/sword/"
const PIECES := {PLAYER: ["upper_arm_r", "forearm_r", "hand_round_r", "hand_gun_r", "hand_open_r", "upper_arm_l", "forearm_l", "hand_round_l", "hand_fist_l", "hand_claw_l"], SWORD: ["blade", "guard", "grip", "wraps", "bands", "collars", "cap"]}
const PISTOL := "res://assets/models/hand_cannon/"
const HOOK := "res://assets/models/hook/"
const AR := "res://assets/models/ar/"
const GEAR := {PISTOL: ["pistol_", ["rails", "coils", "frame", "drum", "collars", "plugs", "hoses", "butt", "claw"]], HOOK: ["hook_", ["shell", "rails", "fist", "reel", "hub", "finger"]], AR: ["ar_", ["rails", "coils", "frame", "spine", "claw", "mag", "bands", "block", "collar", "head", "pipes", "plugs", "launcher", "bolt", "handle", "hoses"]]}   # (their pieces have the same names as the sword's: with this in front)
const TEXEL := {"upper_arm_r": 0.0005, "upper_arm_l": 0.0005, "forearm_r": 0.0004, "forearm_l": 0.0004, "blade": 0.0003, "ar_frame": 0.0004, "ar_launcher": 0.0004, "ar_rails": 0.0004}   # (metres a dot of the sheet covers; the rest 0.00028)
const BIG := 100.0   # (unwrapped this many times bigger: the unwrapper throws away triangles as small as these)


func _init() -> void:
	var out := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
	DirAccess.make_dir_recursive_absolute(TO)
	var only := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("only="):   # (hands, gear, or what a piece of gear is called: pistol, hook, ar)
			only = a.trim_prefix("only=")
	if only in ["", "hands"]:
		for folder: String in PIECES:
			for name: String in PIECES[folder]:
				_one(load(folder + name + ".res"), name, out)
	if only != "hands":
		for folder: String in GEAR:
			if not only in ["", "gear", GEAR[folder][0].trim_suffix("_")]:
				continue
			for name: String in GEAR[folder][1]:
				_one(load(folder + name + ".res"), GEAR[folder][0] + name, out)
		for of: Array in [["pistol", "pistol_hands"], ["ar", "rifle_hands"]]:   # (made by a script: no file)
			if only in ["", "gear", of[0]]:
				var gun: Node = load("res://scenes/weapons/models/%s.tscn" % of[1]).instantiate()
				_one(gun.get_node("Grip").mesh, of[0] + "_grip", out)
				gun.free()
	quit()


func _one(from: Mesh, name: String, out: String) -> void:
	# every surface in one, which one it was in the vertex colour's place for it (alpha)
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var I := PackedInt32Array()
	var said := []
	for s: int in from.get_surface_count():
		var had := from.surface_get_arrays(s)
		var base := P.size()
		if had[Mesh.ARRAY_COLOR] == null:
			var white := PackedColorArray()
			white.resize(had[Mesh.ARRAY_VERTEX].size())
			white.fill(Color(0, 1, 0))
			had[Mesh.ARRAY_COLOR] = white
		var faces: PackedInt32Array = had[Mesh.ARRAY_INDEX] if had[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(had[Mesh.ARRAY_VERTEX].size()))
		for v: Vector3 in had[Mesh.ARRAY_VERTEX]:
			P.append(v * BIG)
		N.append_array(had[Mesh.ARRAY_NORMAL])
		for c: Color in had[Mesh.ARRAY_COLOR]:
			C.append(Color(c.r, c.g, c.b, s / 10.0))
		for i: int in faces:
			I.append(i + base)
		var wears := from.surface_get_material(s)
		@warning_ignore("integer_division")
		said.append("%d %s %d" % [s, wears.resource_path.get_file() if wears != null else "-", faces.size() / 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = P
	arrays[Mesh.ARRAY_NORMAL] = N
	arrays[Mesh.ARRAY_COLOR] = C
	arrays[Mesh.ARRAY_INDEX] = I
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var err := m.lightmap_unwrap(Transform3D.IDENTITY, TEXEL.get(name, 0.00028) * BIG)
	var a := m.surface_get_arrays(0)
	var real := PackedVector3Array()
	for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
		real.append(v / BIG)
	a[Mesh.ARRAY_VERTEX] = real
	var done := ArrayMesh.new()
	done.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	ResourceSaver.save(done, TO + name + ".res")
	var file := FileAccess.open(out + "/" + name + ".bin", FileAccess.WRITE)
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for n: int in [real.size(), idx.size(), m.lightmap_size_hint.x, m.lightmap_size_hint.y]:
		file.store_32(n)
	for b: PackedByteArray in [real.to_byte_array(), a[Mesh.ARRAY_NORMAL].to_byte_array(), a[Mesh.ARRAY_COLOR].to_byte_array(), a[Mesh.ARRAY_TEX_UV2].to_byte_array(), idx.to_byte_array()]:
		file.store_buffer(b)
	file.close()
	@warning_ignore("integer_division")
	print("SHEET %s %s v%d t%d (was %d) %s | %s" % [name, error_string(err), real.size(), idx.size() / 3, I.size() / 3, m.lightmap_size_hint, ", ".join(said)])
