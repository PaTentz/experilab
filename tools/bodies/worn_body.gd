extends SceneTree
## Makes assets/models/blade/worn.res: one of the bodies the first boss has worn, hung up empty (the hall's HangingBodies). It's the boss's own
## body (blade.js), without what's inside: flat, the head down, the arms and legs hanging, no right forearm (that's where the blade was).
##   godot --headless --path . -s tools/bodies/worn_body.gd

const FROM := "res://assets/models/blade/%s.res"
const LOOK := "res://assets/materials/blade/worn.tres"   ## (his skin, without the light round its edge: they're dead, nothing in them)
const HOOK := Vector3(0, 2.5, 0.16)   ## (between its shoulders: the mesh's middle is here, so it swings from here)


func _init() -> void:
	var st := SurfaceTool.new()
	var flat := Transform3D(Basis.from_scale(Vector3(0.94, 1.05, 0.55)), Vector3.ZERO)
	var bow := Basis(Vector3.RIGHT, deg_to_rad(-16))
	var up := Transform3D(Basis(), -HOOK)
	var chest := Transform3D(bow, HOOK) * up * Transform3D(Basis(), Vector3(0, 2.02, 0.02))
	var put := {
		"chest": chest,
		"head": chest * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-62)) * Basis(Vector3.BACK, deg_to_rad(14)), Vector3(0, 0.56, -0.04)),
		"belly": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-5)), Vector3(0, 1.60, -0.04)),
		"hips": Transform3D(Basis(Vector3.RIGHT, deg_to_rad(4)), Vector3(0, 1.48, -0.03)),
	}
	for s: float in [1.0, -1.0]:
		var r := "r" if s > 0.0 else "l"
		var leg := Transform3D(Basis(Vector3.BACK, deg_to_rad(2.5 * s)) * Basis(Vector3.RIGHT, deg_to_rad(3.0 * s)), Vector3(0.12 * s, 1.44, -0.03))
		put["thigh_" + r] = leg
		var shin := leg * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(6 + 4 * s)), Vector3(0, -0.70, 0))
		put["shin_" + r] = shin
		put["foot_" + r] = shin * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-58)), Vector3(0, -0.68, 0))
		var arm := Transform3D(Basis(Vector3.BACK, deg_to_rad(4.0 * s)), chest * Vector3(0.30 * s, 0.46, 0.01))
		put["arm_" + r] = arm
		if s < 0.0:
			var fore := arm * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-7)), Vector3(0, -0.70, 0))
			put["forearm_l"] = fore
			put["hand_l"] = fore * Transform3D(Basis(), Vector3(0, -0.70, 0))
	var look: Material = null
	var format := 0
	for n: String in put:
		var m := load(FROM % n) as ArrayMesh
		for i in m.get_surface_count():
			look = m.surface_get_material(i) if look == null else look
			format = m.surface_get_format(i)
			print(n, " surface ", i, " ", m.surface_get_material(i).resource_path if m.surface_get_material(i) != null else "-", " points ", (m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), " ", m.get_aabb())
			st.append_from(m, i, up * flat * (put[n] as Transform3D))
	st.set_material(load(LOOK))
	var out := st.commit(null, format & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS - 1))
	print("made ", out.get_aabb(), " ", ResourceSaver.save(out, "res://assets/models/blade/worn.res", ResourceSaver.FLAG_COMPRESS))
	quit()
