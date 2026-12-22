extends CanvasLayer
## Autoload "Lab": the in-game Dev Lab. F1 opens a tuning window with every
## exported setting of the player, camera, weapon, targets, effects and engine.
##
## Tabs are generated from each object's exported properties, so any new
## @export (float / int / bool / Color) shows up automatically - no lab code needed.
##
## Shared with Claude: only CHANGED values are written to res://lab/active.json
## (human-readable JSON, { "Section": { "property": value } }). The game re-reads
## that file twice a second, so editing it by hand or from a tool hot-applies live.
## Presets live in res://lab/presets/*.json.
## Run with  -- --lab-defaults  to ignore saved tuning (the tests do this).

## An exported game's defaults are the MAIN preset (user, 2026-12-19: "in EVERY exe THESE should be the
## defaults"): the export puts it in the pack (addons/build_stamp), start_from() makes it what every setting
## starts at and what Reset goes back to. Only what a player changes on top is saved, on their PC.

## Paths: res://lab in the editor; an exported game can't write into its own folder, so there they move
## to user://lab (its changes in files of their own: an older game's were changes to other defaults).
var ACTIVE_PATH := "res://lab/active.json"
var PRESET_DIR := "res://lab/presets"
var FOLDS_PATH := "res://lab/folds.json"   ## which Lab groups you folded (per machine)
var AB_PATH := "res://lab/ab.json"         ## the two A/B slots (per machine)
const MAIN_PACKED := "res://main_tuning.json"   ## the MAIN preset in an exported game (stamp_exporter.gd writes it)
const EngineSettings := preload("res://scripts/lab/engine_settings.gd")
const DebugViz := preload("res://scripts/lab/debug_viz.gd")
const ConsoleCommands := preload("res://scripts/lab/console_commands.gd")
const NavPathScript := preload("res://scripts/enemies/movers/nav_path.gd")
const ModesScript := preload("res://scripts/game/modes.gd")
const SUPPORTED := [TYPE_FLOAT, TYPE_INT, TYPE_BOOL, TYPE_COLOR]
## An export group with this name holds one placed piece's own settings (a cabinet's game and
## colour, a door's mode): set in the editor per piece, never a Lab knob (one knob would set every piece).
const PLACED_GROUP := "Placed"
## ...and one with this name is how a body stands right now: its animations set it every frame.
const POSE_GROUP := "Pose"

@export_group("Game")
@export var play_mode := 1:   ## what you play: VERTIGO, a fight or the practice arena (changing it restarts)
	set(v):
		play_mode = v
		if scene_mode >= 0 and v != scene_mode:
			Run.warm_mode(v)   # (its place starts reading on a thread now, during the fade)
			_restart_scene.call_deferred()

@export_group("All doors")
@export var doors_unlocked := false:   ## every boss door is open (they all are now; this also opens any door later marked gated)
	set(v):
		doors_unlocked = v
		for d: Node in (get_tree().get_nodes_in_group("portals") if is_inside_tree() else []):
			d.call("_refresh")

@export var doors_on_touch := false   ## doors open as soon as you touch them (off: walk up and press E)

@export var door_back_in_fights := false   ## a door back to VERTIGO stands behind you in a boss fight you came into through a door (off: you go back with "leave" on the win or death screen)

@export var door_beacons := true:   ## a beam of light in each boss door's colour rises into the sky above it in VERTIGO, so you can spot the doors from anywhere; grey = still locked (off: find them by looking around)
	set(v):
		door_beacons = v
		for d: Node in (get_tree().get_nodes_in_group("portals") if is_inside_tree() else []):
			d.call("_refresh")

@export_range(0.05, 1.0, 0.05) var door_beacon_strength := 0.1:   ## how strongly the door beams show: low = a faint hint you notice when you look for it, high = bold coloured pillars
	set(v):
		door_beacon_strength = v
		for d: Node in (get_tree().get_nodes_in_group("portals") if is_inside_tree() else []):
			d.call("_refresh")

@export var door_windows := true:   ## each door is a window into the world behind it: you see that place's sky through it, calm once its boss is beaten (off: a plain glowing pane in the door's colour)
	set(v):
		door_windows = v
		for d: Node in (get_tree().get_nodes_in_group("portals") if is_inside_tree() else []):
			d.call("_refresh")

@export_group("All enemies")
@export var pathfinding := true:   ## enemies that walk (the Fight Kit's) and the leprechauns go around walls to reach their goal, on the level's walking map; off = straight at it. Attacks still fly straight
	set(v):
		pathfinding = v
		NavPathScript.enabled = v

@export_range(0.0, 3.0, 0.05) var enemy_damage := 1.0:   ## how hard the new enemies and bosses (the fight kit) hit you, all at once: 2 = twice as hard, 0.5 = half (each hit's own number stays in its file)
	set(v):
		enemy_damage = v
		Fighter.damage_scale = v

@export_range(0.1, 10.0, 0.1, "or_greater") var shared_hits_on_enemies := 2.0:   ## hazards, lava, burning and enemy shots you send back carry one number for you and for enemies, counted in your health (100). On an enemy it's divided by this: 2 = what would take 20 of your health does 10 to an enemy (one pistol shot). More = they hurt enemies less
	set(v):
		shared_hits_on_enemies = v
		Combat.your_health_per_damage = v

@export_range(0.0, 3.0, 0.05) var enemy_moved_by_hits := 1.0:   ## how far hits that push, lift or pull (each hit's own push/lift/pull) move the new enemies and bosses, all at once: 2 = twice as far, 0 = they never move from hits
	set(v):
		enemy_moved_by_hits = v
		Fighter.moved_scale = v

@export_range(1.0, 60.0, 0.5) var enemy_shove_fade := 14.0:   ## how fast a shoved enemy stops sliding, in metres per second lost each second: more = a short skid, less = it slides a long way
	set(v):
		enemy_shove_fade = v
		Fighter.shove_fade = v

@export_range(0.5, 20.0, 0.1) var enemy_too_heavy := 3.0:   ## an enemy this heavy or heavier (its file's weight times its size) isn't moved by hits at all, and a pull doesn't bring it (a whip pulls you instead). Lower = more enemies stand firm
	set(v):
		enemy_too_heavy = v
		Fighter.too_heavy = v

@export_range(0, 20) var enemy_attackers := 3:   ## how many enemies may attack you at once (each normal one counts 1; a big one can count more, a boss 0): the rest keep back and wait their turn. More = a crowd that swarms you; less = one at a time, easy to read
	set(v):
		enemy_attackers = v
		Fighters.attack_tickets = v

@export_range(0.0, 2.0, 0.05) var enemy_hitstop_gap := 0.35:   ## after an enemy's hit freezes the game on you for a moment, no other enemy's hit does for this many seconds. More = a crowd hitting you doesn't keep stalling the game; 0 = every hit freezes it
	set(v):
		enemy_hitstop_gap = v
		FighterFeel.you_stop_gap = v

@export_range(0.0, 60.0, 0.5) var enemy_pack_range := 12.0:   ## when an enemy notices you, the idle ones within this many metres come too (its pack). More = whole groups wake at once; 0 = each one notices you on its own
	set(v):
		enemy_pack_range = v
		Fighters.pack_range = v

@export_range(0.0, 0.3, 0.01) var enemy_think_gap := 0.1:   ## how often an enemy works out where to walk between its attacks, in seconds (bosses always do): it still turns to you, answers what you do and attacks exactly as before. More = lighter with many enemies, but they follow your turns later; 0 = all the time, as it was
	set(v):
		enemy_think_gap = v
		Fighter.think_gap = v

@export_range(0.25, 3.0, 0.05) var enemy_shot_speed := 1.0:   ## how fast the new enemies' and bosses' projectiles fly, all at once: 2 = twice as fast (harder to react to), 0.5 = half (easy to read and slip past); each shot's own speed stays in its file
	set(v):
		enemy_shot_speed = v
		Shot.speed_scale = v

@export_range(20, 1000, 10) var enemy_shot_cap := 500:   ## the most enemy projectiles in the air at once (more are simply not fired): lower = lighter on slow PCs, but big patterns come out thinner
	set(v):
		enemy_shot_cap = v
		Shot.max_alive = v

@export_group("Surfaces")
@export var surface_rules := true:   ## surfaces keep their rules (no hook, no wall-run: docs/level_pieces.md); off = you can hook and wall-run on every surface, to compare (their marks stay)
	set(v):
		surface_rules = v
		Surface.rules_on = v

@export_group("Lab panel")
@export var show_stats := false         ## shows the small fps / speed readout in the top-right corner during play
@export var pause_when_open := true   ## the game pauses while the Lab is open
@export var fold_by_default := true:   ## Lab groups, end-screen sections and the key hints start folded (whatever you open stays open)
	set(v):
		fold_by_default = v
		if _tabs != null:
			_tabs_dirty = true
			_ensure_tabs.call_deferred()

var is_open := false
## Mode the current scene was started in (set by the Run); -1 = not started yet.
var scene_mode := -1

var _use_files := true
var _player: Player
var _engine_settings: RefCounted
## Debug Draw 3D overlays ("Debug" tab, `viz` console command).
var viz: DebugViz   ## (the preloaded script above is its type)
var _console_open := false
## name -> { "objects": Array, "props": Array[Dictionary] (property infos, groups included) }
var _sections := {}
var _section_order: Array[String] = []
var _section_tab := {}                ## section -> its tab (each says its own: LabKnobs)
var _fight_sections: Array[String] = []   ## sections a system marked as changing the fight (abilities, items)
## object instance id -> { prop: original value }  (per object: targets differ from each other)
var _orig := {}
## section -> { prop: value }  - the tuning that differs from the scene defaults
var _overrides := {}
var _base := {}   ## the defaults that aren't the scripts' own (start_from): MAIN in an exported game, else none
## section -> { prop: value }: numbers the host holds while you're online in their game (NetTuning).
## They win over your own tuning, are never saved, and go when you leave (release_held).
var _held := {}
## section -> Label: a line some sections show over their knobs, worked out from them (lab_readout)
var _readouts := {}
## "section/prop" -> { "set_ui": Callable, "label": Label, "row": its whole line }
var _rows := {}
## [section, a small title Label or a fold's "Section/Group" key, the "section/prop" keys under it]:
## a title or a fold hides when all its rows do
var _titles := []
var _save_in := -1.0
var _say_on_open := ""      ## said the next time the panel opens (something that happened as the game started)
var _poll_in := 0.5
var _last_file_text := ""
var _syncing_ui := false
var _folded := {}          ## "Section/Group" -> folded? (only what you changed; the rest follows fold_by_default)
var _fold_boxes := {}      ## "Section/Group" -> the box holding its rows
var _fold_headers := {}    ## "Section/Group" -> its header button
const PRESETS_FOLD := ["Lab panel", "Presets"]   ## the presets fold, remembered like the groups
var _presets_head: Button
var _presets_box: VBoxContainer
# The panel is built lazily: thousands of rows cost ~1 s, and every arena load re-binds.
# A load only marks the tabs stale; opening the Lab builds them, each tab's rows on first view.
var _tabs_dirty := true
var _tab_fill: Array = []  ## per tab: [its list, its sections, filled yet?]

var _panel_root: Control
var _stats_label: Label
var _panel_stats: Label
var _tabs: TabContainer
var _tab_buttons: HFlowContainer   ## every tab as a button, wrapping, so none hide in an overflow
var _tab_group := ButtonGroup.new()
var _preset_name: LineEdit
var _preset_list: OptionButton
var _mode_list: OptionButton
var _status: Label
var _search: LineEdit
var _search_view: ScrollContainer   ## replaces the tabs while you search
var _search_list: VBoxContainer
var _search_rows := {}              ## like _rows, for the rows in the search results
var _ab := {"on": "", "a": {}, "b": {}}   ## A/B compare: which slot you're on ("" = off) and each slot's tuning
var _ab_button: Button
var _ab_stop: Button
var _ab_tag: Label
var _slow_tag: Label


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(LabKnobs.GROUP)   # (its own knobs too: lab_section below)
	condition_tuning = ConditionTuning.new()
	condition_tuning.name = "ConditionTuning"
	add_child(condition_tuning)
	_use_files = not SafeFile.scripted_run()
	if OS.has_feature("template"):
		for p: String in ["ACTIVE_PATH", "PRESET_DIR", "FOLDS_PATH", "AB_PATH"]:
			set(p, String(get(p)).replace("res://lab", "user://lab"))
		ACTIVE_PATH = "user://lab/changes.json"
		AB_PATH = "user://lab/ab_changes.json"
		start_from(_read_json(MAIN_PACKED))
		print("Lab: starts from MAIN, %d settings" % _base.values().reduce(func(n: int, s: Dictionary) -> int: return n + s.size(), 0))
		_drop_dev_helpers.call_deferred()
	_build_ui()
	kit = LabEnemyTabs.new(self)
	viz = DebugViz.new()
	viz.name = "DebugViz"
	add_child(viz)
	var cmds := ConsoleCommands.new()
	cmds.name = "ConsoleCommands"
	add_child(cmds)
	if _use_files:
		_overrides = _first_tuning(ACTIVE_PATH, PRESET_DIR)
		_last_file_text = _read_text(ACTIVE_PATH)
		var fd: Variant = _read_json(FOLDS_PATH).get("folds", {})
		if fd is Dictionary:
			for k: Variant in fd:
				var fk := String(k)
				for old: String in MOVED_SECTIONS:   # (a renamed section keeps its folds)
					if fk.begins_with(old + "/"):
						fk = MOVED_SECTIONS[old] + fk.substr(old.length())
				_folded[fk] = bool(fd[k])
			_show_presets_fold()   # (the panel was built before your folds were read)
		var ab := _read_json(AB_PATH)
		if ab.get("on", "") in ["a", "b"] and ab.get("a") is Dictionary and ab.get("b") is Dictionary:
			ab["a"] = _moved(ab["a"])
			ab["b"] = _moved(ab["b"])
			_ab = ab
	_sync_ab_ui()
	_refresh_presets()
	_set_open(false)
	_bind_globals.call_deferred()   # (once every autoload has started)


## Before any level (the main menu): the always-there parts' knobs, with your tuning and your
## Settings on them (the sky, sound, music, controller, window). A level with a player binds
## them again with everything else (_bind_scene).
func _bind_globals() -> void:
	if is_instance_valid(_player):
		return
	_sections.clear()
	_section_order.clear()
	if _engine_settings == null:
		_engine_settings = EngineSettings.new()
	_gather(true)   # (the autoloads' sections: the sky, sound, music, controller, window...)
	_apply_all()
	_tabs_dirty = true


## The exported game has no editor to talk to: take out the godot_ai editor bridge (it
## would hook every log line and input event for nothing). Its own exit cleanup unhooks it.
func _drop_dev_helpers() -> void:
	var h := get_node_or_null("/root/_mcp_game_helper")
	if h != null:
		h.queue_free()



## The PLAY list is built from Modes (the one list of ways to play), not typed out here.
func _validate_property(property: Dictionary) -> void:
	if property["name"] == "play_mode":
		property["hint"] = PROPERTY_HINT_ENUM
		property["hint_string"] = ModesScript.lab_hint()

# ---------------------------------------------------------------- loop

func _process(delta: float) -> void:
	# (Re)bind whenever a scene with a player appears (start, reload, scene change).
	if not is_instance_valid(_player):
		_player = Players.local()
		if _player != null:
			_bind_scene()
			_unstick_pause()

	_update_stats()
	_slow_tag.visible = Fx.key_slowmo()
	if _slow_tag.visible:
		_slow_tag.text = "slow-mo %sx   ·   F3 to stop" % String.num(Fx.slowmo_key_speed, 2)

	if _save_in > 0.0:
		_save_in -= delta
		if _save_in <= 0.0:
			_write_active()

	if _use_files:
		_poll_in -= delta
		if _poll_in <= 0.0:
			_poll_in = 0.5
			_poll_active_file()


func _exit_tree() -> void:
	if _save_in > 0.0:   # (quitting right after a change: still saved)
		_save_in = -1.0
		_write_active()


func _input(event: InputEvent) -> void:
	var toggle: bool = event.is_action_pressed("lab_toggle") if InputMap.has_action("lab_toggle") \
		else (event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F1)
	if toggle:
		_set_open(not is_open)
		get_viewport().set_input_as_handled()
	# F2 flips a running A/B; it only starts one from inside the Lab (no surprise A/B mid-game).
	elif event.is_action_pressed("ab_flip") and (ab_slot() != "" or is_open):
		ab_swap()
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action_pressed("ui_cancel"):
		_set_open(false)
		get_viewport().set_input_as_handled()


func _set_open(open: bool) -> void:
	is_open = open
	if open:
		_ensure_tabs()
		_refresh_row("Lab", "play_mode")   # (a door or the menu may have changed the place since)
		_warn_stale()
		if _say_on_open != "":
			_flash_status(_say_on_open)
			_say_on_open = ""
	_panel_root.visible = open
	_stats_label.visible = show_stats and not open
	Screens.settle()   # (opened over the pause menu, that one still has the game)


func set_console_open(open: bool) -> void:
	_console_open = open
	Screens.settle()


# ---------------------------------------------------------------- sections

func _bind_scene() -> void:
	_sections.clear()
	_section_order.clear()
	if _engine_settings == null:
		_engine_settings = EngineSettings.new()

	_gather(false)   # (everything that declares its knobs: LabKnobs, in tree order)
	kit.build()

	_apply_all()
	_tabs_dirty = true
	_ensure_tabs()   # only builds if the Lab is open (a load with it closed costs nothing)


## Every section from the things that declare their knobs (LabKnobs): the nodes in its group, in
## tree order (the autoloads first), each in its own section and tab, plus what each brings
## through lab_sections(); nodes sharing a section share it (all the level's hazards). `globals`:
## only the autoloads (no level yet).
func _gather(globals: bool) -> void:
	_places = LabLayout.places()
	_group_tab.clear()
	for e: String in _places:
		if e.contains("/"):
			_group_tab[e] = _places[e][0]
	_left_out.clear()
	_knobs_read.clear()
	var found := {}   # section -> [objects, tab, fight] (in the order first seen)
	var add := func(section: String, objs: Array, tab: String, fight: bool) -> void:
		if section == "":
			return
		if not found.has(section):
			found[section] = [[], tab, fight]
		(found[section][0] as Array).append_array(objs)
	var root := get_tree().root
	for n: Node in get_tree().get_nodes_in_group(LabKnobs.GROUP):
		if globals and n.get_parent() != root:
			continue
		var w: Array = LabKnobs.of(n)
		if not (globals and n == self):   # (the Lab's own Play section: with a level)
			add.call(w[0], [n], w[1], w[2])
		if n.has_method("lab_sections"):
			for e: Array in n.call("lab_sections"):
				add.call(String(e[0]), e[1], String(e[2]), bool(e[3]))
				if e.size() > 4:
					_left_out[String(e[0])] = e[4]
	for section: String in found:
		_add_section(section, found[section][0], found[section][1], found[section][2])


# ---------------------------------------------------------------- the Lab's own knobs (LabKnobs)

var lab_section := "Lab"   ## its own knobs: the play mode, every door, every enemy... (shown as "Play")
var lab_tab := "Testing"


## Its other sections: the engine, then with a level the debug views and the conditions (the
## shared numbers, then each condition and reaction file: docs/conditions.md).
func lab_sections() -> Array:
	var out: Array = [["Engine", [_engine_settings], "Testing", false]]
	if not is_instance_valid(_player):
		return out
	out.append(["Debug", [viz], "Testing", false])
	out.append(["Conditions", [condition_tuning], "Status effects", false])
	for d in ConditionBook.main().conditions:
		if d != null:
			out.append(["Condition: " + d.label(), [d], "Status effects", false])
	for r in ConditionBook.main().reactions:
		if r != null:
			out.append(["Reaction: " + r.label(), [r], "Status effects", false])
			if r.burst and r.ring != null:
				out.append(["Reaction: %s ring" % r.label(), [r.ring], "Status effects", false])
	return out


var condition_tuning: ConditionTuning   ## the Status effects tab's shared numbers (Conditions' statics)
var kit: LabEnemyTabs   ## the kit fight's tabs (scripts/lab/lab_enemy_tabs.gd)


## A kit fight was built (or built again by a retry) after the scene was bound: its parts get
## their sections now, with the Lab's numbers on them.
func bind_fight() -> void:
	kit.bind_fight()


## Rebuilds the kit tabs once this frame.
func fighters_changed() -> void:
	kit.fighters_changed()


var _left_out := {}   ## section -> its knobs that mean nothing here (a 5th entry in lab_sections())


## `tab`: the Lab tab it sits in (empty: a tab of its own). `fight`: changing it
## changes the fight itself (a run with it changed sets no best time).
func _add_section(section: String, objects: Array, tab := "", fight := false) -> void:
	var objs := objects.filter(func(o: Variant) -> bool: return o != null and is_instance_valid(o))
	if objs.is_empty():
		return
	if tab != "":
		_section_tab[section] = tab
	if fight and not _fight_sections.has(section):
		_fight_sections.append(section)
	var props := _knobs_of(objs[0], section)
	for o: Object in objs:
		_remember(o, props)
	_sections[section] = {"objects": objs, "props": _grouped(objs[0], section, props)}
	_section_order.append(section)


# Its settings under their group headings: the same for every enemy or effect of a kind, so sorted once per bind (20+ enemies
# each bring several sections); a section with its own order is sorted on its own.
func _grouped(o: Object, section: String, props: Array) -> Array:
	if not o is Resource or LabLayout.SPLITS.has(section) or section.ends_with(" hit sparks"):
		return LabLayout.regroup(section, props)
	var key := ["grouped", o.get_script(), _left_out.get(section, [])]
	if not _knobs_read.has(key):
		_knobs_read[key] = LabLayout.regroup(section, props)
	return _knobs_read[key]


## The knobs of a kind of effect, read once per bind (each enemy, weapon and explosion has its own of the
## same few kinds): the script and what's left out of it -> its settings.
var _knobs_read := {}


## What of `o` shows in the Lab: its settings under their group headings, in order.
func _knobs_of(o: Object, section: String) -> Array[Dictionary]:
	var key := [o.get_script(), _left_out.get(section, [])]
	if o is Resource and _knobs_read.has(key):
		return _knobs_read[key]
	# Godot lists a derived script's properties before its base script's; flip the script
	# blocks so shared settings (e.g. every boss's Body / Rhythm / Stun) come first.
	var cur: Array = []
	var blocks: Array = [cur]
	var script_blocks: Array = []
	var placed := false   # inside a "Placed" group: that one piece's own settings, not tuning
	for info: Dictionary in o.get_property_list():
		var usage: int = info["usage"]
		if usage & PROPERTY_USAGE_CATEGORY:   # a class/script boundary ends any engine group (e.g. "Editor Description")
			placed = false
			cur = [{"name": "", "usage": PROPERTY_USAGE_CATEGORY}]
			if String(info.get("hint_string", "")).ends_with(".gd"):
				script_blocks.push_front(cur)
			else:
				blocks.append(cur)
			continue
		if usage & PROPERTY_USAGE_GROUP:
			placed = info["name"] in [PLACED_GROUP, POSE_GROUP]
			if not placed:
				cur.append(info)
		elif placed:
			continue
		elif usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_EDITOR and SUPPORTED.has(info["type"]) \
				and not String(info["name"]) in (_left_out.get(section, []) as Array):
			cur.append(info)
	var props: Array[Dictionary] = []
	for block: Array in blocks + script_blocks:
		for info: Dictionary in block:
			props.append(info)
	# Drop group headers with nothing under them (engine groups like "Process", "Transform").
	var cleaned: Array[Dictionary] = []
	for i in props.size():
		var is_group: bool = props[i]["usage"] & PROPERTY_USAGE_GROUP
		var next_is_prop: bool = i + 1 < props.size() and not (props[i + 1]["usage"] & (PROPERTY_USAGE_GROUP | PROPERTY_USAGE_CATEGORY))
		if props[i]["usage"] & PROPERTY_USAGE_CATEGORY:
			continue
		if not is_group or next_is_prop:
			cleaned.append(props[i])
	if o is Resource:
		_knobs_read[key] = cleaned
	return cleaned


## Keeps `o`'s own values of these knobs the first time it's seen (null in the Lab = back to them;
## the Lab itself survives reloads).
func _remember(o: Object, props: Array) -> void:
	if _orig.has(o.get_instance_id()):
		return
	var vals := {}
	for info: Dictionary in props:
		if not (info["usage"] & PROPERTY_USAGE_GROUP):
			vals[info["name"]] = o.get(info["name"])
	_orig[o.get_instance_id()] = vals


func _prop_info(section: String, prop: String) -> Dictionary:
	if not _sections.has(section):
		return {}
	for info: Dictionary in _sections[section]["props"]:
		if info["name"] == prop and not (info["usage"] & PROPERTY_USAGE_GROUP):
			return info
	return {}


## Set one property on every object in a section (null value = back to each object's original).
func _apply(section: String, prop: String, value: Variant) -> void:
	if _held.has(section) and (_held[section] as Dictionary).has(prop):   # (online: the host's number)
		value = _held[section][prop]
	for o: Variant in _sections[section]["objects"]:   # untyped: an enemy in it may be gone
		if not is_instance_valid(o):
			continue
		var v: Variant = value
		if v == null:
			v = _start_value(section, prop, o)
		v = Settings.on_top(section, prop, v)   # (a player setting on this knob goes on top: SettingDef)
		o.set(prop, v)


## Scene defaults + current overrides, for every known property.
func _apply_all() -> void:
	for section: String in _section_order:
		_apply_section(section)


## Every knob of one section on the game: its Lab value, or the original.
func _apply_section(section: String) -> void:
	var ov: Dictionary = _overrides.get(section, {})
	for info: Dictionary in _sections[section]["props"]:
		if info["usage"] & PROPERTY_USAGE_GROUP:
			continue
		var prop: String = info["name"]
		_apply(section, prop, _from_json(ov[prop], info["type"]) if ov.has(prop) else null)


## The knob's value as the Lab has it (a player setting on it is not counted: the game gets
## the two together, the Lab shows and saves its own).
func current_value(section: String, prop: String) -> Variant:
	if Settings.works_on(section, prop):
		return lab_value(section, prop)
	var objs: Array = _sections[section]["objects"]
	return (objs[0] as Object).get(prop)


## The Lab's own value for a knob: online, the host's; else your tuning; else the default.
## Null if the knob isn't known yet (its section not bound) and you haven't tuned it.
func lab_value(section: String, prop: String) -> Variant:
	if _held.has(section) and (_held[section] as Dictionary).has(prop):
		return _held[section][prop]
	var info := _prop_info(section, prop)
	var ov: Dictionary = _overrides.get(section, {})
	if ov.has(prop):
		return _from_json(ov[prop], info["type"]) if not info.is_empty() else ov[prop]
	return default_value(section, prop) if not info.is_empty() else (_base.get(section, {}) as Dictionary).get(prop)


## Set a knob again as the Lab has it (a player setting on it changed: Settings).
func reapply(section: String, prop: String) -> void:
	var info := _prop_info(section, prop)
	if info.is_empty():
		return
	var ov: Dictionary = _overrides.get(section, {})
	_apply(section, prop, _from_json(ov[prop], info["type"]) if ov.has(prop) else null)


func default_value(section: String, prop: String) -> Variant:
	var objs: Array = _sections[section]["objects"]
	return _start_value(section, prop, objs[0])


## What a setting starts at on this object: MAIN's number in an exported game, else what its script or scene has.
func _start_value(section: String, prop: String, o: Object) -> Variant:
	var was: Variant = _orig[o.get_instance_id()].get(prop)
	var main: Dictionary = _base.get(section, {})
	return _from_json(main[prop], typeof(was)) if main.has(prop) and was != null else was


## Your tuning as the game starts. The project fresh from GitHub has none yet (active.json isn't in it): then it's the
## MAIN preset, how the game is meant to be. It becomes a file of its own with the first change. (An exported game has MAIN
## underneath already: start_from; nothing there says so twice.)
func _first_tuning(active: String, presets: String) -> Dictionary:
	if FileAccess.file_exists(active) or OS.has_feature("template"):
		if not _is_broken(active):
			return _moved(_read_json(active))
		SafeFile.read_json(active)   # (keeps a copy: the next change writes over the broken one)
		_say_on_open = "%s wouldn't read (a typo in it?). A copy is kept beside it; you're on the MAIN preset now" % active.get_file()
		if OS.has_feature("template"):   # (MAIN is underneath already)
			return {}
	var main := _moved(_read_json(presets + "/MAIN.json"))
	(main.get("Lab", {}) as Dictionary).erase("play_mode")   # (where you were, not a number)
	return main


## These saved values ({ "Section": { "property": value } }, a preset) are the defaults from now on.
func start_from(values: Dictionary) -> void:
	_base = _moved(values.duplicate(true))
	(_base.get("Lab", {}) as Dictionary).erase("play_mode")   # (where you were, not a number)


## A section's numbers that aren't its script's own, for what reads them before the section is bound (the main menu).
func tuning_of(section: String) -> Dictionary:
	return (_base.get(section, {}) as Dictionary).merged(_overrides.get(section, {}), true)


## Public: change a setting from code (tests, tools). Same path as the UI.
func set_value(section: String, prop: String, value: Variant) -> void:
	var info := _prop_info(section, prop)
	if info.is_empty():
		push_warning("Lab: unknown setting %s/%s" % [section, prop])
		return
	_apply(section, prop, value)
	get_tree().call_group(&"pop_ups", "queue_redraw")   # (what's on screen shows the change at once, paused too)
	if _not_saved(section, prop):   # (a switch that's only for now: the next start has it as it was)
		_refresh_row(section, prop)
		return
	var ov: Dictionary = _overrides.get(section, {})
	if value == null or (_same(value, default_value(section, prop)) and not (section == "Gun motion" and prop == "run_pullback" and ov.has("move_lean"))):   # (Run Pullback at 1 beside a tuned Movement Sway stays saved, or the next start would carry Movement Sway into it again: _moved)
		ov.erase(prop)
	else:
		ov[prop] = _to_json(value)
	if ov.is_empty():
		_overrides.erase(section)
	else:
		_overrides[section] = ov
	_refresh_row(section, prop)
	_save_in = 0.3




## A knob its object keeps for this session only (its lab_not_saved() lists it): changing it is
## never written to active.json, so the game always starts with it as its script has it.
func _not_saved(section: String, prop: String) -> bool:
	var objs: Array = (_sections.get(section, {}) as Dictionary).get("objects", [])
	for o: Object in objs:
		if is_instance_valid(o) and o.has_method("lab_not_saved") and (o.call("lab_not_saved") as PackedStringArray).has(prop):
			return true
	return false

## Online in someone else's game: their numbers ({ "Section/knob": value }) win over yours
## until release_held(). Knobs that aren't yours (or don't exist here) are skipped.
func hold(values: Dictionary) -> void:
	var had := _held
	_held = {}
	for key: String in values:
		var section := key.get_slice("/", 0)
		var prop := key.get_slice("/", 1)
		if _is_players(section) and not _prop_info(section, prop).is_empty():
			(_held.get_or_add(section, {}) as Dictionary)[prop] = values[key]
	for section: String in had:   # (a knob the host no longer sends: back to yours)
		for prop: String in had[section]:
			if _sections.has(section) and not (_held.get(section, {}) as Dictionary).has(prop):
				_apply(section, prop, _from_json(_overrides[section][prop], _prop_info(section, prop)["type"]) if (_overrides.get(section, {}) as Dictionary).has(prop) else null)
	for section: String in _held:
		for prop: String in _held[section]:
			_apply(section, prop, null)
	_refresh_all_rows()


## Back to your own numbers (you left their game).
func release_held() -> void:
	if _held.is_empty():
		return
	_held = {}
	_apply_all()
	_refresh_all_rows()


func held(section: String, prop: String) -> bool:
	return (_held.get(section, {}) as Dictionary).has(prop)


## Your numbers (the player's own sections: you, your guns, sword, punches, moves, items)
## for these knob names: { "Section/knob": value }.
func player_values(knobs: Array) -> Dictionary:
	var out := {}
	for section: String in _section_order:
		if not _is_players(section):
			continue
		for info: Dictionary in _sections[section]["props"]:
			if not (info["usage"] & PROPERTY_USAGE_GROUP) and knobs.has(String(info["name"])):
				out["%s/%s" % [section, info["name"]]] = current_value(section, String(info["name"]))
	return out


## A section of the player's own (you, a gun's stats, a blade's, a swung weapon's, a move, an item).
func _is_players(section: String) -> bool:
	if not _sections.has(section) or _player == null:
		return false
	var objs: Array = _sections[section]["objects"]
	if objs.size() != 1 or not is_instance_valid(objs[0]):
		return false
	var o: Object = objs[0]
	return o is WeaponStats or o is BladeStats or o is MeleeStats or o == _player or (o is Node and _player.is_ancestor_of(o as Node))

func reset_section(section: String) -> void:
	if not _sections.has(section):   # (not in this scene: its knobs can't be set, so drop its changes directly)
		if _overrides.erase(section):
			_save_in = 0.3
		return
	for prop: String in (_overrides.get(section, {}) as Dictionary).keys():
		set_value(section, prop, null)


## Everything back to its original, but not what you're playing (that's a pick, not tuning).
func reset_all() -> void:
	var playing := effective_play_mode()
	var picked: bool = (_overrides.get("Lab", {}) as Dictionary).has("play_mode")
	for section: String in _overrides.keys():
		if section != "Lab":
			reset_section(section)
			continue
		for prop: String in (_overrides[section] as Dictionary).keys():
			if prop != "play_mode":
				set_value(section, prop, null)
	if picked:
		choose_mode(playing)


# ---------------------------------------------------------------- json

func _to_json(v: Variant) -> Variant:
	if v is Color:
		return "#" + (v as Color).to_html(true)
	return v


func _from_json(v: Variant, type: int) -> Variant:
	match type:
		TYPE_INT:
			return int(v)
		TYPE_FLOAT:
			return float(v)
		TYPE_BOOL:
			return bool(v)
		TYPE_COLOR:
			return Color.html(str(v)) if Color.html_is_valid(str(v)) else Color.WHITE
	return v


func _same(a: Variant, b: Variant) -> bool:
	if a is float or b is float:
		return is_equal_approx(float(a), float(b))
	if a is Color and b is Color:
		return (a as Color).is_equal_approx(b)
	return a == b


func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)


## The tuning written in this text: an empty one is no tuning ({}), one with a mistake in it is null.
func _parse(text: String) -> Variant:
	if text.strip_edges().is_empty():
		return {}
	var json := JSON.new()   # (not JSON.parse_string: a typo in a file edited by hand is no error of the game's)
	return json.data if json.parse(text) == OK and json.data is Dictionary else null


## There is something in the file, and it isn't a tuning.
func _is_broken(path: String) -> bool:
	return _parse(_read_text(path)) == null


func _read_json(path: String) -> Dictionary:
	var data: Variant = _parse(_read_text(path))
	if data == null:
		push_warning("Lab: could not parse %s" % path)
		return {}
	return data


func _write_json(path: String, data: Dictionary) -> String:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var text := JSON.stringify(data, "  ", true) + "\n"
	if not SafeFile.write_text(path, text):
		return ""
	return text


func _write_active() -> void:
	if _use_files:
		var text := _write_json(ACTIVE_PATH, _overrides)
		# A failed write must not look like an outside edit (the poll would reload the old file).
		_last_file_text = text if text != "" else _read_text(ACTIVE_PATH)


func _poll_active_file() -> void:
	var text := _read_text(ACTIVE_PATH)
	if text == _last_file_text:
		return
	_last_file_text = text
	var data: Variant = _parse(text)
	if data == null:
		SafeFile.read_json(ACTIVE_PATH)   # (keeps a copy: the next change here writes over it)
		_flash_status("active.json has a JSON error - ignored, a copy is kept beside it")
		return
	_overrides = _moved(data)   # (old knob names in it: renamed, as at startup)
	if is_instance_valid(_player):
		_apply_all()
		_refresh_all_rows()
	_flash_status("Reloaded tuning from active.json")


# ---------------------------------------------------------------- stale tuning

var _all_names := {}        ## every property name the project's scripts declare (built once, on demand)
var _stale_warned := false


## Saved values whose setting doesn't exist anymore (renamed or removed): "Section/prop".
## A value for something that isn't in this scene (another boss's knob) is fine: only a
## name that no script in the project has counts. Stale values stay in the file (nothing
## is lost) until drop_stale(). `overrides`: a preset's data (default: the live tuning).
func stale_keys(overrides: Variant = null) -> Array:
	var data: Dictionary = overrides if overrides is Dictionary else _overrides
	var out := []
	for section: String in data:
		if not data[section] is Dictionary:
			continue
		for prop: String in data[section]:
			if _prop_info(section, prop).is_empty() and not _project_names().has(prop):
				out.append("%s/%s" % [section, prop])
	return out


## Forget the stale values (console: stale_drop). Returns how many went.
func drop_stale() -> int:
	var gone := stale_keys()
	for key: String in gone:
		var parts := key.split("/")
		(_overrides[parts[0]] as Dictionary).erase(parts[1])
		if (_overrides[parts[0]] as Dictionary).is_empty():
			_overrides.erase(parts[0])
	if not gone.is_empty():
		_write_active()
	_stale_warned = false
	return gone.size()


## Once a session, when the Lab opens: say so if saved tuning points at nothing.
func _warn_stale() -> void:
	if _stale_warned or not is_instance_valid(_player):   # (main menu: nothing bound to check against)
		return
	_stale_warned = true
	var st := stale_keys()
	if not st.is_empty():
		_flash_status("%d saved value(s) match no setting anymore (renamed?): %s  -  console: stale_drop" % [st.size(), ", ".join(st.slice(0, 4))])


func _project_names() -> Dictionary:
	if _all_names.is_empty():
		_scan_names("res://scripts")
	return _all_names


func _scan_names(dir_path: String) -> void:
	for d: String in DirAccess.get_directories_at(dir_path):
		_scan_names(dir_path.path_join(d))
	for f: String in DirAccess.get_files_at(dir_path):
		# Exported games list scripts as .gdc / .gd.remap: load them by their .gd name.
		var file := f.trim_suffix(".remap")
		if file.ends_with(".gdc"):
			file = file.trim_suffix(".gdc") + ".gd"
		if not file.ends_with(".gd"):
			continue
		var s := load(dir_path.path_join(file)) as Script
		if s == null:
			continue
		for p: Dictionary in s.get_script_property_list():
			_all_names[String(p["name"])] = true


# ---------------------------------------------------------------- presets

func _refresh_presets() -> void:
	_preset_list.clear()
	var dir := DirAccess.open(PRESET_DIR)
	if dir == null:
		return
	for f in dir.get_files():
		if f.ends_with(".json"):
			_preset_list.add_item(f.get_basename())


func _save_preset() -> void:
	save_preset(_preset_name.text)


func _load_preset() -> void:
	if _preset_list.selected >= 0:
		load_preset(_preset_list.get_item_text(_preset_list.selected))


## Knobs that moved (section/name) -> where they are now. Saved tuning and presets made
## before the move still load: the old key becomes the new one.
## Sections renamed: old name -> new (saved tuning under the old name moves over).
const MOVED_SECTIONS := {"Weapon": "Assault rifle"}

const MOVED := {
	"Sword/momentum": "Speed damage/speed_damage",   # (2026-12-22: one rule for every weapon)
	"Sword/max_mult_speed": "Speed damage/x2_speed",
	"Sword/top_mult_speed": "Speed damage/x3_speed",
	"Sword/momentum_memory": "Speed damage/speed_memory",
	"FX/explosion_sparks": "Explosion sparks/count",   # (2026-12-16: every burst of sparks has its own settings)
	"FX/explosion_spark_size": "Explosion sparks/size",
	"FX/explosion_spark_opacity": "Explosion sparks/opacity",
	"FX/explosion_spark_time": "Explosion sparks/time",
	"Loadout/swap_time": "Switching/swap_time",   # (2026-12-13: switching is the holder's, the Arsenal)
	"Controller/assist_rifle": "Assault rifle/aim_assist",   # (2026-12-11: each gun's aim assist is in its stats)
	"Controller/assist_shotgun": "Shotgun/aim_assist",
	"Controller/assist_rail": "Rail/aim_assist",
	"Controller/assist_sniper": "Sniper/aim_assist",
	"Player/heals": "Heal flask/charges_max",
	"Player/heal_amount": "Heal flask/amount",
	"Player/heal_time": "Heal flask/use_time",
	"Player/heal_move_mult": "Heal flask/use_move_mult",
	"Player/hit_cancels_heal": "Heal flask/hit_cancels",
	"Loadout/shotgun_enabled": "Shotgun/in_loadout",
	"Loadout/rail_enabled": "Rail/in_loadout",
	"Player/dash_speed": "Dash/dash_speed",
	"Player/dash_time": "Dash/dash_time",
	"Player/dash_exit_speed": "Dash/dash_exit_speed",
	"Player/dash_charges_max": "Dash/dash_charges_max",
	"Player/dash_recharge": "Dash/dash_recharge",
	"Player/perfect_dodge": "Dash/perfect_dodge",
	"Player/perfect_dodge_window": "Dash/perfect_dodge_window",
	"Player/perfect_dodge_slowmo": "Dash/perfect_dodge_slowmo",
	"Player/perfect_dodge_time": "Dash/perfect_dodge_time",
	"Player/perfect_dodge_refund": "Dash/perfect_dodge_refund",
	"Player/souls_dash_charges": "Dash/souls_dash_charges",
	"Player/souls_dash_recharge": "Dash/souls_dash_recharge",
	"Player/dash_iframes": "Dash/dash_iframes",
	"Player/slam_enabled": "Slam/slam_enabled",
	"Player/slam_min_height": "Slam/slam_min_height",
	"Player/slam_speed": "Slam/slam_speed",
	"Player/slam_keep_horizontal": "Slam/slam_keep_horizontal",
	"Player/slam_radius": "Slam/slam_radius",
	"Player/slam_damage": "Slam/slam_damage",
	"Player/slam_slide_ratio": "Slam/slam_slide_ratio",
	"Player/slam_slide_max": "Slam/slam_slide_max",
	"Player/mantle_enabled": "Mantle/mantle_enabled",
	"Player/mantle_reach": "Mantle/mantle_reach",
	"Player/mantle_min_height": "Mantle/mantle_min_height",
	"Player/mantle_time": "Mantle/mantle_time",
	"Player/mantle_exit_speed": "Mantle/mantle_exit_speed",
	"Player/mantle_feel": "Mantle/mantle_feel",
	"Player/mantle_nod_deg": "Mantle/mantle_nod_deg",
	"Player/mantle_roll_deg": "Mantle/mantle_roll_deg",
	"Player/wallrun_min_speed": "Wall-run/wallrun_min_speed",
	"Player/wallrun_max_time": "Wall-run/wallrun_max_time",
	"Player/wallrun_gravity_scale": "Wall-run/wallrun_gravity_scale",
	"Player/wall_kick": "Wall-run/wall_kick",
	"Player/wall_jump_up": "Wall-run/wall_jump_up",
	"Player/saved_air_jump": "Air jump/saved_air_jump",
	"Player/double_jump": "Double jump/double_jump",
	"Player/double_jump_velocity": "Double jump/double_jump_velocity",
	"Player/double_jump_steer": "Double jump/double_jump_steer",
	"Player/slide_min_speed": "Slide/slide_min_speed",
	"Player/slide_boost": "Slide/slide_boost",
	"Player/slide_boost_cooldown": "Slide/slide_boost_cooldown",
	"Player/slide_friction": "Slide/slide_friction",
	"Player/slide_steer": "Slide/slide_steer",
	"Player/slope_accel": "Slide/slope_accel",
	"Player/slide_end_speed": "Slide/slide_end_speed",
	"Player/slide_jump_bonus": "Slide/slide_jump_bonus",
	"Player/crouch_enabled": "Slide/crouch_enabled",
	"Player/crouch_speed": "Slide/crouch_speed",
}


## Settings that are gone with nothing in their place: a saved value for one is left out when it's read.
const GONE: PackedStringArray = [
	"Sword/max_mult", "Sword/top_mult",   # (2026-12-22: the steps are x2, x3, x4, the same for every weapon)
	"Grapple/zip_time", "Grapple/max_hook_time", "Grapple/reel_with_forward",   # (2026-12-18: the hook pulls you all the way; holding S swings)
]


static func _moved(ov: Dictionary) -> Dictionary:
	for gone: String in GONE:
		var from: Variant = ov.get(gone.get_slice("/", 0))
		if from is Dictionary and (from as Dictionary).erase(gone.get_slice("/", 1)) and (from as Dictionary).is_empty():
			ov.erase(gone.get_slice("/", 0))
	for old: String in MOVED_SECTIONS:   # (a whole section renamed: its tuning comes along)
		var was: Variant = ov.get(old)
		if was is Dictionary:
			if not ov.get(MOVED_SECTIONS[old]) is Dictionary:
				ov[MOVED_SECTIONS[old]] = {}
			for k: Variant in was:
				if not (ov[MOVED_SECTIONS[old]] as Dictionary).has(k):
					ov[MOVED_SECTIONS[old]][k] = was[k]
			ov.erase(old)
	for old: String in MOVED:
		var o := old.split("/")
		var n := String(MOVED[old]).split("/")
		var sec: Variant = ov.get(o[0])
		if sec is Dictionary and (sec as Dictionary).has(o[1]):
			if not ov.get(n[0]) is Dictionary:
				ov[n[0]] = {}
			ov[n[0]][n[1]] = sec[o[1]]
			(sec as Dictionary).erase(o[1])
			if (sec as Dictionary).is_empty():
				ov.erase(o[0])
	var gr: Variant = ov.get("Assault rifle grenade")   # (2026-12-22: all your damage x10: what they tuned for the air explosion too, once: the new name says it's done)
	if gr is Dictionary and (gr as Dictionary).has("air_blast_damage"):
		if not (gr as Dictionary).has("air_hit_damage"):
			gr["air_hit_damage"] = float(gr["air_blast_damage"]) * 10.0
		(gr as Dictionary).erase("air_blast_damage")
	_split_explosions(ov)
	_split_effects(ov)
	var pl: Variant = ov["Player"] if ov.has("Player") else null   # (2026-12-17: Jump Strength and Gravity became Jump Height and Time To Top: the same jump)
	if pl is Dictionary and ((pl as Dictionary).has("jump_velocity") or (pl as Dictionary).has("gravity")):
		var v := float(pl.get("jump_velocity", 8.8))
		var g := maxf(float(pl.get("gravity", 24.0)), 0.01)
		if not (pl as Dictionary).has("jump_height"):
			pl["jump_height"] = v * v / (2.0 * g) + v * 0.5 / Engine.physics_ticks_per_second   # (what that jump really reached: Player._jump_numbers)
		if not (pl as Dictionary).has("jump_rise_time"):
			pl["jump_rise_time"] = v / g
		(pl as Dictionary).erase("jump_velocity")
		(pl as Dictionary).erase("gravity")
	var dj: Variant = ov.get("Double jump")   # (2026-12-19: Double Jump Strength became a height and a time to top, with the normal jump's other settings: the same double jump)
	if dj is Dictionary and (dj as Dictionary).has("double_jump_velocity"):
		var from: Dictionary = pl if pl is Dictionary else {}
		var top := float(from.get("jump_rise_time", 0.3666667))
		var pull := Player.jump_speed(float(from.get("jump_height", 1.6866667)), top) / top
		var up := float(dj["double_jump_velocity"])
		dj.merge({"double_jump_height": up * up / (2.0 * pull) + up * 0.5 / Engine.physics_ticks_per_second, "double_jump_rise_time": up / pull})
		for same: Array in [["fall_gravity", "double_jump_fall"], ["hang_gravity", "double_jump_hang"], ["hang_speed", "double_jump_hang_speed"], ["variable_jump", "double_jump_short"], ["jump_cut", "double_jump_cut"]]:
			if from.has(same[0]) and not (dj as Dictionary).has(same[1]):
				dj[same[1]] = from[same[0]]
		(dj as Dictionary).erase("double_jump_velocity")
	if pl is Dictionary and (pl as Dictionary).has("air_accel"):   # (2026-12-17: Air Steering in m/s², and its braking split off as Air Braking: the same flight)
		var push := float(pl["air_accel"]) * float(pl.get("air_wish_cap", 9.0))
		if not (pl as Dictionary).has("air_steer"):
			pl["air_steer"] = push
		if not (pl as Dictionary).has("air_brake"):
			pl["air_brake"] = push
		(pl as Dictionary).erase("air_accel")
	var gm: Variant = ov.get("Gun motion")   # (2026-12-17: running forward got its own setting, Run Pullback, out of Movement Sway: it starts where that was)
	if gm is Dictionary and (gm as Dictionary).has("move_lean") and not (gm as Dictionary).has("run_pullback"):
		gm["run_pullback"] = gm["move_lean"]
	return ov


## (2026-12-16) Every enemy shared one way to die, every weapon one kind of hit sparks, most rings and small
## bursts one look; now each has its own. What was tuned for all goes to each.
static func _split_effects(ov: Dictionary) -> void:
	var dies := ["kill_bursts_enabled", "kill_size", "kill_opacity", "kill_fade_out", "kill_light", "kill_ring_size", "kill_ring_width", "bits_opacity", "body_piece_time"]
	for old: Array in [["FX", dies, ": kill"], ["Kill sparks", [], ": kill sparks"], ["Kill chunks", [], ": kill chunks"], ["Kill embers", [], ": kill embers"],
			["Clean cut", [], ": sword kill"], ["Punch kill", [], ": punch kill"], ["Burnt kill", [], ": explosion kill"]]:
		_hand_out(ov, old[0], old[1], LabLayout.KILLS.map(func(t: String) -> String: return t + String(old[2])))
	var hits: Array = LabLayout.SPARKS_OF.keys().filter(func(s: String) -> bool: return s.ends_with(" hit sparks"))
	_hand_out(ov, "Fight feel", ["hit_bits", "hit_bits_speed"], hits)
	_hand_out(ov, "Hit sparks", [], hits)
	_hand_out(ov, "Other ground rings", [], ["Sword plunge ring", "Jump pad ring", "Checkpoint ring", "Falling rock ring", "Recording mark ring", "Winch: crash ring",
		"Reaction: Chain shock ring", "Reaction: Flare ring", "Reaction: Shatter ring", "Reaction: Spike ring", "Reaction: Steam ring", "Reaction: Thaw ring"])
	_hand_out(ov, "FX", ["bullet_softness"], ["Pistol shots", "Assault rifle shots", "Shotgun shots", "Sniper shots", "Rail shots"])   # (2026-12-17: each gun's bullets their own softness)
	_hand_out(ov, "Small bursts", [], ["Heal flask burst sparks", "Lava burn burst sparks", "Breaking cover burst sparks", "Boss kill confetti", "Leprechaun gold sparks"])


## What was tuned in `from` (these settings of it; none named = all) goes to every section in `to` and is gone
## from there. One already tuned in its new place stays.
static func _hand_out(ov: Dictionary, from: String, names: Array, to: Array) -> void:
	var had: Variant = ov[from] if ov.has(from) else null
	if not had is Dictionary:
		return
	var moving := {}
	for k: String in (had as Dictionary).keys():
		if names.is_empty() or names.has(k):
			moving[k] = had[k]
			(had as Dictionary).erase(k)
	if (had as Dictionary).is_empty():
		ov.erase(from)
	if moving.is_empty():
		return
	for s: String in to:
		var now: Dictionary = ov.get(s, {})
		now.merge(moving)
		ov[s] = now


## Everything that explodes: how many metres its blast was when all explosions shared one set of settings (or what it was
## set to: EXPLOSION_REACH).
const EXPLOSION_SIZES := {"Assault rifle grenade explosion": 3.5, "Assault rifle grenade air explosion": 6.0, "Bomb launcher explosion": 4.0, "Fire bow explosion": 2.5,
	"Barrel explosion": 4.5, "Mine explosion": 3.5, "Gunner rock explosion": 2.5, "Gunner falling star explosion": 1.8, "Gunner oil glob explosion": 2.5}
const EXPLOSION_REACH := {"Assault rifle grenade explosion": ["Assault rifle grenade", "blast_radius"], "Assault rifle grenade air explosion": ["Assault rifle grenade", "air_blast_radius"],
	"Bomb launcher explosion": ["Bomb launcher shots", "blast_radius"], "Fire bow explosion": ["Fire bow shots", "blast_radius"]}


## (2026-12-16) Every explosion shared one set of settings; now each has its own. What was tuned for all
## goes to each, so they look as they did.
static func _split_explosions(ov: Dictionary) -> void:
	var look := {}
	var all: Variant = ov["FX"] if ov.has("FX") else null
	if all is Dictionary:
		for k: String in (all as Dictionary).keys():
			if k.begins_with("explosion_"):
				look[k] = all[k]
				(all as Dictionary).erase(k)
		if (all as Dictionary).is_empty():
			ov.erase("FX")
	var sparks: Dictionary = ov.get("Explosion sparks", {})
	ov.erase("Explosion sparks")
	if look.is_empty() and sparks.is_empty():
		return
	var thrown: Dictionary = ov.get("Assault rifle grenade", {})   # (its two explosions threw you the same)
	for k: String in ["self_push", "self_push_up", "self_damage"]:
		if thrown.has(k) and not thrown.has("air_" + k):
			thrown["air_" + k] = thrown[k]
	for to: String in EXPLOSION_SIZES:
		var flying := sparks.duplicate()
		var reach := float(EXPLOSION_SIZES[to])
		if EXPLOSION_REACH.has(to):
			var set_to: Dictionary = ov.get(EXPLOSION_REACH[to][0], {})
			var r := float(set_to.get(EXPLOSION_REACH[to][1], reach))
			if not is_equal_approx(r, reach):   # (its own size was changed: as fast as they flew at that size)
				flying.merge({"speed": 26.0, "upward": 3.0})
				reach = r
		for k: String in ["speed", "upward", "max_distance"]:   # (they were for a 3.5 m one; bigger ones threw them that much further)
			if flying.has(k):
				flying[k] = snappedf(float(flying[k]) * reach / 3.5, 0.1)
		for e: Array in [[to, look], [to + " sparks", flying]]:
			if (e[1] as Dictionary).is_empty():
				continue
			var now: Dictionary = ov.get(e[0], {})
			now.merge(e[1])
			ov[e[0]] = now


## Public (console, tools). Returns false if the name is empty.
func save_preset(preset_name: String) -> bool:
	var preset := preset_name.strip_edges().validate_filename()
	if preset.is_empty():
		_flash_status("Type a preset name first")
		return false
	var tuning := _overrides.duplicate(true)   # (the numbers, not where you were)
	(tuning.get("Lab", {}) as Dictionary).erase("play_mode")
	_write_json("%s/%s.json" % [PRESET_DIR, preset], tuning)
	_refresh_presets()
	_flash_status("Saved preset '%s'" % preset)
	return true


## Public. Returns false (and changes nothing) if the preset doesn't exist or won't read.
func load_preset(preset_name: String) -> bool:
	var path := "%s/%s.json" % [PRESET_DIR, preset_name.strip_edges()]
	if not FileAccess.file_exists(path):
		return false
	if _is_broken(path):
		_flash_status("Preset '%s' has a JSON error - nothing changed" % preset_name)
		return false
	var playing := effective_play_mode()
	var picked: bool = (_overrides.get("Lab", {}) as Dictionary).has("play_mode")
	_overrides = _moved(_read_json(path))
	(_overrides.get("Lab", {}) as Dictionary).erase("play_mode")   # (an older one says where you were when you saved it: you stay where you are)
	if picked:
		choose_mode(playing)
	_apply_all()
	_refresh_all_rows()
	_write_active()
	_flash_status("Loaded preset '%s'" % preset_name)
	return true


func preset_names() -> PackedStringArray:
	var names := PackedStringArray()
	for i in _preset_list.item_count:
		names.append(_preset_list.get_item_text(i))
	return names


# ---------------------------------------------------------------- UI

## The panel's layout is a scene (scenes/ui/lab_panel.tscn): rows, buttons, sizes, colours and
## texts are edited there. The code wires it up and fills what comes from data (the PLAY list,
## the presets, the tabs and their knobs).
const PANEL := preload("res://scenes/ui/lab_panel.tscn")
## Every text size and row height comes from its theme (resources/ui/compact_theme.tres), but these:
const CATEGORY_SIZE := 8   ## the blue titles
const NAME_WIDTH := 150.0   ## a setting's name (longer ones are cut)
const PLACES_SIZE := Vector2i(480, 300)   ## the open PLAY list, at most (the screen is 648 high)
var _ui: Control   ## the panel scene's root


## A named part of the panel scene (its unique name, %Name in the scene).
func _ui_part(n: String) -> Node:
	return _ui.get_node("%" + n)


func _build_ui() -> void:
	_ui = PANEL.instantiate()
	add_child(_ui)
	_stats_label = _ui_part("Stats")
	_panel_root = _ui_part("PanelRoot")   # full-screen catcher: clicks never reach the game while the Lab is open
	_panel_stats = _ui_part("PanelStats")
	_mode_list = _ui_part("Modes")
	for pair: Array in _enum_pairs(_own_prop("play_mode")):
		_mode_list.add_item(pair[0], pair[1])
	# The open list: never taller than this (the wheel scrolls the rest).
	var places := _mode_list.get_popup()
	places.max_size = PLACES_SIZE
	places.about_to_popup.connect(func() -> void:   # (the first opening scrolls before the list has its size: again once it has)
		for i in 2:   # (a click comes in before that frame's layout: one is too few)
			await get_tree().process_frame
		if _mode_list.selected >= 0:
			places.scroll_to_item(_mode_list.selected))
	_mode_list.item_selected.connect(func(i: int) -> void:
		if not _syncing_ui:
			set_value("Lab", "play_mode", _mode_list.get_item_id(i)))
	(_ui_part("Restart") as Button).pressed.connect(_restart_scene)
	(_ui_part("Respawn") as Button).pressed.connect(func() -> void:
		if is_instance_valid(_player):
			(_player as Player).respawn())
	(_ui_part("ResetTab") as Button).pressed.connect(func() -> void:
		for s: String in current_tab_sections():
			reset_entry(s))
	(_ui_part("ResetAll") as Button).pressed.connect(reset_all)
	# Presets fold away (two rows the knobs get back); the A/B row stays out.
	_presets_head = _ui_part("PresetsHead")
	_presets_head.pressed.connect(func() -> void:
		set_folded(PRESETS_FOLD[0], PRESETS_FOLD[1], not is_folded(PRESETS_FOLD[0], PRESETS_FOLD[1]))
		_show_presets_fold())
	_presets_box = _ui_part("PresetsBox")
	_preset_name = _ui_part("PresetName")
	(_ui_part("SavePreset") as Button).pressed.connect(_save_preset)
	_preset_list = _ui_part("Presets")
	(_ui_part("LoadPreset") as Button).pressed.connect(_load_preset)
	_ab_button = _ui_part("AbButton")
	_ab_button.pressed.connect(ab_swap)
	_ab_stop = _ui_part("AbStop")
	_ab_stop.pressed.connect(ab_stop)
	_ab_tag = _ui_part("AbTag")   # on the game screen, under the stats
	_slow_tag = _ui_part("SlowTag")   # F3 slow-mo, under the A/B tag
	_status = _ui_part("Status")   # (only while it says something)
	_show_presets_fold()
	_search = _ui_part("Search")
	_search.text_changed.connect(_show_search)
	_tab_buttons = _ui_part("TabButtons")   # every tab as a button, wrapping
	_tabs = _ui_part("Tabs")
	_tabs.tab_changed.connect(_sync_tab_buttons)
	_tabs.tab_changed.connect(_fill_tab)
	_search_view = _ui_part("SearchView")
	_search_list = _ui_part("SearchList")
	_knob_hint = _ui_part("KnobHint")   # what the knob under the mouse does


## Pick what to play from outside a fight (the main menu): no scene sections needed.
## Saved like the PLAY dropdown. Always stored, every mode: the next scene puts back the value
## the Lab first saw where there's no override (a VERTIGO start, then a fight's door, bounced back).
func choose_mode(mode: int) -> void:
	play_mode = mode
	var ov: Dictionary = _overrides.get("Lab", {})
	ov["play_mode"] = mode
	_overrides["Lab"] = ov
	_save_in = 0.3


## Mode to play: the saved choice wins over the live value (it is applied on bind, after the Run starts).
func effective_play_mode() -> int:
	return int((_overrides.get("Lab", {}) as Dictionary).get("play_mode", play_mode))


## A new scene came in: if nothing that pauses the game is open, it must not stay paused
## (a mode switch from an open Lab once left the game frozen).
func _unstick_pause() -> void:
	if Net.is_paused() and not Screens.holds_game():
		Net.set_paused(false)


## PLAY (or Restart): close the Lab and go - you picked something to play.
func _restart_scene() -> void:
	if is_open:
		_set_open(false)
	Fx.clear()
	if get_tree().current_scene != null:
		Transition.reload()


func _own_prop(prop: String) -> Dictionary:
	for info: Dictionary in get_property_list():
		if info["name"] == prop:
			return info
	return {}


## [label, value] of each @export_enum item; "Label:5" sets an explicit value, else values count up.
func _enum_pairs(info: Dictionary) -> Array:
	var out := []
	var next := 0
	for part: String in String(info.get("hint_string", "")).split(",", false):
		var val := int(part.get_slice(":", 1)) if part.contains(":") else next
		out.append([part.get_slice(":", 0), val])
		next = val + 1
	return out


var _status_fade: Tween


func _flash_status(text: String) -> void:
	_status.text = text
	_status.visible = true
	if _status_fade != null:   # (the last message's fade would hide this one early)
		_status_fade.kill()
	var tw := _status.create_tween()
	_status_fade = tw
	_status.modulate.a = 1.0
	tw.tween_interval(2.5)
	tw.tween_property(_status, "modulate:a", 0.0, 0.5)
	tw.tween_callback(_status.hide)


## A drop-down sized by the panel, not by its longest entry (long fight names used to push
## the whole Lab past the right edge of the screen); a long name is cut, the list shows it whole.
func _fit_list(list: OptionButton) -> void:
	list.fit_to_longest_item = false
	list.clip_text = true
	list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	list.custom_minimum_size.x = 120.0


func _show_presets_fold() -> void:
	var folded := is_folded(PRESETS_FOLD[0], PRESETS_FOLD[1])
	_presets_box.visible = not folded
	_presets_head.text = ("▸  PRESETS" if folded else "▾  PRESETS")


# ---------------------------------------------------------------- folding groups

## Is this group (e.g. "Grapple", "Swing") folded in the Lab?
func is_folded(section: String, group: String) -> bool:
	return bool(_folded.get("%s/%s" % [section, group], fold_by_default))


## Fold / unfold one group. Remembered (lab/folds.json) between runs.
func set_folded(section: String, group: String, folded: bool) -> void:
	var key := "%s/%s" % [section, group]
	_folded[key] = folded
	if _fold_boxes.has(key) and is_instance_valid(_fold_boxes[key]):
		(_fold_boxes[key] as Control).visible = not folded
		((_fold_boxes[key] as Control).get_parent() as Control).visible = not folded   # (the inset too: no gap where nothing shows)
		_fold_title(key)
	if _use_files:
		_write_json(FOLDS_PATH, {"folds": _folded})


## A group title you can click to fold, and the box its rows go in.
func _add_fold_group(list: Control, section: String, group: String, shown := "") -> VBoxContainer:
	var key := "%s/%s" % [section, group]
	var box := VBoxContainer.new()
	box.visible = not is_folded(section, group)
	var h := Button.new()
	h.flat = true
	h.focus_mode = Control.FOCUS_NONE
	h.alignment = HORIZONTAL_ALIGNMENT_LEFT
	h.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS   # (a long title never widens the panel)
	var is_cat := section.begins_with(CAT)
	h.set_meta(&"shown", shown if shown != "" else group)
	if is_cat:
		h.add_theme_font_size_override("font_size", CATEGORY_SIZE)
	for st: String in ["font_color", "font_pressed_color", "font_focus_color"]:
		h.add_theme_color_override(st, Color(0.45, 0.9, 1.0) if is_cat else Color(1.0, 0.55, 0.3))
	h.add_theme_color_override("font_hover_color", Color(1.0, 0.75, 0.5))
	h.tooltip_text = "click to fold / unfold"
	h.pressed.connect(func() -> void: set_folded(section, group, not is_folded(section, group)))
	list.add_child(h)
	var inset := MarginContainer.new()   # (what's inside sits a little to the right)
	inset.add_theme_constant_override("margin_left", 12)
	inset.add_child(box)
	inset.visible = box.visible
	list.add_child(inset)
	_fold_headers[key] = h
	_fold_boxes[key] = box
	return box


func _fold_title(key: String) -> void:
	var h: Button = _fold_headers.get(key)
	var box: Control = _fold_boxes.get(key)
	if h == null or box == null:
		return
	var title := String(h.get_meta(&"shown"))
	if key.begins_with(CAT):
		title = title.to_upper()
	h.text = ("▸  " if is_folded(key.get_slice("/", 0), key.get_slice("/", 1)) else "▾  ") + title


## Where things sit is LabLayout's (scripts/lab/lab_layout.gd): tab > category > group. Display only: saved
## tuning, presets and Settings go by the section names, so moving anything loses nothing.
var _group_tab := {}      ## "Section/Group" -> its tab, for each group listed apart from its section
var _places := {}         ## "Section" or "Section/Group" -> [tab, category]
var _tab_sections := {}   ## tab -> what it shows, in order: section names, and "Section/Group" for a group listed apart
var _tab_cats := {}       ## tab -> its categories, in order: [[name, its entries], ...]


## The tab a section is shown in.
func tab_of(section: String) -> String:
	return String(_place_of(section)[0])


## [tab, category] of an entry (a section, or a group listed apart from it).
func _place_of(entry: String) -> Array:
	if _places.has(entry):
		return _places[entry]
	return LabLayout.place_unlisted(entry, String(_section_tab.get(entry, "")), kit != null and kit.names.has(entry))


## Where to find a setting again: "Weapons  ›  Pistol  ›  Bullet".
func path_of(section: String, group: String) -> String:
	var key := "%s/%s" % [section, group]
	var place := _place_of(key if _group_tab.has(key) else section)
	var out: Array = [place[0], place[1]]
	if _is_nested(section):
		out.append(LabLayout.short_name(section))
	var shown := LabLayout.group_name(section, group)
	if shown != "":
		out.append(shown.replace(" > ", "  ›  "))
	return "  ›  ".join(out)


## Sections that come as many parts of one thing (an enemy's moves and parts, the reactions): each
## folds as one inside its category.
func _is_nested(section: String) -> bool:
	return (section.contains(": ") and not section.begins_with("Condition: ")) or (kit != null and kit.names.has(section))


## The tab a knob is shown in (its group may sit somewhere else than its section).
func tab_of_group(section: String, group: String) -> String:
	return String(_group_tab.get("%s/%s" % [section, group], tab_of(section)))


## The groups of a section shown in another tab.
func _moved_groups(section: String) -> Array[String]:
	var out: Array[String] = []
	for key: String in _group_tab:
		if key.begins_with(section + "/"):
			out.append(key.get_slice("/", 1))
	return out


## The knobs one tab entry shows: a whole section (less its moved groups), or one moved group.
func _entry_props(entry: String) -> Array[String]:
	var section := entry.get_slice("/", 0) if _group_tab.has(entry) else entry
	var only := entry.get_slice("/", 1) if _group_tab.has(entry) else ""
	var skip := _moved_groups(section)
	var out: Array[String] = []
	var group := ""
	for info: Dictionary in _sections.get(section, {}).get("props", []):
		if info["usage"] & PROPERTY_USAGE_GROUP:
			group = String(info["name"])
		elif (only == "" and not skip.has(group)) or (only != "" and group == only):
			out.append(String(info["name"]))
	return out


## Reset tab: puts back just what this tab shows (a section whose group sits in another tab
## keeps that group's changes).
func reset_entry(entry: String) -> void:
	var section := entry.get_slice("/", 0) if _group_tab.has(entry) else entry
	if not _sections.has(section):
		reset_section(section)
		return
	var shown := _entry_props(entry)
	for prop: String in (_overrides.get(section, {}) as Dictionary).keys():
		if shown.has(prop):
			set_value(section, prop, null)


## Build the panel if it's stale, but only when someone will see it (the Lab is open), or
## `all` (tests: every tab filled, closed or not).
func _ensure_tabs(all := false) -> void:
	if _tabs == null or not (is_open or all):
		return
	if kit != null and kit.stale:   # (enemies came and went while it was closed)
		kit.bind_fight()
	if _tabs_dirty:
		_rebuild_tabs()
	if all:
		for i in _tab_fill.size():
			_fill_tab(i)


## Sorts everything into its tab and category (LabLayout). Returns the tabs, in order: the listed ones,
## then any a level's own things name.
func _lay_out() -> Array[String]:
	var entries: Array[String] = []
	for e: String in _places:   # (the layout's own order first)
		if _sections.has(e) or _group_tab.has(e):
			entries.append(e)
	for section: String in _section_order:
		if not _places.has(section):
			entries.append(section)
	var cats := {}   # "tab/category" -> its entries
	for e: String in entries:
		if _entry_props(e).is_empty():
			continue
		var place := _place_of(e)
		if not _tab_sections.has(place[0]):
			_tab_sections[place[0]] = []
			_tab_cats[place[0]] = []
		var key := "%s/%s" % place
		if not cats.has(key):
			cats[key] = []
			_tab_cats[place[0]].append([place[1], cats[key]])
		(cats[key] as Array).append(e)
	var foes: Array = _tab_cats.get("Enemies", [])   # (each enemy right after what goes for all of them)
	var in_fight := func(e: String) -> bool: return kit != null and kit.names.has(e)
	var own: Array = foes.filter(func(c: Array) -> bool: return (c[1] as Array).any(in_fight))
	for c: Array in own:   # (its numbers and moves first, then how it dies)
		var more: Array = (c[1] as Array).filter(func(e: String) -> bool: return not in_fight.call(e))
		c[1] = (c[1] as Array).filter(in_fight) + more
	if not own.is_empty():
		var rest: Array = foes.filter(func(c: Array) -> bool: return not own.has(c))
		_tab_cats["Enemies"] = rest.slice(0, 1) + own + rest.slice(1)
	for tab: String in _tab_cats:
		for c: Array in _tab_cats[tab]:
			(_tab_sections[tab] as Array).append_array(c[1])
	var out: Array[String] = LabLayout.tab_names().filter(func(t: String) -> bool: return _tab_sections.has(t))
	for tab: String in _tab_sections:
		if not out.has(tab):
			out.append(tab)
	return out


## The tabs as empty shells (cheap); the shown tab gets its rows now, the rest when opened.
func _rebuild_tabs() -> void:
	_tabs_dirty = false
	var keep := _tabs.get_tab_title(_tabs.current_tab) if _tabs.current_tab >= 0 else ""   # (by name: the tabs may come in another order)
	_tab_fill.clear()   # (first: taking a tab away moves to another, and that must not fill it with what's gone: an enemy that left)
	_tab_cats.clear()
	_tab_sections.clear()
	for b in _tab_buttons.get_children():
		_tab_buttons.remove_child(b)
		b.queue_free()
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	_rows.clear()
	_titles.clear()
	_readouts.clear()
	_fold_boxes.clear()
	_fold_headers.clear()
	var tab_order := _lay_out()
	for tab: String in tab_order:
		var scroll := ScrollContainer.new()
		scroll.name = tab
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(list)
		_tabs.add_child(scroll)
		_tab_fill.append([list, _tab_sections[tab], false])
		var tb := Button.new()
		tb.text = tab
		tb.toggle_mode = true
		tb.button_group = _tab_group
		tb.focus_mode = Control.FOCUS_NONE
		var idx := _tabs.get_tab_count() - 1
		tb.pressed.connect(func() -> void: _tabs.current_tab = idx)
		_tab_buttons.add_child(tb)
	if tab_order.has(keep):
		_tabs.current_tab = tab_order.find(keep)
	_sync_tab_buttons(_tabs.current_tab)
	_fill_tab(_tabs.current_tab)
	if _search != null and _search.text.strip_edges() != "":
		_show_search(_search.text)   # the scene reloaded: rebuild the results on the new objects


## Put a tab's rows in (once per build).
func _fill_tab(i: int) -> void:
	if i < 0 or i >= _tab_fill.size() or bool(_tab_fill[i][2]):
		return
	_tab_fill[i][2] = true
	var list: VBoxContainer = _tab_fill[i][0]
	var sections: Array = _tab_fill[i][1]
	var tab := _tabs.get_tab_title(i)
	for c: Array in _tab_cats.get(tab, []):
		_add_category(list, tab, c[0], c[1])
	for entry: String in sections:
		var section := entry.get_slice("/", 0) if _group_tab.has(entry) else entry
		for prop: String in _entry_props(entry):
			_refresh_row(section, prop)
	for entry: String in sections:
		_sync_shown(entry.get_slice("/", 0) if _group_tab.has(entry) else entry)
	for key: String in _fold_boxes:
		_fold_title(key)


const CAT := "tab:"   ## (a category folds under "tab:Weapons/Pistol" in the folds file)


## One category: a title that folds, and under it its groups, each folding too (its settings straight
## under the title when there's only one group).
func _add_category(list: VBoxContainer, tab: String, title: String, entries: Array) -> void:
	var box := _add_fold_group(list, CAT + tab, title)
	var blocks := {}   # shown name -> [section, group (its fold's key), what it holds: a small title, or [section, setting]]
	for entry: String in entries:
		var section := entry.get_slice("/", 0) if _group_tab.has(entry) else entry
		if not _group_tab.has(entry) and not _is_nested(section):   # (a group shown apart from its section: just its settings)
			_add_readout(box, section)
		var many := (_sections[section]["objects"] as Array).size()
		if many > 1:
			var note := Label.new()
			note.text = "(applies to all %d)" % many
			box.add_child(note)
		var shown := _entry_props(entry)
		var nested := _is_nested(section)
		var group := ""
		var titled := ""
		for info: Dictionary in _sections[section]["props"]:
			if info["usage"] & PROPERTY_USAGE_GROUP:
				group = String(info["name"])
			elif shown.has(String(info["name"])):
				var full := LabLayout.group_name(section, group)
				var fold := full.get_slice(" > ", 0)
				var small := full.get_slice(" > ", 1) if full.contains(" > ") else ""
				if nested:
					small = full
					fold = LabLayout.short_name(section) if section != title else "General"
				elif fold == "":
					fold = section if entries.size() > 1 and section != title else "General"
				if not blocks.has(fold):
					blocks[fold] = [section, group if group != "" and not nested else "General", []]
				var holds: Array = blocks[fold][2]
				if small != "" and small != titled:
					holds.append(small)
				titled = small
				holds.append([section, info])
	for fold: String in blocks:
		var b: Array = blocks[fold]
		var into := box if blocks.size() == 1 else _add_fold_group(box, b[0], b[1], fold)
		var whole: Array = [b[0], "%s/%s" % [b[0], b[1]], []] if blocks.size() > 1 else []
		if not whole.is_empty():
			_titles.append(whole)
		if _is_nested(b[0]):   # (inside its own fold: an enemy has one for every move)
			_add_readout(into, b[0])
		var under: Array = []
		for h: Variant in b[2]:
			if h is String:
				var t := Label.new()
				t.text = h
				t.add_theme_color_override("font_color", Color(1.0, 0.75, 0.5, 0.8))
				into.add_child(t)
				under = [b[0], t, []]
				_titles.append(under)
			else:
				into.add_child(_make_row(h[0], h[1]))
				if not whole.is_empty():
					(whole[2] as Array).append("%s/%s" % [h[0], h[1]["name"]])
				if not under.is_empty():
					(under[2] as Array).append("%s/%s" % [h[0], h[1]["name"]])


## A line some sections show over their settings (a gun: how fast it takes out a player).
func _add_readout(into: VBoxContainer, section: String) -> void:
	var objs: Array = _sections[section]["objects"]
	if _readouts.has(section) or objs.is_empty() or not is_instance_valid(objs[0]) or not (objs[0] as Object).has_method("lab_readout"):
		return
	if str((objs[0] as Object).call("lab_readout")) == "":   # (nothing to say: a move with no blow)
		return
	var line := Label.new()
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_color_override("font_color", Color(0.55, 1.0, 0.8))
	line.text = str((objs[0] as Object).call("lab_readout"))
	into.add_child(line)
	_readouts[section] = line


## The tab title the current tab shows -> its sections (Reset tab resets them all).
func current_tab_sections() -> Array:
	var title := _tabs.get_tab_title(_tabs.current_tab)
	return _tab_sections.get(title, [title])


# ---------------------------------------------------------------- A/B compare

## "a" / "b" while comparing, "" when off.
func ab_slot() -> String:
	return String(_ab["on"])


## F2. First press: A keeps your tuning now, you go to B (a copy) to change things.
## After that each press stores what you have in this slot and loads the other one.
## The Lab's own settings (what you play, folding...) stay out of it.
func ab_swap() -> void:
	if ab_slot() == "":
		_ab = {"on": "b", "a": _tuning_only(_overrides), "b": _tuning_only(_overrides)}
		_flash_status("A/B on: A = your tuning, you're on B (a copy). change things, F2 flips")
	else:
		var other := "a" if ab_slot() == "b" else "b"
		_ab[ab_slot()] = _tuning_only(_overrides)
		var lab_part: Dictionary = (_overrides.get("Lab", {}) as Dictionary).duplicate()   # (the Lab's own settings stay; its tuning knobs come from the slot)
		for k: String in LAB_TUNING:
			lab_part.erase(k)
		_overrides = (_ab[other] as Dictionary).duplicate(true)
		var lab_now: Dictionary = (_overrides.get("Lab", {}) as Dictionary).duplicate()
		lab_now.merge(lab_part, true)
		if lab_now.is_empty():
			_overrides.erase("Lab")
		else:
			_overrides["Lab"] = lab_now
		_ab["on"] = other
		_apply_all()
		_refresh_all_rows()
		_save_in = 0.3
		_flash_status("now on %s" % other.to_upper())
	_sync_ab_ui()
	_write_ab()


## Stop comparing and keep the slot you're on.
func ab_stop() -> void:
	if ab_slot() == "":
		return
	_flash_status("A/B off: kept %s" % ab_slot().to_upper())
	_ab = {"on": "", "a": {}, "b": {}}
	_sync_ab_ui()
	_write_ab()


## Sections that change the fight itself (looks, sound, camera, debug don't count) and aren't as MAIN has them: MAIN is how
## the game is meant to be (the user, 2026-12-21: a run on your own tuning counts when it's MAIN's). A fight's best time and best
## phase times only count with none of these (FightArena). Each section says so itself (LabKnobs lab_fight: you, the fist, the
## hook, the firing knobs, every move, item and weapon), plus the Lab's own enemy knobs (LAB_FIGHT).
func tweaked() -> Array:
	var main := _main_for_bests()
	var out := _fight_sections.filter(func(s: String) -> bool: return not _keys_off_main(s, main, []).is_empty())
	if not _keys_off_main("Lab", main, LAB_FIGHT).is_empty():
		out.append("Lab")
	return out


## MAIN, to hold your values against: {} where the defaults are MAIN already (an exported game, a test that starts from it:
## start_from) or are the scripts' own (scripted runs, --lab-defaults); then any change counts.
func _main_for_bests() -> Dictionary:
	if not _base.is_empty() or not _use_files:
		return {}
	var path := PRESET_DIR + "/MAIN.json"
	return _moved(_read_json(path)) if FileAccess.file_exists(path) else {}


## A section's settings that aren't MAIN's (only these keys if any are given): set to another number, or left at the script's
## own where MAIN has one.
func _keys_off_main(section: String, main: Dictionary, only: Array) -> Array:
	var ov: Dictionary = _overrides.get(section, {})
	var m: Dictionary = main.get(section, {})
	var out := []
	for k: String in ov:
		if (only.is_empty() or only.has(k)) and (not m.has(k) or JSON.stringify(ov[k]) != JSON.stringify(m[k])):
			out.append(k)
	for k: String in m:
		if (only.is_empty() or only.has(k)) and not ov.has(k):
			out.append(k)
	return out


## The Lab's own knobs that change the game (A/B compares them like any tuning); the rest of
## the Lab section (what you play, folding...) stays out of A/B.
const LAB_TUNING := ["enemy_damage", "shared_hits_on_enemies", "enemy_shot_speed", "enemy_attackers", "enemy_pack_range", "enemy_moved_by_hits", "enemy_shove_fade",
	"enemy_too_heavy", "enemy_think_gap", "enemy_hitstop_gap", "enemy_shot_cap", "surface_rules", "pathfinding"]
## The ones of them that make a fight easier or harder (a best time doesn't count with them changed).
const LAB_FIGHT := ["enemy_damage", "shared_hits_on_enemies", "enemy_shot_speed", "enemy_attackers", "enemy_pack_range", "enemy_moved_by_hits", "enemy_shove_fade", "enemy_too_heavy", "enemy_think_gap"]

func _tuning_only(ov: Dictionary) -> Dictionary:
	var out := ov.duplicate(true)
	var lab: Dictionary = out.get("Lab", {})
	out.erase("Lab")
	var keep := {}
	for k: String in LAB_TUNING:
		if lab.has(k):
			keep[k] = lab[k]
	if not keep.is_empty():
		out["Lab"] = keep
	return out


func _sync_ab_ui() -> void:
	var on := ab_slot()
	_ab_button.text = "start A/B compare  (F2)" if on == "" else "on %s   ·   F2: go to %s" % [on.to_upper(), "A" if on == "b" else "B"]
	_ab_stop.visible = on != ""
	_ab_tag.visible = on != ""
	_ab_tag.text = "on %s   ·   F2 swaps" % on.to_upper()
	_ab_tag.add_theme_color_override("font_color", Color(0.4, 0.95, 1.0) if on == "a" else Color(1.0, 0.6, 0.25))


func _write_ab() -> void:
	if _use_files:
		_write_json(AB_PATH, _ab)


# ---------------------------------------------------------------- search

const SEARCH_MAX := 120   ## more found than this: one line per place, click it for its settings (never cut off)


## Every setting whose name, group or section has all the typed words: [[section, group, info], ...]
func search_matches(query: String) -> Array:
	var words := query.to_lower().replace("_", " ").replace("colour", "color").replace("transparent", "transparency").split(" ", false)
	var out := []
	if words.is_empty():
		return out
	for section: String in _section_order:
		var group := ""
		for info: Dictionary in _sections[section]["props"]:
			if info["usage"] & PROPERTY_USAGE_GROUP:
				group = String(info["name"])
				continue
			var own := "%s/%s" % [section, group]   # (a group shown apart from its section: found by where it is)
			var hay := ("%s %s %s %s" % [section, _place_of(own if _group_tab.has(own) else section)[1], "%s %s" % [group, LabLayout.group_name(section, group)], "%s %s" % [String(info["name"]).replace("_", " "), LabNames.of(section, String(info["name"]))]]).to_lower()
			if section.contains(": kill") or section.begins_with("Boss kill"):   # (what an enemy does when it dies, in any words)
				hay += " enemy enemies die dies dying death deaths dead"
			if int(info["type"]) == TYPE_COLOR:   # ("color" finds every colour there is, whatever it's called)
				hay += " color"
			if String(info["name"]).contains("opacity") or String(info["name"]).contains("_fade") or String(info["name"]).begins_with("fade_") or String(info["name"]) == "trail_strength":
				hay += " transparency"
			if Array(words).all(func(w: String) -> bool: return hay.contains(w)):
				out.append([section, group, info])
	return out


## Public (tests, console): type into the search box.
func search(query: String) -> void:
	_search.text = query
	_show_search(query)


## Typing in the search box: results from every tab in one list; empty = the tabs again.
func _show_search(query: String) -> void:
	for c in _search_list.get_children():
		_search_list.remove_child(c)
		c.queue_free()
	_search_rows.clear()
	var on := query.strip_edges() != ""
	_search_view.visible = on
	_tabs.visible = not on
	_tab_buttons.visible = not on
	if not on:
		return
	var found := search_matches(query)
	var count := Label.new()
	count.add_theme_color_override("font_color", Color(0.75, 0.75, 0.85))
	count.text = "nothing found" if found.is_empty() else "%d found%s" % [found.size(),
		"  -  click a place to see its settings" if found.size() > SEARCH_MAX else ""]
	_search_list.add_child(count)
	if found.size() > SEARCH_MAX:
		_show_search_places(found)
		return
	var last := ""
	for f: Array in found:
		var where := path_of(f[0], f[1])   # (where to find it again)
		if where != last:
			last = where
			var h := Label.new()
			h.text = where.to_upper()
			h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # (a long one never widens the panel)
			h.add_theme_color_override("font_color", Color(1.0, 0.55, 0.3))
			_search_list.add_child(h)
		_search_list.add_child(_make_row(f[0], f[2], _search_rows))
	for f: Array in found:
		_refresh_row(f[0], String(f[2]["name"]))


## Too many to list at once: every place that has some, one line each ("ENEMIES > HASP > KILL SPARKS  (24)"), how
## enemies die first; click one and its settings open under it.
func _show_search_places(found: Array) -> void:
	var places := {}   # (place -> what was found there, in order)
	for f: Array in found:
		var parts := path_of(f[0], f[1]).split("  ›  ")
		var where := "  ›  ".join(parts.slice(0, 3))
		if not places.has(where):
			places[where] = []
		(places[where] as Array).append(f)
	var deaths := func(where: String) -> bool: return String(places[where][0][0]).contains(": kill")
	var order: Array = places.keys().filter(deaths) + places.keys().filter(func(w: String) -> bool: return not deaths.call(w))
	for where: String in order:
		var h := Button.new()
		h.flat = true
		h.focus_mode = Control.FOCUS_NONE
		h.alignment = HORIZONTAL_ALIGNMENT_LEFT
		h.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		h.add_theme_color_override("font_color", Color(1.0, 0.55, 0.3))
		h.add_theme_color_override("font_hover_color", Color(1.0, 0.75, 0.5))
		h.tooltip_text = "click to fold / unfold"
		var title := "%s  (%d)" % [where.to_upper(), (places[where] as Array).size()]
		h.text = "▸  " + title
		_search_list.add_child(h)
		var box := VBoxContainer.new()
		box.visible = false
		_search_list.add_child(box)
		h.pressed.connect(func() -> void:
			box.visible = not box.visible
			h.text = ("▾  " if box.visible else "▸  ") + title
			if box.get_child_count() == 0:   # (built the first time it's opened)
				_fill_search_place(box, places[where]))


## The settings found in one place, under small headings.
func _fill_search_place(box: VBoxContainer, found: Array) -> void:
	var last := ""
	for f: Array in found:
		var part := "  ›  ".join(path_of(f[0], f[1]).split("  ›  ").slice(3))
		if part != last:
			last = part
			var l := Label.new()
			l.text = part
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_color_override("font_color", Color(0.8, 0.6, 0.4))
			box.add_child(l)
		box.add_child(_make_row(f[0], f[2], _search_rows))
		_refresh_row(f[0], String(f[2]["name"]))


func _make_row(section: String, info: Dictionary, into: Variant = null) -> Control:
	var prop: String = info["name"]
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = LabNames.of(section, prop)
	label.custom_minimum_size.x = NAME_WIDTH
	label.clip_text = true
	label.tooltip_text = "%s/%s" % [section, prop]
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(label)

	var set_ui: Callable
	match int(info["type"]):
		TYPE_BOOL:
			var cb := CheckButton.new()
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cb.toggled.connect(func(on: bool) -> void:
				cb.text = "on" if on else "off"
				if not _syncing_ui:
					set_value(section, prop, on))
			row.add_child(cb)
			set_ui = func(val: Variant) -> void:
				cb.set_pressed_no_signal(bool(val))
				cb.text = "on" if bool(val) else "off"
		TYPE_INT when int(info["hint"]) == PROPERTY_HINT_ENUM:
			var ob := OptionButton.new()
			ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_fit_list(ob)
			for pair: Array in _enum_pairs(info):
				ob.add_item(pair[0], pair[1])
			ob.item_selected.connect(func(i: int) -> void:
				if not _syncing_ui:
					set_value(section, prop, ob.get_item_id(i)))
			row.add_child(ob)
			set_ui = func(val: Variant) -> void: ob.select(ob.get_item_index(int(val)))
		TYPE_COLOR:
			var cp := ColorPickerButton.new()
			cp.custom_minimum_size = Vector2(60, 12)
			cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cp.color_changed.connect(func(c: Color) -> void:
				if not _syncing_ui:
					set_value(section, prop, c))
			row.add_child(cp)
			set_ui = func(val: Variant) -> void: cp.color = val
		_:
			var is_int := int(info["type"]) == TYPE_INT
			var r := _range_for(default_value(section, prop), info, is_int)
			var slider := HSlider.new()
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var spin := SpinBox.new()
			spin.custom_minimum_size.x = 60.0
			for rng: Range in [slider, spin]:
				rng.min_value = r.x
				rng.max_value = r.y
				rng.step = r.z
				rng.allow_greater = true
				rng.allow_lesser = true
			slider.share(spin)
			spin.value_changed.connect(func(val: float) -> void:
				_stretch_slider(spin, val)
				if not _syncing_ui:
					set_value(section, prop, int(round(val)) if is_int else val))
			row.add_child(slider)
			row.add_child(spin)
			set_ui = func(val: Variant) -> void:
				_stretch_slider(spin, float(val))
				spin.set_value_no_signal(float(val))

	# Sound rows get a play button.
	var sfx_obj: Object = (_sections[section]["objects"] as Array)[0]
	if sfx_obj.has_method("lab_preview_sound"):
		var snd: String = sfx_obj.call("lab_preview_sound", prop)
		if snd != "":
			var play_b := Button.new()
			play_b.text = "▶"
			play_b.tooltip_text = "Play %s" % snd
			play_b.flat = true
			play_b.focus_mode = Control.FOCUS_NONE
			play_b.pressed.connect(func() -> void: sfx_obj.call("play", snd))
			row.add_child(play_b)

	var reset := Button.new()
	reset.text = "R"
	reset.tooltip_text = "Reset to default"
	reset.flat = true
	reset.pressed.connect(func() -> void: set_value(section, prop, null))
	row.add_child(reset)

	for c: Node in [row] + row.get_children():   # pointing at any part of the row explains it
		(c as Control).mouse_entered.connect(_show_knob.bind(section, prop))
		(c as Control).focus_entered.connect(_show_knob.bind(section, prop))
	(into if into != null else _rows)["%s/%s" % [section, prop]] = {"set_ui": set_ui, "label": label, "row": row}
	return row


## A number typed past the slider's end: the slider reaches twice that far from now on (not a share:
## 0 to 1 is all there is).
static func _stretch_slider(r: Range, val: float) -> void:
	if val > r.max_value and r.max_value > 1.0:
		r.max_value = val * 2.0


## (min, max, step) - from @export_range if present, else guessed from the default.
func _range_for(def: Variant, info: Dictionary, is_int: bool) -> Vector3:
	if int(info["hint"]) == PROPERTY_HINT_RANGE:
		var parts := String(info["hint_string"]).split(",")
		if parts.size() >= 2:
			var step := float(parts[2]) if parts.size() >= 3 and parts[2].is_valid_float() else (1.0 if is_int else 0.01)
			return Vector3(float(parts[0]), float(parts[1]), step)
	var d := float(def)
	if is_int:
		return Vector3(minf(0.0, d * 4.0), maxf(10.0, d * 4.0), 1.0)
	if is_zero_approx(d):
		return Vector3(0.0, 1.0, 0.001)
	var mag := absf(d)
	var step := maxf(pow(10.0, floorf(log(mag) / log(10.0)) - 2.0), 0.00001)
	return Vector3(minf(0.0, d * 4.0), maxf(0.0, d * 4.0), step)


func _refresh_row(section: String, prop: String) -> void:
	if not _sections.has(section):   # (an enemy's tab whose last one is gone: the row goes with the next rebuild)
		return
	if section == "Lab" and prop == "play_mode" and _mode_list != null:
		_syncing_ui = true
		_mode_list.select(_mode_list.get_item_index(effective_play_mode()))
		_syncing_ui = false
	for sec: String in _readouts:   # (an enemy's attack speed changes what every one of its moves says)
		if (sec == section or (section.contains(": ") and sec.get_slice(": ", 0) == section.get_slice(": ", 0))) and is_instance_valid(_readouts[sec]) and _sections.has(sec):
			var objs: Array = _sections[sec]["objects"]
			if not objs.is_empty() and is_instance_valid(objs[0]):
				(_readouts[sec] as Label).text = str((objs[0] as Object).call("lab_readout"))
	var key := "%s/%s" % [section, prop]
	var changed := (_overrides.get(section, {}) as Dictionary).has(prop)
	for rows: Dictionary in [_rows, _search_rows]:
		if not rows.has(key):
			continue
		var row: Dictionary = rows[key]
		_syncing_ui = true
		(row["set_ui"] as Callable).call(current_value(section, prop))
		_syncing_ui = false
		(row["label"] as Label).add_theme_color_override("font_color", Color(0.45, 0.9, 1.0) if held(section, prop) else Color(1.0, 0.75, 0.3) if changed else Color(0.5, 0.5, 0.55) if rows == _search_rows and not needs_met(section, prop) else Color(0.9, 0.9, 0.95))   # (blue: the host's number, online; grey in the search: its switch is off, so it changes nothing now)
	if _is_switch(section, prop):
		_sync_shown(section)
	var owner_of: Object = (_sections[section]["objects"] as Array).front()
	if is_instance_valid(owner_of) and owner_of.has_method("lab_switches"):   # (one that decides what other sections show)
		for other: String in owner_of.call("lab_switches", prop):
			_sync_shown(other)


## A setting that only does something with a switch set (its object's lab_needs() names it) shows
## in its place only then: {prop: {switch: [values it works with]}}, every switch listed must allow it.
func _needs_of(section: String) -> Dictionary:
	if not _sections.has(section):
		return {}
	var objs: Array = _sections[section]["objects"]
	if objs.is_empty() or not is_instance_valid(objs[0]) or not (objs[0] as Object).has_method("lab_needs"):
		return {}
	return (objs[0] as Object).call("lab_needs")


## Its switches are set so it does something (a setting that names none: always).
func needs_met(section: String, prop: String) -> bool:
	var need: Dictionary = _needs_of(section).get(prop, {})
	for sw: String in need:
		if not (need[sw] as Array).has(current_value(section, sw)):
			return false
	return true


## What it needs, in the Lab's words: "Swing Style snap or classic, Quick Cut off".
func needs_text(section: String, prop: String) -> String:
	var parts := []
	var need: Dictionary = _needs_of(section).get(prop, {})
	for sw: String in need:
		var info := _prop_info(section, sw)
		var names := []
		for v: Variant in need[sw]:
			if v is bool:
				names.append("on" if v else "off")
			else:
				for p: Array in _enum_pairs(info):
					if p[1] == v:
						names.append(p[0])
		parts.append("%s %s" % [LabNames.of(section, sw), " or ".join(names)])
	return ", ".join(parts)


func _is_switch(section: String, prop: String) -> bool:
	for need: Dictionary in _needs_of(section).values():
		if need.has(prop):
			return true
	return false


## Shows a section's rows whose switches allow them, hides the rest (and a small title with nothing left under it).
func _sync_shown(section: String) -> void:
	for prop: String in _needs_of(section):
		var key := "%s/%s" % [section, prop]
		if _rows.has(key) and is_instance_valid(_rows[key]["row"]):
			(_rows[key]["row"] as Control).visible = needs_met(section, prop)
	for t: Array in _titles:
		if t[0] != section:
			continue
		var any := false
		for key: String in t[2]:
			any = any or (_rows.has(key) and is_instance_valid(_rows[key]["row"]) and (_rows[key]["row"] as Control).visible)
		if t[1] is Label and is_instance_valid(t[1]):
			(t[1] as Label).visible = any
		elif t[1] is String and _fold_headers.has(t[1]) and is_instance_valid(_fold_headers[t[1]]):
			(_fold_headers[t[1]] as Control).visible = any
			((_fold_boxes[t[1]] as Control).get_parent() as Control).visible = any and (_fold_boxes[t[1]] as Control).visible   # (its inset: open only if you left it open)


func _refresh_all_rows() -> void:
	for key: String in _rows.keys() + _search_rows.keys().filter(func(k: String) -> bool: return not _rows.has(k)):
		var parts := key.split("/")
		_refresh_row(parts[0], parts[1])


var _stats_t := 0.0


func _update_stats() -> void:
	_stats_label.visible = stats_wanted()
	if not (_stats_label.visible or is_open):
		return
	_stats_t -= get_process_delta_time()   # (4 times a second is plenty to read: less text layout)
	if _stats_t > 0.0:
		return
	_stats_t = 0.25
	var text := "%d fps   %.1f ms   %d nodes   %d draws" % [
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
	if is_instance_valid(_player):
		var p := _player
		var flags: Array[String] = []
		for f: String in ["sprinting", "sliding", "crouching"]:
			if p.get(f):
				flags.append(f)
		if p.wallrun.active():
			flags.append("wallrunning")
		if p.is_dashing():
			flags.append("dashing")
		if not p.is_on_floor():
			flags.append("air")
		text += "\nspeed %.1f   dash %.1f   time x%.2f\n%s" % [
			p.velocity.length(), p.dash.charges, Engine.time_scale, " ".join(flags)]
	_stats_label.text = text
	_panel_stats.text = text


func _sync_tab_buttons(i: int) -> void:
	if _tab_buttons != null and i >= 0 and i < _tab_buttons.get_child_count():
		(_tab_buttons.get_child(i) as Button).button_pressed = true   # toggles the group, unpressing the old tab


## The corner stats overlay is for fights: hidden while any menu (Lab, pause, settings,
## codex, main menu) is up, so it never draws over one.
func stats_wanted() -> bool:
	if not show_stats or is_open:
		return false
	var tree := get_tree()
	if tree.get_first_node_in_group("main_menu") != null:
		return false
	var pause := get_node_or_null("/root/Pause")
	var codex := get_node_or_null("/root/Codex")
	return not ((pause != null and pause.is_open) or (codex != null and codex.is_open))


# ---------------------------------------------------------------- knob docs

var _docs := {}   ## script path -> {prop: its ## comment}

## What a knob does, from the ## comment by its @export in the code ("" if it has none,
## or in an export build where the source isn't shipped).
## A setting's description. Other settings it mentions go by the names they're shown with.
func knob_doc(section: String, prop: String) -> String:
	return _plain(section, _raw_doc(section, prop))


var _code_names: RegEx

func _plain(section: String, doc: String) -> String:
	if not doc.contains("_"):
		return doc
	if _code_names == null:
		_code_names = RegEx.create_from_string("`?\\b([a-z][a-z0-9]*(?:_[a-z0-9]+)+)\\b`?")
	var found := _code_names.search_all(doc)
	found.reverse()
	for m: RegExMatch in found:
		var where := _section_with(section, m.get_string(1))
		if where != "":
			doc = doc.left(m.get_start()) + "\"%s\"" % LabNames.of(where, m.get_string(1)) + doc.substr(m.get_end())
	return doc


## The section that has a setting called this: this one when it does, else the first that does.
func _section_with(section: String, prop: String) -> String:
	for s: String in [section] + _section_order:
		if _sections.has(s) and (_sections[s]["props"] as Array).any(func(p: Dictionary) -> bool: return p["name"] == prop):
			return s
	return ""


func _raw_doc(section: String, prop: String) -> String:
	if not _sections.has(section):
		return ""
	var given := LabNames.doc(section, prop)
	if given != "":
		return given
	var obj: Object = (_sections[section]["objects"] as Array)[0]
	if obj.has_method("lab_knob_doc"):   # knobs made in code (e.g. one per sound) describe themselves
		var own: String = obj.call("lab_knob_doc", prop)
		if own != "":
			return own
	var s := obj.get_script() as Script
	while s != null:
		var d := _script_docs(s)
		if d.has(prop):
			return d[prop]
		s = s.get_base_script()
	return ""


func _script_docs(s: Script) -> Dictionary:
	if _docs.has(s.resource_path):
		return _docs[s.resource_path]
	var out := {}
	var above: Array[String] = []   # ## lines just above a declaration
	var re := RegEx.create_from_string(r"^\s*(?:@export\w*(?:\((?:[^()]|\([^()]*\))*\))?\s+)+var\s+(\w+)[^#]*(?:##\s*(.*))?$")
	var held := ""   # an @export whose brackets are still open (its list goes on over more lines)
	for raw: String in s.source_code.split("\n"):
		var line := held + (" " + raw.strip_edges() if held != "" else raw)
		var t := line.strip_edges()
		if t.begins_with("@export") and t.count("(") > t.count(")"):
			held = line
			continue
		held = ""
		if t.begins_with("##"):
			above.append(t.trim_prefix("##").strip_edges())
			continue
		var m := re.search(line)
		if m != null:
			var doc := m.get_string(2).strip_edges()
			if doc == "" and not above.is_empty():
				doc = " ".join(above)
			if doc != "":
				out[m.get_string(1)] = doc
		if not t.begins_with("@export_group") and not t.begins_with("@export_subgroup"):
			above.clear()
	_docs[s.resource_path] = out
	return out


var _knob_hint: Label

func _show_knob(section: String, prop: String) -> void:
	if _knob_hint == null:
		return
	var doc := knob_doc(section, prop)
	_knob_hint.text = "%s  ·  %s" % [LabNames.of(section, prop), doc if doc != "" else "(no description yet)"]
	if not needs_met(section, prop):
		_knob_hint.text += "  ·  (does nothing now, and its place hides it: it needs %s)" % needs_text(section, prop)
