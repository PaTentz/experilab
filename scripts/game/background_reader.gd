@tool
class_name BackgroundReader
extends RefCounted
## Every file the game reads while it runs: on another thread while the game goes on (the next place, what shots leave on the floor,
## the arcade's games), or here and now.
##
## ONE thread reads at a time: when two read scripts that need each other, Godot 4.8 can leave both waiting for good. The arcade
## stays dark, the next door freezes the game, and once closed it never ends (seen: 1 start in 150; three arcade games at once, 1 in 4). So:
## - a read has a thread of its own. Godot's load_threaded_request can be two threads even for one file: what a script preload()s may go
##   to another worker, and on a busy PC that one waits for the scripts the first holds, and the first for the file that one reads;
## - never call load() or load_threaded_request yourself (a check says so): here() to have it now, ask() to have it later;
## - here() lets the read that is on finish first;
## - a read asked for starts once nothing was read here for a few frames;
## - a thread's end is only seen a frame later. So when a door waits for them, small files go together: a body's hundred parts, one a frame,
##   were 0.7 s of black (on a slower screen 2 s).

const CALM_FRAMES := 4   ## a level that just came in still reads things of its own for a few frames
const TOGETHER := 30     ## a thread goes on with the next file as long as it has read for less than this (milliseconds)

static var _kept := {}                    ## path -> what was read: it stays until somebody forget()s it
static var _waiting: Array[String] = []   ## asked for, in turn
static var _later := {}                   ## ...and nobody waits for these yet
static var _on := ""                      ## being read now
static var _thread: Thread                ## what reads it; it ends a moment later, once the main thread has run its deferred calls
static var _begun: Semaphore              ## it has started
static var _with: Array[String] = []      ## what the same thread goes on with after that, as far as it gets
static var _got := {}                     ## what it has read: path -> the resource
static var _reading: Reading              ## how it reads
static var _hurry := false                ## the main thread waits for it: this file to its end, and no other after it
static var _nr := 0                       ## every read has its own
static var _let_go: Array[Resource] = []  ## forgotten, but the thread that read it hasn't ended: Godot still has calls waiting for it (_wait_for)
static var _last_here := -CALM_FRAMES     ## the frame the main thread last read something


## Read this ahead, in its turn. Nothing happens if it's read, being read or no file. `later`: for something that comes in later (an enemy of the
## next wave): what is needed sooner is read before it, and no door waits for it (holds_up).
static func ask(path: String, later := false) -> void:
	if path == "" or _kept.has(path):
		return
	if is_reading(path):
		if later or not _later.erase(path) or path == _on:
			return
		_waiting.erase(path)   # (needed sooner now)
	elif not ResourceLoader.exists(path):
		return
	elif ResourceLoader.has_cached(path):   # (somebody has it: hold on to it too)
		_kept[path] = here(path)
		return
	if later:
		_later[path] = true
		_waiting.append(path)
	else:
		var before := _waiting.find_custom(func(other: String) -> bool: return _later.has(other))
		_waiting.insert(before if before != -1 else _waiting.size(), path)
	var tree := Engine.get_main_loop() as SceneTree
	if not tree.process_frame.is_connected(_on_frame):
		tree.process_frame.connect(_on_frame)


## This one is on its way: being read, or waiting for its turn.
static func is_reading(path: String) -> bool:
	return path == _on or path in _with or path in _waiting


## Anything is on its way.
static func busy() -> bool:
	return _on != "" or not _waiting.is_empty()


## Something is on its way that is needed now: a door stays black till it's there. (Not what is for later.)
static func holds_up() -> bool:
	return _on != "" and not _later.has(_on) or _waiting.any(func(path: String) -> bool: return not _later.has(path))


## What load() does, safely: this file, here and now. In the game's scripts always this one.
static func here(path: String) -> Resource:
	if not ResourceLoader.has_cached(path):   # (one that's in memory reads nothing: no waiting in the middle of a fight)
		settle()
	return load(path)


## It is needed now: what was read ahead, or read here and now. Null when there is no such file.
static func now(path: String) -> Resource:
	_last_here = Engine.get_process_frames()   # (what is in it reads more as it comes in)
	if _kept.has(path):
		return _kept[path]
	if path == _on or path in _with or not ResourceLoader.has_cached(path):   # (one that's in memory reads nothing: it doesn't wait for the one that is on)
		settle()
	_waiting.erase(path)
	_later.erase(path)
	if not _kept.has(path) and ResourceLoader.exists(path):
		_kept[path] = here(path)
	return _kept.get(path)


## The main thread is about to read a lot: the read that is on ends first (the rest keeps waiting).
static func settle() -> void:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():   # (what is being read reads something itself: on the same thread)
		return
	_last_here = Engine.get_process_frames()
	_finish()


static func _finish() -> void:
	if _on != "" and _thread.is_alive():
		_begun.wait()
		_begun.post()   # (while it waits, a deferred call may run that comes here, too)
		_hurry = true
		_wait_for(Reading.PATH % _nr)
		_hurry = false
	if _on != "":
		_got.get_or_add(_on, null)   # (it couldn't be read)
		_kept.merge(_got, true)
		_later.erase(_on)
		_waiting = _with.filter(func(path: String) -> bool: return not _got.has(path)) + _waiting
		_on = ""
		_with = []
		_got = {}


## The read needs the main thread while that waits, for the drawing and the deferred calls: load_threaded_get does both. With the drawing on a core
## of its own it does those calls once and then only waits: some come after, when the frame goes on, and find what they're for only if it's still there.
static func _wait_for(path: String) -> void:
	if ResourceLoader.load_threaded_request(path) == OK:
		ResourceLoader.load_threaded_get(path)


## Nobody needs it kept any more.
static func forget(path: String) -> void:
	var what: Resource = _kept.get(path)
	if what is Material or what is Mesh:   # (one that was never worn)
		LetGo.later(what)
	if _thread != null and what != null:
		_let_go.append(what)
	_kept.erase(path)


## The game closes: nothing new starts, and the read that is on ends in one piece.
static func stop() -> void:
	_waiting.clear()
	_later.clear()
	settle()
	_waiting.clear()   # (what it didn't get to)
	while _thread != null and _thread.is_alive():
		_wait_for(Reading.TURN)   # (it ends once the deferred calls have run)
	_end()
	_kept.clear()


static func _on_frame() -> void:
	if _thread != null and not _thread.is_alive():
		_finish()
		_end()
	if _thread == null and not _waiting.is_empty() and Engine.get_process_frames() - _last_here >= CALM_FRAMES:
		_begin(_waiting.pop_front())
	if not busy() and _thread == null:
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_on_frame)


static func _begin(path: String) -> void:
	_on = path
	while not _later.has(path) and not _waiting.is_empty() and not _later.has(_waiting[0]):   # (what is for later goes alone: a fight may have to wait for the end of it)
		_with.append(_waiting.pop_front())
	_nr += 1
	_begun = Semaphore.new()
	_reading = Reading.new()
	ResourceLoader.add_resource_format_loader(_reading)
	_thread = Thread.new()
	if _thread.start(func() -> void: ResourceLoader.load(Reading.PATH % _nr, "", ResourceLoader.CACHE_MODE_IGNORE)) != OK:
		_later.erase(path)
		_on = ""   # (no thread to be had: it's read when it's needed)
		_waiting = _with + _waiting
		_with = []


## (On its thread.)
static func _read() -> void:
	_begun.post()
	var since := Time.get_ticks_msec()
	for path: String in [_on] + _with:
		if _got.is_empty() or not _hurry and Time.get_ticks_msec() - since < TOGETHER:
			_got[path] = load(path)


static func _end() -> void:
	if _thread == null:
		return
	if _thread.is_started():
		_thread.wait_to_finish()
	_thread = null
	_let_go.clear()
	ResourceLoader.remove_resource_format_loader(_reading)
	_reading = null


## A read, as a file of its own in Godot's list of what is being read. So once it has begun it is surely in there, and _wait_for() waits
## for this one: asked for the real file a moment too early, Godot would start a second read of it.
class Reading extends ResourceFormatLoader:
	const PATH := "background://reading/%d"   ## (no such file; a name of its own for each, or an answer left over from one could pass for the next)
	const TURN := "background://turn"         ## (nor this: nothing is read, only waited for)

	func _recognize_path(path: String, _type: StringName) -> bool:
		return path.begins_with("background://")

	func _load(path: String, _original_path: String, _use_sub_threads: bool, _cache_mode: int) -> Variant:
		if path == TURN:
			OS.delay_msec(2)   # (so that it is waited for)
		elif WorkerThreadPool.get_caller_task_id() == -1:   # (else our thread was done already: nothing to read)
			BackgroundReader._read()
		return Resource.new()
