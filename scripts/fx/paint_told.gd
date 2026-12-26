class_name PaintTold
extends RefCounted
## What a thing's paint is told (its instance shader parameters), told to another thing too: a slice of it, its shadow, what's left of it. Done where the picture is
## made, and never asked back from there: while that's a processor core of its own (Swarm.apart), the game would stand still until the picture is finished.

## `to` hears what `from` was told about these.
static func copy(from: GeometryInstance3D, to: GeometryInstance3D, about: Array[StringName]) -> void:
	RenderingServer.call_on_render_thread(PaintTold._copy.bind(from.get_instance(), to.get_instance(), about))


static func _copy(from: RID, to: RID, about: Array[StringName]) -> void:
	for what in about:
		var v: Variant = RenderingServer.instance_geometry_get_shader_parameter(from, what)
		if v != null:
			RenderingServer.instance_geometry_set_shader_parameter(to, what, v)


## Each frame: the renderer's own thing `to` hears whatever `from` was told, but for what's in `but`. `told`: what it heard last, empty at first; only this touches it.
static func follow(from: RID, to: RID, told: Dictionary, but: Array[StringName]) -> void:
	RenderingServer.call_on_render_thread(PaintTold._follow.bind(from, to, told, but))


static func _follow(from: RID, to: RID, told: Dictionary, but: Array[StringName]) -> void:
	if told.is_empty():
		told[&""] = null   # (it was looked at)
		for p in RenderingServer.instance_geometry_get_shader_parameter_list(from):
			if not StringName(p["name"]) in but:
				told[StringName(p["name"])] = null
	for what: StringName in told:
		if what == &"":
			continue
		var v: Variant = RenderingServer.instance_geometry_get_shader_parameter(from, what)
		if v != null and not is_same(v, told[what]):
			told[what] = v
			RenderingServer.instance_geometry_set_shader_parameter(to, what, v)
