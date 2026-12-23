class_name AttackZones
extends RefCounted
## Where attacks can hurt you right now, for the Lab's hitbox view (show_attack_zones; DebugViz draws them).
## Whatever checks if it hits you (a swing's HitShape, a shot, a slit in the floor, a hazard, a liquid) says its
## shape here on the tick it checks. Off, the normal state, it costs nothing.

static var on := false
static var _zones: Array[Dictionary] = []   ## {"k": "cyl" / "sphere" / "box" / "line", "c": its middle (a cylinder's foot, where a line begins), "r" / "h" / "s" / "to": its size}
static var _tick := -1                      ## the physics tick those were checked on


static func sphere(at: Vector3, r: float) -> void:
	if on:
		_add({"k": "sphere", "c": at, "r": r})


static func box(at: Vector3, size: Vector3) -> void:
	if on:
		_add({"k": "box", "c": at, "s": size})


## Upright, around `at` (only its x and z), between two world heights.
static func cylinder(at: Vector3, r: float, y_low: float, y_high: float) -> void:
	if on:
		_add({"k": "cyl", "c": Vector3(at.x, y_low, at.z), "r": r, "h": y_high - y_low})


## From one place to another, any way it lies (a beam).
static func line(from: Vector3, to: Vector3, r: float) -> void:
	if on:
		_add({"k": "line", "c": from, "to": to, "r": r})


## The ones checked on this tick.
static func live() -> Array[Dictionary]:
	return _zones if _tick == Engine.get_physics_frames() else [] as Array[Dictionary]


static func _add(z: Dictionary) -> void:
	var tick := Engine.get_physics_frames()
	if tick != _tick:
		_zones.clear()
		_tick = tick
	_zones.append(z)
