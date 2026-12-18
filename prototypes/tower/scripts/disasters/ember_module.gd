class_name EmberModule
extends DisasterModule

# EMBERS — sparks rising from below, the inverted hail. A spark reaching the
# knight LIFTS him (up + sideways jitter): hostile under a ceiling, an
# accidental elevator mid-climb. The pool mechanics (movement, recycling,
# drawing) live in the shared DisasterFX; this module adds the player hits +
# the hit tick. Extracted 1:1 from disaster_manager.gd — behaviour-identical,
# including "no saved state" (the pool re-seeds around the live view on
# resume, as before).

const EMBER_COUNT: int = 5
const CAMPAIGN_BASE_COUNT: int = 4
const CAMPAIGN_MAX_COUNT: int = 9
var _campaign_count: int = CAMPAIGN_BASE_COUNT
var _campaign_ramp_enabled: bool = false
var _pool_count: int = CAMPAIGN_MAX_COUNT

func set_campaign_count_progress(progress: float) -> void:
	_campaign_ramp_enabled = true
	_campaign_count = roundi(lerpf(float(CAMPAIGN_BASE_COUNT), float(CAMPAIGN_MAX_COUNT), clampf(progress, 0.0, 1.0)))
	_pool_count = _campaign_count
	if _embers.size() < _pool_count:
		var old_size: int = _embers.size()
		_embers.resize(_pool_count)
		_ember_speeds.resize(_pool_count)
		for index in range(old_size, _campaign_count):
			_embers[index] = Vector2(0.0, -1.0e6)
			_ember_speeds[index] = 320.0

# The lift force is a RELIC-TUNABLE knob now (ctx.ember_bump — the T1-5
# promotion; the manager export is the one source).
const EMBER_TICK_SOUND := preload("res://prototypes/tower/assets/sounds/tap.wav")   # the same tick as hail, pitched up on hit
const EMBER_TICK_DB := -34.0   # an ember hit's tick


var _embers: Array[Vector2] = []
var _ember_speeds: Array[float] = []
var _ember_sound: AudioStreamPlayer = null


func _init() -> void:
	_embers = DisasterFX.make_ember(CAMPAIGN_MAX_COUNT)
	_ember_speeds = DisasterFX.make_ember_speeds(CAMPAIGN_MAX_COUNT)


# The hit tick lives on the host tree (AudioStreamPlayers must be Nodes);
# created lazily on the first update, long before the first possible hit
# (sparks spawn 210-650px below the view and the fade-in takes 1.5 s).
func _ensure_sound() -> void:
	if _ember_sound != null or ctx == null or ctx.host == null or not ctx.audio_enabled:
		return
	_ember_sound = AudioStreamPlayer.new()
	_ember_sound.stream = EMBER_TICK_SOUND
	_ember_sound.bus = &"SFX"
	_ember_sound.volume_db = ctx.storm_db + EMBER_TICK_DB
	ctx.host.add_child(_ember_sound)


func update(dt: float) -> void:
	_ensure_sound()
	var count: int = active_count()
	DisasterFX.update_embers(_embers, _ember_speeds, count, ctx.wind, dt, ctx.view_center)
	if ctx.player == null:
		return   # menu showcase / headless tests: pure pool simulation
	var box_center: Vector2 = ctx.player_box_center()
	for i in count:
		if _embers[i].distance_to(box_center) < 9.0:
			# An ember lifts the knight while shoving away from its point of impact.
			var side: float = 1.0 if _embers[i].x <= ctx.player.global_position.x else -1.0
			ctx.player.apply_central_impulse(
				Vector2(side * maxf(ctx.ember_side_shove, 0.0), -ctx.ember_bump * randf_range(0.8, 1.2)) * ctx.player.mass
			)
			_ember_sound.pitch_scale = randf_range(2.0, 2.4)
			_ember_sound.play()
			ctx.burst(_embers[i], Color(1.0, 0.6, 0.25), 8, 90.0)
			ctx.shake_camera(1.0)
			DisasterFX.respawn_ember(_embers, _ember_speeds, i, ctx.view_center)


func draw() -> void:
	DisasterFX.draw_embers(ctx.host, _embers, active_count(), ctx.time)


# How many sparks are airborne: the pool fills in as the disaster fades in,
# and empties as it fades out (the pools share the fade-in-by-count trick).
func active_count() -> int:
	var count: int = _campaign_count if _campaign_ramp_enabled else EMBER_COUNT
	return mini(_embers.size(), int(ceil(count * intensity)))
