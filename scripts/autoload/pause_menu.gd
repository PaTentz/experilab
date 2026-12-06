extends CanvasLayer
## Esc pause menu: Resume / Restart / Lab / Quit. Esc again (or Resume) carries on.
## Esc belongs to the Lab or the console while one of those is open.

signal opened
signal closed

var is_open := false

var _root: Control
var _resume: Button


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	var lab := get_node_or_null("/root/Lab")
	if lab != null and (bool(lab.get("is_open")) or bool(lab.get("_console_open"))):
		return
	set_open(not is_open)
	get_viewport().set_input_as_handled()


func set_open(open: bool) -> void:
	if open == is_open:
		return
	is_open = open
	_root.visible = open
	get_tree().paused = open
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	if open:
		_resume.grab_focus()
		opened.emit()
	else:
		closed.emit()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.04, 0.14, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	title.add_theme_color_override("font_outline_color", Color(0.2, 0.05, 0.3))
	title.add_theme_constant_override("outline_size", 18)
	box.add_child(title)
	_resume = _button(box, "Resume", func() -> void: set_open(false))
	_button(box, "Restart run", _restart)
	_button(box, "Codex (Tab)", _open_codex)
	_button(box, "Lab (F1)", _open_lab)
	var tel := get_node_or_null("/root/Telemetry")
	if tel != null and bool(tel.get("enabled")):
		var rec := _button(box, "Recordings folder", func() -> void: OS.shell_open(String(tel.call("folder"))))
		rec.tooltip_text = "every run is recorded here: zip the newest files and send them over"
	_button(box, "Quit game", func() -> void: get_tree().quit())
	var hint := Label.new()
	hint.text = "Esc to resume"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	box.add_child(hint)


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 56)
	b.add_theme_font_size_override("font_size", 26)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _restart() -> void:
	set_open(false)
	var run := get_tree().get_first_node_in_group("run")
	if run != null:
		run.call("restart")
	else:
		get_tree().reload_current_scene()


func _open_codex() -> void:
	var codex := get_node_or_null("/root/Codex")
	if codex != null:
		codex.call("set_open", true)


func _open_lab() -> void:
	set_open(false)
	var lab := get_node_or_null("/root/Lab")
	if lab != null:
		lab.call("_set_open", true)
