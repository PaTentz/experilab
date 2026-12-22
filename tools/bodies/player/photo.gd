extends SceneTree
const HERE := "res://tools/bodies/player/"
var cam: Camera3D
func _sun(deg: Vector3, e: float, c: Color, shadow: bool) -> DirectionalLight3D:
	var s := DirectionalLight3D.new()
	s.rotation_degrees = deg
	s.light_energy = e
	s.light_color = c
	s.shadow_enabled = shadow
	s.directional_shadow_max_distance = 14.0
	root.add_child(s)
	return s
func _snap(n: String, from: Vector3, to: Vector3, fov: float) -> void:
	cam.global_position = from
	cam.look_at(to)
	cam.fov = fov
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OS.get_environment("OUT") + "/" + n + ".jpg", 0.94)
func _initialize() -> void:
	await process_frame
	root.msaa_3d = Viewport.MSAA_DISABLED
	root.scaling_3d_scale = 2.0
	var H: GDScript = load(HERE + "body.gd")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.105, 0.098, 0.100)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.80, 0.76, 0.78)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	_sun(Vector3(-24, 152, 0), 1.45, Color(1.0, 0.86, 0.70), true)   # the moon, behind him
	_sun(Vector3(-38, -42, 0), 1.25, Color(0.93, 0.88, 0.90), true)   # a little from the front
	_sun(Vector3(-4, 112, 0), 0.55, Color(0.55, 0.70, 1.0), false)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.050, 0.047, 0.048)
	gm.roughness = 1.0
	gm.metallic_specular = 0.0
	ground.material_override = gm
	root.add_child(ground)
	var back := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(40, 24)
	back.mesh = qm
	back.position = Vector3(0, 6, -9)
	var bs := Shader.new()
	bs.code = "shader_type spatial; render_mode unshaded, shadows_disabled; float h(vec2 p){uvec2 q=uvec2(ivec2(p)+ivec2(4096))*uvec2(1597334673u,3812015801u);return float((q.x^q.y)*1597334673u)/4294967295.0;} float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);} float c(vec2 p){float a=0.5,s=0.0;for(int i=0;i<6;i++){s+=a*n(p);p=p*2.03+3.1;a*=0.5;}return s;} void fragment(){vec2 p=UV*vec2(40.0,24.0); float k=c(p*0.55+c(p*0.4)*2.0); float d=length(p-vec2(21.9,13.6)); ALBEDO=mix(vec3(0.018,0.016,0.017),vec3(0.085,0.070,0.064),smoothstep(0.3,0.75,k))*(0.75+1.6*exp(-d*0.32));}"
	var bsm := ShaderMaterial.new()
	bsm.shader = bs
	back.material_override = bsm
	root.add_child(back)
	var moon := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.15
	ball.height = 2.3
	moon.mesh = ball
	moon.rotation_degrees = Vector3(20, 90, 0)
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(0.52, 0.43, 0.35)
	var ms := Shader.new()
	ms.code = bs.code.get_slice("void fragment", 0) + "void fragment(){vec2 p=UV*vec2(26.0,13.0); float k=c(p)*0.6+c(p*3.0)*0.4; ALBEDO=mix(vec3(0.13,0.095,0.07),vec3(0.42,0.33,0.25),smoothstep(0.28,0.62,k));}"
	var msm := ShaderMaterial.new()
	msm.shader = ms
	moon.material_override = msm
	root.add_child(moon)
	cam = Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	var pose := OS.get_environment("POSE")
	if pose == "hunt":
		var h: Node3D = H.make("hunt")
		h.rotation.y = PI + 0.12
		root.add_child(h)
		moon.position = Vector3(0.75, 3.0, -4.2)
		await _snap("hunt", Vector3(-0.15, 0.50, 3.5), Vector3(0.20, 1.13, 0), 38.5)
		await _snap("hunt_top", Vector3(0.05, 1.50, 1.55), Vector3(-0.02, 1.52, 0), 40.0)
	elif pose == "run":
		moon.visible = false
		var r: Node3D = H.make("run")
		r.rotation.y = PI * 0.5
		root.add_child(r)
		await _snap("run", Vector3(0.35, 0.75, 4.4), Vector3(0.28, 0.82, 0), 30.0)
		r.rotation.y = PI * 0.83
		await _snap("run_front", Vector3(0.1, 0.55, 3.6), Vector3(-0.05, 0.95, 0), 34.0)
	else:
		moon.visible = false
		for k in 3:
			var m: Node3D = H.make("ready")
			m.transform = Transform3D(Basis(Vector3.UP, [PI, PI * 0.5, 0.0][k]), Vector3([-1.45, 0.05, 1.45][k], 0, 0))
			root.add_child(m)
		await _snap("boots", Vector3(-1.95, 0.50, 1.6), Vector3(-1.46, 0.19, 0), 25.0)
		await _snap("boots_side", Vector3(-0.05, 0.30, 2.0), Vector3(0.05, 0.15, 0), 22.0)
		await _snap("boots_top", Vector3(-1.75, 1.00, 1.15), Vector3(-1.48, 0.06, 0.16), 24.0)
		await _snap("boots_bent", Vector3(-0.95, 0.55, 1.25), Vector3(0.22, 0.13, -0.05), 20.0)
		await _snap("sheet", Vector3(0.05, 1.10, 6.4), Vector3(0.05, 0.98, 0), 24.5)
	quit()
