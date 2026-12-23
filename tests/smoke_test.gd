extends SceneTree
## Plays the real game without a window and runs the checks of tests/smoke/: bash tests/run_smoke.sh (tests/README.md).
##
## Runs with --fixed-fps 60 and no limit on frames, so game time is as it should be (10 shots a second, 2 s for a casing)
## and goes by much faster than real time.
## This script is read before the game's own globals (Fx, Lab...) exist, so it names no class of the game and loads its
## helpers when it starts. The suites have no such limit.

const HELPERS := "res://tests/helpers/"
const STUCK_AFTER := 60 * 60 * 15   ## a section that takes more frames than this waits for something that never comes (the longest takes about 11000)
const SETUP_FRAMES := 2000            ## the same for the start (a helper that doesn't compile: nothing would ever run, or end)
const SIGN_OF_LIFE := 60 * 30   ## every so many frames a section says it's still going: run_smoke.sh stops a process that says nothing

var options        ## tests/helpers/options.gd
var errors         ## tests/helpers/error_catcher.gd
var times := {}    ## section -> how long it took (ms), as they finish

var _suites        # tests/helpers/suite_list.gd
var _between       # tests/helpers/between_sections.gd
var _fails := 0
var _to_run: PackedStringArray = []
var _now := "setup"   # the section that is running
var _frame := 0    # and for how many frames
var _began := 0    # since when (ms)
var _failed_before := 0   # _fails as it began
var _on_main := false     # the game runs on the MAIN preset now


func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--lab-defaults"):   # (without it the Lab saves into lab/active.json: the owner's own tuning, overwritten)
		_stop(["run with -- --lab-defaults, or the owner's saved Lab values get overwritten"])
		return
	errors = load(HELPERS + "error_catcher.gd").new()
	OS.add_logger(errors)
	print("SMOKE BEGINS")   # (run_smoke.sh: from here on errors are this script's to judge)
	process_frame.connect(_on_frame)
	options = load(HELPERS + "options.gd").new(OS.get_cmdline_user_args())
	_suites = load(HELPERS + "suite_list.gd").new(self, errors)
	_between = load(HELPERS + "between_sections.gd").new(self)
	var mistakes: Array = Array(options.mistakes) + Array(_suites.mistakes) + _unknown_names()
	if not mistakes.is_empty():
		_stop(mistakes)
		return
	if options.list:
		_print_list()
		quit()
		return
	_to_run = _wanted()
	await _start_the_game()
	for name in _to_run:
		await _run(name)
	await _finish()


func _stop(why: Array) -> void:
	for line: String in why:
		printerr("STOPPED: ", line)
	quit(1)


# ---------------------------------------------------------------- which sections

# A name that isn't a section would test nothing and still say PASS.
func _unknown_names() -> Array:
	var out := []
	for name: String in Array(options.only) + Array(options.skip):
		if not _suites.sections.has(name):
			out.append("there is no section \"%s\" (closest: %s). They are in tests/smoke/; bash tests/run_smoke.sh --list says them all" % [name, ", ".join(_suites.like(name))])
	return out


func _wanted() -> PackedStringArray:
	var part: PackedStringArray = _suites.part(options.shard, options.shards) if options.shard > 0 else PackedStringArray(_suites.sections.keys())
	return PackedStringArray(_suites.sections.keys().filter(func(name: String) -> bool:
		return part.has(name) and (options.only.is_empty() or options.only.has(name)) and not options.skip.has(name) and (not options.alone or _suites.is_alone(name))))


func _print_list() -> void:
	for name: String in _suites.sections:
		var s = _suites.sections[name]
		if s == null:
			print("%-14s %s" % [name, _suites.broken[name]])
		else:
			print("%-14s %5.0f s  %-5s %-20s %s" % [name, _suites.seconds(name), "MAIN" if s.is_on_main else "", _suites.file_of[name].get_file(), s.about])


# ---------------------------------------------------------------- running them

func _start_the_game() -> void:
	_begin("setup")
	Engine.max_fps = 0
	root.get_node("Fx").frame_clock = true   # (hit-stop and the kill moment count frames, not the real clock: same results on a busy machine)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main.get_node("Run").enabled = false   # (sandbox: the run loop has its own section)
	for i in 20:
		await physics_frame
	var player = main.get_node("Player")
	check("setup: player on the floor, wired up", player.is_on_floor() and player.gun.player == player and player.gun.stats != null and player.camera.player == player)
	# You start holding the roster's Start Weapon: the sword (not the first in the list, the AR).
	var held = load("res://scripts/weapons/weapons.gd").def(player.arsenal.weapon).id
	check("you start holding the sword (the roster's Start Weapon), in your hand and ready", held == &"sword" and player.sword.in_hand() and not player.arsenal.swapping, held)
	_between.remember(player)
	_end()
	print("AT    the game is up")   # (run_smoke.sh: from here on it says something more often)


func _run(name: String) -> void:
	if _suites.broken.has(name):
		check("section %s: %s" % [name, _suites.broken[name]], false)
		return
	var s = _suites.sections[name]
	_begin(name)
	var on_main: bool = s.is_on_main or options.on_main
	if on_main != _on_main:
		_on_main = on_main
		if _between._main_numbers(on_main) < 100 and on_main:
			check("the user's MAIN preset is there (lab/presets/MAIN.json: what every exe starts from)", false)
	await _between.reset()
	if options.new_shots:
		load("res://scripts/projectiles/shot_field.gd").on = true
	_check_errors("%s: no errors while the game was put back before it (left over from an earlier section)" % name)
	await s.checks.call()
	_end()


func _begin(name: String) -> void:
	_now = name
	_frame = 0
	_began = Time.get_ticks_msec()
	_failed_before = _fails


# An error in it fails it: a script error stops the function it is in, and what that hadn't checked yet nobody else will.
func _end() -> void:
	_check_errors("%s: no errors while it ran" % _now)
	if errors.was_off():
		check("%s: every error counts again as it ends (it stopped before its _expect_no_errors(), or left Engine.print_error_messages off)" % _now, false)
	times[_now] = Time.get_ticks_msec() - _began
	if _fails > _failed_before and _suites.sections.get(_now) != null:
		print("      in the section %s (%s): %s" % [_now, _suites.file_of[_now], _suites.sections[_now].about])


func _check_errors(label: String) -> void:
	for line: String in errors.take():
		check(label, false, line)


# A section that waits for what never comes would wait for ever; frames, not seconds, so a busy PC only makes it slower.
func _on_frame() -> void:
	_frame += 1
	if _between == null and _frame == SETUP_FRAMES:
		_stop(["the tests' own helpers don't work: see the errors above"])
		return
	if _frame % SIGN_OF_LIFE == 0:
		print("AT    %s, frame %d" % [_now, _frame])
	if _frame == (SETUP_FRAMES if _now == "setup" else STUCK_AFTER):
		var left := _to_run.slice(_to_run.find(_now) + 1)
		check("%s: it comes to its end (stuck: %d frames and still going; the last PASS or FAIL above is where)" % [_now, _frame], false)
		_end()
		if not left.is_empty():
			check("the sections after it (not run: %s)" % ", ".join(left), false)
		_say_how_it_went()


## One check: PASS or FAIL, what must be true, and the numbers behind it. (Suites: _check in tests/helpers/suite.gd.)
func check(label: String, ok: bool, detail: Variant = "") -> void:
	if not ok:
		_fails += 1
	elif options.quiet_setup and times.is_empty():   # (the start: another process says these)
		return
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", label, str(detail)])


# ---------------------------------------------------------------- the end

func _finish() -> void:
	_begin("the end")
	current_scene.queue_free()   # (wind down: quitting at once can leave something in use)
	for p in root.find_children("*", "AudioStreamPlayer", true, false):   # (a playing track is held by the audio thread at exit)
		(p as AudioStreamPlayer).stop()
	_between._drop_recordings()
	_suites = null   # (and what the suites hold)
	_between = null
	OS.delay_msec(50)   # (the audio thread lets go of a stopped track in real time)
	for i in 10:
		await process_frame
	_check_errors("the end: no errors while the game closes")
	_say_how_it_went()


func _say_how_it_went() -> void:
	OS.remove_logger(errors)
	if options.times:
		var names := times.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return times[a] > times[b])
		for name: String in names:
			print("TIME  %6d ms  %s" % [times[name], name])
	print("SMOKE PASS" if _fails == 0 else "SMOKE FAIL (%d)" % _fails)
	quit(0 if _fails == 0 else 1)
