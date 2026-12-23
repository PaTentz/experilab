extends "res://tests/helpers/suite.gd"
## The Lab: the owner's saved values reach their settings, MAIN is where every setting starts, and a section made by several scripts or whose enemy left works.


func sections() -> Array:
	return [
		section("stale", "Every value the owner saved still reaches a setting", func() -> void: _stale_checks()),
		section("labparts", "One Lab section made by several scripts", func() -> void: await _lab_parts_checks()),
		section("maindefaults", "The MAIN preset as what every setting starts from", func() -> void: await _main_default_checks()),
		section("labundo", "The Lab: nothing you tuned is lost by one click or the mouse wheel", func() -> void: await _lab_undo_checks()),
		section("labwidths", "The Width settings in degrees, and the sword's settings in a sensible order", func() -> void: await _width_checks()),
		section("labhidden", "The HUD's, the end screens' and the doors' settings show only when they do something", func() -> void: _hidden_checks()),
		section("labdies", "How each enemy dies, under one title of it in the Lab", func() -> void: await _how_it_dies_checks()),
		section("labgone", "The Lab opened after an enemy kind left", func() -> void: await _lab_gone_enemy_checks()),
	]


# Saved tuning that points at nothing (a knob renamed or removed) is flagged, not silently
# ignored; a knob of a fight that isn't loaded (a fighter's stats) isn't stale; stale_drop forgets only the dead ones. Every
# shared preset must only use knobs that exist.
## Each of these does nothing with its switch the other way: there with the first, gone with the second.
func _hidden_checks() -> void:
	var lab = root.get_node("Lab")
	var wrong := []
	for row: Array in [["HUD", "ring_arc", {"crosshair_ring": true}, {"crosshair_ring": false}],
			["HUD", "dash_dot_gap", {"dashes_as_dots": true}, {"dashes_as_dots": false}],
			["HUD", "dash_gap", {"dashes_as_dots": false}, {"dashes_as_dots": true}],
			["HUD", "ring_fade_after", {"ring_always": false}, {"ring_always": true}],
			["HUD", "ring_thickness", {"crosshair_ring": false, "heat_arc": true}, {"crosshair_ring": false, "heat_arc": false}],
			["HUD", "small_cross_size", {"weapon_crosshairs": true}, {"weapon_crosshairs": false}],
			["HUD", "crosshair_size", {"crosshair": true}, {"crosshair": false}],
			["HUD", "hit_marker_size", {"hit_marker": true}, {"hit_marker": false}],
			["HUD", "parry_ring_time", {"parry_ring": 0.5}, {"parry_ring": 0.0}],
			["HUD", "hurt_flash_time", {"hurt_flash": 0.5}, {"hurt_flash": 0.0}],
			["HUD", "dodge_time", {"dodge_frame": 0.0, "dodge_word": true}, {"dodge_frame": 0.0, "dodge_word": false}],
			["HUD", "prompt_size", {"interact_prompt": true}, {"interact_prompt": false, "dodge_word": false}],
			["HUD", "lava_opacity", {"lava_warning": true}, {"lava_warning": false}],
			["HUD", "low_health_strength", {"low_health_edge": true}, {"low_health_edge": false}],
			["HUD", "reload_ring_radius", {"reload_style": 1}, {"reload_style": 0}],
			["HUD", "fade_after", {"always_show": false}, {"always_show": true}],
			["Fight UI", "end_dark", {"death_screen": false, "win_screen": true}, {"death_screen": false, "win_screen": false}],
			["Fight UI", "won_stays", {"win_screen": true}, {"win_screen": false}],
			["Lab", "door_beacon_strength", {"door_beacons": true}, {"door_beacons": false}]]:
		var shows := []
		for switches: Dictionary in [row[2], row[3]]:
			for s: String in switches:
				lab.set_value(row[0], s, switches[s])
			shows.append(lab.needs_met(row[0], row[1]))
			for s: String in switches:
				lab.set_value(row[0], s, null)
		if shows != [true, false]:
			wrong.append([row[1], shows])
	lab.set_value("HUD", "low_health_edge", false)
	var low_stays: bool = lab.needs_met("HUD", "low_health_at") and lab.path_of("HUD", "Low on health").begins_with("Health & style  ›  Your health")
	lab.set_value("HUD", "low_health_edge", null)
	_check("lab: the settings of the crosshair, its ring, the flashes, the end screens and the doors' beams show only with their switch right; Low Health Threshold (the ring goes by it too) stays, with your health; All Doors Unlocked isn't there",
		wrong.is_empty() and low_stays and lab.setting_info("Lab", "doors_unlocked").is_empty(), [wrong, low_stays])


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
	# A number of yours that the next version's MAIN has too isn't "changed", but a reset forgets it: the MAIN after that may have another.
	lab.set_value("Player", "run_speed", own)
	lab.start_from({"Player": {"run_speed": own}})
	var by_chance: bool = lab.changed().is_empty() and lab._overrides.has("Player")
	lab.reset_all()
	_check("an exe's defaults: Reset ALL also forgets a number of yours that is MAIN's by chance", by_chance and lab._overrides.is_empty(), [by_chance, lab._overrides])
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
	await _meant_checks(lab, p, own)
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


## All about an enemy's death is under one title of it, whether it's in this place or not, and the search says it's there. (In a fight with
## a Hasp: its own feel has the color and the pieces.)
func _how_it_dies_checks() -> void:
	var lab = root.get_node("Lab")
	var panel = lab.panel
	await _switch_mode(15, 20)
	lab.open()
	await _frames(2)
	var tab: int = range(panel.tabs.get_tab_count()).filter(func(i: int) -> bool: return panel.tabs.get_tab_title(i) == "Enemies")[0]
	panel.fill_whole_tab(tab)
	var under := {}   # an enemy -> [the titles straight under it, those under "How it dies"]
	for enemy: String in ["Hasp", "Winch"]:
		var titles := func(box: Node) -> Array: return box.get_children().filter(func(n: Node) -> bool: return n is LabFold).map(func(fold: LabFold) -> String: return fold._text)
		var dies: LabFold = panel.folds.get(enemy + "/How it dies")
		under[enemy] = [titles.call(panel.folds["tab:Enemies/" + enemy].box), titles.call(dies.box) if dies != null else []]
	var kills := ["Kill", "Kill sparks", "Big death explosion: sparks", "Big death explosion: chunks", "Big death explosion: embers", "Sword kill", "Punch kill", "Explosion kill"]
	var row: LabRow = panel.rows.get("Hasp: feel/death_pieces")
	var in_it: bool = row != null and (panel.folds["Hasp/How it dies"] as LabFold).is_ancestor_of(row)
	_check("lab: how an enemy dies is under one title of it, last, with its death's color, pieces and shake when it's here",
		under["Winch"][0][-1] == "How it dies" and under["Winch"][1] == kills and under["Hasp"][0][-1] == "How it dies" and under["Hasp"][0].has("Feel") and under["Hasp"][1] == ["Color, pieces and shake"] + kills
			and in_it and not (under["Hasp"][0] + under["Winch"][0]).any(func(title: String) -> bool: return kills.has(title)), [under, in_it])
	_check("lab: the search says where that is, and finds it by those words", lab.path_of("Winch: sword kill", "") == "Enemies  ›  Winch  ›  How it dies  ›  Sword kill"
		and lab.path_of("Hasp: feel", "Entrance and death") == "Enemies  ›  Hasp  ›  How it dies  ›  Color, pieces and shake" and lab.path_of("Hasp: feel", "Flash") == "Enemies  ›  Hasp  ›  Feel  ›  Flash"
		and panel.search.matches("how it dies").size() > 100 and panel.search.matches("how it dies").all(func(hit) -> bool: return hit.is_death()),
		[lab.path_of("Winch: sword kill", ""), lab.path_of("Hasp: feel", "Entrance and death"), lab.path_of("Hasp: feel", "Flash"), panel.search.matches("how it dies").size()])
	# The list is up, and the last of a kind leaves with the game going: its row is one of what isn't here now, and R still works.
	lab._meant = {"Hasp: feel": {"death_pieces": 7.0}}
	lab.set_value("Hasp: feel", "death_pieces", 3.0)
	var button: Button = panel.get_node("%Changed")
	button.button_pressed = true
	button.pressed.emit()
	var was_here: bool = panel.search.rows.has("Hasp: feel/death_pieces")
	paused = false
	for f: Node in get_nodes_in_group("fighters"):
		f.queue_free()
	await _frames(6)
	var away: Node = panel.search._away.get("Hasp: feel/death_pieces")
	var is_away: bool = away != null and not lab.has_section("Hasp: feel")
	if away != null:
		(away.get_child(-1) as Button).pressed.emit()
	_check("lab changed: an enemy that leaves while you look at the list: its row stays one that works", was_here and is_away and lab._overrides["Hasp: feel"]["death_pieces"] == 7.0, [was_here, is_away, lab._overrides.get("Hasp: feel")])
	lab._meant = {}
	lab._overrides.erase("Hasp: feel")
	button.button_pressed = false
	button.pressed.emit()
	lab.close()
	await _mode_back()


## In the project your file holds every number, MAIN's too; what isn't as MAIN has it is "changed": it's in the Changed list with
## MAIN's number, and R, Reset tab and Reset ALL go back to MAIN, not to the scripts' numbers.
func _meant_checks(lab: Node, p: Node, own: float) -> void:
	var saved: Dictionary = lab._overrides.duplicate(true)
	var own_boost: float = lab.own_value("Slide", "slide_boost")
	var own_dash: float = lab.own_value("Dash", "dash_speed")
	lab._meant = {"Player": {"run_speed": own + 5.0}, "Slide": {"slide_boost": own_boost + 3.0}, "Not here: stats": {"health": 50.0, "size": 2.0}}
	lab._overrides = {"_note": "a file edited by hand may hold anything", "Player": {"run_speed": own + 5.0}, "Dash": {"dash_speed": own_dash + 4.0}, "Not here: stats": {"health": 70.0, "size": 2.0}, "Lab": {"play_mode": lab.effective_play_mode()}}
	lab._apply_all()
	# As MAIN: not changed. MAIN's number missing in yours (you play with the script's), one MAIN hasn't, one of an enemy that isn't here: changed.
	_check("lab changed: what isn't as MAIN has it, whichever side has the number, also of what isn't here; never the place you're in",
		lab.changed() == {"Dash": ["dash_speed"], "Not here: stats": ["health"], "Slide": ["slide_boost"]} and p.run_speed == own + 5.0, lab.changed())
	lab.open()
	await _frames(2)
	var panel = lab.panel
	var button: Button = panel.get_node("%Changed")
	var count: String = button.text
	button.button_pressed = true
	button.pressed.emit()
	var rows: Array = panel.search.rows.keys()
	var words := func() -> String: return " ".join(panel.search.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	var said: String = words.call()
	_check("lab changed: the button counts them, and its list shows each with MAIN's number, that of what isn't here too, instead of the tabs",
		count == "Changed (3)" and panel.search.visible and not panel.tabs.visible and rows.size() == 2 and rows.has("Dash/dash_speed") and rows.has("Slide/slide_boost")
			and said.contains("MAIN %s" % lab.in_words("Slide", "slide_boost", own_boost + 3.0))
			and said.contains("70     MAIN 50"), [count, rows, said])
	# R on a row: MAIN's number, and it's saved (yours holds all of them). The row stays till you look again.
	var row: LabRow = panel.search.rows["Slide/slide_boost"]
	var yellow: bool = row.label.theme_type_variation == &"LabNameChanged"
	row._reset.pressed.emit()
	await _frames(2)
	var back: bool = lab.current_value("Slide", "slide_boost") == own_boost + 3.0 and lab._overrides["Slide"]["slide_boost"] == own_boost + 3.0
	_check("lab changed: R puts back MAIN's number and saves it; its row isn't yellow any more, and one less is counted",
		yellow and back and row.label.theme_type_variation == &"LabName" and button.text == "Changed (2)", [yellow, back, row.label.theme_type_variation, button.text])
	lab.set_value("Player", "run_speed", own)   # (the script's own number isn't MAIN's: a change, and nothing saved for it)
	var off_main: bool = lab.is_changed("Player", "run_speed") and not lab._overrides.has("Player")
	lab.reset_all()
	await _frames(2)
	_check("lab changed: Reset ALL is MAIN everywhere, also for what isn't here; nothing is left in the list",
		off_main and lab.changed().is_empty() and p.run_speed == own + 5.0 and lab.current_value("Dash", "dash_speed") == own_dash and lab._overrides["Not here: stats"]["health"] == 50.0
			and button.text == "Changed (0)" and panel.search.rows.is_empty() and String(words.call()).contains("everything is as MAIN has it"), [off_main, lab.changed(), lab._overrides, words.call()])
	lab.undo()
	await _frames(2)
	_check("lab changed: Undo brings them back, in the list too", p.run_speed == own and lab._overrides["Not here: stats"]["health"] == 70.0 and panel.search.rows.size() == 2 and button.text == "Changed (3)",
		[p.run_speed, panel.search.rows.keys(), button.text])
	# MAIN's number is saved also where the file has the same one (else it would count as changed where that thing isn't); R where nothing
	# changed is no step for Undo.
	lab._meant["Slide"]["slide_boost"] = own_boost
	lab._meant["Dash"] = {"dash_charges_max": 1.0}   # (a file has every number as a float)
	lab._overrides["Dash"]["dash_charges_max"] = 1.0
	lab.set_value("Slide", "slide_boost", own_boost + 1.0)
	lab.set_value("Slide", "slide_boost", null)
	var says: String = lab.undo_says()
	lab.set_value("Dash", "dash_charges_max", null)
	var slide: LabSection = lab.find_section("Slide")
	lab.drop_section("Slide")   # (as in the main menu)
	var away_same: bool = not lab.is_changed("Slide", "slide_boost")
	lab.put_section(slide)
	_check("lab changed: R saves MAIN's number even where the file has the same, so it isn't changed where that thing isn't either; R on what is as MAIN is no step for Undo",
		lab._overrides["Slide"]["slide_boost"] == own_boost and away_same and says.contains("Slide Boost") and lab.undo_says() == says, [lab._overrides["Slide"], away_same, says, lab.undo_says()])
	# What isn't here sits under its real place; what no script makes any more (only MAIN has it) isn't listed.
	lab._meant["Nobody: feel"] = {"death_pieces": 4.0, "zz_gone_knob": 3.0}
	lab._meant["Nobody: move leap"] = {"damage": 4.0}
	lab._meant["Winch"] = {"size": 4.0}
	lab._meant["Movers"] = {"speed": 4.0}
	lab._meant["Arena"] = {"wave_gap": 4.0}
	var player: LabSection = lab.find_section("Player")
	lab.drop_section("Player")
	lab._overrides["Player"] = {"jump_height": 9.0}
	panel.search.show_changed()
	said = words.call()
	lab.put_section(player)
	lab._overrides.erase("Player")
	_check("lab changed: what isn't in this place is listed under where it sits, and a setting that's gone from the game isn't",
		said.contains("NOBODY  ›  HOW IT DIES  ›  COLOR, PIECES AND SHAKE") and said.contains("ENEMIES  ›  NOBODY  ›  LEAP") and said.contains("MOVEMENT  ›  JUMPING")
			and said.contains("ENEMIES  ›  WINCH") and said.contains("WORLD  ›  MOVERS") and said.contains("ENEMIES  ›  ARENA") and not said.contains("Gone Knob") and not said.contains("zz_gone"), said)
	# Typing looks for that instead; the box emptied, the tabs are back.
	panel._search_box.text = "slam"
	panel._search_box.text_changed.emit("slam")
	var typed: bool = not button.button_pressed and not panel.search.rows.is_empty() and not panel.search.rows.has("Dash/dash_speed")
	panel.search_for("")
	_check("lab changed: typing in the search leaves the list, and an empty box shows the tabs again", typed and panel.tabs.visible and not panel.search.visible, [typed, panel.tabs.visible])
	# Saved over MAIN: that's how it's meant to be now.
	var keep := [lab.preset_folder, lab._use_files, lab.active_path, lab.backup_folder]
	lab.preset_folder = "user://_test_main"
	lab.backup_folder = "user://_test_main"
	lab.active_path = "user://_test_main/active.json"
	lab._use_files = true
	var n_before: int = lab.changed().size()
	lab.save_preset("MAIN")
	var saved_over: bool = n_before > 0 and lab.changed().is_empty()
	# One with a typo in it: what it said before still counts, and the Lab says so. From the start: no big reset, it would go to the scripts' numbers.
	var good: Dictionary = lab._meant.duplicate(true)
	SafeFile.write_text("user://_test_main/MAIN.json", '{"Player": {"run_speed": 11.0,, }}')
	lab._read_main()
	var kept_good: bool = lab._meant == good and lab._say_on_open.contains("MAIN.json")
	SafeFile.write_text("user://_test_main/MAIN.json", JSON.stringify(good))
	lab._read_main()
	kept_good = kept_good and lab._say_on_open == ""   # (put right: nothing to say any more)
	SafeFile.write_text("user://_test_main/MAIN.json", '{"Player": {"run_speed": 11.0,, }}')
	lab._meant = {}
	var mine: Dictionary = lab._overrides.duplicate(true)
	lab.reset_all()
	var refused: bool = lab._overrides == mine and not mine.is_empty() and panel._status.text.contains("MAIN.json")
	lab._say_on_open = ""
	lab._use_files = keep[1]
	lab.preset_folder = keep[0]
	lab.active_path = keep[2]
	lab.backup_folder = keep[3]
	for f in DirAccess.get_files_at("user://_test_main"):
		DirAccess.remove_absolute("user://_test_main/" + f)
	DirAccess.remove_absolute("user://_test_main")
	_check("lab changed: saving over MAIN empties the list: that is how it's meant to be now", saved_over, [n_before, lab.changed()])
	_check("lab changed: a MAIN with a typo in it: Reset goes on with what it said before; broken from the start, a big reset does nothing and says why", kept_good and refused, [kept_good, refused, panel._status.text])
	lab.close()
	lab._meant = {}
	lab._overrides = saved
	lab._undos = {"": LabUndo.new()}
	lab._save_in = -1.0
	lab._apply_all()
	lab.panel.show_undo()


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


## Slash, guard, slide sweep and punch: how wide each is, in degrees across, more = wider. What was saved the old way (less was wider)
## is as wide as it was. And the sword's Swing settings begin with what a slash does.
func _width_checks() -> void:
	var lab = root.get_node("Lab")
	var old: Dictionary = TuningMigrations.carry_over({"Sword": {"arc": 0.3, "guard_cone": 0.2, "sweep_arc": -0.3}, "Melee": {"cone": 0.55}})
	var again: Dictionary = TuningMigrations.carry_over(old.duplicate(true))
	var now := {"Sword": {"slash_width": 145.0, "guard_width": 157.0, "sweep_width": 215.0}, "Melee": {"punch_width": 113.0}}
	var as_wide := true
	for section: String in now:
		for setting: String in now[section]:
			as_wide = as_wide and absf(float(old[section][setting]) - float(now[section][setting])) < 0.5 and lab.default_value(section, setting) == now[section][setting]
	_check("widths: what was saved the old way is as wide in degrees, once, and so is what the game starts with", as_wide and again == old and not old["Sword"].has("arc") and not old["Melee"].has("cone"), [old, again])
	# In the game: something 60 degrees to the side is out of reach at 100 across, in reach at 140.
	var p = get_first_node_in_group("player")
	var sword = p.find_children("*", "Sword", true, false)[0]
	var cam: Camera3D = p.camera
	var level := Vector3(-cam.global_basis.z.x, 0.0, -cam.global_basis.z.z).normalized()
	var beside: Vector3 = level.rotated(Vector3.UP, deg_to_rad(60.0)) * 2.0
	var reached := []
	for width: float in [100.0, 140.0]:
		lab.set_value("Sword", "slash_width", width)
		lab.set_value("Sword", "guard_width", width)
		var arc = sword.hits._reach()
		arc.look = level
		reached.append([arc.covers(arc.eye + beside, 2.0), sword.guard._in_front(beside)])
	lab.set_value("Sword", "slash_width", null)
	lab.set_value("Sword", "guard_width", null)
	var over: bool = is_equal_approx(Combat.cone(500.0), -1.0) and is_equal_approx(Combat.cone(360.0), -1.0)
	var punched := []
	for width: float in [60.0, 170.0]:
		lab.set_value("Melee", "punch_width", width)
		punched.append(await _punch_lands_beside(p, 45.0))
	lab.set_value("Melee", "punch_width", null)
	_check("widths: more is wider, for a slash, the guard and a punch; more than all round stays all round", reached == [[false, false], [true, true]] and punched == [false, true] and over, [reached, punched, over])
	var swing: Array[String] = []
	var group := ""
	for info: Dictionary in lab.find_section("Sword").props:
		if LabSection.is_heading(info):
			group = info["name"]
		elif group == "Swing":
			swing.append(String(info["name"]))
	_check("lab: the sword's Swing begins with Slash Damage and keeps its script's order, what was put with it comes last",
		swing.slice(0, 4) == ["damage", "still_mult", "combo_hits", "swing_time"] and swing.slice(-3) == ["steer_cuts", "steer_flick", "quick_cut"], swing)


# Counts the punches that land on it.
class PunchMe extends Node3D:
	var hits := 0
	func get_hit_capsule() -> Array:
		return [global_position, global_position + Vector3.UP * 0.1, 0.1]
	func take_hit(amount: float, _at: Vector3) -> HitResult:
		hits += 1
		var out := HitResult.new()
		out.damage = amount
		return out


# A punch at something this many degrees beside the middle of your view.
func _punch_lands_beside(p: Node, degrees: float) -> bool:
	var eye: Vector3 = p.camera.global_position
	var level := Vector3(-p.camera.global_basis.z.x, 0.0, -p.camera.global_basis.z.z).normalized()
	var target := PunchMe.new()
	target.add_to_group("hittable")
	root.add_child(target)
	target.global_position = eye + level.rotated(Vector3.UP, deg_to_rad(degrees)) * 1.6
	await _frames(2)
	p.fist._hit_this_punch.clear()
	p.fist._sweep()
	var hit: bool = target.hits > 0
	target.free()
	return hit


## The mouse wheel over a slider scrolls and changes nothing; Undo takes back a change, a reset, a preset loaded or saved over; before
## anything that changes a lot at once a copy is kept, and that can be loaded.
func _lab_undo_checks() -> void:
	var lab = root.get_node("Lab")
	var saved: Dictionary = lab._overrides.duplicate(true)
	var presets: String = lab.preset_folder
	var backups: String = lab.backup_folder
	lab.preset_folder = "user://_test_undo/presets"
	lab.backup_folder = "user://_test_undo/backups"
	for folder: String in [lab.preset_folder, lab.backup_folder]:
		for f in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
			DirAccess.remove_absolute(folder + "/" + f)
	lab._overrides = {}
	lab._undos = {"": LabUndo.new()}
	lab._apply_all()
	lab.panel.show_undo()
	var p = get_first_node_in_group("player")
	var own: float = p.run_speed
	var button: Button = lab.panel.get_node("%Undo")
	await _lab_wheel_checks(lab)
	# One change, and a drag of a slider (many numbers in a moment): each is one step.
	var off_first: bool = button.disabled and lab.undo() == ""
	lab.set_value("Slam", "slam_damage", 21.0)
	for v: float in [11.0, 12.0, 13.0]:
		lab.set_value("Player", "run_speed", v)
	var on: bool = not button.disabled and button.text.contains("Run Speed")
	button.pressed.emit()
	var dragged_back: bool = p.run_speed == own and lab._overrides == {"Slam": {"slam_damage": 21.0}}
	lab.undo()
	_check("lab undo: a setting goes back to what it was, a whole drag at once, one step after the other; with nothing left the button is off",
		off_first and on and dragged_back and lab._overrides.is_empty() and button.disabled, [off_first, on, button.text, dragged_back, lab._overrides])
	# A reset right after a drag is a step of its own.
	lab.set_value("Player", "run_speed", 15.0)
	lab.set_value("Player", "run_speed", null)
	lab.undo()
	var before_reset: bool = p.run_speed == 15.0
	lab.undo()
	_check("lab undo: a row's R right after a drag: the first Undo gives back what you had just set, the next what was before", before_reset and p.run_speed == own and lab._overrides.is_empty(), [before_reset, p.run_speed])
	# Reset ALL: everything back at once, also what isn't in this scene; a copy was kept.
	lab.set_value("Player", "run_speed", 13.0)
	lab.set_value("Slam", "slam_damage", 21.0)
	lab.set_value("Player", "run_speed", 14.0)
	lab._overrides["Not here: stats"] = {"health": 7.0}
	var mine: Dictionary = lab._overrides.duplicate(true)
	(lab.panel.get_node("%ResetAll") as Button).pressed.emit()
	var gone: bool = lab._overrides.is_empty() and p.run_speed == own
	var kept: PackedStringArray = lab.backup_names()
	var in_it: Dictionary = TuningFiles.read("%s/%s.json" % [lab.backup_folder, kept[0]]) if kept.size() == 1 else {}
	lab.undo()
	_check("lab undo: Reset ALL is one step, all of it comes back (also what isn't in this scene), and a copy was kept before it",
		gone and lab._overrides == mine and p.run_speed == 14.0 and in_it == mine and kept[0].contains("before Reset ALL"), [gone, lab._overrides, p.run_speed, kept, in_it])
	# A preset: saved over (the old one comes back), loaded (your tuning comes back).
	lab.save_preset("one")
	lab.set_value("Player", "run_speed", 16.0)
	lab.save_preset("one")
	var over: float = TuningFiles.read(lab.preset_folder + "/one.json")["Player"]["run_speed"]
	lab.undo()
	var old_one: float = TuningFiles.read(lab.preset_folder + "/one.json")["Player"]["run_speed"]
	lab.set_value("Player", "run_speed", 17.0)
	lab.set_value("Slide", "slide_boost", 9.0)
	mine = lab._overrides.duplicate(true)
	lab.load_preset("one")
	var loaded: bool = p.run_speed == 14.0 and not lab.is_changed("Slide", "slide_boost")
	lab.undo()
	_check("lab undo: a preset you saved over has its old numbers again, and one you loaded gives you back your own",
		over == 16.0 and old_one == 14.0 and loaded and lab._overrides == mine and p.run_speed == 17.0, [over, old_one, loaded, lab._overrides])
	# The copies are in the list under your presets, and one loads.
	var list: OptionButton = lab.panel.get_node("%Presets")
	kept = lab.backup_names()
	var names := range(list.item_count).map(func(i: int) -> String: return list.get_item_text(i))
	var first_kept: int = names.find(kept[-1])
	list.select(first_kept)
	(lab.panel.get_node("%LoadPreset") as Button).pressed.emit()
	_check("lab backups: they're in the list after your presets, the newest first, and one loads like a preset",
		names[0] == "one" and first_kept == names.size() - 1 and names[2] == kept[0] and kept.size() >= 2 and p.run_speed == 14.0 and lab._overrides.has("Not here: stats"), [names, kept, p.run_speed])
	# Undoing a save keeps what the preset held; the same loaded again changes nothing and is no step; names don't grow.
	lab.set_value("Player", "run_speed", 13.5)
	lab.save_preset("one")
	lab.undo()
	var newest: Dictionary = TuningFiles.read("%s/%s.json" % [lab.backup_folder, lab.backup_names()[0]])
	lab.load_preset("one")
	var says: String = lab.undo_says()
	lab.load_preset("one")
	var no_step: bool = lab.undo_says() == says and lab.panel._status.text.contains("it's what you have")
	for i in 8:
		lab.set_value("Player", "run_speed", 20.0 + i)
		lab.load_backup(lab.backup_names()[0])
	var longest: int = Array(lab.backup_names()).map(func(n: String) -> int: return n.length()).max()
	_check("lab undo: taking back a save over a preset keeps a copy of what it held; loading what you have is no step; a backup of a backup has no longer name",
		newest["Player"]["run_speed"] == 13.5 and no_step and longest < 90, [newest, no_step, lab.panel._status.text, longest])
	# Only the newest stay, and the same numbers twice are kept once.
	for i in 45:
		TuningFiles.back_up(lab.backup_folder, {"Player": {"run_speed": float(i)}}, "n")
	TuningFiles.back_up(lab.backup_folder, {"Player": {"run_speed": 44.0}}, "n")
	kept = lab.backup_names()
	_check("lab backups: the newest 40 stay, the same twice is kept once", kept.size() == TuningFiles.BACKUPS_KEPT
		and TuningFiles.read("%s/%s.json" % [lab.backup_folder, kept[0]]) == {"Player": {"run_speed": 44.0}}
		and TuningFiles.read("%s/%s.json" % [lab.backup_folder, kept[1]]) == {"Player": {"run_speed": 43.0}}, [kept.size(), kept.slice(0, 2)])
	# A/B: each side takes back its own; stopping keeps a copy of the side you leave.
	lab.set_value("Lab", "show_stats", not lab.show_stats)   # (the Lab's own: not compared, and in both copies)
	lab.new_step()
	lab.set_value("Player", "run_speed", 12.0)
	lab.ab_swap()
	lab.set_value("Player", "run_speed", 18.0)
	lab.ab_swap()
	var a_says: String = lab.undo_says()
	lab.set_value("Slam", "slam_damage", 5.0)
	lab.ab_swap()
	lab.undo()
	var b_back: bool = p.run_speed == 12.0 and lab._overrides["Slam"]["slam_damage"] == 21.0
	lab.ab_stop()
	kept = lab.backup_names()
	var side_a: Dictionary = TuningFiles.read("%s/%s.json" % [lab.backup_folder, kept[0]])
	_check("lab undo: while comparing, each side takes back only its own; stopping keeps a copy of the side you leave",
		a_says.contains("Run Speed") and b_back and side_a["Slam"]["slam_damage"] == 5.0 and side_a["Lab"].has("show_stats") and kept[0].contains("side A"), [a_says, b_back, kept[0], side_a])
	# While you search the tabs are hidden: Reset tab would reset one you don't see.
	lab.panel.search_for("slam")
	var locked: bool = (lab.panel.get_node("%ResetTab") as Button).disabled
	lab.panel.search_for("")
	_check("lab: Reset tab is off while you search (you don't see that tab), and on again after", locked and not (lab.panel.get_node("%ResetTab") as Button).disabled, [locked])
	for folder: String in [lab.preset_folder, lab.backup_folder]:
		for f in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder + "/" + f)
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute("user://_test_undo")
	lab.preset_folder = presets
	lab.backup_folder = backups
	lab._undos = {"": LabUndo.new()}
	lab._overrides = saved
	lab._apply_all()
	lab.panel.list_presets()
	lab.panel.show_undo()


# The wheel over a slider, and over a number box you're typing in: the list scrolls, the number stays. The same on the settings page.
func _lab_wheel_checks(lab: Node) -> void:
	lab.open()
	lab.panel.search_for("slam")
	await _frames(4)
	var list: ScrollContainer = lab.panel.search
	var row: LabRow = lab.panel.search.rows["Slam/slam_damage"]
	var slider: HSlider = row.find_children("*", "HSlider", true, false)[0]
	var number: SpinBox = row.find_children("*", "SpinBox", true, false)[0]
	var moved := []
	for over: Control in [slider, number, number.get_line_edit()]:
		list.scroll_vertical = 0
		await _frames(2)
		var before: float = number.value
		var at: Vector2 = over.get_global_rect().get_center()
		if over is LineEdit:   # (typing in it...)
			(over as LineEdit).grab_focus()
			(over as LineEdit).edit()
		elif over == number:   # (...or its arrows just clicked, the mouse still on them)
			number.get_line_edit().grab_focus()
			at = Vector2(number.get_global_rect().end.x - 4.0, at.y)
		var typing: bool = over == slider or number.get_line_edit().is_editing()
		for i in 3:
			var tick := InputEventMouseButton.new()
			tick.button_index = MOUSE_BUTTON_WHEEL_DOWN
			tick.pressed = true
			tick.factor = 1.0
			tick.position = at
			tick.global_position = tick.position
			root.push_input(tick, true)
		await _frames(2)
		moved.append([list.scroll_vertical > 0 and typing, number.value == before])
	# What you had typed counts, as when you click somewhere else.
	list.scroll_vertical = 0
	await _frames(2)
	var typed: LineEdit = number.get_line_edit()
	typed.grab_focus()
	typed.edit()
	typed.text = "31"
	var away := InputEventMouseButton.new()
	away.button_index = MOUSE_BUTTON_WHEEL_DOWN
	away.pressed = true
	away.factor = 1.0
	away.position = typed.get_global_rect().get_center()
	away.global_position = away.position
	root.push_input(away, true)
	await _frames(2)
	var typed_in := [lab.tuning(), list.scroll_vertical, number.value]
	var kept: bool = lab.tuning() == {"Slam": {"slam_damage": 31.0}} and list.scroll_vertical > 0
	lab.undo()
	lab.panel.search_for("")
	lab.close()
	var d := SettingDef.new()
	d.kind = SettingDef.Kind.SLIDER
	var page_row := SettingRow.of(d)
	var page_slider: bool = page_row.control is HSlider and not (page_row.control as HSlider).scrollable
	page_row.free()
	_check("lab: the mouse wheel over a slider, a number box's arrows, or one you're typing in scrolls the list and changes nothing (what you typed counts); the settings page too",
		kept and moved == [[true, true], [true, true], [true, true]] and lab._overrides.is_empty() and page_slider, [moved, kept, typed_in, lab._overrides, page_slider])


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
