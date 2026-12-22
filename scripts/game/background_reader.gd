class_name BackgroundReader
extends RefCounted
## Reads files on another thread while the game goes on: the next place, what shots leave on the floor, the arcade's games.
##
## ONE at a time, and never beside a load on the main thread that it can help: Godot 4.8 can lock up for good when two threads
## read scripts that need each other (seen: a start in 200 to 1000 that froze; three arcade games at once, 1 load in 4). So:
## - never call load_threaded_request yourself, ask() here (a check says so);
## - what is asked for starts a frame later, when the frame that asked is done with its own loading;
## - before the main thread loads a place, now() or settle() lets the read that is on finish.

static var _kept := {}                    ## path -> what was read: it stays until somebody forget()s it
static var _waiting: Array[String] = []   ## asked for, in turn
static var _on := ""                      ## being read now


## Read this ahead, in its turn. Nothing happens if it's read, being read or no file.
static func ask(path: String) -> void:
	if path == "" or _kept.has(path) or is_reading(path) or not ResourceLoader.exists(path):
		return
	if ResourceLoader.has_cached(path):   # (somebody has it: hold on to it too)
		_kept[path] = load(path)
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


## It is needed now: what was read ahead, or read here and now. Null when there is no such file.
static func now(path: String) -> Resource:
	if _kept.has(path):
		return _kept[path]
	settle()
	_waiting.erase(path)
	if not _kept.has(path) and ResourceLoader.exists(path):
		_kept[path] = load(path)
	return _kept.get(path)


## The main thread is about to load a lot: the read that is on ends first (the rest keeps waiting).
static func settle() -> void:
	if _on == "":
		return
	_kept[_on] = ResourceLoader.load_threaded_get(_on)
	_on = ""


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
		settle()
	if _on == "" and not _waiting.is_empty():
		var next: String = _waiting.pop_front()
		if ResourceLoader.load_threaded_request(next) == OK:
			_on = next
	if not busy():
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(_on_frame)
