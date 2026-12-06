@tool
extends EditorExportPlugin
## Puts res://build_info.json into the exported pack: {"commit", "dirty", "date"}.


func _get_name() -> String:
	return "BuildStamp"


func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	var info := {
		"commit": _git(["rev-parse", "--short=7", "HEAD"]),
		"dirty": _git(["status", "--porcelain", "--untracked-files=no"]) != "",
		"date": Time.get_date_string_from_system(),
	}
	if info["dirty"]:
		info["commit"] = String(info["commit"]) + "+"   # built with uncommitted changes
	add_file("res://build_info.json", JSON.stringify(info).to_utf8_buffer(), false)


func _git(args: Array) -> String:
	var out := []
	var dir := ProjectSettings.globalize_path("res://")
	if OS.execute("git", ["-C", dir] + args, out) != 0 or out.is_empty():
		return "unknown" if args[0] == "rev-parse" else ""
	return String(out[0]).strip_edges()
