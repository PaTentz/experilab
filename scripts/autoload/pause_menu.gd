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
var _quip: Label
var _hint: Label
var _set_hint: Label
var _stamp: Label


## On the main menu (no fight running).
func in_menu() -> bool:
	var s := get_tree().current_scene
	return s != null and s.is_in_group("main_menu")


## The main menu's Settings button: just the settings page, Back returns to the menu.
func open_settings_from_menu() -> void:
	set_open(true)   # (opening resets to the main page, so mark "from the menu" after)
	_tint(0.9)   # the menu shouldn't show through
	_from_menu = true
	show_settings(true)


func _to_menu() -> void:
	set_open(false)
	Transition.go(MENU)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if event is InputEventJoypadButton and not is_open:
		return   # a controller pauses with Options (Pad); its Circle / B is a game button, only "back" in menus
	if in_menu() and not is_open:
		return   # nothing to pause on the menu
	if Lab.is_open or Lab._console_open:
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
		_quip.text = Quips.pick(Quips.PAUSE)
		_hint.text = _keys("Esc to resume  ·  Tab codex  ·  F1 lab", "Options to resume  ·  Circle / B goes back")
		show_settings(false)
		_resume.grab_focus()
		opened.emit()
	else:
		closed.emit()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = UiStyle.theme()
	add_child(_root)
	_dim = UiStyle.backdrop()   # the game behind, frosted
	_root.add_child(_dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	center.add_child(box)
	_main = box
	box.add_child(UiStyle.title("PAUSED", 56))
	_quip = UiStyle.line("", 15, Color(1, 1, 1, 0.7))
	box.add_child(_quip)
	box.add_child(_spacer(6))
	_resume = _button(box, "Resume", func() -> void: set_open(false))
	_button(box, "Restart run", _restart)
	_button(box, "Codex", _open_codex).tooltip_text = "who's who, what hits you, and what to do about it"
	_button(box, "Lab", _open_lab).tooltip_text = "every knob in the game. break things responsibly"
	_button(box, "Settings", func() -> void: show_settings(true))
	if Telemetry.enabled:
		var rec := _button(box, "Recordings folder", func() -> void: OS.shell_open(Telemetry.folder()))
		rec.tooltip_text = "every run is recorded here: zip the newest files and send them over"
	_button(box, "Main menu", _to_menu)
	_button(box, "Quit game", func() -> void: get_tree().quit()).tooltip_text = "rage quit, but politely"
	box.add_child(_spacer(2))
	_hint = UiStyle.line("", 13)
	box.add_child(_hint)
	_build_settings(center)
	var stamp := UiStyle.line(Telemetry.build_id(), 12, Color(1, 1, 1, 0.3))   # which build, for bug reports
	_stamp = stamp
	stamp.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	stamp.offset_top = -30.0
	stamp.offset_bottom = -10.0
	stamp.offset_left = -300.0
	stamp.offset_right = 300.0
	_root.add_child(stamp)


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


## Hints in the words of whatever you're holding.
func _keys(kb: String, pad: String) -> String:
	return pad if Pad.using_pad else kb


func _tint(a: float) -> void:
	(_dim.material as ShaderMaterial).set_shader_parameter("tint", Color(0.08, 0.04, 0.14, a))


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(300, 40)
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _restart() -> void:
	set_open(false)
	var run := get_tree().get_first_node_in_group("run") as Run
	if run != null:
		run.restart()
	else:
		Transition.reload()


func _open_codex() -> void:
	Codex.set_open(true)


func _open_lab() -> void:
	set_open(false)
	Lab._set_open(true)


# ---------------------------------------------------------------- settings page

func show_settings(on: bool) -> void:
	if not on and _from_menu:   # came from the main menu: Back goes straight back there
		_from_menu = false
		_tint(0.62)
		set_open(false)
		return
	_main.visible = not on
	_settings_box.visible = on
	_stamp.visible = not on   # the settings footer sits there
	if on:
		_refresh_settings()
		var first: Control = _rows["stick_sensitivity" if Pad.using_pad else "mouse_sensitivity"][0]
		first.grab_focus()
		_set_hint.text = SETTING_HINTS.get("stick_sensitivity" if Pad.using_pad else "mouse_sensitivity", "")
	else:
		_resume.grab_focus()


func _build_settings(parent: Control) -> void:
	_settings_box = VBoxContainer.new()
	_settings_box.add_theme_constant_override("separation", 4)
	_settings_box.custom_minimum_size = Vector2(560, 0)
	_settings_box.visible = false
	parent.add_child(_settings_box)
	_settings_box.add_child(UiStyle.title("SETTINGS", 34))
	_header("MOUSE")
	_slider_row("sensitivity", "mouse_sensitivity", func(v: float) -> String: return "%.2fx" % v)
	_slider_row("aiming sensitivity", "ads_sensitivity", func(v: float) -> String: return "%.2fx" % v)
	_check_row("invert up / down", "invert_y")
	_header("CONTROLLER")
	_slider_row("sensitivity", "stick_sensitivity", func(v: float) -> String: return "%.2fx" % v)
	_check_row("invert up / down", "invert_stick")
	_slider_row("aim assist", "aim_assist", func(v: float) -> String: return "%d%%" % roundi(v * 100.0))
	_header("SCREEN")
	_check_row("fullscreen", "fullscreen")
	_slider_row("field of view", "field_of_view", func(v: float) -> String: return "%d°" % roundi(v))
	_header("SOUND")
	_check_row("sound", "sound")
	_slider_row("volume", "volume", func(v: float) -> String: return "%d%%" % roundi(v * 100.0))
	_settings_box.add_child(_spacer(6))
	_set_hint = UiStyle.line("", 14, Color(0.3, 0.95, 1.0, 0.85))   # what the focused row does
	_set_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_set_hint.custom_minimum_size = Vector2(560, 40)
	_settings_box.add_child(_set_hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_settings_box.add_child(row)
	var back := _button(row, "Back", func() -> void: show_settings(false))
	back.custom_minimum_size = Vector2(200, 36)
	var reset := _button(row, "Defaults", func() -> void:
		Settings.reset()
		_refresh_settings())
	reset.custom_minimum_size = Vector2(200, 36)
	reset.tooltip_text = "undo everything you touched here"
	_settings_box.add_child(UiStyle.line("saved on this computer, just for you", 12, Color(1, 1, 1, 0.4)))


## What each setting does (shown under the list while it's focused or hovered).
const SETTING_HINTS := {
	"mouse_sensitivity": "how fast the mouse turns the view. crank it and you'll be aiming at god.",
	"ads_sensitivity": "turn speed while aiming down sights, on top of the one above. lower = steadier.",
	"invert_y": "mouse up looks down. for pilots and agents of chaos.",
	"stick_sensitivity": "how fast the right stick turns the view (holding it sideways still speeds up).",
	"invert_stick": "stick up looks down. you know who you are.",
	"aim_assist": "the stick gently drags your aim onto enemies. 0% = raw dog it.",
	"fullscreen": "the whole screen, as nature intended.",
	"field_of_view": "how much you see. higher feels faster, and fishier.",
	"sound": "everything on or off. the blob screams either way, you just won't hear it.",
	"volume": "how loud. starts quiet so it doesn't jumpscare your neighbours.",
}


func _header(text: String) -> void:
	_settings_box.add_child(_spacer(4))
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(UiStyle.GOLD, 0.85))
	_settings_box.add_child(l)


func _row(label: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_settings_box.add_child(row)
	var l := Label.new()
	l.text = "   " + label
	l.custom_minimum_size = Vector2(230, 0)
	l.add_theme_font_size_override("font_size", 16)
	row.add_child(l)
	return row


## Focus or hover a row's control: the hint line explains it.
func _explain(c: Control, key: String) -> void:
	var show := func() -> void: _set_hint.text = SETTING_HINTS.get(key, "")
	c.focus_entered.connect(show)
	c.mouse_entered.connect(show)


func _slider_row(label: String, key: String, fmt: Callable) -> void:
	var row := _row(label)
	var spec: Array = Settings.SPEC[key]
	var s := HSlider.new()
	s.min_value = spec[1]
	s.max_value = spec[2]
	s.step = spec[3]
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(200, 22)
	row.add_child(s)
	var v := Label.new()
	v.custom_minimum_size = Vector2(70, 0)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_theme_font_size_override("font_size", 15)
	row.add_child(v)
	s.value_changed.connect(func(x: float) -> void:
		v.text = fmt.call(x)
		Settings.set_value(key, x))
	_explain(s, key)
	_rows[key] = [s, v, fmt]


func _check_row(label: String, key: String) -> void:
	var row := _row(label)
	var c := CheckButton.new()
	c.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	row.add_child(c)
	_explain(c, key)
	_rows[key] = [c, null, null]


## Show the saved values without writing them back.
func _refresh_settings() -> void:
	for key: String in _rows:
		var r: Array = _rows[key]
		var val: Variant = Settings.get_value(key)
		if r[0] is HSlider:
			(r[0] as HSlider).set_value_no_signal(float(val))
			(r[1] as Label).text = (r[2] as Callable).call(float(val))
		else:
			(r[0] as CheckButton).set_pressed_no_signal(bool(val))
