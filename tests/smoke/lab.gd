extends "res://tests/helpers/suite.gd"
## The Lab: the owner's saved values reach their settings, MAIN is where every setting starts, and a section made by several scripts or whose enemy left works.


func sections() -> Array:
	return [
		section("stale", "Every value the owner saved still reaches a setting", func() -> void: _stale_checks()),
		section("labparts", "One Lab section made by several scripts", func() -> void: await _lab_parts_checks()),
		section("maindefaults", "The MAIN preset as what every setting starts from", func() -> void: await _main_default_checks()),
		section("labgone", "The Lab opened after an enemy kind left", func() -> void: await _lab_gone_enemy_checks()),
	]


# Saved tuning that points at nothing (a knob renamed or removed) is flagged, not silently
# ignored; a knob of a fight that isn't loaded (a fighter's stats) isn't stale; stale_drop forgets only the dead ones. Every
# shared preset must only use knobs that exist.
## An exe starts from the MAIN preset (Lab.start_from): its numbers are the defaults there, only your changes on top are saved.
func _main_default_checks() -> void:
	var lab = root.get_node("Lab")
	var p = get_first_node_in_group("player")
	var own: float = lab.default_value("Player", "run_speed")   # (the script's)
	var saved: Dictionary = lab._overrides.duplicate(true)
	lab._overrides = {}
	lab.start_from({"Player": {"run_speed": own + 5.0}, "Transition": {"fade_out": 0.77}, "Lab": {"play_mode": 12}})
	lab._apply_all()
	var starts: bool = p.run_speed == own + 5.0 and lab.default_value("Player", "run_speed") == own + 5.0 and lab._overrides.is_empty() and lab.tweaked().is_empty()
	var place: bool = lab.effective_play_mode() != 12 and lab.tuning_of("Transition") == {"fade_out": 0.77}
	lab.set_value("Player", "run_speed", own)   # (the script's own number is a change there, and stays one)
	var changed: bool = p.run_speed == own and lab._overrides == {"Player": {"run_speed": own}} and lab.tuning_of("Player")["run_speed"] == own
	lab.reset_all()
	var back: bool = p.run_speed == own + 5.0 and lab._overrides.is_empty()
	_check("an exe's defaults: they're the numbers it starts from (not where you were), Reset goes back to them, only a change on top is saved",
		starts and place and changed and back, [starts, place, changed, back])
	# The user's MAIN itself: every number of it is on the game.
	var n := _main_numbers(true)
	var off := []
	for s: String in lab._base:
		for k: String in lab._base[s]:
			var info: Dictionary = lab.setting_info(s, k)
			if not info.is_empty() and not TuningFiles.same(lab.lab_value(s, k), TuningFiles.from_json(lab._base[s][k], info["type"])):
				off.append("%s/%s" % [s, k])
	_check("an exe's defaults: the MAIN preset's numbers are all on the game", n > 100 and off.is_empty() and p.run_speed == float(lab._base["Player"]["run_speed"]), [n, off.slice(0, 5), p.run_speed])
	_main_numbers(false)
	lab._overrides = saved
	lab._apply_all()
	_check("an exe's defaults: the tests' other sections have the scripts' numbers again", p.run_speed == own and lab._base.is_empty(), [p.run_speed, own])
	# The project fresh from GitHub: no tuning of its own there (user: "will the game open with MY MAIN settings?"), so it starts with MAIN.
	var main: Dictionary = TuningFiles.read_tuning(lab.preset_folder + "/MAIN.json")
	(main.get("Lab", {}) as Dictionary).erase("play_mode")
	var fresh: Dictionary = TuningFiles.starting_tuning("user://no_such_tuning.json", lab.preset_folder)
	_check("a fresh download: with no tuning of its own yet the game starts with the MAIN preset, not where MAIN was saved",
		not FileAccess.file_exists("user://no_such_tuning.json") and fresh == main and fresh.has("Player") and not (fresh.get("Lab", {}) as Dictionary).has("play_mode"), [fresh.size(), main.size()])
	# One that's there is yours, whatever it holds: all reset (empty) stays all reset.
	var mine := "user://smoke_tuning.json"
	var read := []
	for text: String in ["{}", '{"Player": {"run_speed": 11.0}}']:
		var w := FileAccess.open(mine, FileAccess.WRITE)
		w.store_string(text)
		w.close()
		read.append(TuningFiles.starting_tuning(mine, lab.preset_folder))
	DirAccess.remove_absolute(mine)
	_check("your own tuning, once there is one, is all it starts with (MAIN isn't mixed in, reset stays reset)",
		read == [{}, {"Player": {"run_speed": 11.0}}], read)


# A tuning file with a typo in it (it's meant to be edited by hand too) must never cost what was saved in it.
func _broken_tuning_checks() -> void:
	var lab = root.get_node("Lab")
	var dir := "user://smoke_broken"
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	var typo := '{"Player": {"run_speed": 11.0,, }}'
	var write := func(path: String) -> void:
		var w := FileAccess.open(path, FileAccess.WRITE)
		w.store_string(typo)
		w.close()
	write.call(dir + "/active.json")
	var saved: Dictionary = lab._overrides.duplicate(true)
	var active: String = lab.active_path
	lab.active_path = dir + "/active.json"
	lab._read_your_tuning()   # (as the game starts)
	var first: Dictionary = lab._overrides
	lab.active_path = active
	lab._overrides = saved.duplicate(true)
	var kept := Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool: return f.contains(".broken-"))
	var says: bool = lab._say_on_open != ""
	lab._say_on_open = ""
	_check("a tuning file that won't read: a copy is kept beside it, the game starts on MAIN and the Lab says so",
		kept.size() == 1 and FileAccess.get_file_as_string(dir + "/" + kept[0]) == typo and first.has("Player") and says, [kept, first.size(), says])
	var presets: String = lab.preset_folder
	lab.preset_folder = dir
	write.call(dir + "/BROKEN.json")
	var loaded: bool = lab.load_preset("BROKEN")
	lab.preset_folder = presets
	_check("a preset that won't read changes nothing when you load it", not loaded and lab._overrides == saved, [loaded])
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)


## One section of the Lab made by several scripts (tests/data/lab_part_*.gd: two that build on the same one): shown, set, reset,
## saved and loaded, each setting on the things that have it; two scripts that make one with the same name is said as an error.
func _lab_parts_checks() -> void:
	var lab = root.get_node("Lab")
	var load_part := func(which: String, reach: float) -> Node:
		var n: Node = load("res://tests/data/lab_part_%s.gd" % which).new()
		n.set(which + "_reach", reach)   # (as a scene sets it: what Reset puts back)
		current_scene.add_child(n)
		return n
	var one: Node = load_part.call("one", 2.5)
	var other_one: Node = load_part.call("one", 4.0)
	var two: Node = load_part.call("two", 3.0)
	lab._bind_scene()
	# Shown: every setting of both, the one from the script they build on once, groups with one name as one, under its own rows.
	var its: LabSection = lab.find_section("Two parts")
	var headings: Array = its.props.filter(LabSection.is_heading).map(func(i: Dictionary) -> String: return i["name"])
	var settings: Array = its.settings.map(func(i: Dictionary) -> String: return i["name"])
	_lab_tabs_of(lab, ["Two parts"])
	var rows: Dictionary = lab.panel.rows
	var in_rows: bool = settings.all(func(s: String) -> bool: return rows.has("Two parts/" + s))
	var readout: String = lab.panel._readouts["Two parts"].text if lab.panel._readouts.has("Two parts") else ""
	_check("lab: a section of two different scripts shows the settings of both, the shared one once, with its docs, its line and its place",
		its.objects == [one, other_one, two] and settings.size() == 4 and headings.count("Reach") == 1 and headings.count("Both") == 1 and in_rows and its.clashes.is_empty()
		and lab.tab_of("Two parts") == "World" and lab._fight_sections.has("Two parts") and readout == "the second part reaches 3.0 m"
		and lab.knob_doc("Two parts", "two_reach") == "how far the second part reaches" and lab.knob_doc("Two parts", "shared_speed") == "how fast both parts are"
		and lab.where("Two parts", "two_reach").contains("lab_part_two.gd:"), [settings, headings, in_rows, its.clashes, readout, lab.where("Two parts", "two_reach")])
	# Set: each goes to those that have it, the shared one to all; a switch in one script shows and hides that script's.
	var hidden: bool = not (rows["Two parts/two_reach"] as Control).visible
	lab.set_value("Two parts", "two_grows", true)
	var shows: bool = (rows["Two parts/two_reach"] as Control).visible
	lab.set_value("Two parts", "one_reach", 7.0)
	lab.set_value("Two parts", "two_reach", 5.0)
	lab.set_value("Two parts", "shared_speed", 6.0)
	var parts := [one, other_one, two]
	var now := func() -> Array:
		return [parts[0].one_reach, parts[1].one_reach, parts[2].two_reach, parts[2].two_grows] + parts.map(func(part) -> float: return part.shared_speed)
	var all_set: Array = now.call()
	# Saved, and back to what each came with; then loaded again, on parts that came since too (a new level).
	var presets: String = lab.preset_folder
	lab.preset_folder = "user://_test_lab_parts"
	lab.save_preset("parts")
	var saved: Variant = TuningFiles.read(lab.preset_folder + "/parts.json").get("Two parts")
	var was: Dictionary = lab._overrides.duplicate(true)
	lab.reset_section("Two parts")
	var all_reset: Array = now.call()
	var nothing_left: bool = not lab._overrides.has("Two parts")
	two.free()
	two = load_part.call("two", 1.0)
	parts[2] = two
	lab._bind_scene()
	lab.load_preset("parts")
	var all_loaded: Array = now.call()
	DirAccess.remove_absolute(lab.preset_folder + "/parts.json")
	DirAccess.remove_absolute(lab.preset_folder)
	lab.preset_folder = presets
	was.erase("Two parts")
	lab._overrides = was
	var set_right := [7.0, 7.0, 5.0, true, 6.0, 6.0, 6.0]
	_check("lab: in a section of two scripts a setting goes to the things that have it; reset gives each its own back, a preset has them all",
		hidden and shows and all_set == set_right and all_reset == [2.5, 4.0, 3.0, false, 1.0, 1.0, 1.0] and nothing_left and all_loaded == set_right
		and saved == {"one_reach": 7.0, "two_reach": 5.0, "two_grows": true, "shared_speed": 6.0}, [hidden, shows, all_set, all_reset, nothing_left, saved, all_loaded])
	# Two scripts that make a setting with one name: said, and only the first one's works.
	var clash: Node = load("res://tests/data/lab_part_clash.gd").new()
	var mixed := LabSection.new("Mixed", [one, clash])
	_check("lab: two scripts that make a setting with the same name in one section: said with both files, and the setting stays the first one's",
		mixed.clashes.size() == 1 and mixed.clashes[0].contains("lab_part_one.gd") and mixed.clashes[0].contains("lab_part_clash.gd") and mixed.clashes[0].contains("one_reach")
		and mixed.owners("one_reach") == [one] and mixed.owners("its_own") == [clash], [mixed.clashes, mixed.owners("one_reach"), mixed.owners("its_own")])
	clash.free()
	await _lab_parts_gone_checks([one, other_one, two])
	lab._bind_scene()
	_where_checks()


# The same section when things in it are freed in the middle of a level, and others join: only what's there is shown and saved.
func _lab_parts_gone_checks(parts: Array) -> void:
	var lab = root.get_node("Lab")
	var names := func() -> Array: return lab.find_section("Two parts").settings.map(func(i: Dictionary) -> String: return i["name"])
	var errors := _ErrorCount.new()
	OS.add_logger(errors)
	lab.open()
	lab.panel.tabs.current_tab = range(lab.panel.tabs.get_tab_count()).filter(func(i: int) -> bool: return lab.panel.tabs.get_tab_title(i) == "World")[0]
	lab.panel.fill_whole_tab(lab.panel.tabs.current_tab)
	var had_row: bool = lab.panel.rows.has("Two parts/two_reach")
	# The second part goes with the Lab open: the rows there hold, and the next tab you look at makes them anew.
	parts[2].free()
	lab.panel.refresh_all()
	lab.panel.search_for("second part")
	lab.panel.search_for("")
	var world: int = lab.panel.tabs.current_tab
	lab.panel.tabs.current_tab = world - 1
	await _frames(2)
	lab.panel.tabs.current_tab = range(lab.panel.tabs.get_tab_count()).filter(func(i: int) -> bool: return lab.panel.tabs.get_tab_title(i) == "World")[0]
	await _frames(2)
	lab.panel.fill_whole_tab(lab.panel.tabs.current_tab)
	var rows: Dictionary = lab.panel.rows
	var row_gone: bool = not rows.has("Two parts/two_reach") and rows.has("Two parts/one_reach") and rows.has("Two parts/shared_speed")
	lab.close()
	var left: Array = names.call()
	lab.set_value("Two parts", "two_reach", 9.0)   # (says in the Output that there's no such setting here)
	var not_saved: bool = not lab.is_changed("Two parts", "two_reach")
	# Another one like it joins, then one with a third script once the first ones are gone: its settings are there, no clash with theirs.
	var two: Node = load("res://tests/data/lab_part_two.gd").new()
	lab.join_section("Two parts", two)
	var back: Array = names.call()
	parts[0].free()
	parts[1].free()
	var third: Node = load("res://tests/data/lab_part_clash.gd").new()
	lab.join_section("Two parts", third)
	var third_has: Array = names.call()
	third_has.sort()
	lab.set_value("Two parts", "its_own", 6.0)
	lab.set_value("Two parts", "one_reach", 3.0)
	var third_works: bool = third.its_own == 6.0 and third.one_reach == 3.0 and third_has == ["its_own", "one_reach", "shared_speed", "two_grows", "two_reach"]
	lab.reset_section("Two parts")
	# Nothing of it left: no section.
	two.free()
	third.free()
	lab.open()
	var section_gone: bool = not lab.has_section("Two parts")
	lab.close()
	OS.remove_logger(errors)
	_check("lab: a thing of a shared section is freed in the middle of a level: its settings go, the others' stay, a new one's join, no errors",
		had_row and row_gone and left == ["shared_speed", "one_reach"] and not_saved and back.has("two_reach") and third_works and section_gone and errors.n == 1,   # (1: what set_value said)
		[had_row, row_gone, left, not_saved, back, third_works, third_has, section_gone, errors.n])


# From a setting to its file (the console's `where`, and holding the mouse on its name), and the console with no player there.
func _where_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Player", "run_speed", 21.5)
	var said: String = lab.where("Player", "run_speed")
	lab.set_value("Player", "run_speed", null)
	var made_in: PackedStringArray = said.get_slice("made in ", 1).get_slice("\n", 0).get_slice(",", 0).split(":")
	var its_line: String = FileAccess.get_file_as_string("res://" + made_in[0]).split("\n")[int(made_in[1]) - 1] if made_in.size() == 2 else ""
	# ...and one that a scene or a .tres sets to something else than its script does.
	var set_in := ""
	for section: String in lab.section_titles():
		for setting: String in lab.find_section(section).settings_at(section):
			if set_in == "" and lab.where(section, setting).contains("\nset to "):
				set_in = lab.where(section, setting)
	var file: String = set_in.get_slice("\nset to ", 1).get_slice("\n", 0).get_slice(" in ", 1).get_slice(",", 0)
	_check("lab: `where` says the file and line a setting is made on, the number a scene or a .tres sets it to, and the Lab's over it",
		its_line.contains("var run_speed") and said.contains("over it: 21.5 in the Lab") and file.get_extension() in ["tscn", "tres"] and FileAccess.file_exists("res://" + file), [said, its_line, set_in])
	_check("lab: `where` finds a setting by its name in the code and by the one the Lab shows",
		lab.console.settings_called("dash_speed", ["Player", "Dash"]) == [["Dash", "dash_speed"]] and lab.console.settings_called("Show FPS And Speed", lab.section_titles()) == [["Lab", "show_stats"]],
		[lab.console.settings_called("dash_speed", ["Player", "Dash"]), lab.console.settings_called("Show FPS And Speed", lab.section_titles())])
	# ...your weapon plays with a copy of its file: the file is named.
	var pistol: WeaponStats = Weapons.def(Weapons.slot_of(&"pistol")).stats
	var in_its_file: Array = lab.find_section("Pistol").settings.map(func(i: Dictionary) -> String: return lab.where("Pistol", i["name"])).filter(func(w: String) -> bool: return w.contains("\nset to "))
	_check("lab: `where` names a weapon's own file (%d of the pistol's settings)" % in_its_file.size(),
		in_its_file.size() > 5 and in_its_file.all(func(w: String) -> bool: return w.contains(" in " + pistol.resource_path.trim_prefix("res://"))), in_its_file.slice(0, 3))
	# ...and one that no file sets: the heal flask's own script does, as it's made; the run or the arena, in a fight.
	var in_code: String = lab.where("Heal flask", "charges_max")
	_check("lab: `where` says when it's code that sets a number, not a scene",
		in_code.contains("\nset to 3 in code: scripts/items/heal_flask.gd"), in_code)
	# In the main menu there's no player and no section of one.
	var sections: Dictionary = lab._sections
	var you = lab._player
	lab._sections = {}
	lab._player = null
	lab.console.cmd_god()   # (it used to stop on an error)
	var nothing: Variant = lab.current_value("Player", "invulnerable")
	lab._sections = sections
	lab._player = you
	_check("lab: with no player there, a setting has no value and the console's `god` changes nothing", nothing == null and not lab.is_changed("Player", "invulnerable"), nothing)


func _stale_checks() -> void:
	_broken_tuning_checks()
	var lab = root.get_node("Lab")
	var saved: Dictionary = lab._overrides.duplicate(true)
	lab._overrides = {"Player": {"zz_renamed_knob": 1.0, "run_speed": 9.0}, "SOME FIGHTER: stats": {"max_health": 900.0}, "Gone section": {"zz_other": 1}}
	var st: Array = lab.stale_keys()
	st.sort()
	var flagged: bool = st == ["Gone section/zz_other", "Player/zz_renamed_knob"]
	var dropped: int = lab.drop_stale()
	var kept: bool = lab._overrides == {"Player": {"run_speed": 9.0}, "SOME FIGHTER: stats": {"max_health": 900.0}}
	lab._overrides = saved
	# Your own tuning (what you play now, and every preset: MAIN) loaded as the Lab loads it: every value still reaches a setting.
	var bad_presets := []
	var files := [lab.active_path] if FileAccess.file_exists(lab.active_path) else []
	for f in DirAccess.get_files_at(lab.preset_folder):
		if f.ends_with(".json"):
			files.append(lab.preset_folder + "/" + f)
	for path: String in files:
		var saved_there: Dictionary = TuningFiles.read_tuning(path)
		var dead: Array = lab.stale_keys(saved_there) + _saved_in_the_wrong_section(saved_there)
		if not dead.is_empty():
			bad_presets.append([path.get_file(), dead])
	# Every old name the migrations know: nothing in the game has it anymore (a step on a living name would run at every start), and
	# what was saved under it arrives in settings that are there.
	var astray := []
	for old: String in TuningMigrations.MOVED:
		var arrived: Dictionary = TuningMigrations.carry_over({old.get_slice("/", 0): {old.get_slice("/", 1): 1.0}})
		if not lab.setting_info(old.get_slice("/", 0), old.get_slice("/", 1)).is_empty() or arrived.is_empty():
			astray.append(old)
		for s: String in arrived:
			for k: String in arrived[s]:
				if lab.setting_info(s, k).is_empty():
					astray.append("%s -> %s/%s" % [old, s, k])
	for old: String in TuningMigrations.MOVED_SECTIONS:
		if lab.has_section(old) or not lab.has_section(TuningMigrations.MOVED_SECTIONS[old]):
			astray.append(old)
	for old: String in TuningMigrations.GONE:
		if not lab.setting_info(old.get_slice("/", 0), old.get_slice("/", 1)).is_empty():
			astray.append(old)
	_check("lab: a saved value in a section that has no such setting, or whose name nothing has, is found (what a renamed section leaves behind), one for an enemy that isn't here isn't",
		_saved_in_the_wrong_section({"Player": {"run_speed": 9.0, "hook_speed": 1.0}, "Swordd": {"damage": 1.0}, "Winch: move no such move": {"damage": 1.0}}) == ["Player/hook_speed", "Swordd"],
		_saved_in_the_wrong_section({"Player": {"run_speed": 9.0, "hook_speed": 1.0}, "Swordd": {"damage": 1.0}, "Winch: move no such move": {"damage": 1.0}}))
	_check("lab: what was saved under an old name (%d of them) lands on a setting that is there, and no old name is a setting today" % TuningMigrations.MOVED.size(), astray.is_empty(), astray)
	_check("lab: a saved value for a setting that is gone (the hook's Pull Time Before Swing) is left out, the rest of its section stays",
		TuningMigrations.carry_over({"Grapple": {"zip_time": 0.6, "hook_speed": 180.0}}) == {"Grapple": {"hook_speed": 180.0}} and TuningMigrations.carry_over({"Grapple": {"zip_time": 0.6}}).is_empty())
	_check("lab: stale saved values flagged (a fight not loaded here keeps its knobs), stale_drop forgets only those; your saved tuning (active.json and every preset, %d files) all still reaches a setting" % files.size(),
		flagged and dropped == 2 and kept and bad_presets.is_empty(), [st, dropped, kept, bad_presets])


# The saved values whose section is here but has no such setting ("Section/setting"), and the sections with a name nothing has: not
# here, not in the layout, not an enemy's. (Lab.stale_keys only asks if a setting with that name is made anywhere.)
func _saved_in_the_wrong_section(tuning: Dictionary) -> Array:
	var lab = root.get_node("Lab")
	var tabs = load("res://scripts/lab/lab_enemy_tabs.gd")
	var enemies: Array = (tabs.all_defs() + tabs.all_pairs()).map(func(d) -> String: return d.title)
	var out := []
	for section: String in tuning:
		if lab.has_section(section):
			for setting: String in tuning[section]:
				if lab.setting_info(section, setting).is_empty():
					out.append("%s/%s" % [section, setting])
		elif not LabLayout.places().has(section) and not enemies.has(section.get_slice(": ", 0)):
			out.append(section)
	return out


## The Lab opened after an enemy kind left (the user, 2026-12-17: "check my last game, and the error": in THE THROAT,
## the Lab left on Hits & kills, after dying): taking its old tabs away moved it onto the next one, Enemies, which it then
## filled with enemies that were gone (an error for each). Now nothing but the shown tab gets filled.
func _lab_gone_enemy_checks() -> void:
	var M = load("res://scripts/game/modes.gd")
	await _switch_mode(M.id_for_key("throat"), 60)
	while root.get_node("Transition").busy():
		await process_frame
	var lab = root.get_node("Lab")
	var p = get_first_node_in_group("player")
	lab.open()
	await _frames(2)
	var hits: int = range(lab.panel.tabs.get_tab_count()).filter(func(i: int) -> bool: return lab.panel.tabs.get_tab_title(i) == "Hits & kills")[0]
	var enemies_next: bool = lab.panel.tabs.get_tab_title(hits + 1) == "Enemies"
	lab.panel.tabs.current_tab = hits
	lab.close()
	lab.bind_fight()   # (a new fight: the Lab, opened again, fills only the tab you were on)
	await _frames(3)
	lab.open()
	await _frames(2)
	lab.close()
	var had: bool = lab.has_section("Family Reunion")
	for f in p.get_tree().get_nodes_in_group("fighters"):
		if f.def != null and f.def.title == "Family Reunion":
			f.health.take_damage(1e6, f.global_position)
	await _frames(240)
	var gone: bool = not lab.has_section("Family Reunion") and (lab.enemy_tabs.stale or lab.panel.out_of_date)   # (its tabs are built anew as it opens)
	var before: Array = lab.panel._pages.map(func(page) -> bool: return page.is_filled)
	var caught := _ErrorCount.new()
	OS.add_logger(caught)
	lab.open()
	await _frames(2)
	OS.remove_logger(caught)
	var after: Array = lab.panel._pages.map(func(page) -> bool: return page.is_filled)
	var shown: String = lab.panel.tabs.get_tab_title(lab.panel.tabs.current_tab)
	lab.close()
	_check("Lab: opened after an enemy kind left, with the Lab on Hits & kills (Enemies next): no errors, and only that tab is filled, none with what's gone",
		enemies_next and had and gone and not before[0] and caught.n == 0 and shown == "Hits & kills" and after.count(true) == 1 and after[hits], [enemies_next, had, gone, before, caught.n, after, shown])
	await _lab_unfold_checks()
	await _lab_retry_checks(M.id_for_key("beast"))


## The Lab makes a title's rows as you unfold it: thousands at once stood still for up to 3 seconds. What you unfold is right the
## first time: its numbers as they are now, and what does nothing with today's switches hidden, a whole title too.
func _lab_unfold_checks() -> void:
	var lab = root.get_node("Lab")
	lab.open()
	lab.panel.out_of_date = true
	lab.panel.make_tabs()
	lab.set_value("Sword", "guard_enabled", false)
	var weapons: int = range(lab.panel.tabs.get_tab_count()).filter(func(i: int) -> bool: return lab.panel.tabs.get_tab_title(i) == "Weapons")[0]
	lab.panel.tabs.current_tab = weapons
	var none_yet: bool = not lab.panel.rows.has("Sword/guard_enabled") and lab.panel.folds.has("tab:Weapons/Sword") and lab.panel.folds["tab:Weapons/Sword"].is_folded()
	var was_folded: Dictionary = lab._folded.duplicate()
	lab.panel.folds["tab:Weapons/Sword"]._title.pressed.emit()
	var titles: Array = lab.panel.folds.keys().filter(func(k: String) -> bool: return k.begins_with("Sword/"))
	var hidden_unmade: Array = titles.filter(func(k: String) -> bool: return not lab.panel.folds[k].visible)
	var still_none: bool = titles.size() > 5 and not lab.panel.rows.has("Sword/guard_enabled")
	for k: String in titles:
		lab.panel.folds[k]._title.pressed.emit()
	var rows: Dictionary = lab.panel.rows
	var right: bool = rows.has("Sword/guard_enabled") and rows.has("Sword/guard_meter") and rows["Sword/guard_enabled"].visible and not rows["Sword/guard_meter"].visible \
		and rows["Sword/guard_enabled"].label.theme_type_variation == &"LabNameChanged"
	var others: bool = not rows.keys().any(func(k: String) -> bool: return k.begins_with("Pistol/"))
	lab.set_value("Sword", "guard_enabled", null)
	var back: bool = rows["Sword/guard_meter"].visible
	lab._folded = was_folded
	lab.panel.out_of_date = true
	lab.close()
	_check("Lab: a title's rows are made as you unfold it, and are right from the first look (your number, what a switch hides); the rest isn't made",
		none_yet and still_none and right and others and back, [none_yet, still_none, right, others, back, titles.size(), hidden_unmade])


## A fight started again is a new arena with new jump pads and updrafts: they have your numbers, and the Lab still sets them. What a fight
## does to you for its own sake (no respawning in it) is not your setting: the Lab shows yours, and yours doesn't get you out of a death.
func _lab_retry_checks(beast: int) -> void:
	await _switch_mode(beast, 20)
	await _countdown_over()
	var lab = root.get_node("Lab")
	var run = get_first_node_in_group("run")
	var numbers := func(kind: String, setting: String) -> Array:   # (a Breath is an Updraft with a page of its own)
		return run.fight.find_children("*", kind, true, false).filter(func(n: Node) -> bool: return n.lab_section in ["Updrafts", "Jump pads"]).map(func(n: Node) -> float: return n.get(setting))
	var own: Array = numbers.call("Updraft", "lift_speed")
	lab.set_value("Updrafts", "lift_speed", 40.0)
	lab.set_value("Jump pads", "power_scale", 2.0)
	var first = run.fight
	run.fight.retry()
	await _frames(10)
	var caught := _ErrorCount.new()   # (what the Lab knew of the old arena is gone)
	OS.add_logger(caught)
	var kept: Array = numbers.call("Updraft", "lift_speed") + numbers.call("JumpPad", "power_scale")
	lab.set_value("Updrafts", "lift_speed", 25.0)
	var live: Array = numbers.call("Updraft", "lift_speed")
	var saved: Dictionary = lab.tuning_of("Updrafts").duplicate()
	lab.set_value("Updrafts", "lift_speed", null)
	lab.set_value("Jump pads", "power_scale", null)
	var back: Array = numbers.call("Updraft", "lift_speed")
	OS.remove_logger(caught)
	_check("Lab: a fight started again keeps your numbers on its new jump pads and updrafts, and the Lab still sets them, saves them and puts them back",
		run.fight != first and own.size() >= 1 and kept.count(40.0) == own.size() and kept.count(2.0) == kept.size() - own.size() and kept.has(2.0) and live.all(func(v: float) -> bool: return v == 25.0)
		and saved == {"lift_speed": 25.0} and back == own and caught.n == 0, [own, kept, live, saved, back, caught.n])
	# The routes the Lab shows: the beast after you, on its way.
	var f = run.fight.main_fighter()
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	f.brain_on = true
	f.notice()
	var its_way: bool = await _until(func() -> bool: return lab.viz.routes().has(f.mover.nav), 240)
	_check("Lab: Show Enemy Routes has the way of an enemy that comes after you", its_way, [f.situation, f.mover.nav.path, lab.viz.routes().size()])
	f.brain_on = false
	var shows: Variant = lab.default_value("Player", "respawn_on_death")
	lab.set_value("Player", "respawn_on_death", true)
	await _mode_back(10)
	await _switch_mode(beast, 20)   # (the same place, loaded anew)
	await _countdown_over()
	run = get_first_node_in_group("run")
	player = get_first_node_in_group("player")
	player.invulnerable = false
	player.take_hit(player.max_health * 50.0, Vector3.FORWARD, "test")
	await _frames(3)
	_check("Lab: in a fight Respawn On Death shows your own setting, not what the fight does; on, a fight still ends with your death",
		shows == true and run.fight.lost and player.health <= 0.0 and player.process_mode == Node.PROCESS_MODE_DISABLED, [shows, run.fight.lost, player.health, player.process_mode])
	lab.set_value("Player", "respawn_on_death", null)
