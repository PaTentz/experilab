@tool
class_name BackgroundReader
extends RefCounted
## Every file the game reads while it runs: on another thread while the game goes on (the next place, what shots leave on the floor,
## the arcade's games), or here and now.
##
## ONE thread reads at a time: when two read scripts that need each other, Godot 4.8 can leave one of them waiting for good. The arcade
## stays dark, and the next door freezes the game (seen: 1 start in 150; three arcade games at once, 1 in 4). So:
## - never call load() or load_threaded_request yourself (a check says so): here() to have it now, ask() to have it later;
## - here() lets the read that is on finish first;
## - a read asked for starts once nothing was read here for a few frames.

const CALM_FRAMES := 4   ## a level that just came in still reads things of its own for a few frames

static var _kept := {}                    ## path -> what was read: it stays until somebody forget()s it
static var _waiting: Array[String] = []   ## asked for, in turn
static var _on := ""                      ## being read now
static var _last_here := -CALM_FRAMES     ## the frame the main thread last read something


## Read this ahead, in its turn. Nothing happens if it's read, being read or no file.
static func ask(path: String) -> void:
	if path == "" or _kept.has(path) or is_reading(path) or not ResourceLoader.exists(path):
		return
	if ResourceLoader.has_cached(path):   # (somebody has it: hold on to it too)
		_kept[path] = here(path)
		return
	_waiting.append(path)
	var tree := Engine.get_main_loop() as SceneTree
	if not tree.process_frame.is_connected(_on_frame):
		tree.process_frame.connect(_on_frame)


## This one is on its way: being read, or waiting for its turn.
static func is_reading(path: String) -> bool:
	return path == _on or path in _waiting


## Anything is on its way.
static func busy() -> bool:
	return _on != "" or not _waiting.is_empty()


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
	settle()   # (it may be the one that is on)
	_waiting.erase(path)
	if not _kept.has(path) and ResourceLoader.exists(path):
		_kept[path] = here(path)
	return _kept.get(path)


## The main thread is about to read a lot: the read that is on ends first (the rest keeps waiting).
static func settle() -> void:
	_last_here = Engine.get_process_frames()
	_finish()


# (It asks until the read is done, and only then takes it. load_threaded_get() waits too, but meanwhile it runs what was put off (call_deferred):
# the comic's part of that needed the same file and took it first. Taken twice, Godot says "Bug in ResourceLoader logic", or crashes.)
static func _finish() -> void:
	if _on == "":
		return
	while ResourceLoader.load_threaded_get_status(_on) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		OS.delay_usec(500)
	var path := _on
	_on = ""
	_kept[path] = ResourceLoader.load_threaded_get(path)


## Nobody needs it kept any more.
static func forget(path: String) -> void:
	_kept.erase(path)


## The game closes: nothing new starts, and the read that is on ends in one piece.
static func stop() -> void:
	_waiting.clear()
	settle()
	_kept.clear()


static func _on_frame() -> void:
	if _on != "" and ResourceLoader.load_threaded_get_status(_on) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		_finish()
	if _on == "" and not _waiting.is_empty() and Engine.get_process_frames() - _last_here >= CALM_FRAMES:
		var next: String = _waiting.pop_front()
		if ResourceLoader.load_threaded_request(next) == OK:
			_on = next
	if not busy():
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_on_frame)
