class_name TowerPlayer
extends RigidBody2D

# Bounciness
@export var bouncy := true:
	set(v):
		bouncy = v
		_apply_bounce()
@export var bounce_amount := 0.5

func _apply_bounce() -> void:
	if _physics_mat:
		_physics_mat.bounce = bounce_amount if bouncy else 0.0

# Slingshot settings (launch math lives in the Slingshot helper — one source of truth)
@export var sling_power := 6.5
@export var max_sling_drag := 60.0
@export var min_sling_drag := 5.0
@export_range(1, 10, 1) var max_slingshots := 1
@export var stomp_bounce_impulse := 280.0
const MAX_FALL_SPEED := 600.0  # prevents tunneling through platforms at high speed

# Seconds after a launch before surface contact refills the charge
const LAUNCH_COOLDOWN := 0.025
var _slingshots_left := 1
var _launch_cooldown := 0.0
@export var slingshot_throttle := 0.2
var _last_launch_sec: float = -999.0

# Gameplay clock: seconds of PHYSICS time since spawn. Every gameplay timer (throttle, fling
# buffer, landing juice) reads this instead of the wall clock, so pause and Engine.time_scale
# (hit-stop, slow-mo) can never shorten or stretch them — the same input always behaves the same.
var _clock := 0.0

# Rage mode: only standing on something (a contact pushing UP on us) refills the fling. With the
# default (false) touching ANYTHING refills it, walls included — the campaign's rule. In a rage
# tower that rule turns the shaft walls into an endless ladder that skips every platform.
@export var refill_needs_floor := false
var _on_floor := false

# Rage mode: predictable flings (see _launch). Both off = the campaign's feel, unchanged.
@export var plain_arcs := false      # no in-flight sideways slowdown on weak flings
@export var exact_launch := false    # a fling sets the velocity instead of adding to it
@export var smooth_visuals := false   # draw between physics steps (see visual_transform)
var _xf_prev := Transform2D.IDENTITY
var _xf_curr := Transform2D.IDENTITY

# A launch released with no charge is buffered and fires the moment we land
const FLING_BUFFER_TIME := 0.15
var _buffered_pull := Vector2.ZERO
var _buffered_height_frac := 0.0
var _buffered_at := -1.0

# Wall bounce (only off the world's left/right limits)
@export_range(0, 10, 1) var max_wall_bounces := 1
@export_range(0, 1, 1) var relic_wall_bounce_bonus: int = 0:
	set(value):
		relic_wall_bounce_bonus = clampi(value, 0, 1)
		_wall_bounces_left = max_wall_bounces + relic_wall_bounce_bonus
@export_range(0, 100, 1) var wall_bounce_energy := 80
var _wall_bounces_left := 0
const MIN_WALL_BOUNCE_SPEED := 30.0

# Rage SKY ANCHORS (rage_anchor.gd): a ring catches and holds us in mid-air and gives a charge.
# A ring we used is spent for us until we stand on a floor again. The campaign has no rings.
var _anchor: RageAnchor = null
var _anchor_hold := 0.0
var _spent_anchors: Array[RageAnchor] = []

# Rage THE DRY FLOOR: standing on GOLD (group "fuel") fills you to FUEL_CHARGES flings; a DRY step
# (group "dry") holds you but refills nothing; any other floor sets you to max_slingshots. With
# fling_needs_footing a fling needs a floor under you (or a ring), so charges are never mid-air
# jumps. Out of charges on a dry step, it crumbles after DRY_DROP_TIME (a trapdoor-style tell first)
# and you drop through it: a fall, never a stuck game. The campaign sets none of this.
const FUEL_CHARGES := 3
const DRY_DROP_TIME := 1.0
const DRY_WARN := 0.6
@export var fling_needs_footing := false
# STICKY LANDING (rage experiment, see notes): touching down on a floor stops the slide and the spin
# there, so a fling ends where it lands (measured without it: fast shallow landings slid up to 44 px).
@export var stick_landing := false
var _was_floor := false
var _floor_body: Object = null
# RESTING (rage): still (REST_FRAMES) and touching something other than the shaft walls = held up by
# it, even when no contact is a flat floor
# (measured: a knight wedged on its side between the shaft wall and a step corner had no floor
# contact, so it could never refill, fling or crumble — a softlock). The most upward contact holds us.
const REST_SPEED := 3.0
const REST_FRAMES := 8       # still for this many physics steps (the top of an arc against a wall is
							 # ONE slow step: counting it refilled the fling — a wall ladder; self-test)
var _resting := false
var _rest_frames := 0
var _support_body: Object = null
var _dry_time := 0.0
var _dry_warned: Node = null
var _drop_body: Node = null
var _drop_clock := 0.0

# Rendering bundle (P4 slice 2): the rubber band, the trajectory gauge,
# the trail and the squash spring live in PlayerVisuals (pure RefCounted,
# headless-testable). The knobs moved there (same defaults; the scene never
# overrode them). Each frame this node fills a FrameState and ticks it.
var _visuals: PlayerVisuals
var _visual_state: PlayerVisuals.FrameState

# Camera & juice
var base_zoom := Vector2.ONE
var view_zoom := 1.0                     # the player's own zoom (rage: the mouse wheel). Never changes a fling: see _raw_pull
var camera_span := Vector2(-INF, INF)    # how far left and right a top-level camera may look
var _camera_base_offset := Vector2.ZERO
@export var zoom_punch_decay := 5.0
@export var camera_shake_falloff := 25.0
var _pre_collision_speed: float = 0.0
var _pre_collision_velocity: Vector2 = Vector2.ZERO
var _prev_vel_y: float = 0.0

var is_dragging := false
var drag_start := Vector2.ZERO        # WORLD position under the drag's start point (visuals)
var _drag_start_screen := Vector2.ZERO # where the finger went down, in VIEWPORT (screen) space
var _pointer_screen := Vector2.ZERO    # where the finger is now, from the latest pointer event
var _physics_mat: PhysicsMaterial
var _dead := false
var _max_power_latched := false
var _flight_drag := 0.0

signal hard_land(fall_distance: float)
const HARD_FALL_PX := 80.0  # min drop (px) that counts as a hard fall -> quote
var _airborne := false      # fall tracking: currently not touching any surface
var _apex_y := 0.0          # highest point (min y) reached since leaving the ground

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var dust_particles: CPUParticles2D = $DustParticles
const HIT_TAP := preload("res://prototypes/tower/assets/sounds/tap.wav")
const HIT_TAP_DB := -20.0      # the level the game uses for audible one-shots (the relic pickup
							   # and the stomp are both -20). The wall_sound NODE holds this same
							   # tap.wav but sits at -40.3 dB — a whisper — which is why routing a
							   # hit through it sounded wrong however the pitch was set.

# Sounds cross-wired: hurt.wav reads as a landing thump, tap.wav as a wall knock
@onready var jump_sound: AudioStreamPlayer = $JumpSound
@onready var land_sound: AudioStreamPlayer = $HurtSound
@onready var wall_sound: AudioStreamPlayer = $LandSound
@onready var stomp_sound: AudioStreamPlayer = get_node_or_null("StompSound")
@onready var camera: Camera2D = get_node_or_null("Camera2D")
@onready var trajectory_line: Line2D = $TrajectoryLine
@onready var rubber_band: Line2D = $RubberBand
@onready var trail_line: Line2D = $Trail
@onready var player_light: PointLight2D = get_node_or_null("PlayerLight")
@onready var glow_sprite: Sprite2D = get_node_or_null("PlayerLight/GlowSprite")

# The collision the SCENE declares, captured before anything can zero it. The dev god-mode
# tool (debug_ghost) sets collision_layer/mask to 0 so it can fly through the tower, and its
# restore is SKIPPED when the player leaves the tree — so a zeroed pair can outlive a Continue
# and the player then falls through every platform, "as if it weren't there" (owner-reported).
# These two values are the guarantee every placement restores.
@onready var home_layer: int = collision_layer
@onready var home_mask: int = collision_mask

func _ready():
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	_physics_mat = PhysicsMaterial.new()
	_physics_mat.friction = 0.95
	physics_material_override = _physics_mat
	_apply_bounce()
	add_to_group(Groups.PLAYER)
	# Static camera-juice amounts must not leak across scene reloads
	# (die -> reload_current_scene starts a fresh player, clearing them).
	CameraFX.clear()
	if camera:
		base_zoom = camera.zoom
		_camera_base_offset = camera.offset
	if player_light:
		RageArcade.juice.apply_glow(player_light)
	if glow_sprite:
		RageArcade.juice.apply_glow_sprite(glow_sprite)
	_slingshots_left = max_slingshots
	_rearm_wall_bounces()
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	trajectory_line.set_as_top_level(true)
	rubber_band.set_as_top_level(true)
	trail_line.set_as_top_level(true)
	animated_sprite.set_as_top_level(true)
	dust_particles.set_as_top_level(true)
	dust_particles.local_coords = false
	dust_particles.global_position = _dust_origin()
	_visuals = PlayerVisuals.new()
	_visual_state = PlayerVisuals.FrameState.new()
	_visuals.setup(animated_sprite, trajectory_line, rubber_band, trail_line)
	snap_visuals()

func _input(event: InputEvent) -> void:
	# Track the pointer from the events themselves (viewport coordinates), not by polling the
	# OS cursor: an event is exactly where the finger was when it was sent, on every platform.
	if event is InputEventMouse:
		_pointer_screen = ArcadeLook.hand_pos(event)
	if _dead:
		return
	# Releases use _input so a fling still fires when released over a Control
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.is_pressed() and is_dragging:
			_release_drag()

func _unhandled_input(event: InputEvent) -> void:
	if _dead:
		return
	# Follow the first finger only; ignore extra touch points
	if (event is InputEventScreenTouch or event is InputEventScreenDrag) and event.index > 0:
		get_viewport().set_input_as_handled()
		return
	# Presses stay here so a press on a Control doesn't start a drag
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.is_pressed():
		is_dragging = true
		_pointer_screen = ArcadeLook.hand_pos(event)
		_drag_start_screen = _pointer_screen
		drag_start = _screen_to_world(_drag_start_screen)
		_buffered_at = -1.0

# Drag release: launch, poke, or buffer — shared by the _input release path
func _release_drag() -> void:
	is_dragging = false
	var pull := _get_clamped_pull()
	var height_frac := _drag_height_fraction()
	if _slingshots_left > 0 and pull.length() >= min_sling_drag and _has_footing():
		var now := _clock
		if now - _last_launch_sec < slingshot_throttle:
			_squash_impulse(-0.22)
			return
		_last_launch_sec = now
		if height_frac > 0.0:
			_launch(pull, height_frac)
		elif get_contact_count() > 0:
			_nudge(pull)
	else:
		# No charge (or no footing): buffer a real launch so it fires the moment we land
		if pull.length() >= min_sling_drag and height_frac > 0.0 and not _has_footing():
			_buffered_pull = pull
			_buffered_height_frac = height_frac
			_buffered_at = _clock
	_squash_impulse(-0.22)

func _try_fire_buffered_launch() -> void:
	if _buffered_at < 0.0:
		return
	var now := _clock
	if now - _buffered_at > FLING_BUFFER_TIME:
		_buffered_at = -1.0
		return
	if _slingshots_left <= 0:
		return
	if now - _last_launch_sec < slingshot_throttle:
		_buffered_at = -1.0
		return
	_buffered_at = -1.0
	_last_launch_sec = now
	_launch(_buffered_pull, _buffered_height_frac)


# THE launch, for a released drag and a buffered one alike. Speed follows the power curve.
# Campaign: the fling ADDS to whatever motion you had, and weak flings lose sideways speed in
# flight. Rage (exact_launch / plain_arcs): the fling REPLACES your motion — a moving platform's
# drift or a slide never bends it — and every fling is a plain ballistic arc, so the same drag
# always flies the same path.
func _launch(pull: Vector2, height_frac: float) -> void:
	_release_anchor()   # a fling from a ring lets go of it (and spends it)
	var v := _launch_velocity(pull, height_frac)
	if exact_launch:
		apply_central_impulse((v - linear_velocity) * mass)
	else:
		apply_central_impulse(v * mass)
	_flight_drag = 0.0 if plain_arcs else Slingshot.flight_drag(height_frac)
	_slingshots_left -= 1
	_launch_cooldown = LAUNCH_COOLDOWN
	_play_varied(jump_sound)
	_spawn_dust(8)


# --- Hard-fall detection (event-based) -------------------------------------
# Measures the drop from the airborne apex to the landing point: a genuine FALL
# event, NOT "how far below my peak I am". Sitting still below a previous peak
# never emits, and disaster jiggles (hail/embers nudging the player) only make
# tiny drops. Returns the fall distance in px on a hard landing, else -1.0.
func _track_fall(grounded: bool, y: float) -> float:
	if grounded:
		if _airborne:
			_airborne = false
			var fall_px := y - _apex_y
			if fall_px > HARD_FALL_PX:
				return fall_px
		return -1.0
	if not _airborne:
		_airborne = true
		_apex_y = y
	else:
		_apex_y = minf(_apex_y, y)
	return -1.0


func _physics_process(delta: float) -> void:
	_clock += delta
	_xf_prev = _xf_curr
	_xf_curr = global_transform
	if get_contact_count() > 0:
		_rearm_wall_bounces()
	_pre_collision_speed = linear_velocity.length()
	_pre_collision_velocity = linear_velocity
	# a ring catch is not a landing: hanging in one counts as grounded but never as a fall
	if _anchor != null:
		_airborne = false
	var fell_px := _track_fall(get_contact_count() > 0 or _anchor != null, global_position.y)
	if fell_px > 0.0:
		hard_land.emit(fell_px)
	_tick_anchor(delta)
	_tick_dry(delta)
	if get_contact_count() > 0 and _prev_vel_y > 300.0 and linear_velocity.y < 100.0:
		CameraFX.shake(clampf(_prev_vel_y / 60.0, 1.0, 8.0))
	_prev_vel_y = linear_velocity.y
	if _launch_cooldown > 0.0:
		_launch_cooldown -= delta
		return
	# Weak flings decay horizontally in flight
	if _flight_drag > 0.0 and get_contact_count() == 0:
		apply_central_force(Vector2(-linear_velocity.x, 0.0) * _flight_drag)
	# Touching any surface refills the charge after the cooldown (rage: only a floor does)
	if _can_refill():
		_slingshots_left = _refill_to()
		_flight_drag = 0.0
		_try_fire_buffered_launch()

func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	# Manual wall bounce off the world limits; other collisions untouched
	_on_floor = false
	_floor_body = null
	_support_body = null
	var best_up := 2.0   # the most upward push from a platform-like body (what holds us)
	var any_up := 2.0    # the most upward push from anything
	var nx_lo := 2.0
	var nx_hi := -2.0
	if _anchor != null:
		# held by a ring: pinned upright, no motion, no contacts that matter
		state.transform = Transform2D(0.0, _anchor.hold_origin())
		state.linear_velocity = Vector2.ZERO
		state.angular_velocity = 0.0
		_pending_kick = Vector2.INF
		return
	if _pending_kick != Vector2.INF:
		state.linear_velocity = _pending_kick
		_pending_kick = Vector2.INF
	var velocity: Vector2 = state.linear_velocity
	var bounced := false
	for i in state.get_contact_count():
		# A floor pushes us UP (normal points to -y). Walls, platform undersides and a
		# trapdoor tilted on its side do not.
		var collider: Object = state.get_contact_collider_object(i)
		var cn := state.get_contact_local_normal(i)
		if not _is_slope(collider):
			any_up = minf(any_up, cn.y)
			nx_lo = minf(nx_lo, cn.x)
			nx_hi = maxf(nx_hi, cn.x)
			if cn.y < best_up and _get_world_wall(collider) == null and not collider is TileMapLayer:
				best_up = cn.y
				_support_body = collider
		# A slope never holds you up (rage chutes): you slide off it, no fling mid-slide.
		if state.get_contact_local_normal(i).y < -0.5 and not _is_slope(collider):
			_on_floor = true
			_floor_body = collider
		var wall_n := _wall_normal(collider, state.get_contact_local_normal(i))
		if wall_n != Vector2.ZERO:
			var into_wall: float = _pre_collision_velocity.dot(wall_n)
			var rubber := _is_rubber(collider)
			if (_wall_bounces_left > 0 or rubber) and into_wall < -MIN_WALL_BOUNCE_SPEED:
				var keep := wall_bounce_energy / 100.0
				velocity = _pre_collision_velocity - (1.0 + keep) * into_wall * wall_n
				if not rubber:
					_wall_bounces_left -= 1   # rubber (rage) bounces EVERY time, never using it up
				bounced = true
				_play_varied(wall_sound, 0.8, 1.0)
				_spawn_dust(4)
			else:
				_rearm_wall_bounces()
		else:
			_rearm_wall_bounces()
	# resting: still for REST_FRAMES while something pushes us partly UP, or we are WEDGED between pushes
	# from both sides. Pressed against one wall, every push comes from one side: it never holds you.
	var held := any_up < -0.3 or (nx_lo < -0.5 and nx_hi > 0.5)   # pushed up, or wedged from both sides
	_rest_frames = _rest_frames + 1 if held and state.linear_velocity.length() < REST_SPEED else 0
	_resting = _rest_frames >= REST_FRAMES
	if bounced:
		state.linear_velocity = velocity
	# (never on a WET step — rage, The Leak: it is slippery by design, group "wet")
	if stick_landing and _on_floor and not _was_floor and not (_floor_body is Node and (_floor_body as Node).is_in_group(&"wet")):
		state.linear_velocity = Vector2(0.0, state.linear_velocity.y)
		state.angular_velocity = 0.0
	_was_floor = _on_floor
	# Cap vertical speed to prevent tunneling through platforms at extreme velocities
	state.linear_velocity.y = clampf(state.linear_velocity.y, -MAX_FALL_SPEED, MAX_FALL_SPEED)

func _rearm_wall_bounces() -> void:
	_wall_bounces_left = max_wall_bounces + relic_wall_bounce_bonus


# A ring reports that we flew into it (RageAnchor's body_entered, inside the physics flush: so only
# state changes here — the pin happens in _integrate_forces, a buffered fling next physics step).
func anchor_catch(a: RageAnchor) -> void:
	if _dead or _anchor != null or a in _spent_anchors or linear_velocity.length() > RageAnchor.MAX_CATCH_SPEED:
		return
	_anchor = a
	_anchor_hold = RageAnchor.HOLD_TIME
	_slingshots_left = max_slingshots
	_flight_drag = 0.0
	a.show_clock(1.0)
	_play_varied(wall_sound, 1.3, 1.5)
	_spawn_dust(4)


# The ring's clock runs only while no finger is down (aiming is never rushed off the ring); when it
# runs out the ring lets go. Standing on a floor makes every spent ring ready again.
func _tick_anchor(delta: float) -> void:
	if _anchor != null:
		_try_fire_buffered_launch()
		if _anchor == null:
			return
		if not is_dragging:
			_anchor_hold -= delta
		_anchor.show_clock(clampf(_anchor_hold / RageAnchor.HOLD_TIME, 0.0, 1.0))
		if _anchor_hold <= 0.0:
			_release_anchor()
	elif _supported() and not _spent_anchors.is_empty():
		for a in _spent_anchors:
			if is_instance_valid(a):
				a.set_spent(false)
		_spent_anchors.clear()


func _release_anchor() -> void:
	if _anchor == null:
		return
	_anchor.show_clock(-1.0)
	_anchor.set_spent(true)
	_spent_anchors.append(_anchor)
	_anchor = null


# Footing: a floor under us, or a ring holding us (rage). Without fling_needs_footing, always.
func _has_footing() -> bool:
	return not fling_needs_footing or _supported() or _anchor != null


# Held up: on a floor, or resting against something (see REST_SPEED).
func _supported() -> bool:
	return _on_floor or (refill_needs_floor and _resting)


# What holds us up: the floor, else the most upward contact.
func _support() -> Node:
	return (_floor_body if _on_floor else _support_body) as Node


# What standing here refills the fling to: gold fills, a dry step keeps what you have.
func _refill_to() -> int:
	var n := _support()
	if n != null:
		if n.is_in_group(&"fuel"):
			return FUEL_CHARGES
		if n.is_in_group(&"dry"):
			return _slingshots_left
	return max_slingshots


# Out of charges on a dry step: it shakes (DRY_WARN), then we drop through it.
func _tick_dry(delta: float) -> void:
	if _drop_body != null:
		_drop_clock -= delta
		if _drop_clock <= 0.0:
			if is_instance_valid(_drop_body):
				remove_collision_exception_with(_drop_body)
			_drop_body = null
		return
	var n := _support()
	if _supported() and n != null and n.is_in_group(&"dry") and _slingshots_left <= 0:
		_dry_time += delta
		if _dry_time >= DRY_DROP_TIME - DRY_WARN and n.has_method(&"dry_warn"):
			n.dry_warn(_dry_time)
			_dry_warned = n
		if _dry_time >= DRY_DROP_TIME:
			_end_dry_warn()
			add_collision_exception_with(n)
			_drop_body = n
			_drop_clock = 0.35
			_dry_time = 0.0
	else:
		_dry_time = 0.0
		_end_dry_warn()


func _end_dry_warn() -> void:
	if _dry_warned != null and is_instance_valid(_dry_warned) and _dry_warned.has_method(&"dry_warn_end"):
		_dry_warned.dry_warn_end()
	_dry_warned = null


func charges() -> int:
	return _slingshots_left


func set_charges(n: int) -> void:
	_slingshots_left = n


func is_anchored() -> bool:
	return _anchor != null


# The save stores which rings are spent (by their tower index), so quitting never re-arms a ring.
func spent_anchor_indices() -> Array:
	var out: Array = []
	for a in _spent_anchors:
		if is_instance_valid(a):
			out.append(a.spec_index)
	return out


func restore_spent_anchors(rings: Array) -> void:
	for a in rings:
		var r := a as RageAnchor
		if r != null:
			r.set_spent(true)
			_spent_anchors.append(r)


# SMOOTH VISUALS (rage): physics moves the body 60 times a second, so on a 120/144 Hz screen a
# sprite drawn at the raw position judders. With smooth_visuals the sprite (and a top-level
# camera) are drawn between the last two physics positions instead — one physics step behind,
# the standard trade. Off = the raw transform, the campaign's look, unchanged.
func visual_transform() -> Transform2D:
	if not smooth_visuals:
		return global_transform
	var f := Engine.get_physics_interpolation_fraction()
	return Transform2D(lerp_angle(_xf_prev.get_rotation(), _xf_curr.get_rotation(), f),
		_xf_prev.origin.lerp(_xf_curr.origin, f))


# After a teleport (spawn, restore): no smoothing from the old spot.
func snap_visuals() -> void:
	_xf_prev = global_transform
	_xf_curr = global_transform


# True while something is holding us UP (a floor contact, not a wall). Updated every physics step.
func is_standing() -> bool:
	return _on_floor


# --- PUBLIC API for outside systems (rage tower, bots, visuals) — 2026-12-05 ---
# Outside code uses these instead of reaching into the underscore (private) fields, and moves the
# body through kick() so the change lands inside _integrate_forces (Godot's RigidBody2D guidance).

# The body we stand on this physics step, or null in the air / against a wall.
func floor_body() -> Object:
	return _floor_body if _on_floor else null


# The clock time of the last fling (it changes exactly when a fling launches).
func last_launch_time() -> float:
	return _last_launch_sec


# Let go of a held ring (a lab jump, a teleport). Safe when not anchored.
func release_anchor() -> void:
	_release_anchor()


# Set our velocity to `velocity` on the next physics step (a lightning rod's kick or knock).
# Applied at the start of _integrate_forces; a ring's hold cancels it.
var _pending_kick := Vector2.INF
func kick(velocity: Vector2) -> void:
	_pending_kick = velocity


func _can_refill() -> bool:
	if refill_needs_floor:
		return _supported()
	return get_contact_count() > 0


# The normal of a wall the knight bounces off, or ZERO. Walls = the world's left/right limits and
# (rage) the vertical faces of solid blocks in the "bank_wall" group — one wall rule everywhere.
func _wall_normal(collider: Object, contact_normal: Vector2) -> Vector2:
	var boundary := _get_world_wall(collider)
	if boundary:
		return boundary.normal
	if collider is Node and (collider as Node).is_in_group(&"bank_wall") and absf(contact_normal.x) > 0.9:
		return Vector2(signf(contact_normal.x), 0.0)
	return Vector2.ZERO


func _is_slope(collider: Object) -> bool:
	return collider is Node and (collider as Node).is_in_group(&"slope")


# Rage RUBBER: a wall in the "rubber" group bounces exactly like any wall (same energy), but every
# time — it never uses up the flight's wall bounce, so bank shots can chain.
func _is_rubber(collider: Object) -> bool:
	return collider is Node and (collider as Node).is_in_group(&"rubber")


func _get_world_wall(collider: Object) -> WorldBoundaryShape2D:
	# The world limits are the only StaticBody2Ds with a horizontal WorldBoundaryShape2D
	if collider is StaticBody2D:
		var owners: Array = collider.get_shape_owners()
		if not owners.is_empty() and collider.shape_owner_get_shape_count(owners[0]) > 0:
			var shape: Shape2D = collider.shape_owner_get_shape(owners[0], 0)
			if shape is WorldBoundaryShape2D and absf(shape.normal.x) > 0.9:
				return shape
	return null

func _process(delta):
	dust_particles.global_position = _dust_origin()
	# Fill the per-frame visual state (one preallocated FrameState), then
	# tick the whole rendering bundle in one call.
	_visual_state.delta = delta
	_visual_state.dragging = is_dragging
	if is_dragging:
		# The drag is anchored to the SCREEN, so the band's world anchor follows the camera.
		drag_start = _screen_to_world(_drag_start_screen)
	_visual_state.drag_origin = drag_start
	_visual_state.pull = _get_clamped_pull()
	_visual_state.drag_ratio = clampf(_visual_state.pull.length() / max_sling_drag, 0.0, 1.0)
	_visual_state.power = _drag_power() if is_dragging else 0.0
	_visual_state.min_drag = min_sling_drag
	# (only while standing: in the air you aim ahead, and the fling fires as you land)
	_visual_state.no_fling = fling_needs_footing and _slingshots_left <= 0 and _supported()
	var body_xf := visual_transform()
	_visual_state.body_pos = body_xf.origin
	_visual_state.body_rotation = body_xf.get_rotation()
	_visual_state.shape_pos = body_xf * collision_shape.position
	if camera and camera.top_level:
		# a top-level camera follows the SMOOTHED knight
		camera.global_position = Vector2(clampf(body_xf.origin.x, camera_span.x, camera_span.y), body_xf.origin.y)
	_visual_state.speed = linear_velocity.length()
	if not is_dragging:
		_max_power_latched = false
	_visuals.update(_visual_state)
	if camera:
		# The one typed entry point owns consume + decay + apply now; this node
		# just passes its authored camera transform + decay knobs each frame.
		CameraFX.update_camera(camera, base_zoom * view_zoom, _camera_base_offset, zoom_punch_decay, camera_shake_falloff, delta)

# Landing juice is rate-limited (a bouncing body re-enters contact often)
const LAND_COOLDOWN := 0.15
var _last_land_sec := -10.0

func _on_body_entered(_body) -> void:
	if _dead:
		return
	var now := _clock
	if now - _last_land_sec < LAND_COOLDOWN:
		return
	_last_land_sec = now

	var impact_speed := _pre_collision_speed
	_play_varied(land_sound, 1.2, 1.6)
	_spawn_dust(5)
	var squish_amt = clamp(impact_speed / 800.0, 0.15, 0.4)
	_squash_impulse(squish_amt)
	if impact_speed > 200.0:
		CameraFX.zoom_punch(0.03)
	CameraFX.shake(clampf(impact_speed / 60.0, 1.0, 8.0))

# One shared death for every hazard: freeze, poof, duck music, slow-mo, reload
func die() -> void:
	if _dead:
		return
	_dead = true
	is_dragging = false
	set_deferred("freeze", true)
	_play_varied(land_sound, 0.8, 1.0)
	RageArcade.juice.spawn_burst(global_position, Color(0.9, 0.25, 0.2), 18, 150.0)
	RageArcade.juice.flash_screen(Color(0.8, 0.1, 0.1, 0.55), 0.4)
	RageArcade.absent.duck()
	CameraFX.shake(8.0)
	CameraFX.zoom_punch(0.06)
	animated_sprite.hide()
	Engine.time_scale = 0.25
	await get_tree().create_timer(0.9, true, false, true).timeout
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()

# A successful stomp bounces the player up and re-arms the slingshot
func bounce() -> void:
	apply_central_impulse.call_deferred(Vector2(0.0, -stomp_bounce_impulse * mass))
	_slingshots_left = max_slingshots
	_squash_impulse(-0.3)
	# The stomp's own feedback — all FIVE lines of it: a brief freeze, the stomp sound, a puff of
	# dust, a camera shake and a zoom punch. They were accidentally swallowed into a helper added
	# later, which made every shooter hit play the stomp sound (explosion.wav) — the "explosion" the
	# owner heard — while stomping lost its whole punch. They belong HERE.
	RageArcade.juice.hit_stop(0.06)
	_play_varied(stomp_sound, 0.85, 1.05)
	_spawn_dust(6)
	CameraFX.shake(3.0)
	CameraFX.zoom_punch(0.04)


# An outside force that is NOT a bounce (a shooter bolt now, any future hazard later) shoves us
# and takes the fling away. The tower's own rule is "touching anything resets your fling", so being
# hit re-arms the slingshot exactly like landing does — one entry point, so hazards never reach
# into our private state. Deferred for the same reason bounce() is: hazards fire from signal
# handlers, and changing a body's motion mid-flush is asking for trouble.
func knock_back(impulse: Vector2) -> void:
	apply_central_impulse.call_deferred(impulse * mass)
	_slingshots_left = max_slingshots
	_squash_impulse(0.25)
	# The hit sound: the TAP, at the level the rest of the game plays one-shots. Played as its own
	# self-freeing player rather than through wall_sound: that node holds the same file but at
	# -40.3 dB, so a hit came out as a whisper (and the pitch chase was a red herring).
	_play_hit_tap()


func _play_hit_tap() -> void:
	var snd := AudioStreamPlayer.new()
	snd.stream = HIT_TAP
	snd.bus = &"SFX"
	snd.volume_db = HIT_TAP_DB
	snd.pitch_scale = randf_range(0.95, 1.05)
	var scene := get_tree().current_scene
	if scene == null:
		return
	scene.add_child(snd)
	snd.finished.connect(snd.queue_free)
	snd.play()


# Plays one sound object with a slight random pitch (the house way: EVERY sound goes through here,
# because a bare .play() leaves pitch_scale at whatever the previous sound set).
func _play_varied(sound: AudioStreamPlayer, low := 0.92, high := 1.09):
	if sound:
		sound.pitch_scale = randf_range(low, high)
		sound.play()

func _spawn_dust(amount: int):
	if dust_particles:
		dust_particles.amount = max(1, amount)
		dust_particles.restart()

# World-space bottom of the player's 14x14 box however the body is tumbled
func _dust_origin() -> Vector2:
	var cos_t := cos(rotation)
	var sin_t := sin(rotation)
	var box_center := Vector2(12.0 * sin_t, -12.0 * cos_t)
	var box_bottom := Vector2(
		box_center.x,
		box_center.y + 7.0 * (absf(cos_t) + absf(sin_t))
	)
	return global_position + box_bottom

func _squash_impulse(amount: float):
	_visuals.squash_impulse(amount)

# The drag is measured on the SCREEN (finger now minus finger at press), converted to world
# units. Measuring it in the world let the pull drift whenever the camera moved mid-aim
# (a moving platform carrying you, a shove) even though the finger never moved.
# view_zoom is taken back out: the same hand movement is the same fling, however close you look.
func _raw_pull() -> Vector2:
	var screen_delta := _pointer_screen - _drag_start_screen
	return get_canvas_transform().affine_inverse().basis_xform(screen_delta) * view_zoom

func _screen_to_world(screen_pos: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen_pos

func _get_clamped_pull() -> Vector2:
	return _raw_pull().limit_length(max_sling_drag)

func _drag_power() -> float:
	var dist: float = _raw_pull().length()
	_max_power_latched = Slingshot.update_latch(dist, max_sling_drag, _max_power_latched)
	return Slingshot.power(dist, max_sling_drag, _max_power_latched)

func _drag_height_fraction() -> float:
	return Slingshot.height_fraction(_drag_power())

func _launch_velocity(pull: Vector2, height_frac: float) -> Vector2:
	return Slingshot.launch_velocity(pull, height_frac, max_sling_drag, sling_power, mass)

# Grounded sub-floor drag pokes sideways (near-vertical drags have no poke)
func _nudge(pull: Vector2) -> void:
	var dir := -pull.normalized()
	if absf(dir.x) < 0.2:
		return
	var poke: float = Slingshot.poke_speed(pull.length(), max_sling_drag)
	apply_central_impulse(Vector2(signf(dir.x), 0.0) * (poke * mass))
	_play_varied(wall_sound, 0.9, 1.1)
	_spawn_dust(3)
