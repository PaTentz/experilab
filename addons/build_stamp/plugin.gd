@tool
extends EditorPlugin
## Adds the build stamp exporter. The stamp only exists inside exports (never on disk).

var _exporter: EditorExportPlugin


func _enter_tree() -> void:
	_exporter = preload("res://addons/build_stamp/stamp_exporter.gd").new()
	add_export_plugin(_exporter)


func _exit_tree() -> void:
	remove_export_plugin(_exporter)
	_exporter = null
