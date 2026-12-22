class_name BuildInfo
extends RefCounted
## Which build of the game this is: the stamp in the corner of the menus, the first line of every recording, and what two
## games compare before they play together online. An exported game has it written in by addons/build_stamp; the project
## itself reads its own git folder.

const STAMP := "res://build_info.json"   ## {"commit", "date"}


## "09b3865"; "" when nothing says.
static func commit() -> String:
	return String(_stamp().get("commit", _git_commit()))


## "build 09b3865 · 2026-12-06" for an exported game, "dev build 09b3865" for the project.
static func label() -> String:
	var stamp := _stamp()
	if stamp.has("commit"):
		return "build %s · %s" % [stamp["commit"], stamp.get("date", "")]
	return ("dev build " + _git_commit()).strip_edges()


static func _stamp() -> Dictionary:
	if not FileAccess.file_exists(STAMP):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(STAMP))
	return d if d is Dictionary else {}


static func _git_commit(git := "res://.git") -> String:
	if FileAccess.file_exists(git):   # (a git worktree: a file that says where its folder is)
		git = _line(git).trim_prefix("gitdir: ")
	var head := _line(git + "/HEAD")
	if not head.begins_with("ref: "):
		return head.left(7)
	var branch := head.trim_prefix("ref: ")
	if FileAccess.file_exists(git + "/commondir"):   # (the branches are in the main folder)
		git = git.path_join(_line(git + "/commondir")).simplify_path()
	var at := _line(git.path_join(branch))
	if at == "" and FileAccess.file_exists(git + "/packed-refs"):
		for l: String in FileAccess.get_file_as_string(git + "/packed-refs").split("\n"):
			if l.strip_edges().ends_with(" " + branch):
				at = l
	return at.left(7)


static func _line(path: String) -> String:
	return FileAccess.get_file_as_string(path).strip_edges() if FileAccess.file_exists(path) else ""
