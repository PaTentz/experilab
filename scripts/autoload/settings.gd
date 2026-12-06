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
	"field_of_view": [DEFAULT_FOV, 70.0, 120.0, 1.0],
	"sound": [false],
	"volume": [0.8, 0.0, 1.0, 0.05],
}

var values := {}
var _player: Node
var _save_file := true
var _saved_keys := {}   ## keys the player set this session (the file may not exist yet)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_save_file = not OS.get_cmdline_user_args().has("--lab-defaults")
	if _save_file:
		_carry_over_old_name()
	for k: String in SPEC:
		values[k] = SPEC[k][0]
	if _save_file:
		var cfg := ConfigFile.new()
		if cfg.load(PATH) == OK:
			for k: String in SPEC:
				values[k] = cfg.get_value("settings", k, values[k])
	# Sound defaults to whatever the game ships with, until the player picks.
	if not _has_saved("sound"):
		values["sound"] = bool(get_node("/root/Sfx").get("enabled"))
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
		_player = get_tree().get_first_node_in_group("player")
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
	if _save_file:
		var cfg := ConfigFile.new()
		for k: String in values:
			if k != "sound" or _has_saved("sound"):   # sound stays the game's default until picked
				cfg.set_value("settings", k, values[k])
		cfg.save(PATH)


## Back to defaults (sound keeps the game's own default).
func reset() -> void:
	for k: String in SPEC:
		if k != "sound":
			set_value(k, SPEC[k][0])


func _has_saved(key: String) -> bool:
	if _saved_keys.has(key):
		return true
	if not _save_file:
		return false
	var cfg := ConfigFile.new()
	return cfg.load(PATH) == OK and cfg.has_section_key("settings", key)


func _apply_global() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(values["volume"]), 0.0001)))
	var sfx := get_node_or_null("/root/Sfx")
	if sfx != null and _has_saved("sound"):
		sfx.set("enabled", bool(values["sound"]))


func _apply_player() -> void:
	if not is_instance_valid(_player) or not _player.is_inside_tree():
		return
	_player.set("sensitivity_scale", float(values["mouse_sensitivity"]))
	_player.set("ads_sensitivity_scale", float(values["ads_sensitivity"]))
	_player.set("invert_y_setting", bool(values["invert_y"]))
	var cam: Node = _player.get("camera")
	if cam != null:
		cam.set("fov_offset", float(values["field_of_view"]) - DEFAULT_FOV)
