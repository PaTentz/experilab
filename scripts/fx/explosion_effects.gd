class_name ExplosionEffects
extends RefCounted
## Explosions, the rings that run out over the ground, and what breaks where something heavy or sharp lands: the cracked
## floor, the hook's bite. (Called through Fx: explosion, shockwave, break_floor, hook_bite.) How each looks is its own
## file: ExplosionLook, RingLook, FloorBreakLook.

## The broken floors there are now, the oldest first (untyped: some are already gone, faded away).
var broken_floors: Array = []

var _stage: EffectStage
var _sparks: SparkBurst


func _init(stage: EffectStage, sparks: SparkBurst) -> void:
	_stage = stage
	_sparks = sparks


func clear() -> void:
	broken_floors.clear()


# ---------------------------------------------------------------- explosions

## A fireball that swells to `radius` (metres, how far it really hurts) and fades, a white-hot core, dark smoke that
## lingers a moment, a ring out to its edge, sparks and a flash of light. It shakes your view and throws what lies around it.
func explode(at: Vector3, radius: float, color: Color, look: ExplosionLook) -> void:
	_shake_view(at, radius, look)
	_throw_loose(at, radius, look)
	radius *= look.explosion_size
	if look.explosion_own_color:
		color = look.explosion_color
	_stage.add_light(at, color, radius * 3.0, 10.0 * look.explosion_light * look.explosion_opacity * Fx.effects_opacity, 0.35 * look.explosion_fade_out)
	_add_fire(at, radius, color, look)
	_add_core(at, radius, look)
	if look.explosion_smoke > 0.0:
		for i in look.explosion_smoke_puffs:
			_add_smoke(at, radius, color, look, i == 0)
	if look.explosion_ring > 0.0:
		_add_ring(at, radius, color, look)
	if look.sparks != null:
		_sparks.throw(look.sparks, at, Vector3.UP, [color, color.lerp(Color(1.0, 0.9, 0.6), 0.6), color.lerp(Color(1.0, 0.2, 0.0), 0.4)], 1.0, -1, 1.0, radius)


# All of its shake inside it, less and less out to its `explosion_shake_range` sizes away.
func _shake_view(at: Vector3, radius: float, look: ExplosionLook) -> void:
	var cam := _stage.get_viewport().get_camera_3d()
	if look.explosion_shake <= 0.0 or cam == null or radius <= 0.0:
		return
	var away := cam.global_position.distance_to(at) / radius
	Fx.shake(look.explosion_shake * clampf((look.explosion_shake_range - away) / maxf(look.explosion_shake_range - 1.0, 0.01), 0.0, 1.0))


# The loose things around it (halves, pieces, shells, a body in flight) fly away from `at`.
func _throw_loose(at: Vector3, radius: float, look: ExplosionLook) -> void:
	var far := radius * look.explosion_throw_reach
	if not look.explosion_throws or far <= 0.0:
		return
	for i in 2:   # (what it killed breaks up a frame later: its pieces fly too)
		await _stage.get_tree().process_frame
	var space := _stage.get_viewport().world_3d.direct_space_state
	for n in _stage.get_children():
		var rb := n as RigidBody3D
		if rb == null or rb.freeze or rb.is_queued_for_deletion():
			continue
		if rb is BurntBody and Fx.now() - (rb as BurntBody).born < 0.2:   # (what it killed, burning: that has its own push)
			continue
		var to := rb.global_position - at
		var d := to.length()
		if d >= far or Combat.level_between(space, at + Vector3.UP * 0.1, rb.global_position + Vector3.UP * 0.1):
			continue
		var way := to / d if d > 0.05 else Vector3.UP
		way = (way + Vector3.UP * look.explosion_throw_up).normalized()
		rb.sleeping = false
		rb.linear_velocity += way * look.explosion_throw_speed * (1.0 - d / far) * randf_range(0.85, 1.15)
		rb.angular_velocity += _any_way() * look.explosion_throw_spin * (1.0 - d / far)


func _add_fire(at: Vector3, radius: float, color: Color, look: ExplosionLook) -> void:
	var material := _stage.sooty(Color(color, 1.0), 1.0, _soot(look)) if look.explosion_sooty else _stage.soft(Color(color, 1.0), 0.5)
	material.render_priority = 1   # (over its smoke, under its core)
	var ball := _stage.add_mesh(_stage.ball, material, look.explosion_opacity)
	ball.global_position = at
	ball.scale = Vector3.ONE * _across(radius) * 0.3
	var tw := ball.create_tween().set_parallel(true)
	tw.tween_property(ball, "scale", Vector3.ONE * _across(radius), look.explosion_grow_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	EffectStage.fade_soft(tw, material, 0.25 * look.explosion_fade_out).set_delay(look.explosion_time).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(ball.queue_free)


func _add_core(at: Vector3, radius: float, look: ExplosionLook) -> void:
	var material := _stage.soft(Color(1.0, 0.55, 0.18, 0.45), 0.6) if look.explosion_sooty else _stage.soft(Color(1.0, 1.0, 0.9, 1.0), 1.0)
	material.render_priority = 2
	var ball := _stage.add_mesh(_stage.ball, material, look.explosion_opacity)
	ball.global_position = at
	ball.scale = Vector3.ONE * maxf(_across(radius) * 0.5 * look.explosion_core_size, 0.001)
	var tw := ball.create_tween().set_parallel(true)
	tw.tween_property(ball, "scale", Vector3.ONE * maxf(_across(radius) * look.explosion_core_size, 0.001), 0.1).set_ease(Tween.EASE_OUT)
	EffectStage.fade_soft(tw, material, 0.15 * look.explosion_fade_out).set_delay(look.explosion_time * 0.5)
	tw.chain().tween_callback(ball.queue_free)


# One puff of its smoke: the big one in the `middle`, or a smaller one beside it.
func _add_smoke(at: Vector3, radius: float, color: Color, look: ExplosionLook, middle: bool) -> void:
	var off := Vector3.ZERO if middle else _any_way() * radius * randf_range(0.25, 0.7)
	var wide := _across(radius) * look.explosion_smoke_size * (1.0 if middle else randf_range(0.4, 0.75))
	var secs := look.explosion_smoke_time * (1.0 if middle else randf_range(0.7, 1.2))
	var material := _stage.sooty(Color(color, 1.0), randf_range(0.35, 0.7), _soot(look)) if look.explosion_sooty else _stage.soft(Color(look.explosion_smoke_color, 0.8), 0.0)
	var ball := _stage.add_mesh(_stage.ball, material, look.explosion_smoke * look.explosion_opacity)
	ball.global_position = at + off * 0.4
	ball.scale = Vector3.ONE * wide * 0.47
	var tw := ball.create_tween().set_parallel(true)
	tw.tween_property(ball, "scale", Vector3.ONE * wide, secs).set_ease(Tween.EASE_OUT)
	tw.tween_property(ball, "global_position", at + off + Vector3.UP * radius * look.explosion_smoke_rise, secs)
	EffectStage.fade_soft(tw, material, secs).set_delay(0.15)
	tw.chain().tween_callback(ball.queue_free)


# It faces you, so you see how far the blast reached.
func _add_ring(at: Vector3, radius: float, color: Color, look: ExplosionLook) -> void:
	var material := _stage.fading(color.lerp(Color.WHITE, 0.4))
	var ring := _stage.add_mesh(_stage.band(look.explosion_ring_width), material, look.explosion_ring)
	ring.global_position = at
	var cam := _stage.get_viewport().get_camera_3d()
	ring.quaternion = EffectStage.facing((cam.global_position - at).normalized() if cam != null and cam.global_position.distance_to(at) > 0.1 else Vector3.UP)
	ring.scale = Vector3.ONE * radius * 0.3
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(radius, radius * 0.4, radius) * look.explosion_ring_size, look.explosion_ring_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(material, "albedo_color:a", 0.0, look.explosion_ring_fade).set_delay(look.explosion_ring_hold)
	tw.chain().tween_callback(ring.queue_free)


# How big a ball of it is at its full size (the shader makes a soft one bigger, as its edge fades away).
static func _across(radius: float) -> float:
	return radius * 2.0


static func _soot(look: ExplosionLook) -> Color:
	return Color(look.explosion_smoke_color, 1.0)


static func _any_way() -> Vector3:
	return Vector3(randfn(0.0, 1.0), randfn(0.0, 1.0), randfn(0.0, 1.0)).normalized()


## The white flash of a parry (Fx.parry_flash): it grows for a moment and shrinks away.
func parry_flash(at: Vector3, color: Color, size: float) -> void:
	var m := _stage.add_mesh(_stage.ball, _stage.soft_still(Color(color, 1.0)), color.a)
	m.global_position = at
	m.scale = Vector3.ONE * ShotEffects.FLASH * size
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3.ONE * ShotEffects.FLASH * size * 2.0, 0.05)
	tw.tween_property(m, "scale", Vector3.ONE * 0.002, 0.08)
	tw.tween_callback(m.queue_free)


# ---------------------------------------------------------------- on the ground

## A flat ring that runs out over the ground to `radius`, and a puff of dust.
func shockwave(at: Vector3, radius: float, color: Color, look: RingLook) -> void:
	if look.own_color:
		color = look.color
	radius *= look.size
	var material := _stage.fading(color)
	var ring := _stage.add_mesh(_stage.band(look.width), material, look.opacity)
	var tall := 0.3 * 0.15 / maxf(look.width, 0.01)   # (a wider ring is a thicker tube: kept as flat as ever)
	ring.global_position = at
	ring.scale = Vector3(0.5, tall, 0.5)
	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(radius, tall, radius), look.grow_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(material, "albedo_color:a", 0.0, look.fade_out)
	tw.chain().tween_callback(ring.queue_free)
	_add_dust(at, radius, look)


func _add_dust(at: Vector3, radius: float, look: RingLook) -> void:
	var material := _stage.soft(Color(1, 1, 1, 0.5), 0.0)
	var puff := _stage.add_mesh(_stage.ball, material, look.opacity * look.dust)
	puff.global_position = at
	puff.scale = Vector3(1.0, 0.3, 1.0)
	var tw := puff.create_tween().set_parallel(true)
	tw.tween_property(puff, "scale", Vector3(radius * 1.2, 0.8, radius * 1.2), 0.3).set_ease(Tween.EASE_OUT)
	EffectStage.fade_soft(tw, material, look.fade_out)
	tw.chain().tween_callback(puff.queue_free)


## See Fx.break_floor.
func break_floor(at: Vector3, radius: float, hot: Color, share: float, look: FloorBreakLook, pieces: SparkLook) -> FloorBreak:
	if not look.enabled:
		return null
	var hit := _floor_under(at)
	if hit.is_empty() or (hit["normal"] as Vector3) == Vector3.ZERO:
		return null
	var up: Vector3 = hit["normal"]
	var spot: Vector3 = hit["position"]
	var floor_ := FloorBreak.make(look, radius * look.size * share, hot)
	if hit["collider"] is AnimatableBody3D:   # (a moving floor takes its cracks along)
		(hit["collider"] as Node).add_child(floor_)
	else:
		_stage.add_child(floor_)
	floor_.global_transform = Transform3D(EffectStage.lying_on(up).rotated(up, randf() * TAU), spot)
	floor_.go(look)
	EffectStage.keep(broken_floors, floor_, look.most)
	if pieces != null:
		_sparks.throw(pieces, spot + up * 0.05, up, FloorBreak.shades(FloorBreak.tone_at(hit["collider"], spot - up * 0.02)), 1.0,
			roundi(pieces.count * share), sqrt(share), minf(floor_.reach, _floor_round(spot, floor_.reach)), share, FloorBreak.lump())
	return floor_


# The floor at `at`. Someone's head there (you landed on them): the floor they stand on, not their head; none when they're in the air.
func _floor_under(at: Vector3) -> Dictionary:
	var space := _stage.get_world_3d().direct_space_state
	var from := at + Vector3.UP * 0.5
	var low := at.y
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at + Vector3.DOWN * 1.5, Layers.SOLID))
	if not hit.is_empty() and (hit["collider"] is CharacterBody3D or hit["collider"] is RigidBody3D):
		low = minf(low, (hit["collider"] as Node3D).global_position.y)   # (their feet)
	return Combat.level_hit(space, from, Vector3(at.x, low - 1.5, at.z))


# How far the floor goes on round `at`, in metres, `far` at most: where it's shortest of four ways (pieces start on it, not in the air).
func _floor_round(at: Vector3, far: float) -> float:
	var space := _stage.get_world_3d().direct_space_state
	var least := far
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var r := 0.5
		while r < least:
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(at + way * r + Vector3.UP * 0.6, at + way * r + Vector3.DOWN * 0.6, Layers.SOLID)).is_empty():
				least = r
			r += 0.5
	return least


## The hook's claw bites a wall or a floor: sparks, and pieces of it (`body`: what it's the colour of).
func hook_bite(at: Vector3, out: Vector3, body: Node3D, sparks: SparkLook, pieces: SparkLook) -> void:
	_sparks.throw(sparks, at + out * 0.05, out, [])
	if pieces.count > 0:
		_sparks.throw(pieces, at + out * 0.05, out, FloorBreak.shades(FloorBreak.tone_at(body, at - out * 0.02)), 1.0, -1, 1.0, 1.0, -1.0, FloorBreak.lump())
