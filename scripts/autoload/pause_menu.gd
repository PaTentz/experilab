extends CanvasLayer
## Esc pause menu: Resume / Restart / Online players (online) / Codex / Lab / Settings / Recordings / Quit. Esc again (or Resume) carries on.
## Esc belongs to the Lab or the console while one of those is open.

signal opened
signal closed

var is_open := false

var _root: Control
var _resume: Button
var _main: VBoxContainer
var _settings_box: VBoxContainer
var _rows := {}   ## setting -> [control, value label or null]
var _tabs: HBoxContainer
var _tab_buttons: Array[Button] = []
var _page := 0               ## 0 game, 1 loadout, 2 settings, 3 players (online)
var _players: OnlinePlayers  ## the PLAYERS page
var _players_button: Button
var _rec_button: Button
var _loadout_box: VBoxContainer
var _slot_buttons: Array[Button] = []
var _carry_buttons: Array[Button] = []   ## your loadout's slots (LOADOUT page)
var _carry_part: VBoxContainer
var _items_part: VBoxContainer
var _wheel_part: VBoxContainer
var _wheel_reset: Button
var _throw_button: Button
var _use_button: Button
var _why: Label
var _belts: Label
var _pad_map: ControllerMap
var _list: VBoxContainer       ## the settings rows (inside a scroll)
var _tab_prev: Label
var _tab_next: Label
const PAGES := ["GAME", "LOADOUT", "SETTINGS", "PLAYERS"]


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


const MENU := "res://scenes/ui/main_menu.tscn"

var _from_menu := false   ## settings opened from the main menu: Back closes the overlay
var _dim: ColorRect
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
	if is_open and not (Lab.is_open or Lab._console_open or Codex.is_open) and _tab_input(event):
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("ui_cancel"):
		return
	if event is InputEventJoypadButton and not is_open:
		return   # a controller pauses with Options (Pad); its Circle / B is a game button, only "back" in menus
	if in_menu() and not is_open:
		return   # nothing to pause on the menu
	if Lab.is_open or Lab._console_open:
		return
	if is_open and _page != 0:   # Esc / Circle on another page goes back to the first, not out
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
	Net.set_paused(open)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open or in_menu() else Input.MOUSE_MODE_CAPTURED
	if open:
		_hint.text = _keys("Esc to resume  ·  Q / E tabs  ·  F1 lab", "%s to resume  ·  %s / %s tabs  ·  %s goes back" % [Pad.button_for("pad_pause"), "L1" if Pad.is_playstation() else "LB", "R1" if Pad.is_playstation() else "RB", "Circle" if Pad.is_playstation() else "B"])
		show_settings(false)
		_resume.grab_focus()
		opened.emit()
	else:
		var lo := _local_loadout()   # (the rack's say ends with the menu)
		if lo != null:
			lo.at_rack = false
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
	var outer := VBoxContainer.new()   # the tab strip over whichever page shows
	outer.add_theme_constant_override("separation", 14)
	center.add_child(outer)
	_tabs = _build_tabs()
	outer.add_child(_tabs)
	outer.add_child(box)
	_main = box
	box.add_child(UiStyle.title("PAUSED", 56))
	box.add_child(_spacer(6))
	_resume = _button(box, "Resume", func() -> void: set_open(false))
	_button(box, "Restart run", _restart)
	_players_button = _button(box, "Online players", func() -> void: show_page(3))
	_players_button.tooltip_text = "who's here: invite them to your party"
	_button(box, "Codex", _open_codex).tooltip_text = "every enemy and boss: what it does and how to beat it"
	_button(box, "Lab", _open_lab).tooltip_text = "every tuning knob in the game"
	_button(box, "Settings", func() -> void: show_settings(true))
	_rec_button = _button(box, "Recordings folder", func() -> void: OS.shell_open(Telemetry.folder()))   # (shown while recording is on: show_page)
	_rec_button.tooltip_text = "every run is recorded here: zip the newest files and send them over"
	_button(box, "Main menu", _to_menu)
	_button(box, "Quit game", func() -> void: get_tree().quit())
	box.add_child(_spacer(2))
	_hint = UiStyle.line("", 13)
	box.add_child(_hint)
	_build_loadout(outer)
	_build_settings(outer)
	_players = OnlinePlayers.new()
	_players.visible = false
	_players.back.pressed.connect(func() -> void: show_page(0))
	outer.add_child(_players)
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
	show_page(2 if on else 0)


## Flip to a page (0 game, 1 loadout, 2 settings, 3 players: online only). The tab strip shows
## which; from the main menu only Settings exists, so the strip hides there.
func show_page(i: int) -> void:
	_page = clampi(i, 0, _page_count() - 1)
	_main.visible = _page == 0
	_loadout_box.visible = _page == 1
	_settings_box.visible = _page == 2
	_players.visible = _page == 3
	_players_button.visible = Net.online()
	_rec_button.visible = Telemetry.enabled
	_stamp.visible = _page == 0   # the settings footer sits there
	_tabs.visible = not _from_menu
	for t in _tab_buttons.size():
		var b := _tab_buttons[t]
		b.visible = t < _page_count()
		b.add_theme_color_override("font_color", UiStyle.GOLD if t == _page else Color(1, 1, 1, 0.55))
		b.add_theme_color_override("font_hover_color", UiStyle.GOLD if t == _page else Color(1, 1, 1, 0.85))
	match _page:
		0:
			_resume.grab_focus()
		1:
			_refresh_loadout()
			_loadout_focus().grab_focus()
		2:
			_refresh_settings()
			var first: Control = _rows["stick_sensitivity" if Pad.using_pad else "mouse_sensitivity"][0]
			first.grab_focus()
			_set_hint.text = hint_of("stick_sensitivity" if Pad.using_pad else "mouse_sensitivity")
		3:
			_players.refresh()
			_players.back.grab_focus()


## The pages there are now: PLAYERS only while online.
func _page_count() -> int:
	return PAGES.size() if Net.online() else PAGES.size() - 1


func _build_tabs() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	_tab_prev = UiStyle.line("", 13, Color(1, 1, 1, 0.45))
	row.add_child(_tab_prev)
	for i in PAGES.size():
		var b := Button.new()
		b.text = PAGES[i]
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE   # tabs flip with L1 / R1 (or Q / E), or a click
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(func() -> void: show_page(i))
		row.add_child(b)
		_tab_buttons.append(b)
	_tab_next = UiStyle.line("", 13, Color(1, 1, 1, 0.45))
	row.add_child(_tab_next)
	return row


## L1 / R1 on a controller, Q / E on the keyboard: the next tab over.
func _tab_input(event: InputEvent) -> bool:
	var step := 0
	var jb := event as InputEventJoypadButton
	if jb != null and jb.pressed:
		if jb.button_index == JOY_BUTTON_LEFT_SHOULDER:
			step = -1
		elif jb.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			step = 1
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo:
		if k.physical_keycode == KEY_Q:
			step = -1
		elif k.physical_keycode == KEY_E:
			step = 1
	if step == 0 or _from_menu:
		return false
	show_page(posmod(_page + step, _page_count()))
	return true


# ---------------------------------------------------------------- loadout page

## Carrying a loadout (Lab "Carrying"): your slots, keys 1, 2, 3... (press one: the next weapon
## you could carry goes in, then empty; a weapon already in another slot trades places), and
## with items set in your loadout, your throwable and consumable. Carrying everything: the
## controller's weapon wheel arrangement (8 slots, up then clockwise). Where you can change it
## is the Lab's rule (outside fights, at a rack...); the page says when you can't.
func _build_loadout(parent: Control) -> void:
	_loadout_box = VBoxContainer.new()
	_loadout_box.add_theme_constant_override("separation", 8)
	_loadout_box.custom_minimum_size = Vector2(560, 0)
	_loadout_box.visible = false
	parent.add_child(_loadout_box)
	_loadout_box.add_child(UiStyle.title("LOADOUT", 34))
	_why = UiStyle.line("", 14, UiStyle.DANGER)
	_why.custom_minimum_size = Vector2(560, 0)
	_loadout_box.add_child(_why)
	# Your slots.
	_carry_part = VBoxContainer.new()
	_carry_part.add_theme_constant_override("separation", 8)
	_loadout_box.add_child(_carry_part)
	_carry_part.add_child(UiStyle.line("WEAPONS  ·  press a slot to change what's in it", 13, Color(UiStyle.GOLD, 0.85)))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_carry_part.add_child(grid)
	for i in Loadout.MAX_SLOTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(134, 40)
		b.pressed.connect(func() -> void: _cycle_carry(i))
		grid.add_child(b)
		_carry_buttons.append(b)
	_items_part = VBoxContainer.new()
	_items_part.add_theme_constant_override("separation", 8)
	_carry_part.add_child(_items_part)
	_items_part.add_child(UiStyle.line("ITEMS  ·  press to change", 13, Color(UiStyle.GOLD, 0.85)))
	var items_row := HBoxContainer.new()
	items_row.add_theme_constant_override("separation", 8)
	_items_part.add_child(items_row)
	_throw_button = _button(items_row, "", func() -> void: _cycle_item(Item.THROW))
	_throw_button.custom_minimum_size = Vector2(276, 40)
	_use_button = _button(items_row, "", func() -> void: _cycle_item(Item.USE))
	_use_button.custom_minimum_size = Vector2(276, 40)
	# The controller's wheel (carrying everything).
	_wheel_part = VBoxContainer.new()
	_wheel_part.add_theme_constant_override("separation", 8)
	_loadout_box.add_child(_wheel_part)
	_wheel_part.add_child(UiStyle.line("WEAPON WHEEL  ·  press a slot to change what's in it", 13, Color(UiStyle.GOLD, 0.85)))
	var ring := Control.new()
	ring.custom_minimum_size = Vector2(560, 300)
	_wheel_part.add_child(ring)
	for i in Pad.SLOTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(130, 36)
		b.size = b.custom_minimum_size
		var dir := Vector2(sin(TAU * i / Pad.SLOTS), -cos(TAU * i / Pad.SLOTS))
		b.position = Vector2(280, 150) + dir * Vector2(190, 118) - b.size * 0.5
		b.pressed.connect(func() -> void: _cycle_slot(i))
		ring.add_child(b)
		_slot_buttons.append(b)
	var mid := UiStyle.line("hold %s" % Pad.button_for("pad_swap"), 14, Color(1, 1, 1, 0.4))
	mid.position = Vector2(220, 140)
	mid.custom_minimum_size = Vector2(120, 0)
	ring.add_child(mid)
	_belts = UiStyle.line("", 14, Color(1, 1, 1, 0.75))
	_belts.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_belts.custom_minimum_size = Vector2(560, 0)
	_loadout_box.add_child(_belts)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_loadout_box.add_child(row)
	var back := _button(row, "Back", func() -> void: show_page(0))
	back.custom_minimum_size = Vector2(200, 36)
	_wheel_reset = _button(row, "Default wheel", func() -> void:
		Settings.set_wheel([])
		_refresh_loadout())
	_wheel_reset.custom_minimum_size = Vector2(200, 36)


## The LOADOUT page straight away (a loadout rack, the death screen's L).
func open_loadout(at_rack := false) -> void:
	set_open(true)
	var p := Players.local()
	if p != null and p.loadout != null:
		p.loadout.at_rack = at_rack
	show_page(1)


func _local_loadout() -> Loadout:
	var p := Players.local()
	return p.loadout if p != null else null


func _cycle_carry(i: int) -> void:
	var lo := _local_loadout()
	if lo != null and lo.can_change():
		lo.cycle_slot(i)
	_refresh_loadout()


func _cycle_item(kind: StringName) -> void:
	var lo := _local_loadout()
	if lo != null and lo.can_change():
		lo.cycle_item(kind)
	_refresh_loadout()


## The first button of whichever part shows (a controller's focus).
func _loadout_focus() -> Control:
	if _carry_part.visible and _carry_buttons[0].visible:
		return _carry_buttons[0]
	if _items_part.visible:
		return _throw_button if _throw_button.visible else _use_button
	return _slot_buttons[0]


## Put the next weapon you carry (after the one there now; then empty) into slot `i` of the
## first page. The weapon leaves its old slot, and what was here takes that place.
func _cycle_slot(i: int) -> void:
	var player := Players.local()
	if player == null:
		return
	var owned: Array = player.arsenal.loadout()
	var slots: Array = Pad.wheel_slots()
	var now: int = slots[i]
	var options: Array = owned.duplicate()
	options.append(-1)
	var next: int = options[(options.find(now) + 1) % options.size()]
	var was := slots.find(next) if next >= 0 else -1
	slots[i] = next
	if was >= 0 and was != i:
		slots[was] = now
	Settings.set_wheel(slots)
	_refresh_loadout()


func _refresh_loadout() -> void:
	var player := Players.local()
	var lo: Loadout = player.loadout if player != null else null
	var carrying := lo != null and lo.carry == Loadout.Carry.LOADOUT
	var set_items := lo != null and lo.items == Loadout.ItemsMode.SET
	_carry_part.visible = carrying or set_items
	_wheel_part.visible = not carrying
	_wheel_reset.visible = not carrying
	var why := lo.why_not() if lo != null else ""
	_why.text = why
	_why.visible = why != "" and _carry_part.visible
	if lo != null and not carrying and why == "":   # (nothing to pick: say so, and where to change that)
		_why.text = "you carry every weapon  ·  Lab > Carrying > carry: a loadout, to pick your own"
		_why.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
		_why.visible = true
	elif lo != null and lo.at_rack and why == "":
		_why.text = "at a loadout rack"
		_why.add_theme_color_override("font_color", Color(UiStyle.GOLD, 0.9))
		_why.visible = true
	else:
		_why.add_theme_color_override("font_color", UiStyle.DANGER)
	var ids := lo.slot_ids() if lo != null else [] as Array[StringName]
	for i in _carry_buttons.size():
		var b := _carry_buttons[i]
		b.visible = carrying and i < ids.size()
		if b.visible:
			var d := Weapons.def(Weapons.slot_of(ids[i]))
			b.text = "%d   %s" % [i + 1, d.title if d != null else "-"]
			b.disabled = why != ""
	_items_part.visible = set_items
	if set_items:
		var t := player.items.get_item(lo.throwable) if lo.throwable != &"" else null
		var u := player.items.get_item(lo.consumable) if lo.consumable != &"" else null
		_throw_button.text = "throw (G):  %s" % (t.title if t != null else "none")
		_use_button.text = "use (X):  %s" % (u.title if u != null else "none")
		_throw_button.disabled = why != ""
		_use_button.disabled = why != ""
		# (no throwable exists yet: G is free since the fire bow replaced the explosive; the button
		# comes back with the first one)
		_throw_button.visible = player.items.all().any(func(it: Item) -> bool: return it.belt == Item.THROW)
	for i in _slot_buttons.size():
		var w: int = Pad.wheel_weapon(i) if player != null else -1
		_slot_buttons[i].text = Weapons.title_of(w) if Weapons.def(w) != null else "—"
	var thr := ""   # (no throwables yet: their line stays hidden)
	var items := "none"
	if player != null:
		var belts: Items = player.items
		if belts != null:
			if not belts.belt(Item.THROW).is_empty():
				thr = " → ".join(belts.belt(Item.THROW).map(func(it: Item) -> String: return it.title))
			if not belts.belt(Item.USE).is_empty():
				items = " → ".join(belts.belt(Item.USE).map(func(it: Item) -> String: return "%s ×%d" % [it.title, int(it.charges)]))
	_belts.visible = not set_items
	var thr_line := ("THROWABLES  (%s cycles · %s throws):  %s\n" % ["D-pad left / right" if Pad.using_pad else "T",
		Pad.button_for("throw") if Pad.using_pad else "G", thr]) if thr != "" else ""
	_belts.text = thr_line + "CONSUMABLES  (%s cycles · hold %s to use):  %s" % [
		"D-pad up / down" if Pad.using_pad else "Z", Pad.button_for("pad_use") if Pad.using_pad else "X", items]


func _build_settings(parent: Control) -> void:
	_settings_box = VBoxContainer.new()
	_settings_box.add_theme_constant_override("separation", 4)
	_settings_box.custom_minimum_size = Vector2(560, 0)
	_settings_box.visible = false
	parent.add_child(_settings_box)
	_settings_box.add_child(UiStyle.title("SETTINGS", 34))
	# The rows scroll (the controller picture made the page taller than a small screen); a focused
	# row scrolls itself into view, so a controller never loses its place.
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(580, 450)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_settings_box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.custom_minimum_size = Vector2(560, 0)
	scroll.add_child(_list)
	# Every setting's row, from its SettingDef (in SettingDefs.LIST order, a heading per section).
	var heading := ""
	for d in SettingDefs.LIST:
		if d.section != heading:
			heading = d.section
			_header(heading)
		match d.kind:
			SettingDef.Kind.SWITCH:
				_check_row(d)
			SettingDef.Kind.CHOICE:
				_option_row(d)
			_:
				_slider_row(d)
		if d.id == "controller_layout":   # (the picture of the layout in use, under its row)
			_pad_map = ControllerMap.new()
			_list.add_child(_pad_map)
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
	_settings_box.add_child(UiStyle.line("saved on this computer", 12, Color(1, 1, 1, 0.4)))


## What a setting does (its SettingDef's hint), shown under the list while it's focused or hovered.
static func hint_of(id: String) -> String:
	var d := SettingDefs.by_id(id)
	return d.hint if d != null else ""


func _header(text: String) -> void:
	_list.add_child(_spacer(4))
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(UiStyle.GOLD, 0.85))
	_list.add_child(l)


func _row(label: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_list.add_child(row)
	var l := Label.new()
	l.text = "   " + label
	l.custom_minimum_size = Vector2(230, 0)
	l.add_theme_font_size_override("font_size", 16)
	row.add_child(l)
	return row


## Focus or hover a row's control: the hint line explains it.
func _explain(c: Control, key: String) -> void:
	var show := func() -> void: _set_hint.text = hint_of(key)
	c.focus_entered.connect(show)
	c.mouse_entered.connect(show)


func _slider_row(d: SettingDef) -> void:
	var row := _row(d.label)
	var s := HSlider.new()
	s.min_value = d.min_value
	s.max_value = d.max_value
	s.step = d.step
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
		v.text = d.text_of(x)
		Settings.set_value(d.id, x))
	_explain(s, d.id)
	_rows[d.id] = [s, v, d]


func _check_row(d: SettingDef) -> void:
	var row := _row(d.label)
	var c := CheckButton.new()
	c.toggled.connect(func(on: bool) -> void: Settings.set_value(d.id, on))
	row.add_child(c)
	_explain(c, d.id)
	_rows[d.id] = [c, null, d]


func _option_row(d: SettingDef) -> void:
	var row := _row(d.label)
	var o := OptionButton.new()
	for t: String in d.choices:
		o.add_item(t)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.item_selected.connect(func(i: int) -> void:
		Settings.set_value(d.id, i)
		_refresh_pad_map())
	row.add_child(o)
	_explain(o, d.id)
	_rows[d.id] = [o, null, d]


## Show the values in use without writing them back (a choice nobody picked: the Lab's).
func _refresh_settings() -> void:
	for key: String in _rows:
		var r: Array = _rows[key]
		var val: Variant = Settings.get_value(key)
		if r[0] is HSlider:
			(r[0] as HSlider).set_value_no_signal(float(val))
			(r[1] as Label).text = (r[2] as SettingDef).text_of(float(val))
		elif r[0] is OptionButton:
			(r[0] as OptionButton).select(int(val))
		else:
			(r[0] as CheckButton).set_pressed_no_signal(bool(val))
	_refresh_pad_map()


## The controller picture shows the layout in use.
func _refresh_pad_map() -> void:
	if _pad_map != null:
		_pad_map.which = Pad.layout
