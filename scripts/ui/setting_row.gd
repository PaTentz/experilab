class_name SettingRow
extends HBoxContainer
## One setting on the pause menu's SETTINGS page (SettingsPage makes one from each SettingDef): its name, then a slider with
## its number, a switch or a list of choices.

signal picked    ## focused or hovered: the page says what it does
signal changed   ## you set it

var def: SettingDef
var control: Control   ## what you drag, flip or choose from
var _number: Label     ## (a slider's)


static func of(d: SettingDef) -> SettingRow:
	var row := SettingRow.new()
	row.def = d
	row.add_theme_constant_override("separation", 16)
	var l := Label.new()
	l.text = "   " + d.label
	l.custom_minimum_size = Vector2(230, 0)
	l.add_theme_font_size_override("font_size", 16)
	row.add_child(l)
	match d.kind:
		SettingDef.Kind.SWITCH:
			row._make_switch()
		SettingDef.Kind.CHOICE:
			row._make_choice()
		_:
			row._make_slider()
	row.control.focus_entered.connect(row.picked.emit)
	row.control.mouse_entered.connect(row.picked.emit)
	return row


func _make_slider() -> void:
	var s := HSlider.new()
	s.min_value = def.min_value
	s.max_value = def.max_value
	s.step = def.step
	s.scrollable = false   # (the wheel scrolls the page: over a slider it changed the setting too)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(200, 22)
	add_child(s)
	_number = Label.new()
	_number.custom_minimum_size = Vector2(70, 0)
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_number.add_theme_font_size_override("font_size", 15)
	add_child(_number)
	s.value_changed.connect(func(x: float) -> void:
		_number.text = def.text_of(x)
		_choose(x))
	control = s


func _make_switch() -> void:
	var c := CheckButton.new()
	c.toggled.connect(_choose)
	add_child(c)
	control = c


func _make_choice() -> void:
	var o := OptionButton.new()
	for t: String in def.choices:
		o.add_item(t)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.allow_reselect = true   # (what it says already, picked: then it's your pick, whatever the Lab or the place had)
	o.item_selected.connect(_choose)
	add_child(o)
	control = o


func _choose(v: Variant) -> void:
	Settings.set_value(def.id, v)
	changed.emit()


## Show the value in use without writing it back (a choice nobody picked: the Lab's).
func refresh() -> void:
	var v: Variant = Settings.get_value(def.id)
	if control is HSlider:
		(control as HSlider).set_value_no_signal(float(v))
		_number.text = def.text_of(float(v))
	elif control is OptionButton:
		(control as OptionButton).select(int(v))
	else:
		(control as CheckButton).set_pressed_no_signal(bool(v))
