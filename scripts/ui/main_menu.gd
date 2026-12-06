extends Control
## EXPERILAB main menu: the game opens here. Pick an experiment (your best time beside it),
## change Settings (the pause menu's page) or quit. Picking a fight sets the Lab's
## play mode and loads the game, exactly like the Lab's PLAY dropdown.

const GAME := "res://scenes/main.tscn"
## [label, note, Lab play_mode id, best-times key]. CIRCUIT first: it's the one to start with
## (its doors lead to the bosses); then the bosses in the Lab's order.
const FIGHTS := [
	["CIRCUIT", "big arena, enemies, every move", 6, ""],
	["BONK", "tutorial", 0, "BONK"],
	["SPINDL", "parry boss", 2, "SPINDL"],
	["MOLTO", "floor is lava", 3, "MOLTO"],
	["GLOOP", "splitter", 4, "GLOOP"],
	["PIQUE", "duelist, hard", 5, "PIQUE"],
	["ARENA", "practice, no boss", 1, ""],
]
const BEST_PATH := "user://best_times.json"
const GOLD := Color(1.0, 0.85, 0.3)
const INK := Color(0.2, 0.05, 0.3)

var dry_run := false          ## tests: play() picks the mode but doesn't load the game
var fight_buttons: Array[Button] = []
var _game_res: Resource      ## the game scene, loaded in the background while you're on the menu


func _ready() -> void:
	add_to_group("main_menu")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var lab := get_node_or_null("/root/Lab")
	if lab != null:
		lab.set("scene_mode", -1)   # no game running: picking a mode mustn't restart this scene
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
## that mode (once per launch) and prints a status line a few seconds in.
static var _autoplayed := false

func _autoplay() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--autoplay=") and not _autoplayed:
			_autoplayed = true
			var m := int(a.get_slice("=", 1))
			play.call_deferred(m)
			var tree := get_tree()   # the menu is gone by then: hold the tree, not self
			tree.create_timer(4.0).timeout.connect(func() -> void:
				var run := tree.get_first_node_in_group("run")
				print("autoplay: mode %s arena %s enemies %d doors %d boss %s" % [run.get("mode") if run else "?", run.get("arena") if run else "?",
					tree.get_nodes_in_group("enemies").size(), tree.get_nodes_in_group("portals").size(),
					run.call("boss_label") if run else "?"]))


func _process(_delta: float) -> void:
	# The Lab, codex or settings may have grabbed the mouse; the menu always wants it free.
	if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _exit_tree() -> void:
	_lab_stats(true)
	# Quit, or the game took over: finish the background load cleanly, never cut it off.
	if ResourceLoader.load_threaded_get_status(GAME) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_game_res = ResourceLoader.load_threaded_get(GAME)


func _lab_stats(on: bool) -> void:
	var lab := get_node_or_null("/root/Lab")
	var l: Variant = lab.get("_stats_label") if lab != null else null
	if l is Label:
		(l as Label).visible = on and bool(lab.get("show_stats"))


## Start this fight (a Lab play_mode id).
func play(mode: int) -> void:
	Progress.clear_trip()   # from the menu: a straight fight, not a door trip
	var lab := get_node_or_null("/root/Lab")
	if lab != null:
		lab.call("choose_mode", mode)
	if not dry_run:
		# Keep the preloaded scene alive so the swap reuses it (if it's still loading, the
		# swap's load waits for it behind the black screen).
		if ResourceLoader.load_threaded_get_status(GAME) == ResourceLoader.THREAD_LOAD_LOADED:
			_game_res = ResourceLoader.load_threaded_get(GAME)
		get_node("/root/Transition").call("go", GAME)


func _build() -> void:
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
	box.add_theme_constant_override("separation", 6)
	center.add_child(box)

	var title := _label("EXPERILAB", 50, GOLD)
	title.add_theme_color_override("font_outline_color", INK)
	title.add_theme_constant_override("outline_size", 16)
	box.add_child(title)
	box.add_child(_label("a lab for play: build things, try them, keep what feels good", 15, Color(1, 1, 1, 0.65)))
	box.add_child(_spacer(12))
	box.add_child(_label("choose an experiment", 14, Color(0.3, 0.95, 1.0, 0.9)))

	var bests := _bests()
	for f: Array in FIGHTS:
		var best: String = _time(float(bests[f[3]])) if f[3] != "" and bests.has(f[3]) else ""
		var b := _button("%s   ·   %s" % [f[0], f[1]], func() -> void: play(int(f[2])))
		if best != "":
			b.text += "      best " + best
		box.add_child(b)
		fight_buttons.append(b)

	box.add_child(_spacer(10))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var settings := _button("Settings", _open_settings)
	settings.custom_minimum_size = Vector2(180, 32)
	row.add_child(settings)
	var quit := _button("Quit", func() -> void: get_tree().quit())
	quit.custom_minimum_size = Vector2(180, 32)
	row.add_child(quit)

	box.add_child(_label("in a fight:  Esc menu  ·  Tab codex  ·  F1 lab", 12, Color(1, 1, 1, 0.45)))
	var tel := get_node_or_null("/root/Telemetry")
	if tel != null and tel.has_method("build_id"):   # which build this is, for bug reports
		var stamp := _label(String(tel.call("build_id")), 14, Color(1, 1, 1, 0.4))
		stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		stamp.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		stamp.offset_left = -420.0
		stamp.offset_top = -34.0
		stamp.offset_right = -16.0
		add_child(stamp)


func _open_settings() -> void:
	var pause := get_node_or_null("/root/Pause")
	if pause != null:
		pause.call("open_settings_from_menu")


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
	b.custom_minimum_size = Vector2(400, 32)
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(action)
	return b


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c
