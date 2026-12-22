extends SceneTree
## Makes a new enemy out of the one in this folder: its scene, its file, two moves, their animations and its way to die, all under its own
## name, ready to be changed in Godot. From the project's folder:
##   godot --headless --path . -s res://scenes/enemies/_template/make_enemy.gd -- --lab-defaults gravedigger "The Gravedigger"
## The first is what its files are called (small letters, _ for a space), the second its name in the game. It never writes over anything.
## (--lab-defaults: as for every tool, nothing of your saved Lab numbers is read or written.)

const HERE := "res://scenes/enemies/_template/"
## Each file of the template, and where the new enemy's own goes (%s: what its files are called).
const FILES := {
	HERE + "new_enemy.tscn": "res://scenes/enemies/%s.tscn",
	HERE + "new_enemy.tres": "res://resources/enemies/%s/%s.tres",
	HERE + "swipe.tres": "res://resources/enemies/%s/swipe.tres",
	HERE + "lunge.tres": "res://resources/enemies/%s/lunge.tres",
	HERE + "new_enemy_moves.tres": "res://resources/enemies/anims/%s_body.tres",
	"res://resources/fx/kills/other.tres": "res://resources/fx/kills/%s.tres"}
## The last line of KILLS, the ways to die the Lab has settings for: the new one goes before it.
const LISTED := "\t[\"Practice targets\", preload("


func _initialize() -> void:
	var said := Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return not a.begins_with("--"))
	quit(_make(said[0], said[1]) if said.size() == 2 else _no("Say what its files are called and its name: -- --lab-defaults gravedigger \"The Gravedigger\""))


func _make(file_name: String, title: String) -> int:
	if RegEx.create_from_string("^[a-z][a-z0-9_]*$").search(file_name) == null:
		return _no("\"%s\": small letters, numbers and _ only." % file_name)
	var all := files(file_name, title)
	for path: String in all:
		if FileAccess.file_exists(path):
			return _no("%s is there already." % path)
	for path: String in all:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			return _no("%s can't be written." % path)
		f.store_string(all[path])
		f.close()
		print("made ", path)
	_list_its_death(title, file_name)
	print("Try it: in the game's console, fighter %s" % file_name)
	return 0


# Its way to die gets its line in the list the Lab shows them from (KILLS), before the practice targets.
func _list_its_death(title: String, file_name: String) -> void:
	var line := "\t[\"%s\", preload(\"res://resources/fx/kills/%s.tres\")],\n" % [title.c_escape(), file_name]
	var path := _file_with("res://scripts/", LISTED)
	if path == "":
		print("One thing by hand: how it dies isn't in the Lab yet. Add to the list KILLS (search the scripts for it): ", line.strip_edges())
		return
	var text := FileAccess.get_file_as_string(path)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text.replace(LISTED, line + LISTED))
	f.close()
	print("its way to die is listed in ", path)


# The first script under `dir` that has `text` in it.
func _file_with(dir: String, text: String) -> String:
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gd") and FileAccess.get_file_as_string(dir + file).contains(text):
			return dir + file
	for sub in DirAccess.get_directories_at(dir):
		var found := _file_with(dir + sub + "/", text)
		if found != "":
			return found
	return ""


func _no(why: String) -> int:
	printerr("No enemy made. ", why)
	return 1


## What the new enemy's files say: path -> text.
static func files(file_name: String, title: String) -> Dictionary:
	var out := {}
	for from: String in FILES:
		var text := FileAccess.get_file_as_string(from)
		text = RegEx.create_from_string(" uid=\"uid://[a-z0-9]+\"").sub(text, "", true)   # (those are the template's own)
		for other: String in FILES:
			text = text.replace(other, (FILES[other] as String).replace("%s", file_name))
		text = text.replace("name=\"NewEnemy\"", "name=\"%s\"" % file_name.to_pascal_case())
		text = text.replace("title = \"New Enemy\"", "title = \"%s\"" % title.c_escape())
		out[(FILES[from] as String).replace("%s", file_name)] = text
	return out
