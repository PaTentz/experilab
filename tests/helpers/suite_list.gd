extends RefCounted
## Every suite in tests/smoke/ and its sections. A new file there is found by itself.
## A file with a mistake in it (it doesn't compile) loses only its own sections: their names are read from its text, so the
## runner can fail each of them by name.

const FOLDER := "res://tests/smoke/"
const TIMES := "res://tests/section_times.txt"
const NEW_ONE := 5.0   ## seconds a section counts for that isn't in TIMES yet

var sections := {}   ## name -> Section, in the order they run
var broken := {}     ## name of a section that can't run -> why
var file_of := {}    ## name -> its suite's file
var mistakes: PackedStringArray = []   ## what is wrong with the suites themselves

var _seconds := {}   # name -> how long it takes, from TIMES


## `runner`: what the suites run in. `errors`: hears what is wrong with a file that doesn't load.
func _init(runner: SceneTree, errors: Object, folder := FOLDER) -> void:
	_read_times()
	var found := {}
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			_add_suite(folder + file, runner, errors, found)
	var names := found.keys()
	var order := _seconds.keys()
	for name: String in order:
		if not found.has(name):
			mistakes.append("%s has a section \"%s\", and no suite does" % [TIMES, name])
	names.sort_custom(func(a: String, b: String) -> bool: return _place(order, a) < _place(order, b))
	for name: String in names:
		sections[name] = found[name]


# A section that isn't in the times yet runs after the others.
func _place(order: Array, name: String) -> Array:
	return [order.find(name) if order.has(name) else order.size(), name]


func _add_suite(path: String, runner: SceneTree, errors: Object, found: Dictionary) -> void:
	errors.take()
	var script := load(path) as GDScript
	var rows: Variant = null
	if script != null and script.can_instantiate():
		rows = script.new(runner).sections()
	var wrong: PackedStringArray = errors.take()
	var names := _names_in(path)
	if rows is Array and wrong.is_empty():
		var named := PackedStringArray((rows as Array).map(func(s: Object) -> String: return s.name))
		if named != names:   # (the text and the list must agree, or a broken file couldn't name what it lost)
			mistakes.append("%s: its sections() must have one row a line, each beginning with section(\"name\"" % path)
		names = named
	if names.is_empty():
		mistakes.append("%s has no sections: a suite lists its own in sections()" % path)
	for i in names.size():
		if file_of.has(names[i]):
			mistakes.append("there are two sections called \"%s\": in %s and in %s" % [names[i], file_of[names[i]], path])
			continue
		file_of[names[i]] = path
		if rows is Array and wrong.is_empty():
			found[names[i]] = rows[i]
		else:
			found[names[i]] = null
			broken[names[i]] = "%s can't be loaded: %s" % [path, " / ".join(wrong)]


# The names in a suite's text.
func _names_in(path: String) -> PackedStringArray:
	var names := PackedStringArray()
	for row in RegEx.create_from_string("(?m)^\\t\\tsection\\(\"(\\w+)\"").search_all(FileAccess.get_file_as_string(path)):
		names.append(row.get_string(1))
	return names


func _read_times() -> void:
	for line in FileAccess.get_file_as_string(TIMES).split("\n"):
		var words := line.split(" ", false)
		if words.size() == 2 and not line.begins_with("#"):
			_seconds[words[0]] = words[1].to_float()


func seconds(name: String) -> float:
	return _seconds.get(name, NEW_ONE)


func is_alone(name: String) -> bool:
	return sections[name] != null and sections[name].is_alone


## The sections closest to a name that isn't one.
func like(name: String) -> PackedStringArray:
	var names := sections.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return a.similarity(name) > b.similarity(name))
	return PackedStringArray(names.slice(0, 3))


## What part `which` (from 1) of `parts` runs: the longest section goes first, each to the part with the least to do so far.
## The same file of times gives the same parts, so what fails in one can be run again. Those that measure time are left out.
func part(which: int, parts: int) -> PackedStringArray:
	var load_of := []   # seconds in each part
	load_of.resize(parts)
	load_of.fill(0.0)
	var part_of := {}
	var by_length := sections.keys().filter(func(name: String) -> bool: return not is_alone(name))
	by_length.sort_custom(func(a: String, b: String) -> bool: return [-_with_followers(a), a] < [-_with_followers(b), b])
	for name: String in by_length:
		if _leader(name) != name:
			continue
		var least: int = load_of.find(load_of.min())
		load_of[least] += _with_followers(name)
		part_of[name] = least + 1
	return PackedStringArray(by_length.filter(func(name: String) -> bool: return part_of[_leader(name)] == which))


# The section it has to run after, or itself.
func _leader(name: String) -> String:
	return sections[name].goes_after if sections[name] != null and sections[name].goes_after != "" else name


func _with_followers(name: String) -> float:
	var all := 0.0
	for other: String in sections:
		if _leader(other) == name:
			all += seconds(other)
	return all
