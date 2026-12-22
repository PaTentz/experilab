extends CanvasLayer
## The pause menu (Esc). This is the menu around its pages: opening and closing, the tabs, the GAME page's buttons. The other
## pages have a script each: LoadoutPage, SettingsPage, OnlinePlayers (only online). The main menu's Settings button opens
## its SETTINGS page alone.
## The layout is a scene (scenes/ui/pause_menu.tscn): sizes and texts are edited there.
## Esc belongs to the Lab or the console while one of those is open.

signal opened
signal closed

enum Page { GAME, LOADOUT, SETTINGS, PLAYERS }
const PAGES := ["GAME", "LOADOUT", "SETTINGS", "PLAYERS"]   ## a tab each ("TabGame"... in the scene)

# (Loaded as the menu is built, not preloaded: their scripts name autoloads that come after this one.)
const SCENE := "res://scenes/ui/pause_menu.tscn"
const PLAYERS_SCENE := "res://scenes/ui/net/online_players.tscn"

var is_open := false
var loadout: LoadoutPage
var settings: SettingsPage

var _root: Control
var _dim: ColorRect          ## the game behind it, dark and blurred
var _tabs: HBoxContainer
var _tab_buttons: Array[Button] = []
var _main: VBoxContainer     ## the GAME page
var _resume: Button
var _back: Button            ## out of a fight, back to VERTIGO (there only in a fight)
var _players: OnlinePlayers  ## the PLAYERS page
var _players_button: Button
var _rec_button: Button
var _hint: Label
var _stamp: Label
var _page: int = Page.GAME
var _from_menu := false      ## settings opened from the main menu: Back closes the overlay


func _ready() -> void:
	layer = UiLayers.MENU
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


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
	GameFlow.to_menu()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and not (Screens.lab_up() or Codex.is_open) and _tab_input(event):
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("ui_cancel"):
		return
	if event is InputEventJoypadButton and not is_open:
		return   # a controller pauses with Options (Pad); its Circle / B is a game button, only "back" in menus
	if in_menu() and not is_open:
		return   # nothing to pause on the menu
	if Screens.lab_up():
		return
	if is_open and _page != Page.GAME:   # Esc / Circle on another page goes back to the first, not out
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
	Screens.settle()
	if open:
		_hint.text = _keys("Esc to resume  ·  Q / E tabs  ·  %s lab" % Keys.name_of("lab_toggle", false, false), "%s to resume  ·  %s / %s tabs  ·  %s goes back" % [Pad.button_for("pad_pause"), "L1" if Pad.is_playstation() else "LB", "R1" if Pad.is_playstation() else "RB", "Circle" if Pad.is_playstation() else "B"])
		show_settings(false)
		_resume.grab_focus()
		opened.emit()
	else:
		var lo := LoadoutPage.yours()   # (the rack's say ends with the menu)
		if lo != null:
			lo.at_rack = false
		closed.emit()


## A named part of the menu scene (its unique name, %Name in the scene).
func part(n: String) -> Node:
	return _root.get_node("%" + n)


func _build() -> void:
	_root = (BackgroundReader.here(SCENE) as PackedScene).instantiate()
	add_child(_root)
	_dim = part("Dim")
	_main = part("Main")
	_resume = part("Resume")
	_resume.pressed.connect(func() -> void: set_open(false))
	(part("Restart") as Button).pressed.connect(_restart)
	_back = part("BackToVertigo")
	_back.pressed.connect(_back_to_vertigo)
	_players_button = part("OnlinePlayers")
	_players_button.pressed.connect(func() -> void: show_page(Page.PLAYERS))
	(part("Codex") as Button).pressed.connect(_open_codex)
	(part("Lab") as Button).pressed.connect(_open_lab)
	(part("Settings") as Button).pressed.connect(func() -> void: show_settings(true))
	_rec_button = part("Recordings")   # (shown while recording is on: show_page)
	_rec_button.pressed.connect(func() -> void: OS.shell_open(Telemetry.folder()))
	(part("MainMenu") as Button).pressed.connect(_to_menu)
	(part("Quit") as Button).pressed.connect(func() -> void: get_tree().quit())
	_hint = part("Hint")
	_build_tabs()
	loadout = part("Loadout")
	loadout.back.pressed.connect(func() -> void: show_page(Page.GAME))
	settings = part("SettingsPage")
	settings.back.pressed.connect(func() -> void: show_settings(false))
	_players = (BackgroundReader.here(PLAYERS_SCENE) as PackedScene).instantiate()
	_players.visible = false
	part("Pages").add_child(_players)
	_players.back.pressed.connect(func() -> void: show_page(Page.GAME))
	_stamp = part("Stamp")
	_stamp.text = BuildInfo.label()   # which build, for bug reports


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
		GameFlow.restart()


func _back_to_vertigo() -> void:
	set_open(false)
	if Run.current != null:
		Run.current.back_to_hub()


func _open_codex() -> void:
	Codex.set_open(true)


func _open_lab() -> void:
	set_open(false)
	Lab.open()


# ---------------------------------------------------------------- pages

func show_settings(on: bool) -> void:
	if not on and _from_menu:   # came from the main menu: Back goes straight back there
		_from_menu = false
		_tint(0.62)
		set_open(false)
		return
	show_page(Page.SETTINGS if on else Page.GAME)


## Flip to a page (Page; PLAYERS online only). The tab strip shows which; from the main menu only Settings exists, so the
## strip hides there.
func show_page(i: int) -> void:
	_page = clampi(i, 0, _page_count() - 1)
	_main.visible = _page == Page.GAME
	loadout.visible = _page == Page.LOADOUT
	settings.visible = _page == Page.SETTINGS
	_players.visible = _page == Page.PLAYERS
	_players_button.visible = Net.online()
	_back.visible = Run.current != null and is_instance_valid(Run.current.fight)
	_rec_button.visible = Telemetry.enabled
	_stamp.visible = _page == Page.GAME   # the settings footer sits there
	_tabs.visible = not _from_menu
	for t in _tab_buttons.size():
		var b := _tab_buttons[t]
		b.visible = t < _page_count()
		b.add_theme_color_override("font_color", UiStyle.GOLD if t == _page else Color(1, 1, 1, 0.55))
		b.add_theme_color_override("font_hover_color", UiStyle.GOLD if t == _page else Color(1, 1, 1, 0.85))
	match _page:
		Page.GAME:
			_resume.grab_focus()
		Page.LOADOUT:
			loadout.refresh()
			loadout.first().grab_focus()
		Page.SETTINGS:
			settings.refresh()
			settings.first().grab_focus()
		Page.PLAYERS:
			_players.refresh()
			_players.back.grab_focus()


## The pages there are now: PLAYERS only while online.
func _page_count() -> int:
	return PAGES.size() if Net.online() else PAGES.size() - 1


func _build_tabs() -> void:
	_tabs = part("Tabs")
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


## The LOADOUT page straight away (a loadout rack, the death screen's L).
func open_loadout(at_rack := false) -> void:
	set_open(true)
	var lo := LoadoutPage.yours()
	if lo != null:
		lo.at_rack = at_rack
	show_page(Page.LOADOUT)
