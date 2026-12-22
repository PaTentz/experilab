extends Control
## EXPERILAB main menu: the game opens here. PLAY goes to VERTIGO (its doors lead to every
## boss); JOIN and HOST are online play with friends (Net; Join greys out with no host address);
## Settings (the pause menu's page); Quit. The Lab's PLAY dropdown still reaches every mode.
## Its layout is the scene (scenes/ui/main_menu.tscn); launch options live in launch_options.gd.

const GAME := "res://scenes/main.tscn"
const StartupLog := preload("res://scripts/game/startup_log.gd")

var dry_run := false          ## tests: play() picks the mode but doesn't load the game
var play_button: Button
var join_button: Button
var host_button: Button
var _game_res: Resource      ## the game scene, loaded in the background while you're on the menu
var blurb: Label             ## says what the focused button is about
var net_line: Label          ## online: connecting, joined, why it failed or ended (stays put while you hover)
var keys_hint: Label


func _ready() -> void:
	add_to_group("main_menu")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Lab.scene_mode = -1   # no game running: picking a mode mustn't restart this scene
	_lab_stats(false)           # the fps overlay is for fights
	Screens.set_waiting(false)
	Net.leave()   # back on the menu = out of any online session (hosting ends it for everyone)
	_wire()
	play_button.grab_focus()   # Enter = play
	Net.status_changed.connect(_on_net_status)
	Net.joined.connect(_on_joined)
	if Net.last_message != "":   # why the last online session ended or failed
		net_line.text = Net.last_message
		Net.last_message = ""
	StartupLog.step("menu: buttons wired")
	if not OS.get_cmdline_user_args().is_empty():
		LaunchOptions.run(self)   # (--autoplay, --host / --join and the online test bots: launch_options.gd)
	# Load the game scene on a thread now, so picking a fight doesn't wait for it.
	if ResourceLoader.load_threaded_get_status(GAME) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(GAME)
		StartupLog.reading(GAME)
		Transition.wait_for_read(GAME)
	Run.warm_mode(Modes.VERTIGO)   # (and VERTIGO, where PLAY goes)
	StartupLog.step("menu: ready")



## Join game: one click (the host's address is built in). The line under the buttons
## says how it goes; once in, VERTIGO loads.
func _join(address := "") -> void:
	_online_busy(true)
	if not Net.join(address):
		_online_busy(false)


## Host game: open yours for friends, straight into VERTIGO.
func _host() -> void:
	if Net.host():
		play(Modes.VERTIGO)


func _on_net_status(text: String) -> void:
	net_line.text = text
	if Net.state == Net.State.OFFLINE:
		_online_busy(false)


func _on_joined() -> void:
	play(Modes.VERTIGO)


## While Join is trying: nothing else to press but Quit (it gives up by itself).
func _online_busy(busy: bool) -> void:
	for b: Button in [play_button, join_button, host_button]:
		b.disabled = busy
	join_button.disabled = busy or Net.host_address == ""
	if not busy:
		play_button.grab_focus()


func _process(_delta: float) -> void:
	if keys_hint != null:   # in the words of whatever you last touched
		keys_hint.text = "in a fight:  Options pause  ·  Triangle / Y swap  ·  touchpad lab" if Pad.using_pad \
			else "in a fight:  %s pause (codex there)  ·  %s lab  ·  %s shows every key" % [Keys.name_of("ui_cancel", false, false), Keys.name_of("lab_toggle", false, false), Keys.name_of("hints_toggle", false, false)]
	# The Lab, codex or settings may have grabbed the mouse; the menu always wants it free.
	if DisplayServer.get_name() != "headless" and (Screens.has_mouse() or Input.mouse_mode != Input.MOUSE_MODE_VISIBLE) and not get_tree().paused:
		Screens.take_mouse(false)


func _exit_tree() -> void:
	_lab_stats(true)
	# Quit, or the game took over: finish the background load cleanly, never cut it off.
	if ResourceLoader.load_threaded_get_status(GAME) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_game_res = ResourceLoader.load_threaded_get(GAME)


func _lab_stats(on: bool) -> void:
	if Lab._stats_label != null:
		Lab._stats_label.visible = on and Lab.stats_wanted()


## Start this fight (a Lab play_mode id).
func play(mode: int) -> void:
	Progress.clear_trip()   # from the menu: a straight fight, not a door trip
	Lab.choose_mode(mode)
	if not dry_run:
		# Keep the preloaded scene alive so the swap reuses it (if it's still loading, the
		# swap's load waits for it behind the black screen).
		if ResourceLoader.load_threaded_get_status(GAME) == ResourceLoader.THREAD_LOAD_LOADED:
			_game_res = ResourceLoader.load_threaded_get(GAME)
		Transition.go(GAME)


## The scene (scenes/ui/main_menu.tscn) holds the layout and each button's line (its `says`
## metadata); here: what the buttons do, and what changes at run time.
func _wire() -> void:
	play_button = %Play
	join_button = %Join
	host_button = %Host
	blurb = %Blurb
	net_line = %NetLine
	keys_hint = %KeysHint
	play_button.pressed.connect(func() -> void: play(Modes.VERTIGO))
	join_button.pressed.connect(func() -> void: _join())
	host_button.pressed.connect(_host)
	(%Settings as Button).pressed.connect(_open_settings)
	(%Quit as Button).pressed.connect(func() -> void: get_tree().quit())
	for b: Button in [play_button, join_button, host_button, %Settings, %Quit]:
		_says(b)
	if Net.host_address == "":   # (greyed out until the build knows where the host is)
		join_button.disabled = true
		join_button.set_meta(&"says", "no host address in this build yet.")
	(%Stamp as Label).text = Telemetry.build_id()   # (which build this is, for bug reports)


func _open_settings() -> void:
	Pause.open_settings_from_menu()


## The line under the buttons says what this one does (focused or hovered; hover works on
## greyed-out ones too): its `says` metadata, read as it shows (Join's changes with no host).
func _says(b: Button) -> void:
	var show := func() -> void: blurb.text = String(b.get_meta(&"says", ""))
	b.focus_entered.connect(show)
	b.mouse_entered.connect(show)

