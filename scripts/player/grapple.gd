class_name Grapple
extends Node3D
## Grappling hook (hold E). The hook flies out to whatever is under the crosshair
## (walls, towers, ramps - and bosses: a gap closer), then reels you in. The rope
## can only get shorter, so with momentum you swing around the anchor.
##   let go of E  -> release, keep all your speed
##   jump         -> release with an upward kick
##   dash / slam  -> cancel
## A small aim assist checks a narrow cone around the crosshair; the HUD can show a
## ring on the crosshair when something is in range (show_ring). Every number is in the Lab.

signal fired
signal attached(distance: float)
signal released

@export var enabled := true
@export var grapple_range := 42.0
@export var hook_speed := 140.0          ## how fast the hook flies out (m/s)
@export var pull_accel := 60.0           ## reel-in force
@export var max_speed := 32.0
@export_range(0.0, 1.0) var gravity_scale := 0.55   ## gravity while hooked (swings need some)
@export var steer_accel := 10.0          ## WASD nudges while hooked
@export var release_distance := 2.2      ## auto-release this close to the anchor
@export var max_hook_time := 2.5         ## auto-release after this long
@export var jump_release_up := 7.0       ## jumping off the rope: at least this much upward speed
@export var cooldown := 0.45
@export var hold_to_hang := true         ## off: tap to hook, tap again to let go
@export_range(0.0, 6.0) var aim_assist_deg := 2.5   ## cone around the crosshair that still finds a target
@export var show_ring := false           ## amber ring on the crosshair when something is in hook range

enum { IDLE, FLYING, HOOKED, RETRACTING }

var state := IDLE
var anchor := Vector3.ZERO
var aim_hit := false          ## something hookable under the crosshair (HUD)
var _player: Player
var _target: Node3D           ## anchor follows this (moving bodies, e.g. a boss)
var _local := Vector3.ZERO    ## anchor in _target's space
var _head := Vector3.ZERO     ## hook head position (flying / retracting)
var _rope_len := 0.0
var _hooked_t := 0.0
var _cd := 0.0
var _rope: MeshInstance3D
var _hook: MeshInstance3D
var _rope_mesh: CylinderMesh


func _ready() -> void:
	_player = get_parent() as Player
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.3)
	_rope_mesh = CylinderMesh.new()
	_rope_mesh.top_radius = 0.014
	_rope_mesh.bottom_radius = 0.014
	_rope_mesh.height = 1.0
	_rope_mesh.radial_segments = 6
	_rope = MeshInstance3D.new()
	_rope.mesh = _rope_mesh
	_rope.material_override = mat
	_rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rope.top_level = true
	_rope.visible = false
	add_child(_rope)
	var hm := SphereMesh.new()
	hm.radius = 0.14
	hm.height = 0.28
	_hook = MeshInstance3D.new()
	_hook.mesh = hm
	var hmat := mat.duplicate() as StandardMaterial3D
	hmat.albedo_color = Color(1.0, 0.5, 0.2)
	_hook.material_override = hmat
	_hook.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hook.top_level = true
	_hook.visible = false
	add_child(_hook)


func is_pulling() -> bool:
	return state == HOOKED


func is_busy() -> bool:
	return state != IDLE


func cooldown_left() -> float:
	return _cd


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_cd = maxf(_cd - delta, 0.0)
	aim_hit = enabled and state == IDLE and not _find_target().is_empty()
	if enabled and InputMap.has_action("grapple"):
		if Input.is_action_just_pressed("grapple"):
			if state == IDLE:
				fire()
			elif not hold_to_hang:
				release()
		elif hold_to_hang and not Input.is_action_pressed("grapple") and (state == FLYING or state == HOOKED):
			release()
	match state:
		FLYING:
			var to := anchor - _head
			var step := hook_speed * delta
			if to.length() <= step:
				_attach()
			else:
				_head += to.normalized() * step
		RETRACTING:
			var back := _hand() - _head
			var step2 := hook_speed * 1.5 * delta
			if back.length() <= step2:
				state = IDLE
			else:
				_head += back.normalized() * step2
		HOOKED:
			if _target != null:
				if is_instance_valid(_target) and _target.is_inside_tree():
					anchor = _target.global_transform * _local
				else:
					release()
	_update_visuals()


## Shoot the hook at what's under the crosshair (or a miss that flies out and back).
func fire() -> bool:
	if not enabled or state != IDLE or _cd > 0.0 or _player.mantling:
		return false
	var hit := _find_target()
	var cam := _player.camera.global_transform
	_head = _hand()
	_target = null
	if hit.is_empty():
		anchor = cam.origin - cam.basis.z * grapple_range
		state = FLYING
		_rope_len = -1.0   # a miss: flies out, comes back
	else:
		anchor = hit["position"]
		var col := hit["collider"] as Node3D
		if col is CharacterBody3D or col is RigidBody3D or col is AnimatableBody3D:
			_target = col   # moving thing: the anchor rides along
			_local = col.global_transform.affine_inverse() * anchor
		state = FLYING
		_rope_len = 0.0
	fired.emit()
	return true


func release() -> void:
	if state == HOOKED or state == FLYING:
		var was_hooked := state == HOOKED
		state = RETRACTING
		_target = null
		_cd = cooldown
		if was_hooked:
			released.emit()


## Jumping off the rope: let go with an upward kick.
func jump_release() -> void:
	if state != HOOKED:
		return
	_player.velocity.y = maxf(_player.velocity.y, jump_release_up)
	release()


func _attach() -> void:
	_head = anchor
	if _rope_len < 0.0:   # missed: nothing to hold
		state = RETRACTING
		_cd = cooldown * 0.5
		return
	state = HOOKED
	_hooked_t = 0.0
	_rope_len = (anchor - _body_point()).length()
	_player.slamming = false
	_player.sliding = false
	_player.camera.punch_fov(6.0)
	_player.camera.add_trauma(0.15)
	attached.emit(_rope_len)


## The player's velocity while hooked (called from Player._physics_process instead of
## normal movement). Returns the horizontal part; sets velocity.y itself.
func pull(delta: float, wish: Vector3) -> Vector3:
	var v := _player.velocity
	_hooked_t += delta
	var to := anchor - _body_point()
	var dist := to.length()
	if dist < release_distance or _hooked_t > max_hook_time:
		release()
		return Vector3(v.x, 0.0, v.z)
	var dir := to / dist
	v.y -= _player.gravity * gravity_scale * delta
	v += dir * pull_accel * delta
	v += wish * steer_accel * delta
	# The rope only shortens: no moving away from the anchor past its length (= swing).
	if dist >= _rope_len:
		var away := -v.dot(dir)
		if away > 0.0:
			v += dir * away
	_rope_len = minf(_rope_len, dist)
	v = v.limit_length(maxf(max_speed, Vector3(v.x, 0, v.z).length()))
	_player.velocity = v
	return Vector3(v.x, 0.0, v.z)


func _body_point() -> Vector3:
	return _player.global_position + Vector3.UP * 1.0


## Left hand, a little below the view: where the rope starts.
func _hand() -> Vector3:
	return _player.camera.global_transform * Vector3(-0.3, -0.25, -0.7)


## Something hookable under the crosshair (with a small aim-assist cone): ray result or {}.
func _find_target() -> Dictionary:
	var cam := _player.camera.global_transform
	var space := _player.get_world_3d().direct_space_state
	var fwd := -cam.basis.z
	var best := {}
	var best_err := INF
	var dirs: Array[Vector3] = [fwd]
	if aim_assist_deg > 0.0:
		var a := deg_to_rad(aim_assist_deg)
		for i in 8:
			var axis := (cam.basis.x * cos(TAU * i / 8.0) + cam.basis.y * sin(TAU * i / 8.0)).normalized()
			dirs.append(fwd.rotated(axis, a))
	for d in dirs:
		var q := PhysicsRayQueryParameters3D.create(cam.origin, cam.origin + d * grapple_range)
		q.collision_mask = 1
		q.exclude = [_player.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var err := d.angle_to(fwd)
		if err < best_err:
			best_err = err
			best = hit
		if d == fwd:
			break   # straight-on hit wins
	return best


func _update_visuals() -> void:
	var vis := state != IDLE
	_rope.visible = vis
	_hook.visible = vis
	if not vis:
		return
	var head := anchor if state == HOOKED else _head
	var from := _hand()
	var span := head - from
	var span_len := span.length()
	if span_len < 0.01:
		_rope.visible = false
		return
	_hook.global_position = head
	_rope_mesh.height = span_len
	var up := span / span_len
	var side := up.cross(Vector3.UP)
	if side.length_squared() < 0.001:
		side = up.cross(Vector3.RIGHT)
	side = side.normalized()
	_rope.global_transform = Transform3D(Basis(side, up, side.cross(up)), from + span * 0.5)
