class_name EffectStage
extends Node3D
## Where every one-shot effect hangs (Fx.world()), and what they're all made of: the meshes and materials they share.
## The parts of Fx (SparkBurst, ShotEffects, ExplosionEffects, KillEffects) put their effects up through it, so the
## Lab's Effects Opacity and Effects Fade In reach every one.
##
## A material that fades has to be its own; everything else here is made once and shared, so never change what you get from it.

const SOFT_GLOW := preload("res://assets/shaders/soft_glow.gdshader")
const SOOTY_FIRE := preload("res://assets/shaders/sooty_fire.gdshader")
const SOFT_BULLET := preload("res://assets/shaders/soft_bullet.gdshader")

var box := BoxMesh.new()       ## 1 x 1 x 1 m, stretched to size (bullets and their trails)
var ball := SphereMesh.new()   ## 1 m across, scaled to size (flashes, fire, smoke)

var _bands := {}         ## a ring's width -> its mesh
var _unshaded := {}      ## these four: a colour (and a look's numbers) -> its material
var _see_through := {}
var _soft_still := {}
var _soft_lines := {}
@warning_ignore("unused_private_class_variable")
var _kept: Array[Material] = [unshaded(Color.WHITE), fading(Color.WHITE)]   ## for good, whatever clear() empties: a material's shader goes with the last one that uses it


func _init() -> void:
	name = "FxRoot"
	# Effects are moved every drawn frame (tweens), so they must not be physics-interpolated: they'd step at the physics rate.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 16
	ball.rings = 8


## Every effect there is, gone (a restart). The materials too, or a long session would keep one for every colour there ever was.
func clear() -> void:
	for c in get_children():
		c.queue_free()
	for cache: Dictionary in [_unshaded, _see_through, _soft_still, _soft_lines]:
		cache.clear()


# ---------------------------------------------------------------- putting effects up

## A new effect made of one mesh. `opacity`: how solid it is of its own (1 = as its material is).
func add_mesh(mesh: Mesh, material: Material, opacity := 1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	put_up(m, opacity)
	return m


## Into the world, as solid as it's set and as all effects are.
func put_up(m: GeometryInstance3D, opacity: float) -> void:
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var faint := 1.0 - clampf(opacity * Fx.effects_opacity, 0.0, 1.0)
	m.transparency = faint
	add_child(m)
	if Fx.effects_fade_in > 0.0:
		m.transparency = 1.0
		m.create_tween().tween_property(m, "transparency", faint, Fx.effects_fade_in)


## A flash of light at `at` that dies out over `secs`.
func add_light(at: Vector3, color: Color, reach: float, energy: float, secs: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = reach
	light.light_energy = energy
	light.shadow_enabled = false
	add_child(light)
	light.global_position = at
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, secs)
	tw.tween_callback(light.queue_free)


## Keeps at most `most` of something that stays a while (holes, shells, pieces, broken floor): the oldest goes first.
## `list`: untyped, as some of them are freed by their own timers.
static func keep(list: Array, node: Node3D, most: int) -> void:
	for i in range(list.size() - 1, -1, -1):
		if not is_instance_valid(list[i]):
			list.remove_at(i)
	list.append(node)
	while list.size() > most:
		var old: Variant = list.pop_front()
		if is_instance_valid(old):
			(old as Node).queue_free()


## How a ring is turned to face `way`.
static func facing(way: Vector3) -> Quaternion:
	return Quaternion(Vector3.UP, way) if way.dot(Vector3.UP) > -0.999 else Quaternion(Vector3.RIGHT, PI)


## How something lies on a floor or a wall whose normal is `up`.
static func lying_on(up: Vector3) -> Basis:
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	return Basis(side.cross(up), up, -side).orthonormalized()


# ---------------------------------------------------------------- meshes and materials

## A flat ring 1 m from its middle to its edge, `width` of it filled in from the edge.
func band(width: float) -> TorusMesh:
	if not _bands.has(width):
		var ring := TorusMesh.new()
		ring.outer_radius = 1.0
		ring.inner_radius = clampf(1.0 - width, 0.0, 0.99)
		ring.rings = 48
		ring.ring_segments = 8
		_bands[width] = ring
	return _bands[width]


## A plain solid colour (shared).
func unshaded(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _unshaded.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_unshaded[key] = m
	return _unshaded[key]


## A see-through plain colour, its own, so its alpha can fade.
func fading(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


## The same that stays as see-through as it is (shared).
func see_through(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _see_through.has(key):
		_see_through[key] = fading(color)
	return _see_through[key]


## A soft ball of light for a ball mesh (the Lab's Soft glow). `hot`: how much of the white middle and the extra
## brightness it gets (smoke: 0). Its own, so its colour can fade (fade_soft).
func soft(color: Color, hot := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SOFT_GLOW
	m.set_shader_parameter(&"color", color)
	m.set_shader_parameter(&"blend_near", 0.6)
	fit_soft(m, hot)
	return m


## The same for something whose colour never changes while it's up (shared).
func soft_still(color: Color) -> ShaderMaterial:
	var key := color.to_html()
	if not _soft_still.has(key):
		_soft_still[key] = soft(color)
	fit_soft(_soft_still[key])
	return _soft_still[key]


## Gives a soft glow material what the Lab's Soft glow is set to now.
func fit_soft(m: ShaderMaterial, hot := 1.0) -> void:
	var on := 1.0 if Fx.soft_flashes else 0.0
	m.set_shader_parameter(&"softness", Fx.glow_softness * on)
	m.set_shader_parameter(&"core", Fx.glow_core * hot * on)
	m.set_shader_parameter(&"glow", Fx.glow_power * hot * on)


## A ball of dirty fire for a ball mesh. `heat`: 1 = flames, 0.3 = smoke with some left in it. Fades as a soft one does (fade_soft).
func sooty(color: Color, heat: float, soot: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SOOTY_FIRE
	m.set_shader_parameter(&"color", color)
	m.set_shader_parameter(&"heat", heat)
	m.set_shader_parameter(&"soot", soot)
	m.set_shader_parameter(&"own", randf() * 50.0)
	return m


## Fades a soft or a sooty ball's colour out over `secs`, on `tw`.
static func fade_soft(tw: Tween, m: ShaderMaterial, secs: float) -> MethodTweener:
	var c: Color = m.get_shader_parameter(&"color")
	return tw.tween_method(func(a: float) -> void: m.set_shader_parameter(&"color", Color(c, a)), c.a, 0.0, secs)


## What a bullet, its trail (`strength`: how solid) or a beam is drawn with: a soft line of light, or a plain bar
## (the Lab's Soft Bullets off). `tail`: how much it fades towards its back end. Shared per look.
func soft_line(color: Color, tail: float, strength := 1.0, look: StreakDef = null, taper := false) -> Material:
	if not Fx.soft_bullets:
		return unshaded(color) if strength >= 1.0 else see_through(Color(color, strength))
	var softness := look.bullet_softness if look != null else 0.8
	var middle := look.middle_color if look != null else Color.WHITE
	var glow := look.bullet_glow if look != null else 1.0
	var front := look.front_width if look != null and taper else 1.0
	var back := look.back_width if look != null and taper else 1.0
	var key := "%s %.2f %.2f %.2f %s %.2f %.2f %.2f" % [color.to_html(), tail, strength, softness, middle.to_html(), glow, front, back]
	var m: ShaderMaterial = _soft_lines.get(key)
	if m == null:
		m = ShaderMaterial.new()
		m.shader = SOFT_BULLET
		m.set_shader_parameter(&"color", Color(color, strength))
		m.set_shader_parameter(&"tail", tail)
		m.set_shader_parameter(&"middle", middle)
		m.set_shader_parameter(&"front_w", front)
		m.set_shader_parameter(&"back_w", back)
		m.set_shader_parameter(&"softness", softness)
		_soft_lines[key] = m
	m.set_shader_parameter(&"core", Fx.glow_core * strength)
	m.set_shader_parameter(&"glow", Fx.glow_power * glow * strength)
	return m
