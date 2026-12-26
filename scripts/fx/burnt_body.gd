class_name BurntBody
extends RigidBody3D
## A dead body burning away like paper (Fx.burn_away): one fire across all its parts, from where it was
## hit and from its far ends, until nothing is left. Only a look: it hurts nobody, nobody bumps into it.

const SHADER := preload("res://assets/shaders/burn_away.gdshader")
const FLAKE := preload("res://assets/shaders/burn_flake.gdshader")
const FLESH := preload("res://assets/shaders/flesh.gdshader")
const SPOTS := 240   ## points on its skin that tell how far the fire has to go (at least)

var born := 0.0      ## Fx.now() when it was made (the blast that killed it doesn't throw it a second time)
var burn := 0.0      ## how much of it is gone, 0..1
var _look: BurntKillLook
var _t := 0.0
var _mats: Array[ShaderMaterial] = []
var _spots := PackedVector3Array()   ## on its skin (body space), the first to burn first
var _far := PackedFloat32Array()     ## how far the fire goes to get to each (m)
var _reach := 1.0
var _next := 0
var _count := 0
var _flakes: MultiMeshInstance3D
var _flake_mat: ShaderMaterial
var _light: OmniLight3D


## It catches fire at `at` (world). Call once it's in the tree with its parts.
func ignite(look: BurntKillLook, at: Vector3, strength: float) -> void:
	_look = look
	born = Fx.now()
	var shift := Vector3(randf(), randf(), randf()) * 100.0
	var parts: Array[MeshInstance3D] = []
	for n in get_children():
		if n is MeshInstance3D:
			parts.append(n as MeshInstance3D)
	_find_spots(parts)
	var starts := _starts(to_local(at))
	_measure(starts)
	starts.resize(8)
	for m in parts:
		for s in m.mesh.get_surface_count():
			var mat := _burning(PixelLook.own(m.get_active_material(s)))
			mat.set_shader_parameter("to_body", Projection(m.transform))
			mat.set_shader_parameter("starts", starts)
			mat.set_shader_parameter("start_count", clampi(look.starts, 1, 8))
			mat.set_shader_parameter("reach", _reach)
			mat.set_shader_parameter("shift", shift)
			mat.set_shader_parameter("ragged", look.ragged)
			mat.set_shader_parameter("grain", look.grain)
			mat.set_shader_parameter("line", look.edge * 0.01)
			mat.set_shader_parameter("scorch", look.scorch * 0.01)
			mat.set_shader_parameter("glow", look.glow)
			mat.set_shader_parameter("fire", look.color)
			m.set_surface_override_material(s, mat)
			_mats.append(mat)
		m.material_override = null
	if look.light > 0.0:
		_light = OmniLight3D.new()
		_light.light_color = look.color
		_light.omni_range = 7.0
		_light.light_energy = 0.0
		_light.set_meta(&"full", look.light * strength)
		add_child(_light)
	if look.flakes > 0:
		_make_flakes(strength)


func _process(delta: float) -> void:
	if _look == null:
		return
	_t += delta
	var k := clampf((_t - _look.wait) / _look.burn_time, 0.0, 1.0)
	burn = pow(k, 1.25)   # (it catches slowly, then runs)
	for m in _mats:
		m.set_shader_parameter("burn", burn)
	if _light != null:
		_light.light_energy = float(_light.get_meta(&"full")) * sin(k * PI) * (0.85 + 0.15 * sin(_t * 23.0) * sin(_t * 9.0))
	if _flakes != null:
		_flake_mat.set_shader_parameter("now", _t)
		_shed()
	if k >= 1.0:
		for c in get_children():
			if c is MeshInstance3D:
				(c as MeshInstance3D).visible = false
		if _flakes == null or _t >= _look.wait + _look.burn_time + _look.flake_time * 1.5:
			queue_free()


func _exit_tree() -> void:
	if is_instance_valid(_flakes):
		_flakes.queue_free()


# Points spread over its skin, each face by its size. (Its meshes were read from the graphics card as it came
# into the fight: BodyCutter.warm. Read now, it would stutter.)
func _find_spots(parts: Array[MeshInstance3D]) -> void:
	var tri := PackedVector3Array()
	var sum := PackedFloat32Array()
	var all := 0.0
	for m in parts:
		for surface: Dictionary in BodyCutter.points_of(m.mesh):
			var v: PackedVector3Array = m.transform * (surface["v"] as PackedVector3Array)
			var idx: PackedInt32Array = surface["idx"]
			var every := maxi(int(idx.size() / 1200.0), 1)   # (a sculpted or a drawn one has too many faces: some of them)
			for i in range(0, idx.size() - 2, 3 * every):
				var a := v[idx[i]]
				var b := v[idx[i + 1]]
				var c := v[idx[i + 2]]
				all += (b - a).cross(c - a).length() * every   # (for the ones left out too)
				tri.append(a)
				tri.append(b)
				tri.append(c)
				sum.append(all)
	if all <= 0.0:
		return
	for i in maxi(SPOTS, _look.flakes):
		var j := mini(sum.bsearch(randf() * all), sum.size() - 1) * 3
		var u := sqrt(randf())
		var v := randf()
		_spots.append(tri[j] * (1.0 - u) + tri[j + 1] * u * (1.0 - v) + tri[j + 2] * u * v)


# Where it catches fire: nearest to the blast, then each time the spot farthest from all the others (its ends).
func _starts(at: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array([at])
	if _spots.is_empty():
		return out
	for p in _spots:
		if p.distance_squared_to(at) < out[0].distance_squared_to(at) or out[0] == at:
			out[0] = p
	while out.size() < clampi(_look.starts, 1, 8):
		var best := _spots[0]
		var most := -1.0
		for p in _spots:
			var d := _nearest(p, out)
			if d > most:
				most = d
				best = p
		out.append(best)
	return out


func _nearest(p: Vector3, to: PackedVector3Array) -> float:
	var d := INF
	for s in to:
		d = minf(d, p.distance_to(s))
	return d


func _measure(starts: PackedVector3Array) -> void:
	var order := []
	_reach = 0.05
	for p in _spots:
		var d := _nearest(p, starts)
		_reach = maxf(_reach, d)
		order.append([d, p])
	order.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_spots.clear()
	for o: Array in order:
		_far.append(o[0])
		_spots.append(o[1])


# The part's own look, carried over to the burning one.
static func _burning(was: Material) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	var flesh := was as ShaderMaterial
	if flesh != null and flesh.shader == FLESH:
		mat.set_shader_parameter("base", flesh.get_shader_parameter("meat"))
		mat.set_shader_parameter("bone", flesh.get_shader_parameter("bone"))
		mat.set_shader_parameter("flesh", true)
		mat.set_shader_parameter("rough", 0.35)
	var b := was as BaseMaterial3D
	if b != null:
		mat.set_shader_parameter("base", b.albedo_color)
		if b.albedo_texture != null:
			mat.set_shader_parameter("base_tex", b.albedo_texture)
		mat.set_shader_parameter("metal", b.metallic)
		mat.set_shader_parameter("rough", b.roughness)
		mat.set_shader_parameter("plain", b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED)
		if b.emission_enabled:
			mat.set_shader_parameter("shine", b.emission)
			mat.set_shader_parameter("shine_power", b.emission_energy_multiplier)
	return mat


func _make_flakes(strength: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_flake_mat = ShaderMaterial.new()
	_flake_mat.shader = FLAKE
	_flake_mat.set_shader_parameter("life", _look.flake_time)
	_flake_mat.set_shader_parameter("rise", _look.flake_rise)
	_flake_mat.set_shader_parameter("glow", _look.glow)
	_flake_mat.set_shader_parameter("fire", _look.color)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = _look.flakes
	mm.visible_instance_count = 0
	_flakes = MultiMeshInstance3D.new()
	_flakes.multimesh = mm
	_flakes.material_override = _flake_mat
	_flakes.transparency = 1.0 - strength
	_flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flakes.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)   # (they're wherever it goes)
	_flakes.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # (put there while a picture is made, not in a step)
	get_parent().add_child(_flakes)


# The fire went over some more of its skin: a flake comes off each of those spots.
func _shed() -> void:
	var wide := _look.ragged * _reach
	var now := lerpf(-0.3 * wide - _look.edge * 0.01, _reach + 0.4 * wide, burn)
	var mm := _flakes.multimesh
	var here := get_global_transform_interpolated()
	var every := maxf(float(_spots.size()) / maxf(_look.flakes, 1), 1.0)
	while _next < _spots.size() and _far[_next] <= now:
		if _count < mm.instance_count and float(_count) * every <= float(_next):
			mm.set_instance_transform(_count, Transform3D(Basis.IDENTITY, here * _spots[_next]))
			mm.set_instance_custom_data(_count, Color(_t, randf(), randf(), _look.flake_size * 0.01 * randf_range(0.4, 1.2)))
			_count += 1
			mm.visible_instance_count = _count
		_next += 1
