class_name DisasterContext
extends RefCounted

# Shared per-frame state every disaster module reads (a few publish into it).
# The DisasterManager fills it once per physics tick, then ticks its modules.
#
# Modules stay pure RefCounted helpers — no autoloads, no scene-tree lookups:
# everything they need arrives through here. That keeps them compile-clean in
# the frameless test runner (see tests/test_disaster_modules.gd) and mirrors
# how DisasterFX already works (callers own the edges).

var host: Node = null                  # the DisasterManager node (draw canvas + audio children)
var player: RigidBody2D = null         # null in the menu showcase -> hit checks skip
var view_center := Vector2.ZERO        # camera view centre the pools spawn around
var time := 0.0                        # the manager's physics clock (frozen while paused)
var delta := 0.0
var wind := 0.0                        # signed gust; the wind module's output, others drift with it
var wind_dir := 1.0                    # smoothed wind direction -1..+1 (the wind module publishes)
var wind_target_dir := 1.0             # the direction the wind is turning towards (the lull reads it)
var darken := 0.0                      # manager-owned storm darkness (atmosphere)
var blackout_amt := 0.0                # the blackout module publishes; the manager's shaders read it
var rain := 0.0                       # the rain module publishes; the manager's ambience loop reads it
var intensity: Array = []              # per-disaster fade 0..1 (manager writes; modules read siblings)

# Manager inspector knobs the modules need (they stay on the manager node/UI)
var wind_strength := 150.0
var wind_change_interval := 5.0
var rain_friction := 0.15
var storm_lightning := true
var storm_db := 0.0                    # the master disaster_sounds_db offset
var audio_enabled := true              # false in the menu showcase (it stays silent)
# RELIC-TUNABLE KNOBS (the T1-5 promotion): the hit forces the modules used to
# keep as frozen consts. The manager's exports are the source (copied into the
# context in _setup_modules exactly like wind/rain); these initializers are
# the fallback for contexts that set none (the menu storm, headless tests)
# and match the old module consts, so behaviour is unchanged.
var hail_shove := 180.0      # downward bump when a hailstone hits mid-air
var hail_slide := 95.0       # sideways skid when hit while grounded
var ember_bump := 180.0      # upward bump when a spark reaches you
var ember_side_shove := 40.0 # standalone baseline away shove
var strike_knock_x := 260.0  # lightning fling, horizontal speed
var strike_knock_y := 420.0  # lightning fling, upward speed


# World-space centre of the player's 14x14 collision box however the body is
# tumbled (the box sits at local (0,-12) which rotates with the body).
func player_box_center() -> Vector2:
	if player == null:
		return Vector2.ZERO
	return player.global_position + Vector2(
		12.0 * sin(player.rotation),
		-12.0 * cos(player.rotation)
	)


# Juice burst via the host manager — modules never reference autoloads
# directly (Juice), keeping them headless-testable.
func burst(pos: Vector2, color: Color, amount: int, speed: float) -> void:
	if host != null and host.has_method("fx_burst"):
		host.fx_burst(pos, color, amount, speed)


# Camera juice via the shared CameraFX (typed, no player coupling — the
# player's camera code consumes + decays the amounts every frame).
func shake_camera(amount: float) -> void:
	CameraFX.shake(amount)


# Ask the manager to run a sky/screen flash now (its shared _flash_t0 clock —
# the lightning strike, the blackout telegraph and the cosmetic flashes all
# feed the same pulse).
func request_flash() -> void:
	if host != null and host.has_method("request_flash"):
		host.request_flash()


# Full-screen COLOR flash via the host manager (Juice) — the strike's white
# punch; the sky/screen pulse clock is request_flash above.
func flash_screen(color: Color, duration: float) -> void:
	if host != null and host.has_method("fx_flash_screen"):
		host.fx_flash_screen(color, duration)


# Camera zoom punch via the shared CameraFX (see shake_camera).
func zoom_punch(amount: float) -> void:
	CameraFX.zoom_punch(amount)


# The strike bolt, on the scene's BoltLayer (the manager owns the scene-
# authored BoltView node + its clock — see bolt_view.gd).
func show_bolt(x: float, view: Vector2) -> void:
	if host != null and host.has_method("fx_show_bolt"):
		host.fx_show_bolt(x, view)
