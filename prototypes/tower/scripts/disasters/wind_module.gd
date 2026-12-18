class_name WindModule
extends DisasterModule

# WIND — the B1 DIRECTIONAL awareness disaster: a sideways push that re-rolls
# its direction every wind_change_interval seconds (the swing is the readable
# lull in the ambience). This module OWNS the direction swing, the gusty
# accel, the airborne player push and the drifting streak ribbons; it
# PUBLISHES ctx.wind / ctx.wind_dir / ctx.wind_target_dir, which everything
# else drifts with (rain, hail, embers, the cloud shader, the ambience lull).
# Extracted 1:1 from disaster_manager.gd — behaviour-identical, including the
# save/restore contract: the SAME flat v3 keys the monolith wrote.

const WIND_SWING_SPEED := 3.0        # how fast the wind direction flips over
const WIND_STORM_POWER := 1.2        # active-wind strength multiplier
# The gust chases the swap fade so nothing lingers after a swap. Mirrors the
# manager's DISASTER_FADE_OUT (shared fade machinery — the module stays pure).
const WIND_GUST_FADE := 3.5

var _wind_target_dir := 1.0    # direction the wind is turning towards (-1/+1)
var _wind_dir := 1.0           # smoothed direction, -1..+1
var _wind_change_timer := 0.0
var _wind := 0.0          # current wind accel (signed, gusty)

# Wavy streak ribbons (world space — they NEVER move with the player).
var _streaks: Array[Vector2] = DisasterFX.make_streaks()
var _streak_ages: Array[float] = DisasterFX.make_streak_ages()


func update(dt: float) -> void:
	# --- wind direction: re-rolled every wind_change_interval seconds ---
	_wind_change_timer -= dt
	if _wind_change_timer <= 0.0:
		_wind_change_timer = ctx.wind_change_interval
		_wind_target_dir = 1.0 if randf() > 0.5 else -1.0
	_wind_dir = lerpf(_wind_dir, _wind_target_dir, 1.0 - exp(-WIND_SWING_SPEED * dt))
	# --- the gust: full storm strength while live, oscillating around its
	# mean; _wind follows the fade fast, so nothing lingers after a swap ---
	var gust: float = intensity * WIND_STORM_POWER * ctx.wind_strength * _wind_dir * (0.55 + 0.45 * sin(ctx.time * 1.1))
	_wind = lerpf(_wind, gust, 1.0 - exp(-WIND_GUST_FADE * dt))
	ctx.wind = _wind
	ctx.wind_dir = _wind_dir
	ctx.wind_target_dir = _wind_target_dir
	# --- the push: airborne only ---
	if ctx.player != null and ctx.player.get_contact_count() == 0:
		ctx.player.apply_central_force(Vector2(_wind, 0.0) * ctx.player.mass)
	# --- the streaks: hand-drawn, world-anchored (never follow the player) ---
	# The pool centers on the view, not the player — otherwise the screen
	# edges go bare when the player hugs a wall.
	var wind_ratio: float = clampf(absf(_wind) / ctx.wind_strength, 0.0, 1.0)
	if wind_ratio > 0.02:
		DisasterFX.update_streaks(_streaks, _streak_ages, _wind, dt, ctx.view_center)


func draw() -> void:
	DisasterFX.draw_streaks(ctx.host, _streaks, _streak_ages, _wind, ctx.wind_strength)


# The SAME flat keys the monolith wrote — the v3 run.cfg disaster block format
# is unchanged (additive discipline from the audit).
func save_state() -> Dictionary:
	return {
		"wind_dir": _wind_dir,
		"wind_target_dir": _wind_target_dir,
		"wind_change_timer": _wind_change_timer,
		"wind": _wind,
	}


# Pull the keys back out (old saves without them restore a fresh, sane state).
func restore_state(s: Dictionary) -> void:
	_wind_dir = float(s.get("wind_dir", 1.0))
	_wind_target_dir = float(s.get("wind_target_dir", 1.0))
	_wind_change_timer = float(s.get("wind_change_timer", 0.0))
	_wind = float(s.get("wind", 0.0))
	if ctx != null:
		ctx.wind = _wind
		ctx.wind_dir = _wind_dir
		ctx.wind_target_dir = _wind_target_dir


# Roll-out/roll-in (the menu storm's toggle; the game never resets a running
# couple): re-roll the direction soon and re-seed the streak pool so the
# showcase forms at once instead of trickling in over STREAK_LIFE.
func reset() -> void:
	_wind_change_timer = 0.0
	if ctx != null:
		DisasterFX.seed_streaks(_streaks, _streak_ages, ctx.view_center)
