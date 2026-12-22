@tool
class_name HitKinds
extends RefCounted
## Finds the kinds of hit (HitKind files in resources/hit_kinds/) by id.

const DIR := "res://resources/hit_kinds"

static var _by_id := {}


## The kind called `id` (&"punch"); an empty one if there's no such file.
static func of(id: StringName) -> HitKind:
	if _by_id.is_empty():
		for f: String in ResourceLoader.list_directory(DIR):
			var found := BackgroundReader.here(DIR.path_join(f)) as HitKind
			if found != null:
				_by_id[found.id] = found
	var k: HitKind = _by_id.get(id)
	if k == null:
		k = HitKind.new()
		k.id = id
		_by_id[id] = k
	return k


## Every kind (Lab, codex, effect pickers).
static func all() -> Array[HitKind]:
	of(&"hit")
	var out: Array[HitKind] = []
	for k: HitKind in _by_id.values():
		if k.resource_path != "":
			out.append(k)
	return out
