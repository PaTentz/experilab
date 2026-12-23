@tool
class_name LabDocs
## What each setting does, in the words written beside it: the "##" comment on its @export line, or on the lines right above it.
## The Lab shows them (Lab.knob_doc). An exported game carries no script text, so the export writes them all into a table and puts
## that in the pack (addons/build_stamp); there they are read from it.

const BAKED := "res://lab_docs.json"   ## {script: {setting: what it does}}, in an exported game only

static var _by_script := {}   # script -> {setting: what it does}, read once
static var _setting: RegEx
static var _groups := {}   # setting -> the @export groups it's under, in every script read so far that makes one called that
static var _read_all := false   # that's all of them


## What this setting of a thing with this script does ("" when nothing is written by it).
static func of(script: Script, setting: String) -> String:
	while script != null:
		var said: String = _of_script(script).get(setting, "")
		if said != "":
			return said
		script = script.get_base_script()
	return ""


## Every setting the project's scripts make and what is written by it: {script: {setting: text}}.
static func everything() -> Dictionary:
	if FileAccess.file_exists(BAKED):
		return JSON.parse_string(FileAccess.get_file_as_string(BAKED))
	var out := {}
	_read_folder("res://scripts", out)
	return out


## Some script of the project makes a setting with this name.
static func is_made(setting: String) -> bool:
	_read_groups()
	return _groups.has(setting)


## The @export groups a setting with this name is under, in any script ("" = in none). An exported game doesn't know them.
static func groups_of(setting: String) -> Array:
	_read_groups()
	return _groups.get(setting, [])


static func _read_groups() -> void:
	if not _read_all:
		_read_all = true
		for settings: Dictionary in everything().values():   # (of an exported game's table: only their names)
			for setting: String in settings:
				_groups.get_or_add(setting, [])


## The settings made in this script text, each with what is written by it.
static func settings_in(source: String) -> Dictionary:
	if _setting == null:
		_setting = RegEx.create_from_string(r"^\s*(?:@export\w*(?:\((?:[^()]|\([^()]*\))*\))?\s+)+var\s+(\w+)[^#]*(?:##\s*(.*))?$")
	var out := {}
	var above := PackedStringArray()   # the ## lines just above
	var group := ""
	var unclosed := ""   # an @export whose brackets are still open (its list goes on over more lines)
	for raw in source.split("\n"):
		var line := unclosed + " " + raw.strip_edges() if unclosed != "" else raw
		var text := line.strip_edges()
		if text.begins_with("@export") and text.count("(") > text.count(")"):
			unclosed = line
			continue
		unclosed = ""
		if text.begins_with("##"):
			above.append(text.trim_prefix("##").strip_edges())
			continue
		if text.begins_with("@export_group"):
			group = text.get_slice("\"", 1)
		var found := _setting.search(line)
		if found != null:
			var its: Array = _groups.get_or_add(found.get_string(1), [])
			if not its.has(group):
				its.append(group)
			var beside := found.get_string(2).strip_edges()
			out[found.get_string(1)] = beside if beside != "" else " ".join(above)
		if not text.begins_with("@export_group") and not text.begins_with("@export_subgroup"):
			above.clear()
	return out


static func _of_script(script: Script) -> Dictionary:
	var path := script.resource_path
	if not _by_script.has(path):
		if script.has_source_code():
			_by_script[path] = settings_in(script.source_code)
		else:
			_by_script.merge(everything())
			_by_script.get_or_add(path, {})
	return _by_script[path]


static func _read_folder(folder: String, into: Dictionary) -> void:
	for inside in DirAccess.get_directories_at(folder):
		_read_folder(folder.path_join(inside), into)
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			var made := settings_in(FileAccess.get_file_as_string(folder.path_join(file)))
			if not made.is_empty():
				into[folder.path_join(file)] = made
