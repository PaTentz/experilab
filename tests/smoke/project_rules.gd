extends "res://tests/helpers/suite.gd"
## What must be true of the project's files, whoever adds one: every script compiles, no function is dead, every name and path leads somewhere.


func sections() -> Array:
	return [
		section("names", "Every look-up by name in the scripts names something that exists", func() -> void: _name_lookup_checks()),
		section("paths", "Every file and every group the project names exists", func() -> void:
			_path_checks()
			_group_name_checks()),
		section("compile", "Every script compiles; no dead functions; the project's tidiness rules", func() -> void: _compile_checks()),
	]


# Lookups by name (player.get("x"), gun.call("y"), has_method("z")) fail silently when x moves
# or is renamed: get() just returns null. Every such lookup on a receiver we know the type of
# must name something that script (or its engine class) really has. Grow TYPED_RECEIVERS when
# a new kind of thing is looked up by name.
const TYPED_RECEIVERS := {
	"player": "res://scripts/player/player.gd", "_player": "res://scripts/player/player.gd",
	"gun": "res://scripts/weapons/gun/gun.gd",
}


## Scans every script (not addons) for name lookups on TYPED_RECEIVERS that name nothing real.
func _bad_name_lookups(files: Array, texts: Dictionary) -> Array:
	var mem := {}
	for r in TYPED_RECEIVERS:
		mem[r] = _script_members(TYPED_RECEIVERS[r])
	var use := RegEx.create_from_string(r'(?<![\w.])(\w+)\.(get|set|call|call_deferred|has_method)\("(\w+)"')
	var bad: Array = []
	for f in files:
		var lines: PackedStringArray = texts[f].split("\n")
		for i in lines.size():
			if lines[i].strip_edges().begins_with("#"):
				continue
			for m in use.search_all(lines[i]):
				var r := m.get_string(1)
				if mem.has(r) and not mem[r].has(m.get_string(3)):
					bad.append("%s:%d %s.%s(\"%s\")" % [f.get_file(), i + 1, r, m.get_string(2), m.get_string(3)])
	return bad


func _name_lookup_checks() -> void:
	var files := Array(_files_in("res://scripts", ".gd", 300)) + Array(_files_in("res://tests", ".gd", 30))
	var texts := {}
	var looked := 0
	for f in files:
		texts[f] = FileAccess.get_file_as_string(f)
		for r in TYPED_RECEIVERS:
			looked += texts[f].count(r + ".get(\"") + texts[f].count(r + ".call(\"") + texts[f].count(r + ".has_method(\"")
	var bad := _bad_name_lookups(files, texts)
	# The checker itself: today's real bug (the slam field moved off the player) is caught.
	var planted := {"res://planted.gd": "\tvar s := player.get(\"last_slam_frame\")\n\tgun.call(\"view\")\n"}
	var caught := _bad_name_lookups(["res://planted.gd"], planted)
	_check("names: every by-name lookup on the player/gun names something real (checker catches a moved field)",
		bad.is_empty() and caught.size() == 1 and looked > 3, [bad, caught, looked])   # (few are left, and there should be few)
	# Everything else in the game code: lookups on things of many kinds (a hit handed to
	# whatever got hit, "interact", the online hooks) must still name something that some
	# script or the engine really has, so a rename on one side can't go quiet (the arcade's games included:
	# a machine reaching into THREE LEMONS must name what its code really has).
	var game: Array = files.filter(func(f: String) -> bool: return f.begins_with("res://scripts/"))
	var hosted := Array(_files_in("res://prototypes", ".gd", 1))   # (games our arcade machines run, with their own code: what they have counts too)
	for f in hosted:
		texts[f] = FileAccess.get_file_as_string(f)
	var known := _known_names(game + hosted, texts)
	var loose := _unknown_lookups(game, texts, known)
	var planted2 := {"res://planted.gd": "\tt.call(\"take_hitt\", 5.0)\n\tif n.has_method(\"net_spawnn\"):\n\tvar k = d.get(\"nothing_like_it\", 0)\n\tadd.call(\"brute\")\n\tt.call(\"take_hit\", 5.0)\n"}
	var caught2 := _unknown_lookups(["res://planted.gd"], planted2, known)
	_check("names: every other by-name lookup in the game names something real (checker catches a renamed hit/hook)",
		loose.is_empty() and caught2.size() == 2, [loose, caught2])
	# Two threads reading scripts that need each other can lock Godot up for good (a start in 200 did): one door for it.
	var reads := RegEx.create_from_string(r'(?m)^[^#\n]*(?:load_threaded_|(?<![\w.])load\(|ResourceLoader\.load\()')
	var alone := game.filter(func(f: String) -> bool: return reads.search(texts[f]) != null)
	_check("names: only BackgroundReader reads files, load() too: here() or ask() (two threads at once can freeze the game)",
		alone == ["res://scripts/game/background_reader.gd"] and reads.search("\tvar x := load(path)") != null and reads.search("\t# load(this)\n\tcfg.load(path)") == null, alone)
	# A button asked for by a name that isn't in the Input Map (Project Settings, or a pad's own from Pad) does nothing, without an error.
	var asked := RegEx.create_from_string(r'\.(?:is_action\w*|action_press|action_release|get_action_strength)\("(\w+)"')
	var asks := 0
	var no_button: Array = []
	for f: String in game:
		for m in asked.search_all(texts[f]):
			asks += 1
			if not InputMap.has_action(m.get_string(1)):
				no_button.append("%s: %s" % [f.get_file(), m.get_string(1)])
	_check("names: every button the scripts ask for is in the Input Map (%d times)" % asks, no_button.is_empty() and asks > 60, no_button)


## Receivers that aren't objects: lambdas (x.call("arg") passes "arg") and Dictionaries read
## without a default (d.get("key")). A new one of those goes here.
const NOT_LOOKUPS := ["add", "both", "bf", "spec", "data", "target", "info", "l", "f", "m", "e2", "Engine"]


## Every name the game's scripts declare (func, var, signal, const, enum values aside) plus
## every engine class member.
func _known_names(files: Array, texts: Dictionary) -> Dictionary:
	var out := {}
	var decl := RegEx.create_from_string(r'\b(?:func|var|signal|const)\s+(\w+)')
	for f in files:
		for m in decl.search_all(texts[f]):
			out[m.get_string(1)] = true
	for c in ClassDB.get_class_list():
		for p in ClassDB.class_get_property_list(c, true):
			out[p.name] = true
		for mm in ClassDB.class_get_method_list(c, true):
			out[mm.name] = true
		for s in ClassDB.class_get_signal_list(c, true):
			out[s.name] = true
	return out


func _unknown_lookups(files: Array, texts: Dictionary, known: Dictionary) -> Array:
	var use := RegEx.create_from_string(r'(?<![\w.])(\w+|\))\.(get|set|call|call_deferred|has_method)\("(\w+)"\s*([,)])')
	var bad: Array = []
	for f in files:
		var lines: PackedStringArray = texts[f].split("\n")
		for i in lines.size():
			if lines[i].strip_edges().begins_with("#"):
				continue
			for m in use.search_all(lines[i]):
				var how := m.get_string(2)
				if NOT_LOOKUPS.has(m.get_string(1)) or (how == "get" and m.get_string(4) == ","):
					continue   # a lambda, or a Dictionary read with a default
				if not known.has(m.get_string(3)):
					bad.append("%s:%d %s.%s(\"%s\")" % [f.get_file(), i + 1, m.get_string(1), how, m.get_string(3)])
	return bad


# Every file and folder the project names by its path is there: in scripts, scenes, resources, shaders, tests and tools, in
# comments too. (A path that's wrong mostly fails quietly: an empty arena, an enemy without its Lab tab.)
func _path_checks() -> void:
	const MADE := ["res://build_info.json", "res://main_tuning.json", "res://lab_docs.json"]   # (made by the export: addons/build_stamp)
	const PER_PC := ["res://lab", "res://.git", "res://.godot", "res://lab/runs", "res://lab/startup"]
	const NOT_REAL := ["res://x.tscn", "res://scripts/x.gd", "res://planted.gd"]   # (made-up names some checks use)
	var rx := RegEx.create_from_string("res://[A-Za-z0-9_./-]*[A-Za-z0-9_](?=(.{0,3}))")
	var gone := {}
	var files := 0
	var named := 0
	var todo := ["res://scripts", "res://scenes", "res://resources", "res://assets", "res://dialogue", "res://tests", "res://tools", "res://addons/build_stamp"]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		for d: String in DirAccess.get_directories_at(dir):
			if not d in ["_scratch", "node_modules"]:
				todo.append(dir + "/" + d)
		for f: String in DirAccess.get_files_at(dir):
			if not f.get_extension() in ["gd", "tscn", "tres", "gdshader", "gdshaderinc", "dialogue", "js", "sh", "cfg"] or f.begins_with("_probe_"):
				continue
			files += 1
			for m: RegExMatch in rx.search_all(FileAccess.get_file_as_string(dir + "/" + f)):
				var path := m.get_string()
				var next := m.get_string(1)
				if next.left(1) in ["%", "*", "<", "$"] or next in ['" +', '"+ '] or next.left(2) == '"\\' or path.ends_with("_") or path in MADE or path in NOT_REAL or PER_PC.any(func(p: String) -> bool: return path == p or path.begins_with(p + "/")):
					continue   # (put together from parts, made elsewhere, or not on every PC)
				named += 1
				if not (FileAccess.file_exists(path) or ResourceLoader.exists(path) or DirAccess.dir_exists_absolute(path)):
					gone[path] = dir.trim_prefix("res://") + "/" + f
	_check("paths: every file the project names by its path is there (%d names in %d files)" % [named, files], gone.is_empty() and files > 900 and named > 3000, gone)
	_export_leaves_out_checks()


# An exported game has everything it asks for: nothing in it names a file (or a class made in one) that export_presets.cfg leaves
# out. The project itself runs without a word then: only the build is broken.
func _export_leaves_out_checks() -> void:
	const NOT_MISSED := ["res://tests/net/net_bots.gd", "res://tests/net/waves_bots.gd", "res://tools/comic/writer/writer.gd"]   # (LaunchOptions and ComicWorld ask first whether they're there)
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	var filters := []
	for f: String in String(presets.get_value("preset.0", "exclude_filter", "")).split(",", false):
		filters.append("res://" + f.strip_edges())
	var left_out := func(path: String) -> bool: return filters.any(func(f: String) -> bool: return path.match(f))
	var class_line := RegEx.create_from_string("(?m)^class_name +(\\w+)")
	var made := {}   # class -> the file left out that makes it
	var going := {}   # path -> its text, less the comments
	var todo := ["res://scripts", "res://scenes", "res://resources", "res://assets", "res://dialogue", "res://prototypes", "res://tests", "res://tools", "res://addons/dialogue_manager", "res://addons/limbo_console"]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		for d: String in DirAccess.get_directories_at(dir):
			todo.append(dir + "/" + d)
		for f: String in DirAccess.get_files_at(dir):
			var path := dir + "/" + f
			if not f.get_extension() in ["gd", "tscn", "tres", "gdshader", "dialogue"]:
				continue
			var text := FileAccess.get_file_as_string(path)
			if left_out.call(path):
				for m: RegExMatch in class_line.search_all(text):
					made[m.get_string(1)] = path
			else:
				going[path] = "\n".join(Array(text.split("\n")).map(func(l: String) -> String: return l.get_slice("#", 0) if f.ends_with(".gd") else l))
	var missing := {}
	var names := RegEx.create_from_string("res://[A-Za-z0-9_./-]*[A-Za-z0-9_]")
	var of_class := RegEx.create_from_string("\\b(%s)\\b" % "|".join(made.keys())) if not made.is_empty() else null
	for path: String in going:
		for m: RegExMatch in names.search_all(going[path]):
			var it := m.get_string()
			if left_out.call(it) and not NOT_MISSED.any(func(known: String) -> bool: return it.begins_with(known)) and FileAccess.file_exists(it):
				missing[it] = path
		if path.ends_with(".gd") and of_class != null:
			for m: RegExMatch in of_class.search_all(going[path]):
				missing[made[m.get_string(1)]] = path
	_check("paths: an exported game has every file its own files ask for (%d go in, %d patterns stay out)" % [going.size(), filters.size()],
		missing.is_empty() and going.size() > 1500 and filters.size() > 8, missing)


## Every group a script or a scene of the game uses is registered in the project (Project Settings > Globals > Groups,
## with a line that says what it holds): a misspelt name finds nobody and says nothing.
func _group_name_checks() -> void:
	const MADE_AS_IT_RUNS := ["group", "g"]   # (a name put together by the code: nav_src_<id>; a list of names just above)
	var known := {}
	var no_words := []
	for p: Dictionary in ProjectSettings.get_property_list():
		var key: String = p["name"]
		if key.begins_with("global_group/"):
			known[key.trim_prefix("global_group/")] = true
			if String(ProjectSettings.get_setting(key)).length() < 8:
				no_words.append(key)
	var call := RegEx.create_from_string("(?:add_to|is_in|nodes_in|node_in|remove_from|count_in|call)_group\\(\\s*(&?\"([^\"]+)\"|[A-Za-z_.]+)")
	var named := RegEx.create_from_string("const (?:GROUP|IN_FRONT|IN_HANDS|WATCHERS|FROM_BEHIND|UP_CLOSE|LEFTOVERS) *:?= *&?\"([^\"]+)\"")
	var placed := RegEx.create_from_string("groups=\\[([^\\]]*)\\]")
	var strangers := {}
	var uses := 0
	var todo := ["res://scripts", "res://scenes"]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		for d: String in DirAccess.get_directories_at(dir):
			todo.append(dir + "/" + d)
		for f: String in DirAccess.get_files_at(dir):
			var names := []
			if f.ends_with(".gd"):
				var code := FileAccess.get_file_as_string(dir + "/" + f)
				for m: RegExMatch in call.search_all(code):
					if m.get_string(2) != "":
						names.append(m.get_string(2))
					elif not (m.get_string(1).get_slice(".", m.get_string(1).get_slice_count(".") - 1) in ["GROUP", "IN_FRONT", "IN_HANDS", "WATCHERS", "FROM_BEHIND", "UP_CLOSE", "LEFTOVERS"] or m.get_string(1) in MADE_AS_IT_RUNS):
						names.append(m.get_string(1) + " (a const this check doesn't know)")
				for m: RegExMatch in named.search_all(code):
					names.append(m.get_string(1))
			elif f.ends_with(".tscn"):
				for m: RegExMatch in placed.search_all(FileAccess.get_file_as_string(dir + "/" + f)):
					for g: String in m.get_string(1).split(",", false):
						names.append(g.strip_edges().trim_prefix("\"").trim_suffix("\""))
			for g: String in names:
				uses += 1
				if not known.has(g):
					strangers[g] = f
	_check("groups: every group a script or a scene uses is in the project's list, with a line about it (%d uses, %d groups)" % [uses, known.size()],
		strangers.is_empty() and no_words.is_empty() and uses > 150 and known.size() > 40, [strangers, no_words])


func _compile_checks() -> void:
	var scripts := _files_in("res://scripts", ".gd", 300)
	var bad := Array(scripts).filter(func(path: String) -> bool:
		var s: Script = load(path)
		return s == null or not s.can_instantiate())
	_check("compile: every game script compiles (%d), even ones no test loads" % scripts.size(), bad.is_empty(), bad)
	# An exe doesn't know a bare free(), and a script with one doesn't load there at all: Big Mouth and Potluck wouldn't have worked in it (2026-12-25).
	# (What else an exe doesn't know: it reads all its scripts as it is made, tools/export_game.sh.)
	var bare := RegEx.create_from_string(r'(?m)^[^#"\n]*(?<![\w.])(?:self\.)?free\(\)')
	var breaks := []
	for path in scripts:
		for m: RegExMatch in bare.search_all(FileAccess.get_file_as_string(path)):
			breaks.append(path.get_file() + ": " + m.get_string().strip_edges())
	_check("compile: no bare free(), an exe can't read it: queue_free() (checker catches one, and no something.free())", breaks.is_empty()
		and bare.search("\tvar a := 1\n\tfree()\n") != null and bare.search("\tnode.free()\n\t# free()\n\tqueue_free()\n") == null, breaks)
	_dead_code_checks(scripts)
	# Every material file lives under assets/materials/ (world ones at its top, the rest in folders).
	var mats: Array = (Array(_files_in("res://scenes", ".tres", 0)) + Array(_files_in("res://resources", ".tres", 200)) + Array(_files_in("res://assets", ".tres", 50))).filter(
		func(path: String) -> bool: return FileAccess.get_file_as_string(path).get_slice("\n", 0).contains("Material"))
	var strays := mats.filter(func(path: String) -> bool: return not path.begins_with("res://assets/materials/"))
	_check("tidy: every material file (%d) is under assets/materials/" % mats.size(), strays.is_empty() and mats.size() > 50, strays)
	# Godot 4.8: an exported "x: PackedStringArray = []" loads empty in the editor, and saving the
	# file then deletes its values (it wiped the skies' events, 2026-12-15). Write ":= PackedStringArray()".
	var wiped := []
	var wipe_rx := RegEx.create_from_string("(?m)^@export.*: *Packed\\w+ *= *\\[.*$")
	for path in scripts:
		for m: RegExMatch in wipe_rx.search_all(FileAccess.get_file_as_string(path)):
			wiped.append(path.get_file() + ": " + m.get_string().left(60))
	_check("tidy: no exported packed array starts as [] (the editor would wipe its saved values)", wiped.is_empty(), wiped)
	# Every sky's rare events are real ones (a wrong name would only show minutes into a visit), and the editor offers just those.
	var known: Dictionary = root.get_node("Skies").EVENTS
	var skies_with := {}
	var offered: Array = []
	for file: String in ResourceLoader.list_directory("res://resources/skies"):
		var sky: Resource = load("res://resources/skies/" + file)
		if not sky.events.is_empty():
			skies_with[file.get_basename()] = Array(sky.events)
		offered = sky.get_property_list().filter(func(p: Dictionary) -> bool: return p["name"] == "events").map(func(p: Dictionary) -> String: return p["hint_string"])
	_check("skies: the worlds with rare sky events still have them, every name a real one, all of them on offer in the editor",
		skies_with.has_all(["drift", "furnace", "hollow_city", "wrong_place"]) and skies_with.values().all(func(e: Array) -> bool: return known.has_all(e))
		and offered.size() == 1 and offered[0].ends_with(":" + ",".join(known.keys())), [skies_with, offered])


## What only the tests ask (is it so? how many?) or need to start and stop something themselves. Anything else that only the
## tests call is left over: it goes.
const FOR_TESTS := ["row_count", "since_on", "since_off", "shown_key", "search_for", "lit_open", "tickets_taken", "start_now", "has_id", "disarm",
	"unknown_hit", "unknown_weapon", "entry_titles", "current_text", "tab_of", "outline_active", "toon_count", "default_of", "can_afford", "get_ability",
	"is_ready", "_view_visible", "_muffled", "sweet_spot", "grows_at", "seen_at", "heard_at"]


# Every function and const in scripts/ is named somewhere besides its own line: in a script, a scene, a resource or a dialogue.
# What a comment says about it doesn't count. What Godot calls by itself is skipped.
func _dead_code_checks(scripts: PackedStringArray) -> void:
	var in_game := {}    # word -> how often
	var in_tests := {}
	var word_rx := RegEx.create_from_string("[A-Za-z_][A-Za-z0-9_]*")
	for dir: String in ["res://scripts", "res://scenes", "res://resources", "res://dialogue", "res://prototypes", "res://tests"]:   # (prototypes/: the games in the arcade use our wallet)
		var words := in_tests if dir == "res://tests" else in_game
		for ending: String in [".gd", ".tscn", ".tres", ".dialogue"]:
			for path in _files_in(dir, ending, 0):
				var text := FileAccess.get_file_as_string(path)
				for m: RegExMatch in word_rx.search_all(_without_comments(text) if ending == ".gd" else text):
					words[m.get_string()] = words.get(m.get_string(), 0) + 1
	for named: String in FOR_TESTS:   # (standing in that list isn't being used by a test)
		in_tests[named] -= 1
		if in_tests[named] == 0:
			in_tests.erase(named)
	var defs := []   # [file, name]
	var defined := {}
	var def_rx := RegEx.create_from_string("(?m)^(?:static )?(?:func|const) ([A-Za-z_][A-Za-z0-9_]*)\\b")
	for path in scripts:
		for m: RegExMatch in def_rx.search_all(FileAccess.get_file_as_string(path)):
			defs.append([path.get_file(), m.get_string(1)])
			defined[m.get_string(1)] = defined.get(m.get_string(1), 0) + 1
	var callbacks := ["_ready", "_process", "_physics_process", "_input", "_unhandled_input", "_init", "_enter_tree", "_exit_tree",
		"_notification", "_draw", "_gui_input", "_get_property_list", "_get", "_set", "_to_string", "_validate_property",
		"_get_configuration_warnings", "_create_mesh_array", "_log_message", "_log_error", "_run", "_initialize", "_finalize", "_shortcut_input", "_unhandled_key_input"]
	var unused := defs.filter(func(d: Array) -> bool: return not callbacks.has(d[1]) and in_game.get(d[1], 0) <= defined[d[1]])
	var dead := unused.filter(func(d: Array) -> bool: return not in_tests.has(d[1])).map(func(d: Array) -> String: return "%s: %s" % d)
	var tests_only := unused.filter(func(d: Array) -> bool: return in_tests.has(d[1]) and not FOR_TESTS.has(d[1])).map(func(d: Array) -> String: return "%s: %s" % d)
	_check("tidy: no dead functions or consts (every one of %d in scripts/ is used somewhere)" % defs.size(), dead.is_empty() and defs.size() > 1000, dead)
	_check("tidy: nothing in scripts/ is there only for the tests, but for what FOR_TESTS names", tests_only.is_empty() and FOR_TESTS.all(func(n: String) -> bool: return defined.has(n)), tests_only)
