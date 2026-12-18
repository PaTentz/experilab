class_name HailModule
extends DisasterModule

# HAIL — falling stones that shove the player on hit; standing still is unsafe.
# The pool mechanics (movement, recycling, drawing) live in the shared
# DisasterFX; this module adds the player hits + the hit tick. Extracted 1:1
# from disaster_manager.gd — behaviour-identical, including "no saved state"
# (the pool re-seeds around the live view on resume, as before).

const HAIL_COUNT: int = 5
const CAMPAIGN_BASE_COUNT: int = 4
const CAMPAIGN_MAX_COUNT: int = 9
var _campaign_count: int = CAMPAIGN_BASE_COUNT
var _campaign_ramp_enabled: bool = false
var _pool_count: int = CAMPAIGN_MAX_COUNT

func set_campaign_count_progress(progress: float) -> void:
	_campaign_ramp_enabled = true
	_campaign_count = roundi(lerpf(float(CAMPAIGN_BASE_COUNT), float(CAMPAIGN_MAX_COUNT), clampf(progress, 0.0, 1.0)))
	_pool_count = _campaign_count
	if _hail.size() < _pool_count:
		var old_size: int = _hail.size()
		_hail.resize(_pool_count)
		_hail_speeds.resize(_pool_count)
		for index in range(old_size, _campaign_count):
			_hail[index] = Vector2(0.0, 1.0e6)
			_hail_speeds[index] = 480.0

# The hit forces are RELIC-TUNABLE knobs now (ctx.hail_shove / ctx.hail_slide
# — the T1-5 promotion; the manager exports are the one source).
const HAIL_SOUND := preload("res://prototypes/tower/assets/sounds/tap.wav")   # a soft high tick
const HAIL_TICK_DB := -36.0   # a hailstone hit's tick

var _hail: Array[Vector2] = []
var _hail_speeds: Array[float] = []
var _hail_sound: AudioStreamPlayer = null


func _init() -> void:
	_hail = DisasterFX.make_hail(CAMPAIGN_MAX_COUNT)
	_hail_speeds = DisasterFX.make_hail_speeds(CAMPAIGN_MAX_COUNT)


# The hit tick lives on the host tree (AudioStreamPlayers must be Nodes);
# created lazily on the first update, long before the first possible hit
# (stones spawn ~210-650px above the view and the fade-in takes 1.5 s).
func _ensure_sound() -> void:
	if _hail_sound != null or ctx == null or ctx.host == null or not ctx.audio_enabled:
		return
	_hail_sound = AudioStreamPlayer.new()
	_hail_sound.stream = HAIL_SOUND
	_hail_sound.bus = &"SFX"
	_hail_sound.volume_db = ctx.storm_db + HAIL_TICK_DB
	ctx.host.add_child(_hail_sound)


func update(dt: float) -> void:
	_ensure_sound()
	var count: int = active_count()
	DisasterFX.update_hail(_hail, _hail_speeds, count, ctx.wind, dt, ctx.view_center)
	if ctx.player == null:
		return   # menu showcase / headless tests: pure pool simulation
	var box_center: Vector2 = ctx.player_box_center()
	for i in count:
		if _hail[i].distance_to(box_center) < 10.0:
			# Push away from the stone. Grounded, the shove is a visible
			# sideways skid (the wet floor keeps it sliding — mind the ledges);
			# airborne it is a bump downward.
			var side: float = 1.0 if _hail[i].x <= ctx.player.global_position.x else -1.0
			if ctx.player.get_contact_count() > 0:
				ctx.player.apply_central_impulse(
					Vector2(side * ctx.hail_slide * randf_range(0.7, 1.3), 0.0) * ctx.player.mass
				)
			else:
				ctx.player.apply_central_impulse(
					Vector2(side * randf_range(20.0, 60.0), ctx.hail_shove) * ctx.player.mass
				)
			_hail_sound.pitch_scale = randf_range(1.5, 1.9)
			_hail_sound.play()
			ctx.burst(_hail[i], Color(0.8, 0.88, 1.0), 8, 90.0)
			ctx.shake_camera(1.0)
			DisasterFX.respawn_hail(_hail, _hail_speeds, i, ctx.view_center)


func draw() -> void:
	DisasterFX.draw_hail(ctx.host, _hail, active_count())


# How many stones are airborne: the pool fills in as the hail disaster fades
# in, and empties as it fades out (the fade-in-by-count trick).
func active_count() -> int:
	var count: int = _campaign_count if _campaign_ramp_enabled else HAIL_COUNT
	return mini(_hail.size(), int(ceil(count * intensity)) )
