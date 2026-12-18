class_name LightningModule
extends DisasterModule

# LIGHTNING — telegraphed, dodgeable columns: a pulsing marker warns for
# STRIKE_WARN_TIME, then the bolt hits — inside the column you are flung,
# near it you just feel the rumble. Positions are player/view-relative only
# (no platform coupling). The telegraph/bolt drawing + the flash/bolt curves
# live in the shared DisasterFX; the bolt itself renders on the scene's
# BoltLayer (ctx.show_bolt -> the manager's scene-authored BoltView node,
# see bolt_view.gd). Extracted 1:1 from disaster_manager.gd — behaviour-
# identical in-game, including the save/restore contract: it contributes the
# SAME flat keys the monolith wrote and a restore NEVER resumes mid-strike.
# With ctx.player == null (the menu showcase) strikes run VISUAL-ONLY: no
# player to aim at (the column lands anywhere in the shaft) and no hit math.

const STRIKE_WIDTH := 26.0        # full width of the hit column
# The fling forces are RELIC-TUNABLE knobs now (ctx.strike_knock_x /
# ctx.strike_knock_y — the T1-5 promotion; the manager exports are the source).
const THUNDERBOLT_DB := -6.5      # the strike one-shot (hit or near miss)
const LIGHTNING_FLASH_DB := -9.5  # the cosmetic distant flash one-shot
const THUNDERBOLT_SOUND := preload("res://prototypes/tower/assets/sounds/thunderbolt-sound.mp3")
const LIGHTNING_FLASH_SOUND := preload("res://prototypes/tower/assets/sounds/lighning-sound.mp3")

var _interval_min: float = Disaster.min_interval(Disaster.ID.LIGHTNING)
var _campaign_tower: int = 0
var _interval_max: float = Disaster.max_interval(Disaster.ID.LIGHTNING)
var _strike_timer := 6.0
var _strike_x := 0.0

func set_interval_bounds(minimum: float, maximum: float) -> void:
	_interval_min = maxf(0.1, minimum)
	_interval_max = maxf(_interval_min, maximum)

func set_campaign_tower(tower: int) -> void:
	_campaign_tower = tower
	_interval_min = _interval_min
	_interval_max = _interval_max

func _next_interval() -> float:
	if _campaign_tower > 0:
		return Disaster.interval_for_campaign(Disaster.ID.LIGHTNING, _campaign_tower)
	return randf_range(_interval_min, _interval_max)

var _strike_at := -1.0            # impact time; -1 = no strike pending
var _lightning_timer := 3.0      # the cosmetic sky-flash timer
var _thunderbolt_sound: AudioStreamPlayer = null
var _flash_sound: AudioStreamPlayer = null


# The one-shots live on the host tree (AudioStreamPlayers must be Nodes);
# created lazily on the first update, long before the first possible strike
# (the earliest strike needs the disaster live + a full beat interval, both
# far longer than one tick).
func _ensure_sounds() -> void:
	if ctx == null or ctx.host == null or not ctx.audio_enabled:
		return
	if _thunderbolt_sound == null:
		_thunderbolt_sound = AudioStreamPlayer.new()
		_thunderbolt_sound.stream = THUNDERBOLT_SOUND
		_thunderbolt_sound.bus = &"SFX"
		_thunderbolt_sound.volume_db = ctx.storm_db + THUNDERBOLT_DB
		ctx.host.add_child(_thunderbolt_sound)
	if _flash_sound == null:
		_flash_sound = AudioStreamPlayer.new()
		_flash_sound.stream = LIGHTNING_FLASH_SOUND
		_flash_sound.bus = &"SFX"
		_flash_sound.volume_db = ctx.storm_db + LIGHTNING_FLASH_DB
		ctx.host.add_child(_flash_sound)


func update(dt: float) -> void:
	_ensure_sounds()
	# --- telegraphed strikes: only while lightning is live; turning OFF
	# cancels any pending strike and re-arms the timer.
	if not (ctx.storm_lightning and is_live()):
		if _strike_at >= 0.0:
			_strike_at = -1.0
			_strike_timer = _next_interval()
		return
	_strike_timer -= dt
	if _strike_timer <= 0.0 and _strike_at < 0.0:
		_strike_timer = _next_interval()
		if ctx.player == null:
			# Menu showcase: no player to aim at — anywhere in the shaft.
			_strike_x = randf_range(24.0, 184.0)
		else:
			_strike_x = clampf(ctx.player_box_center().x + randf_range(-90.0, 90.0), 12.0, 196.0)
		_strike_at = ctx.time + DisasterFX.STRIKE_WARN_TIME
	if _strike_at >= 0.0 and ctx.time >= _strike_at:
		_do_strike()
	# --- cosmetic sky flashes while live: a quiet distant crack, no bolt ---
	_lightning_timer -= dt
	if _lightning_timer <= 0.0:
		_lightning_timer = randf_range(2.5, 6.0)
		ctx.request_flash()
		if _flash_sound != null:
			_flash_sound.pitch_scale = randf_range(0.9, 1.1)
			_flash_sound.play()


# The bolt lands: sky flash on the host's shared clock, the jagged bolt via
# ctx.show_bolt, the crack — then the hit/near-miss effects on the player.
# No player (the menu showcase): a purely visual strike — the spark, no hits.
func _do_strike() -> void:
	_strike_at = -1.0
	ctx.request_flash()   # the sky flashes together with the bolt
	ctx.show_bolt(_strike_x, ctx.view_center)
	# The strike's own sound (hit or near miss — the bolt landing is the event).
	if _thunderbolt_sound != null:
		_thunderbolt_sound.pitch_scale = randf_range(0.95, 1.05)
		_thunderbolt_sound.play()
	if ctx.player == null:
		# Menu showcase: feel the strike, hit nothing.
		ctx.burst(
			Vector2(_strike_x, ctx.view_center.y + randf_range(-100.0, 100.0)),
			Color(0.85, 0.9, 1.0), 10, 150.0
		)
		return
	var center := ctx.player_box_center()
	if absf(center.x - _strike_x) <= STRIKE_WIDTH * 0.5:
		# HIT: flung hard, up and to a random side (never lethal — chaotic, not cruel).
		var side: float = 1.0 if randf() > 0.5 else -1.0
		ctx.player.apply_central_impulse(
			Vector2(side * ctx.strike_knock_x * randf_range(0.7, 1.3), -ctx.strike_knock_y) * ctx.player.mass
		)
		ctx.burst(center, Color(0.85, 0.9, 1.0), 16, 170.0)
		ctx.flash_screen(Color(0.8, 0.87, 1.0, 0.55), 0.3)
		ctx.shake_camera(7.0)
		ctx.zoom_punch(0.05)
	else:
		# Near miss: feel the thunder, keep playing.
		ctx.burst(
			Vector2(_strike_x, center.y + randf_range(-60.0, 40.0)),
			Color(0.85, 0.9, 1.0), 10, 150.0
		)
		ctx.shake_camera(2.5)


# Only the telegraph column lives in the world canvas (the bolt draws on its
# own layer above the PostFX flash — see _do_strike).
func draw() -> void:
	DisasterFX.draw_telegraph(ctx.host, _strike_x, _strike_at, ctx.time, ctx.view_center)


# The SAME flat keys the monolith wrote — the v3 run.cfg disaster block format
# is unchanged (additive discipline from the audit). strike_at is saved for
# mid-run saves; strike_timer is saved for format compatibility.
func save_state() -> Dictionary:
	return {
		"strike_timer": _strike_timer,
		"strike_at": _strike_at,
		"lightning_timer": _lightning_timer,
	}


# Pull the keys back out (old saves without them restore a fresh, sane state).
# NEVER resumes mid-strike: any pending strike is cleared and the timer is
# re-armed at a FULL interval so the first strike after a resume gets its full
# telegraph (a Continue used to strike within seconds, often during a restored
# blackout where the telegraph is invisible). strike_timer is deliberately
# NOT restored from the save.
func restore_state(s: Dictionary) -> void:
	_lightning_timer = float(s.get("lightning_timer", 3.0))
	_strike_at = -1.0
	_strike_timer = _next_interval()


# Cancel any in-flight beat and re-arm the timers (the menu storm's roll-out
# will use this; the game never resets a running couple).
func reset() -> void:
	_strike_at = -1.0
	_strike_timer = _next_interval()
	_lightning_timer = 3.0
