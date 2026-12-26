class_name PitShaft
## What a PitRoom's shaft is built of: its rough round wall (smooth to the touch), the black over and under it, and the straight cuts laid on it.

const ROUND := 128       ## corners round the wall you see
const STAVES := 220      ## flat faces round the wall you touch: a little over a metre wide each
const DEPTH := 3.0       ## how far the walls go on under the floor, metres
const WIDER := 4.0       ## the black over and under it goes this much further out than the wall, metres
const CUT_HALF := 0.9    ## how far to each side of a cut its glow is drawn, metres


## How far into the wall the stone goes at corner `v` of it, metres: it's rough.
static func groove(noise: FastNoiseLite, v: int) -> float:
	var at := Vector2.from_angle(v * TAU / ROUND) * 110.0
	return absf(noise.get_noise_2d(at.y, at.x)) * 1.6


## The wall, `radius` metres from the middle and `height` high: what you see, what you touch, and the black where it ends.
static func wall(radius: float, height: float, look: Surface, noise: FastNoiseLite) -> StaticBody3D:
	var seen := MeshInstance3D.new()
	seen.mesh = _wall_mesh(radius, height, noise)
	seen.material_override = look.look() if look != null else null
	seen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	seen.set_instance_shader_parameter(&"rides", 1.0)
	seen.set_instance_shader_parameter(&"dark_up", Vector2(0.45, 0.95) * height)   # (it goes up into the dark: you don't see where it ends)
	var body := StaticBody3D.new()
	body.name = "Shaft"
	body.add_child(seen)
	var lid := _black_lid(radius)
	for y: float in [height, -DEPTH]:   # (no sky over it or under it: it ends in black)
		var m := MeshInstance3D.new()
		m.mesh = lid
		m.position.y = y
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(m)
	var cs := CollisionShape3D.new()
	cs.shape = _wall_shape(radius, height)
	Surface.tag(cs, look)
	body.add_child(cs)
	return body


## The black over you is solid, as the hall's dome is.
static func top(radius: float, height: float, look: Surface) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Top"
	body.set_meta(Layers.NO_SHADOW, true)   # (the light from above stands over it)
	var block := BoxShape3D.new()
	block.size = Vector3((radius + WIDER) * 2.0, 4.0, (radius + WIDER) * 2.0)
	var cs := CollisionShape3D.new()
	cs.shape = block
	cs.position.y = height + 2.0
	Surface.tag(cs, look)
	body.add_child(cs)
	return body


static func _wall_mesh(radius: float, height: float, noise: FastNoiseLite) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ys: Array[float] = [height, height * 0.55, height * 0.3, 0.0, -DEPTH]
	for y in ys:
		var open := 1.0 - smoothstep(0.35, 0.95, maxf(y, 0.0) / height)   # (its top is lost in the dark)
		for i in ROUND + 1:
			var v := i % ROUND
			var a := v * TAU / ROUND
			st.set_color(Color(open, 0.1, 0.1))
			st.add_vertex(Vector3(sin(a), 0, cos(a)) * (radius + groove(noise, v)) + Vector3.UP * y)
	for r in ys.size() - 1:
		for i in ROUND:
			var a := r * (ROUND + 1) + i
			for k: int in [a, a + ROUND + 1, a + 1, a + 1, a + ROUND + 1, a + ROUND + 2]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()


static func _wall_shape(radius: float, height: float) -> ConcavePolygonShape3D:
	var faces := PackedVector3Array()
	var up := Vector3.UP * height
	var low := Vector3.DOWN * DEPTH
	for i in STAVES:
		var a := Vector3(sin(i * TAU / STAVES), 0, cos(i * TAU / STAVES)) * radius
		var b := Vector3(sin((i + 1) * TAU / STAVES), 0, cos((i + 1) * TAU / STAVES)) * radius
		faces.append_array(PackedVector3Array([a + up, a + low, b + up, b + up, a + low, b + low]))
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	return shape


static func _black_lid(radius: float) -> PlaneMesh:
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lid := PlaneMesh.new()
	lid.size = Vector2.ONE * (radius + WIDER) * 2.0
	lid.material = black
	return lid


## A straight cut laid on the round wall, its middle `a` radians round it, `long` metres, leaning `lean` radians from level.
static func cut_mesh(radius: float, a: float, long: float, lean: float, look: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := ceili(long)
	var way := Vector2.from_angle(lean)
	for i in n + 1:
		var p := way * (float(i) / n - 0.5) * long
		var b := a + p.x / radius
		var out := Vector3(sin(b), 0, cos(b))
		var side := (Vector3(cos(b), 0, -sin(b)) * -way.y + Vector3.UP * way.x) * CUT_HALF
		for k in 2:
			st.set_normal(-out)
			st.set_uv(Vector2(CUT_HALF if k == 1 else -CUT_HALF, long * i / n))
			st.set_uv2(Vector2(long, a * 37.0))
			st.add_vertex(out * (radius - 0.05) + Vector3.UP * p.y + side * (1.0 if k == 1 else -1.0))
		if i > 0:
			for v: int in [i * 2 - 2, i * 2 - 1, i * 2, i * 2, i * 2 - 1, i * 2 + 1]:
				st.add_index(v)
	st.set_material(look)
	return st.commit()
