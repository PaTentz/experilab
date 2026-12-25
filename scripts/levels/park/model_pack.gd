class_name ModelPack
extends Resource
## Models by name, in one file: a scene that needs many of them names this, and they are read along with it (in the background while the menu is up),
## not in the middle of a frame. The park's are in resources/park/.

@export var models: Dictionary[StringName, Mesh] = {}


func of(what: StringName) -> Mesh:
	assert(models.has(what), "No model called %s in %s" % [what, resource_path])
	return models.get(what)
