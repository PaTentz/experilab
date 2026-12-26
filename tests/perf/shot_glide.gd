extends SceneTree
## Do the enemies' plain shots look the same drawn all together (ShotField) as with a node each? Ten ticks a second, so that every tick is six
## frames, and every frame of the same scene is compared dot by dot: what the smoke tests can't see (they look at whole ticks). It films the old
## way twice first: those two must be the same, or the comparison is worth nothing.
##   godot --path . --resolution 320x180 --fixed-fps 60 -s tests/perf/shot_glide.gd -- --lab-defaults --no-mouse

const FRAMES := 110
const CLEARLY := 24   # (of 255: a dot is another one from here on)

var _field: GDScript
var _shot: GDScript
var _place: Node3D
var _tick := 0


class EachTick extends Node:
	var run: Callable

	func _physics_process(_delta: float) -> void:
		if run.is_valid():
			run.call()


func _initialize() -> void:
	await process_frame
	_field = load("res://scripts/projectiles/shot_field.gd")
	_shot = load("res://scripts/projectiles/shot.gd")
	Engine.physics_ticks_per_second = 10
	Engine.physics_jitter_fix = 0.0
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	ground.mesh = plane
	ground.position = Vector3(0, -3, -10)
	root.add_child(ground)
	var before := EachTick.new()   # (like you: its turn comes before the shots')
	root.add_child(before)
	before.run = func() -> void:
		if _tick == 9 or _tick == 12:   # (some, then all, become shots of their own)
			_field.call("make_real", Vector3(0, 0, -8), 3.0 if _tick == 9 else 99.0)
	var films := []
	for together: bool in [false, false, true]:
		films.append(await _film(together))
	for i in [1, 2]:
		_compare(films[0], films[i], ["the old way twice", "a node each / together"][i - 1])
	quit()


func _film(together: bool) -> Array:
	_field.set("on", together)
	var now := Engine.get_physics_frames()
	while Engine.get_physics_frames() == now:   # (each film starts right after a tick)
		await process_frame
	_place = Node3D.new()
	root.add_child(_place)
	_tick = 0
	_fire("orb", Vector3(-4, 1, -9), Vector3(3, 0, 0))
	var after := EachTick.new()   # (like a volley: its turn comes after the shots')
	after.run = _more
	_place.add_child(after)
	var film := []
	var most := 0
	for f in FRAMES:
		await process_frame   # (the picture of the frame before is done: that's the one get_image() waits for)
		film.append(root.get_texture().get_image().get_data())
		most = maxi(most, (_field.call("list") as Array).size())
	print("GLIDE %s: %d in the lists at most" % ["together" if together else "a node each", most])
	_place.free()
	await process_frame
	return film


# Every tick a few more, so the lists grow while they fly.
func _more() -> void:
	_tick += 1
	if _tick >= 14:
		return
	for i in 4:
		_fire("orb", Vector3(-5, -2 + i * 1.1, -8), Vector3(5, 0.2 * i, 0))
	_fire("bolt", Vector3(5, 2.5, -9), Vector3(-6, -1, 0))
	_fire("weaver", Vector3(5, -1.5, -9), Vector3(-5, 0, 0))
	if _tick % 3 == 0:
		_fire("heavy", Vector3(0, 3, -9), Vector3(0.5, -4, 0))


func _fire(kind: String, at: Vector3, velocity: Vector3) -> void:
	var def: Resource = load("res://resources/enemies/shots/%s.tres" % kind)
	if _field.call("fire", _place, def, null, null, at, velocity):
		return
	var s: Node3D = _shot.new()
	s.set("def", def)
	s.set("spawn_at", at)
	s.set("velocity", velocity)
	_place.add_child(s)


func _compare(a: Array, b: Array, what: String) -> void:
	var differ := 0
	var worst := 0
	for f in FRAMES:
		var one: PackedByteArray = a[f]
		var two: PackedByteArray = b[f]
		if one == two:
			continue
		var dots := 0
		for i in one.size():
			dots += int(absi(one[i] - two[i]) > CLEARLY)
		differ += int(dots > 0)
		worst = maxi(worst, dots)
	print("GLIDE %s: %d of %d frames differ, the worst in %d places" % [what, differ, FRAMES, worst])
