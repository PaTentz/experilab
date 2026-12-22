extends "res://tests/helpers/suite.gd"
## The test runner itself: what it must never let through without a word. Its errors here are made on purpose.

const HELPERS := "res://tests/helpers/"
const SUITES_TMP := "user://test_suites/"


func sections() -> Array:
	return [
		section("runner", "The tests' own runner: hears every error, loses only a broken file's sections, shares all of them out", func() -> void:
			_error_catcher_checks()
			_broken_suite_checks()
			_share_out_checks()
			_option_checks()),
	]


func _error_catcher_checks() -> void:
	var catcher = load(HELPERS + "error_catcher.gd").new()
	var harmless: String = catcher.HARMLESS.keys()[0]
	OS.add_logger(catcher)
	_expect_errors(true)
	_stops_half_way({})
	for i in 2:
		push_error("planted")
	push_error(harmless)
	push_error(harmless + " And more")
	push_warning("planted warning")
	_expect_errors(false)
	OS.remove_logger(catcher)
	var said: PackedStringArray = catcher.take()
	_check_all("runner: it hears a script error and where it is, and every other error but the one that is known by its exact text; a warning isn't one", {
		"a script error": said.size() > 0 and said[0].begins_with("SCRIPT ERROR") and said[0].contains("runner.gd") and said[0].contains("_stops_half_way"),
		"an error said twice": said.size() > 1 and said[1].contains("planted") and said[1].ends_with("2 times"),
		"almost the known one": said.size() > 2 and said[2].contains("And more"),
		"nothing else": said.size() == 3,
		"forgotten once told": catcher.take().is_empty(),
	}, {"said": said})


func _stops_half_way(nothing: Dictionary) -> void:
	nothing["planted: not there"].call()


func _broken_suite_checks() -> void:
	DirAccess.make_dir_recursive_absolute(SUITES_TMP)
	var row := "\t\tsection(\"%s\", \"\", func() -> void: pass),\n"
	var text := "extends \"res://tests/helpers/suite.gd\"\nfunc sections() -> Array:\n\treturn [\n%s\t]\n%s"
	FileAccess.open(SUITES_TMP + "good.gd", FileAccess.WRITE).store_string(text % [row % "good_one", ""])
	FileAccess.open(SUITES_TMP + "broken.gd", FileAccess.WRITE).store_string(text % [row % "lost_one" + row % "lost_two", "func oops(:\n"])
	var catcher = load(HELPERS + "error_catcher.gd").new()
	OS.add_logger(catcher)
	_expect_errors(true)
	var suites = load(HELPERS + "suite_list.gd").new(tree, catcher, SUITES_TMP)
	_expect_errors(false)
	OS.remove_logger(catcher)
	for file in DirAccess.get_files_at(SUITES_TMP):
		DirAccess.remove_absolute(SUITES_TMP + file)
	DirAccess.remove_absolute(SUITES_TMP)
	_check("runner: a file that doesn't compile loses only its own sections, each by name and with the reason", suites.sections.keys().has("good_one") and suites.sections["good_one"] != null
		and suites.broken.keys() == ["lost_one", "lost_two"] and String(suites.broken["lost_two"]).contains("broken.gd:7 "), suites.broken)


func _share_out_checks() -> void:
	var suites = _runner._suites
	var runs := {}
	var lengths := []
	for which in [1, 2, 3, 4]:
		var part: PackedStringArray = suites.part(which, 4)
		var length := 0.0
		for name in part:
			runs[name] = runs.get(name, []) + [which]
			length += suites.seconds(name)
		lengths.append(snappedf(length, 0.1))
	var missing: Array = suites.sections.keys().filter(func(name: String) -> bool: return not runs.has(name) and not suites.is_alone(name))
	var twice := runs.keys().filter(func(name: String) -> bool: return runs[name].size() > 1)
	var apart := runs.keys().filter(func(name: String) -> bool: return runs.get(suites._leader(name)) != runs[name])
	_check_all("runner: the four processes of a full run have every section between them, once, those that belong together in one, and about as much to do each", {
		"none is missing": missing.is_empty() and runs.size() > 150,
		"none runs twice": twice.is_empty(),
		"together": apart.is_empty() and runs["telemetry"] == runs["run"],
		"about the same length": lengths.max() - lengths.min() < 10.0,
	}, {"seconds": lengths, "missing": missing, "twice": twice, "apart": apart})


func _option_checks() -> void:
	var Options = load(HELPERS + "options.gd")
	var good = Options.new(PackedStringArray(["--lab-defaults", "--only=jump,crawl", "--shard=2/4"]))
	var wrong := {}
	for word in ["--onyl=jump", "--only=", "--only", "--shard=5/4", "jump"]:
		wrong[word] = Options.new(PackedStringArray([word])).mistakes.size()
	_check("runner: an option it doesn't know, or one with nothing in it, is a mistake and not \"run everything\"",
		good.mistakes.is_empty() and good.only == PackedStringArray(["jump", "crawl"]) and [good.shard, good.shards] == [2, 4] and not wrong.values().has(0), wrong)
