class_name ConsoleCommands
extends Node
## What you can type in the console (the ` key, Limbo Console; `help` lists it all). The Lab makes this (Lab.console); every
## tuning command goes through the Lab, so its changes show in the F1 window and are saved like any other. The ones that bring an
## enemy or an arena here are in FightCommands.
##
##   set sword damage 40         get player run_speed       reset [section]
##   tweaks                      preset_save fast           preset_load fast
##   where run_speed             timescale 0.3              respawn
##   sprint on                   viz shots on / viz all off  lab

const VIZ := {
	"shots": "show_shots", "velocity": "show_velocity", "walls": "show_wall_probes",
	"hitboxes": "show_hitboxes", "ground": "show_ground_normal", "routes": "show_nav", "attacks": "show_attack_zones",
}

var fights: FightCommands

var _console: Node


func _ready() -> void:
	fights = FightCommands.new()
	fights.said.connect(out)
	fights.failed.connect(err)
	add_child(fights)
	_register.call_deferred()   # (the console starts after the Lab)


func _register() -> void:
	_console = get_node_or_null("/root/LimboConsole")
	if _console == null:
		return
	_console.toggled.connect(func(shown: bool) -> void: Lab.set_console_open(shown))
	var cmds := [
		[cmd_set, "set", "Change a setting: set <section> <property> <value>  (e.g. set assault_rifle damage 40)"],
		[cmd_get, "get", "Show a setting: get <section> <property>"],
		[cmd_where, "where", "Where a setting is made (script and line), the number it has there, and what lies over it: where <setting> [section]  (e.g. where run_speed)"],
		[cmd_reset, "reset", "Put one section (or everything if none given) back to MAIN"],
		[cmd_undo, "undo", "Take back the last thing changed in the Lab or here: a setting, a reset, a preset"],
		[cmd_tweaks, "tweaks", "List every setting that isn't as MAIN has it"],
		[cmd_preset_save, "preset_save", "Save all your numbers as a named preset"],
		[cmd_preset_load, "preset_load", "Load a named preset"],
		[cmd_timescale, "timescale", "Slow-mo / fast-forward the whole game (1 = normal)"],
		[cmd_respawn, "respawn", "Teleport the player back to spawn"],
		[cmd_goto, "goto", "In a hub (VERTIGO): stand in front of a boss door, looking at it: goto <boss> (tab lists them)"],
		[cmd_kill_all, "kill_all", "Pop every enemy (boss included)"],
		[cmd_sprint, "sprint", "Sprint mode on/off (off = Shift dashes)"],
		[cmd_viz, "viz", "Debug overlay on/off: viz <shots|velocity|walls|hitboxes|ground|all> [on|off]"],
		[cmd_lab, "lab", "Open / close the Dev Lab window"],
		[cmd_god, "god", "Toggle invulnerability"],
		[cmd_restart, "restart", "Restart the run (same as Backspace)"],
		[cmd_mark, "mark", "Drop a marker in the run recording (same as F9): mark <what happened>"],
		[cmd_mode, "mode", "What to play: mode " + " | ".join(Modes.keys()) + " (restarts)"],
		[cmd_sound, "sound", "Play a sound effect: sound <name> (tab lists them)"],
		[cmd_sky, "sky", "The sky: sky (what's up) | sky <blood_moon|aurora_storm|eclipse|lightning> starts that event | sky reseed (a new visit's variation)"],
		[cmd_progress, "progress", "Fights beaten: progress | progress reset"],
		[cmd_stale, "stale", "Saved Lab values that match no setting anymore (renamed or removed)"],
		[cmd_stale_drop, "stale_drop", "Forget those stale saved values"],
		[fights.cmd_fighter, "fighter", "Fight kit test: fighter <name> brings one in front of you (tab lists them) | fighter move <move> | fighter ai on|off | fighter phase <n> (straight to that phase) | fighter clear"],
		[fights.cmd_arena, "arena", "Fight kit test: arena <name> builds a fight arena far away and puts you at its start (tab lists them) | arena phase <n>: practice, every try starts at that phase (1 = off) | arena event <name> | arena clear"],
	]
	for c: Array in cmds:
		_console.register_command(c[0], c[1], c[2])
	for cmd: String in ["set", "get"]:
		_console.add_argument_autocomplete_source(cmd, 0, _section_tokens)
		_console.add_argument_autocomplete_source(cmd, 1, _prop_tokens)
	_console.add_argument_autocomplete_source("where", 0, _prop_tokens)
	_console.add_argument_autocomplete_source("where", 1, _section_tokens)
	_console.add_argument_autocomplete_source("reset", 0, _section_tokens)
	_console.add_argument_autocomplete_source("preset_load", 0, func() -> Array: return Array(Lab.preset_names()))
	_console.add_argument_autocomplete_source("viz", 0, func() -> Array: return VIZ.keys() + ["all"])
	_console.add_argument_autocomplete_source("viz", 1, func() -> Array: return ["on", "off"])
	_console.add_argument_autocomplete_source("sprint", 0, func() -> Array: return ["on", "off"])
	_console.add_argument_autocomplete_source("mode", 0, func() -> Array: return Modes.keys())
	_console.add_argument_autocomplete_source("goto", 0, func() -> Array: return goto_tokens())
	_console.add_argument_autocomplete_source("sound", 0, func() -> Array: return Sfx.bank.keys())
	_console.add_argument_autocomplete_source("sky", 0, func() -> Array: return Skies.EVENTS.keys() + ["reseed"])
	_console.add_argument_autocomplete_source("fighter", 0, func() -> Array: return FightCommands.fighter_names() + ["move", "ai", "phase", "clear"])
	_console.add_argument_autocomplete_source("fighter", 1, func() -> Array: return fights.move_tokens())
	_console.add_argument_autocomplete_source("arena", 0, func() -> Array: return FightCommands.arena_names() + ["phase", "event", "clear"])


# ---------------------------------------------------------------- helpers

func out(text: String) -> void:
	if _console != null:
		_console.info(text)
	else:
		print(text)


func err(text: String) -> void:
	if _console != null:
		_console.error(text)
	else:
		push_warning(text)


## Console-friendly section name: "Target Health" -> "target_health".
func _token(section: String) -> String:
	return section.to_lower().replace(" ", "_")


func _section_tokens() -> Array:
	return Lab.section_titles().map(_token)


func _prop_tokens() -> Array:
	var names := {}
	for section: String in Lab.section_titles():
		for info: Dictionary in Lab.find_section(section).settings:
			names[info["name"]] = true
	return names.keys()


func _find_section(token: String) -> String:
	for old: String in TuningMigrations.MOVED_SECTIONS:   # (an old name still finds the renamed section)
		if _token(old) == _token(token):
			token = TuningMigrations.MOVED_SECTIONS[old]
	for section: String in Lab.section_titles():
		if _token(section) == _token(token):
			return section
	err("No section '%s'. Sections: %s" % [token, ", ".join(_section_tokens())])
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
	var info: Dictionary = Lab.setting_info(s, prop)
	if info.is_empty():
		err("'%s' has no setting '%s'" % [s, prop])
		return
	var v: Variant = _parse(value, info["type"])
	if v == null:
		err("Can't read '%s' as %s" % [value, type_string(info["type"])])
		return
	Lab.new_step()
	Lab.set_value(s, prop, v)
	out("%s/%s = %s" % [s, prop, str(Lab.current_value(s, prop))])


func cmd_get(section: String, prop: String) -> void:
	var s := _find_section(section)
	if s.is_empty():
		return
	if Lab.setting_info(s, prop).is_empty():
		err("'%s' has no setting '%s'" % [s, prop])
		return
	out("%s/%s = %s   (%s: %s)" % [s, prop, str(Lab.current_value(s, prop)), Lab.meant_is(), str(Lab.default_value(s, prop))])


func cmd_where(prop: String, section: String = "") -> void:
	var s := _find_section(section) if section != "" else ""
	if section != "" and s == "":
		return
	var found := settings_called(prop, [s] if s != "" else Lab.section_titles())
	if found.is_empty():
		err("No setting called '%s' %s" % [prop, "in " + s if s != "" else "here (tab lists them)"])
	elif found.size() > 8:   # ("damage": every weapon and every hit has one)
		out("%d sections have a setting called that. Say which: where %s <section>, one of %s" % [found.size(), prop,
			", ".join(found.slice(0, 30).map(func(it: Array) -> String: return _token(it[0]))) + (" ..." if found.size() > 30 else "")])
	else:
		for it: Array in found:
			out(Lab.where(it[0], it[1]))


## Every setting in these sections with this name, the one in the code or the one the Lab shows: [[section, setting], ...]
func settings_called(asked: String, sections: Array) -> Array:
	var found := []
	asked = _token(asked)
	for section: String in sections:
		for info: Dictionary in Lab.find_section(section).settings:
			if asked in [String(info["name"]), _token(LabNames.of(section, info["name"]))]:
				found.append([section, String(info["name"])])
	return found


func cmd_reset(section: String = "") -> void:
	if section.is_empty():
		if not Lab.reset_all():
			err(Lab.MAIN_BROKEN)
			return
		out("All settings back to %s" % Lab.meant_is())
		return
	var s := _find_section(section)
	if not s.is_empty():
		if not Lab.reset_section(s):
			err(Lab.MAIN_BROKEN)
			return
		out("%s back to %s" % [s, Lab.meant_is()])


func cmd_undo() -> void:
	var said := Lab.undo()
	out("Undone: %s" % said if said != "" else "Nothing to undo")


func cmd_tweaks() -> void:
	var all := Lab.changed()
	if all.is_empty():
		out("No tweaks - everything is as %s has it" % Lab.meant_is())
		return
	for section: String in all:
		for prop: String in all[section]:
			var here := not Lab.setting_info(section, prop).is_empty()
			var numbers := [Lab.lab_value(section, prop), Lab.default_value(section, prop)] if here else Lab.saved_values(section, prop)
			numbers = numbers.map(func(value: Variant) -> String: return str(value) if value != null else "not set")
			out("%s/%s = %s   (%s: %s)" % [section, prop, numbers[0], Lab.meant_is(), numbers[1]])


func cmd_preset_save(preset_name: String) -> void:
	if Lab.save_preset(preset_name):
		out("Saved preset '%s'" % preset_name)


func cmd_preset_load(preset_name: String) -> void:
	if Lab.load_preset(preset_name):
		out("Loaded preset '%s'" % preset_name)
	else:
		err("No preset '%s'. Presets: %s" % [preset_name, ", ".join(Lab.preset_names())])


func cmd_timescale(scale: float) -> void:
	Lab.set_value("FX", "world_time_scale", scale)
	out("Time scale %.2f" % Engine.time_scale)


func cmd_respawn() -> void:
	var p := Players.local()
	if p != null:
		p.respawn()


func cmd_kill_all() -> void:
	var n := 0
	for t: Node in Combat.enemies(get_tree()):
		if Combat.is_alive(t):
			t.call("take_hit", 99999.0, Combat.center(t))
			n += 1
	out("Popped %d targets" % n)


func cmd_sprint(state: String = "on") -> void:
	var on: Variant = _parse(state, TYPE_BOOL)
	if on == null:
		err("Use: sprint on | sprint off")
		return
	Lab.set_value("Player", "sprint_mode", on)
	out("Sprint mode %s (%s)" % ["ON" if on else "OFF", "Shift sprints, V dashes" if on else "Shift dashes"])


func cmd_viz(overlay: String, state: String = "on") -> void:
	var on: Variant = _parse(state, TYPE_BOOL)
	if on == null:
		err("Use on or off")
		return
	if overlay == "all":
		for prop: String in VIZ.values():
			Lab.set_value("Debug", prop, on)
	elif VIZ.has(overlay):
		Lab.set_value("Debug", VIZ[overlay], on)
	else:
		err("Unknown overlay '%s'. Try: %s, all" % [overlay, ", ".join(VIZ.keys())])
		return
	out("viz %s %s" % [overlay, "on" if on else "off"])


func cmd_god() -> void:
	if not Lab.has_level():
		err("There's no player here")
		return
	var on: bool = not bool(Lab.current_value("Player", "invulnerable"))
	Lab.set_value("Player", "invulnerable", on)
	out("God mode %s" % ("ON" if on else "OFF"))


func cmd_lab() -> void:
	Lab.toggle()


func cmd_restart() -> void:
	var run := get_tree().get_first_node_in_group("run") as Run
	if run != null:
		run.restart()
	else:
		GameFlow.restart()


func cmd_mark(note: String = "") -> void:
	if not Telemetry.enabled:
		err("Recorder is off (Lab > Testing > Run recordings)")
		return
	Telemetry.mark(note)
	out("Marked: %s" % note)


func cmd_mode(what: String) -> void:
	var id := Modes.id_for_key(what)
	if id < 0:
		err("Use: mode " + " | ".join(Modes.keys()))
		return
	GameFlow.pick(id)
	out("Playing: %s" % what)


func cmd_sound(sound_name: String) -> void:
	if not Sfx.bank.has(sound_name):
		err("Unknown sound. Try tab for the list.")
		return
	Sfx.play(sound_name)
	out("♪ %s" % sound_name)


func cmd_sky(what := "") -> void:
	if Skies.look == null:
		err("No world sky here (VERTIGO and the port have one).")
		return
	if what == "":
		out("%s, seed %d, event: %s" % [Skies.look.title, Skies.visit_seed, Skies.event if Skies.event != "" else "none"])
	elif what == "reseed":
		Skies.reseed()
		out("new variation (seed %d)" % Skies.visit_seed)
	elif Skies.start_event(what):
		out("sky: %s" % what)
	else:
		err("Unknown event. Try tab for the list.")


func cmd_progress(what := "") -> void:
	if what == "reset":
		Progress.reset()
		for d: Node in get_tree().get_nodes_in_group("portals"):
			d.call("_refresh")
		out("Progress cleared: no fight is beaten")
		return
	out(beaten_line())


static func beaten_line() -> String:
	Progress.load_once()
	return "Beaten: " + (", ".join(Progress.beaten.keys()) if not Progress.beaten.is_empty() else "none")


func cmd_stale() -> void:
	var st: Array = Lab.stale_keys()
	if st.is_empty():
		out("No stale values: every saved value matches a setting")
		return
	for k: String in st:
		out("%s  (no setting has this name anymore)" % k)
	out("stale_drop forgets them")


func cmd_stale_drop() -> void:
	out("Forgot %d stale value(s)" % Lab.drop_stale())


## Stand in front of a boss door in this hub, looking at it (playtesting doors and the
## climbs to them). False if this hub has no such door.
func cmd_goto(boss: String) -> bool:
	var tree := get_tree()
	var p := Players.local()
	var door: Portal = null
	for d: Node in tree.get_nodes_in_group("portals"):
		if _door_word(d as Portal) == boss.to_lower():
			door = d
	if p == null or door == null:
		err("Use: goto " + " | ".join(goto_tokens()) + "  (in a hub)")
		return false
	p.global_position = door.global_position + door.global_basis.z.normalized() * 2.0 + Vector3.UP * 0.1   # within reach of E
	p.velocity = Vector3.ZERO
	p.rotation.y = door.exit_yaw() + PI
	p.head.rotation.x = 0.0
	p.reset_physics_interpolation()
	out("At %s's door" % boss)
	return true


## The boss doors in this hub, by name.
func goto_tokens() -> Array:
	var words: Array = []
	for d: Node in get_tree().get_nodes_in_group("portals"):
		var t := (d as Portal).title
		if t != "" and not t.begins_with("back"):
			words.append(_door_word(d as Portal))
	return words


# One word for a door: its sign, small, without "the" ("THE PIT": pit).
func _door_word(d: Portal) -> String:
	return d.title.to_lower().trim_prefix("the ").replace(" ", "_")
