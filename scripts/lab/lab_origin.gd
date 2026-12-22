class_name LabOrigin
## Which file a setting's number comes from: the line of the script that makes it, and the scene or .tres that sets it to
## something else. For the Lab's `where` (the console, and the mouse on a setting's name). It reads the files as text: loading a
## whole level to look one number up would freeze the game. An exported game has none of them.


## The line a script makes a setting on, counted from 1 (0: this one doesn't, or there is no text of it).
static func line_of(script_path: String, setting: String) -> int:
	if not FileAccess.file_exists(script_path):
		return 0
	var made := RegEx.create_from_string(r"^\s*(?:@export.*\s)?var\s+%s\b" % setting)
	var lines := FileAccess.get_file_as_string(script_path).split("\n")
	for i in lines.size():
		if made.search(lines[i]) != null:
			return i + 1
	return 0


## The scene or .tres that sets a setting of this thing (the one in this section of the Lab) to this value. "" = none does: code
## did.
static func file_that_sets(o: Object, section: String, setting: String, value: Variant) -> String:
	if o is Node:
		return _scene_that_sets(o, setting, value)
	if o is Resource:
		var path := _path_of(o, section)   # ("FILE", or "FILE::its id" for one kept inside another file)
		var heading := r'^\[sub_resource [^\n]*\bid="%s"' % path.get_slice("::", 1) if path.contains("::") else r"^\[resource\]"
		if _is(value, _written(path.get_slice("::", 0), heading, setting)):
			return path.get_slice("::", 0)
	return ""


# Where it was loaded from, or copied from: your weapons play with copies of their files' numbers (Arsenal, Swinger, Sword).
static func _path_of(r: Resource, section: String) -> String:
	if r.resource_path != "":
		return r.resource_path
	for d in Weapons.LIST:
		for numbers: Resource in [d.stats, d.melee, d.blade]:
			if d.lab_section == section and numbers != null and numbers.get_script() == r.get_script():
				return numbers.resource_path
	return ""


# Of all the scenes it's in, from the one it's made in outward: one that another scene is placed in may set it again, and wins.
static func _scene_that_sets(n: Node, setting: String, value: Variant) -> String:
	var file := ""
	var at := n
	while at != null:
		var scene := at.scene_file_path
		while scene != "":
			var written: Variant = _written(scene, _heading_of(at.get_path_to(n)), setting)
			if written != null:
				file = scene if _is(value, written) else ""
				break
			scene = _built_on(scene)
		at = at.get_parent()
	return file


# How a .tscn begins the lines of the node with this path from its root ("." = the root).
static func _heading_of(path: NodePath) -> String:
	if path.get_name(0) == &".":
		return r'^\[node name="(?:[^"\\]|\\.)*"(?![^\n]* parent=)'
	var parent := "." if path.get_name_count() == 1 else String(path).get_base_dir()
	return r'^\[node name="%s"[^\n]* parent="%s"' % [_plain(path.get_name(path.get_name_count() - 1)), _plain(parent)]


# The scene this one is a version of (inherits), "" = none.
static func _built_on(scene: String) -> String:
	var text := FileAccess.get_file_as_string(scene)
	var id := RegEx.create_from_string(r'(?m)^\[node name="(?:[^"\\]|\\.)*"(?![^\n]* parent=)[^\n]* instance=ExtResource\("([^"]+)"\)').search(text)
	if id == null:
		return ""
	var path := RegEx.create_from_string(r'(?m)^\[ext_resource [^\n]*path="([^"]+)"[^\n]* id="%s"' % _plain(id.get_string(1))).search(text)
	return path.get_string(1) if path != null else ""


# What a .tscn or .tres says for a setting under this heading (null: nothing).
static func _written(file: String, heading: String, setting: String) -> Variant:
	if not file.get_extension() in ["tscn", "tres"] or not FileAccess.file_exists(file):
		return null
	var text := FileAccess.get_file_as_string(file)
	var under := RegEx.create_from_string("(?m)" + heading).search(text)
	if under == null:
		return null
	var end := text.find("\n[", under.get_start())
	var said := RegEx.create_from_string(r"(?m)^%s = (.*)$" % setting).search(text.substr(under.get_start(), end - under.get_start() if end > 0 else -1))
	return str_to_var(said.get_string(1)) if said != null else null


static func _is(value: Variant, written: Variant) -> bool:
	return written != null and TuningFiles.same(value, written)


# A name in a pattern: every sign in it means itself.
static func _plain(text: String) -> String:
	return RegEx.create_from_string(r"([^\w/ ])").sub(text, r"\$1", true)
