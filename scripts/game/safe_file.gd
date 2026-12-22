@tool
class_name SafeFile
extends RefCounted
## Every save of the game goes through here, so no crash or typo costs you one. A file is written beside its old self
## first (name.tmp) and only then swapped in; a file that won't read is kept aside (name.broken-<time>) before anything
## writes over it. (@tool: the level builder's movement ruler reads the saved tuning in the editor.)

## You are trying out one scene from the editor (PlayAlone): your tuning, settings and coins are as always, but fights,
## beaten bosses, found moves and what the NPCs remember aren't saved.
static var trying := false


## A test or a tool runs the game (`-- --lab-defaults`): it plays on the files' own numbers, and nothing of yours is read or
## written. Everything that saves asks this first.
static func scripted_run() -> bool:
	return OS.get_cmdline_user_args().has("--lab-defaults")


## Does what you do in fights go into this save? Not while you try a scene out; a test only writes a file of its own, not
## the `real` one.
static func keeps_fights(path: String, real: String) -> bool:
	return not trying and not (path == real and scripted_run())


## Write text to path, safely. True when it's in place.
static func write_text(path: String, text: String) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("SafeFile: cannot write %s" % tmp)
		return false
	var whole := f.store_string(text) and f.get_error() == OK
	f.close()
	if not whole:   # (a full disk: the old file stays as it is)
		push_warning("SafeFile: cannot write all of %s" % tmp)
		DirAccess.remove_absolute(tmp)
		return false
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_warning("SafeFile: cannot swap %s in (%s)" % [path, error_string(err)])
		return false
	return true


## The file to read the JSON saved in path from: path itself, or name.tmp when saving stopped between taking the old file away
## and putting the new one in (the new one is whole then). It may not be there: nothing was saved yet.
static func json_file(path: String) -> String:
	var fresh := path + ".tmp"
	return fresh if not FileAccess.file_exists(path) and _parsed(fresh) != null else path


## The JSON in path; null when there is no file or it won't read. (Don't ask first whether path is there: json_file.)
static func read_json(path: String) -> Variant:
	var file := json_file(path)
	var data: Variant = _parsed(file)
	if data == null and FileAccess.file_exists(file):
		_keep_aside(file)
	return data


## The ConfigFile in path: empty when there is no file; one that won't read to its end gives what comes before the damage.
static func read_config(path: String) -> ConfigFile:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(path):
		if cfg.load(path) != OK:
			_keep_aside(path)
	elif FileAccess.file_exists(path + ".tmp"):
		cfg.load(path + ".tmp")
	return cfg


static func _parsed(path: String) -> Variant:
	var json := JSON.new()
	return json.data if FileAccess.file_exists(path) and json.parse(FileAccess.get_file_as_string(path)) == OK else null


# (Once: it is read again and again until something is saved over it.)
static func _keep_aside(path: String) -> void:
	var damaged := FileAccess.get_md5(path)
	for file in DirAccess.get_files_at(path.get_base_dir()):
		if file.begins_with(path.get_file() + ".broken-") and FileAccess.get_md5(path.get_base_dir().path_join(file)) == damaged:
			return
	var aside := "%s.broken-%d" % [path, int(Time.get_unix_time_from_system())]
	DirAccess.copy_absolute(path, aside)
	push_warning("SafeFile: %s wouldn't read; kept a copy as %s" % [path, aside])
