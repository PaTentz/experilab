class_name LabRow
extends HBoxContainer
## One setting in the Lab: its name, what you change it with (a switch, a list, a color or a slider with a number), and "R" to
## put it back. The tabs and the search are made of these (LabPanel, LabSearch).
## Colors by what the number is are in the Lab's theme (resources/ui/compact_theme.tres): LabName, LabNameChanged...

signal pointed_at(row: LabRow)

const NAME_WIDTH := 150.0   ## a longer name is cut
const MEANT_WIDTH := 75.0   ## and MAIN's number beside it (show_meant)

var section: String
var setting: String
var label := Label.new()   ## its name
var greys_out := false   ## grey while a switch makes it do nothing (in the search: a tab hides it then)

var _show: Callable   # puts a value on the control
var _reset: Button


func _init(its_section: String, info: Dictionary) -> void:
	section = its_section
	setting = info["name"]
	label.text = LabNames.of(section, setting)
	label.custom_minimum_size.x = NAME_WIDTH
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.mouse_entered.connect(func() -> void: label.tooltip_text = Lab.where(section, setting))   # (it reads files: only when asked)
	add_child(label)
	match int(info["type"]):
		TYPE_BOOL:
			_add_switch()
		TYPE_INT when int(info["hint"]) == PROPERTY_HINT_ENUM:
			_add_list(LabSection.choices(info))
		TYPE_COLOR:
			_add_color()
		_:
			_add_number(info)
	_add_play_button()
	_reset = _add_button("R", "back to %s" % Lab.meant_is(), func() -> void: Lab.set_value(section, setting, null))
	_reset.focus_mode = Control.FOCUS_ALL
	for part: Control in [self] + get_children():   # pointing at any part of the row explains it
		part.mouse_entered.connect(pointed_at.emit.bind(self))
		part.focus_entered.connect(pointed_at.emit.bind(self))


## Shows the setting as it is now.
func refresh() -> void:
	var value: Variant = Lab.current_value(section, setting)
	if value == null:   # (what had it is gone: the row goes when the tabs are made again)
		return
	_show.call(value)
	if Lab.held(section, setting):
		label.theme_type_variation = &"LabNameHeld"   # (the host's number, online)
	elif greys_out and not Lab.needs_met(section, setting):   # (one you changed too: it does nothing now)
		label.theme_type_variation = &"LabNameIdle"
	elif Lab.is_changed(section, setting):
		label.theme_type_variation = &"LabNameChanged"
	else:
		label.theme_type_variation = &"LabName"


## MAIN's number beside yours (the list of what you changed).
func show_meant() -> void:
	var meant: Variant = Lab.default_value(section, setting)
	var said := Label.new()
	said.theme_type_variation = &"LabPart"
	said.text = Lab.meant_is() if meant is Color else "%s %s" % [Lab.meant_is(), Lab.in_words(section, setting, meant)]
	said.tooltip_text = said.text
	said.mouse_filter = Control.MOUSE_FILTER_PASS
	said.custom_minimum_size.x = MEANT_WIDTH
	said.clip_text = true
	add_child(said)
	move_child(said, _reset.get_index())
	if meant is Color:
		var patch := ColorRect.new()
		patch.color = meant
		patch.custom_minimum_size = Vector2(20, 8)
		patch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(patch)
		move_child(patch, _reset.get_index())


func _add_switch() -> void:
	var button := CheckButton.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.toggled.connect(func(on: bool) -> void: Lab.set_value(section, setting, on))
	add_child(button)
	_show = func(value: Variant) -> void:
		button.set_pressed_no_signal(bool(value))
		button.text = "on" if bool(value) else "off"


func _add_list(choices: Array) -> void:
	var list := OptionButton.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# As wide as the panel gives it, not as its longest entry (long fight names pushed the whole Lab past the right edge of the
	# screen): a long name is cut, the open list shows it whole.
	list.fit_to_longest_item = false
	list.clip_text = true
	list.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	list.custom_minimum_size.x = 120.0
	for choice: Array in choices:
		list.add_item(choice[0], choice[1])
	list.item_selected.connect(func(i: int) -> void: Lab.set_value(section, setting, list.get_item_id(i)))
	add_child(list)
	_show = func(value: Variant) -> void: list.select(list.get_item_index(int(value)))


func _add_color() -> void:
	var button := ColorPickerButton.new()
	button.custom_minimum_size = Vector2(60, 12)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.color_changed.connect(func(color: Color) -> void: Lab.set_value(section, setting, color))
	add_child(button)
	_show = func(value: Variant) -> void: button.color = value


func _add_number(info: Dictionary) -> void:
	var whole := int(info["type"]) == TYPE_INT
	var reach := range_for(Lab.own_value(section, setting), info)
	var slider := HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.scrollable = false   # (the wheel scrolls the list: over a slider it changed the number too, and that was saved)
	var number := SpinBox.new()
	number.custom_minimum_size.x = 60.0
	for it: Range in [slider, number]:
		it.min_value = reach[0]
		it.max_value = reach[1]
		it.step = reach[2]
		it.allow_greater = true
		it.allow_lesser = true
	slider.share(number)
	number.gui_input.connect(_stop_typing_on_wheel.bind(number))
	number.value_changed.connect(func(value: float) -> void:
		_stretch(number, value)
		if whole:
			Lab.set_value(section, setting, roundi(value))
		else:
			Lab.set_value(section, setting, value))
	add_child(slider)
	add_child(number)
	_show = func(value: Variant) -> void:
		_stretch(number, float(value))
		number.set_value_no_signal(float(value))


# A number box you are typing in takes the wheel for itself: the wheel ends the typing (what you typed counts, as when you click
# somewhere else), so it scrolls the list there too.
static func _stop_typing_on_wheel(event: InputEvent, number: SpinBox) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and number.get_line_edit().is_editing():
		number.apply()
		number.get_line_edit().release_focus()


# A number typed past the slider's end: the slider reaches twice that far from now on (not a share: 0 to 1 is all there is).
static func _stretch(number: Range, value: float) -> void:
	if value > number.max_value and number.max_value > 1.0:
		number.max_value = value * 2.0


## [lowest, highest, step] of a number's slider: its @export_range, else guessed from what it starts at. (Not a Vector3: that
## holds rounder numbers than you type, and 12 was saved as 12.0000001788139.)
static func range_for(starts_at: Variant, info: Dictionary) -> PackedFloat64Array:
	var whole := int(info["type"]) == TYPE_INT
	if int(info["hint"]) == PROPERTY_HINT_RANGE:
		var given := String(info["hint_string"]).split(",")
		if given.size() >= 2:
			var said_step := given.size() >= 3 and given[2].is_valid_float()
			return [float(given[0]), float(given[1]), float(given[2]) if said_step else 1.0 if whole else 0.01]
	var d := float(starts_at)
	if whole:
		return [minf(0.0, d * 4.0), maxf(10.0, d * 4.0), 1.0]
	if is_zero_approx(d):
		return [0.0, 1.0, 0.001]
	var step := maxf(pow(10.0, floorf(log(absf(d)) / log(10.0)) - 2.0), 0.00001)
	return [minf(0.0, d * 4.0), maxf(0.0, d * 4.0), step]


# A sound's setting gets a button that plays it.
func _add_play_button() -> void:
	var o := Lab.find_section(section).owner(setting)
	var sound: String = o.call("lab_preview_sound", setting) if o != null and o.has_method("lab_preview_sound") else ""
	if sound != "":
		_add_button("▶", "Play %s" % sound, func() -> void: o.call("play", sound))


func _add_button(text: String, tip: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(on_press)
	add_child(button)
	return button
