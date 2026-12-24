extends CanvasLayer
## Autoload "Lab" (F1): the tuning menu, and what puts the saved numbers on the game, exported games too. Every setting is an
## @export of some script; what has them joins in by itself (LabKnobs), so a new one shows up with no code here.
##
## Who wins, the weakest first:
##   1. the number in the script, the scene or the .tres
##   2. MAIN, in an exported game (start_from)
##   3. your numbers: lab/active.json. A fresh download has none yet: then it's MAIN (TuningFiles)
##   4. online in someone's game: the host's numbers (hold)
##   5. a pause-menu setting that works on the same number (Settings.on_top)
## So a number changed in the Inspector does nothing while the Lab has one for it. The console's `where <setting>` says where a
## setting is made and what lies over it; run with -- --lab-defaults to play on the files' own numbers (every test does).
##
## MAIN is how the game is meant to be: "changed" means it isn't as MAIN has it, and Reset goes back to MAIN's number (_meant). In
## the project active.json holds every number that isn't the files' own, MAIN's too: MAIN.json changing never changes what you play with.
##
## What you change is saved 0.3 seconds after: {"Section": {"setting": value}}. The file is read again twice a second: change it by
## hand or from a tool and the game follows.
##
## How to add, rename or move a setting, and what each file is: docs/lab.md. The rest of the Lab is in scripts/lab. The window:
## LabPanel, with LabRow, LabFold and LabSearch. A section and its settings: LabSection; an enemy's and its arena's: LabEnemyTabs.
## Where a setting sits: LabLayout; its shown name: LabNames; what it does: LabDocs; which file it comes from: LabOrigin. The saved
## files: TuningFiles; what was saved under an old name: TuningMigrations. Taking back what you did: LabUndo.

@export_group("Game")
@export var play_mode := 1:   ## what you play: VERTIGO, a fight or the practice arena (changing it restarts)
	set(v):
		play_mode = v
		if GameFlow.picked(v):
			restart_scene.call_deferred()

@export_group("Lab panel")
@export var show_stats := false         ## shows the small fps / speed readout in the top-right corner during play
@export var pause_when_open := true   ## the game pauses while the Lab is open
@export var fold_by_default := true:   ## Lab groups, end-screen sections and the key hints start folded (whatever you open stays open)
	set(v):
		fold_by_default = v
		if panel != null:
			panel.sections_changed.call_deferred()

## The settings of the section "Lab" that change the game: an A/B side keeps them like any tuning. The rest of it (what you play,
## folding, the doors) stays out.
const LAB_TUNING := EnemyTuning.SETTINGS + ["surface_rules"]

const MAIN_BROKEN := "MAIN.json won't read (a typo in it?): nothing goes back to it till that's put right"

var lab_section := "Lab"   ## its own settings: what you play, this panel (LabKnobs)
var lab_tab := "Testing"

var is_open := false
var console_open := false   ## the console (` key) is up

var panel: LabPanel   ## the window
var enemy_tabs: LabEnemyTabs   ## the sections of the enemies that are here
var level_tuning: LevelTuning   ## what goes for every level: doors, surfaces
var enemy_tuning: EnemyTuning   ## what goes for every enemy
var condition_tuning: ConditionTuning   ## what goes for every condition (burning, frozen...)
var engine_settings: EngineSettings
var viz: DebugViz
var console: ConsoleCommands

var active_path := TuningFiles.active_path()   ## where your numbers are saved
var preset_folder := TuningFiles.preset_folder()
var backup_folder := TuningFiles.backup_folder()
var _use_files := not SafeFile.scripted_run()   # nothing of yours is read or written in a test or a tool's run
var _last_file_text := ""   # active.json as we last read or wrote it
var _save_in := -1.0
var _poll_in := 0.5
var _say_on_open := ""   # said the next time the Lab opens (something that happened as the game started)

var _player: Player
var _sections := {}   # its title -> LabSection, in the order they were found (tree order, the autoloads first)
var _late: Array[Node] = []   # what joined with the level already going, till the end of the frame (take_in)
var _fight_sections := {}   # every section that said it changes the fight, also when what's in it is gone (a boss you just beat)

# The numbers, each {section: {setting: value}} but _own.
var _own := {}   # an object's id -> {setting: the value it came with}. Per object: two targets in a level may differ
var _base := {}   # what a setting starts at where that isn't the files' own number (start_from): MAIN in an exported game, else none
var _overrides := {}   # yours, over those
var _meant := {}   # MAIN's: what Reset goes back to, and what "changed" is measured from. None (a test): the files' own
var _held := {}   # the host's, while you're in their game online: they win, are never saved, and go when you leave

var _folded := {}   # "Section/Group" -> folded? Only what you changed, the rest follows fold_by_default
var _ab := {"on": "", "a": {}, "b": {}}   # A/B compare: the side you're on ("" = off) and the tuning of each

var _undos := {"": LabUndo.new()}   # what you did, to take back: each A/B side its own ("" = not comparing)

var _behind := {}   # "Section/switch" -> the other sections with settings behind it (sections_behind)
var _stale_warned := false   # it was said this session that some saved values reach nothing

static var _code_names := RegEx.create_from_string("`?\\b([a-z][a-z0-9]*(?:_[a-z0-9]+)+)\\b`?")   # a setting's name in a text, as in the code


# All there is for one section, while every node is asked what it brings (_gather).
class Found:
	var things: Array = []
	var tab := ""
	var fight := false
	var leave_out: Array = []
	var needs := {}   # (LabKnobs, lab_sections: the sixth)


func _ready() -> void:
	layer = UiLayers.LAB
	process_mode = Node.PROCESS_MODE_ALWAYS
	LabKnobs.join(self)   # (its own knobs too: lab_section below)
	LabKnobs.latecomers = take_in
	level_tuning = LevelTuning.new()
	enemy_tuning = EnemyTuning.new()
	condition_tuning = ConditionTuning.new()
	for part: Node in [level_tuning, enemy_tuning, condition_tuning]:
		add_child(part)
	if OS.has_feature("template"):
		start_from(TuningFiles.read(TuningFiles.MAIN_PACKED))
	if _use_files:
		_read_main()
		_read_your_tuning()
		_read_your_folds()
		_read_your_ab()
		print(_who_wins())
	panel = (BackgroundReader.here("res://scenes/ui/lab_panel.tscn") as PackedScene).instantiate()   # (not preloaded: its script uses the Lab)
	add_child(panel)
	enemy_tabs = LabEnemyTabs.new()
	viz = DebugViz.new()
	add_child(viz)
	console = ConsoleCommands.new()
	add_child(console)
	_bind_globals.call_deferred()   # (once every autoload has started)


## The PLAY list is built from Modes (the one list of ways to play), not typed out here.
func _validate_property(property: Dictionary) -> void:
	if property["name"] == "play_mode":
		property["hint"] = PROPERTY_HINT_ENUM
		property["hint_string"] = Modes.lab_hint()


func _process(delta: float) -> void:
	# (Re)bind whenever a scene with a player appears (start, reload, scene change).
	if not is_instance_valid(_player):
		_player = Players.local()
		if _player != null:
			_bind_scene()
			_unstick_pause()
	if _save_in > 0.0:
		_save_in -= delta
		if _save_in <= 0.0:
			_write_active()
	if _use_files and not OS.has_feature("template"):   # (nobody edits an exported game's file while it runs)
		_poll_in -= delta
		if _poll_in <= 0.0:
			_poll_in = 0.5
			_poll_active_file()


func _exit_tree() -> void:
	if _save_in > 0.0:   # (quitting right after a change: still saved)
		_save_in = -1.0
		_write_active()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("lab_toggle"):
		toggle()
		get_viewport().set_input_as_handled()
	# F2 flips a running A/B; it only starts one from inside the Lab (no surprise A/B mid-game).
	elif event.is_action_pressed("ab_flip") and (ab_slot() != "" or is_open):
		ab_swap()
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	_set_open(true)


func close() -> void:
	_set_open(false)


func toggle() -> void:
	_set_open(not is_open)


func _set_open(on: bool) -> void:
	is_open = on
	if on:
		_read_main()   # (it may have changed since: you can edit it by hand, or get a new one)
	panel.show_open(on)
	if on:
		_warn_stale()
		if _say_on_open != "":
			panel.say(_say_on_open)
			_say_on_open = ""
	Screens.settle()   # (opened over the pause menu, that one still has the game)


func set_console_open(on: bool) -> void:
	console_open = on
	Screens.settle()


# ---------------------------------------------------------------- the sections: what there is to tune here

## Before any level (the main menu): the always-there parts' knobs, with your tuning and your
## Settings on them (the sky, sound, music, controller, window). A level with a player binds
## them again with everything else (_bind_scene).
func _bind_globals() -> void:
	if is_instance_valid(_player):
		return
	_gather(true)
	_apply_all()
	panel.sections_changed()


func _bind_scene() -> void:
	sweep_own_values()
	_gather(false)
	enemy_tabs.build()
	_apply_all()
	panel.sections_changed()


## Every section from the things that join the Lab (LabKnobs): the nodes in its group, in tree order (the autoloads first), and what
## each brings through lab_sections(). All that name the same section share it (the level's hazards). `globals`: only the
## autoloads (no level yet).
func _gather(globals: bool) -> void:
	_sections.clear()
	LabSection.forget()
	if engine_settings == null:
		engine_settings = EngineSettings.new()   # (not before: it starts from how the engine is set by now)
	var found := {}   # section -> Found, in the order first seen
	for n: Node in get_tree().get_nodes_in_group(LabKnobs.GROUP):
		if globals and n.get_parent() != get_tree().root:
			continue
		_ask(n, found, not (globals and n == self))   # (the Lab's own knobs: with a level)
	for section: String in found:
		_add_section_of(section, found[section])


## Something joined the Lab in a level that's already going (LabKnobs.join: a fight started again, a room that comes with a boss's
## next phase): with all else that came this frame it goes into its section, or brings it, and gets your numbers.
func take_in(n: Node) -> void:
	if not has_level():   # (it's found as that starts)
		return
	if _late.is_empty():
		_take_in_late.call_deferred()
	_late.append(n)


func _take_in_late() -> void:
	var came := _late.filter(func(n: Variant) -> bool: return is_instance_valid(n) and (n as Node).is_inside_tree())
	_late.clear()
	if not has_level():   # (it went: the next one's things are looked for as it starts)
		return
	var found := {}
	for n: Node in came:
		_ask(n, found)
	for section: String in found:
		if not has_section(section):
			if _add_section_of(section, found[section]) != null:
				apply_section(section)
			continue
		for thing: Variant in (found[section] as Found).things:
			if is_instance_valid(thing) and not find_section(section).objects.has(thing):
				join_section(section, thing)
	panel.out_of_date = true


# What this node brings: its own settings (`own`), and the sections it has for other things.
func _ask(n: Node, found: Dictionary, own := true) -> void:
	var its := LabKnobs.of(n)
	if own:
		_add_found(found, its[0], [n], its[1], its[2])
	if n.has_method("lab_sections"):
		for more: Array in n.call("lab_sections"):
			_add_found(found, more[0], more[1], more[2], more[3], more[4] if more.size() > 4 else [], more[5] if more.size() > 5 else {})


func _add_section_of(section: String, all: Found) -> LabSection:
	return add_section(section, all.things, all.tab, all.fight, all.leave_out, all.needs)


func _add_found(found: Dictionary, section: String, things: Array, tab: String, fight: bool, leave_out: Array = [], needs := {}) -> void:
	if section == "":
		return
	var all: Found = found.get_or_add(section, Found.new())
	all.things.append_array(things)
	if all.tab == "":
		all.tab = tab
	all.fight = all.fight or fight
	all.leave_out.append_array(leave_out)
	for setting: String in needs:
		all.needs[setting] = LabKnobs.both(all.needs.get(setting, {}), needs[setting])


## A new section with these things in it (LabSection), each remembered as it came. Null when none of them is there.
func add_section(section: String, objects: Array, tab := "", fight := false, leave_out: Array = [], more_needs := {}) -> LabSection:
	var made := LabSection.new(section, objects, leave_out, more_needs)
	if made.objects.is_empty():
		return null
	for clash in made.clashes:
		push_error(clash)
	made.tab = tab
	made.fight = fight
	if fight:
		_fight_sections[section] = true
	for o: Object in made.objects:
		_remember(o, made)
	put_section(made)
	return made


## Shows a section again that was set aside (an enemy's, while none of its kind was there).
func put_section(its: LabSection) -> void:
	_sections[its.title] = its


## One more thing for a section that's here, with the section's numbers on it.
func join_section(section: String, o: Object) -> void:
	var its := find_section(section)
	var said := its.clashes.duplicate()
	its.add(o)
	for clash in its.clashes:   # (it has another script than the ones there)
		if not said.has(clash):
			push_error(clash)
	_remember(o, its)
	for setting: String in its.settings_of(o):
		_put(section, setting, _your_value(section, setting), o)


func drop_section(section: String) -> void:
	_sections.erase(section)


## Leaves out what is gone (freed in the middle of a level, an arena with its boss), and a section with nothing left in it. Before
## any rows are made, or the Lab would ask things that are gone.
func sweep_sections() -> void:
	for its: LabSection in _sections.values():
		if its.sweep():
			panel.out_of_date = true
			if its.objects.is_empty():
				drop_section(its.title)


## There's a level, and what's in it has its sections. (Not in the main menu.)
func has_level() -> bool:
	return is_instance_valid(_player)


## The section with this title (null: it isn't here).
func find_section(title: String) -> LabSection:
	return _sections.get(title)


func has_section(title: String) -> bool:
	return _sections.has(title)


## Every section there is now, in order.
func section_titles() -> Array:
	return _sections.keys()


func setting_info(section: String, setting: String) -> Dictionary:
	return (_sections[section] as LabSection).info(setting) if _sections.has(section) else {}


# Keeps the values this thing came with, the first time it's seen: what Reset puts back.
func _remember(o: Object, its: LabSection) -> void:
	var own: Dictionary = _own.get_or_add(o.get_instance_id(), {})
	var settings := its.settings_of(o)
	if own.has_all(settings):
		return
	for setting: String in settings:
		if not own.has(setting):
			own[setting] = o.get(setting)


## Forgets what the ones long gone came with (a level that was left, enemies that died).
func sweep_own_values() -> void:
	for id: int in _own.keys():
		if not is_instance_id_valid(id):
			_own.erase(id)


## A kit fight was built (or built again by a retry) after the scene was bound: its parts get
## their sections now, with the Lab's numbers on them.
func bind_fight() -> void:
	enemy_tabs.bind_fight()


## What it brings: the engine, then with a level what goes for every level and enemy (in its own section: saved values go by
## that name), the debug views and the conditions (the shared numbers, then each condition and reaction file: docs/conditions.md).
func lab_sections() -> Array:
	var out: Array = [["Engine", [engine_settings], "HUD & screen", false]]
	if not is_instance_valid(_player):
		return out
	out.append([lab_section, [level_tuning, enemy_tuning], lab_tab, false])
	out.append(["Debug", [viz], "Testing", false])
	out.append(["Conditions", [condition_tuning], "Status effects", false])
	for d in ConditionBook.main().conditions:
		if d != null:
			out.append(["Condition: " + d.label(), [d], "Status effects", false])
	for r in ConditionBook.main().reactions:
		if r != null:
			out.append(["Reaction: " + r.label(), [r], "Status effects", false, r.lab_leaves_out()])
			if r.burst and r.ring != null:
				out.append(["Reaction: %s ring" % r.label(), [r.ring], "Status effects", false])
	return out


# ---------------------------------------------------------------- the numbers on the game

## Set one setting on everything in a section that has it (null = what each of them starts with).
func _apply(section: String, setting: String, value: Variant) -> void:
	for o: Variant in (_sections[section] as LabSection).owners(setting):   # untyped: an enemy in it may be gone
		if is_instance_valid(o):
			_put(section, setting, value, o)


# The same on one of them. In someone's game online theirs wins.
func _put(section: String, setting: String, value: Variant, o: Object) -> void:
	if not _held.is_empty() and held(section, setting):
		value = _held[section][setting]
	o.set(setting, Settings.on_top(section, setting, value if value != null else _start_value(section, setting, o)))


func _apply_all() -> void:
	for section: String in _sections:
		apply_section(section)


## Every setting of one section on the game: your number, or what it starts with.
func apply_section(section: String) -> void:
	var yours: Dictionary = _overrides.get(section, {})   # (thousands of settings at every load: looked up once)
	for info: Dictionary in (_sections[section] as LabSection).settings:
		var saved: Variant = yours.get(info["name"])
		_apply(section, info["name"], null if saved == null else TuningFiles.from_json(saved, info["type"]))


## Set a setting again as the Lab has it (a player setting on it changed: Settings).
func reapply(section: String, setting: String) -> void:
	if not setting_info(section, setting).is_empty():
		_apply(section, setting, _your_value(section, setting))
		panel.refresh(section, setting)   # (what shows behind it follows: needs_met)


# Your saved number for it (null: you have none).
func _your_value(section: String, setting: String) -> Variant:
	var saved: Variant = (_overrides.get(section, {}) as Dictionary).get(setting)
	return null if saved == null else TuningFiles.from_json(saved, setting_info(section, setting)["type"])


# What a setting is on this object with no number of yours for it: MAIN's in an exported game, else what its script or scene has.
func _start_value(section: String, setting: String, o: Object) -> Variant:
	var own: Variant = (_own.get(o.get_instance_id(), {}) as Dictionary).get(setting)
	var main: Variant = (_base.get(section, {}) as Dictionary).get(setting)
	return TuningFiles.from_json(main, typeof(own)) if main != null and own != null else own


# What a setting is read from (null: its section isn't here, or everything in it is gone).
func _owner_of(section: String, setting: String) -> Object:
	return (_sections[section] as LabSection).owner(setting) if _sections.has(section) else null


## A setting's value as the Lab has it (a player setting on it is not counted: the game gets
## the two together, the Lab shows and saves its own). Its section isn't here: lab_value.
func current_value(section: String, setting: String) -> Variant:
	var o := _owner_of(section, setting)
	return lab_value(section, setting) if o == null or Settings.works_on(section, setting) else o.get(setting)


## ...as its row shows it: one you picked in the pause menu stands in its place, so that's what it is, and a click here goes on from there.
func shown_value(section: String, setting: String) -> Variant:
	var o := _owner_of(section, setting)
	return o.get(setting) if o != null and Settings.picked_over(section, setting) else current_value(section, setting)


## The Lab's own value for a setting: online, the host's; else your tuning; else what it starts with.
## Null when its section isn't here and nothing is saved for it.
func lab_value(section: String, setting: String) -> Variant:
	if held(section, setting):
		return _held[section][setting]
	if setting_info(section, setting).is_empty():
		return tuning_of(section).get(setting)
	var yours: Variant = _your_value(section, setting)
	return yours if yours != null else _without_yours(section, setting)


# What it is with no number of yours for it (null when its section isn't here).
func _without_yours(section: String, setting: String) -> Variant:
	var o := _owner_of(section, setting)
	return _start_value(section, setting, o) if o != null else null


## What Reset puts back: MAIN's number, or the files' own where MAIN has none (null when its section isn't here).
func default_value(section: String, setting: String) -> Variant:
	var mains: Variant = _mains_value(section, setting)
	return mains if mains != null else own_value(section, setting)


# MAIN's number for a setting (null: it has none, or the setting isn't here).
func _mains_value(section: String, setting: String) -> Variant:
	var mains: Variant = (_meant.get(section, {}) as Dictionary).get(setting)
	var info := setting_info(section, setting) if mains != null else {}
	return null if info.is_empty() else TuningFiles.from_json(mains, info["type"])


## The number the scene, script or .tres has, whatever the Lab puts over it.
func own_value(section: String, setting: String) -> Variant:
	var o := _owner_of(section, setting)
	return (_own.get(o.get_instance_id(), {}) as Dictionary).get(setting) if o != null else null


## Change a setting: on the game now, saved in a moment. Null = back to default_value. (The rows, the console, tests, tools.)
func set_value(section: String, setting: String, value: Variant) -> void:
	if setting_info(section, setting).is_empty() or _owner_of(section, setting) == null:
		push_warning("Lab: unknown setting %s/%s" % [section, setting])
		return
	if value == null:   # (a reset is a step of its own, not the end of the drag before it)
		new_step()
		value = _mains_value(section, setting)
	var picks := Settings.lab_changed(section, setting)
	_apply(section, setting, value)
	get_tree().call_group(&"pop_ups", "queue_redraw")   # (what's on screen shows the change at once, paused too)
	if (_sections[section] as LabSection).is_not_saved(setting):   # (a switch that's only for now: the next start has it as it was)
		panel.refresh(section, setting)
		return
	# (MAIN's number is saved also where the files have the same: yours holds all of MAIN's. In an exported game MAIN is underneath.)
	var keep := value != null and (not TuningFiles.same(value, _without_yours(section, setting)) or (_base.is_empty() and TuningFiles.same(value, _mains_value(section, setting))))
	_save(section, setting, TuningFiles.to_json(value) if keep else null)
	if not picks.is_empty():
		_undo().note_picks(section, setting, picks, "%s, %s" % [short_name(section), LabNames.of(section, setting)])
		panel.show_undo()
	panel.refresh(section, setting)
	_save_in = 0.3


# What is saved for a setting from now on, as a file has it (null: nothing, it has that number without). Undo can put back what was.
func _save(section: String, setting: String, value: Variant) -> void:
	var yours: Dictionary = _overrides.get(section, {})
	var was: Variant = yours.get(setting)
	if (typeof(was) == typeof(value) or ((was is float or was is int) and (value is float or value is int))) and was == value:   # (a file has every number as a float)
		return
	if not _is_place(section, setting):
		_undo().note(section, setting, was, "%s, %s" % [short_name(section), LabNames.of(section, setting)])
		panel.show_undo()
	if value == null:
		yours.erase(setting)
	else:
		yours[setting] = value
	if yours.is_empty():
		_overrides.erase(section)
	else:
		_overrides[section] = yours


## Your saved numbers: {section: {setting: value}} (don't write in it: set_value). In the project that's all that isn't the
## files' own, and what MAIN has; what of it isn't as MAIN has it: changed().
func tuning() -> Dictionary:
	return _overrides


## It isn't as MAIN has it (as the files have it, where MAIN has no number). Not known what the files have, because it isn't in this
## place: then only the same number saved on both sides counts as MAIN's.
func is_changed(section: String, setting: String) -> bool:
	var yours: Variant = (_overrides.get(section, {}) as Dictionary).get(setting)
	if yours == null:
		yours = (_base.get(section, {}) as Dictionary).get(setting)
	var mains: Variant = (_meant.get(section, {}) as Dictionary).get(setting)
	if (yours == null and mains == null) or _is_place(section, setting):   # (where you are is a pick, not a number)
		return false
	var info := setting_info(section, setting)
	if info.is_empty():   # (one only MAIN has, of a setting that's gone from the game: nothing to put back)
		return not TuningFiles.same(yours, mains) and (yours != null or LabDocs.is_made(setting))
	var files: Variant = own_value(section, setting) if yours == null or mains == null else null
	return not TuningFiles.same(files if yours == null else TuningFiles.from_json(yours, info["type"]), files if mains == null else TuningFiles.from_json(mains, info["type"]))


## [your number, MAIN's] as the files have them, for what isn't in this place (null: none saved, it plays with its own).
func saved_values(section: String, setting: String) -> Array:
	var mains: Variant = (_meant.get(section, {}) as Dictionary).get(setting)
	return [tuning_of(section).get(setting), mains]


## The settings of a section that aren't as MAIN has them, in this place or not.
func changed_in(section: String) -> Array:
	var saved := (_overrides.get(section, {}) as Dictionary).merged(_meant.get(section, {}))
	return saved.keys().filter(func(setting: String) -> bool: return is_changed(section, setting))


## All that isn't as MAIN has it: {section: [settings]}.
func changed() -> Dictionary:
	var out := {}
	for section: String in _overrides.merged(_meant):
		if not (_overrides.get(section, {}) is Dictionary and _meant.get(section, {}) is Dictionary):   # (a file edited by hand may hold anything)
			continue
		var its := changed_in(section)
		if not its.is_empty():
			out[section] = its
	return out


## What it's measured from, in a word: "MAIN" ("default" in a run on the files' own numbers).
func meant_is() -> String:
	return "MAIN" if not _meant.is_empty() else "default"


## A section's saved numbers, for what reads them before the section is here (the main menu).
func tuning_of(section: String) -> Dictionary:
	return (_base.get(section, {}) as Dictionary).merged(_overrides.get(section, {}), true)


## The game is meant to be as these saved values (MAIN) have it, and starts so: only what you change on top is saved from now on.
func start_from(values: Dictionary) -> void:
	_base = TuningFiles.without_place(TuningMigrations.carry_over(values.duplicate(true)))
	_meant = _base


## False: it did nothing (MAIN_BROKEN).
func reset_section(section: String) -> bool:
	if _main_wont_read():
		return false
	_all_at_once("Reset " + short_name(section), func() -> void: _reset(section, _to_reset(section)))
	return true


## Puts back just what these places of the layout show (a section whose group sits in another tab keeps that group's changes).
func reset_entries(entries: Array, said: String) -> void:
	if _main_wont_read():
		return
	_all_at_once(said, func() -> void:
		for entry: String in entries:
			var its := find_section(LabLayout.section_of(entry))
			if its != null:
				var shown := its.settings_at(entry)
				_reset(its.title, _to_reset(its.title).filter(func(setting: String) -> bool: return shown.has(setting))))


## Everything back to MAIN. False: it did nothing (MAIN_BROKEN).
func reset_all() -> bool:
	if _main_wont_read():
		return false
	_all_at_once("Reset ALL", func() -> void:
		for title: String in _overrides.merged(_meant):
			if _overrides.get(title, {}) is Dictionary and _meant.get(title, {}) is Dictionary:
				_reset(title, _to_reset(title)))
	return true


# What a reset puts back in a section. In an exported game also a number of yours that is MAIN's by chance: the next version's MAIN may
# have another, and what was reset follows it.
func _to_reset(section: String) -> Array:
	var its := changed_in(section)
	if not _base.is_empty():
		for setting: String in _overrides.get(section, {}):
			if not (its.has(setting) or _is_place(section, setting)):
				its.append(setting)
	return its


## One setting back to MAIN, in this place or not.
func reset_setting(section: String, setting: String) -> void:
	new_step()
	_reset(section, [setting])


func _reset(section: String, settings: Array) -> void:
	for setting: String in settings:
		if _owner_of(section, setting) != null and not setting_info(section, setting).is_empty():
			set_value(section, setting, null)
		else:   # (not in this place: nothing to set, only what is saved for it)
			var mains: Variant = (_meant.get(section, {}) as Dictionary).get(setting)
			_save(section, setting, null if mains == (_base.get(section, {}) as Dictionary).get(setting) else mains)
			_save_in = 0.3
			panel.refresh(section, setting)


# Something that may change a lot of settings: one step for Undo, and a copy of your tuning as it was before. Did it change any?
func _all_at_once(said: String, change: Callable) -> bool:
	var before := TuningFiles.without_place(_overrides.duplicate(true))
	_undo().begin(said)
	change.call()
	_undo().end()
	panel.show_undo()
	var n := _undo().last_size()
	if TuningFiles.without_place(_overrides.duplicate(true)) == before:
		return false
	_back_up(before, "before " + said)
	panel.list_changed()
	panel.say("%s: %d %s changed. Undo takes it back" % [said, n, "setting" if n == 1 else "settings"])
	return true


# A test keeps none of yours: it may only write in a folder of its own.
func _back_up(tuning_was: Dictionary, why: String) -> void:
	if _use_files or backup_folder != TuningFiles.backup_folder():
		TuningFiles.back_up(backup_folder, tuning_was, why)
		panel.list_presets()


func _is_place(section: String, setting: String) -> bool:
	return section == "Lab" and setting == "play_mode"


# ---------------------------------------------------------------- taking back what you did (LabUndo)

func _undo() -> LabUndo:
	return _undos.get_or_add(ab_slot(), LabUndo.new())


## The next change is a step of its own for Undo, also when it's the same setting again right away.
func new_step() -> void:
	_undo().settle()


## What Undo would take back, in words ("" = nothing).
func undo_says() -> String:
	return _undo().says()


## Takes back the last thing you did here: a setting you changed, a reset, a preset you loaded or saved over another. Returns
## what it was ("" = there was nothing).
func undo() -> String:
	var step := _undo().take()
	if step == null:
		return ""
	if step.file != "":
		var now: Variant = TuningFiles.parse(TuningFiles.text_of(step.file))   # (what's in it goes: a copy stays)
		if now is Dictionary:
			_back_up(now, "%s before Undo" % step.file.get_file().get_basename())
		SafeFile.write_text(step.file, step.text)
		_read_main()
		panel.list_presets()
	for section: String in step.was:
		var yours: Dictionary = _overrides.get(section, {})
		for setting: String in step.was[section]:
			if step.was[section][setting] == null:
				yours.erase(setting)
			else:
				yours[setting] = step.was[section][setting]
		if yours.is_empty():
			_overrides.erase(section)
		else:
			_overrides[section] = yours
		for setting: String in step.was[section]:
			if _sections.has(section):
				reapply(section, setting)
		_save_in = 0.3
	for id: String in step.picks:
		Settings.set_value(id, step.picks[id])
	get_tree().call_group(&"pop_ups", "queue_redraw")
	panel.refresh_all()
	panel.show_undo()
	panel.say("Undone: %s" % step.said)
	return step.said


# ---------------------------------------------------------------- online: the host's numbers (NetTuning)

## Online in someone else's game: their numbers ({ "Section/knob": value }) win over yours
## until release_held(). Knobs that aren't yours (or don't exist here) are skipped.
func hold(values: Dictionary) -> void:
	var had := _held
	_held = {}
	for key: String in values:
		var title := key.get_slice("/", 0)
		var setting := key.get_slice("/", 1)
		if _is_players(title) and not setting_info(title, setting).is_empty():
			(_held.get_or_add(title, {}) as Dictionary)[setting] = values[key]
	for title: String in had:   # (a knob the host no longer sends: back to yours)
		for setting: String in had[title]:
			if not held(title, setting):
				reapply(title, setting)
	for title: String in _held:
		for setting: String in _held[title]:
			_apply(title, setting, null)
	panel.refresh_all()


## Back to your own numbers (you left their game).
func release_held() -> void:
	if _held.is_empty():
		return
	_held = {}
	_apply_all()
	panel.refresh_all()


func held(section: String, setting: String) -> bool:
	return (_held.get(section, {}) as Dictionary).has(setting)


## Your numbers (the player's own sections: you, your guns, sword, punches, moves, items)
## for these knob names: { "Section/knob": value }.
func player_values(knobs: Array) -> Dictionary:
	var out := {}
	for title: String in _sections:
		if _is_players(title):
			for info: Dictionary in (_sections[title] as LabSection).settings:
				if knobs.has(String(info["name"])):
					out["%s/%s" % [title, info["name"]]] = current_value(title, info["name"])
	return out


# A section of the player's own (you, a gun's stats, a blade's, a swung weapon's, a move, an item), all of it.
func _is_players(title: String) -> bool:
	var it := find_section(title)
	return it != null and _player != null and it.is_one_of_each() and it.here().all(func(o: Object) -> bool:
		return o is WeaponStats or o is BladeStats or o is MeleeStats or o == _player or (o is Node and _player.is_ancestor_of(o)))


# ---------------------------------------------------------------- a setting in words

## Where an entry of the layout is shown (LabLayout): [tab, category].
func place_of(entry: String) -> Array:
	var it := find_section(entry)
	if it != null:
		return LabLayout.place_of(entry, it.tab, it.of_fight)
	# (Not in this place: an enemy or an arena. What else the layout doesn't list belongs to a level: World.)
	var of_fight := _fight_sections.has(entry) or entry == "Arena" or LabEnemyTabs.all_defs().any(func(def: FighterDef) -> bool: return def.title == entry)
	return LabLayout.place_of(entry, "" if of_fight or entry.contains(": ") else "World", of_fight)


## The tab a section is shown in.
func tab_of(section: String) -> String:
	return place_of(section)[0]


## Where to find a setting again: "Weapons  ›  Pistol  ›  Bullet".
func path_of(section: String, group: String) -> String:
	var entry := "%s/%s" % [section, group]
	var out := place_of(entry if LabLayout.is_group(entry) else section).duplicate()
	var over := LabLayout.title_over(section, group)
	if over != "":
		out.append(over)
	if is_nested(section) and not LabLayout.stands_apart(section, group):
		out.append(short_name(section))
	var shown := LabLayout.group_name(section, group)
	if shown != "":
		out.append(shown.replace(" > ", "  ›  "))
	return "  ›  ".join(out)


## Sections that come as many parts of one thing (an enemy's moves and parts, the reactions): each
## folds as one inside its category.
func is_nested(title: String) -> bool:
	return (title.contains(": ") and not title.begins_with("Condition: ")) or (_sections.has(title) and (_sections[title] as LabSection).of_fight)


## A section's name inside its category ("Hasp: move leap" -> "Leap").
func short_name(title: String) -> String:
	var given := (_sections[title] as LabSection).shown_as if _sections.has(title) else ""
	return given if given != "" else LabLayout.short_name(title)


## What a setting does (LabDocs), with the other settings it mentions under the names they're shown with. "" = nothing is written.
func knob_doc(section: String, setting: String) -> String:
	var o := _owner_of(section, setting)
	if o == null:
		return ""
	var said := LabNames.doc(section, setting)
	if said == "" and o.has_method("lab_knob_doc"):   # (settings made in code, one per sound: they describe themselves)
		said = o.call("lab_knob_doc", setting)
	if said == "":
		said = LabDocs.of(o.get_script(), setting)
	return _in_shown_names(section, said)


## Where a setting is made, the number it has there, and what lies over it (the console's `where`; hold the mouse on a setting's
## name). In an exported game, which has none of those files, just the name it's saved under.
func where(section: String, setting: String) -> String:
	var said := "%s/%s" % [section, setting]
	var o := _owner_of(section, setting)
	if o == null or OS.has_feature("template"):
		return said
	var made_in: String = setting_info(section, setting)["declared_in"]
	var line := LabOrigin.line_of(made_in, setting)
	said += "\nmade in %s%s" % [made_in.trim_prefix("res://"), ":%d" % line if line > 0 else ""]
	var its_own: Variant = own_value(section, setting)
	var its_script: Script = o.get_script()
	var in_script: Variant = its_script.get_property_default_value(setting)
	if in_script == null or TuningFiles.same(its_own, in_script):   # (null: made in code, one per sound)
		said += ", %s there" % its_own
	else:
		var file := LabOrigin.file_that_sets(o, section, setting, its_own)
		said += "\nset to %s in %s" % [its_own, file.trim_prefix("res://") if file != "" else "code: %s, or what makes or uses it" % its_script.resource_path.trim_prefix("res://")]
	if held(section, setting):
		said += "\nover it: %s, the host's" % _held[section][setting]
	elif _your_value(section, setting) != null:
		said += "\nover it: %s in the Lab, from %s" % [_your_value(section, setting), _your_file()]
	if is_changed(section, setting) and not _meant.is_empty():
		said += "\nMAIN has %s: Reset goes back to that" % default_value(section, setting)
	if Settings.works_on(section, setting):
		said += "\na pause-menu setting works on it too: %s in the game now" % o.get(setting)
	return said


func _in_shown_names(section: String, text: String) -> String:
	if not text.contains("_"):
		return text
	var found := _code_names.search_all(text)
	found.reverse()
	for name_in_code in found:
		var setting := name_in_code.get_string(1)
		for title: String in [section] + _sections.keys():   # (this section's own, else the first that has one called that)
			if (_sections[title] as LabSection).has(setting):
				text = text.left(name_in_code.get_start()) + "\"%s\"" % LabNames.of(title, setting) + text.substr(name_in_code.get_end())
				break
	return text


## The switches are set so this setting does something (LabKnobs lab_needs; one that needs none: always).
func needs_met(section: String, setting: String) -> bool:
	return _is_met(section, _needs_of(section, setting))


func _is_met(section: String, need: Dictionary) -> bool:
	for switch: String in need:
		if switch == LabKnobs.ANY:
			if not (need[switch] as Array).any(func(one: Dictionary) -> bool: return _is_met(section, one)):
				return false
			continue
		var at := switch_place(section, switch)
		if at[0] != section and not has_section(at[0]):   # (a switch of something that isn't here can't be in its way)
			continue
		var value: Variant = shown_value(at[0], at[1])
		if value != null and not (need[switch] as Array).any(func(right: Variant) -> bool: return float(value) > (1.0 if right == LabKnobs.MORE_THAN_ONE else 0.0) if right is String else right == value):   # (the Strings: LabKnobs.SOME, MORE_THAN_ONE)
			return false
	return true


## Where a switch named in lab_needs() is: [section, setting] ("Ammo/endless" from any section, "endless" from its own).
static func switch_place(section: String, switch: String) -> Array:
	return [switch.get_slice("/", 0), switch.get_slice("/", 1)] if switch.contains("/") else [section, switch]


## A setting's value as you'd say it: "on", "0.35", a choice by its name.
func in_words(section: String, setting: String, value: Variant) -> String:
	if value is bool:
		return "on" if value else "off"
	if not (value is int or value is float):
		return str(value)
	var info := setting_info(section, setting)
	if int(info.get("hint", 0)) == PROPERTY_HINT_ENUM:
		for choice: Array in LabSection.choices(info):
			if choice[1] == int(value):
				return choice[0]
	return String.num(value, 4).trim_suffix(".0")


## What it needs, in the Lab's words: "Swing Style snap or classic, Quick Cut off".
func needs_text(section: String, setting: String) -> String:
	return _say_need(section, _needs_of(section, setting), {})


# `said`: the switches whose place was told already.
func _say_need(section: String, need: Dictionary, said: Dictionary) -> String:
	var parts := PackedStringArray()
	for switch: String in need:
		if switch == LabKnobs.ANY:
			parts.append(" or ".join((need[switch] as Array).map(func(one: Dictionary) -> String: return _say_need(section, one, said))))
			continue
		var at := switch_place(section, switch)
		var names := PackedStringArray()
		for value: Variant in need[switch]:
			names.append(in_words(at[0], at[1], value))   # (LabKnobs.SOME, MORE_THAN_ONE: Strings, as they are)
		var home := "" if at[0] == section or said.has(at) or not has_section(at[0]) else " (in %s)" % path_of(at[0], find_section(at[0]).group_of(at[1])).replace("  ›  ", " > ")
		said[at] = true
		parts.append("%s %s%s" % [LabNames.of(at[0], at[1]), " or ".join(names), home])
	return ", ".join(parts)


## The sections that show other settings when this one of another section changes.
func sections_behind(section: String, setting: String) -> Array[String]:
	if _behind.is_empty():
		_behind[""] = [] as Array[String]   # (looked)
		for title: String in _sections:
			for need: Dictionary in (_sections[title] as LabSection).needs().values():
				for switch in LabKnobs.switches_of(need):
					if switch.contains("/"):
						var its: Array[String] = _behind.get_or_add(switch, [] as Array[String])
						if not its.has(title):
							its.append(title)
	return _behind.get("%s/%s" % [section, setting], [] as Array[String])


## Other sections are here now: sections_behind() looks anew.
func forget_behind() -> void:
	_behind.clear()


func _needs_of(section: String, setting: String) -> Dictionary:
	return (_sections[section] as LabSection).needs().get(setting, {}) if _sections.has(section) else {}


# ---------------------------------------------------------------- your files (TuningFiles)

# MAIN as it is now, in the project (an exported game has it inside: start_from).
func _read_main() -> void:
	if not _use_files or OS.has_feature("template"):
		return
	if TuningFiles.is_broken(preset_folder + "/MAIN.json"):   # (what it said before still counts)
		_say_later(MAIN_BROKEN)
		return
	_say_on_open = _say_on_open.replace(MAIN_BROKEN, "").strip_edges()
	var was := _meant
	_meant = TuningFiles.main_preset(preset_folder)
	if panel != null and _meant != was:
		panel.refresh_all()


# It wouldn't read since the game started: a reset of many settings would go to the files' own numbers, not to MAIN's.
func _main_wont_read() -> bool:
	if not _meant.is_empty() or not _use_files or OS.has_feature("template") or not TuningFiles.is_broken(preset_folder + "/MAIN.json"):
		return false
	panel.say(MAIN_BROKEN)
	return true


# Said the next time the Lab opens.
func _say_later(text: String) -> void:
	if not _say_on_open.contains(text):
		_say_on_open = text if _say_on_open == "" else _say_on_open + "\n" + text


## Your saved tuning, as the game starts (it becomes a file of its own with the first change).
func _read_your_tuning() -> void:
	_overrides = TuningFiles.starting_tuning(active_path, preset_folder)
	_last_file_text = TuningFiles.text_of(active_path)
	if TuningFiles.is_broken(active_path):
		SafeFile.read_json(active_path)   # (keeps a copy: the next change writes over the broken one)
		_say_later("%s wouldn't read (a typo in it?). A copy is kept beside it; you're on the MAIN preset now" % active_path.get_file())


# Said in the Output as the game starts: a number changed in the Inspector, a scene or a script does nothing while a saved
# one lies over it.
func _who_wins() -> String:
	if OS.has_feature("template"):
		return "Lab: starts from MAIN, %d settings, with %d of yours on top" % [TuningFiles.count(_base), TuningFiles.count(_overrides)]
	return "Lab: %d saved settings from %s win over the numbers in the scenes and scripts. In the console (` key) \"where <setting>\" tells about one; run with -- --lab-defaults to play without them." % [
		TuningFiles.count(_overrides), _your_file()]


# The file your changes came from: MAIN till there's one of your own.
func _your_file() -> String:
	return (active_path if TuningFiles.reads(active_path) else preset_folder + "/MAIN.json").trim_prefix("res://")


func _write_active() -> void:
	if _use_files:
		var text := TuningFiles.write(active_path, _overrides)
		# A failed write must not look like an outside edit (the poll would reload the old file).
		_last_file_text = text if text != "" else TuningFiles.text_of(active_path)


func _poll_active_file() -> void:
	var text := TuningFiles.text_of(active_path)
	if text == _last_file_text:
		return
	_last_file_text = text
	var data: Variant = TuningFiles.parse(text)
	if data == null:
		SafeFile.read_json(active_path)   # (keeps a copy: the next change here writes over it)
		panel.say("active.json has a JSON error - ignored, a copy is kept beside it")
		return
	_overrides = TuningMigrations.carry_over(data)
	_apply_all()
	panel.refresh_all()
	panel.say("Reloaded tuning from active.json")


## Returns false if the name is empty.
func save_preset(preset_name: String) -> bool:
	var file := preset_name.strip_edges().validate_filename()
	if file.is_empty():
		panel.say("Type a preset name first")
		return false
	var path := "%s/%s.json" % [preset_folder, file]
	var was := TuningFiles.text_of(path)
	var text := TuningFiles.write(path, TuningFiles.without_place(_overrides.duplicate(true)))
	if text == "":
		panel.say("Couldn't save preset '%s'" % file)
		return false
	if was not in ["", text]:   # (it was there, with other numbers: they aren't lost)
		_undo().note_file(path, was, "saving over preset '%s'" % file)
		panel.show_undo()
		var before: Variant = TuningFiles.parse(was)
		if before != null:
			_back_up(before, "%s before you saved over it" % file)
	_read_main()
	panel.list_presets()
	panel.say("Saved preset '%s'%s" % [file, " over the old one. Undo takes it back" if was not in ["", text] else ""])
	return true


## Returns false (and changes nothing) if the preset doesn't exist or won't read.
func load_preset(preset_name: String) -> bool:
	return _load("%s/%s.json" % [preset_folder, preset_name.strip_edges()], "preset '%s'" % preset_name)


## The same with one of the copies the Lab keeps by itself (TuningFiles.back_up).
func load_backup(backup_name: String) -> bool:
	return _load("%s/%s.json" % [backup_folder, backup_name], "backup of %s" % " ".join(backup_name.split(" ").slice(0, 2)))


func _load(path: String, said: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	if TuningFiles.is_broken(path):
		panel.say("The %s has a JSON error - nothing changed" % said)
		return false
	var loaded := TuningFiles.without_place(TuningFiles.read_tuning(path))   # (you stay where you are, whatever an older one says)
	var is_new := _all_at_once("Load " + said, func() -> void:
		for title: String in _overrides.keys():
			for setting: String in (_overrides[title] if _overrides[title] is Dictionary else {}).keys().filter(func(its: String) -> bool: return not _is_place(title, its)):
				if not loaded.get(title) is Dictionary or not (loaded[title] as Dictionary).has(setting):
					_save(title, setting, null)
		for title: String in loaded:
			for setting: String in loaded[title] if loaded[title] is Dictionary else {}:
				_save(title, setting, loaded[title][setting]))
	_apply_all()
	panel.refresh_all()
	_write_active()
	panel.say("Loaded %s%s" % [said, ". Undo takes it back" if is_new else ": it's what you have"])
	return true


func preset_names() -> PackedStringArray:
	return TuningFiles.names_in(preset_folder)


## The copies the Lab kept by itself, the newest first.
func backup_names() -> PackedStringArray:
	return TuningFiles.backups(backup_folder)


# ---------------------------------------------------------------- saved values that reach nothing

## Saved values whose setting doesn't exist anymore (renamed or removed): "Section/setting".
## A value for something that isn't in this scene (another boss's knob) is fine: only a
## name that no script in the project makes counts. Stale values stay in the file (nothing
## is lost) until drop_stale(). `saved`: a preset's (default: yours).
func stale_keys(saved: Variant = null) -> Array:
	var data: Dictionary = saved if saved is Dictionary else _overrides
	var out := []
	for title: String in data:
		if not data[title] is Dictionary:
			continue
		for setting: String in data[title]:
			if not setting_info(title, setting).is_empty():
				continue
			if not LabDocs.is_made(setting):
				out.append("%s/%s" % [title, setting])
	return out


## Forget the stale values (console: stale_drop). Returns how many went.
func drop_stale() -> int:
	var gone := stale_keys()
	_all_at_once("stale_drop", func() -> void:
		for key: String in gone:
			_save(key.get_slice("/", 0), key.get_slice("/", 1), null))
	if not gone.is_empty():
		_write_active()
	_stale_warned = false
	return gone.size()


## Once a session, when the Lab opens: say so if saved tuning points at nothing.
func _warn_stale() -> void:
	if _stale_warned or not is_instance_valid(_player):   # (main menu: nothing bound to check against)
		return
	_stale_warned = true
	var gone := stale_keys()
	if not gone.is_empty():
		panel.say("%d saved value(s) match no setting anymore (renamed?): %s  -  console: stale_drop" % [gone.size(), ", ".join(gone.slice(0, 4))])


# ---------------------------------------------------------------- what you play

## Pick what to play from outside a fight (the main menu): no scene sections needed.
## Saved like the PLAY dropdown. Always stored, every mode: the next scene puts back the value
## the Lab first saw where there's no override (a VERTIGO start, then a fight's door, bounced back).
func choose_mode(mode: int) -> void:
	play_mode = mode
	(_overrides.get_or_add("Lab", {}) as Dictionary)["play_mode"] = mode
	_save_in = 0.3


## Mode to play: the saved choice wins over the live value (it is applied on bind, after the Run starts).
func effective_play_mode() -> int:
	return int((_overrides.get("Lab", {}) as Dictionary).get("play_mode", play_mode))


## PLAY (or Restart): close the Lab and go - you picked something to play.
func restart_scene() -> void:
	if is_open:
		close()
	if get_tree().current_scene != null:   # (none: the next one is on its way in, and reads what you picked)
		GameFlow.restart()


# A new scene came in: if nothing that pauses the game is open, it must not stay paused
# (a mode switch from an open Lab once left the game frozen).
func _unstick_pause() -> void:
	if Screens.is_waiting() and not Screens.holds_game():
		Screens.set_waiting(false)


# ---------------------------------------------------------------- what you folded (the Lab's groups, end screen sections, the key hints)

## Is this group (e.g. "Grapple", "Swing") folded?
func is_folded(section: String, group: String) -> bool:
	return bool(_folded.get("%s/%s" % [section, group], fold_by_default))


## Fold / unfold one group. Remembered (lab/folds.json) between runs.
func set_folded(section: String, group: String, folded: bool) -> void:
	_folded["%s/%s" % [section, group]] = folded
	panel.show_fold(section, group)
	if _use_files:
		TuningFiles.write(TuningFiles.folds_path(), {"folds": _folded})


func _read_your_folds() -> void:
	var saved: Variant = TuningFiles.read(TuningFiles.folds_path()).get("folds")
	if not saved is Dictionary:
		return
	for key: String in saved:
		var title := key.get_slice("/", 0)
		_folded[String(TuningMigrations.MOVED_SECTIONS.get(title, title)) + key.trim_prefix(title)] = bool(saved[key])


# ---------------------------------------------------------------- A/B compare

## "a" / "b" while comparing, "" when off.
func ab_slot() -> String:
	return String(_ab["on"])


## F2. First press: A keeps your tuning now, you go to B (a copy) to change things.
## After that each press stores what you have in this slot and loads the other one.
## The Lab's own settings (what you play, folding...) stay out of it.
func ab_swap() -> void:
	new_step()
	if ab_slot() == "":
		_undos = {"a": _undo(), "b": _undo().copy()}
		_ab = {"on": "b", "a": _tuning_only(_overrides), "b": _tuning_only(_overrides)}
		panel.say("A/B on: A = your tuning, you're on B (a copy). change things, F2 flips")
	else:
		var other := "a" if ab_slot() == "b" else "b"
		_ab[ab_slot()] = _tuning_only(_overrides)
		_overrides = _whole_side(other)
		_ab["on"] = other
		_apply_all()
		panel.refresh_all()
		_save_in = 0.3
		panel.say("now on %s" % other.to_upper())
	_keep_ab()


# The tuning of a side with the Lab's own settings as they are now: those aren't compared.
func _whole_side(side: String) -> Dictionary:
	var labs: Dictionary = (_overrides.get("Lab", {}) as Dictionary).duplicate()
	for setting: String in LAB_TUNING:   # (its tuning knobs come from the side)
		labs.erase(setting)
	var out: Dictionary = (_ab[side] as Dictionary).duplicate(true)
	labs.merge(out.get("Lab", {}))
	out.erase("Lab")
	if not labs.is_empty():
		out["Lab"] = labs
	return out


## Stop comparing and keep the slot you're on.
func ab_stop() -> void:
	if ab_slot() == "":
		return
	var other := "a" if ab_slot() == "b" else "b"
	if _ab[other] != _tuning_only(_overrides):
		_back_up(TuningFiles.without_place(_whole_side(other)), "side %s when you stopped comparing" % other.to_upper())
	panel.say("A/B off: kept %s" % ab_slot().to_upper())
	_undos = {"": _undo()}
	_ab = {"on": "", "a": {}, "b": {}}
	_keep_ab()


func _keep_ab() -> void:
	panel.show_ab()
	panel.show_undo()
	if _use_files:
		TuningFiles.write(TuningFiles.ab_path(), _ab)


func _read_your_ab() -> void:
	var saved := TuningFiles.read(TuningFiles.ab_path())
	if saved.get("on") in ["a", "b"] and saved.get("a") is Dictionary and saved.get("b") is Dictionary:
		_ab = {"on": saved["on"], "a": TuningMigrations.carry_over(saved["a"]), "b": TuningMigrations.carry_over(saved["b"])}


func _tuning_only(all: Dictionary) -> Dictionary:
	var out := all.duplicate(true)
	out.erase("Lab")
	for setting: String in LAB_TUNING:
		if (all.get("Lab", {}) as Dictionary).has(setting):
			(out.get_or_add("Lab", {}) as Dictionary)[setting] = all["Lab"][setting]
	return out


# ---------------------------------------------------------------- does a best time count

## The sections that change the fight itself (looks, sound, camera and debug don't) and aren't as MAIN has them, which is how the
## game is meant to be: a fight's best time and best phase times only count when there are none (FightArena). Each section says
## so itself (LabKnobs lab_fight: you, the fist, the hook, every move, item and weapon), plus what goes for every enemy
## (EnemyTuning.FIGHT).
func tweaked() -> Array:
	var out := _fight_sections.keys().filter(func(title: String) -> bool: return not changed_in(title).is_empty())
	if changed_in("Lab").any(func(setting: String) -> bool: return EnemyTuning.FIGHT.has(setting)):
		out.append("Lab")
	return out
