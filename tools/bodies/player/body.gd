extends RefCounted
## The player out of <pose>.json (player.js makes it), with the game's own materials, sword and hand cannon.
const HERE := "res://tools/bodies/player/"
const W := "res://assets/materials/weapons/"
static func v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
static func tinted(path: String, params: Dictionary) -> ShaderMaterial:
	var m := (load(path) as ShaderMaterial).duplicate() as ShaderMaterial
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m
static func glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(c.r * 0.1, 0.0, 0.0)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m
static func make(pose: String) -> Node3D:
	var js: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("OUT") + "/" + pose + ".json"))
	var sh := Shader.new()
	sh.code = FileAccess.get_file_as_string("res://assets/shaders/player_coat.gdshader")
	var coat := ShaderMaterial.new()
	coat.shader = sh
	coat.set_shader_parameter("stone", load("res://assets/textures/stone.png"))
	coat.set_shader_parameter("stone_normal", load("res://assets/textures/stone_normal.png"))
	var cold := Color(0.34, 0.36, 0.40)
	var mats := {"cloth": coat, "eyes": glow(Color(1.0, 0.05, 0.03), 5.0), "ember": glow(Color(1.0, 0.045, 0.03), 1.5),
		"steel": tinted(W + "gun_steel.tres", {"colour": Color(0.058, 0.060, 0.066), "colour_b": Color(0.036, 0.037, 0.041), "worn": cold, "worn_amount": 0.42, "metal": 0.6, "rough": 0.36, "size": 0.40, "grime_amount": 0.0, "bump": 0.25}),
		"alloy": tinted(W + "gun_steel.tres", {"colour": Color(0.185, 0.195, 0.215), "colour_b": Color(0.125, 0.130, 0.145), "worn": Color(0.55, 0.58, 0.63), "worn_amount": 0.5, "metal": 0.75, "rough": 0.30, "size": 0.40, "grime_amount": 0.0, "bump": 0.15}),
		"dark": tinted(W + "gun_steel.tres", {"colour": Color(0.030, 0.031, 0.034), "colour_b": Color(0.020, 0.020, 0.022), "worn": Color(0.20, 0.21, 0.23), "worn_amount": 0.4, "size": 0.30, "grime_amount": 0.0, "bump": 0.2}),
		"armour": tinted(W + "gun_steel.tres", {"colour": Color(0.044, 0.046, 0.051), "colour_b": Color(0.030, 0.031, 0.035), "worn": Color(0.24, 0.255, 0.285), "worn_amount": 0.5, "metal": 0.25, "rough": 0.46, "size": 0.40, "grime_amount": 0.0, "bump": 0.3}),
		"cable": tinted(W + "grey_leather.tres", {"colour": Color(0.022, 0.022, 0.024), "colour_b": Color(0.016, 0.016, 0.018), "worn": Color(0.06, 0.06, 0.065), "rough": 0.5, "grime_amount": 0.0}),
		"leather": tinted(W + "grey_leather.tres", {"colour": Color(0.052, 0.054, 0.058), "colour_b": Color(0.034, 0.035, 0.038), "worn": Color(0.15, 0.155, 0.165), "worn_amount": 0.5, "rough": 0.75, "size": 0.12, "grime_amount": 0.0}),
		"lace": tinted(W + "grey_leather.tres", {"colour": Color(0.30, 0.30, 0.31), "colour_b": Color(0.19, 0.19, 0.20), "worn": Color(0.40, 0.40, 0.41), "rough": 0.95, "size": 0.05, "grime_amount": 0.0}),
		"boot": tinted(W + "grey_leather.tres", {"colour": Color(0.026, 0.026, 0.028), "colour_b": Color(0.016, 0.016, 0.018), "worn": Color(0.12, 0.12, 0.125), "worn_amount": 0.4, "rough": 0.36, "size": 0.14, "grime_amount": 0.0}),
		"rubber": tinted(W + "grey_leather.tres", {"colour": Color(0.032, 0.032, 0.034), "colour_b": Color(0.021, 0.021, 0.022), "worn": Color(0.085, 0.085, 0.09), "rough": 0.9, "size": 0.12, "grime_amount": 0.0}),
		"vest": tinted(W + "grey_leather.tres", {"colour": Color(0.022, 0.022, 0.024), "colour_b": Color(0.014, 0.014, 0.016), "worn": Color(0.045, 0.046, 0.05), "rough": 0.75, "grime_amount": 0.0}),
		"suit": tinted(W + "grey_leather.tres", {"colour": Color(0.022, 0.022, 0.024), "colour_b": Color(0.014, 0.014, 0.016), "worn": Color(0.04, 0.041, 0.045), "rough": 0.8, "grime_amount": 0.0}),
		"perch": tinted(W + "black_iron.tres", {"colour": Color(0.070, 0.066, 0.066), "colour_b": Color(0.040, 0.036, 0.036), "worn": Color(0.12, 0.11, 0.105), "worn_amount": 0.4, "bump": 1.0, "grime_amount": 0.0, "metal": 0.0, "rough": 0.85, "size": 0.6})}
	var root := Node3D.new()
	for k: String in js["mesh"]:
		var d: Dictionary = js["mesh"][k]
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var p := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var col := PackedColorArray()
		for i in range(0, d["p"].size(), 3):
			p.append(Vector3(d["p"][i], d["p"][i + 1], d["p"][i + 2]))
			n.append(Vector3(d["n"][i], d["n"][i + 1], d["n"][i + 2]))
		for i in range(0, d["uv"].size(), 2):
			uv.append(Vector2(d["uv"][i], d["uv"][i + 1]))
		for i in range(0, d["c"].size(), 4):
			col.append(Color(d["c"][i], d["c"][i + 1], d["c"][i + 2], d["c"][i + 3]))
		a[Mesh.ARRAY_VERTEX] = p
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_COLOR] = col
		a[Mesh.ARRAY_INDEX] = PackedInt32Array(d["i"])
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var mi := MeshInstance3D.new()
		mi.name = k
		mi.mesh = m
		mi.material_override = mats[k]
		root.add_child(mi)
	# As in the game: the weapon in his right hand, the hook in his left (the user, 2026-12-19). Standing it's the sword, in a reverse grip.
	var l: Dictionary = js["hands"]["L"]
	var hook := (load("res://scenes/abilities/hook_launcher.tscn") as PackedScene).instantiate() as Node3D
	(hook.get_node("Fist") as Node3D).visible = false
	var hold := hook.get_node("Hand") as Node3D
	var hand := Transform3D(Basis(v(l["x"]), v(l["y"]), v(l["x"]).cross(v(l["y"]))).orthonormalized().scaled(Vector3.ONE * 0.62), v(l["o"]) - v(l["y"]) * 0.076 - v(l["z"]) * 0.028)
	hook.transform = hand * hold.transform.affine_inverse()
	root.add_child(hook)
	var g: Dictionary = js["hands"]["R"]
	if pose == "ready":
		var up := -v(g["x"])
		var side := v(g["z"]).rotated(up, PI * 0.42)
		var sword := (load("res://scenes/weapons/models/sword.tscn") as PackedScene).instantiate() as Node3D
		sword.transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), v(g["o"]) - v(g["y"]) * 0.082 - v(g["z"]) * 0.026)
		root.add_child(sword)
	else:
		var gun := (load("res://scenes/weapons/models/pistol_hands.tscn") as PackedScene).instantiate() as Node3D
		gun.set_script(null)
		var fwd := -v(g["y"])
		var top := v(g["x"])
		var b := Basis(top.cross(-fwd), top, -fwd)
		var s := 0.44
		gun.transform = Transform3D(b.scaled(Vector3.ONE * s), v(g["o"]) - v(g["y"]) * 0.074 - v(g["z"]) * 0.026 - b * (Vector3(0, -0.085, 0.092) * s))
		root.add_child(gun)
	for n: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if n.is_in_group("burns"):
			gi.set_instance_shader_parameter(&"life", 1.2)
			gi.set_instance_shader_parameter(&"heat", 0.3)
		if n.is_in_group("lit_from_inside"):
			gi.set_instance_shader_parameter(&"inner_light", 0.9)
		if n.name == &"Edge":
			var em := StandardMaterial3D.new()
			em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			em.albedo_color = Color(1.0, 0.07, 0.04)
			gi.material_override = em
	return root
