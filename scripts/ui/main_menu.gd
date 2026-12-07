extends Control
## EXPERILAB main menu: the game opens here. Pick an experiment (your best time beside it),
## change Settings (the pause menu's page) or quit. Picking a fight sets the Lab's
## play mode and loads the game, exactly like the Lab's PLAY dropdown.

const GAME := "res://scenes/main.tscn"
const BEST_PATH := "user://best_times.json"
const GOLD := Color(1.0, 0.85, 0.3)
const INK := Color(0.2, 0.05, 0.3)

var dry_run := false          ## tests: play() picks the mode but doesn't load the game
var fight_buttons: Array[Button] = []
var _game_res: Resource      ## the game scene, loaded in the background while you're on the menu
var blurb: Label             ## says what the focused button is about
var keys_hint: Label

## What each mode is, shown under the list when its button is focused or hovered.
const MODE_INFO := {
	"CIRCUIT": "a big arena with every enemy type and every move; its doors lead to the bosses.",
	"VERTIGO": "a tall city to roam freely, from the streets up into the sky; its doors lead to the bosses.",
	"BONK": "the tutorial boss: each attack teaches one of your moves.",
	"SPINDL": "a boss built around parrying: send its shots back.",
	"MOLTO": "the floor turns to lava; fight from the platforms.",
	"GLOOP": "a boss that splits into smaller ones when hit.",
	"PIQUE": "a fast duelist; the hardest fight so far.",
	"DROMO": "a runner that only gets faster: out-speed it to win a clash.",
	"MURMUR": "a flock that keeps changing shape: every shape needs a different weapon.",
	"ARGOSY": "a giant sky ray: board it as it swoops past and slam the vents on its back.",
	"SHRIKE": "a rival with your moves and your guns, hunting you through a night port. Stay unseen, strike first.",
	"ARENA": "practice enemies and targets, no boss.",
}


func _ready() -> void:
	add_to_group("main_menu")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Lab.scene_mode = -1   # no game running: picking a mode mustn't restart this scene
	_lab_stats(false)           # the fps overlay is for fights
	get_tree().paused = false
	_build()
	if not fight_buttons.is_empty():
		fight_buttons[0].grab_focus()
	_autoplay()
	# Load the game scene on a thread now, so picking a fight doesn't wait for it.
	if ResourceLoader.load_threaded_get_status(GAME) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(GAME)



## Launch option for checking a build: `EXPERILAB.exe -- --autoplay=6` skips the menu into
## that mode (once per launch) and prints a status line a few seconds in. Add --goto=gloop
## (any boss) in a hub to start in front of that boss's door.
static var _autoplayed := false

func _autoplay() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--autoplay=") and not _autoplayed:
			_autoplayed = true
			var m := int(a.get_slice("=", 1))
			play.call_deferred(m)
			var tree := get_tree()   # the menu is gone by then: hold the tree, not self
			for g: String in OS.get_cmdline_user_args():
				if g.begins_with("--goto="):   # with a hub: start in front of that boss's door
					tree.create_timer(1.0).timeout.connect(func() -> void:
						Lab.get_node("ConsoleCommands").cmd_goto(g.get_slice("=", 1)))
			tree.create_timer(4.0).timeout.connect(func() -> void:
				var run := tree.get_first_node_in_group("run") as Run
				print("autoplay: mode %s arena %s enemies %d doors %d boss %s" % [run.mode if run else "?", run.arena if run else "?",
					tree.get_nodes_in_group("enemies").size(), tree.get_nodes_in_group("portals").size(),
					run.boss_label() if run else "?"]))


func _process(_delta: float) -> void:
	if keys_hint != null:   # in the words of whatever you last touched
		keys_hint.text = "in a fight:  Options pause  ·  Triangle / Y swap  ·  touchpad lab" if Pad.using_pad \
			else "in a fight:  Esc pause  ·  Tab codex  ·  F1 lab  ·  H shows every key"
	# The Lab, codex or settings may have grabbed the mouse; the menu always wants it free.
	if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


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


func _build() -> void:
	theme = UiStyle.theme()
	var bg := TextureRect.new()   # deep purple into night blue
	var grad := Gradient.new()
	grad.set_color(0, Color(0.16, 0.06, 0.26))
	grad.set_color(1, Color(0.05, 0.08, 0.2))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_to = Vector2(0.0, 1.0)
	bg.texture = tex
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	center.add_child(box)

	box.add_child(UiStyle.title("EXPERILAB", 64))
	box.add_child(UiStyle.line("a lab for play: build things, try them, keep what feels good", 16, Color(1, 1, 1, 0.65)))
	box.add_child(_spacer(14))
	box.add_child(UiStyle.line("CHOOSE AN EXPERIMENT", 13, Color(UiStyle.CYAN, 0.85)))

	var bests := _bests()
	blurb = UiStyle.line("", 15, Color(1, 1, 1, 0.8))
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size = Vector2(460, 44)
	for m in Modes.menu_order():   # the hubs first (VERTIGO on top; their doors lead to the bosses), then the Lab order
		var key := m.boss   # best times are kept per boss
		var best: String = _time(float(bests[key])) if key != "" and bests.has(key) else ""
		var id := m.id
		var b := _button("%s   ·   %s" % [m.title, m.menu_note], func() -> void: play(id))
		if best != "":
			b.text += "      best " + best
		var say: String = MODE_INFO.get(m.title.to_upper(), m.menu_note)
		var show := func() -> void: blurb.text = say
		b.focus_entered.connect(show)
		b.mouse_entered.connect(show)
		box.add_child(b)
		fight_buttons.append(b)
	box.add_child(_spacer(4))
	box.add_child(blurb)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var settings := _button("Settings", _open_settings)
	settings.custom_minimum_size = Vector2(223, 38)
	settings.focus_entered.connect(func() -> void: blurb.text = "mouse, controller, screen and sound.")
	row.add_child(settings)
	var quit := _button("Quit", func() -> void: get_tree().quit())
	quit.custom_minimum_size = Vector2(223, 38)
	quit.focus_entered.connect(func() -> void: blurb.text = "close the game.")
	row.add_child(quit)
	box.add_child(_spacer(6))
	keys_hint = UiStyle.line("", 13, Color(1, 1, 1, 0.45))
	box.add_child(keys_hint)
	# Which build this is, for bug reports.
	var stamp := UiStyle.line(Telemetry.build_id(), 13, Color(1, 1, 1, 0.3))
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stamp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	stamp.offset_left = -420.0
	stamp.offset_top = -32.0
	stamp.offset_right = -16.0
	add_child(stamp)


func _open_settings() -> void:
	Pause.open_settings_from_menu()


func _bests() -> Dictionary:
	if not FileAccess.file_exists(BEST_PATH):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(BEST_PATH))
	return data if data is Dictionary else {}


func _time(t: float) -> String:
	return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(460, 38)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(action)
	return b


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
