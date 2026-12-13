@tool
class_name ConditionLook
extends Node3D
## How a body shows its conditions (docs/conditions.md): what drifts off it (flames rise, drips
## fall, sparks jump), a see-through coat (ice, an oil sheen) and a few small names over its
## head. The same look on a kit enemy and on a friend online (RemotePlayer), from the files.
## Sits at the body's feet; `height` and `radius` are the body's size.

const MAX_BADGES := 3   ## names over the head at most (the strongest first)
const RING_SHADER := preload("res://assets/shaders/condition_ring.gdshader")   ## a meter filling (show_meters)

static var _dot: Texture2D

var height := 1.8
var radius := 0.45
var _bits := {}      ## ConditionDef -> its particles node
var _coat: MeshInstance3D
var _badges: Array[Label3D] = []
var _shown: Array[ConditionDef] = []
var _rings := {}     ## ConditionDef -> its build-up ring (show_meters)
var meter_height := -1.0   ## where the rings sit over the feet (a kit enemy: its small health bar's height); below 0 = over the head


## Put a look on `body` (at its feet), sized like its hit capsule.
static func put_on(body: Node3D) -> ConditionLook:
	var l := ConditionLook.new()
	l.name = "ConditionLook"
	var cap := Combat.hit_capsule(body) if body.is_inside_tree() else []
	if cap.size() >= 3:
		l.height = maxf((cap[1] as Vector3).y - (cap[0] as Vector3).y + float(cap[2]) * 2.0, 0.5)
		l.radius = maxf(float(cap[2]), 0.2)
	if body is Fighter and (body as Fighter).def != null:
		l.meter_height = (body as Fighter).def.head_height + 0.7   # (FightUI's small bar)
	body.add_child(l)
	return l


## Show these conditions (a body's Conditions.shown(): strongest first).
func show_list(list: Array[ConditionDef]) -> void:
	if list == _shown:
		return
	_shown = list.duplicate()
	for d: ConditionDef in _bits.keys():
		if not list.has(d):
			(_bits[d] as Node).queue_free()
			_bits.erase(d)
	var coat_def: ConditionDef = null
	for d in list:
		if d.particles != ConditionDef.Particles.NONE and not _bits.has(d):
			_bits[d] = _make_particles(d)
		if d.coat > 0.0 and (coat_def == null or d.coat > coat_def.coat):
			coat_def = d
	_set_coat(coat_def)
	var names: Array[ConditionDef] = []
	for d in list:
		if d.badge and names.size() < MAX_BADGES:
			names.append(d)
	while _badges.size() < names.size():
		var b := Label3D.new()
		b.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		b.no_depth_test = true
		b.fixed_size = true
		b.pixel_size = 0.0011
		b.font_size = 22
		b.outline_size = 6
		b.outline_modulate = Color(0.04, 0.03, 0.06, 0.9)
		b.render_priority = 3
		add_child(b)
		_badges.append(b)
	for i in _badges.size():
		var b := _badges[i]
		b.visible = i < names.size()
		if b.visible:
			b.text = names[i].label().to_upper()
			b.modulate = names[i].color.lightened(0.15)
			b.position = Vector3(0.0, height + 0.35 + 0.22 * float(i), 0.0)


## Online: show the conditions in these slots (ConditionDef.net_slot bits).
func show_bits(bits: int) -> void:
	var list: Array[ConditionDef] = []
	if bits != 0:
		for slot in 6:
			if bits & (1 << slot):
				var d := ConditionBook.main().in_slot(slot)
				if d != null:
					list.append(d)
	list.sort_custom(func(a: ConditionDef, b: ConditionDef) -> bool: return a.priority > b.priority)
	show_list(list)


func _make_particles(d: ConditionDef) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 14
	p.lifetime = 0.8
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(radius, height * 0.45, radius)
	p.position = Vector3(0.0, height * 0.5, 0.0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.12, 0.12)
	var mat := soft_material()
	mesh.material = mat
	p.mesh = mesh
	var fade := Gradient.new()
	fade.set_color(0, Color(d.color, 0.95))
	fade.set_color(1, Color(d.color, 0.0))
	p.color_ramp = fade
	match d.particles:
		ConditionDef.Particles.FLAMES:
			p.direction = Vector3.UP
			p.spread = 12.0
			p.gravity = Vector3(0, 2.5, 0)
			p.initial_velocity_min = 0.8
			p.initial_velocity_max = 1.8
			p.amount = 26
			p.lifetime = 0.65
			mesh.size = Vector2(0.32, 0.32)
			p.scale_amount_min = 0.5
			p.scale_amount_max = 1.3
		ConditionDef.Particles.DRIPS:
			p.direction = Vector3.DOWN
			p.spread = 5.0
			p.gravity = Vector3(0, -9.0, 0)
			p.initial_velocity_min = 0.0
			p.initial_velocity_max = 0.3
			p.amount = 10
			mesh.size = Vector2(0.1, 0.16)
		ConditionDef.Particles.SPARKS:
			p.direction = Vector3.UP
			p.spread = 180.0
			p.gravity = Vector3.ZERO
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 4.0
			p.lifetime = 0.18
			p.amount = 16
			mesh.size = Vector2(0.12, 0.12)
		ConditionDef.Particles.FROST:
			p.direction = Vector3.UP
			p.spread = 180.0
			p.gravity = Vector3(0, -0.4, 0)
			p.initial_velocity_min = 0.1
			p.initial_velocity_max = 0.4
			p.lifetime = 1.2
			p.amount = 12
			mesh.size = Vector2(0.14, 0.14)
		_:   # MOTES: slow specks round it
			p.direction = Vector3.UP
			p.spread = 180.0
			p.gravity = Vector3(0, 0.3, 0)
			p.initial_velocity_min = 0.1
			p.initial_velocity_max = 0.3
			p.lifetime = 1.0
			p.amount = 8
	add_child(p)
	p.emitting = true
	return p


func _set_coat(d: ConditionDef) -> void:
	if d == null:
		if _coat != null:
			_coat.visible = false
		return
	if _coat == null:
		_coat = MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		_coat.mesh = cap
		_coat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_coat)
	var c := _coat.mesh as CapsuleMesh
	c.radius = radius * 1.15
	c.height = maxf(height * 1.04, c.radius * 2.0)
	_coat.position = Vector3(0.0, height * 0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(d.color, d.coat)
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	_coat.material_override = mat
	_coat.visible = true


## A soft round dot (bright middle, fading edge): every condition particle and cloud puff uses it.
static func dot() -> Texture2D:
	if _dot == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_dot = t
	return _dot


## The material for soft glowing particles: the dot, coloured by each particle, facing you.
static func soft_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = dot()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## The meters filling on the body (ConditionDef -> 0..1; Conditions sends them while they fill):
## a small ring per condition, in its colour, filled that far round, right of its small health bar
## (the same size on screen near and far). The two fullest show; the rest wait. Empty: none.
func show_meters(fills: Dictionary) -> void:
	var keys: Array = fills.keys()
	keys.sort_custom(func(a: ConditionDef, b: ConditionDef) -> bool: return float(fills[a]) > float(fills[b]))
	keys = keys.slice(0, 2)
	for d: ConditionDef in _rings.keys():
		if not keys.has(d):
			(_rings[d] as Node).queue_free()
			_rings.erase(d)
	for i in keys.size():
		var d: ConditionDef = keys[i]
		var ring: MeshInstance3D = _rings.get(d)
		if ring == null:
			ring = MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(1.0, 1.0)   # (the shader sizes it in pixels)
			ring.mesh = q
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ring.extra_cull_margin = 4.0
			var m := ShaderMaterial.new()
			m.shader = RING_SHADER
			m.set_shader_parameter("tint", d.color.lightened(0.1))
			m.render_priority = 3
			ring.material_override = m
			add_child(ring)
			_rings[d] = ring
		# Right of the small health bar (its middle; the bar is at most 64 px wide), one after another.
		ring.position = Vector3(0.0, meter_height if meter_height >= 0.0 else height + 0.2, 0.0)
		(ring.material_override as ShaderMaterial).set_shader_parameter("offset_px", Vector2(47.0 + 25.0 * float(i), -2.0))
		(ring.material_override as ShaderMaterial).set_shader_parameter("fill", float(fills[d]))

