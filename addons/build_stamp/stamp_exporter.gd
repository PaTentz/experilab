@tool
extends EditorExportPlugin
## Puts into the exported pack: res://build_info.json ({"commit", "dirty", "date"}); the MAIN preset as res://main_tuning.json,
## the numbers an exported game starts from (the Lab's start_from); and what each setting of the Lab does as res://lab_docs.json
## (LabDocs: the scripts go in without their comments).

const MAIN := "res://lab/presets/MAIN.json"
const DOCS := "res://scripts/lab/lab_docs.gd"   # (loaded by path at the export: a new copy of the project starts this before it knows any class names)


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
	var docs: GDScript = load(DOCS)
	add_file(docs.BAKED, JSON.stringify(docs.everything()).to_utf8_buffer(), false)
	var main := FileAccess.get_file_as_string(MAIN) if FileAccess.file_exists(MAIN) else ""
	if not JSON.parse_string(main) is Dictionary:
		get_export_platform().add_message(EditorExportPlatform.EXPORT_MESSAGE_ERROR, "MAIN preset", "%s is missing or broken: this game would start with the scripts' numbers, not the user's" % MAIN)
		return
	add_file("res://main_tuning.json", main.to_utf8_buffer(), false)


func _git(args: Array) -> String:
	var out := []
	var dir := ProjectSettings.globalize_path("res://")
	if OS.execute("git", ["-C", dir] + args, out) != 0 or out.is_empty():
		return "unknown" if args[0] == "rev-parse" else ""
	return String(out[0]).strip_edges()
