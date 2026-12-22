class_name SceneLoader
extends RefCounted
## The places' scenes: read in the background while you are still somewhere else (the menu, a doorway, a fade), and kept
## once read, so coming back to VERTIGO out of a fight's door reads nothing again. Run builds from here; the menu, the Lab
## and the ways through ask ahead.

static var kept := {}   ## path -> PackedScene


## Start reading this scene in the background. A fade on its way waits for it while the screen is black.
static func warm(path: String) -> void:
	if path != "" and not kept.has(path) and ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_request(path)
		StartupLog.reading(path)
		Transition.wait_for_read(path)


## The place this mode plays in, read ahead.
static func warm_mode(id: int) -> void:
	var info := Modes.get_mode(id)
	if info != null and info.is_kit():
		warm(info.fight_arena)
	elif info != null and not info.arena().is_empty():
		warm(info.arena()[1])


## A place's scene: kept, read ahead (waits for the end of it if need be) or read now. Null when there is no such file.
static func scene(path: String) -> PackedScene:
	if kept.has(path):
		return kept[path]
	var ps: PackedScene
	if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ps = ResourceLoader.load_threaded_get(path) as PackedScene
	if ps == null and ResourceLoader.exists(path):
		ps = load(path) as PackedScene
	if ps != null:
		kept[path] = ps
	return ps
