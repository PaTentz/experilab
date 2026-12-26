class_name EffectStage
extends Node3D
## Where every one-shot effect hangs (Fx.world()), and what they're all made of: the meshes and materials they share.
## The parts of Fx (SparkBurst, ShotEffects, ExplosionEffects, KillEffects) put their effects up through it, so the
## Lab's Effects Opacity and Effects Fade In reach every one.
##
## A material that fades has to be its own; everything else here is made once and shared, so never change what you get from it.

enum Grow { EVENLY, FAST_THEN_SLOW, FAST_THEN_SLOW_MILD }   ## how a ball gets to its full size (add_ball)

const SOFT_GLOW := preload("res://assets/shaders/soft_glow.gdshader")
const SOOTY_FIRE := preload("res://assets/shaders/sooty_fire.gdshader")
const SOFT_BULLET := preload("res://assets/shaders/soft_bullet.gdshader")

var box := BoxMesh.new()       ## 1 x 1 x 1 m, stretched to size (bullets and their trails)
var ball := SphereMesh.new()   ## 1 m across, scaled to size (flashes, fire, smoke)

var _now := 0.0          # the balls' own clock (add_ball), in seconds: as slow as the game is, on while it's paused
var _ticked := -1        # the last frame it went on
var _up: Array = []      # the balls that are up: [the ball, when it goes], and for one that drifts [..., from where, how far, since when, for how long]
var _glows := {}         # what they're drawn with, as soft and as hot as it's set: that -> its material (shared)
var _bands := {}         ## a ring's width -> its mesh
var _unshaded := {}      ## these three: a colour (and a look's numbers) -> its material
var _see_through := {}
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
	_up.clear()
	for cache: Dictionary in [_unshaded, _see_through, _soft_lines, _glows]:
		for m: Material in cache.values():
			LetGo.later(m)
		cache.clear()


# ---------------------------------------------------------------- putting effects up

## A new effect made of one mesh. `opacity`: how solid it is of its own (1 = as its material is).
func add_mesh(mesh: Mesh, material: Material, opacity := 1.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = material
	m.set_meta(ComicWorld.WHOSE, ComicWorld.Whose.FLIES)
	put_up(m, opacity)
	return m


## A ball of light, fire or smoke that lives its short life by itself: it grows to `across` metres, drifts, fades and goes. That is said
## once, here, and the graphics card grows and fades it (ball_moves.gdshaderinc): hundreds at once cost little. `material`: glow_of or
## fire_of. `from`: how big it starts, as a share of `across`; `grows_in` seconds, evenly or as `how` says. It fades out over `fade`
## seconds, `waits` after it came, or (`shrinks`) shrinks away instead. `drift`: how far it gets while it grows, in metres.
func add_ball(material: ShaderMaterial, color: Color, opacity: float, at: Vector3, across: float, from: float, grows_in: float, how: Grow,
		waits: float, fade: float, drift := Vector3.ZERO, shrinks := false) -> MeshInstance3D:
	across = maxf(across, 0.001)
	material.set_shader_parameter(&"now", _now)
	var ball_ := add_mesh(ball, material, opacity)
	ball_.position = at
	ball_.scale = Vector3.ONE * across
	ball_.extra_cull_margin = 0.3 + 0.8 * maxf(from - 1.0, 0.0)   # (as big as itself = 1: its edge is wider than the mesh)
	ball_.set_instance_shader_parameter(&"tint", color)
	ball_.set_instance_shader_parameter(&"grows", Vector4(_now, from, grows_in, how))
	ball_.set_instance_shader_parameter(&"fades", Vector4(0.0, 0.0, waits, fade) if shrinks else Vector4(waits, fade, 0.0, 0.0))
	_up.append([ball_, _now + maxf(grows_in, waits + fade)] if drift == Vector3.ZERO else [ball_, _now + maxf(grows_in, waits + fade), at, drift, _now, maxf(grows_in, 0.0001)])
	return ball_


func _ready() -> void:
	# (A tween of its own, not _process: balls come during a frame's scripts, and all of them are that frame's age as it's drawn.)
	create_tween().set_loops().tween_method(_tick, 0.0, 1.0, 1.0)


func _tick(_unused: float) -> void:
	if _ticked == Engine.get_process_frames():   # (a tween that starts over calls twice in that frame)
		return
	_ticked = Engine.get_process_frames()
	if _up.is_empty():
		_now = 0.0   # (it starts anew: the card counts less finely the further it gets)
		if _glows.size() > 40:   # (sliders pulled about in the Lab: one for every place they stopped at)
			_glows.clear()
		return
	_now += get_process_delta_time()
	for m: ShaderMaterial in _glows.values():
		m.set_shader_parameter(&"now", _now)
	var left: Array = []
	for b: Array in _up:
		if not is_instance_valid(b[0]):
			continue
		if _now >= b[1]:
			(b[0] as Node).queue_free()
		else:
			left.append(b)
			if b.size() > 2:   # (the ball itself moves, not only what the card draws: what's in front of what goes by where it is)
				(b[0] as Node3D).position = b[2] + b[3] * clampf((_now - b[4]) / b[5], 0.0, 1.0)
	_up = left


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
		m.set_meta(ComicWorld.STAYS, true)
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


## A soft ball of light for a ball mesh (the Lab's Soft glow), for what isn't an add_ball. `hot`: how much of the white middle and the extra
## brightness it gets (smoke: 0). Its own, so its colour can fade (fade_soft).
func soft(color: Color, hot := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SOFT_GLOW
	m.set_shader_parameter(&"color", color)
	m.set_shader_parameter(&"blend_near", 0.6)
	fit_soft(m, hot)
	return m


## What a soft ball of its own colour is drawn with (add_ball), `first`: what's drawn over the others (explosions: smoke 0, fire 1, core 2).
## As the Lab's Soft glow is now; one that's up keeps what it came with.
func glow_of(hot: float, first := 0) -> ShaderMaterial:
	var key := [hot, first, Fx.soft_flashes, Fx.glow_softness, Fx.glow_core, Fx.glow_power]
	if not _glows.has(key):
		_glows[key] = _of_a_ball(soft(Color.WHITE, hot), first)
	return _glows[key]


## The same for dirty fire and its smoke (add_ball, then heat_ball).
func fire_of(soot: Color, first := 0) -> ShaderMaterial:
	var key := [soot, first]
	if not _glows.has(key):
		var m := ShaderMaterial.new()
		m.shader = SOOTY_FIRE
		m.set_shader_parameter(&"color", Color.WHITE)
		m.set_shader_parameter(&"soot", soot)
		_glows[key] = _of_a_ball(m, first)
	return _glows[key]


## How hot a ball of dirty fire is: 1 = flames, 0.3 = smoke with some left in it. No two have the same folds.
static func heat_ball(ball_: MeshInstance3D, heat: float) -> void:
	ball_.set_instance_shader_parameter(&"heat", heat)
	ball_.set_instance_shader_parameter(&"own", randf() * 50.0)


func _of_a_ball(m: ShaderMaterial, first: int) -> ShaderMaterial:
	m.set_shader_parameter(&"moves", true)
	m.render_priority = first
	return m


## Gives a soft glow material what the Lab's Soft glow is set to now.
func fit_soft(m: ShaderMaterial, hot := 1.0) -> void:
	var on := 1.0 if Fx.soft_flashes else 0.0
	m.set_shader_parameter(&"softness", Fx.glow_softness * on)
	m.set_shader_parameter(&"core", Fx.glow_core * hot * on)
	m.set_shader_parameter(&"glow", Fx.glow_power * hot * on)


## Fades a soft ball's colour out over `secs`, on `tw`.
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
