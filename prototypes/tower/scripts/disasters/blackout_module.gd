class_name BlackoutModule
extends DisasterModule

# BLACKOUT — a thunder crack + double sky flash (the TELEGRAPH — darkness
# never arrives unannounced), then the whole tower goes near-black for a few
# seconds. The curve (fade-in / hold / recover) lives in the shared
# DisasterFX.blackout_amount(); the manager APPLIES the darkness (sky/cloud/
# post shaders, world lighting, the knight's beacon — BLACKOUT_WORLD_DARK
# stays manager-side as the CanvasModulate target). This module OWNS the beat
# scheduling + the telegraph one-shot and PUBLISHES the current darkness into
# ctx.blackout_amt (the manager caches it for its shaders). Extracted 1:1
# from disaster_manager.gd — behaviour-identical, including the save/restore
# contract: the SAME flat keys the monolith wrote, and unlike lightning a
# blackout DOES resume mid-beat (a pending/mid darkness survives a restore).

const BLACKOUT_CRACK_DB := 6.0   # the telegraph crack one-shot
const BLACKOUT_SOUND := preload("res://prototypes/tower/assets/sounds/blackout-sound.mp3")

var _interval_min: float = Disaster.min_interval(Disaster.ID.BLACKOUT)
var _campaign_tower: int = 0
var _interval_max: float = Disaster.max_interval(Disaster.ID.BLACKOUT)
var _blackout_timer := 7.0

func set_interval_bounds(minimum: float, maximum: float) -> void:
	_interval_min = maxf(0.1, minimum)
	_interval_max = maxf(_interval_min, maximum)

func set_campaign_tower(tower: int) -> void:
	_campaign_tower = tower
	_interval_min = _interval_min
	_interval_max = _interval_max

func _next_interval() -> float:
	if _campaign_tower > 0:
		return Disaster.interval_for_campaign(Disaster.ID.BLACKOUT, _campaign_tower)
	return randf_range(_interval_min, _interval_max)
var _blackout_at := -1.0     # when the darkness starts; -1 = nothing pending
var _blackout_end := -1.0    # when the darkness starts lifting
var _blackout_amt := 0.0     # current darkness, 0..1 (blended, published via ctx)
var _blackout_sound: AudioStreamPlayer = null
# The telegraph crack lives on the host tree (AudioStreamPlayers must be
# Nodes); created lazily on the first update (headless tests run with no host
# and simply get no sound — the beat scheduling still works).
func _ensure_sound() -> void:
	if _blackout_sound != null or ctx == null or ctx.host == null or not ctx.audio_enabled:
		return
	_blackout_sound = AudioStreamPlayer.new()
	_blackout_sound.stream = BLACKOUT_SOUND
	_blackout_sound.bus = &"SFX"
	_blackout_sound.volume_db = ctx.storm_db + BLACKOUT_CRACK_DB
	ctx.host.add_child(_blackout_sound)


func update(dt: float) -> void:
	_ensure_sound()
	# Blackout scheduling: only while the disaster is live. The thunder crack +
	# double sky flash are the telegraph; the darkness itself eases in AFTER
	# the flash, holds, then lifts. The disaster swapping out mid-darkness
	# lifts the darkness smoothly too — the amount is scaled by the fading
	# intensity below.
	if not is_live():
		if _blackout_end >= 0.0:
			if _blackout_at > ctx.time:
				# The flash lied — the disaster left before the darkness came.
				_blackout_at = -1.0
				_blackout_end = -1.0
			else:
				# Mid-darkness: start lifting now (the ease-out handles it).
				_blackout_end = minf(_blackout_end, ctx.time + DisasterFX.BLACKOUT_RECOVER)
		_blackout_timer = _next_interval()
	else:
		_blackout_timer -= dt
		if _blackout_timer <= 0.0 and _blackout_end < 0.0:
			_blackout_timer = _next_interval()
			_blackout_at = ctx.time + DisasterFX.BLACKOUT_FLASH_TIME
			_blackout_end = _blackout_at + DisasterFX.BLACKOUT_HOLD
			# The telegraph: a thunder crack, a double sky flash and a screen
			# flash — the darkness never arrives unannounced.
			ctx.request_flash()
			ctx.flash_screen(Color(1.0, 1.0, 1.0, 0.4), 0.35)
			if _blackout_sound != null:
				_blackout_sound.play()
	# Publish the blended darkness for the manager's shaders/beacon.
	_blackout_amt = DisasterFX.blackout_amount(ctx.time, _blackout_at, _blackout_end) * intensity
	ctx.blackout_amt = _blackout_amt
	if _blackout_amt <= 0.0 and _blackout_end >= 0.0 \
			and ctx.time > _blackout_end + DisasterFX.BLACKOUT_RECOVER:
		_blackout_at = -1.0
		_blackout_end = -1.0


func draw() -> void:
	pass   # no world-canvas drawing — the manager applies the darkness itself


# The SAME flat keys the monolith wrote — the v3 run.cfg disaster block format
# is unchanged (additive discipline from the audit).
func save_state() -> Dictionary:
	return {
		"blackout_timer": _blackout_timer,
		"blackout_at": _blackout_at,
		"blackout_end": _blackout_end,
		"blackout_amt": _blackout_amt,
	}


# Pull the keys back out (old saves without them restore a fresh, sane state).
# Unlike lightning, a blackout DOES resume mid-beat: a pending telegraph or a
# mid-darkness hold survives a Continue exactly as the monolith behaved.
func restore_state(s: Dictionary) -> void:
	_blackout_timer = float(s.get("blackout_timer", 7.0))
	_blackout_at = float(s.get("blackout_at", -1.0))
	_blackout_end = float(s.get("blackout_end", -1.0))
	_blackout_amt = float(s.get("blackout_amt", 0.0))
	if ctx != null:
		ctx.blackout_amt = _blackout_amt


# Cancel any in-flight beat and re-arm (the menu storm's roll-out will use
# this; the game never resets a running couple).
func reset() -> void:
	_blackout_at = -1.0
	_blackout_end = -1.0
	_blackout_timer = _next_interval()
	_blackout_amt = 0.0
	if ctx != null:
		ctx.blackout_amt = 0.0
