class_name SafeFile
extends RefCounted
## Saving without losing the old save. A file is written next to its old self first and only
## then swapped in, so a crash or a power cut mid-save leaves the old file whole. A file that
## won't read is kept aside (name.broken-<time>) instead of being written over.


## A test or a tool runs the game (`-- --lab-defaults`): it plays on the files' own numbers, and nothing of yours is read or
## written. Everything that saves asks this first.
static func scripted_run() -> bool:
	return OS.get_cmdline_user_args().has("--lab-defaults")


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


## The JSON in path: null when there's no file. A file that's there but won't parse is kept
## aside (so the next save doesn't wipe it) and null comes back.
static func read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	var data: Variant = null
	if json.parse(FileAccess.get_file_as_string(path)) == OK:
		data = json.data
	if data == null:
		var aside := "%s.broken-%d" % [path, int(Time.get_unix_time_from_system())]
		DirAccess.copy_absolute(path, aside)
		push_warning("SafeFile: %s wouldn't read; kept a copy as %s" % [path, aside])
	return data
