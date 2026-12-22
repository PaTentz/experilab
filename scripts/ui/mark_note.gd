class_name MarkNote
extends CanvasLayer
## F9: the game freezes and asks what happened, in one line (scenes/ui/mark_note.tscn). Enter gives it to the recording
## (Telemetry), Esc skips; the mark stays either way.

signal written(text: String)

@onready var _edit: LineEdit = %Line


func _ready() -> void:
	_edit.text_submitted.connect(submit)


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func open() -> void:
	_edit.text = ""
	visible = true
	Screens.settle()
	_edit.grab_focus()


func submit(text: String) -> void:
	text = text.strip_edges()
	if text != "":
		written.emit(text)
	close()


func close() -> void:
	visible = false
	_edit.release_focus()
	Screens.settle()
