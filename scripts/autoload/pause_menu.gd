extends CanvasLayer
## Esc pause menu: Resume / Restart / Codex / Lab / Settings / Recordings / Quit. Esc again (or Resume) carries on.
## Esc belongs to the Lab or the console while one of those is open.

signal opened
signal closed

var is_open := false

var _root: Control
var _resume: Button
var _main: VBoxContainer
var _settings_box: VBoxContainer
var _rows := {}   ## setting -> [control, value label or null]


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


const MENU := "res://scenes/ui/main_menu.tscn"

var _from_menu := false   ## settings opened from the main menu: Back closes the overlay
var _dim: ColorRect


## On the main menu (no fight running).
func in_menu() -> bool:
	var s := get_tree().current_scene
	return s != null and s.is_in_group("main_menu")


## The main menu's Settings button: just the settings page, Back returns to the menu.
func open_settings_from_menu() -> void:
	set_open(true)   # (opening resets to the main page, so mark "from the menu" after)
	_dim.color.a = 0.97   # the menu shouldn't show through
	_from_menu = true
	show_settings(true)


func _to_menu() -> void:
	set_open(false)
	get_tree().change_scene_to_file(MENU)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if in_menu() and not is_open:
		return   # nothing to pause on the menu
	var lab := get_node_or_null("/root/Lab")
	if lab != null and (bool(lab.get("is_open")) or bool(lab.get("_console_open"))):
		return
	if is_open and _settings_box.visible:   # Esc on the settings page goes back, not out
		show_settings(false)
		get_viewport().set_input_as_handled()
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
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open or in_menu() else Input.MOUSE_MODE_CAPTURED
	if open:
		show_settings(false)
		_resume.grab_focus()
		opened.emit()
	else:
		closed.emit()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_dim = ColorRect.new()
	var dim := _dim
	dim.color = Color(0.08, 0.04, 0.14, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	_main = box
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
	_button(box, "Settings", func() -> void: show_settings(true))
	var tel := get_node_or_null("/root/Telemetry")
	if tel != null and bool(tel.get("enabled")):
		var rec := _button(box, "Recordings folder", func() -> void: OS.shell_open(String(tel.call("folder"))))
		rec.tooltip_text = "every run is recorded here: zip the newest files and send them over"
	_button(box, "Main menu", _to_menu)
	_button(box, "Quit game", func() -> void: get_tree().quit())
	var hint := Label.new()
	hint.text = "Esc to resume"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	box.add_child(hint)
	_build_settings(center)
	var stamp := Label.new()   # which build this is, for bug reports
	stamp.text = String(tel.call("build_id")) if tel != null else ""
	stamp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	stamp.offset_left = -420.0
	stamp.offset_top = -34.0
	stamp.offset_right = -16.0
	stamp.offset_bottom = -10.0
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stamp.add_theme_font_size_override("font_size", 14)
	stamp.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	_root.add_child(stamp)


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


# ---------------------------------------------------------------- settings page

func show_settings(on: bool) -> void:
	if not on and _from_menu:   # came from the main menu: Back goes straight back there
		_from_menu = false
		_dim.color.a = 0.8
		set_open(false)
		return
	_main.visible = not on
	_settings_box.visible = on
	if on:
		_refresh_settings()
		(_rows["mouse_sensitivity"][0] as Control).grab_focus()
	else:
		_resume.grab_focus()


func _build_settings(parent: Control) -> void:
	_settings_box = VBoxContainer.new()
	_settings_box.add_theme_constant_override("separation", 8)
	_settings_box.custom_minimum_size = Vector2(480, 0)
	_settings_box.visible = false
	parent.add_child(_settings_box)
	var title := Label.new()
	title.text = "SETTINGS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	title.add_theme_color_override("font_outline_color", Color(0.2, 0.05, 0.3))
	title.add_theme_constant_override("outline_size", 14)
	_settings_box.add_child(title)
	_slider_row("mouse sensitivity", "mouse_sensitivity", func(v: float) -> String: return "%.2fx" % v)
	_slider_row("aim sensitivity", "ads_sensitivity", func(v: float) -> String: return "%.2fx" % v)
	_check_row("invert mouse up / down", "invert_y")
	_slider_row("field of view", "field_of_view", func(v: float) -> String: return "%d°" % roundi(v))
	_check_row("sound", "sound")
	_slider_row("volume", "volume", func(v: float) -> String: return "%d%%" % roundi(v * 100.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_settings_box.add_child(row)
	var back := _button(row, "Back", func() -> void: show_settings(false))
	back.custom_minimum_size = Vector2(180, 34)
	back.add_theme_font_size_override("font_size", 16)
	var reset := _button(row, "Defaults", func() -> void:
		_settings().call("reset")
		_refresh_settings())
	reset.custom_minimum_size = Vector2(180, 34)
	reset.add_theme_font_size_override("font_size", 16)
	var note := Label.new()
	note.text = "saved for you on this computer"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	_settings_box.add_child(note)


func _settings() -> Node:
	return get_node("/root/Settings")


func _row(label: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_settings_box.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(220, 0)
	l.add_theme_font_size_override("font_size", 16)
	row.add_child(l)
	return row


func _slider_row(label: String, key: String, fmt: Callable) -> void:
	var row := _row(label)
	var spec: Array = _settings().get("SPEC")[key]
	var s := HSlider.new()
	s.min_value = spec[1]
	s.max_value = spec[2]
	s.step = spec[3]
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(200, 22)
	row.add_child(s)
	var v := Label.new()
	v.custom_minimum_size = Vector2(80, 0)
	v.add_theme_font_size_override("font_size", 15)
	row.add_child(v)
	s.value_changed.connect(func(x: float) -> void:
		v.text = fmt.call(x)
		_settings().call("set_value", key, x))
	_rows[key] = [s, v, fmt]


func _check_row(label: String, key: String) -> void:
	var row := _row(label)
	var c := CheckButton.new()
	c.toggled.connect(func(on: bool) -> void: _settings().call("set_value", key, on))
	row.add_child(c)
	_rows[key] = [c, null, null]


## Show the saved values without writing them back.
func _refresh_settings() -> void:
	for key: String in _rows:
		var r: Array = _rows[key]
		var val: Variant = _settings().call("get_value", key)
		if r[0] is HSlider:
			(r[0] as HSlider).set_value_no_signal(float(val))
			(r[1] as Label).text = (r[2] as Callable).call(float(val))
		else:
			(r[0] as CheckButton).set_pressed_no_signal(bool(val))
