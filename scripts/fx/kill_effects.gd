class_name KillEffects
extends RefCounted
## How what you kill goes: its burst (a flash, a ring, sparks) and what happens to its body: it breaks into its pieces, is
## cut in two by a blade, flies off whole from a fist, burns away from an explosion. (Called through Fx: kill, shatter,
## cut_apart, throw_body, burn_away.) Every enemy has its own KillLook. The small bursts that aren't a kill (a flask, lava) are here too.

## The pieces of broken bodies lying around, the oldest first.
var pieces: Array[RigidBody3D] = []

var _stage: EffectStage
var _sparks: SparkBurst


func _init(stage: EffectStage, sparks: SparkBurst) -> void:
	_stage = stage
	_sparks = sparks


func clear() -> void:
	pieces.clear()


# ---------------------------------------------------------------- the burst

## See Fx.kill.
func kill(at: Vector3, color: Color, bits: Array, way: Vector3, look: KillLook) -> void:
	if not look.kill_bursts_enabled:
		return
	var along := way.normalized() if way.length() > 0.01 and look.big_explosion else Vector3.UP
	_flash_and_ring(at, color, along, look.kill_size, look.kill_ring_size, look.kill_ring_width, look.kill_light, look.kill_opacity, look.kill_fade_out)
	if not look.big_explosion:
		_sparks.confetti(at, look.bits, bits)
		return
	var body: Array = bits if not bits.is_empty() else [color, color.lightened(0.4), color.darkened(0.6)]
	var hot: Array = [color] + body.filter(func(c: Color) -> bool: return c.get_luminance() > 0.2)   # (its dark bits don't glow: they're chunks)
	var out := along + Vector3.UP * 0.3
	_sparks.throw(look.sparks, at, out, hot)
	_sparks.throw(look.chunks, at, out, body)
	_sparks.throw(look.embers, at, Vector3.UP, hot)


## A small burst with sparks in all colours (BurstLook).
func burst(at: Vector3, color: Color, look: BurstLook) -> void:
	_flash_and_ring(at, color, Vector3.UP, look.flash_size, look.ring_size, look.ring_width, look.light, look.flash_opacity, look.flash_fade_out)
	_sparks.confetti(at, look.sparks)


# (Each at 0 is none at all, not a small one.)
func _flash_and_ring(at: Vector3, color: Color, facing: Vector3, flash_size: float, ring_size: float, ring_width: float, bright: float, opacity: float, fade: float) -> void:
	if bright > 0.0:
		_stage.add_light(at, color.lightened(0.3), 9.0, 8.0 * bright * opacity * Fx.effects_opacity, 0.3 * fade)
	if flash_size > 0.0:
		_add_flash(at, flash_size, opacity, fade)
	if ring_size > 0.0:
		_add_ring(at, color, facing, ring_size, ring_width, opacity, fade)


func _add_flash(at: Vector3, flash_size: float, opacity: float, fade: float) -> void:
	var material := _stage.soft(Color(1, 1, 1, 0.9))
	var ball := _stage.add_mesh(_stage.ball, material, opacity)
	ball.global_position = at
	var tw := ball.create_tween().set_parallel(true)
	tw.tween_property(ball, "scale", Vector3.ONE * maxf(3.0 * flash_size, 0.001), 0.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	EffectStage.fade_soft(tw, material, 0.15 * fade)
	tw.chain().tween_callback(ball.queue_free)


func _add_ring(at: Vector3, color: Color, facing: Vector3, ring_size: float, ring_width: float, opacity: float, fade: float) -> void:
	var material := _stage.fading(color.lightened(0.4))
	var ring := _stage.add_mesh(_stage.band(ring_width), material, opacity)
	ring.global_position = at
	ring.quaternion = EffectStage.facing(facing)
	ring.scale = Vector3.ONE * 0.3 * minf(ring_size, 1.0) + Vector3.ONE * 0.001
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(4.0 * ring_size, 0.4 * 0.15 / maxf(ring_width, 0.01), 4.0 * ring_size).max(Vector3.ONE * 0.001), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(material, "albedo_color:a", 0.0, 0.35 * fade)
	tw.chain().tween_callback(ring.queue_free)


# ---------------------------------------------------------------- its body (left as it was itself: these are copies of its parts)

## Its body breaks into its own meshes: each flies off (`speed` m/s, mostly along `way`, spinning), bounces on the level,
## shrinks and is gone.
func shatter(body: Node3D, way: Vector3, speed: float, look: KillLook) -> void:
	if not look.kill_bursts_enabled:
		return
	for n in body.find_children("*", "MeshInstance3D", true, false):
		var part := n as MeshInstance3D
		if part.mesh != null and part.is_visible_in_tree():
			pieces.append(_break_off(part, body.global_position, way, speed, look))
	pieces = pieces.filter(func(p: Variant) -> bool: return is_instance_valid(p))
	while pieces.size() > Fx.max_body_pieces:
		(pieces.pop_front() as RigidBody3D).queue_free()


func _break_off(part: MeshInstance3D, middle: Vector3, way: Vector3, speed: float, look: KillLook) -> RigidBody3D:
	var piece := RigidBody3D.new()
	piece.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON
	piece.collision_layer = Layers.DEBRIS   # (as the spent shells: nothing walks into them)
	piece.collision_mask = Layers.SOLID
	piece.mass = 0.5
	var m := MeshInstance3D.new()
	m.mesh = part.mesh
	m.material_override = part.material_override
	m.transparency = 1.0 - look.bits_opacity * Fx.effects_opacity
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = (part.mesh.get_aabb().size * part.global_basis.get_scale()).max(Vector3.ONE * 0.06)
	col.shape = box
	piece.add_child(m)
	piece.add_child(col)
	_stage.add_child(piece)
	piece.global_transform = part.global_transform.orthonormalized()
	m.scale = part.global_basis.get_scale()
	var out := (piece.global_position - middle).normalized()
	piece.linear_velocity = (way.normalized() * 0.8 + out * 0.4 + Vector3(randf_range(-0.4, 0.4), randf_range(0.3, 0.9), randf_range(-0.4, 0.4))) * speed
	piece.angular_velocity = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * speed * 1.5
	piece.reset_physics_interpolation()
	var tw := m.create_tween()
	tw.tween_interval(look.body_piece_time * randf_range(0.8, 1.2))
	tw.tween_property(m, "scale", Vector3.ONE * 0.01, 0.3).set_ease(Tween.EASE_IN)
	tw.tween_callback(piece.queue_free)
	return piece


## A blade killed it: its body in two halves that slide apart along the cut.
func cut_apart(body: Node3D, cut: BladeCut, way: Vector3, look: CleanCutLook) -> Array[RigidBody3D]:
	return BodyCutter.cut(_stage, body, cut, look, way, look.opacity * Fx.effects_opacity)


## A fist killed it: its body flies off whole along `way` (its length: how much harder than normal) and breaks on what it
## hits: pieces, its burst in `color` and `bits`, and `then` (where).
func throw_body(body: Node3D, way: Vector3, color: Color, bits: Array, then: Callable, dies: KillLook) -> ThrownBody:
	var look := dies.punch
	var thrown := BodyCutter.whole(_stage, body, look.gravity, look.opacity * Fx.effects_opacity, ThrownBody.new()) as ThrownBody
	if thrown == null:
		return null
	thrown.break_at = look.break_at
	thrown.longest = look.longest_flight
	thrown.farthest = look.farthest
	thrown.broke.connect(func(at: Vector3, out: Vector3) -> void:
		shatter(thrown, out, look.pieces_speed, dies)
		if look.burst:
			kill(at, color, bits, out, dies)
		if then.is_valid():
			then.call(at))
	var side := way.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.01 else Vector3.RIGHT
	thrown.launch(way * look.speed + Vector3.UP * look.lift, (-side + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))) * look.tumble)
	return thrown


## An explosion killed it: its whole body burns away like paper, from where the blast hit it (`at`).
func burn_away(body: Node3D, at: Vector3, look: BurntKillLook) -> BurntBody:
	var solid := look.opacity * Fx.effects_opacity
	var burnt := BodyCutter.whole(_stage, body, look.gravity, solid, BurntBody.new()) as BurntBody
	if burnt == null:
		return null
	burnt.ignite(look, at, solid)
	var way := burnt.global_position - at
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else Vector3.ZERO
	burnt.freeze = false
	burnt.linear_damp = look.drag
	burnt.linear_velocity = way * look.push + Vector3.UP * look.lift
	burnt.angular_velocity = (Vector3.UP.cross(way) + Vector3(randfn(0.0, 0.3), randfn(0.0, 0.3), randfn(0.0, 0.3))) * look.tumble
	return burnt
