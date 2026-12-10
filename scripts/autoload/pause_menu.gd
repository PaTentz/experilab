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
var _loadout_box: VBoxContainer
var _slot_buttons: Array[Button] = []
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
	if Telemetry.enabled:
		var rec := _button(box, "Recordings folder", func() -> void: OS.shell_open(Telemetry.folder()))
		rec.tooltip_text = "every run is recorded here: zip the newest files and send them over"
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
			_slot_buttons[0].grab_focus()
		2:
			_refresh_settings()
			var first: Control = _rows["stick_sensitivity" if Pad.using_pad else "mouse_sensitivity"][0]
			first.grab_focus()
			_set_hint.text = SETTING_HINTS.get("stick_sensitivity" if Pad.using_pad else "mouse_sensitivity", "")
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

## Arrange the weapon wheel (8 slots, laid out as it opens: up, then clockwise). Press a slot
## to put the next weapon you carry there (it swaps with wherever that weapon was). Below:
## what the D-pad cycles (throwables, consumables), in order.
func _build_loadout(parent: Control) -> void:
	_loadout_box = VBoxContainer.new()
	_loadout_box.add_theme_constant_override("separation", 8)
	_loadout_box.custom_minimum_size = Vector2(560, 0)
	_loadout_box.visible = false
	parent.add_child(_loadout_box)
	_loadout_box.add_child(UiStyle.title("LOADOUT", 34))
	_loadout_box.add_child(UiStyle.line("WEAPON WHEEL  ·  press a slot to change what's in it", 13, Color(UiStyle.GOLD, 0.85)))
	var ring := Control.new()
	ring.custom_minimum_size = Vector2(560, 300)
	_loadout_box.add_child(ring)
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
	var reset := _button(row, "Default wheel", func() -> void:
		Settings.set_wheel([])
		_refresh_loadout())
	reset.custom_minimum_size = Vector2(200, 36)


## Put the next weapon you carry (after the one there now; then empty) into slot `i` of the
## first page. The weapon leaves its old slot, and what was here takes that place.
func _cycle_slot(i: int) -> void:
	var player := Players.local()
	if player == null:
		return
	var owned: Array = player.gun.loadout()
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
	for i in _slot_buttons.size():
		var w: int = Pad.wheel_weapon(i) if player != null else -1
		_slot_buttons[i].text = Weapons.title_of(w) if Weapons.def(w) != null else "—"
	var thr := "none yet"
	var items := "none"
	if player != null:
		var belts: Items = player.items
		if belts != null:
			if not belts.belt(Item.THROW).is_empty():
				thr = " → ".join(belts.belt(Item.THROW).map(func(it: Item) -> String: return it.title))
			if not belts.belt(Item.USE).is_empty():
				items = " → ".join(belts.belt(Item.USE).map(func(it: Item) -> String: return "%s ×%d" % [it.title, int(it.charges)]))
	_belts.text = "THROWABLES  (%s cycles · %s throws):  %s\nCONSUMABLES  (%s cycles · hold %s to use):  %s" % [
		"D-pad left / right" if Pad.using_pad else "T", Pad.button_for("throw") if Pad.using_pad else "G", thr,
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
	_header("MOUSE")
	_slider_row("sensitivity", "mouse_sensitivity", func(v: float) -> String: return "%.2fx" % v)
	_slider_row("aiming sensitivity", "ads_sensitivity", func(v: float) -> String: return "%.2fx" % v)
	_check_row("invert up / down", "invert_y")
	_header("CONTROLLER")
	_slider_row("sensitivity", "stick_sensitivity", func(v: float) -> String: return "%.2fx" % v)
	_check_row("invert up / down", "invert_stick")
	_slider_row("aim assist", "aim_assist", func(v: float) -> String: return "%d%%" % roundi(v * 100.0))
	_option_row("layout", "controller_layout", Pad.LAYOUTS, func(i: int) -> void:
		Pad.layout = i   # (a player who never picked follows the Lab; picking pins it)
		if _pad_map != null:
			_pad_map.which = i)
	_pad_map = ControllerMap.new()
	_list.add_child(_pad_map)
	_header("SCREEN")
	_check_row("fullscreen", "fullscreen")
	_slider_row("field of view", "field_of_view", func(v: float) -> String: return "%d°" % roundi(v))
	_option_row("sky detail", "sky_detail", ["plain", "light", "full"], func(i: int) -> void: Skies.detail = i)
	_check_row("attack warnings", "attack_warnings")
	_check_row("always show the HUD", "hud_always_show")
	_check_row("crosshair ring", "crosshair_ring")
	_header("SOUND")
	_check_row("sound", "sound")
	_slider_row("volume", "volume", func(v: float) -> String: return "%d%%" % roundi(v * 100.0))
	_slider_row("music", "music_volume", func(v: float) -> String: return "%d%%" % roundi(v * 100.0))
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


## What each setting does (shown under the list while it's focused or hovered).
const SETTING_HINTS := {
	"mouse_sensitivity": "how fast the mouse turns the view.",
	"ads_sensitivity": "turn speed while aiming down sights, on top of mouse sensitivity. lower = steadier.",
	"invert_y": "moving the mouse up looks down.",
	"stick_sensitivity": "how fast the right stick turns the view (holding it sideways still speeds up).",
	"invert_stick": "pushing the stick up looks down.",
	"aim_assist": "how strongly the stick's aim is helped onto enemies (controller only). 0% = off.",
	"controller_layout": "which button does what on a controller: the picture shows the layout you pick.",
	"fullscreen": "fill the whole screen.",
	"field_of_view": "how much you see. higher feels faster but stretches the edges.",
	"sky_detail": "how much of the sky is drawn. full: everything. light: no moving marble or clouds. plain: colours and the moon only. lower = a little faster.",
	"attack_warnings": "in fights, a glow at the screen edge and a small arrow near the crosshair when something you can't see is about to hit you. off: you go by sound.",
	"hud_always_show": "everything on the HUD stays shown. off: the weapon list, a full magazine, coins and kills show when they change, then fade.",
	"crosshair_ring": "your health (left) and dash charges (right) as a thin ring round the crosshair, shown for a moment when they change. low health stays.",
	"sound": "all game sound on or off.",
	"volume": "overall volume.",
	"music_volume": "how loud the music is, on top of the overall volume. 0% = no music.",
}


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
		elif r[0] is OptionButton:   # the layout in use (the Lab's, until you pick one here)
			(r[0] as OptionButton).select(Pad.layout)
			if _pad_map != null:
				_pad_map.which = Pad.layout
		else:
			(r[0] as CheckButton).set_pressed_no_signal(bool(val))



## `apply`: what picking an option does right away, besides saving it (gets the index).
func _option_row(label: String, key: String, options: Array, apply := Callable()) -> void:
	var row := _row(label)
	var o := OptionButton.new()
	for t: String in options:
		o.add_item(t)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.item_selected.connect(func(i: int) -> void:
		Settings.set_value(key, i)
		if apply.is_valid():
			apply.call(i))
	row.add_child(o)
	_explain(o, key)
	_rows[key] = [o, null, null]
