extends Node2D

# Menu storm showcase: Hardcore ON previews the disaster modules — the SAME
# per-disaster modules the game's DisasterManager runs (scripts/disasters/),
# ticked through a shared DisasterContext with NO player (hit checks skip,
# strikes are visual-only) and NO audio (the showcase stays silent). OFF =
# calm backdrop. What stays HERE is what the menu is uniquely good at: the
# storminess fade, its own sky-shader look, and rendering the bolt on this
# canvas (the game has a dedicated BoltLayer — see bolt_view.gd).

const DISASTER_DARKEN := 0.30        # matches the in-game DISASTER_DARKNESS

# Storm snaps in/out near-instantly with the mode click (old slow rate lingered)
const STORM_SNAP := 12.0

# The showcase dials the shared modules the way the game's Inspector does.
const WIND_STRENGTH := 150.0
const WIND_CHANGE_INTERVAL := 5.0

# Pools center on the LIVE viewport (tall phones expand vertically, so a fixed center goes bare)
var _view_center := Vector2(90.0, 160.0)

var _storm_target := 0.0     # 0 = clear, 1 = full storm
var _storminess := 0.0
var _time := 0.0
var _wind := 0.0          # cached from ctx.wind (the wind module's gust)
var _blackout_amt := 0.0  # cached from ctx.blackout_amt (the module's beat)
var _cloud_offset := 0.0
var _flash_t0 := -100.0

# The strike bolt, stored when the lightning module lands one (the menu's
# fx_show_bolt route below); _draw renders it with the module's telegraph.
var _bolt_t0 := -100.0
var _strike_bolt: PackedVector2Array = PackedVector2Array()

# The SAME modules the game runs (see disaster_manager.gd's _setup_modules).
var _ctx: DisasterContext = null
var _wind_module: WindModule = null
var _rain_module: RainModule = null
var _hail_module: HailModule = null
var _ember_module: EmberModule = null
var _lightning_module: LightningModule = null
var _blackout_module: BlackoutModule = null

var _sky_base := Color.BLACK
var _cloud_base := Color.BLACK
var _density_base := 0.3

@onready var background: ColorRect = %Background

func _ready() -> void:
	var mat: ShaderMaterial = background.material
	_sky_base = mat.get_shader_parameter("sky_color")
	_cloud_base = mat.get_shader_parameter("cloud_color")
	_density_base = float(mat.get_shader_parameter("cloud_density"))
	_view_center = get_viewport().get_visible_rect().get_center()
	# Build the shared context + the SAME modules the game runs. No player
	# (hit checks skip, strikes are visual-only) and no audio (the showcase
	# stays silent) — everything else matches the game's module setup.
	_ctx = DisasterContext.new()
	_ctx.host = self
	_ctx.wind_strength = WIND_STRENGTH
	_ctx.wind_change_interval = WIND_CHANGE_INTERVAL
	_ctx.storm_lightning = true
	_ctx.audio_enabled = false
	_wind_module = WindModule.new()
	_wind_module.setup(_ctx, Disaster.ID.WIND)
	_rain_module = RainModule.new()
	_rain_module.setup(_ctx, Disaster.ID.RAIN)
	_hail_module = HailModule.new()
	_hail_module.setup(_ctx, Disaster.ID.HAIL)
	_ember_module = EmberModule.new()
	_ember_module.setup(_ctx, Disaster.ID.EMBER)
	_lightning_module = LightningModule.new()
	_lightning_module.setup(_ctx, Disaster.ID.LIGHTNING)
	_blackout_module = BlackoutModule.new()
	_blackout_module.setup(_ctx, Disaster.ID.BLACKOUT)
	# Start at the saved mood instantly (no fade on the very first load);
	# seed the pools so a stormy first load is fully formed at once.
	_storm_target = 1.0 if TowerSettings.load_disasters() else 0.0
	_storminess = _storm_target
	if _storminess > 0.5:
		_wind_module.reset()   # re-seeds the streak pool around the view
		_rain_module.reset()   # clears the seeded flag -> first tick seeds

# Roll the storm in/out; cancel every in-flight beat (a frozen blackout would
# hold the sky near-black until the storm returns). Timers re-roll via the
# modules' reset(); the bolt + the flash clock clear here.
func set_storm(enabled: bool) -> void:
	var target := 1.0 if enabled else 0.0
	if target == _storm_target:
		return   # already there — don't disturb any in-flight disaster beat
	_storm_target = target
	# Cancel every in-flight beat + re-arm (the modules own the timers).
	_lightning_module.reset()
	_blackout_module.reset()
	_wind_module.reset()
	_rain_module.reset()
	# The bolt + the shared flash clock.
	_bolt_t0 = -100.0
	_strike_bolt = PackedVector2Array()
	_flash_t0 = -100.0

func _process(delta: float) -> void:
	_time += delta
	_view_center = get_viewport().get_visible_rect().get_center()
	_storminess = lerpf(_storminess, _storm_target, 1.0 - exp(-STORM_SNAP * delta))
	var darken: float = _storminess * DISASTER_DARKEN

	# --- tick the SAME modules the game runs; intensity = the storminess fade
	# (each module gates its own pools/beats the way it gates its disaster) ---
	_ctx.view_center = _view_center
	_ctx.time = _time
	_ctx.delta = delta
	var storm: float = clampf(_storminess, 0.0, 1.0)
	_wind_module.intensity = storm
	_wind_module.update(delta)
	_rain_module.intensity = storm
	_rain_module.update(delta)
	_hail_module.intensity = storm
	_hail_module.update(delta)
	_ember_module.intensity = storm
	_ember_module.update(delta)
	_lightning_module.intensity = storm
	_lightning_module.update(delta)
	_blackout_module.intensity = storm
	_blackout_module.update(delta)
	# The modules publish; the menu caches for its sky shader below.
	_wind = _ctx.wind
	_blackout_amt = _ctx.blackout_amt

	# --- sky shader: mirror the in-game disaster look exactly ---
	var mat: ShaderMaterial = background.material
	_cloud_offset += _wind * 0.0018 * delta
	mat.set_shader_parameter("wind_offset", _cloud_offset)
	mat.set_shader_parameter("sky_color", _sky_base.lerp(DisasterFX.SKY_DARK, darken).lerp(DisasterFX.BLACKOUT_SKY, _blackout_amt))
	mat.set_shader_parameter("cloud_color", _cloud_base.lerp(DisasterFX.CLOUD_DARK, darken).lerp(DisasterFX.BLACKOUT_CLOUD, _blackout_amt))
	mat.set_shader_parameter("cloud_density", clampf(_density_base + darken * 0.25 + _blackout_amt * 0.3, 0.0, 1.0))

	# --- cosmetic sky flashes between the strikes (the module pulses the
	# shared clock through request_flash below) ---
	var flash := DisasterFX.lightning_pulse(_time - _flash_t0) * storm
	mat.set_shader_parameter("lightning", flash)
	background.modulate = Color(1.0 + 1.6 * flash, 1.0 + 1.6 * flash, 1.0 + 1.7 * flash)
	queue_redraw()

func _draw() -> void:
	_rain_module.draw()
	_wind_module.draw()
	if _storminess > 0.05:
		_hail_module.draw()
		_ember_module.draw()
		_lightning_module.draw()
		# Gated on storminess too — an ungated draw let a cancelled strike linger.
		DisasterFX.draw_bolt(self, _bolt_t0, _time, _strike_bolt)

# --- the context's routes back into the menu (the SAME contract the game's
# DisasterManager honours — see disaster_context.gd) -----------------------

# The shared flash clock: the strikes + the blackout telegraph pulse the sky.
func request_flash() -> void:
	_flash_t0 = _time

# The strike bolt: the game renders it on a dedicated BoltLayer above its
# PostFX (see bolt_view.gd); the menu has no such layer, so it stores the
# bolt for _draw above instead.
func fx_show_bolt(x: float, view: Vector2) -> void:
	_bolt_t0 = _time
	_strike_bolt = DisasterFX.make_bolt(x, view)

# Juice burst for a module (the menu's strike impact sparks — visual only).
func fx_burst(pos: Vector2, color: Color, amount: int, speed: float) -> void:
	RageArcade.juice.spawn_burst(pos, color, amount, speed)
