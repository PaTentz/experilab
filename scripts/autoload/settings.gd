extends Node
## Autoload "Settings": the few things a player sets for their own hands and ears
## (pause menu > Settings). Saved per player in user://settings.cfg, applied on
## every scene load. Kept apart from the Lab: these scale the Lab's values instead
## of replacing them, so tuning and personal comfort never fight.

const PATH := "user://settings.cfg"
const DEFAULT_FOV := 95.0   ## the camera's base_fov default: "field of view" shifts from it

## name -> [default, min, max, step]  (bools: [default])
const SPEC := {
	"mouse_sensitivity": [1.0, 0.2, 3.0, 0.05],
	"ads_sensitivity": [1.0, 0.3, 2.0, 0.05],
	"invert_y": [false],
	"stick_sensitivity": [1.0, 0.2, 3.0, 0.05],   # controller look
	"invert_stick": [false],
	"aim_assist": [1.0, 0.0, 1.0, 0.05],   # controller only
	"field_of_view": [DEFAULT_FOV, 70.0, 120.0, 1.0],
	"sound": [true],
	"volume": [0.5, 0.0, 1.0, 0.05],   # a first start: half
	"music_volume": [1.0, 0.0, 1.0, 0.05],   # on top of volume (the Lab's Music volume sets the mix)
	"fullscreen": [false],   # (exported builds: true, see default_of)
	"controller_layout": [0, 0, 2, 1],   # Pad.LAYOUTS: standard / shooter classic / wheel on L1 (until picked, the Lab's Controller layout decides)
	"sky_detail": [2, 0, 2, 1],   # Skies.detail: plain / light / full (until picked, the Lab's Sky detail decides)
	"attack_warnings": [true],   # off-screen attack warnings in fights (the Lab's FightUI "warnings" must be on too)
	"hud_always_show": [false],   # the HUD never fades parts (the Lab's HUD always_show does the same)
	"crosshair_ring": [true],   # health + dash round the crosshair (the Lab's HUD crosshair_ring must be on too)
}

var values := {}
var _player: Player
var _save_file := true
var _saved_keys := {}   ## keys the player set this session (the file may not exist yet)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_save_file = not OS.get_cmdline_user_args().has("--lab-defaults")
	if _save_file:
		_carry_over_old_name()
	for k: String in SPEC:
		values[k] = default_of(k)
	if _save_file:
		var cfg := ConfigFile.new()
		if cfg.load(PATH) == OK:
			for k: String in SPEC:
				values[k] = cfg.get_value("settings", k, values[k])
	# Sound defaults to whatever the game ships with, until the player picks.
	if not _has_saved("sound"):
		values["sound"] = Sfx.enabled
	_apply_global()


## The game used to be called "Hostless", and Godot keeps save data per game name. The first
## time EXPERILAB starts, copy your settings and best times across (never overwrites).
func _carry_over_old_name() -> void:
	var here := OS.get_user_data_dir()
	var old := here.get_base_dir().path_join("Hostless")
	if here.get_file() == "Hostless" or not DirAccess.dir_exists_absolute(old):
		return
	for f: String in ["settings.cfg", "best_times.json"]:
		var from := old.path_join(f)
		var to := here.path_join(f)
		if FileAccess.file_exists(from) and not FileAccess.file_exists(to):
			DirAccess.copy_absolute(from, to)


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		_player = Players.local()
		if _player != null:
			_apply_player()


func get_value(key: String) -> Variant:
	return values.get(key)


func set_value(key: String, v: Variant) -> void:
	if not SPEC.has(key):
		return
	values[key] = v
	_saved_keys[key] = true
	_apply_global()
	_apply_player()
	_write(key, true)


## Save only what the player picked (one key at a time): anything they never touched keeps
## following the game's default, even when that default changes in a later build.
func _write(key: String, keep: bool) -> void:
	if not _save_file:
		return
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	if keep:
		cfg.set_value("settings", key, values[key])
	elif cfg.has_section_key("settings", key):
		cfg.erase_section_key("settings", key)
	cfg.save(PATH)


## A setting's default. Fullscreen: on in the exported game (friends), off when run from
## the editor (dev runs stay in a window).
func default_of(key: String) -> Variant:
	if key == "fullscreen":
		return OS.has_feature("template")
	return SPEC[key][0]


## Your weapon wheel arrangement (pause menu > Loadout): weapon id per slot, 8 a page, -1 =
## empty. Empty = never arranged (the wheel uses its default). Saved apart from the settings
## above (it's a list, not a knob); Defaults doesn't touch it, the Loadout page has its own reset.
var _wheel: Array = []
var _wheel_loaded := false


func get_wheel() -> Array:
	if not _wheel_loaded:
		_wheel_loaded = true
		if _save_file:
			var cfg := ConfigFile.new()
			if cfg.load(PATH) == OK:
				_wheel = cfg.get_value("loadout", "wheel", [])
	return _wheel.duplicate()


func set_wheel(slots: Array) -> void:
	_wheel = slots.duplicate()
	_wheel_loaded = true
	if not _save_file:
		return
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	if slots.is_empty():
		if cfg.has_section_key("loadout", "wheel"):
			cfg.erase_section_key("loadout", "wheel")
	else:
		cfg.set_value("loadout", "wheel", slots)
	cfg.save(PATH)


## Back to defaults (sound keeps the player's pick): reset settings follow the defaults again.
func reset() -> void:
	for k: String in SPEC:
		if k != "sound":
			values[k] = default_of(k)
			_saved_keys.erase(k)
			_write(k, false)
	# The layout goes back to whatever the Lab says (its Controller section, default standard).
	Pad.layout = int((Lab._overrides.get("Controller", {}) as Dictionary).get("layout", 0))
	_apply_global()
	_apply_player()


func _has_saved(key: String) -> bool:
	if _saved_keys.has(key):
		return true
	if not _save_file:
		return false
	var cfg := ConfigFile.new()
	return cfg.load(PATH) == OK and cfg.has_section_key("settings", key)


func _apply_global() -> void:
	if _has_saved("sky_detail"):
		Skies.detail = int(values["sky_detail"])
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(values["volume"]), 0.0001)))
	if _has_saved("sound"):
		Sfx.enabled = bool(values["sound"])
	apply_window()


## Fullscreen = the Lab's Engine "fullscreen" knob, flipped by this setting.
func wants_fullscreen() -> bool:
	return _lab_fullscreen() != bool(values.get("fullscreen", false))


func apply_window() -> void:
	if DisplayServer.get_name() == "headless" or (Engine.has_method("is_embedded_in_editor") and Engine.call("is_embedded_in_editor")):
		return   # no real window (tests), or the editor's game tab owns it
	var mode := DisplayServer.window_get_mode()
	var full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if wants_fullscreen() and not full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not wants_fullscreen() and full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _lab_fullscreen() -> bool:
	if Lab._engine_settings != null:
		return bool(Lab._engine_settings.get("fullscreen"))
	# Not bound yet (main menu): read the Lab's saved tuning directly.
	return bool((Lab._overrides.get("Engine", {}) as Dictionary).get("fullscreen", false))


func _apply_player() -> void:
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	_player.sensitivity_scale = float(values["mouse_sensitivity"])
	_player.ads_sensitivity_scale = float(values["ads_sensitivity"])
	_player.invert_y_setting = bool(values["invert_y"])
	Pad.sens_scale = float(values["stick_sensitivity"])
	Pad.invert_setting = bool(values["invert_stick"])
	Pad.assist_scale = float(values["aim_assist"])
	if _has_saved("controller_layout") and Pad.layout != int(values["controller_layout"]):
		Pad.layout = int(values["controller_layout"])
	var cam: CameraRig = _player.camera
	if cam != null:
		cam.fov_offset = float(values["field_of_view"]) - DEFAULT_FOV
