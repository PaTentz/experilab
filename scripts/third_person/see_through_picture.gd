class_name SeeThroughPicture
extends SubViewport
## The enemies you see through in third person (ThirdPersonSeeThrough), drawn as they always are: ink, flat paint, the black line round them. Half see-through they'd be drawn after the
## comic's last pass, which then makes nothing of them. So while they're in the way they are solid, in a picture of their own, with a last pass of its own
## (assets/shaders/comic/see_through/), and that picture is laid thinly over yours. With nobody in the way it isn't drawn at all.

const ALONE: Shader = preload("res://assets/shaders/comic/see_through/alone.gdshader")
const LAID_OVER: Shader = preload("res://assets/shaders/comic/see_through/laid_over.gdshader")
const MOST := 8          ## so many of them can each be at a point of their own on the way to see-through (laid_over.gdshader); any more go along with the last of these
const ROOM := 0.4        ## metres round their shapes that are drawn too: what waves in its shader, their black line
const OF_THE_PLACE: Array[StringName] = [&"ambient_light_color", &"ambient_light_energy", &"ambient_light_sky_contribution", &"sky", &"sky_rotation", &"fog_enabled", &"fog_mode",
	&"fog_light_color", &"fog_light_energy", &"fog_sun_scatter", &"fog_density", &"fog_aerial_perspective", &"fog_height", &"fog_height_density", &"fog_depth_curve",
	&"fog_depth_begin", &"fog_depth_end"]   ## what of the place's air falls on them. (Its glow and its colours come once, over everything)

var showing := false     ## somebody is in it now
var lights := SeeThroughLights.new()   ## which lights fall on whom in it

var _view: ThirdPersonCamera
var _eye := Camera3D.new()
var _alone := ShaderMaterial.new()   # its last pass
var _over := ShaderMaterial.new()    # lays it over yours
var _over_it: MeshInstance3D
var _says: Array[StringName] = []    # what the comic's last pass can be told
var _place: Environment              # the place's air, and this picture's
var _air: Environment


func _init(view: ThirdPersonCamera) -> void:
	name = "SeeThrough"
	_view = view
	use_hdr_2d = true   # (its spots are numbers: they have to come out as they went in)
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_alone.shader = ALONE
	_alone.render_priority = 127   # (after a flash that lies over one of them: that would spoil its numbers)
	_alone.set_shader_parameter(&"layer", Layers.SEEN_THROUGH)
	_over.shader = LAID_OVER
	_over.set_shader_parameter(&"alone", get_texture())
	for u: Dictionary in _alone.shader.get_shader_uniform_list():
		if u["type"] != TYPE_OBJECT and not u["name"] in ["where", "layer"]:
			_says.append(StringName(u["name"]))
	_eye.cull_mask = Layers.SEEN_THROUGH
	_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_eye)
	add_child(_sheet(_alone, Layers.SEEN_THROUGH))
	_over_it = _sheet(_over, Layers.WORLD)
	add_child(_over_it)
	_over_it.sorting_use_aabb_center = false   # (it's drawn as if it stood where they do: `draw`)
	_over_it.visible = false


func _ready() -> void:
	_eye.make_current()
	_fit()
	render_target_update_mode = SubViewport.UPDATE_ONCE   # (once now: the first enemy in the way doesn't make you wait for it)


func _exit_tree() -> void:
	lights.let_go()


static func _sheet(m: ShaderMaterial, layer: int) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	var s := MeshInstance3D.new()
	s.mesh = q
	s.material_override = m
	s.layers = layer
	s.custom_aabb = AABB(Vector3.ONE * -50000.0, Vector3.ONE * 100000.0)   # (it's never out of sight)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return s


## Can this piece be in it? Not one that's see-through by itself (a glass eye, a glint): that is drawn after any last pass.
static func can_hold(g: GeometryInstance3D) -> bool:
	if not (g is MeshInstance3D or g is MultiMeshInstance3D or g is GPUParticles3D or g is CPUParticles3D) or g.transparency > 0.0 \
			or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return false
	var made := ComicWorld.made_of(g)
	made.erase(g.material_overlay)
	return made.is_empty() or not made.all(func(m: Material) -> bool: return is_see_through(m))


static func is_see_through(m: Material) -> bool:
	if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
		return _ends_see_through((m as ShaderMaterial).shader)
	var b := m as BaseMaterial3D
	return b != null and (b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.blend_mode != BaseMaterial3D.BLEND_MODE_MIX or b.no_depth_test)


static var _asked := {}   # a shader's id -> [how long its text is (it changes with the comic), is what it draws see-through?]
static func _ends_see_through(s: Shader) -> bool:
	var h := s.get_instance_id()
	var code := s.code
	if not _asked.has(h) or _asked[h][0] != code.length():
		var lines := "\n".join(Array(code.split("\n")).map(func(l: String) -> String: return l.get_slice("//", 0)))
		_asked[h] = [code.length(), RegEx.create_from_string("\\bALPHA\\b|hint_screen_texture|hint_depth_texture|\\bblend_(add|sub|mul|premul_alpha)\\b|\\bdepth_test_disabled\\b").search(lines) != null]
	return _asked[h][1]


## Which layers a piece of one that these lights reach (SeeThroughLights.reach) is on: only this picture has it, with the light on a boss alone if it's his.
static func layers_for(g: GeometryInstance3D, its_lights: int) -> int:
	return Layers.SEEN_THROUGH | (g.layers & Layers.BOSS_LIGHT) | its_lights


## Each frame while somebody is in it, once your camera stands. who: how much of each you still see (0..1), the box round it, what lies over the whole of it (the white of a hit).
## far: metres off. What's see-through further away than that (a neon sign, a beam of light) is behind them, what's nearer is in front.
func draw(who: Array[float], boxes: Array[AABB], over: Array[Color], far: float) -> void:
	if who.is_empty():
		if showing:
			showing = false
			_over_it.visible = false
			render_target_update_mode = SubViewport.UPDATE_DISABLED
			lights.let_go()
		return
	if not showing:
		showing = true
		_over_it.visible = true
		render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_fit()
	_eye.global_transform = _view.global_transform
	_eye.keep_aspect = _view.keep_aspect
	_eye.h_offset = _view.h_offset
	_eye.v_offset = _view.v_offset
	_eye.set_perspective(_view.fov, _view.near, _view.far)
	_over_it.global_position = _view.global_position - _view.global_basis.z * far
	_as_the_last_pass()
	_breathe()
	var all := boxes[0]
	var middle := PackedVector4Array()
	var shows := PackedFloat32Array()
	var lies := PackedVector4Array()
	for i in who.size():
		all = all.merge(boxes[i])
		if i < MOST:
			var c := boxes[i].get_center()
			middle.append(Vector4(c.x, c.y, c.z, maxf(boxes[i].size.length() * 0.5, 0.1)))
			shows.append(who[i])
			var c_over := over[i].srgb_to_linear()
			lies.append(Vector4(c_over.r, c_over.g, c_over.b, over[i].a))
	middle.resize(MOST)
	shows.resize(MOST)
	lies.resize(MOST)
	_over.set_shader_parameter(&"many", mini(who.size(), MOST))
	_over.set_shader_parameter(&"middle", middle)
	_over.set_shader_parameter(&"shows", shows)
	_over.set_shader_parameter(&"over", lies)
	var where := _where(all.grow(ROOM))
	_over.set_shader_parameter(&"where", where)
	_alone.set_shader_parameter(&"where", where)


# As big as yours, dot for dot.
func _fit() -> void:
	var yours := _view.get_viewport()
	var want := Vector2i((Vector2(yours.size) * yours.scaling_3d_scale).max(Vector2(2, 2)))
	if size != want:
		size = want
	msaa_3d = yours.msaa_3d
	positional_shadow_atlas_size = yours.positional_shadow_atlas_size
	positional_shadow_atlas_16_bits = yours.positional_shadow_atlas_16_bits


# How dark it is here, how thick the lines are, who burns red: all as over the whole picture.
func _as_the_last_pass() -> void:
	var last := ComicLook.last_pass()
	if last == null:
		return
	for s in _says:
		var v: Variant = last.get_shader_parameter(s)
		if not is_same(v, _alone.get_shader_parameter(s)):
			_alone.set_shader_parameter(s, v)
	_over.set_shader_parameter(&"ink", last.get_shader_parameter(&"ink"))


# The place's light and fog fall on them here too. Skies changes those all the time.
func _breathe() -> void:
	var now := _view.get_world_3d().environment
	if now == null:
		_eye.environment = null
		_place = null
		return
	if now != _place:
		_place = now
		_air = now.duplicate() as Environment
		_air.background_mode = Environment.BG_COLOR
		_air.background_color = Color.BLACK
		_air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		_air.tonemap_exposure = 1.0
		_air.tonemap_white = 1.0
		for costly: StringName in [&"glow_enabled", &"adjustment_enabled", &"ssao_enabled", &"ssil_enabled", &"ssr_enabled", &"sdfgi_enabled", &"volumetric_fog_enabled"]:
			_air.set(costly, false)
		_eye.environment = _air
	for p in OF_THE_PLACE:
		var v: Variant = now.get(p)
		if not is_same(v, _air.get(p)):
			_air.set(p, v)
	var sky := now.background_mode == Environment.BG_SKY
	_air.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if sky and now.ambient_light_source == Environment.AMBIENT_SOURCE_BG else now.ambient_light_source
	_air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if sky and now.reflected_light_source == Environment.REFLECTION_SOURCE_BG else now.reflected_light_source


# The part of the screen this box covers (left, top, right, bottom: 0 to 1). All of it, if the camera is in the box or right at it.
func _where(box: AABB) -> Vector4:
	var to := _view.get_camera_projection() * Projection(_view.get_camera_transform().affine_inverse())
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for i in 8:
		var c := box.get_endpoint(i)
		var at := to * Vector4(c.x, c.y, c.z, 1.0)
		if at.w < _view.near * 2.0:
			return Vector4(0.0, 0.0, 1.0, 1.0)
		var uv := Vector2(at.x, -at.y) / at.w * 0.5 + Vector2(0.5, 0.5)
		lo = lo.min(uv)
		hi = hi.max(uv)
	return Vector4(lo.x, lo.y, hi.x, hi.y)
