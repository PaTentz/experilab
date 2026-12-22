class_name SwordLunge
extends RefCounted
## How a slash carries you: the last metres to the enemy you aim at (Lunge), or a short step forward if nobody is there
## (Slash Step). It nudges your body along, so walls stop you, and leaves your speed as it is. The Sword owns one and
## ticks it; how much of the pull is left belongs to the slash (SwordSwing).

const CLOSE_ENOUGH := 0.55   ## the pull ends this near, as a share of the slash's reach

var target: Node = null      ## what the next slash would pull you to (the crosshair brackets it), or what this one does

var _sword: Sword


func _init(sword: Sword) -> void:
	_sword = sword


## Every tick, for the crosshair's brackets. able: you could slash now.
func look(able: bool) -> void:
	if _sword.swinging():
		target = _sword.swing.lunge_to
	elif not (_sword.st.lunge and able):
		target = null
	elif Engine.get_physics_frames() % 3 == 0:   # (every 3rd tick is plenty; the slash looks again itself)
		target = _find()


## The best one to lunge at: alive, in front, within range, closest to your aim.
func _find() -> Node:
	var st := _sword.st
	var eye := _sword.player.camera.global_position
	var fwd := -_sword.player.camera.global_basis.z
	var best: Node = null
	var best_dot := st.lunge_cone
	for t: Node in Combat.enemies(_sword.get_tree()):
		if not Combat.is_alive(t) or Combat.surface_distance(t, eye) > st.lunge_range:
			continue
		var dot := (Combat.center(t) - eye).normalized().dot(fwd)
		if dot > best_dot and Combat.reaches(eye, t):   # (behind a wall: no lunge at it. The ray last: only for a better one)
			best_dot = dot
			best = t
	return best


## A slash just started. A combo slash goes to what you aim at (no one there: a step forward), a grapple strike to what
## you hooked; a dash or a slide already carries you.
func start(swing: SwordSwing) -> void:
	if swing.move == "grapple":
		swing.lunge_to = _sword.hooked_enemy()
	elif swing.move == "" and _sword.st.lunge:
		swing.lunge_to = _find()
	if swing.lunge_to != null:
		swing.lunge_left = _sword.st.lunge_time
		_sword.lunged.emit()
	elif swing.move == "":
		swing.step_left = _sword.st.slash_step


## A tick of the slash: carries you on.
func carry(swing: SwordSwing, delta: float) -> void:
	if swing.lunge_left > 0.0:
		swing.lunge_left -= delta
		_pull(swing, delta)
		if _sword.st.quick_cut and swing.lunge_left > 0.0:   # quick: the blade waits cocked until you arrive, then cuts at once
			swing.time = minf(swing.time, swing.cuts_from())
	if swing.step_left > 0.0:
		_step(swing, delta)


func _pull(swing: SwordSwing, delta: float) -> void:
	var player := _sword.player
	if not player.can_process() or not is_instance_valid(swing.lunge_to) or not Combat.is_alive(swing.lunge_to):   # (you died: your body is off, out of the physics)
		swing.lunge_left = 0.0
		return
	var eye := player.camera.global_position
	if Combat.surface_distance(swing.lunge_to, eye) <= _sword.st.reach * CLOSE_ENOUGH:
		swing.lunge_left = 0.0
		return
	var way := Combat.closest_point(swing.lunge_to, eye) - eye
	if player.is_on_floor():
		way.y = maxf(way.y, 0.0) * 0.3
	player.move_and_collide(way.normalized() * _sword.st.lunge_speed * delta)


## Forward, flat along the look; on the ground a ledge ahead stops it.
func _step(swing: SwordSwing, delta: float) -> void:
	var st := _sword.st
	var player := _sword.player
	var fwd := -player.camera.global_basis.z
	fwd.y = 0.0
	if not player.can_process() or fwd.length() < 0.01:   # (you died: as in _pull)
		swing.step_left = 0.0
		return
	fwd = fwd.normalized()
	var d := minf(swing.step_left, st.slash_step / maxf(st.slash_step_time, 0.01) * delta)
	swing.step_left -= d
	if player.is_on_floor():
		var ahead := player.global_position + fwd * (d + 0.45) + Vector3.UP * 0.5
		var ray := PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 1.4, player.collision_mask, [player.get_rid()])
		if player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			swing.step_left = 0.0   # (a ledge: no step off it)
			return
	player.move_and_collide(fwd * d)
