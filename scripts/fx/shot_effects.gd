class_name ShotEffects
extends RefCounted
## What a shot leaves behind: its bullet on its way and the trail after it, the flash where it lands, the hole in the
## wall, the empty shell. (Called through Fx: tracer, streak, impact, bullet_hole, casing.) A gun's bullet and trail are
## its StreakDef; the switches and the most holes and shells at once are the Lab's FX > Effects.

const THICK := 0.035          ## metres: a bullet of width 1
const FLASH := 0.24           ## metres: a hit's flash of size 1, as it starts
const HOLE := 0.16            ## metres across

## What lies around now, the oldest first (untyped: some are already gone, freed by their own timers).
var holes: Array = []
var casings: Array = []

var _stage: EffectStage
var _hole_mesh := QuadMesh.new()
var _hole_material := StandardMaterial3D.new()
var _shell_mesh := BoxMesh.new()
var _shell_material := StandardMaterial3D.new()
var _shell_shape := BoxShape3D.new()
var _shell_bounce := PhysicsMaterial.new()


func _init(stage: EffectStage) -> void:
	_stage = stage
	_hole_mesh.size = Vector2(HOLE, HOLE)
	_hole_material.albedo_texture = _hole_picture()
	_hole_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hole_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shell_mesh.size = Vector3(0.035, 0.035, 0.09)
	_shell_shape.size = _shell_mesh.size
	_shell_material.albedo_color = Color(1.0, 0.78, 0.25)   # (brass)
	_shell_material.metallic = 0.6
	_shell_material.roughness = 0.35
	_shell_bounce.bounce = 0.45


func clear() -> void:
	holes.clear()
	casings.clear()


# ---------------------------------------------------------------- the way

## A line from `from` to `to` that thins out over `life` seconds: a plain one, or a gun's `beam`.
func tracer(from: Vector3, to: Vector3, color: Color, width: float, life: float, beam: StreakDef = null, barrel: Node3D = null, whose := ComicWorld.Whose.FLIES) -> MeshInstance3D:
	var length := from.distance_to(to)
	if length < 0.1:
		return null
	var m := _stage.add_mesh(_stage.box, _stage.soft_line(color, 0.0, 1.0, beam, true) if beam != null else _stage.unshaded(color) as Material, color.a)
	m.set_meta(ComicWorld.WHOSE, whose)   # (whose line goes round it, in the comic)
	m.global_position = (from + to) * 0.5
	m.look_at(to, _up_for((to - from).normalized()))
	m.scale = Vector3(THICK * width, THICK * width, length)
	var tw := m.create_tween()
	if barrel != null:
		tw.tween_method(func(thick: float) -> void: _hang(m, barrel, to, thick), THICK * width, 0.001, life)
	else:
		tw.tween_property(m, "scale", Vector3(0.001, 0.001, length), life)
	tw.tween_callback(m.queue_free)
	return m


## A gun's shot on its way (StreakDef), along `way` (its points): a bullet of some length flying at its
## speed with a faint trail behind it, or (length 0) a beam over the whole way that thins out. `barrel`: a beam hangs on that as long as it lasts
## (his gun in third person: you'd see it stay behind him in the air).
func streak(way: PackedVector3Array, look: StreakDef, color: Color, width: float, barrel: Node3D = null) -> void:
	var fat := maxf(look.front_width, look.back_width)   # (the box is as thick as its thicker end; the shader tapers it)
	if way.size() < 2 or fat <= 0.0:
		return
	if look.length > 0.0:
		Bullet.new(_stage, way, look, color, width).fly(THICK * width * fat)
	elif look.fade_in > 0.0 or look.fade_out > 0.0:   # (a beam that fades: as thick all along)
		for i in way.size() - 1:
			_fading_beam(way[i], way[i + 1], look, color, THICK * width * fat, barrel if i == 0 else null)
	else:
		for i in way.size() - 1:
			tracer(way[i], way[i + 1], Color(color, color.a * look.opacity), width * fat, look.beam_time, look, barrel if i == 0 else null)


func _fading_beam(from: Vector3, to: Vector3, look: StreakDef, color: Color, thick: float, barrel: Node3D) -> void:
	var m := _stage.add_mesh(_stage.box, _stage.soft_line(color, 0.0, 1.0, look, true))
	stretch(m, from, to, thick)
	if barrel != null:
		m.create_tween().tween_method(func(_k: float) -> void: _hang(m, barrel, to, thick), 0.0, 1.0, look.fade_in + look.beam_time + look.fade_out)
	var full := color.a * look.opacity * Fx.effects_opacity
	m.transparency = 1.0 - full if look.fade_in <= 0.0 else 1.0
	var tw := m.create_tween()
	if look.fade_in > 0.0:
		tw.tween_property(m, "transparency", 1.0 - full, look.fade_in)
	tw.tween_interval(look.beam_time)
	if look.fade_out > 0.0:
		tw.tween_property(m, "transparency", 1.0, look.fade_out)
	tw.tween_callback(m.queue_free)


static func _hang(m: MeshInstance3D, barrel: Variant, to: Vector3, thick: float) -> void:
	if is_instance_valid(barrel) and (barrel as Node3D).is_inside_tree():
		stretch(m, (barrel as Node3D).global_position, to, thick)


## The unit box from `a` to `b`, `thick` metres thick (hidden when there's nothing between them).
static func stretch(m: MeshInstance3D, a: Vector3, b: Vector3, thick: float) -> void:
	var length := a.distance_to(b)
	m.visible = length > 0.02
	if not m.visible:
		return
	var way := (b - a) / length
	m.global_transform = Transform3D(Basis.looking_at(way, _up_for(way)) * Basis.from_scale(Vector3(thick, thick, length)), (a + b) * 0.5)


static func _up_for(way: Vector3) -> Vector3:
	return Vector3.UP if absf(way.y) < 0.99 else Vector3.RIGHT


## One bullet flying along its way, with the trail that follows it or hangs where it passed. Its tweens keep it alive
## (they call it through lambdas that use it: a plain method in a tween would let it go at once).
class Bullet:
	var _stage: EffectStage
	var _way: PackedVector3Array
	var _look: StreakDef
	var _color: Color
	var _long := 0.0                  ## metres of way
	var _starts: Array[float] = []    ## how far along the way each of its parts starts
	var _behind := 0.0                ## metres of trail behind the bullet
	var _thick := 0.0
	var _trail_thick := 0.0
	var _bullet: MeshInstance3D
	var _trail: MeshInstance3D        ## the one that follows it (null: none, or it hangs)
	var _hanging: Array[MeshInstance3D] = []   ## the one that hangs: a piece per part of the way, as it bends

	func _init(stage: EffectStage, way: PackedVector3Array, look: StreakDef, color: Color, width: float) -> void:
		_stage = stage
		_way = way
		_look = look
		_color = color
		_behind = look.speed * look.trail_time
		_trail_thick = THICK * width * look.trail_width
		for i in way.size() - 1:
			_starts.append(_long)
			_long += way[i].distance_to(way[i + 1])

	func fly(thick: float) -> void:
		if _long < 0.1:
			return
		_thick = thick
		_bullet = _line(_stage.soft_line(_color, _look.back_fade, 1.0, _look, true))
		_add_trail()
		_move_to(0.5 * _look.length)   # (seen on its first frame, however close it lands)
		if not _hanging.is_empty():
			_let_hang()
		_run()

	func _line(material: Material) -> MeshInstance3D:
		return _stage.add_mesh(_stage.box, material, _color.a * _look.opacity)

	func _add_trail() -> void:
		if _look.trail_strength <= 0.0:
			return
		var color := Color(_look.trail_color, _color.a) if _look.trail_own_color else _color
		if _look.trail_stays > 0.0 or _look.trail_fade_time > 0.0:
			for i in _starts.size():
				var piece := _line(_stage.soft_line(color, 0.0, _look.trail_strength, _look))
				if Fx.soft_bullets:   # (a solid bar has no shader: it fades as one, _hang)
					piece.set_instance_shader_parameter(&"hang_speed", _look.speed)
					piece.set_instance_shader_parameter(&"hang_stays", _look.trail_stays)
					piece.set_instance_shader_parameter(&"hang_fade", _look.trail_fade_time)
				piece.visible = false
				_hanging.append(piece)
		elif _behind > 0.0:
			_trail = _line(_stage.soft_line(color, 1.0, _look.trail_strength, _look))
			_bullet.tree_exited.connect(_trail.queue_free)

	# Its front is `head` metres along the way (past the end the rest catches up).
	func _move_to(head: float) -> void:
		var front := _at(minf(head, _long))
		var back := _at(clampf(head - _look.length, 0.0, _long))
		ShotEffects.stretch(_bullet, back, front, _thick)
		if _trail != null:   # (soft: its front end fades, so it starts under the bullet)
			ShotEffects.stretch(_trail, _at(clampf(head - _look.length - _behind, 0.0, _long)), back.lerp(front, 0.6) if Fx.soft_bullets else back, _trail_thick)
		var passed := clampf(head - _look.length * (0.4 if Fx.soft_bullets else 1.0), 0.0, _long)   # (it hangs from the gun to under the bullet)
		for i in _hanging.size():
			var upto := minf(passed, _starts[i] + _way[i].distance_to(_way[i + 1]))
			if upto > _starts[i]:
				ShotEffects.stretch(_hanging[i], _way[i], _at(upto), _trail_thick)

	# It hangs and fades on its own clock: each spot from when the bullet passed it.
	func _let_hang() -> void:
		var life := _long / maxf(_look.speed, 1.0) + _look.trail_stays + _look.trail_fade_time
		var tw := _hanging[0].create_tween()
		tw.tween_method(func(t: float) -> void: _hang(t, life), 0.0, life, life)
		tw.tween_callback(func() -> void:
			for piece in _hanging:
				piece.queue_free())

	func _hang(t: float, life: float) -> void:
		for i in _hanging.size():
			if Fx.soft_bullets:
				_hanging[i].set_instance_shader_parameter(&"hang_t", t - _starts[i] / maxf(_look.speed, 1.0))
			else:
				_hanging[i].transparency = maxf(_hanging[i].transparency, clampf((t - life + _look.trail_fade_time) / maxf(_look.trail_fade_time, 0.001), 0.0, 1.0))

	func _run() -> void:
		var lines: Array[MeshInstance3D] = [_bullet]
		if _trail != null:
			lines.append(_trail)
		if _look.fade_in > 0.0:
			for line in lines + _hanging:
				line.transparency = 1.0
				line.create_tween().tween_property(line, "transparency", 1.0 - _color.a * _look.opacity * Fx.effects_opacity, _look.fade_in)
		var end := _long + _look.length + _behind if _look.fade_out <= 0.0 else maxf(_long, _look.length)   # (fading out: it stays where it landed)
		var secs := end / maxf(_look.speed, 1.0)
		var tw := _bullet.create_tween()
		tw.tween_method(func(head: float) -> void: _move_to(head), 0.5 * _look.length, end, secs)
		if _look.fade_out > 0.0:
			tw.tween_interval(maxf(_look.fade_in - secs, 0.0))
			for i in lines.size():
				(tw if i == 0 else tw.parallel()).tween_property(lines[i], "transparency", 1.0, _look.fade_out)
		tw.tween_callback(_bullet.queue_free)

	# The point `d` metres along the way.
	func _at(d: float) -> Vector3:
		for i in _way.size() - 1:
			var l := _way[i].distance_to(_way[i + 1])
			if d <= l or i == _way.size() - 2:
				return _way[i].lerp(_way[i + 1], clampf(d / maxf(l, 0.001), 0.0, 1.0))
			d -= l
		return _way[-1]


# ---------------------------------------------------------------- where it lands

## The round flash where something gets hit.
func impact(at: Vector3, color: Color, size: float) -> void:
	var fades := Fx.hit_flash_fade_out > 0.0
	_stage.add_ball(_stage.glow_of(1.0), Color(color, 1.0), color.a * Fx.hit_flash_opacity, at, FLASH * size * 2.0, 0.5, 0.05, EffectStage.Grow.EVENLY,
		maxf(Fx.effects_fade_in, 0.05) if fades else 0.05, Fx.hit_flash_fade_out if fades else 0.08, Vector3.ZERO, not fades)


## See Fx.bullet_hole.
func bullet_hole(at: Vector3, normal: Vector3, on: Object = null) -> void:
	var m := _stage.add_mesh(_hole_mesh, _hole_material)
	if on is AnimatableBody3D:
		m.reparent(on as Node, false)
	m.global_position = at + normal * 0.01
	m.look_at(at - normal, Vector3.UP if absf(normal.y) < 0.99 else Vector3.FORWARD)   # (a QuadMesh faces +Z: that way out of the wall)
	m.rotate_object_local(Vector3.BACK, randf() * TAU)
	EffectStage.keep(holes, m, Fx.max_bullet_holes)
	var tw := m.create_tween()
	tw.tween_interval(Fx.bullet_hole_time)
	tw.tween_property(m, "scale", Vector3.ONE * 0.01, 0.4)
	tw.tween_callback(m.queue_free)


# A dark dot with soft edges.
static func _hole_picture() -> ImageTexture:
	var img := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
			var c := Color(0.08, 0.06, 0.14).lerp(Color(0.35, 0.3, 0.45), smoothstep(0.35, 0.9, d))
			c.a = clampf((1.0 - d) * 4.0, 0.0, 1.0)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- out of the gun

## A spent shell that flies out of the gun at `from` (`b`: how the gun is held) and bounces on the floor. `gun`: whose
## (null: a plain brass one), for its own shell (WeaponModel.casing).
func casing(from: Vector3, b: Basis, gun_velocity: Vector3, gun: WeaponModel) -> void:
	var rb := RigidBody3D.new()
	rb.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	rb.collision_layer = Layers.DEBRIS
	rb.collision_mask = Layers.SOLID
	rb.mass = 0.05
	rb.physics_material_override = _shell_bounce
	rb.set_meta(ComicWorld.WHOSE, ComicWorld.Whose.FLIES)
	var m := MeshInstance3D.new()
	var own := gun != null and gun.casing != null
	m.mesh = gun.casing if own else _shell_mesh as Mesh
	m.material_override = gun.casing_material if own else _shell_material as Material
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rb.add_child(m)
	var col := CollisionShape3D.new()
	col.shape = _shell_shape
	rb.add_child(col)
	_stage.add_child(rb)
	rb.global_position = from
	rb.global_basis = b
	rb.linear_velocity = gun_velocity + b.x * randf_range(2.5, 3.5) + b.y * randf_range(1.5, 2.5) + b.z * randf_range(0.0, 0.8)
	rb.angular_velocity = Vector3(randf_range(-20, 20), randf_range(-20, 20), randf_range(-20, 20))
	EffectStage.keep(casings, rb, Fx.max_casings)
	_stage.get_tree().create_timer(Fx.casing_time).timeout.connect(rb.queue_free)
