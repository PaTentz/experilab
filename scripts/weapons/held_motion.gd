class_name HeldMotion
extends RefCounted
## How a weapon in your hands moves with you. Shared by every gun (GunView) and the sword, so
## they all feel like one body: springs that trail your look and your movement, steps you can
## feel, slow breathing when you stand still, and jolts for what you do (jump, double jump,
## landing, dash, slam, the grapple, getting hit). Looks only: nothing here changes a shot.
##
## The owner sets the feel each frame (from its own knobs), calls tick(), then adds `offset`
## (camera space, metres) and `turn` (pitch, yaw, roll, radians) to where it holds the weapon.
## weight: 1 = a medium weapon; heavier follows slower, swings wider and settles later.

var enabled := true
var look_lag := 1.0      ## how far it trails your turns
var move_lean := 1.0     ## how much strafing, jumping and falling move it (and running forward, unless pullback says)
var pullback := -1.0     ## how far running forward pulls it back toward you; -1 = as move_lean (the sword)
var pullback_max := 0.09 ## (with pullback) the furthest back that takes it, in metres
var limit := 1.0         ## how far your turns and your movement may take it at most, times normal (0.08 m, 0.3 radians)
var spring := 16.0       ## how fast it springs back (lower = looser)
var bounce := 0.35       ## how much it overshoots as it settles (0 = none)
var weight := 1.0        ## 1 = medium; more = slower, wider, settles later
var steps := 1.0         ## how much each step shows
var breathing := 1.0     ## how much it drifts when you stand still
var jolts := 1.0         ## how hard jumps, landings, dashes and the grapple jolt it
var hit_jolts := 1.0     ## how hard getting hit knocks it. It has a spring of its own (HIT_SPRING): with a stiff one (spring) you'd never see it
var hit_lifts := 0.0     ## how much one from in front or behind throws it up and over, too (0 = that only pushes it back at you, which you hardly see)

var offset := Vector3.ZERO   ## where it is pushed to now (camera space, metres)
var turn := Vector3.ZERO     ## how it is turned now (pitch, yaw, roll, radians)

var player: Player
var _at := Vector3.ZERO      ## what the spring does of offset and turn...
var _tilt := Vector3.ZERO
var _pv := Vector3.ZERO
var _rv := Vector3.ZERO
var _hit_at := Vector3.ZERO  ## ...and what the last hit does
var _hit_tilt := Vector3.ZERO
var _hit_pv := Vector3.ZERO
var _hit_rv := Vector3.ZERO
var _look := Vector2.INF
var _step_t := 0.0
var _step_amt := 0.0
var _breath_t := 0.0
var _rope := 0.0
var _slam := 0.0
var _crouch := 0.0
var _dash_pending := false


## Follow this player: their jumps, landings, dashes, hits and hooks jolt the weapon.
func attach(p: Player) -> void:
	player = p
	p.jumped.connect(func() -> void: _jolt(Vector3(0.0, -0.55, 0.0), Vector3(-1.6, 0.0, 0.0)))
	p.double_jumped.connect(_flick)
	p.air_jumped.connect(_flick)
	p.landed.connect(_on_land)
	p.slammed.connect(func(fall: float) -> void:
		var f := clampf(fall / 30.0, 0.3, 1.0)
		_jolt(Vector3(0.0, -2.4 * f, 0.4 * f), Vector3(-5.0 * f, 0.0, 0.0)))
	p.hurt.connect(_on_hurt)
	var xxx := p.get_node_or_null(^"Malfunction") as Malfunction   # (by its place: the player isn't ready yet)
	if xxx != null:   # (XXX: her arms jerk by themselves)
		xxx.twitched.connect(func(strength: float) -> void: _jolt(Vector3(randf_range(-0.7, 0.7), randf_range(-0.3, 0.6), randf_range(-0.3, 0.3)) * strength,
			Vector3(randf_range(-2.0, 2.0), randf_range(-2.0, 2.0), randf_range(-5.0, 5.0)) * strength))
	p.dashed.connect(func() -> void: _dash_pending = true)   # (the dash's speed is there next frame)
	p.did.connect(func(what: StringName) -> void:   # (the hook going out kicks the hands forward; catching tugs them back)
		if what == &"hook_fired":
			_jolt(Vector3(0.0, 0.1, 0.6), Vector3(2.2, 0.0, 0.0))
		elif what == &"hooked":
			_jolt(Vector3(0.0, 0.0, -0.5), Vector3(-1.2, 0.0, 0.0)))


## Back to rest at once (put away, respawned).
func reset() -> void:
	_stand_still()
	_look = Vector2.INF
	_dash_pending = false


func _stand_still() -> void:
	for what: StringName in [&"offset", &"turn", &"_at", &"_tilt", &"_pv", &"_rv", &"_hit_at", &"_hit_tilt", &"_hit_pv", &"_hit_rv"]:
		set(what, Vector3.ZERO)


## Where the look and your movement want the weapon (camera space): [offset, turn].
## look_rate: rad/s (x = yaw, + turning left; y = pitch, + looking up). vel: your velocity in
## camera space. It trails the look; drifts against a strafe, drops behind a jump, floats up in
## a fall, and running forward pulls it back and down (more at dash speed).
static func sway_target(look_rate: Vector2, vel: Vector3, lag := 1.0, lean := 1.0, w := 1.0, pull := -1.0, pull_max := 0.09, most := 1.0) -> Array:
	var lr := look_rate.clamp(Vector2(-12.0, -12.0), Vector2(12.0, 12.0)) * lag * w
	var fwd := maxf(-vel.z, 0.0) * (lean if pull < 0.0 else pull)   # (running forward: its own setting, if it has one)
	var p := Vector3(lr.x * 0.006, -lr.y * 0.006, 0.0) \
		+ Vector3(-vel.x * 0.0025 * lean, -vel.y * 0.004 * lean - fwd * 0.0012, fwd * 0.0025) * w
	var r := Vector3(-lr.y * 0.03, -lr.x * 0.035, -vel.x * 0.012 * lean * w)
	var lim := 0.08 * maxf(w, 1.0) * most
	var tilt := Vector3(0.3, 0.3, 0.3) * maxf(w, 1.0) * most
	var back := pull_max * maxf(w, 1.0) if pull >= 0.0 else 0.09 * maxf(w, 1.0)   # (how far back at most: its own setting, with Run Pullback)
	return [p.clamp(Vector3(-lim, -lim, -0.04), Vector3(lim, lim, back)), r.clamp(-tilt, tilt)]


func tick(delta: float) -> void:
	if player == null or delta <= 0.0:
		return
	var look := Vector2(player.rotation.y, player.head.rotation.x)
	var rate := Vector2.ZERO
	if _look != Vector2.INF:
		rate = Vector2(angle_difference(_look.x, look.x), look.y - _look.y) / delta
	_look = look
	if not enabled:
		_stand_still()
		return
	var cam_inv: Basis = player.camera.global_basis.inverse()
	var vel: Vector3 = cam_inv * player.velocity
	if _dash_pending:   # whipped back, rolled toward the way you dashed
		_dash_pending = false
		var side := (cam_inv * Vector3(player.velocity.x, 0.0, player.velocity.z).normalized()).x
		_jolt(Vector3(-side * 0.5, -0.15, 1.1), Vector3(0.6, side * 1.5, -side * 4.0))
	var want := sway_target(rate, vel, look_lag, move_lean, weight, pullback, pullback_max, limit)
	var p: Vector3 = want[0]
	var r: Vector3 = want[1]
	# Steps: a figure-eight with a dip on each footfall (on the floor or along a wall), bigger
	# and quicker sprinting; standing still, a slow breath.
	var on_floor := player.is_on_floor() and not player.sliding
	var walking := on_floor or player.wallrun.active()
	var hspeed := player.get_horizontal_speed()
	var step_want := clampf(hspeed / player.run_speed, 0.0, 1.5) * (1.3 if player.sprinting else 1.0) if walking else 0.0
	_step_amt = lerpf(_step_amt, step_want, 1.0 - exp(-10.0 * delta))
	if walking:
		_step_t += delta * hspeed * 1.1
	var s := _step_amt * steps
	p += Vector3(sin(_step_t) * 0.011, -absf(sin(_step_t)) * 0.016 + 0.006, 0.0) * s
	r += Vector3(-absf(sin(_step_t)) * 0.02, sin(_step_t) * 0.012, sin(_step_t) * 0.018) * s
	_breath_t += delta
	var calm := clampf(1.0 - _step_amt * 2.0, 0.0, 1.0) * breathing * (1.0 if on_floor else 0.0)
	p += Vector3(sin(_breath_t * 0.7) * 0.0025, sin(_breath_t * 1.4) * 0.0035, 0.0) * calm * weight
	r += Vector3(sin(_breath_t * 1.4 + 0.6) * 0.01, sin(_breath_t * 0.5) * 0.006, 0.0) * calm * weight
	# The grapple: on the rope the weapon leans into the pull and hangs toward the rope's side.
	var g := player.grapple
	var hooked := g != null and g.state == Grapple.HOOKED
	_rope = lerpf(_rope, 1.0 if hooked else 0.0, 1.0 - exp(-8.0 * delta))
	if _rope > 0.01 and g != null:
		var rd: Vector3 = (cam_inv * (g.anchor - player.global_position)).normalized() if hooked else Vector3.ZERO
		p += Vector3(rd.x * 0.025, rd.y * 0.012 - 0.01, 0.015) * _rope
		r += Vector3(-0.06, rd.x * 0.08, -rd.x * 0.3) * _rope
	# A slam dive: the weapon rides up as you drop. Crouched: a little lower and closer.
	_slam = lerpf(_slam, 1.0 if player.slam != null and player.slam.active() else 0.0, 1.0 - exp(-14.0 * delta))
	p += Vector3(0.0, 0.035, 0.02) * _slam
	r += Vector3(0.3, 0.0, 0.0) * _slam
	_crouch = lerpf(_crouch, 1.0 if player.crouching and on_floor else 0.0, 1.0 - exp(-10.0 * delta))
	p += Vector3(-0.012, -0.022, 0.03) * _crouch
	r += Vector3(0.0, 0.0, 0.06) * _crouch
	# Spring there (heavier: softer spring, so it follows later and settles later).
	var k := spring / sqrt(maxf(weight, 0.1))
	var damp := 2.0 * k * (1.0 - 0.6 * bounce)
	var hit_k := HIT_SPRING / sqrt(maxf(weight, 0.1))
	var left := minf(delta, 0.1)
	while left > 0.0:   # (small steps: stays steady at any frame rate)
		var dt := minf(left, 1.0 / 120.0)
		left -= dt
		_pv += ((p - _at) * k * k - _pv * damp) * dt
		_at += _pv * dt
		_rv += ((r - _tilt) * k * k - _rv * damp) * dt
		_tilt += _rv * dt
		_hit_pv -= (_hit_at * hit_k + _hit_pv * HIT_SETTLES) * hit_k * dt
		_hit_at += _hit_pv * dt
		_hit_rv -= (_hit_tilt * hit_k + _hit_rv * HIT_SETTLES) * hit_k * dt
		_hit_tilt += _hit_rv * dt
	offset = _at + _hit_at
	turn = _tilt + _hit_tilt

const HIT_SPRING := 16.0    ## how fast it's back in place after a hit (a weapon of weight 1)
const HIT_SETTLES := 1.58   ## (2 = it doesn't swing past)


## A sudden push: sets the weapon moving (metres/s, radians/s), the spring brings it back.
func _jolt(pv: Vector3, rv: Vector3) -> void:
	if not enabled:
		return
	var w := sqrt(maxf(weight, 0.1)) * jolts
	_pv += pv * w
	_rv += rv * w


## A double jump / air jump: a quick flick up.
func _flick() -> void:
	_jolt(Vector3(0.0, 0.35, 0.0), Vector3(2.6, 0.0, 0.0))


## Landing: the weapon drops by how hard you came down (a hop: barely; a big fall: a real dip).
func _on_land(fall: float) -> void:
	var f := clampf((fall - 3.0) / 22.0, 0.0, 1.0)
	_jolt(Vector3(0.0, -0.35 - 2.0 * f, 0.15 * f), Vector3(-0.8 - 4.0 * f, 0.0, 0.0))


## A hit: the weapon jolts away from the side it came from (as the red damage marker shows).
func _on_hurt(_amount: float) -> void:
	if player.last_hit_soft or not enabled:   # (a condition ticking: no jolt)
		return
	var from: Vector3 = player.camera.global_basis.inverse() * player.last_hurt_from
	var up := absf(from.z) * hit_lifts
	var w := sqrt(maxf(weight, 0.1)) * hit_jolts
	_hit_pv += Vector3(-from.x * 0.9, 0.25 + up, absf(from.z) * 0.3 + 0.3) * w
	_hit_rv += Vector3(1.4 + up * 2.0, from.x * 1.5, from.x * 3.5 - up * 4.0) * w
