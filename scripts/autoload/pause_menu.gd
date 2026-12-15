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


## The menu's layout is a scene (scenes/ui/pause_menu.tscn): pages, buttons, sizes and texts are
## edited there. The code here only wires it up, and builds what comes from data (the settings
## rows, from SettingDefs; the online players page).
const SCENE := preload("res://scenes/ui/pause_menu.tscn")


## A named part of the menu scene (its unique name, %Name in the scene).
func part(n: String) -> Node:
	return _root.get_node("%" + n)


func _build() -> void:
	_root = SCENE.instantiate()
	add_child(_root)
	_dim = part("Dim")
	_main = part("Main")
	_resume = part("Resume")
	_resume.pressed.connect(func() -> void: set_open(false))
	(part("Restart") as Button).pressed.connect(_restart)
	_players_button = part("OnlinePlayers")
	_players_button.pressed.connect(func() -> void: show_page(3))
	(part("Codex") as Button).pressed.connect(_open_codex)
	(part("Lab") as Button).pressed.connect(_open_lab)
	(part("Settings") as Button).pressed.connect(func() -> void: show_settings(true))
	_rec_button = part("Recordings")   # (shown while recording is on: show_page)
	_rec_button.pressed.connect(func() -> void: OS.shell_open(Telemetry.folder()))
	(part("MainMenu") as Button).pressed.connect(_to_menu)
	(part("Quit") as Button).pressed.connect(func() -> void: get_tree().quit())
	_hint = part("Hint")
	_build_tabs()
	_build_loadout()
	_build_settings()
	_players = (load("res://scenes/ui/net/online_players.tscn") as PackedScene).instantiate()
	_players.visible = false
	part("Pages").add_child(_players)
	_players.back.pressed.connect(func() -> void: show_page(0))
	_stamp = part("Stamp")
	_stamp.text = Telemetry.build_id()   # which build, for bug reports


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


## Hints in the words of whatever you're holding.
func _keys(kb: String, pad: String) -> String:
	return pad if Pad.using_pad else kb


func _tint(a: float) -> void:
	(_dim.material as ShaderMaterial).set_shader_parameter("tint", Color(0.08, 0.04, 0.14, a))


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


func _build_tabs() -> void:
	_tabs = part("Tabs")
	_tab_prev = part("TabPrev")
	_tab_next = part("TabNext")
	for i in PAGES.size():   # (tabs flip with L1 / R1 or Q / E too)
		var b: Button = part("Tab" + String(PAGES[i]).capitalize())
		b.pressed.connect(func() -> void: show_page(i))
		_tab_buttons.append(b)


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
func _build_loadout() -> void:
	_loadout_box = part("Loadout")
	_why = part("Why")
	_carry_part = part("Carry")
	for b: Button in part("Slots").get_children():   # (one per Loadout.MAX_SLOTS)
		var i := _carry_buttons.size()
		b.pressed.connect(func() -> void: _cycle_carry(i))
		_carry_buttons.append(b)
	_items_part = part("Items")
	_throw_button = part("Throw")
	_throw_button.pressed.connect(func() -> void: _cycle_item(Item.THROW))
	_use_button = part("Use")
	_use_button.pressed.connect(func() -> void: _cycle_item(Item.USE))
	# The controller's wheel (carrying everything): one button per Pad.SLOTS, up then clockwise.
	_wheel_part = part("Wheel")
	for b in part("Ring").get_children():
		if b is Button:
			var i := _slot_buttons.size()
			(b as Button).pressed.connect(func() -> void: _cycle_slot(i))
			_slot_buttons.append(b)
	(part("WheelMid") as Label).text = "hold %s" % Pad.button_for("pad_swap")
	_belts = part("Belts")
	(part("LoadoutBack") as Button).pressed.connect(func() -> void: show_page(0))
	_wheel_reset = part("DefaultWheel")
	_wheel_reset.pressed.connect(func() -> void:
		Settings.set_wheel([])
		_refresh_loadout())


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
	var ids: Array[StringName] = []   # (no player yet: no slots to show)
	if lo != null:
		ids = lo.slot_ids()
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


func _build_settings() -> void:
	_settings_box = part("SettingsPage")
	# The rows scroll (a focused row scrolls itself into view, so a controller never loses its place).
	_list = part("List")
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
	_set_hint = part("SetHint")   # what the focused row does
	(part("SettingsBack") as Button).pressed.connect(func() -> void: show_settings(false))
	(part("Defaults") as Button).pressed.connect(func() -> void:
		Settings.reset()
		_refresh_settings())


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
