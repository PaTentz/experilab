class_name PlatformBehaviour
extends AnimatableBody2D

# Universal platform behaviour — ANY platform (any width/colour) can be:
#   STATIC  -> an ordinary one-way platform (the default; nothing else runs).
#   MOVING  -> patrols back & forth along ONE axis (chosen at spawn), always
#              staying inside the safe range the generator hands it.
#   TILTING -> looks like a normal platform; if the player stays on it for
#              tilt_delay seconds it tilts about its very-LEFT or very-RIGHT
#              edge (random each trigger — never the middle), dumping the
#              player, then recovers after tilt_recover seconds.
#
# The chunk generator picks the kind and the safe ranges BEFORE the platform
# enters the tree (so _ready sets up the right machinery). Hand-placed
# platforms keep the default STATIC and are completely unaffected.

enum Kind { STATIC, MOVING, TILTING }

@export var kind: Kind = Kind.STATIC

# --- MOVING ---
@export var move_horizontal := true   # false = vertical
@export var move_speed := 24.0        # px per second
@export var move_min := 0.0           # hard lower bound along the move axis (px)
@export var move_max := 0.0           # hard upper bound along the move axis (px)
# Slow down into each end and back out (a cosine), instead of reversing instantly — a rider is
# never yanked, and the turn is visible coming. Off = the original constant-speed patrol.
@export var ease_ends := false

# --- TILTING ---
@export var tilt_delay := 1.5         # seconds the player must stay before tilting
@export var tilt_angle := 90.0        # degrees to tilt — fully vertical (trapdoor)
@export var tilt_time := 0.7          # seconds to reach full tilt
@export var tilt_recover := 3.0       # seconds held tilted before returning flat
# Which edge drops: +1 = pivot LEFT (right edge drops), -1 = pivot RIGHT, 0 = random each time.
# The rage tower sets it, because a trapdoor that drops differently each try cannot be learned.
@export_range(-1, 1, 1) var tilt_side := 0
# Seconds of WARNING before the tilt: the sprite shakes (the collision does not move) and
# `warn_sound` plays once. 0 = no warning (the original trapdoor).
@export var warn_time := 0.0
@export var warn_sound: AudioStream
const WARN_SHAKE_PX := 1.0
var _warned := false
var _sprite: Node2D = null
var _sprite_home := Vector2.ZERO

const TILE := 16.0
const PLAYER_LAYER := 2               # the player's collision_layer

var _origin := Vector2.ZERO           # spawn position (parent space)
var _phase := 0.0                     # MOVING triangle-wave phase
var _tilted := false                  # TILTING currently tilted?
var _player_on := false               # TILTING player currently in the zone
var _on_time := 0.0                   # TILTING continuous contact time
var _pivot := Vector2.ZERO            # TILTING pivot point (parent space)
var _pivot_vec := Vector2.ZERO        # origin - pivot, pre-rotated
# Tilt state (physics-driven — no tween)
var _tilt_progress := 0.0
var _tilt_target := 0.0
var _tilt_timer := 0.0
var _tilt_phase := 0  # 0 = idle, 1 = tilting up, 2 = recovering


func _ready() -> void:
	_origin = position
	match kind:
		Kind.MOVING, Kind.TILTING:
			set_physics_process(true)
		_:
			set_physics_process(false)
	if kind == Kind.TILTING:
		# Tilt animation runs entirely in _physics_process so the physics
		# server sees every rotation update. sync_to_physics=true keeps the
		# collision shapes in sync with the visual transform. Because we set
		# the transform INSIDE _physics_process, it is never reverted by the
		# physics server (unlike the old tween-in-idle-time approach).
		sync_to_physics = true
		_setup_tilt_zone()


func _physics_process(delta: float) -> void:
	match kind:
		Kind.MOVING:
			_update_mover(delta)
		Kind.TILTING:
			_update_tilter(delta)
			_update_tilt_physics(delta)


# --- MOVING -----------------------------------------------------------------
func _update_mover(delta: float) -> void:
	var span: float = move_max - move_min
	if span <= 0.0:
		return
	_phase += delta * move_speed / span
	var q := fmod(_phase, 2.0)
	var t := 1.0 - absf(q - 1.0)          # triangle wave in [0, 1]
	if ease_ends:
		t = 0.5 - 0.5 * cos(PI * t)       # same period, but it slows into each turn
	var v := move_min + span * t
	if move_horizontal:
		position.x = v
	else:
		position.y = v


# --- STATE, as one float, so a rebuilt chunk can be put back exactly where it was ---------
# A rebuilt chunk starts every platform at SPAWN, which means a mover you were standing on at
# the far end of its travel comes back somewhere else — and a tilter that was tilted comes back
# flat. That is the platform half of "resume where I left off". One float covers both kinds:
#   MOVING  -> the triangle-wave PHASE (the position is derived from it, see _update_mover)
#   TILTING -> the current tilt ANGLE (what _apply_tilt sets, pivot included)
# A STATIC platform has no state and reports 0, which keeps the per-chunk list index-aligned.
func state() -> float:
	match kind:
		Kind.MOVING:
			return _phase
		Kind.TILTING:
			return rotation
	return 0.0


func restore_state(v: float) -> void:
	match kind:
		Kind.MOVING:
			_phase = v
			_update_mover(0.0)   # delta 0: the phase stands still, the position is applied
		Kind.TILTING:
			_tilted = absf(v) > 0.01
			_tilt_phase = 0      # idle again: it will re-trigger when the player steps on it
			_tilt_timer = 0.0
			_on_time = 0.0
			if _pivot != Vector2.ZERO:
				# _pivot comes from _ready, so this is a no-op for a chunk that was never in
				# the tree (a headless test); in the game the angle and its offset are applied
				# together, exactly as _update_tilt_physics would have.
				_apply_tilt(v)
			else:
				rotation = v


# --- TILTING ----------------------------------------------------------------
func _update_tilter(delta: float) -> void:
	if _tilted or not _player_on:
		return
	_on_time += delta
	if warn_time > 0.0 and _on_time >= tilt_delay - warn_time:
		_warn()
	if _on_time >= tilt_delay:
		_end_warning()
		_trigger_tilt()


# The trapdoor's tell: a fine shake of the SPRITE (never the collision, so standing on it stays
# exactly as solid) and one creak, so the drop is never a surprise.
func _warn(t: float = -1.0) -> void:
	if t < 0.0:
		t = _on_time
	if _sprite == null:
		_sprite = get_node_or_null("Sprite2D") as Node2D
		if _sprite == null:
			return
		_sprite_home = _sprite.position
	if not _warned:
		_warned = true
		if warn_sound != null:
			var snd := AudioStreamPlayer.new()
			snd.stream = warn_sound
			snd.bus = &"SFX"
			snd.volume_db = -14.0
			add_child(snd)
			snd.finished.connect(snd.queue_free)
			snd.play()
	var flip := 1.0 if int(t * 30.0) % 2 == 0 else -1.0
	_sprite.position = _sprite_home + Vector2(flip * WARN_SHAKE_PX, 0.0)


func _end_warning() -> void:
	_warned = false
	if _sprite != null:
		_sprite.position = _sprite_home


# Rage THE DRY FLOOR: a dry step under a knight with no charges left crumbles. The knight drives the
# same tell as a trapdoor (t = seconds it has stood there) and drops through when time is up.
func dry_warn(t: float) -> void:
	_warn(t)


func dry_warn_end() -> void:
	_end_warning()


func _setup_tilt_zone() -> void:
	var zone := Area2D.new()
	zone.name = "TiltZone"
	zone.collision_layer = 0
	zone.collision_mask = PLAYER_LAYER
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(_width_tiles() * TILE - 4.0, 22.0)
	cs.shape = rect
	cs.position = Vector2(0.0, -3.0)      # overlap the platform's top surface
	zone.add_child(cs)
	add_child(zone)
	zone.body_entered.connect(_on_body_entered)
	zone.body_exited.connect(_on_body_exited)


func _width_tiles() -> float:
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null or not (cs.shape is RectangleShape2D):
		return 1.0
	return (cs.shape as RectangleShape2D).size.x / TILE


func _on_body_entered(body: Node) -> void:
	if body is RigidBody2D and body.is_in_group(Groups.PLAYER):
		_player_on = true


func _on_body_exited(body: Node) -> void:
	if body is RigidBody2D and body.is_in_group(Groups.PLAYER):
		_player_on = false
		_on_time = 0.0
		_end_warning()


func _trigger_tilt() -> void:
	if _tilted:
		return
	_tilted = true
	_on_time = 0.0
	# +1 = pivot on the very-LEFT edge (right edge drops), -1 = pivot RIGHT.
	var side: float = float(tilt_side)
	if tilt_side == 0:
		side = 1.0 if randi() % 2 == 0 else -1.0
	_tilt_target = side * deg_to_rad(tilt_angle)
	_tilt_progress = 0.0  # 0 = flat, 1 = fully tilted
	_tilt_phase = 1  # tilting up
	_tilt_timer = tilt_time  # seconds to reach full tilt


# Rotates the platform about the chosen edge: the pivot point stays put while
# the rest of the body swings down on the arc (position + rotation together).
func _apply_tilt(a: float) -> void:
	position = _pivot + _pivot_vec.rotated(a)
	rotation = a


# Physics-driven tilt: advances progress toward the target and re-applies the
# edge-pivot rotation every physics tick so the physics server sees each update.
func _update_tilt_physics(delta: float) -> void:
	if _tilt_phase == 0:
		return
	_tilt_timer -= delta
	var step: float = delta / tilt_time
	if _tilt_phase == 1:
		# Tilting up
		_tilt_progress = clampf(_tilt_progress + step, 0.0, 1.0)
		_apply_tilt(lerp(0.0, _tilt_target, _tilt_progress))
		if _tilt_timer <= 0.0:
			# Fully tilted — hold for tilt_recover then recover
			_tilt_phase = 2
			_tilt_timer = tilt_recover
			_tilt_progress = 1.0
			_tilt_target = 0.0
	elif _tilt_phase == 2:
		# Recovering back to flat
		_tilt_progress = clampf(_tilt_progress - step, 0.0, 1.0)
		_apply_tilt(lerp(0.0, _tilt_target, _tilt_progress))
		if _tilt_timer <= 0.0:
			# Recovery done
			_tilt_phase = 0
			_tilted = false
			_on_time = 0.0
			rotation = 0.0
			position = _origin
