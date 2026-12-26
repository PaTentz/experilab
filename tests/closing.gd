extends SceneTree
## A game closed at the worst moment has to end all the same: tests/run_smoke.sh waits for both of these to be gone.
##   --close-in=read   a file is still being read as the game closes, and comes to its end when no deferred call runs any more
##   --close-in=work   more is queued for Godot's low-priority threads than there are of those (3 of 12): Godot 4.8 alone never ends then
## It says "CLOSING" and whether it really was so.

const FILE := "res://scenes/levels/throat.tscn"   ## (what is in it waits for a deferred call at the end of a read)
const PATIENCE := 60000   ## ms for that file: if it can't be read, this says so and closes

var _reader: GDScript


func _initialize() -> void:
	_close.call_deferred("--close-in=read" in OS.get_cmdline_user_args())


func _close(reading: bool) -> void:
	for i in 3:
		await process_frame
	_reader = load("res://scripts/game/background_reader.gd")
	while _reader.busy() or _reader._thread != null:
		await process_frame
	if reading:
		_reader.ask(FILE)
		while _reader._on != FILE and Time.get_ticks_msec() < PATIENCE:
			await process_frame
	var last := Node.new()   # (it goes before the autoloads do: the last deferred call has run)
	last.tree_exiting.connect(_in_the_read if reading else _in_the_work)
	root.add_child(last)
	print("AT    the game is up")   # (for watched() in helpers/common.sh)
	quit()


func _in_the_read() -> void:
	var still: bool = _reader._on == FILE and _reader._got.is_empty()
	while _reader._got.is_empty() and Time.get_ticks_msec() < PATIENCE:
		OS.delay_msec(1)
	OS.delay_msec(100)
	print("CLOSING  in a read: %s" % (still and not _reader._got.is_empty() and _reader._thread.is_alive()))


func _in_the_work() -> void:
	var tasks: Array[int] = []
	for i in OS.get_processor_count() * 2:
		tasks.append(WorkerThreadPool.add_task(func() -> void: OS.delay_msec(300)))
	print("CLOSING  with work queued: %s" % (not WorkerThreadPool.is_task_completed(tasks[-1])))
