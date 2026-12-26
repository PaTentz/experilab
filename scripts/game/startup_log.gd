class_name StartupLog
extends RefCounted
## Startup log: each step of starting the game, with the time (ms since the engine started),
## one file per launch in lab/startup (an exported game: user://startup), the newest KEEP kept.
## Every line is saved at once, so a launch that hangs still names the last step it reached:
## the step after it is the one that waits.
##
## Fx (the first autoload) calls begin() from its _init. From there it notes every autoload and
## the first scene (added, ready), each file read in the background (asked, done) and the first
## frames; then it stops. Steps of their own: StartupLog.step("what"). Not in scripted runs
## (--lab-defaults) unless given --startup-log=<folder>.

const DIR := "res://lab/startup"
const KEEP := 20
const FRAMES := 5   ## frames noted before it stops (and every read still going is waited for)

static var _path := ""
static var _file: FileAccess
static var _on := false
static var _frames := 0
static var _drawing: Array[int] = []   # the frames whose picture is on its way
static var _reads: Array[String] = []


static func begin() -> void:
	if _on or _path != "":
		return
	var dir := DIR if not OS.has_feature("template") else "user://startup"
	var forced := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--startup-log="):
			forced = a.trim_prefix("--startup-log=")
	if forced != "":
		dir = forced
	elif SafeFile.scripted_run():
		return
	DirAccess.make_dir_recursive_absolute(dir)
	var old := Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool: return f.ends_with(".txt"))
	old.sort()
	while old.size() >= KEEP:
		DirAccess.remove_absolute("%s/%s" % [dir, old.pop_front()])
	_path = "%s/%s.txt" % [dir, Time.get_datetime_string_from_system().replace(":", "-")]
	_file = FileAccess.open(_path, FileAccess.WRITE)
	if _file == null:
		return
	_on = true
	step("engine up, autoloads start (%s, %s)" % [Engine.get_version_info().string, RenderingServer.get_current_rendering_driver_name()])
	var tree := Engine.get_main_loop() as SceneTree
	tree.node_added.connect(_on_added)
	tree.process_frame.connect(_on_frame)
	RenderingServer.frame_pre_draw.connect(_on_draws)
	RenderingServer.frame_post_draw.connect(_on_drawn)


## One line: the time and what was just reached.
static func step(what: String) -> void:
	if not _on:
		return
	_file.store_line("%8d ms  %s" % [Time.get_ticks_msec(), what])
	_file.flush()   # (on the disk now: a hang right after still leaves this line)


## A file now being read in the background (BackgroundReader): noted when it's done.
static func reading(path: String) -> void:
	if _on and not path in _reads:
		_reads.append(path)
		step("reading in the background: " + path)


static func _on_added(n: Node) -> void:
	if n.get_parent() == n.get_tree().root:   # (an autoload or the first scene, not their insides)
		step("added " + n.name)
		n.ready.connect(func() -> void: step("ready " + n.name), CONNECT_ONE_SHOT)


static func _on_frame() -> void:
	_frames += 1
	if _frames <= FRAMES:
		step("frame %d starts" % _frames)
	for p: String in _reads.duplicate():
		if not BackgroundReader.is_reading(p):
			_reads.erase(p)
			step("read done: " + p)
	if _frames >= FRAMES and _reads.is_empty() and (_drawing.is_empty() or _drawing[0] >= FRAMES):
		_stop()


static func _on_draws() -> void:
	_drawing.append(_frames)


# (Drawn on a core of its own, it's done when the next frame has begun already.)
static func _on_drawn() -> void:
	var which: int = _drawing.pop_front() if not _drawing.is_empty() else _frames
	if which <= FRAMES:
		step("frame %d drawn" % which)


static func _stop() -> void:
	step("started")
	_on = false
	_file.close()
	_file = null
	var tree := Engine.get_main_loop() as SceneTree
	tree.node_added.disconnect(_on_added)
	tree.process_frame.disconnect(_on_frame)
	RenderingServer.frame_pre_draw.disconnect(_on_draws)
	RenderingServer.frame_post_draw.disconnect(_on_drawn)
