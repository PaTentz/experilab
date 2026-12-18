class_name RageLabPanel
extends CanvasLayer

# THE PLAYABLE LAB's panel (RageLab): in the left side panel beside the shaft, on the same screen as the
# climb. F2 opens/closes it; the climb is paused while it is open (Super Mario Maker's edit/play switch).
#   Build    — sections + layout + overrides, then Rebuild: the tower is rebuilt in place and you stay in
#              the section you were in (when it is still built)
#   Jump to  — click a section: you stand at its start (Celeste's debug map, as a list)
#   Live     — sticky landing, a frozen wind, unlimited flings: applied at once
#   Stats    — flings, falls, metres lost in this section (the playtest log), and the log folder
# Built in code, development builds only, small: debug UI should stay out of the way (it changes how a
# tester sees the game), so it is closed while you climb.

var rage: Node   # the RageManager
var _root: Control
var _checks: Array[CheckBox] = []
var _seed: SpinBox
var _overrides: LineEdit
var _status: Label
var _stats: Label
var _jumps: VBoxContainer
var _stats_t := 0.0


func _init(manager: Node) -> void:
	rage = manager
	layer = 4
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_root = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.04, 0.09, 0.96)
	sb.border_color = Color(1.0, 0.6, 0.2)
	sb.border_width_right = 1
	_root.add_theme_stylebox_override("panel", sb)
	add_child(_root)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 1)
	scroll.add_child(col)
	col.add_child(_text("RAGE LAB   F2 close", 7, Color(1.0, 0.6, 0.2)))

	col.add_child(_text("JUMP TO", 6, Color(1.0, 0.8, 0.5)))
	_jumps = VBoxContainer.new()
	_jumps.add_theme_constant_override("separation", 0)
	col.add_child(_jumps)

	col.add_child(_text("LIVE", 6, Color(1.0, 0.8, 0.5)))
	col.add_child(_check("sticky landing", RageLab.stick_landing, func(v: bool):
		RageLab.stick_landing = v
		rage.lab_apply_live()))
	col.add_child(_check("unlimited flings", RageLab.infinite, func(v: bool): RageLab.infinite = v))
	var wind := OptionButton.new()
	wind.add_theme_font_size_override("font_size", 6)
	for item in [["wind: cycle", RageLab.WIND_CYCLE_ON], ["wind: calm", 0], ["wind: light >", 1], ["wind: strong >", 2], ["wind: light <", -1], ["wind: strong <", -2]]:
		wind.add_item(item[0], item[1] + 10)
	wind.select(wind.get_item_index(RageLab.wind_freeze + 10))
	wind.item_selected.connect(func(i: int): RageLab.wind_freeze = wind.get_item_id(i) - 10)
	col.add_child(wind)

	col.add_child(_text("BUILD", 6, Color(1.0, 0.8, 0.5)))
	for s in RageTower.SECTIONS.size():
		var c := CheckBox.new()
		c.text = "%d %s" % [s + 1, RageTower.SECTIONS[s].name]
		c.button_pressed = RageLab.sections.has(RageTower.SECTIONS[s].name)
		c.add_theme_font_size_override("font_size", 6)
		col.add_child(c)
		_checks.append(c)
	col.add_child(_text("(none ticked = the whole tower)", 5, Color(1, 1, 1, 0.6)))
	var row := HBoxContainer.new()
	col.add_child(row)
	row.add_child(_text("layout", 6))
	_seed = SpinBox.new()
	_seed.min_value = 0
	_seed.max_value = 999999999
	_seed.value = RageLab.tower_seed
	_seed.get_line_edit().add_theme_font_size_override("font_size", 6)
	_seed.custom_minimum_size.x = 60
	row.add_child(_seed)
	var row2 := HBoxContainer.new()
	col.add_child(row2)
	row2.add_child(_button("official", func(): _seed.value = RageTower.TOWER_SEED))
	row2.add_child(_button("random", func(): _seed.value = randi() % 100000))
	col.add_child(_text("overrides  Name:key=value;...", 5, Color(1, 1, 1, 0.6)))
	_overrides = LineEdit.new()
	_overrides.text = RageLab.overrides_text
	_overrides.placeholder_text = "The Wind Shaft:wind_gaps=0.5"
	_overrides.add_theme_font_size_override("font_size", 6)
	col.add_child(_overrides)
	col.add_child(_button("REBUILD", _rebuild))
	_status = _text("", 5, Color(1, 0.45, 0.45))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	col.add_child(_status)

	col.add_child(_text("THIS SECTION", 6, Color(1.0, 0.8, 0.5)))
	_stats = _text("", 6)
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD
	col.add_child(_stats)
	col.add_child(_button("open playtest logs", func(): OS.shell_open(ProjectSettings.globalize_path("user://tower_lab_logs"))))
	col.add_child(_button("back to menu", func():
		close()
		rage.lab_to_menu()))
	_fill_jumps()
	get_viewport().size_changed.connect(_layout)
	_layout()
	_root.visible = false


func _layout() -> void:
	var view := get_viewport().get_visible_rect().size
	var w := floorf((view.x - RageHud.SHAFT_VIEW_W) * 0.5) if view.x >= RageHud.WIDE_MIN_W else view.x * 0.75
	_root.position = Vector2.ZERO
	_root.size = Vector2(maxf(w, 110.0), view.y)


# F2 opens and closes the panel. Handled HERE: while it is open the climb (and RageManager) is paused.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		toggle()
		get_viewport().set_input_as_handled()


func is_open() -> bool:
	return _root != null and _root.visible


func toggle() -> void:
	if is_open():
		close()
	else:
		_root.visible = true
		rage.get_tree().paused = true
		_refresh_stats()


func close() -> void:
	_root.visible = false
	rage.get_tree().paused = false


func _process(delta: float) -> void:
	if not is_open():
		return
	_stats_t -= delta
	if _stats_t <= 0.0:
		_stats_t = 0.25
		_refresh_stats()


func _refresh_stats() -> void:
	_stats.text = rage.lab_stats_text()


func _fill_jumps() -> void:
	for s in rage.lab_built_sections():
		var b := _button("%d %s" % [s + 1, RageTower.SECTIONS[s].name], func():
			close()
			rage.lab_jump(s))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_jumps.add_child(b)


func _rebuild() -> void:
	var names: Array = []
	for s in _checks.size():
		if _checks[s].button_pressed:
			names.append(RageTower.SECTIONS[s].name)
	var err := RageLab.parse_overrides(_overrides.text)
	if err != "":
		_status.text = err
		return
	RageLab.sections = names
	RageLab.tower_seed = int(_seed.value)
	RageLab.save_setup()
	close()
	rage.lab_rebuild()


func _text(t: String, size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(t: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", 6)
	b.pressed.connect(action)
	return b


func _check(t: String, on: bool, action: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = t
	c.button_pressed = on
	c.add_theme_font_size_override("font_size", 6)
	c.toggled.connect(action)
	return c
