@tool
extends EditorExportPlugin
## Puts three files into the exported game that the project itself doesn't have:
##   res://build_info.json    which build it is: {"commit", "dirty", "date"} (BuildInfo shows it, a "+" = built with changes nobody committed)
##   res://main_tuning.json   the owner's MAIN preset: the numbers an exported game starts from (the Lab's start_from)
##   res://lab_docs.json      what each setting of the Lab does (LabDocs): the scripts go in without their comments
## A copy of the project without its git folder can't say its commit: tools/export_game.sh says it in BUILD_COMMIT and BUILD_DIRTY.

const MAIN := "res://lab/presets/MAIN.json"
const DOCS := "res://scripts/lab/lab_docs.gd"   # (loaded by path at the export: a new copy of the project starts this before it knows any class names)

## Changes that make it another game: any, but for the add-on for AIs (it updates itself) and the copies Godot makes of a library.
const WHAT_COUNTS: Array[String] = [".", ":(exclude)addons/godot_ai", ":(exclude,glob)**/~*"]


func _get_name() -> String:
	return "BuildStamp"


func _export_begin(_features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	_stamp()
	_lab_docs()
	_main_tuning()


func _stamp() -> void:
	var commit := OS.get_environment("BUILD_COMMIT")
	var dirty := OS.get_environment("BUILD_DIRTY") == "1"
	if commit == "":
		commit = _git(["rev-parse", "--short=7", "HEAD"])
		dirty = _git(["status", "--porcelain", "--untracked-files=no", "--"] + WHAT_COUNTS) != ""
	if commit == "":
		_wrong("Build stamp", "git doesn't know this folder, so this build can't say which one it is. Export with tools/export_game.sh")
		commit = "unknown"
	var info := {"commit": commit + ("+" if dirty else ""), "dirty": dirty, "date": Time.get_date_string_from_system()}
	add_file("res://build_info.json", JSON.stringify(info).to_utf8_buffer(), false)


func _lab_docs() -> void:
	var docs: GDScript = load(DOCS)
	add_file(docs.BAKED, JSON.stringify(docs.everything()).to_utf8_buffer(), false)


func _main_tuning() -> void:
	var main := FileAccess.get_file_as_string(MAIN) if FileAccess.file_exists(MAIN) else ""
	if not JSON.parse_string(main) is Dictionary:
		_wrong("MAIN preset", "%s is missing or broken: this game would start with the scripts' numbers, not the user's" % MAIN)
		return
	add_file("res://main_tuning.json", main.to_utf8_buffer(), false)


# Red in the export's own report.
func _wrong(about: String, what: String) -> void:
	get_export_platform().add_message(EditorExportPlatform.EXPORT_MESSAGE_ERROR, about, what)


# What git answers ("": it can't).
func _git(args: Array) -> String:
	var out := []
	if OS.execute("git", ["-C", ProjectSettings.globalize_path("res://")] + args, out) != 0 or out.is_empty():
		return ""
	return String(out[0]).strip_edges()
