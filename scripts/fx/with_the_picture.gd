class_name WithThePicture
extends RefCounted
## Particles (GPUParticles3D) that come and go while you play. As one comes into sight Godot asks the renderer whether it's asleep, and while the picture is
## drawn on a core of its own (Swarm.apart) the game then waits till that picture is done: some thousandths of a second, in the middle of a fight. Right before
## the next picture is made nobody has to wait: that's when these come into sight, so you see them just as soon.
## What they hang on may be shown and hidden as you like, as long as they're hidden themselves by then: shows(them, what they hang on is shown).

static var _due: Array = []   # those that come into sight with the next picture


static func shows(what: Node3D, on: bool) -> void:
	if what == null:
		return
	if not on:
		_due.erase(what)
		what.visible = false
	elif not what.visible and not _due.has(what):
		if not Swarm.apart:
			what.visible = true
			return
		_due.append(what)
		if not RenderingServer.frame_pre_draw.is_connected(WithThePicture._now):
			RenderingServer.frame_pre_draw.connect(WithThePicture._now, CONNECT_ONE_SHOT)


static func _now() -> void:
	for what: Variant in _due:
		if is_instance_valid(what):   # (it may have died since)
			(what as Node3D).visible = true
	_due.clear()
