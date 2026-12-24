extends "res://tests/helpers/suite.gd"
## The trial of the game from behind him (scripts/third_person/, docs/design/third_person_talk.md), in its own small place.

const MODE := 40   # resources/modes/third_person.tres
# Spots in the place (scenes/third_person/third_person_place.tscn) where a camera behind him has little room. Moved something there: change it here.
const TIGHT := {"in the narrow passage": Vector3(34, 0.1, 14), "in a corner": Vector3(44, 0.1, 49), "with his back to a wall": Vector3(0, 0.1, 49.3),
	"under the low roof": Vector3(17, 0.1, -12), "beside a pillar": Vector3(-9, 0.1, 21)}


func sections() -> Array:
	return [
		section("thirdperson", "Third person: F5 there and back, the camera near walls, the crosshair tells the truth, nothing left behind", func() -> void: await _view_checks()).on_main(),
		section("thirdbody", "Third person: his poses, feet that stay on the floor, the sword's arc, what a dash leaves, turns in the air", func() -> void: await _body_checks()).on_main(),
	]


## Into the place, till he is seen from behind.
func _go_there() -> Node:
	await _switch_mode(MODE)
	var third = root.find_child("ThirdPerson", true, false)
	if third != null:
		await _until(func() -> bool: return third.on, 60)
	return third


func _press_f5() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F5
	key.keycode = KEY_F5
	key.pressed = true
	root.push_input(key)
	await _frames(3)


## What your first-person hands are drawn with: thing -> [layer, shadow].
func _hands(p) -> Dictionary:
	var out := {}
	for g: Node in get_nodes_in_group(WeaponModel.IN_FRONT):
		if g is GeometryInstance3D and p.is_ancestor_of(g):
			out[g] = [g.layers, g.cast_shadow]
	return out


func _view_checks() -> void:
	var third = await _go_there()
	var p = _p()
	_check_all("third person: its place starts from behind him", {"it is there": third != null, "it is on": third != null and third.on,
		"the camera behind him draws": third != null and root.get_camera_3d() == third.view, "he is there": third != null and third.body.visible})
	if third == null or not third.on:
		await _mode_back()
		return
	var away: Dictionary = _hands(p)
	await _press_f5()
	var first: Dictionary = _hands(p)
	_check_all("third person: F5 is first person again", {"your own camera draws": root.get_camera_3d() == p.camera, "he is gone": not third.body.visible,
		"your hands are back": third._hidden.is_empty() and not first.values().any(func(v: Array) -> bool: return v[0] == third.UNSEEN)}, {"hands": first.size()})
	_check_all("third person: from behind him your own hands aren't drawn", {"there were some": away.size() > 5,
		"none was": away.values().all(func(v: Array) -> bool: return v[0] == third.UNSEEN)}, {"hands": away.size()})
	await _press_f5()
	await _press_f5()
	var again: Dictionary = _hands(p)
	_check("third person: there and back changes nothing of your hands", again == first and third.switches == 4, [again.size(), first.size(), third.switches])
	await _press_f5()
	await _tight_spots(third, p)
	await _crosshair(third, p)
	await _mode_back()
	_check_all("third person: out of its place nothing of it is left", {"your own camera draws": root.get_camera_3d() == _p().camera,
		"nothing hangs on your camera": root.find_child("ThirdPersonStep", true, false) == null,
		"your hands are drawn": not _hands(_p()).values().any(func(v: Array) -> bool: return v[0] == 1 << 19)})


## Turning right round where there's no room: the camera is never in anything solid, and always sees him.
func _tight_spots(third, p) -> void:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.12
	var inside := []
	var hidden := []
	var near := []
	for spot: String in TIGHT:
		_put(p, TIGHT[spot])
		await _frames(10)
		var closest := 99.0
		for i in 60:
			p.rotate_y(TAU / 60.0)
			await _frames(1)
			var at: Vector3 = third.view.global_position
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = ball
			q.transform.origin = at
			q.collision_mask = Layers.SOLID
			q.exclude = [p.get_rid()]
			if not space.intersect_shape(q, 1).is_empty():
				inside.append("%s, turned %d" % [spot, i * 6])
			var ray := PhysicsRayQueryParameters3D.create(p.global_position + Vector3.UP * 1.5, at, Layers.SOLID, [p.get_rid()])
			if not third.view.letting_go_by and not space.intersect_ray(ray).is_empty():
				hidden.append("%s, turned %d" % [spot, i * 6])
			closest = minf(closest, at.distance_to(p.global_position + Vector3.UP * 1.5))
		near.append(snappedf(closest, 0.01))
	_check("third person: the camera is never in a wall", inside.is_empty(), inside)
	_check("third person: nothing solid is between the camera and him (but a pillar going by)", hidden.is_empty(), hidden)
	_check("third person: walls did push the camera in there", near.any(func(d: float) -> bool: return d < 2.5), near)


## What is under the crosshair is what his own eyes, where cuts and shots go out from, look at.
func _crosshair(third, p) -> void:
	_put(p, Vector3(0, 0.1, 44))
	var wrong := []
	var looked := 0
	for yaw: float in [0.0, 0.35, -0.5, 1.2, 2.4]:
		for pitch: float in [0.0, -0.35, 0.3]:
			p.rotation.y = yaw
			p.head.rotation.x = pitch
			await _frames(3)
			var eyes: Vector3 = p.camera.global_position
			var to: Vector3 = third.view.aims_at
			var on_screen: Vector2 = third.view.unproject_position(to) - root.get_visible_rect().size * 0.5
			var off := rad_to_deg((-p.camera.global_basis.z).angle_to(to - eyes))
			looked += 1
			if on_screen.length() > 2.0 or off > 0.2:
				wrong.append([yaw, pitch, on_screen, off])
	p.head.rotation.x = 0.0
	_check("third person: his eyes look at what is under the crosshair", wrong.is_empty() and looked == 15, wrong)


func _body_checks() -> void:
	var names: Array = ThirdPersonFigure.NAMES.map(func(n: StringName) -> String: return n)
	var files := Array(_files_in("res://resources/third_person/poses/", ".tres", 20)).map(func(f: String) -> String: return f.get_file().get_basename())
	names.sort()
	files.sort()
	_check("third person: every pose file is one he uses, and none is missing", names == files, [names.size(), files.size()])
	var third = await _go_there()
	if third == null or not third.on:
		_check("third person: he is there", false)
		await _mode_back()
		return
	var p = _p()
	p.buttons.always_read = true   # (no mouse is caught in a test)
	p.arsenal.set_weapon(Weapons.slot_of(&"sword"))
	await _frames(5)
	var short := await _feet_checks(third.body.him, p)
	await _cut_checks(third.body, p)
	await _dash_checks(third.body, p)
	await _turn_checks(third.body.him, p)
	for i in 2:
		short = maxf(short, third.body.him.falls_short[i])
	_check("third person: his hands reach what they hold", short < 0.03, short)
	await _mode_back()


## Running at your own speed, the foot that is down stays where it is. Returns how far a hand fell short of what it holds.
func _feet_checks(him, p) -> float:
	_put(p, Vector3(2, 0.1, 44))
	p.rotation.y = 0.0
	Input.action_press("move_forward")
	var short := 0.0
	var worst := 0.0
	var stood := [0, 0]
	var was := [Vector3.INF, Vector3.INF]
	for f in 90:
		await process_frame
		for i in 2:
			var at: Vector3 = (him.bones.global_transform * him.bones.get_bone_global_pose(10 + i * 4)).origin
			at.y = 0.0
			if not him.stride.stands[i]:
				was[i] = Vector3.INF
				continue
			if f > 30 and was[i] != Vector3.INF:
				worst = maxf(worst, at.distance_to(was[i]) * 60.0)
				stood[i] += 1
			was[i] = at
			short = maxf(short, him.falls_short[i])
	var speed: float = p.velocity.length()
	Input.action_release("move_forward")
	_check_all("third person: his feet don't slide on the floor when he runs", {"he ran": speed > 5.0, "both feet came down": stood[0] > 5 and stood[1] > 5,
		"they stayed there": worst < 0.3}, {"m/s he runs": speed, "m/s a foot slides at worst": worst})
	return short


func _cut_checks(body, p) -> void:
	_put(p, Vector3(-9, 0.1, 40))
	await _frames(15)
	var before: int = body.arcs.drawn
	await _cut(body)
	var made: int = body.arcs.drawn - before
	await _frames(int(body.arc_time * 60.0) + 12)
	var left: int = body.arcs.get_children().filter(func(c: Node) -> bool: return c is Node3D and c.visible).size()
	_check("third person: a cut leaves one arc in the air, and it goes away", made == 1 and left == 0, [made, left])
	body.arc = false
	before = body.arcs.drawn
	var turned: float = await _cut(body)
	_check_all("third person: its switch off, no arc, and he goes along with the cut all the same", {"no arc": body.arcs.drawn == before, "his chest turned": turned > 0.3}, {"radians": turned})
	body.arc = true


## One cut. Returns how far his chest turned in it (radians).
func _cut(body) -> float:
	await _frames(30)
	var from: float = body.him._now[BodyPose.CHEST].y
	var most := 0.0
	Input.action_press("fire")
	await _frames(3)
	Input.action_release("fire")
	for i in 14:
		await _frames(1)
		most = maxf(most, absf(body.him._now[BodyPose.CHEST].y - from))
	return most


func _dash_checks(body, p) -> void:
	for on: bool in [true, false]:
		body.ghosts = on
		_put(p, Vector3(-9, 0.1, 40))
		await _until(func() -> bool: return p.dash.charges >= 1.0, 200)
		var before: int = body.left_behind.left
		Input.action_press("move_forward")
		await _frames(4)
		Input.action_press("dash")
		var dashed := await _until(func() -> bool: return p.is_dashing(), 20)
		await _until(func() -> bool: return not p.is_dashing(), 60)
		Input.action_release("dash")
		Input.action_release("move_forward")
		var made: int = body.left_behind.left - before
		await _frames(int(body.ghosts_time * 60.0) + 6)
		var still: int = body.left_behind.get_children().filter(func(c: Node) -> bool: return c is Node3D and c.visible).size()
		if on:
			_check_all("third person: a dash leaves shapes of him behind, and they go away", {"he dashed": dashed, "some": made >= 3, "gone": still == 0}, {"left": made, "still there": still})
		else:
			_check_all("third person: its switch off, a dash leaves none", {"he dashed": dashed, "none": made == 0}, {"left": made})
	body.ghosts = true


## Off a wall he goes over once, and is upright again.
func _turn_checks(him, p) -> void:
	_put(p, Vector3(-9, 9.0, 40))
	await _frames(3)
	var before: int = him.flips
	p.wallrun.last_wall_normal = Vector3.RIGHT
	p.jumped.emit()
	var over := 1.0
	for i in 45:
		await _frames(1)
		over = minf(over, him._turned.y.y)
	_check_all("third person: he turns over in the air off a wall, and comes out upright", {"one turn": him.flips == before + 1, "he was upside down": over < -0.5,
		"he's upright": him._turned.y.y > 0.9 and not him.flipping()}, {"furthest over": over, "at the end": him._turned.y.y})
