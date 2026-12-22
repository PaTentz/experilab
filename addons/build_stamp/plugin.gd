@tool
extends EditorPlugin
## Adds what goes into an exported game and only there: which build it is, your MAIN tuning, the Lab's explanations (stamp_exporter.gd).

var _exporter: EditorExportPlugin


func _enter_tree() -> void:
	_exporter = preload("res://addons/build_stamp/stamp_exporter.gd").new()
	add_export_plugin(_exporter)


func _exit_tree() -> void:
	remove_export_plugin(_exporter)
	_exporter = null
