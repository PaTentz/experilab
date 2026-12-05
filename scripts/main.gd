extends Node3D
## Greybox test arena. Builds input map, lighting, level geometry, targets,
## player and HUD entirely from code so everything is easy to tweak.

const PlayerScript := preload("res://scripts/player.gd")
const TargetScript := preload("res://scripts/target.gd")
const HudScript := preload("res://scripts/hud.gd")
const FxScript := preload("res://scripts/fx.gd")

const SPAWN := Vector3(0.0, 1.0, 34.0)

var _checker: ImageTexture


func _ready() -> void:
	randomize()
	var fx = FxScript.new()
	fx.name = "Fx"
	add_child(fx)
	_setup_input()
	_build_environment()
	_make_checker()
	_build_arena()
	_spawn_targets()

	var player = PlayerScript.new()
	player.name = "Player"
	player.spawn_point = SPAWN
	add_child(player)
	player.global_position = SPAWN

	var layer := CanvasLayer.new()
	add_child(layer)
	var hud = HudScript.new()
	hud.player = player
	layer.add_child(hud)


# ---------------------------------------------------------------- input

func _setup_input() -> void:
	_bind_keys("move_forward", [KEY_W, KEY_UP])
	_bind_keys("move_back", [KEY_S, KEY_DOWN])
	_bind_keys("move_left", [KEY_A, KEY_LEFT])
	_bind_keys("move_right", [KEY_D, KEY_RIGHT])
	_bind_keys("jump", [KEY_SPACE])
	_bind_keys("slide", [KEY_CTRL, KEY_C])
	_bind_keys("dash", [KEY_SHIFT])
	_bind_mouse("fire", MOUSE_BUTTON_LEFT)


func _bind_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k: Key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _bind_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------- look

func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.3, 0.55, 1.0)
	sky_mat.sky_horizon_color = Color(0.8, 0.9, 1.0)
	sky_mat.ground_horizon_color = Color(0.8, 0.9, 1.0)
	sky_mat.ground_bottom_color = Color(0.45, 0.4, 0.7)
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.1
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.2

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0   # arena-sized, so shadow texels aren't wasted
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)


func _make_checker() -> void:
	# 64x64 two-tone checker; world-space triplanar mapping gives every surface
	# a grid, which is what makes speed readable.
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(1, 1, 1))
	var dark := Color(0.8, 0.8, 0.86)
	img.fill_rect(Rect2i(0, 0, 32, 32), dark)
	img.fill_rect(Rect2i(32, 32, 32, 32), dark)
	img.generate_mipmaps()
	_checker = ImageTexture.create_from_image(img)


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = _checker
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.25, 0.25, 0.25)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.roughness = 0.9
	return m


func _box(pos: Vector3, size: Vector3, color: Color, rot_deg := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	var mesh_inst := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_inst.mesh = mesh
	mesh_inst.material_override = _mat(color)
	body.add_child(mesh_inst)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	add_child(body)
	body.position = pos
	body.rotation_degrees = rot_deg
	return body


# ---------------------------------------------------------------- level

func _build_arena() -> void:
	var floor_c := Color(0.55, 0.88, 0.62)
	var wall_c := Color(1.0, 0.76, 0.45)
	var ramp_c := Color(1.0, 0.55, 0.72)
	var plat_c := Color(0.6, 0.7, 1.0)
	var block_c := Color(0.95, 0.95, 0.5)

	# Floor + outer walls
	_box(Vector3(0, -0.5, 0), Vector3(92, 1, 92), floor_c)
	_box(Vector3(0, 5, -46), Vector3(94, 12, 1), wall_c)
	_box(Vector3(0, 5, 46), Vector3(94, 12, 1), wall_c)
	_box(Vector3(-46, 5, 0), Vector3(1, 12, 94), wall_c)
	_box(Vector3(46, 5, 0), Vector3(1, 12, 94), wall_c)

	# Two towers: ramp up, platform, ramp down. Slide down them for speed.
	for side: float in [-1.0, 1.0]:
		var x := 24.0 * side
		_box(Vector3(x, 2.16, 10.0), Vector3(8, 0.5, 14), ramp_c, Vector3(20, 0, 0))
		_box(Vector3(x, 4.3, -1.6), Vector3(10, 1, 10), plat_c)
		_box(Vector3(x, 2.16, -13.2), Vector3(8, 0.5, 14), ramp_c, Vector3(-20, 0, 0))

	# Center launch ramp (nothing on top: you fly off it)
	_box(Vector3(0, 1.3, 8), Vector3(10, 0.5, 10), ramp_c, Vector3(15, 0, 0))

	# High sniper perch at the back
	_box(Vector3(0, 6.5, -32), Vector3(12, 1, 8), plat_c)

	# Pillars and low cover to weave around
	for p: Vector3 in [Vector3(-10, 3, -22), Vector3(10, 3, -22), Vector3(-34, 3, 24), Vector3(34, 3, 24)]:
		_box(p, Vector3(3, 6, 3), wall_c)
	for c: Vector3 in [Vector3(-12, 0.6, 22), Vector3(12, 0.6, 22), Vector3(0, 0.6, -12), Vector3(-30, 0.6, -30), Vector3(30, 0.6, -30)]:
		_box(c, Vector3(6, 1.2, 1.2), block_c)


func _spawn_targets() -> void:
	# [position, side-to-side move amplitude, color]
	var spots := [
		[Vector3(-8, 0, 0), 0.0, Color(1.0, 0.35, 0.35)],
		[Vector3(8, 0, 0), 0.0, Color(1.0, 0.35, 0.35)],
		[Vector3(0, 0, -20), 6.0, Color(0.7, 0.4, 1.0)],
		[Vector3(-24, 4.8, -1.6), 0.0, Color(1.0, 0.6, 0.2)],
		[Vector3(24, 4.8, -1.6), 0.0, Color(1.0, 0.6, 0.2)],
		[Vector3(-30, 0, -36), 5.0, Color(0.7, 0.4, 1.0)],
		[Vector3(30, 0, -36), 5.0, Color(0.7, 0.4, 1.0)],
		[Vector3(-3, 7.0, -32), 0.0, Color(0.3, 0.8, 1.0)],
		[Vector3(3, 7.0, -32), 0.0, Color(0.3, 0.8, 1.0)],
		[Vector3(-36, 0, 10), 0.0, Color(1.0, 0.35, 0.35)],
		[Vector3(36, 0, 10), 0.0, Color(1.0, 0.35, 0.35)],
	]
	for s: Array in spots:
		var t = TargetScript.new()
		t.move_amp = s[1]
		t.color = s[2]
		t.position = s[0]
		add_child(t)
