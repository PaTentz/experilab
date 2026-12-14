extends Node
## Autoload "Settings": the things a player sets for their own hands, eyes and ears (pause
## menu > Settings). Each one is a SettingDef file (resources/settings/, in order in
## SettingDefs.LIST): its row, help text, default, range, and the Lab knobs it works on.
## Saved per player in user://settings.cfg (only what they picked: the rest keeps following
## the game's defaults, even when a later build changes them).
## Kept apart from the Lab's tuning: a setting goes ON TOP of a Lab knob (scales it, flips
## it...) whenever the Lab sets that knob (on_top), so tuning and personal comfort never
## fight, the Lab keeps its own number, and every setting has its Lab twin: the knob itself.

const PATH := "user://settings.cfg"
var path := PATH   ## where they're saved (tests point it at a throwaway file)

## What a setting does beyond its Lab knobs (for one that can't work on a knob): id -> method
## name. None now: the overall volume is Sound > master_volume.
const HOOKS := {}

var values := {}
var _save_file := true
var _saved_keys := {}   ## ids the player has set (from the file, or this session)
var _knobs := {}        ## "Section/knob" -> true: some setting works on it (the Lab asks on_top only for these)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_save_file = not OS.get_cmdline_user_args().has("--lab-defaults")
	if _save_file:
		_carry_over_old_name()
	for d in SettingDefs.LIST:
		values[d.id] = d.start_value()
		for t: String in d.targets:
			_knobs[t] = true
	if _save_file:
		_read()
	for d in SettingDefs.LIST:   # (the Lab started before us: put every setting on its knobs now)
		_push(d)


## What the player picked, from the file (the rest keeps the defaults).
func _read() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		for d in SettingDefs.LIST:
			if cfg.has_section_key("settings", d.id):
				values[d.id] = _typed(d, cfg.get_value("settings", d.id))
				_saved_keys[d.id] = true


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


## A setting's value. A PICK setting nobody picked yet shows what the Lab has (that's what's on).
func get_value(id: String) -> Variant:
	var d := SettingDefs.by_id(id)
	if d != null and d.how == SettingDef.How.PICK and not _saved_keys.has(id) and not d.targets.is_empty():
		var t := d.targets[0].split("/")
		var lab: Variant = Lab.lab_value(t[0], t[1])
		if lab != null:
			return _typed(d, d.choice_of(lab) if d.kind == SettingDef.Kind.CHOICE else lab)
	return values.get(id)


func set_value(id: String, v: Variant) -> void:
	var d := SettingDefs.by_id(id)
	if d == null:
		return
	values[id] = _typed(d, v)
	_saved_keys[id] = true
	_push(d)
	_write(id, true)


## Has the player set this one (PICK settings follow the Lab until then)?
func picked(id: String) -> bool:
	return _saved_keys.has(id)


## (Lab) Its value for this knob with every setting on it put on top. `lab`: the Lab's own.
func on_top(section: String, knob: String, lab: Variant) -> Variant:
	if not _knobs.has(section + "/" + knob):
		return lab
	for d in SettingDefs.on_knob(section, knob):
		lab = d.combine(lab, values[d.id], _saved_keys.has(d.id))
	return lab


## (Lab) Does some setting work on this knob?
func works_on(section: String, knob: String) -> bool:
	return _knobs.has(section + "/" + knob)


## The setting onto its knobs (the Lab sets each again, this setting on top) and its hook.
func _push(d: SettingDef) -> void:
	for t: String in d.targets:
		var p := t.split("/")
		Lab.reapply(p[0], p[1])
	if HOOKS.has(d.id):
		call(HOOKS[d.id])


## Save only what the player picked (one key at a time): anything they never touched keeps
## following the game's default, even when that default changes in a later build.
func _write(id: String, keep: bool) -> void:
	if not _save_file:
		return
	# (Written a moment later, all at once: a slider being dragged changes it many times a
	# second, and Defaults changes them all.)
	_pending[id] = keep
	if not _flush_queued and is_inside_tree():
		_flush_queued = true
		get_tree().create_timer(0.3, true, false, true).timeout.connect(_flush)


var _pending := {}         # setting id -> keep it (false: back to the default) not written yet
var _flush_queued := false


func _flush() -> void:
	_flush_queued = false
	if _pending.is_empty():
		return
	var cfg := ConfigFile.new()
	cfg.load(path)
	for id: String in _pending:
		if _pending[id]:
			cfg.set_value("settings", id, values[id])
		elif cfg.has_section_key("settings", id):
			cfg.erase_section_key("settings", id)
	_pending.clear()
	cfg.save(path)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_PREDELETE:   # (quitting right after a change: still saved)
		_flush()


## A setting's default (fullscreen: on in the exported game, off when run from the editor).
func default_of(id: String) -> Variant:
	var d := SettingDefs.by_id(id)
	return d.start_value() if d != null else null


## Back to defaults: each follows the game's default again (a PICK one: the Lab again). The
## ones marked reset_keeps (sound) stay as the player left them.
func reset() -> void:
	for d in SettingDefs.LIST:
		if d.reset_keeps:
			continue
		values[d.id] = d.start_value()
		_saved_keys.erase(d.id)
		_write(d.id, false)
		_push(d)


static func _typed(d: SettingDef, v: Variant) -> Variant:
	match d.kind:
		SettingDef.Kind.SWITCH:
			return bool(v)
		SettingDef.Kind.CHOICE:
			return int(v)
	return float(v)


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
			if cfg.load(path) == OK:
				_wheel = cfg.get_value("loadout", "wheel", [])
	return _wheel.duplicate()


func set_wheel(slots: Array) -> void:
	_wheel = slots.duplicate()
	_wheel_loaded = true
	if not _save_file:
		return
	var cfg := ConfigFile.new()
	cfg.load(path)
	if slots.is_empty():
		if cfg.has_section_key("loadout", "wheel"):
			cfg.erase_section_key("loadout", "wheel")
	else:
		cfg.set_value("loadout", "wheel", slots)
	cfg.save(path)


## The window follows the Lab's Engine "fullscreen" knob, which the fullscreen setting flips
## (the knob's setter calls this). No real window in tests, or when the editor's game tab owns it.
func apply_window() -> void:
	if DisplayServer.get_name() == "headless" or (Engine.has_method("is_embedded_in_editor") and Engine.call("is_embedded_in_editor")):
		return
	var mode := DisplayServer.window_get_mode()
	var full := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	var want := wants_fullscreen()
	if want and not full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not want and full:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func wants_fullscreen() -> bool:
	if Lab._engine_settings != null:
		return bool(Lab._engine_settings.get("fullscreen"))   # (the Lab's knob, this setting on top)
	return on_top("Engine", "fullscreen", bool((Lab._overrides.get("Engine", {}) as Dictionary).get("fullscreen", false)))


## Things you keep that aren't knobs (your loadout's slots and items): saved under [kept],
## apart from the settings above; Defaults doesn't touch them.
var _kept := {}


func get_kept(key: String, fallback: Variant) -> Variant:
	if _kept.has(key):
		return _kept[key]
	var v: Variant = fallback
	if _save_file:
		var cfg := ConfigFile.new()
		if cfg.load(path) == OK:
			v = cfg.get_value("kept", key, fallback)
	_kept[key] = v
	return v


func keep(key: String, value: Variant) -> void:
	_kept[key] = value
	if not _save_file:
		return
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value("kept", key, value)
	cfg.save(path)
