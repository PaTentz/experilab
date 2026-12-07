extends Node
## Dev commands for the Limbo Console addon (open with the ` key, type `help`).
## Child of the Lab autoload; every tuning command goes through the Lab, so
## changes show in the F1 window and are saved to lab/active.json like any other.
##
##   set weapon damage 40        get player run_speed       reset [section]
##   tweaks                      preset_save fast           preset_load fast
##   timescale 0.3               respawn                    kill_all
##   sprint on                   viz shots on / viz all off  lab

const VIZ := {
	"shots": "show_shots", "velocity": "show_velocity", "walls": "show_wall_probes",
	"hitboxes": "show_hitboxes", "ground": "show_ground_normal",
}

var _console: Node


func _ready() -> void:
	_register.call_deferred()   # LimboConsole autoload is registered after the Lab


func _lab() -> Node:
	return get_parent()


func _register() -> void:
	_console = get_node_or_null("/root/LimboConsole")
	if _console == null:
		return
	_console.toggled.connect(func(shown: bool) -> void: _lab().set_console_open(shown))
	var cmds := [
		[cmd_set, "set", "Change a setting: set <section> <property> <value>  (e.g. set weapon damage 40)"],
		[cmd_get, "get", "Show a setting: get <section> <property>"],
		[cmd_reset, "reset", "Reset one section (or everything if none given) to defaults"],
		[cmd_tweaks, "tweaks", "List every setting that differs from the defaults"],
		[cmd_preset_save, "preset_save", "Save the current tweaks as a named preset"],
		[cmd_preset_load, "preset_load", "Load a named preset"],
		[cmd_timescale, "timescale", "Slow-mo / fast-forward the whole game (1 = normal)"],
		[cmd_respawn, "respawn", "Teleport the player back to spawn"],
		[cmd_kill_all, "kill_all", "Pop every enemy (boss included)"],
		[cmd_sprint, "sprint", "Sprint mode on/off (off = Shift dashes)"],
		[cmd_viz, "viz", "Debug overlay on/off: viz <shots|velocity|walls|hitboxes|ground|all> [on|off]"],
		[cmd_lab, "lab", "Open / close the Dev Lab window"],
		[cmd_god, "god", "Toggle invulnerability"],
		[cmd_turrets, "turrets", "Turrets on/off"],
		[cmd_boss, "boss", "Boss: boss <attack> forces an attack (tab lists them), boss on|off toggles its AI, boss hp <0-100> sets health %"],
		[cmd_restart, "restart", "Restart the run (same as Backspace)"],
		[cmd_mark, "mark", "Drop a marker in the run recording (same as F9): mark <what happened>"],
		[cmd_mode, "mode", "What to play: mode bonk | spindl | molto | gloop | pique | circuit | arena (restarts)"],
		[cmd_sound, "sound", "Play a sound effect: sound <name> (tab lists them)"],
		[cmd_progress, "progress", "Bosses beaten (opens PIQUE's door in CIRCUIT): progress | progress reset"],
		[cmd_stale, "stale", "Saved Lab values that match no setting anymore (renamed or removed)"],
		[cmd_stale_drop, "stale_drop", "Forget those stale saved values"],
	]
	for c: Array in cmds:
		_console.register_command(c[0], c[1], c[2])
	for cmd: String in ["set", "get"]:
		_console.add_argument_autocomplete_source(cmd, 0, _section_tokens)
		_console.add_argument_autocomplete_source(cmd, 1, _prop_tokens)
	_console.add_argument_autocomplete_source("reset", 0, _section_tokens)
	_console.add_argument_autocomplete_source("preset_load", 0, func() -> Array: return Array(_lab().preset_names()))
	_console.add_argument_autocomplete_source("viz", 0, func() -> Array: return VIZ.keys() + ["all"])
	_console.add_argument_autocomplete_source("viz", 1, func() -> Array: return ["on", "off"])
	_console.add_argument_autocomplete_source("sprint", 0, func() -> Array: return ["on", "off"])
	_console.add_argument_autocomplete_source("turrets", 0, func() -> Array: return ["on", "off"])
	_console.add_argument_autocomplete_source("boss", 0, func() -> Array: return _boss_tokens())
	_console.add_argument_autocomplete_source("mode", 0, func() -> Array: return ["bonk", "spindl", "molto", "gloop", "pique", "circuit", "arena"])
	_console.add_argument_autocomplete_source("sound", 0, func() -> Array: return (get_node("/root/Sfx").get("BANK") as Dictionary).keys())


# ---------------------------------------------------------------- helpers

func _out(text: String) -> void:
	if _console != null:
		_console.info(text)
	else:
		print(text)


func _err(text: String) -> void:
	if _console != null:
		_console.error(text)
	else:
		push_warning(text)


## Console-friendly section name: "Target Health" -> "target_health".
func _token(section: String) -> String:
	return section.to_lower().replace(" ", "_")


func _section_tokens() -> Array:
	return Array(_lab()._section_order).map(_token)


func _prop_tokens() -> Array:
	var names := {}
	for section: String in _lab()._section_order:
		for info: Dictionary in _lab()._sections[section]["props"]:
			if not (info["usage"] & PROPERTY_USAGE_GROUP):
				names[info["name"]] = true
	return names.keys()


func _find_section(token: String) -> String:
	for section: String in _lab()._section_order:
		if _token(section) == _token(token):
			return section
	_err("No section '%s'. Sections: %s" % [token, ", ".join(_section_tokens())])
	return ""


func _parse(text: String, type: int) -> Variant:
	match type:
		TYPE_BOOL:
			var t := text.to_lower()
			if t in ["on", "true", "1", "yes"]:
				return true
			if t in ["off", "false", "0", "no"]:
				return false
		TYPE_INT:
			if text.is_valid_int():
				return text.to_int()
		TYPE_FLOAT:
			if text.is_valid_float():
				return text.to_float()
		TYPE_COLOR:
			if Color.html_is_valid(text):
				return Color.html(text)
			var c := Color.from_string(text, Color(0, 0, 0, 0))
			if c.a > 0.0:
				return c
	return null


# ---------------------------------------------------------------- commands

func cmd_set(section: String, prop: String, value: String) -> void:
	var s := _find_section(section)
	if s.is_empty():
		return
	var info: Dictionary = _lab()._prop_info(s, prop)
	if info.is_empty():
		_err("'%s' has no setting '%s'" % [s, prop])
		return
	var v: Variant = _parse(value, info["type"])
	if v == null:
		_err("Can't read '%s' as %s" % [value, type_string(info["type"])])
		return
	_lab().set_value(s, prop, v)
	_out("%s/%s = %s" % [s, prop, str(_lab().current_value(s, prop))])


func cmd_get(section: String, prop: String) -> void:
	var s := _find_section(section)
	if s.is_empty():
		return
	if _lab()._prop_info(s, prop).is_empty():
		_err("'%s' has no setting '%s'" % [s, prop])
		return
	_out("%s/%s = %s   (default %s)" % [s, prop, str(_lab().current_value(s, prop)), str(_lab().default_value(s, prop))])


func cmd_reset(section: String = "") -> void:
	if section.is_empty():
		_lab().reset_all()
		_out("All settings back to defaults")
		return
	var s := _find_section(section)
	if not s.is_empty():
		_lab().reset_section(s)
		_out("%s back to defaults" % s)


func cmd_tweaks() -> void:
	var ov: Dictionary = _lab()._overrides
	if ov.is_empty():
		_out("No tweaks - everything is at defaults")
		return
	for section: String in ov:
		for prop: String in ov[section]:
			_out("%s/%s = %s" % [section, prop, str(ov[section][prop])])


func cmd_preset_save(preset_name: String) -> void:
	if _lab().save_preset(preset_name):
		_out("Saved preset '%s'" % preset_name)


func cmd_preset_load(preset_name: String) -> void:
	if _lab().load_preset(preset_name):
		_out("Loaded preset '%s'" % preset_name)
	else:
		_err("No preset '%s'. Presets: %s" % [preset_name, ", ".join(_lab().preset_names())])


func cmd_timescale(scale: float) -> void:
	_lab().set_value("FX", "world_time_scale", scale)
	_out("Time scale %.2f" % Engine.time_scale)


func cmd_respawn() -> void:
	var p := get_tree().get_first_node_in_group("player")
	if p != null:
		p.call("respawn")


func cmd_kill_all() -> void:
	var n := 0
	for t: Node in Combat.enemies(get_tree()):
		if Combat.is_alive(t):
			t.call("take_hit", 99999.0, Combat.center(t))
			n += 1
	_out("Popped %d targets" % n)


func cmd_sprint(state: String = "on") -> void:
	var on: Variant = _parse(state, TYPE_BOOL)
	if on == null:
		_err("Use: sprint on | sprint off")
		return
	_lab().set_value("Player", "sprint_mode", on)
	_out("Sprint mode %s (%s)" % ["ON" if on else "OFF", "Shift sprints, V dashes" if on else "Shift dashes"])


func cmd_viz(overlay: String, state: String = "on") -> void:
	var on: Variant = _parse(state, TYPE_BOOL)
	if on == null:
		_err("Use on or off")
		return
	if overlay == "all":
		for prop: String in VIZ.values():
			_lab().set_value("Debug", prop, on)
	elif VIZ.has(overlay):
		_lab().set_value("Debug", VIZ[overlay], on)
	else:
		_err("Unknown overlay '%s'. Try: %s, all" % [overlay, ", ".join(VIZ.keys())])
		return
	_out("viz %s %s" % [overlay, "on" if on else "off"])


func cmd_god() -> void:
	var on: bool = not bool(_lab().current_value("Player", "invulnerable"))
	_lab().set_value("Player", "invulnerable", on)
	_out("God mode %s" % ("ON" if on else "OFF"))


func cmd_turrets(state: String = "on") -> void:
	var on: Variant = _parse(state, TYPE_BOOL)
	if on == null:
		_err("Use: turrets on | turrets off")
		return
	_lab().set_value("Turrets", "active", on)
	_out("Turrets %s" % ("on" if on else "off"))


func cmd_lab() -> void:
	_lab()._set_open(not _lab().is_open)


func cmd_boss(what: String, value: String = "") -> void:
	var boss := get_tree().get_first_node_in_group("boss")
	if boss == null:
		_err("No boss in this scene")
		return
	match what:
		"on", "off":
			boss.set("active", what == "on")
			_out("Boss AI %s" % what)
		"hp":
			var h: Node = boss.get_node("HealthComponent")
			var pct := clampf(value.to_float(), 1.0, 100.0)
			h.set("health", float(h.get("max_health")) * pct / 100.0)
			_out("Boss health %d%%" % int(pct))
		_:
			var attacks: Array = Array(boss.call("attack_names")).map(func(a: StringName) -> String: return String(a))
			if what in attacks:
				boss.call("force_attack", StringName(what))
				_out("Boss: %s" % what)
			else:
				_err("Use: boss <%s> | on | off | hp <percent>" % " | ".join(attacks))


func cmd_restart() -> void:
	var run := get_tree().get_first_node_in_group("run")
	if run != null:
		run.call("restart")
	else:
		get_node("/root/Transition").call("reload")


func cmd_mark(note: String = "") -> void:
	var t := get_node_or_null("/root/Telemetry")
	if t == null or not t.get("enabled"):
		_err("Recorder is off (Lab > Telemetry)")
		return
	t.call("mark", note)
	_out("Marked: %s" % note)


func cmd_mode(what: String) -> void:
	var modes := {"bonk": 0, "boss": 0, "arena": 1, "spindl": 2, "molto": 3, "gloop": 4, "pique": 5, "duelist": 5, "circuit": 6}
	if not modes.has(what):
		_err("Use: mode bonk | spindl | molto | gloop | pique | circuit | arena")
		return
	_lab().set_value("Lab", "play_mode", modes[what])
	_out("Playing: %s" % what)


func _boss_tokens() -> Array:
	var out: Array = ["on", "off", "hp"]
	var boss := get_tree().get_first_node_in_group("boss")
	if boss != null:
		for a: StringName in boss.call("attack_names"):
			out.append(String(a))
	return out


func cmd_sound(sound_name: String) -> void:
	var sfx := get_node_or_null("/root/Sfx")
	if sfx == null or not (sfx.get("BANK") as Dictionary).has(sound_name):
		_err("Unknown sound. Try tab for the list.")
		return
	sfx.call("play", sound_name)
	_out("♪ %s" % sound_name)


func cmd_progress(what := "") -> void:
	if what == "reset":
		Progress.reset()
		for d: Node in get_tree().get_nodes_in_group("portals"):
			d.call("_refresh")
		_out("Progress cleared: PIQUE's door is locked again")
		return
	var done: Array = Progress.PIQUE_NEEDS.filter(func(b: String) -> bool: return Progress.has_beaten(b))
	_out("Beaten: %s  (PIQUE's door: %d/%d)" % [", ".join(done) if not done.is_empty() else "none", done.size(), Progress.PIQUE_NEEDS.size()])


func cmd_stale() -> void:
	var st: Array = _lab().stale_keys()
	if st.is_empty():
		_out("No stale values: every saved value matches a setting")
		return
	for k: String in st:
		_out("%s  (no setting has this name anymore)" % k)
	_out("stale_drop forgets them")


func cmd_stale_drop() -> void:
	_out("Forgot %d stale value(s)" % _lab().drop_stale())
