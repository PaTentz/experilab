class_name Grapple
extends Node3D
## Grappling hook (hold Q). The hook flies out to whatever is under the crosshair
## (walls, towers, ramps - and bosses: a gap closer), then reels you in. The rope
## can only get shorter, so with momentum you swing around the anchor.
##   let go of E  -> release, keep all your speed
##   jump         -> release with an upward kick
##   dash         -> a rope dash along the swing (rope_dash; off: cancel)
##   slam         -> let go and dive (rope_slam keeps half the swing)
## A small aim assist checks a narrow cone around the crosshair; the HUD can show a
## ring on the crosshair when something is in range (show_ring). Every number is in the Lab.

signal fired
signal attached(distance: float)
signal released
signal slingshot_fired(boost: float)   ## let go at the sweet spot: a burst of speed

@export_group("Hook")
@export var enabled := true   ## you have the grappling hook (hold Q)
@export var grapple_range := 42.0   ## how far the hook reaches, in metres
@export var hook_speed := 140.0          ## how fast the hook flies out, in m/s
@export var cooldown := 0.45   ## seconds before you can hook again after letting go
@export var hold_to_hang := true         ## hold the key to stay on the rope (off: tap to hook, tap again to let go)
@export_range(0.0, 6.0) var aim_assist_deg := 2.5   ## how far (degrees) from your crosshair the hook still finds something to catch
@export var show_ring := false           ## an amber ring on the crosshair when something is in hook range

@export_group("Reel")
@export var pull_accel := 60.0           ## how hard reeling in pulls you
@export var max_speed := 32.0   ## the fastest reeling in can pull you, in m/s
@export_range(0.0, 1.0) var gravity_scale := 0.55   ## how much gravity pulls on you while reeling in (0.55 = 55%)
@export var steer_accel := 10.0          ## how much your movement keys can nudge you while hooked
@export var release_distance := 2.2      ## the rope lets go when you get this close (metres) to the hook point
@export var max_hook_time := 2.5         ## with swinging off: the rope lets go after reeling in this many seconds
@export var jump_release_up := 7.0       ## jumping off the rope gives you at least this much upward speed (m/s)

@export_group("Swing")
@export var swing_mode := true           ## after a short pull, the rope holds its length and you swing (off: the old hook that reels you in all the way)
@export var zip_time := 0.3              ## seconds the hook pulls you in before you start swinging
@export var swing_gravity := 1.0         ## how strongly gravity drives the swing (1 = normal)
@export var reel_with_forward := true    ## hold forward (W) while swinging to keep reeling in
@export var swing_timeout := false       ## the rope lets go by itself after a while (off: it holds until you let go or touch the ground)
@export var max_swing_time := 6.0        ## with the timeout on: seconds on the rope before it lets go

@export_group("Arrival")
@export var ledge_pop := 7.0             ## reaching a hook point at the top of a wall kicks you up this fast (m/s) so you clear the ledge
@export_range(0.0, 1.0) var enemy_arrive_keep := 0.25   ## reaching a hooked enemy, you keep this much of your speed (0.25 = 25%) so you stop in punch range instead of flying past
@export var enemy_release_distance := 1.3   ## when you hook an enemy, the rope brings you this close (metres): punch range

@export_group("Feel")
@export var yank := 11.0                 ## the instant the hook catches, it pulls you toward it at this speed (m/s) (0 = only the gradual pull)
@export var living_rope := true          ## the rope flies out in a wave, snaps tight with a twang, shivers when pulled and sags when slack (off: a straight line)
@export var slingshot := true            ## let go at the sweet spot (the bottom of a swing, or just before you arrive) for a burst of speed; the closer you are, the bigger the burst
@export_range(0.0, 1.0) var slingshot_boost := 0.3   ## the most extra speed the slingshot adds (0.3 = 30% more)
@export var slingshot_up := 2.5          ## the most upward speed the slingshot adds, in m/s
@export var catch_cue := true            ## a very faint dot shows where the hook would catch (only when something is in range)

@export_group("Flow")
@export var refund_on_release := true    ## coming off the rope (after a moment on it) gives back your air jump, double jump and one dash, so you're never stranded
@export var kill_resets := true          ## a kill makes the hook ready again right away
@export var rope_dash := true            ## dash while on the rope for a burst along the swing (toward where you look); the rope stays on
@export var rope_dash_speed := 14.0   ## how fast the rope dash pushes you, in m/s
@export var slide_hook := 1.2            ## hooking out of a slide multiplies your speed by this (1.2 = 20% faster; 1 = no bonus)
@export var rope_slam := true            ## slam off the rope to keep half your swing speed and dive down harder (bigger shockwave)
@export var rope_to_wall := true         ## letting go of the rope gives you a fresh wall-run

@export_group("Hook punch")
@export var hook_punch := true           ## punch an enemy you've hooked (on the rope or just arrived) for a big hit
@export var hook_punch_mult := 3.0       ## hook punch damage compared with a normal punch (3 = triple)
@export var hook_punch_window := 0.6     ## seconds after you arrive during which a punch still counts as a hook punch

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
var _reel_t := 0.0             ## time spent reeling (zip + W held)
var _floor_t := 0.0            ## swinging but standing on the floor (rope slack)
var _punch_target: Node3D     ## the enemy you hooked: a punch on it is a hook punch
var _punch_t := 0.0           ## hook-punch window left after arriving
var _normal := Vector3.UP       ## surface normal at the hook point
var _rope: MeshInstance3D
var _hook: MeshInstance3D
var _rope_mesh: ImmediateMesh
var _snap_t := 9.0             ## seconds since the rope went taut (the twang)
var _fly_from := 0.0          ## how far the hook had to fly (the wave settles as it gets there)
var _time := 0.0
var aim_point := Vector3.ZERO ## where the hook would catch (HUD cue), valid while aim_hit
var slingshots := 0           ## sweet-spot releases so far (tests, recording)
var rope_dashes := 0


func _ready() -> void:
	_player = get_parent() as Player
	_player.hit_confirmed.connect(func(r: HitResult) -> void:
		if kill_resets and r.killed:
			_cd = 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.3)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rope_mesh = ImmediateMesh.new()   # a ribbon facing the camera, rebuilt every frame (it bends)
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


## Where the rope ends right now: the hook flying out or coming back, or where it holds.
## (Online: friends draw your rope to here.)
func rope_end() -> Vector3:
	return anchor if state == HOOKED else _head


## Is a punch on `enemy` right now a hook punch? (on the rope to it, or just arrived.)
func hook_punch_ready(enemy: Node) -> bool:
	if not hook_punch or enemy == null or enemy != _punch_target:
		return false
	return (state == HOOKED and _target == enemy) or _punch_t > 0.0


## The enemy you're on the rope to (or just reached through it): the sword's grapple strike.
## Not gated by hook_punch (that's the fist's switch).
func hooked_enemy() -> Node3D:
	if _punch_target == null or not is_instance_valid(_punch_target):
		return null
	return _punch_target if (state == HOOKED and _target == _punch_target) or _punch_t > 0.0 else null


## The punch landed: one hook punch per hook.
func consume_hook_punch() -> void:
	_punch_target = null
	_punch_t = 0.0


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_cd = maxf(_cd - delta, 0.0)
	_punch_t = maxf(_punch_t - delta, 0.0)
	var aim := _find_target() if enabled and state == IDLE else {}
	aim_hit = not aim.is_empty()
	if aim_hit:
		aim_point = aim["position"]
	if enabled and InputMap.has_action("grapple"):
		if Input.is_action_just_pressed("grapple"):
			if state == IDLE:
				fire()
			elif not hold_to_hang:
				release(true)
		elif hold_to_hang and not Input.is_action_pressed("grapple") and (state == FLYING or state == HOOKED):
			release(true)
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
	_update_visuals(delta)


## Shoot the hook at what's under the crosshair (or a miss that flies out and back).
func fire() -> bool:
	if not enabled or state != IDLE or _cd > 0.0 or _player.mantle.active():
		return false
	var hit := _find_target()
	var cam := _player.camera.global_transform
	_head = _hand()
	_target = null
	_snap_t = 9.0
	if hit.is_empty():
		anchor = cam.origin - cam.basis.z * grapple_range
		state = FLYING
		_rope_len = -1.0   # a miss: flies out, comes back
	else:
		anchor = hit["position"]
		_normal = hit["normal"]
		var col := hit["collider"] as Node3D
		if col is CharacterBody3D or col is RigidBody3D or col is AnimatableBody3D:
			_target = col   # moving thing: the anchor rides along
			_local = col.global_transform.affine_inverse() * anchor
		state = FLYING
		_rope_len = 0.0
	_fly_from = maxf(_head.distance_to(anchor), 0.1)
	fired.emit()
	return true


## Let go. by_player: you let go yourself (key up, a jump): a sweet-spot release slingshots you.
func release(by_player := false) -> void:
	if state == HOOKED or state == FLYING:
		var was_hooked := state == HOOKED
		if by_player and was_hooked:
			_try_slingshot()
		state = RETRACTING
		if _target != _punch_target:
			_punch_target = null
		elif _punch_t <= 0.0 and anchor.distance_to(_body_point()) < 6.0:
			_punch_t = hook_punch_window   # let go of E just before arriving: still counts
		_target = null
		_cd = cooldown
		if was_hooked:
			_refund()
			released.emit()


## Off the rope: never stranded. After a moment on it, your air jumps and a dash come back,
## and a wall right after is a fresh wallrun.
func _refund() -> void:
	if refund_on_release and _hooked_t > 0.15:
		_player.refresh_air()
		_player.dash.charges = minf(_player.dash.charges + 1.0, float(_player.dash.max_charges()))
	if rope_to_wall:
		_player._wallrun_time = 0.0
		_player._wallrun_cd = 0.0


## Dash on the rope: a burst along the swing, toward where you look (the rope stays on).
func do_rope_dash() -> void:
	var dir := (anchor - _body_point()).normalized()
	var fwd := -_player.camera.global_transform.basis.z
	var t := fwd - dir * fwd.dot(dir)
	if t.length() < 0.2:   # looking straight along the rope: keep going the way you swing
		t = _player.velocity - dir * _player.velocity.dot(dir)
	if t.length_squared() < 0.0001:
		t = fwd
	t = t.normalized()
	var v := _player.velocity
	var before := v.length()
	v += t * (maxf(v.dot(t), 0.0) + rope_dash_speed - v.dot(t))
	_player.velocity = v.limit_length(maxf(max_speed * 1.5, before))
	_snap_t = 0.0   # the rope twangs with it
	rope_dashes += 1
	_player.camera.punch_fov(8.0)
	_player.camera.add_trauma(0.2)
	Telemetry.log_event("rope_dash", {"speed": snappedf(_player.velocity.length(), 0.1)})


## Jumping off the rope: let go with an upward kick.
func jump_release() -> void:
	if state != HOOKED:
		return
	_try_slingshot()   # judged on how you were moving before the kick
	_player.velocity.y = maxf(_player.velocity.y, jump_release_up)
	release()


## How close letting go right now is to the sweet spot, 0..1: the bottom of a swing (below the
## hook, moving across the rope), or the end of a zip (rushing at the hook, nearly there).
## Needs speed; not on an enemy.
func sweet_quality() -> float:
	if state == HOOKED and towing():   # on a tow: the target says how built-up the release is
		return clampf(float(_target.call("tow_quality")), 0.0, 1.0)
	if not slingshot or state != HOOKED or _pulled_to_enemy():
		return 0.0
	var v := _player.velocity
	var speed := v.length()
	var to := anchor - _body_point()
	var dist := to.length()
	if speed < 5.0 or dist < 0.01:
		return 0.0
	var dir := to / dist
	var along := v.dot(dir) / speed   # 1 = straight at the hook, 0 = across the rope
	var bottom := clampf((dir.y - 0.3) / 0.5, 0.0, 1.0) * clampf(1.0 - absf(along) / 0.6, 0.0, 1.0)
	var zip_end := clampf((along - 0.6) / 0.35, 0.0, 1.0) * clampf((8.0 - dist) / 4.0, 0.0, 1.0)
	return maxf(bottom, zip_end) * smoothstep(5.0, 10.0, speed)


func sweet_spot() -> bool:
	return sweet_quality() >= 0.5


func _try_slingshot() -> bool:
	var q := sweet_quality()
	if q < 0.15:
		return false
	var v := _player.velocity
	var frac := float(_target.call("tow_bonus")) if towing() else slingshot_boost   # a tow sends you off faster than what towed you
	var boost := v.length() * frac * q
	v += v.normalized() * boost
	v.y += slingshot_up * q
	_player.velocity = v.limit_length(maxf(max_speed * 1.5, _player.velocity.length()))
	slingshots += 1
	_player.camera.punch_fov(3.0 + 6.0 * q)
	_player.camera.add_trauma(0.04 + 0.08 * q)
	Telemetry.log_event("slingshot", {"speed": snappedf(_player.velocity.length(), 0.1), "q": snappedf(q, 0.01)})
	slingshot_fired.emit(boost)
	return true


func _attach() -> void:
	_head = anchor
	if _rope_len < 0.0:   # missed: nothing to hold
		state = RETRACTING
		_cd = cooldown * 0.5
		return
	state = HOOKED
	_hooked_t = 0.0
	_reel_t = 0.0
	_floor_t = 0.0
	_rope_len = (anchor - _body_point()).length()
	_punch_target = _target if _target != null and _target.is_in_group("enemies") else null
	_punch_t = 0.0
	_player.slam.cancel()
	if _player.sliding and slide_hook > 1.0:   # out of a slide: the ground speed carries into the swing
		_player.velocity.x *= slide_hook
		_player.velocity.z *= slide_hook
	_player.end_slide()
	_player.camera.punch_fov(6.0)
	_player.camera.add_trauma(0.15)
	_snap_t = 0.0
	if yank > 0.0:   # the catch yanks you: a burst toward the hook, on top of your momentum
		_player.velocity += (anchor - _body_point()).normalized() * yank
	attached.emit(_rope_len)


## Reeling in right now: the opening yank, or (swinging) W held.
func is_reeling() -> bool:
	if towing():   # on a tow: no zip in, you trail on the rope (hold forward to reel in for a hit)
		return reel_with_forward and InputMap.has_action("move_forward") and Input.is_action_pressed("move_forward")
	if not swing_mode or _hooked_t < zip_time:
		return true
	return reel_with_forward and InputMap.has_action("move_forward") and Input.is_action_pressed("move_forward")


## The player's velocity while hooked (called from Player._physics_process instead of
## normal movement). Returns the horizontal part; sets velocity.y itself.
func pull(delta: float, wish: Vector3) -> Vector3:
	var v := _player.velocity
	_hooked_t += delta
	var to := anchor - _body_point()
	var dist := to.length()
	var reeling := is_reeling()
	if reeling:
		_reel_t += delta
	var on_enemy := _pulled_to_enemy()
	var arrive_at := enemy_release_distance if on_enemy else release_distance
	# Pressed against the enemy counts too (hooked its head from below...).
	var at_enemy := on_enemy and Combat.surface_distance(_target, _player.camera.global_position) < 1.2
	if (dist < arrive_at or at_enemy) and (reeling or not towing()):   # a tow you trail on doesn't end because it swung close
		_arrive()
		v = _player.velocity
		return Vector3(v.x, 0.0, v.z)
	# Rope went slack on the floor (swung to a stop, or hooked something low): let go.
	_floor_t = _floor_t + delta if _player.is_on_floor() and not reeling else 0.0
	if not towing() and (_reel_t > max_hook_time or (swing_timeout and _hooked_t > max_swing_time) or _floor_t > 0.25):   # a tow drags you along the floor on purpose
		release()
		return Vector3(v.x, 0.0, v.z)
	var dir := to / dist
	var grav := gravity_scale if reeling else swing_gravity
	v.y -= _player.gravity * grav * delta
	if reeling:
		v += dir * pull_accel * delta
	v += wish * steer_accel * delta
	# The rope only shortens: no moving away from the anchor past its length (= swing).
	if dist >= _rope_len:
		var away := -v.dot(dir)
		if away > 0.0:
			v += dir * away
	if reeling:   # reeling shortens the rope; swinging keeps its length (slack is fine)
		_rope_len = minf(_rope_len, dist)
	v = v.limit_length(maxf(max_speed, Vector3(v.x, 0, v.z).length()))
	_player.velocity = v
	return Vector3(v.x, 0.0, v.z)


## On the rope to something running that drags you along (DROMO): it says how much a
## release sends you off with (tow_quality 0..1, tow_bonus), and you aren't dropped for
## dragging along the floor. The target has tows() -> bool, tow_quality(), tow_bonus().
func towing() -> bool:
	return _target != null and is_instance_valid(_target) and _target.has_method("tows") and bool(_target.call("tows"))


## On the rope to an enemy that reels you in for a hook punch (not one that holds the
## rope still as a swing point: a floater, see Wisp.holds_rope).
func _pulled_to_enemy() -> bool:
	if _punch_target == null or _target != _punch_target or not is_instance_valid(_target):
		return false
	return not (_target.has_method("holds_rope") and _target.call("holds_rope"))


## Reached the hook point. An enemy: brake so you land in punch range (hook punch
## window opens; an enemy that holds the rope, like a floater, doesn't brake you). A wall
## above you: pop up so you clear the ledge instead of sticking.
func _arrive() -> void:
	var v := _player.velocity
	if _punch_target != null and _target == _punch_target:
		_punch_t = hook_punch_window
		if _pulled_to_enemy():
			v *= enemy_arrive_keep
	elif anchor.y > _body_point().y - 0.3 and _normal.y > -0.5:   # a wall or a top, not a ceiling
		v.y = maxf(v.y, ledge_pop)
	_player.velocity = v
	release()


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
		var a := deg_to_rad(aim_assist_deg * (Pad.grapple_assist_mult if Pad.using_pad else 1.0))   # a stick aims coarser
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


func _update_visuals(delta: float) -> void:
	_time += delta
	_snap_t += delta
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
	_rope.global_transform = Transform3D.IDENTITY
	var cam := _player.camera.global_position
	var axis := span / span_len
	var across := axis.cross(cam - (from + span * 0.5))   # sideways on screen
	across = across.normalized() if across.length_squared() > 1e-6 else Vector3.RIGHT
	var reeling := state == HOOKED and is_reeling()
	var width := 0.018 if reeling else 0.028
	var n := 28 if living_rope else 1
	# Shape: the hook flies out with a wave that settles as it gets there; the catch twangs;
	# reeling shivers under tension; swinging closer than the rope's length sags.
	var wave := 0.0
	var twang := 0.0
	var sag := 0.0
	var sweet := sweet_quality() if living_rope else 0.0   # the rope hums tighter as you near the sweet spot
	if living_rope:
		if state == FLYING:
			var left := clampf(head.distance_to(anchor) / maxf(_fly_from, 0.1), 0.0, 1.0)
			wave = 0.18 * (0.3 + 0.7 * left)
		elif state == RETRACTING:
			wave = 0.12
		elif state == HOOKED:
			var k := clampf(1.0 - _snap_t / 0.18, 0.0, 1.0)
			twang = 0.12 * k * k
			if not reeling and _rope_len > 0.0:
				sag = clampf((_rope_len - _body_point().distance_to(anchor)) * 0.5, 0.0, 1.5)
	_rope_mesh.clear_surfaces()
	_rope_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var prev := from
	for i in n + 1:
		var t := float(i) / n
		var p := from + span * t
		if living_rope and i > 0 and i < n:
			var env := sin(PI * t)
			p += across * (wave * env * sin(t * TAU * 2.0 - _time * 30.0))
			p += across * (twang * env * sin(3.0 * PI * t + _time * 60.0))
			if reeling:
				p += across * (0.008 * env * sin(_time * 90.0 + t * 40.0))
			p += across * (0.02 * sweet * env * sin(_time * 120.0 + t * 55.0))
			p += Vector3.DOWN * (sag * 4.0 * t * (1.0 - t))
		var tangent := (p - prev) if i > 0 else axis
		prev = p
		var side := tangent.cross(cam - p)
		side = side.normalized() * width * 0.5 if side.length_squared() > 1e-8 else across * width * 0.5
		_rope_mesh.surface_add_vertex(p - side)
		_rope_mesh.surface_add_vertex(p + side)
	_rope_mesh.surface_end()
