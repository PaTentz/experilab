class_name RainModule
extends DisasterModule

# RAIN — the B2 SURFACE awareness disaster: thin slanted drops plus the real
# hazard, slippery footing (the player's friction eases from NORMAL_FRICTION
# down to rain_friction while the rain is live). This module OWNS the drop
# pool (world-anchored around the view), the wet-floor friction blend and the
# ctx.rain publish (the manager's ambience loop + draw cache read it). The
# drops drift with the wind module's published ctx.wind. Extracted 1:1 from
# disaster_manager.gd — behaviour-identical, including the save/restore
# contract: the SAME flat "rain" key the monolith wrote.

const NORMAL_FRICTION := 0.8   # what player.gd sets in _ready

var _drops: Array[Vector2] = DisasterFX.make_rain()   # rain drop world positions
var _drop_speeds: Array[float] = DisasterFX.make_rain_speeds()
const CAMPAIGN_RAIN_BASE_COUNT: int = 140
const CAMPAIGN_RAIN_MAX_COUNT: int = 180
var _rain_count: int = DisasterFX.RAIN_COUNT
var _campaign_ramp_enabled: bool = false

func set_campaign_count_progress(progress: float) -> void:
	_campaign_ramp_enabled = true
	_rain_count = roundi(lerpf(float(CAMPAIGN_RAIN_BASE_COUNT), float(CAMPAIGN_RAIN_MAX_COUNT), clampf(progress, 0.0, 1.0)))
	if _drops.size() < _rain_count:
		var old_size: int = _drops.size()
		_drops.resize(_rain_count)
		_drop_speeds.resize(_rain_count)
		for index in range(old_size, _rain_count):
			_drops[index] = Vector2(0.0, 1.0e6)
			_drop_speeds[index] = 360.0

var _rain_was_active := false
var _rain := 0.0          # current rain intensity (published via ctx)


func update(dt: float) -> void:
	_rain = intensity
	ctx.rain = _rain
	# --- the wet floor: the friction blend (the real hazard) ---
	if ctx.player != null and ctx.player.physics_material_override:
		var friction_target: float = ctx.rain_friction if _rain > 0.5 else NORMAL_FRICTION
		var fblend := 1.0 - exp(-2.0 * dt)
		ctx.player.physics_material_override.friction = lerpf(
			ctx.player.physics_material_override.friction, friction_target, fblend)
	# --- the drops: hand-drawn, world-anchored (never follow the player) ---
	# The pool centers on the view, not the player — otherwise the screen
	# edges go bare when the player hugs a wall.
	var rain_intensity: float = clampf(_rain, 0.0, 1.0)
	if rain_intensity > 0.02:
		if not _rain_was_active:
			_rain_was_active = true
			DisasterFX.seed_rain(_drops, _drop_speeds, ctx.view_center)
		DisasterFX.update_rain(_drops, _drop_speeds, ctx.wind, dt, ctx.view_center)
	else:
		_rain_was_active = false


func draw() -> void:
	DisasterFX.draw_rain(ctx.host, _drops.slice(0, _rain_count), _rain, ctx.wind)


# The SAME flat key the monolith wrote — the v3 run.cfg disaster block format
# is unchanged (additive discipline from the audit).
func save_state() -> Dictionary:
	return {
		"rain": _rain,
	}


# Pull the key back out (old saves without it restore a fresh, sane state;
# the pool re-seeds around the live view on resume, as before).
func restore_state(s: Dictionary) -> void:
	_rain = float(s.get("rain", 0.0))
	if ctx != null:
		ctx.rain = _rain


# Drop the pool's seeded flag so a roll-in re-seeds around the live view (the
# menu storm's roll-in; the game never resets a running couple).
func reset() -> void:
	_rain_was_active = false
