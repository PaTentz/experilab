class_name StyleFound
extends RefCounted
## The style moves you have ever done: the style book in the Codex names these and shows the rest as ???. It stays on
## your disk for good: what you found, not a setting. StyleMeter adds to it.

const PATH := "user://style_book.json"   ## { move id: true }

static var path := PATH   ## (tests use a throwaway file: use_file)
static var _ids := {}
static var _loaded := false


## Have you ever done this move?
static func is_found(id: StringName) -> bool:
	_load()
	return _ids.has(String(id))


## You did these now: they're kept.
static func add(ids: Array[StringName]) -> void:
	_load()
	for id in ids:
		_ids[String(id)] = true
	if path == PATH and SafeFile.scripted_run():   # (a test or a tool would mark moves you never did)
		return
	SafeFile.write_text(path, JSON.stringify(_ids, "  "))


## (tests) Read and write another file from now on.
static func use_file(other: String) -> void:
	path = other
	_ids = {}
	_loaded = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(path):
		var data: Variant = SafeFile.read_json(path)
		if data is Dictionary:
			for k in data:
				_ids[String(k)] = true
