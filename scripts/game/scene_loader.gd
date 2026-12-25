class_name SceneLoader
extends RefCounted
## The places' scenes: read in the background while you are still somewhere else (the menu, a doorway, a fade), and kept
## once read, so coming back to VERTIGO out of a fight's door reads nothing again. Run builds from here; the menu, the Lab
## and the ways through ask ahead.

static var kept := {}   ## path -> PackedScene


## Start reading this scene in the background. A fade on its way waits for it while the screen is black.
static func warm(path: String) -> void:
	if path != "" and not kept.has(path) and not BackgroundReader.is_reading(path):
		BackgroundReader.ask(path)
		StartupLog.reading(path)


## The place this mode plays in, read ahead, and after it what it brings in by path.
static func warm_mode(id: int) -> void:
	var info := Modes.get_mode(id)
	if info != null:
		warm(info.scene)
		for path in info.read_ahead:
			BackgroundReader.ask(path)
		if info.painted != "":
			BackgroundReader.ask(info.painted)
			BackgroundReader.ask(PixelLook.HANDS)
		ComicLook.warm(info)


## A place's scene: kept, read ahead (waits for the end of it if need be) or read now. Null when there is no such file.
static func scene(path: String) -> PackedScene:
	if kept.has(path):
		return kept[path]
	var ps := BackgroundReader.now(path) as PackedScene
	BackgroundReader.forget(path)   # (it is kept here)
	if ps != null:
		kept[path] = ps
	return ps
