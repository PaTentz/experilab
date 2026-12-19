extends Node2D

# THE RAGE TOWER — root of scenes/rage.tscn. One fixed, generated tower; no checkpoints, no
# randomness, nothing that kills you: falling IS the punishment. The climb is saved at the exact
# spot and motion (moving platforms included), so quitting never undoes — or causes — a fall.
#
# Borrowed as-is: the player + slingshot, CameraFX/Juice, the quote narrator, the music, the
# brick backdrop shader (through PixelBackdrop), the wall chunks, the platform library and its
# movers/trapdoors, the summit flag. Left out on purpose: coins, relics, shop, disasters,
# campaign, procedural streaming — none of them belongs in a learnable rage tower.
#
# FAIRNESS GUARDS (a rage climb is only worth watching or racing if it is the same for everyone):
#   * the campaign's relics write run-wide physics multipliers into Slingshot's statics; they
#     are reset here, so a relic from a campaign run can never carry into the tower;
#   * the dev tools (DebugGhost: fly mode, the feel lab that rewrites the fling curve) are off
#     here outside the editor, whatever the export's debug/show_test_buttons says;
#   * the win is STANDING on the summit ledge — not crossing its height mid-jump.

const PLAYER_SCENE := preload("res://prototypes/tower/scenes/player.tscn")
const QUOTE_SCRIPT := preload("res://prototypes/tower/scripts/quote_display.gd")
const BACKDROP_SCRIPT := preload("res://prototypes/tower/scripts/pixel_backdrop.gd")
const SKY_SHADER := preload("res://prototypes/tower/scenes/game.gdshader")
const MENU_SCENE := ""

const SLING_POWER := 5.4             # the campaign's tuned value; RageTower.REACH_TABLE is measured with it
const SPAWN_Y := 0.0                 # feet 5 px above the floor: the knight drops onto it
const SINK_TOLERANCE := 1.0          # px a resting body may sink into its floor (measured: ~0.3)
const BOX_CENTRE_ABOVE_ORIGIN := 12.0   # player.tscn: the 14x14 box's centre sits 12 px above the body origin
const BOX_HALF := 7.0
const AUTOSAVE_EVERY := 2.0
const SKY_BLEND := 1.5
const MAX_FRAME_TIME := 0.25         # a hitch (window drag, breakpoint) never adds more than this to the clock
# Shown on a fresh climb until the knight is 3 m up (or 25 s pass). The second line is the rule
# that differs from the campaign: walls do NOT recharge the fling here.
const CONTROLS_HINT := "Drag anywhere, let go to fling.\nOnly standing on a floor recharges it.\nMouse wheel: zoom."

# STREAM WINDOW: on a PC, a portrait window is a thin strip in a 16:9 stream. The rage tower opens
# a 16:9 window (the HUD switches to side panels) and gives the old window back on the way out.
const STREAM_WINDOW := true
const STREAM_WINDOW_SIZE := Vector2i(1280, 720)
const META_PREV_WINDOW := &"rage_prev_window"

# HOSTED MODE (RageArcade): set before this enters the tree when another game's arcade cabinet runs the tower.
# null in the normal game, and then nothing below behaves any differently.
var host: RageArcade = null

var _specs: Array = []
var _section_rows: Array[int] = []
var _dry_spans: Array = []
var _platforms: Array[PlatformBehaviour] = []
var _summit: Dictionary = {}
var _player: TowerPlayer
var _camera: Camera2D
var _pips: RagePips
var _hud: RageHud
var _sky_mat: ShaderMaterial
var _sky_target := Color.BLACK

var _time := 0.0
var _last_tick_usec := 0
var _falls := 0
var _biggest_fall := 0.0
var _section := 0          # furthest section reached on this climb (for the banner)
var _won := false
var _records: Dictionary = {}
var _autosave_t := 0.0
var _last_saved_pos := Vector2.INF
var _ghost_mode_was := Node.PROCESS_MODE_INHERIT
var _hint_shown := false


func _ready() -> void:
	_lock_fairness()
	if host == null:
		_open_stream_window()
	_specs = RageTower.generate(RageLab.tower_seed if RageLab.active else RageTower.TOWER_SEED)
	_section_rows = RageTower.section_start_rows(_specs)
	_dry_spans = RageTower.dry_spans(_specs)
	_summit = RageTower.summit_spec(_specs)
	_records = RageSave.load_records()
	_build_backdrop()
	_platforms = RageBuilder.build(self, _specs)
	var run := {} if RageLab.active else RageSave.load_run()   # a lab climb always starts fresh
	_restore_platforms(run.get("plats", []))
	_spawn_player(run)
	_hud = RageHud.new()
	_hud.hosted = host != null
	add_child(_hud)
	_hud.pause_requested.connect(_pause)
	_hud.resume_pressed.connect(_resume)
	_hud.restart_confirmed.connect(_restart)
	_hud.menu_pressed.connect(_to_menu)
	_hud.climb_again_pressed.connect(_restart)
	_add_quotes()
	if not run.is_empty():
		_time = run.time
		_falls = run.falls
		_biggest_fall = run.biggest_fall
		_section = clampi(run.section, 0, RageTower.SECTIONS.size() - 1)
		_wind_t = run.get("wind_t", 0.0)
		_wind_push = run.get("wind_push", 0.0)
		_wind_flying = _wind_push != 0.0
	var here := _section_of(_height_m())
	_sky_target = RageTower.SECTIONS[here].sky
	_sky_mat.set_shader_parameter("sky_color", _sky_target)
	_hud.show_banner(_banner_text(here), _banner_rule(here))
	if run.is_empty():
		_hint_shown = true
		_hud.show_hint(CONTROLS_HINT + ("\nEsc: main menu. Climb saved." if host != null else ""))
	get_viewport().size_changed.connect(_fit_camera)
	_fit_camera()
	get_viewport().size_changed.connect(_fit_wall)
	_fit_wall()
	if RageLab.active:
		_lab_setup()
	_last_tick_usec = Time.get_ticks_usec()
	if host == null:   # (a host plays the songs itself)
		if (RageArcade.absent.happy if _scary() else RageArcade.absent.spooky).playing:
			RageArcade.absent.stop_music()   # a restart from the spooky half: restore() would cut the crossfade and leave both playing
		_update_song()
		RageArcade.absent.start_music()
		RageArcade.absent.restore()
	else:
		_update_song()


func _process(delta: float) -> void:
	if _player == null:
		return
	var h := _height_m()
	if not _won:
		_time += _real_frame_time()
		if h > int(_records.best_height):
			_records.best_height = h
	var s := _section_of(h)
	_update_pips(h)
	_glide_zoom(delta)
	_hud.set_stats(_time, h, _falls, int(_records.best_height), roundi(_biggest_fall / RageTower.TILE),
		"%d / %d  %s" % [s + 1, RageTower.SECTIONS.size(), RageTower.SECTIONS[s].name])
	_hud.set_rule(_banner_rule(s))
	_hud.set_progress(h, float(_records.best_height), float(_summit.row), _section_rows)
	if _hint_shown and (h >= 3 or _time > 25.0):
		_hint_shown = false
		_hud.hide_hint()
	if s > _section:
		_section = s
		_update_song()
		_hud.show_banner(_banner_text(s), _banner_rule(s))
	var sky: Color = RageTower.SECTIONS[s].sky
	if sky != _sky_target:
		_sky_target = sky
	var cur: Color = _sky_mat.get_shader_parameter("sky_color")
	if not cur.is_equal_approx(_sky_target):
		_sky_mat.set_shader_parameter("sky_color", cur.lerp(_sky_target, clampf(delta * SKY_BLEND, 0.0, 1.0)))
	_autosave_t -= delta
	if _autosave_t <= 0.0:
		_autosave_t = AUTOSAVE_EVERY
		if _player.global_position.distance_to(_last_saved_pos) > 2.0:
			_save()


# THE SPOOKY SONG starts where the real climb does (owner, 2026-12-19). By the furthest floor of this climb, so a fall
# never flips the song back and forth; a saved climb comes back with the right one, a restart begins happy again.
const SPOOKY_FROM := "The Storm"

func _scary() -> bool:
	return _section >= RageTower.section_index(SPOOKY_FROM)


func _update_song() -> void:
	if host != null:
		host.set_scary(_scary())
	else:
		RageArcade.absent.set_disaster_mode(_scary())


func _physics_process(delta: float) -> void:
	if not _won and _player != null and _on_summit_ledge():
		_on_summit()
	_update_ring_tell()
	_update_wind(delta)
	_update_snow()
	_update_storm(delta)
	_update_blinks()
	if _lab_log != null and _player != null:
		_lab_log.track(_section_of(_height_m()), _time)


# BLINK STEPS (RageTower.BLINK_*): switched on the storm clock (_wind_t, saved, so a reload keeps the beat).
# Only steps near the view are touched each frame (the knight is never far from it); RageBuilder.set_blink only
# changes collision when the state flips.
var _blinks: Array[Node2D] = []
var _blinks_scanned := false   # (a tower without blink steps scans the group once, not every frame)
func _update_blinks() -> void:
	if not _blinks_scanned or (not _blinks.is_empty() and not is_instance_valid(_blinks[0])):
		_blinks_scanned = true
		_blinks.clear()
		for n in get_tree().get_nodes_in_group(&"blink"):
			_blinks.append(n as Node2D)
		if _blinks.is_empty():
			return
	var vy: float = _camera.get_screen_center_position().y if _camera != null else (_player.global_position.y if _player != null else 0.0)
	for b in _blinks:
		if absf(b.global_position.y - vy) < 260.0:
			RageBuilder.set_blink(b, _wind_t)


# THE STORM (RageTower.ROD_* / STORM_*): every rod strikes together on a fixed beat of the wind's clock (_wind_t,
# saved). Its glow warns STORM_WARN s before. Standing on a rod at the strike: kicked straight up onto its top.
# In the air inside a rod's column: knocked sideways. Not a fling: no charge spent, no wind taken.
const ROD_GLOW := Color(1.9, 1.7, 0.6)
const BOLT_COLOR := Color(1.0, 0.95, 0.6, 0.95)
const BOLT_TIME := 0.15
const THUNDER := preload("res://prototypes/tower/assets/sounds/thunderbolt-sound.mp3")
var _storm_n := -1
var _rods: Array[Node2D] = []
var _rods_warned := false
var _bolts: Array = []   # [Line2D, seconds left]
var _thunder: AudioStreamPlayer
func _update_storm(delta: float) -> void:
	if _player == null:
		return
	for k in range(_bolts.size() - 1, -1, -1):
		_bolts[k][1] -= delta
		if _bolts[k][1] <= 0.0:
			(_bolts[k][0] as Node).queue_free()
			_bolts.remove_at(k)
	if _rods.is_empty() or not is_instance_valid(_rods[0]):
		_rods.clear()
		for n in get_tree().get_nodes_in_group(&"rod"):
			_rods.append(n as Node2D)
		if _rods.is_empty():
			return
	var n := RageTower.storm_count(_wind_t)
	var warn := RageTower.storm_wait(_wind_t) <= RageTower.STORM_WARN
	if warn != _rods_warned:
		_rods_warned = warn
		for r in _rods:
			r.modulate = ROD_GLOW if warn else Color.WHITE
	if n == _storm_n:
		return
	var first := _storm_n < 0
	_storm_n = n
	if first:
		return   # (the clock was just picked up: no strike for the time already passed)
	var view := _camera.get_screen_center_position() if _camera != null else _player.global_position
	var heard := false
	for r in _rods:
		var x0: float = r.global_position.x
		var half: float = r.get_meta(&"rod_half")
		var y_rod: float = r.global_position.y - RageTower.PLAT_HALF_H
		var y_top: float = r.get_meta(&"rod_top_y")
		if absf(y_rod - view.y) < 200.0:
			heard = true
			var bolt := Line2D.new()
			bolt.width = 2.0
			bolt.default_color = BOLT_COLOR
			bolt.z_index = 6
			bolt.points = PackedVector2Array([Vector2(x0 - 3.0, y_top - 40.0), Vector2(x0 + 3.0, (y_top + y_rod) * 0.5), Vector2(x0 - 2.0, y_rod - 10.0)])
			add_child(bolt)
			_bolts.append([bolt, BOLT_TIME])
		var p := _player.global_position
		if _player.floor_body() == r:
			_player.kick(Vector2(0.0, -RageTower.ROD_KICK))
		elif not _player.is_standing() and absf(p.x - x0) <= half + 7.0 and p.y < y_rod + 2.0 and p.y > y_top - 24.0:
			_player.kick(Vector2(signf(p.x - x0) if p.x != x0 else 1.0, 0.0) * RageTower.ROD_KNOCK)
	if heard:
		if _thunder == null:
			_thunder = AudioStreamPlayer.new()
			_thunder.stream = THUNDER
			_thunder.volume_db = -8.0
			_thunder.bus = &"SFX"
			add_child(_thunder)
		_thunder.play()


# SNOW (RageTower.SNOW_MIN_DRAG): while the knight stands on a snow step a short drag does nothing — the
# player's own minimum drag is raised (its release check ignores a drag below it: no fling, no charge spent).
# player.gd untouched; the base value is restored the moment it stands anywhere else.
var _base_min_drag := NAN
func _update_snow() -> void:
	if _player == null:
		return
	if is_nan(_base_min_drag):
		_base_min_drag = _player.min_sling_drag
	var fb: Object = _player.floor_body()
	var on_snow: bool = fb is Node and (fb as Node).is_in_group(&"snow")
	var want: float = RageTower.SNOW_MIN_DRAG if on_snow else _base_min_drag
	if _player.min_sling_drag != want:
		_player.min_sling_drag = want


# THE WIND SHAFT (RageTower.WIND_*): the wind runs a fixed cycle on its own physics clock. A FLING takes the
# wind blowing at that moment (when a charge is spent) and that push carries it — a constant sideways
# force while airborne — until it first touches anything. Falls without a fling carry no wind. The
# measuring twin does the same (knight_twin.gd wind_push). player.gd is untouched: the push is applied here.
var _wind_t := 0.0
var _wind_push := 0.0       # px/s^2 the current flight carries (0 = none)
var _wind_flying := false   # the flight has left the ground (its first contact after this ends the push)
var _wind_air := 0           # airborne frames in a row (contact reports lag a frame after the launch)
var _wind_launch := NAN   # the player's _last_launch_sec as last seen: it changes exactly when a fling launches
var _wind_view: RageWind
var _rain_view: RageRain
func _update_wind(delta: float) -> void:
	if _player == null:
		return
	_wind_t += delta
	var windy := RageTower.is_windy(_section_of(_height_m()))
	var level: int = RageTower.wind_level(_wind_t) if windy else 0
	var fling_level: int = RageTower.wind_for_fling(_wind_t) if windy else 0   # (a gust that just ended still counts)
	if windy and RageLab.active and RageLab.wind_freeze != RageLab.WIND_CYCLE_ON:
		level = RageLab.wind_freeze   # the lab panel froze the wind
		fling_level = level
	var launched := false
	# A FLING = the player's launch clock moved (NOT "a charge was spent": landing on an ordinary floor with 3
	# charges also drops them to 1 — measured in the lab, it counted as a fling and would lock a wind)
	var launch: float = _player.last_launch_time()
	if not is_nan(_wind_launch) and launch != _wind_launch:
		launched = true
		if _lab_log != null:
			_lab_log.fling(_section_of(_height_m()))
		_wind_push = fling_level * RageTower.WIND_UNIT
		_wind_flying = false
	_wind_launch = launch
	if _wind_push != 0.0:
		if _player.get_contact_count() == 0:
			_wind_air += 1
			_wind_flying = _wind_flying or _wind_air >= RageTower.WIND_ARM_FRAMES
			_player.apply_central_force(Vector2(_wind_push, 0.0) * _player.mass)
		else:
			_wind_air = 0
			if _wind_flying:
				_wind_push = 0.0
				_wind_flying = false
	if _hud != null:
		_hud.set_wind(level, windy)
	if _wind_view == null:
		_wind_view = RageWind.new()
		_wind_view.z_index = 5
		add_child(_wind_view)
	_wind_view.show_wind(level, _camera.get_screen_center_position() if _camera != null else _player.global_position, delta)
	# THE LEAK: rain while the knight is in a section with wet steps
	if _rain_view == null:
		_rain_view = RageRain.new()
		_rain_view.z_index = 5
		add_child(_rain_view)
	_rain_view.show_rain(float(RageTower.SECTIONS[_section_of(_height_m())].get("wet", 0.0)) > 0.0, _camera.get_screen_center_position() if _camera != null else _player.global_position, delta)
	if _lab_log != null:
		_lab_tick(launched)


# READABILITY: while the knight moves faster than a ring can catch, every ring is drawn broken (one
# length check per frame; the rings are told only when the state flips).
var _rings: Array = []
var _too_fast := false
func _update_ring_tell() -> void:
	if _player == null:
		return
	var fast := _player.linear_velocity.length() > RageAnchor.MAX_CATCH_SPEED
	if fast == _too_fast:
		return
	_too_fast = fast
	if _rings.is_empty():
		_rings = get_tree().get_nodes_in_group(&"anchor")
	for r in _rings:
		if is_instance_valid(r):
			r.set_too_fast(fast)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			# A phone backgrounding the app: freeze the climb (and the clock) behind the pause menu.
			if not _won and _hud != null and not _hud.any_panel_open():
				_pause()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_CLOSE_REQUEST:
			# On a PC, focus moves all the time (a streamer clicks into OBS or chat): save, never pause.
			_save()


func _exit_tree() -> void:
	_save()
	if host == null:
		get_tree().paused = false
	if RageArcade.absent != null:
		RageArcade.absent.process_mode = _ghost_mode_was


# --- fairness ------------------------------------------------------------------------------

func _lock_fairness() -> void:
	# THE PLAYABLE LAB: a real climb never inherits lab settings (they are statics, like the relic mul below)
	if not RageLab.active:
		RageLab.end()
	Slingshot.launch_power_mul = 1.0
	Slingshot.power_exponent_override = -1.0
	if RageArcade.absent != null:
		_ghost_mode_was = RageArcade.absent.process_mode
		if not OS.has_feature("editor"):
			RageArcade.absent.process_mode = Node.PROCESS_MODE_DISABLED


func _on_summit_ledge() -> bool:
	if not _player.is_standing():
		return false
	var feet_y := _feet_y()
	if feet_y > -float(_summit.row) * RageTower.TILE + SINK_TOLERANCE:
		return false
	var half: float = _summit.w * RageTower.TILE * 0.5
	return absf(_player.global_position.x - float(_summit.x)) <= half + 4.0


# Real seconds since the last frame (not delta: hit-stop and slow-mo scale delta, and a speedrun
# clock must not run slow). _process does not run while paused, and resuming re-arms the tick.
func _real_frame_time() -> float:
	var now := Time.get_ticks_usec()
	var dt := float(now - _last_tick_usec) / 1000000.0
	_last_tick_usec = now
	return clampf(dt, 0.0, MAX_FRAME_TIME)


# --- window + camera -----------------------------------------------------------------------

static func _open_stream_window() -> void:
	if not STREAM_WINDOW or not OS.has_feature("pc") or DisplayServer.get_name() == "headless":
		return
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return   # fullscreen / maximised: the layout adapts to whatever shape it is
	var size := DisplayServer.window_get_size()
	if size.x >= size.y:
		return   # already landscape (the player chose it, or a restart reloaded us)
	if not Engine.has_meta(META_PREV_WINDOW):
		Engine.set_meta(META_PREV_WINDOW, [size, DisplayServer.window_get_position()])
	var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var target := Vector2i(mini(STREAM_WINDOW_SIZE.x, screen.size.x), mini(STREAM_WINDOW_SIZE.y, screen.size.y))
	DisplayServer.window_set_size(target)
	DisplayServer.window_set_position(screen.position + (screen.size - target) / 2)


static func _close_stream_window() -> void:
	if not Engine.has_meta(META_PREV_WINDOW):
		return
	var prev: Array = Engine.get_meta(META_PREV_WINDOW)
	Engine.remove_meta(META_PREV_WINDOW)
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_size(prev[0])
		DisplayServer.window_set_position(prev[1])


# Narrow view (a phone): follow the knight sideways inside the shaft, as the campaign does.
# Wide view (a stream window): the whole shaft fits, so pin the camera on the shaft's centre —
# only the height moves, and nothing ever scrolls sideways under the viewer. Zoomed in until the shaft
# no longer fits, it follows the knight sideways, but never past the walls.
func _fit_camera() -> void:
	if _camera == null:
		return
	var vw := get_viewport().get_visible_rect().size.x
	if vw >= 240.0:
		var spare := maxf(0.0, (RageTower.SHAFT_W + 2.0 * ZOOM_WALL - minf(vw, RageHud.SHAFT_VIEW_W) / _player.view_zoom) * 0.5)
		_player.camera_span = Vector2(RageTower.CENTER_X - spare, RageTower.CENTER_X + spare)
		_camera.limit_left = -100000
		_camera.limit_right = 100000
	else:
		_player.camera_span = Vector2(-INF, INF)
		_camera.limit_left = -16
		_camera.limit_right = 224
	# The narrator's quotes are written on the back wall: between the tower's walls, which would hide the ends.
	var quote := get_node_or_null("QuoteDisplay/QuoteLabel") as Label
	if quote != null:
		var margin := maxf(10.0, floorf((vw - RageTower.SHAFT_W) * 0.5) + 6.0)
		quote.offset_left = margin
		quote.offset_right = -margin


# THE MOUSE WHEEL zooms the tower between the side panels (owner, 2026-12-19). Only the picture: the fling ignores it
# (Player._raw_pull). Each notch makes a game pixel one whole screen pixel bigger, so the art stays sharp.
const ZOOM_MAX := 2.0
const ZOOM_WALL := 8.0      # px of wall still seen beside the shaft when the view follows the knight sideways
const ZOOM_SPEED := 14.0
static var _zoom_to := 1.0  # kept through restarts, back to 1 when the game closes

func _unhandled_input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if wheel == null or not wheel.pressed or not wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return
	var notch := 1.0 / maxf(1.0, roundf(get_viewport().get_final_transform().get_scale().x))
	var way := 1.0 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
	_zoom_to = clampf(snappedf(_zoom_to, notch) + way * notch, 1.0, ZOOM_MAX)
	get_viewport().set_input_as_handled()


func _glide_zoom(delta: float) -> void:
	if _player.view_zoom == _zoom_to:
		return
	var z := lerpf(_player.view_zoom, _zoom_to, 1.0 - exp(-ZOOM_SPEED * delta))
	_player.view_zoom = _zoom_to if absf(z - _zoom_to) < 0.002 else z
	_fit_camera()
	_fit_wall()


# --- building ------------------------------------------------------------------------------

func _spawn_player(run: Dictionary) -> void:
	_player = PLAYER_SCENE.instantiate() as TowerPlayer
	_player.sling_power = SLING_POWER
	_player.refill_needs_floor = true
	_player.plain_arcs = true      # every fling a plain arc (no sideways slowdown on weak flings)
	_player.exact_launch = true    # a fling replaces your motion: a mover's drift never bends it
	_player.fling_needs_footing = true   # a fling needs a floor under you (or a ring)
	_player.stick_landing = RageLab.stick_landing if RageLab.active else RageTower.STICK_LANDING   # a landing stops where it touches down
	# Physics steps 60 times a second; on a 120/144 Hz screen the knight would judder. Draw it (and
	# the camera, made top-level so it follows the smoothed knight) between physics steps.
	_player.smooth_visuals = true
	_player.position = run.get("pos", _spawn_point())
	_player.linear_velocity = run.get("vel", Vector2.ZERO)
	_camera = Camera2D.new()
	_camera.name = "Camera2D"
	_camera.limit_bottom = 48
	_camera.limit_top = -10000000
	_camera.limit_smoothed = true
	_camera.position_smoothing_enabled = true
	_camera.top_level = true
	_player.add_child(_camera)
	var traj := Line2D.new()
	traj.name = "TrajectoryLine"
	traj.z_index = 1
	traj.width = 12.0
	traj.default_color = Color(0.92, 0.27, 0.19)
	_player.add_child(traj)
	var band := Line2D.new()
	band.name = "RubberBand"
	band.z_index = 1
	band.width = 2.0
	band.joint_mode = Line2D.LINE_JOINT_ROUND
	band.begin_cap_mode = Line2D.LINE_CAP_ROUND
	band.end_cap_mode = Line2D.LINE_CAP_ROUND
	_player.add_child(band)
	add_child(_player)
	# 8 contacts, not the 4 player.gd sets in _ready: measured, a knight lying against the shaft wall had
	# all 4 slots taken by the wall (boundary + tiles), so the step under it was never seen
	_player.max_contacts_reported = 8
	_player.snap_visuals()   # spawned / restored: no smoothing in from the origin
	_restore_rings(run.get("rings", []))
	if run.has("charges"):
		_player.set_charges(int(run.charges))   # a quit never refills a fling
	_player.view_zoom = _zoom_to
	_fit_camera()
	_camera.global_position = Vector2(clampf(_player.global_position.x, _player.camera_span.x, _player.camera_span.y), _player.global_position.y)
	_camera.reset_smoothing()
	_player.hard_land.connect(_on_hard_land)


# On the floor, on the side AWAY from the first platform (spawning under it would overlap it).
func _spawn_point() -> Vector2:
	var first_x: float = _specs[0].x if not _specs.is_empty() else 0.0
	var x := 32.0 if first_x > RageTower.SHAFT_W * 0.5 else RageTower.SHAFT_W - 32.0
	return Vector2(x, SPAWN_Y)


# Moving platforms and trapdoors go back to exactly where they were when the climb was saved.
# Without this every mover restarts its patrol on load, and a knight saved standing on one comes
# back standing on air.
func _restore_platforms(states: Array) -> void:
	if states.size() != _platforms.size():
		return
	for i in _platforms.size():
		if _platforms[i] != null:
			_platforms[i].restore_state(float(states[i]))


# The fuel dots above the knight: only along dry steps. Elsewhere every step gives the fling back, so the 3 a gold
# floor fills mean nothing (owner, 2026-12-18: the dots on an early gold floor read as a power-up).
func _update_pips(height_m: int) -> void:
	if _pips == null:
		_pips = RagePips.new()
		add_child(_pips)
	_pips.visible = _dry_spans.any(func(span: Array) -> bool: return height_m >= span[0] and height_m <= span[1])
	if _pips.visible:
		_pips.global_position = _player.visual_transform().origin + Vector2(0.0, -26.0)
		_pips.show_count(_player.charges())


# Spent sky anchors come back spent (a quit never re-arms a ring).
func _restore_rings(indices: Array) -> void:
	if indices.is_empty():
		return
	var want := {}
	for v in indices:
		want[int(v)] = true
	var rings: Array = []
	for a in get_tree().get_nodes_in_group(&"anchor"):
		if want.has((a as RageAnchor).spec_index):
			rings.append(a)
	_player.restore_spent_anchors(rings)


func _platform_states() -> Array:
	var out: Array = []
	for p in _platforms:
		out.append(p.state() if p != null else 0.0)
	return out


# The brick wall + sky colour, rendered at design resolution (a full-screen shader at phone
# resolution is the golden rule's known trap; PixelBackdrop is the project's answer to it).
func _build_backdrop() -> void:
	var layer := CanvasLayer.new()
	layer.name = "BackgroundLayer"
	layer.layer = -10
	add_child(layer)
	var sky := ColorRect.new()
	sky.name = "Sky"
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY_SHADER
	_sky_mat.set_shader_parameter("cloud_density", 0.0)
	_sky_mat.set_shader_parameter("sky_opacity", 1.0)
	_sky_mat.set_shader_parameter("cloud_scale", 25.0)
	sky.material = _sky_mat
	layer.add_child(sky)
	var host := Node.new()
	host.name = "PixelBackdrop"
	host.set_script(BACKDROP_SCRIPT)
	var paths: Array[NodePath] = [NodePath("../Sky")]
	host.set("wrap_paths", paths)
	layer.add_child(host)


# A wide window gets more bricks, not wider ones.
func _fit_wall() -> void:
	_sky_mat.set_shader_parameter("fill", get_viewport().get_visible_rect().size / Vector2(180.0, 320.0) / _player.view_zoom)


# The narrator: quote_display.gd reacts to the player's hard_land on its own.
func _add_quotes() -> void:
	var quotes := CanvasLayer.new()
	quotes.name = "QuoteDisplay"
	quotes.layer = RageHud.WRITING_LAYER
	var label := Label.new()
	label.name = "QuoteLabel"
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_left = 10.0
	label.offset_right = -10.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	quotes.add_child(label)
	quotes.set_script(QUOTE_SCRIPT)
	add_child(quotes)


# --- play ----------------------------------------------------------------------------------

func _height_m() -> int:
	if _player == null:
		return 0
	# +SINK_TOLERANCE: a resting body sinks a fraction of a pixel into what it stands on; without
	# the tolerance, standing on row r reads as r - 1.
	return maxi(0, int(floorf((SINK_TOLERANCE - _feet_y()) / RageTower.TILE)))


# The bottom of the knight's BOX, whatever way up it rests: since sticky landing a knight can rest on its
# side or upside down, and the box centre then sits beside or below the origin (measured: a knight on its
# side on the 153 m catch floor read 154 m). A square box's lowest edge is always centre + BOX_HALF.
func _feet_y() -> float:
	return (_player.global_transform * Vector2(0.0, -BOX_CENTRE_ABOVE_ORIGIN)).y + BOX_HALF


func _section_of(height_m: int) -> int:
	var s := 0
	for i in _section_rows.size():
		if _section_rows[i] >= 0 and height_m >= _section_rows[i]:
			s = i
	return s


func _banner_text(s: int) -> String:
	return "%d / %d\n%s" % [s + 1, RageTower.SECTIONS.size(), RageTower.SECTIONS[s].name]


# The section's RULE, shown under its banner: every rule is told, not left to be discovered by
# falling (research: players accept failure when they know the rules and feel responsible — Juul).
func _banner_rule(s: int) -> String:
	return RageTower.SECTIONS[s].get("rule", "")


func _on_hard_land(fall_px: float) -> void:
	if _won:
		return
	_falls += 1
	_biggest_fall = maxf(_biggest_fall, fall_px)
	if fall_px > float(_records.biggest_fall):
		_records.biggest_fall = fall_px
	_hud.stamp_fall(roundi(fall_px / RageTower.TILE))
	if _lab_log != null:
		var to_m := _height_m()
		_lab_log.fall(_section_of(to_m + roundi(fall_px / RageTower.TILE)), to_m + roundi(fall_px / RageTower.TILE), to_m, _player.global_position.x)
	_save()


func _on_summit() -> void:
	if _won:
		return
	_won = true
	_records.clears = int(_records.clears) + 1
	var best: float = _records.best_time
	var new_best := best < 0.0 or _time < best
	if new_best:
		_records.best_time = _time
	RageSave.save_records(_records)
	RageSave.clear_run()
	RageArcade.juice.flash_screen(Color(1, 0.9, 0.5, 0.5), 0.5)
	var lines := PackedStringArray([
		"Time  %s%s" % [RageHud.format_time(_time), "  NEW BEST" if new_best else ""],
		"Falls  %d" % _falls,
		"Biggest fall  %d m" % roundi(_biggest_fall / RageTower.TILE),
	])
	if not new_best:
		lines.append("Best  %s" % RageHud.format_time(_records.best_time))
	_hud.show_victory("\n".join(lines))


func _pause() -> void:
	if _won:
		return
	_save()
	_set_paused(true)
	var stats := "%s  |  %d m\nFalls %d  |  biggest %d m" % [
		RageHud.format_time(_time), _height_m(), _falls, roundi(_biggest_fall / RageTower.TILE)]
	_hud.show_pause(stats)


func _resume() -> void:
	_hud.hide_panels()
	_set_paused(false)
	_last_tick_usec = Time.get_ticks_usec()   # the pause is not climbing time


# The tower's own pause. Hosted, only the tower stops: the host's world has its own pause.
func _set_paused(on: bool) -> void:
	if host != null:
		host.hold(on)
	else:
		get_tree().paused = on


func _restart() -> void:
	RageSave.clear_run()
	RageSave.save_records(_records)
	_won = true   # nothing more to save from this climb
	if host != null:
		host.rebuild.call_deferred()
		return
	get_tree().paused = false
	get_tree().reload_current_scene()


func _to_menu() -> void:
	_save()
	if host != null:
		host.to_menu.call_deferred()
		return
	if _lab_log != null:
		_lab_log.write()
	RageLab.end()
	get_tree().paused = false
	_close_stream_window()
	RageArcade.absent.change_scene(MENU_SCENE)


func _save() -> void:
	if _player == null or not is_instance_valid(_player):
		return
	RageSave.save_records(_records)
	if _won:
		return
	_last_saved_pos = _player.global_position
	RageSave.save_run({
		"pos": _player.global_position,
		"vel": _player.linear_velocity,
		"time": _time,
		"falls": _falls,
		"biggest_fall": _biggest_fall,
		"section": _section,
		"plats": _platform_states(),
		"rings": _player.spent_anchor_indices(),
		"charges": _lab_prev_charges,
		"wind_t": _wind_t,
		"wind_push": _wind_push,
	})


# --- THE PLAYABLE LAB (RageLab, RageLabPanel; development builds only) ---------------------------
const LAB_KEYS := "F2  lab panel    PgUp / PgDn  next / previous section    Home  this section's start    F5  new random layout    F1  hide this line"
var _lab_log: RageLabLog = null
var _lab_panel: RageLabPanel = null


func _lab_setup() -> void:
	_lab_log = RageLabLog.new(RageLab.label())
	_hud.set_lab(RageLab.label(), LAB_KEYS)
	_lab_panel = RageLabPanel.new(self)
	add_child(_lab_panel)
	if RageLab.start_section >= 0:
		lab_jump(RageLab.start_section)


func _input(event: InputEvent) -> void:
	# (_input, not _unhandled_input: a focused HUD button can swallow PgUp/PgDn before they arrive)
	if not RageLab.active or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if _lab_panel.is_open():
		return   # (F2 belongs to the panel: it runs while the climb is paused)
	var here := _section_of(_height_m())
	match event.keycode:
		KEY_PAGEUP:
			lab_jump(_lab_next_section(here, 1))
		KEY_PAGEDOWN:
			lab_jump(_lab_next_section(here, -1))
		KEY_HOME:
			lab_jump(here)
		KEY_F5:
			RageLab.tower_seed = randi() % 100000
			RageLab.save_setup()
			lab_rebuild()
		KEY_F1:
			_hud.toggle_lab_keys()
		_:
			return
	get_viewport().set_input_as_handled()


# Each physics frame: unlimited flings and the per-fling log. Called only in the lab.
# (The orange fling trail was removed 2026-12-02 at the owner's request: it served no measurement.)
func _lab_tick(launched: bool) -> void:
	if RageLab.infinite and _player.charges() < 1:
		_player.set_charges(1)
	_lab_track_shot(launched)


# EVERY FLING for RageLabLog.shot: where it left from, the launch velocity (the drag, exactly), how long the
# drag was held, and where the knight came to rest. Read from outside the knight (player.gd untouched).
var _lab_shot: Dictionary = {}
var _lab_aim_t0 := -1.0        # when the current drag began (-1 = no drag)
var _lab_prev := Vector3.ZERO  # last frame's x, feet row, standing (the launch frame has already moved)
var _lab_shots := 0
var _lab_frame := 0           # physics frames (aim time in game time, exact even when the game runs fast)
var _lab_prev_charges := 0


func _lab_track_shot(launched: bool) -> void:
	_lab_frame += 1
	var dragging: bool = _player.is_dragging
	if dragging and _lab_aim_t0 < 0.0:
		_lab_aim_t0 = _lab_frame
	var row := -_feet_y() / RageTower.TILE
	if launched:
		if not _lab_shot.is_empty():
			_lab_end_shot(false)   # launched again before resting (a ring, or mid-air): the last one never settled
		_lab_shots += 1
		_lab_shot = {"n": _lab_shots, "t": _time, "section": _section_of(_height_m()),
			"wind": roundi(_wind_push / RageTower.WIND_UNIT), "charges": _lab_prev_charges,
			"from_x": _lab_prev.x, "from_row": _lab_prev.y, "from_air": _lab_prev.z < 0.5,
			"aim_s": (_lab_frame - _lab_aim_t0) / 60.0 if _lab_aim_t0 >= 0.0 else -1.0, "v": Vector2.ZERO, "frames": 0}
		_lab_aim_t0 = -1.0
	elif not dragging and _lab_aim_t0 >= 0.0 and _player.is_standing():
		_lab_aim_t0 = -1.0   # a drag let go without a fling (too short)
	if not _lab_shot.is_empty():
		_lab_shot.frames += 1
		if _lab_shot.frames == 1:
			_lab_shot.v = _player.linear_velocity   # the impulse lands on the next physics step
		elif _lab_shot.frames > 12 and _player.is_standing() and _player.linear_velocity.length() < 5.0:
			_lab_end_shot(true)
		elif _lab_shot.frames > 60 * 30:
			_lab_end_shot(false)
	_lab_prev = Vector3(_player.global_position.x, row, 1.0 if _player.is_standing() else 0.0)
	_lab_prev_charges = _player.charges()


func _lab_end_shot(settled: bool) -> void:
	_lab_shot.land_x = _player.global_position.x
	_lab_shot.land_row = -_feet_y() / RageTower.TILE
	_lab_shot.land_section = _section_of(_height_m())
	_lab_shot.flight_s = _lab_shot.frames / 60.0
	_lab_shot.settled = settled
	if _lab_log != null:
		_lab_log.shot(_lab_shot)
	_lab_shot = {}


# The sections this lab tower has (a lab tower skips the others).
func lab_built_sections() -> Array:
	var built := {}
	for p in _specs:
		if p.role != "net" and not p.get("summit", false):
			built[int(p.section)] = true
	var out := built.keys()
	out.sort()
	return out


# The next built section above (dir 1) or below (-1) section s; s itself when there is none.
func _lab_next_section(s: int, dir: int) -> int:
	var built := lab_built_sections()
	var k := s + dir
	while k >= 0 and k < RageTower.SECTIONS.size():
		if built.has(k):
			return k
		k += dir
	return s


# Teleport to section s's first step (its catch floor, if it has one), standing upright and still, with
# that step's charges — a playtest of one section in seconds.
func lab_jump(s: int) -> void:
	var target := -1
	for i in _specs.size():
		if int(_specs[i].section) == s and _specs[i].role != "net":
			target = i
			break
	if target < 0 or _player == null:
		return
	var p: Dictionary = _specs[target]
	_player.release_anchor()
	_player.global_transform = Transform2D(0.0, Vector2(float(p.x), -float(p.row) * RageTower.TILE + 4.7))
	_player.linear_velocity = Vector2.ZERO
	_player.angular_velocity = 0.0
	_player.set_charges(TowerPlayer.FUEL_CHARGES if (p.kind == RageTower.Kind.LEDGE or p.floor) else 1)
	_player.snap_visuals()
	_wind_push = 0.0
	_lab_shot = {}
	_lab_aim_t0 = -1.0
	if _lab_log != null:
		_lab_log.teleport(_time, s)
	_section = s
	_update_song()
	_hud.show_banner(_banner_text(s), _banner_rule(s))


# Rebuild the tower with the lab's current setup, staying in the section the knight is in (if built).
func lab_rebuild() -> void:
	RageLab.start_section = _section_of(_height_m())
	if _lab_log != null:
		_lab_log.write()
	RageLab.begin()   # the new sections / overrides go to RageTower
	RageSave.wipe()
	_won = true       # nothing more to save from this climb
	get_tree().paused = false
	get_tree().reload_current_scene()


func lab_apply_live() -> void:
	_player.stick_landing = RageLab.stick_landing


func lab_to_menu() -> void:
	_to_menu()


func lab_stats_text() -> String:
	var s := _section_of(_height_m())
	return "%s\n%s" % [RageTower.SECTIONS[s].name, _lab_log.section_line(s) if _lab_log != null else ""]
