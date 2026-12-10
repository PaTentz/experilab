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


func _register() -> void:
	_console = get_node_or_null("/root/LimboConsole")
	if _console == null:
		return
	_console.toggled.connect(func(shown: bool) -> void: Lab.set_console_open(shown))
	var cmds := [
		[cmd_set, "set", "Change a setting: set <section> <property> <value>  (e.g. set assault_rifle damage 40)"],
		[cmd_get, "get", "Show a setting: get <section> <property>"],
		[cmd_reset, "reset", "Reset one section (or everything if none given) to defaults"],
		[cmd_tweaks, "tweaks", "List every setting that differs from the defaults"],
		[cmd_preset_save, "preset_save", "Save the current tweaks as a named preset"],
		[cmd_preset_load, "preset_load", "Load a named preset"],
		[cmd_timescale, "timescale", "Slow-mo / fast-forward the whole game (1 = normal)"],
		[cmd_respawn, "respawn", "Teleport the player back to spawn"],
		[cmd_goto, "goto", "In a hub (VERTIGO): stand in front of a boss door, looking at it: goto <boss> (tab lists them)"],
		[cmd_kill_all, "kill_all", "Pop every enemy (boss included)"],
		[cmd_sprint, "sprint", "Sprint mode on/off (off = Shift dashes)"],
		[cmd_viz, "viz", "Debug overlay on/off: viz <shots|velocity|walls|hitboxes|ground|all> [on|off]"],
		[cmd_lab, "lab", "Open / close the Dev Lab window"],
		[cmd_god, "god", "Toggle invulnerability"],
		[cmd_turrets, "turrets", "Turrets on/off"],
		[cmd_boss, "boss", "Boss: boss <attack> forces an attack (tab lists them), boss on|off toggles its AI, boss hp <0-100> sets health %"],
		[cmd_restart, "restart", "Restart the run (same as Backspace)"],
		[cmd_mark, "mark", "Drop a marker in the run recording (same as F9): mark <what happened>"],
		[cmd_mode, "mode", "What to play: mode bonk | spindl | molto | gloop | pique | dromo | murmur | argosy | shrike | vertigo | arena (restarts)"],
		[cmd_sound, "sound", "Play a sound effect: sound <name> (tab lists them)"],
		[cmd_sky, "sky", "The sky: sky (what's up) | sky <blood_moon|aurora_storm|eclipse|lightning> starts that event | sky reseed (a new visit's variation)"],
		[cmd_progress, "progress", "Bosses beaten (the four tutorial bosses open the gated doors): progress | progress reset"],
		[cmd_stale, "stale", "Saved Lab values that match no setting anymore (renamed or removed)"],
		[cmd_stale_drop, "stale_drop", "Forget those stale saved values"],
		[cmd_fighter, "fighter", "Fight kit test: fighter <name> brings one in front of you (tab lists them) | fighter move <move> | fighter ai on|off | fighter phase <n> (straight to that phase) | fighter clear"],
		[cmd_arena, "arena", "Fight kit test: arena <name> builds a fight arena far away and puts you at its start (tab lists them) | arena phase <n>: practice, every try starts at that phase (1 = off) | arena event <name> | arena clear"],
	]
	for c: Array in cmds:
		_console.register_command(c[0], c[1], c[2])
	for cmd: String in ["set", "get"]:
		_console.add_argument_autocomplete_source(cmd, 0, _section_tokens)
		_console.add_argument_autocomplete_source(cmd, 1, _prop_tokens)
	_console.add_argument_autocomplete_source("reset", 0, _section_tokens)
	_console.add_argument_autocomplete_source("preset_load", 0, func() -> Array: return Array(Lab.preset_names()))
	_console.add_argument_autocomplete_source("viz", 0, func() -> Array: return VIZ.keys() + ["all"])
	_console.add_argument_autocomplete_source("viz", 1, func() -> Array: return ["on", "off"])
	_console.add_argument_autocomplete_source("sprint", 0, func() -> Array: return ["on", "off"])
	_console.add_argument_autocomplete_source("turrets", 0, func() -> Array: return ["on", "off"])
	_console.add_argument_autocomplete_source("boss", 0, func() -> Array: return _boss_tokens())
	_console.add_argument_autocomplete_source("mode", 0, func() -> Array: return Modes.keys())
	_console.add_argument_autocomplete_source("goto", 0, func() -> Array: return goto_tokens())
	_console.add_argument_autocomplete_source("sound", 0, func() -> Array: return Sfx.BANK.keys())
	_console.add_argument_autocomplete_source("sky", 0, func() -> Array: return Skies.EVENTS.keys() + ["reseed"])
	_console.add_argument_autocomplete_source("fighter", 0, func() -> Array: return fighter_names() + ["move", "ai", "phase", "clear"])
	_console.add_argument_autocomplete_source("fighter", 1, func() -> Array: return _fighter_move_tokens())
	_console.add_argument_autocomplete_source("arena", 0, func() -> Array: return arena_names() + ["phase", "event", "clear"])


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
	return Array(Lab._section_order).map(_token)


func _prop_tokens() -> Array:
	var names := {}
	for section: String in Lab._section_order:
		for info: Dictionary in Lab._sections[section]["props"]:
			if not (info["usage"] & PROPERTY_USAGE_GROUP):
				names[info["name"]] = true
	return names.keys()


func _find_section(token: String) -> String:
	for old: String in Lab.MOVED_SECTIONS:   # (an old name still finds the renamed section)
		if _token(old) == _token(token):
			token = Lab.MOVED_SECTIONS[old]
	for section: String in Lab._section_order:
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
	var info: Dictionary = Lab._prop_info(s, prop)
	if info.is_empty():
		_err("'%s' has no setting '%s'" % [s, prop])
		return
	var v: Variant = _parse(value, info["type"])
	if v == null:
		_err("Can't read '%s' as %s" % [value, type_string(info["type"])])
		return
	Lab.set_value(s, prop, v)
	_out("%s/%s = %s" % [s, prop, str(Lab.current_value(s, prop))])


func cmd_get(section: String, prop: String) -> void:
	var s := _find_section(section)
	if s.is_empty():
		return
	if Lab._prop_info(s, prop).is_empty():
		_err("'%s' has no setting '%s'" % [s, prop])
		return
	_out("%s/%s = %s   (default %s)" % [s, prop, str(Lab.current_value(s, prop)), str(Lab.default_value(s, prop))])


func cmd_reset(section: String = "") -> void:
	if section.is_empty():
		Lab.reset_all()
		_out("All settings back to defaults")
		return
	var s := _find_section(section)
	if not s.is_empty():
		Lab.reset_section(s)
		_out("%s back to defaults" % s)


func cmd_tweaks() -> void:
	var ov: Dictionary = Lab._overrides
	if ov.is_empty():
		_out("No tweaks - everything is at defaults")
		return
	for section: String in ov:
		for prop: String in ov[section]:
			_out("%s/%s = %s" % [section, prop, str(ov[section][prop])])


func cmd_preset_save(preset_name: String) -> void:
	if Lab.save_preset(preset_name):
		_out("Saved preset '%s'" % preset_name)


func cmd_preset_load(preset_name: String) -> void:
	if Lab.load_preset(preset_name):
		_out("Loaded preset '%s'" % preset_name)
	else:
		_err("No preset '%s'. Presets: %s" % [preset_name, ", ".join(Lab.preset_names())])


func cmd_timescale(scale: float) -> void:
	Lab.set_value("FX", "world_time_scale", scale)
	_out("Time scale %.2f" % Engine.time_scale)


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
	_out("Popped %d targets" % n)


func cmd_sprint(state: String = "on") -> void:
	var on: Variant = _parse(state, TYPE_BOOL)
	if on == null:
		_err("Use: sprint on | sprint off")
		return
	Lab.set_value("Player", "sprint_mode", on)
	_out("Sprint mode %s (%s)" % ["ON" if on else "OFF", "Shift sprints, V dashes" if on else "Shift dashes"])


func cmd_viz(overlay: String, state: String = "on") -> void:
	var on: Variant = _parse(state, TYPE_BOOL)
	if on == null:
		_err("Use on or off")
		return
	if overlay == "all":
		for prop: String in VIZ.values():
			Lab.set_value("Debug", prop, on)
	elif VIZ.has(overlay):
		Lab.set_value("Debug", VIZ[overlay], on)
	else:
		_err("Unknown overlay '%s'. Try: %s, all" % [overlay, ", ".join(VIZ.keys())])
		return
	_out("viz %s %s" % [overlay, "on" if on else "off"])


func cmd_god() -> void:
	var on: bool = not bool(Lab.current_value("Player", "invulnerable"))
	Lab.set_value("Player", "invulnerable", on)
	_out("God mode %s" % ("ON" if on else "OFF"))


func cmd_turrets(state: String = "on") -> void:
	var on: Variant = _parse(state, TYPE_BOOL)
	if on == null:
		_err("Use: turrets on | turrets off")
		return
	Lab.set_value("Turrets", "active", on)
	_out("Turrets %s" % ("on" if on else "off"))


func cmd_lab() -> void:
	Lab._set_open(not Lab.is_open)


func cmd_boss(what: String, value: String = "") -> void:
	var boss := get_tree().get_first_node_in_group("boss") as BossBase
	if boss == null:
		_err("No boss in this scene")
		return
	match what:
		"on", "off":
			boss.active = what == "on"
			_out("Boss AI %s" % what)
		"hp":
			var pct := clampf(value.to_float(), 1.0, 100.0)
			boss.health.health = boss.health.max_health * pct / 100.0
			_out("Boss health %d%%" % int(pct))
		_:
			var attacks: Array = boss.attack_names().map(func(a: StringName) -> String: return String(a))
			if what in attacks:
				boss.force_attack(StringName(what))
				_out("Boss: %s" % what)
			else:
				_err("Use: boss <%s> | on | off | hp <percent>" % " | ".join(attacks))


func cmd_restart() -> void:
	var run := get_tree().get_first_node_in_group("run") as Run
	if run != null:
		run.restart()
	else:
		Transition.reload()


func cmd_mark(note: String = "") -> void:
	if not Telemetry.enabled:
		_err("Recorder is off (Lab > Telemetry)")
		return
	Telemetry.mark(note)
	_out("Marked: %s" % note)


func cmd_mode(what: String) -> void:
	var id := Modes.id_for_key(what)
	if id < 0:
		_err("Use: mode " + " | ".join(Modes.keys()))
		return
	Lab.set_value("Lab", "play_mode", id)
	_out("Playing: %s" % what)


func _boss_tokens() -> Array:
	var out: Array = ["on", "off", "hp"]
	var boss := get_tree().get_first_node_in_group("boss") as BossBase
	if boss != null:
		for a: StringName in boss.attack_names():
			out.append(String(a))
	return out


func cmd_sound(sound_name: String) -> void:
	if not Sfx.BANK.has(sound_name):
		_err("Unknown sound. Try tab for the list.")
		return
	Sfx.play(sound_name)
	_out("♪ %s" % sound_name)


func cmd_sky(what := "") -> void:
	if Skies.look == null:
		_err("No world sky here (VERTIGO and the port have one).")
		return
	if what == "":
		_out("%s, seed %d, event: %s" % [Skies.look.title, Skies.visit_seed, Skies.event if Skies.event != "" else "none"])
	elif what == "reseed":
		Skies.reseed()
		_out("new variation (seed %d)" % Skies.visit_seed)
	elif Skies.start_event(what):
		_out("sky: %s" % what)
	else:
		_err("Unknown event. Try tab for the list.")


func cmd_progress(what := "") -> void:
	if what == "reset":
		Progress.reset()
		for d: Node in get_tree().get_nodes_in_group("portals"):
			d.call("_refresh")
		_out("Progress cleared: the gated doors are locked again")
		return
	var done: Array = Progress.GATE_NEEDS.filter(func(b: String) -> bool: return Progress.has_beaten(b))
	_out("Beaten: %s  (gated doors: %d/%d)" % [", ".join(done) if not done.is_empty() else "none", done.size(), Progress.GATE_NEEDS.size()])


func cmd_stale() -> void:
	var st: Array = Lab.stale_keys()
	if st.is_empty():
		_out("No stale values: every saved value matches a setting")
		return
	for k: String in st:
		_out("%s  (no setting has this name anymore)" % k)
	_out("stale_drop forgets them")


func cmd_stale_drop() -> void:
	_out("Forgot %d stale value(s)" % Lab.drop_stale())


## Stand in front of a boss door in this hub, looking at it (playtesting doors and the
## climbs to them). False if this hub has no such door.
func cmd_goto(boss: String) -> bool:
	var tree := get_tree()
	var p := Players.local()
	var door: Portal = null
	for d: Node in tree.get_nodes_in_group("portals"):
		if (d as Portal).title == boss.to_lower():
			door = d
	if p == null or door == null:
		_err("Use: goto " + " | ".join(goto_tokens()) + "  (in a hub)")
		return false
	p.global_position = door.global_position + door.global_basis.z.normalized() * 2.0 + Vector3.UP * 0.1   # within reach of E
	p.velocity = Vector3.ZERO
	p.rotation.y = door.exit_yaw() + PI
	p.head.rotation.x = 0.0
	p.reset_physics_interpolation()
	_out("At %s's door" % boss)
	return true


## The boss doors in this hub, by name.
func goto_tokens() -> Array:
	var out: Array = []
	for d: Node in get_tree().get_nodes_in_group("portals"):
		var t := (d as Portal).title
		if t != "" and not t.begins_with("back"):
			out.append(t)
	return out


# ---------------------------------------------------------------- fight kit

const FIGHTER_DIR := "res://scenes/kit/"


## The fighters you can bring in (every scene in scenes/kit/).
static func fighter_names() -> Array:
	var out := []
	for f: String in ResourceLoader.list_directory(FIGHTER_DIR):
		if f.ends_with(".tscn"):
			out.append(f.get_basename())
	return out


func _fighter_move_tokens() -> Array:
	var f := _nearest_fighter()
	return f.move_names() + ["on", "off"] if f != null else ["on", "off"]


func _nearest_fighter() -> Fighter:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	var best: Fighter = null
	for n in get_tree().get_nodes_in_group("fighters"):
		var f := n as Fighter
		if f == null or f.situation == &"dead":
			continue
		if best == null or p == null or f.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position):
			best = f
	return best


## Bring a fighter in 7 m in front of you, facing you. Returns it (tests), null if none.
func spawn_fighter(fighter_name: String) -> Fighter:
	var path := FIGHTER_DIR + fighter_name + ".tscn"
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or not ResourceLoader.exists(path):
		return null
	var f := (load(path) as PackedScene).instantiate() as Fighter
	if f == null:
		return null
	var fwd := -p.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	p.get_parent().add_child(f)
	f.global_position = p.global_position + fwd * 7.0 + Vector3.UP * 0.5
	f.rotation.y = atan2(fwd.x, fwd.z)   # (facing you)
	return f


func cmd_fighter(what: String, value: String = "") -> void:
	match what:
		"clear":
			var n := 0
			for f in get_tree().get_nodes_in_group("fighters"):
				f.queue_free()
				n += 1
			_out("Removed %d fighters" % n)
		"phase":
			var pf := _nearest_fighter()
			if pf == null:
				_err("No fighter here: fighter <name> brings one")
			else:
				_out("%s: phase %d" % [pf.def.title, pf.skip_to_phase(value.to_int())])
		"move", "ai":
			var f := _nearest_fighter()
			if f == null:
				_err("No fighter here: fighter <name> brings one")
			elif what == "ai":
				f.brain_on = value != "off"
				_out("%s: AI %s" % [f.def.title, "on" if f.brain_on else "off"])
			elif not f.force_move(StringName(value)):
				_err("%s has no move '%s' (tab lists them)" % [f.def.title, value])
		_:
			var f := spawn_fighter(what)
			if f == null:
				_err("No fighter '%s' (tab lists them)" % what)
			else:
				_out("%s is here" % f.def.title)


const ARENA_DIR := "res://scenes/kit/arenas/"
const ARENA_AT := Vector3(2000, 0, 2000)   ## where test arenas are built (far from any level)


## The fight arenas you can build (every scene in scenes/kit/arenas/).
static func arena_names() -> Array:
	var out := []
	for f: String in ResourceLoader.list_directory(ARENA_DIR):
		if f.ends_with(".tscn"):
			out.append(f.get_basename())
	return out


## Build a fight arena far away (its fighters come in at its spawn spots) and put you at its
## start. Returns it (tests), null if none.
func build_arena(arena_name: String) -> FightArena:
	var path := ARENA_DIR + arena_name + ".tscn"
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or not ResourceLoader.exists(path):
		return null
	_clear_arenas()
	var a := (load(path) as PackedScene).instantiate() as FightArena
	if a == null:
		return null
	a.position = ARENA_AT
	p.get_parent().add_child(a)
	a.put_player_at_start()
	return a


func _clear_arenas() -> void:
	for a in get_tree().get_nodes_in_group("fight_arenas"):
		a.free()


func cmd_arena(what: String, value: String = "") -> void:
	match what:
		"clear":
			_clear_arenas()
			var p := get_tree().get_first_node_in_group("player")
			if p != null and p.has_method("respawn"):
				p.call("respawn")
			_out("Arena gone")
		"phase":
			var n := maxi(value.to_int(), 1)
			FightArena.practice_phase = n
			var here := get_tree().get_nodes_in_group("fight_arenas")
			var m: Fighter = (here[0] as FightArena).main_fighter() if not here.is_empty() else null
			if m != null and m.phase < n:
				m.skip_to_phase(n)
			_out("Practice: every try starts at phase %d" % n if n > 1 else "Practice off: tries start from the beginning (a retry starts over)")
		"event":
			var arenas := get_tree().get_nodes_in_group("fight_arenas")
			if arenas.is_empty():
				_err("No arena: arena <name> builds one")
			else:
				(arenas[0] as FightArena).fire(value, true)
				_out("Event: %s" % value)
		_:
			var a := build_arena(what)
			if a == null:
				_err("No arena '%s' (tab lists them)" % what)
			else:
				_out("Arena %s built" % what)
