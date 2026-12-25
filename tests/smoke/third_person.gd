extends "res://tests/helpers/suite.gd"
## The game from behind him (scripts/third_person/, docs/design/third_person_talk.md): the camera and how he moves, in its own small place. The choice, fights
## and guns: third_choice.gd.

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


## The hunter: these are his moves (hers: second_body.gd).
func _as_him(third) -> void:
	root.get_node("Lab").set_value("Your body", "who", PlayerBody.HUNTER)
	await _frames(20)
	_check("third person: these are the hunter's own checks", third.body.him != null and third.body.him.get_script().resource_path.get_file() == "third_person_figure.gd")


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
	_knocked(third, p)
	await _along_a_wall(third, p)
	await _past_an_edge(third, p)
	root.get_node("Settings").reset()
	await _mode_back()
	_check_all("third person: out of its place you're back in your own eyes", {"your own camera draws": root.get_camera_3d() == _p().camera,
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


## The view follows what shakes your own, also when you look straight down: it doesn't turn round.
func _knocked(third, p) -> void:
	var worst := 0.0
	for pitch: float in [0.0, -1.2, -1.5]:
		p.head.rotation.x = pitch
		var was: Vector3 = p.camera.rotation
		p.camera.rotation = Vector3(pitch - 0.2, p.rotation.y + 0.05, 0.0)   # (as CameraRig puts it together)
		third.view._look(p.camera)
		var look := Basis.from_euler(Vector3(pitch, p.rotation.y, 0.0))
		worst = maxf(worst, look.get_rotation_quaternion().angle_to(third.view.global_basis.get_rotation_quaternion()))
		p.camera.rotation = was
	p.head.rotation.x = 0.0
	_check("third person: a knock looking straight down doesn't spin the view", worst > 0.01 and worst < 0.3, worst)


## Along a wall, on his left and on his right, his head stays clear of the crosshair.
func _along_a_wall(third, p) -> void:
	var was: bool = p.wallrun.wallrun_enabled
	p.wallrun.wallrun_enabled = true
	for on: Array in [["on his left", Vector3(-34, 0.1, 22), 0.35], ["on his right", Vector3(-31, 0.1, 14), -0.35]]:
		_put(p, on[1])
		p.rotation.y = on[2]
		await _frames(25)
		Input.action_press("move_forward")
		await _frames(6)
		Input.action_press("jump")
		await _until(func() -> bool: return p.wallrun.active(), 90)
		var ran := 0
		var nearest := INF
		for i in 40:
			if p.wallrun.active():
				ran += 1
				var him = third.body.him
				var head: Vector3 = third.view.global_transform.affine_inverse() * (him.figure.global_transform * ((him._head as Transform3D) * Vector3(0.0, 0.14, 0.0)))
				if ran > 15:
					nearest = minf(nearest, rad_to_deg(Vector3.FORWARD.angle_to(head)))
			await _frames(1)
		Input.action_release("jump")
		Input.action_release("move_forward")
		_check_all("third person: along a wall %s his head stays clear of the crosshair" % on[0], {"he ran along it": ran > 20, "clear": nearest > 5.0 and nearest < 90.0},
			{"frames": ran, "degrees off it at least": nearest})
	p.wallrun.wallrun_enabled = was
	p.rotation.y = 0.0


## Falling close past the top of a wall, the camera stays over his shoulder.
func _past_an_edge(third, p) -> void:
	_put(p, Vector3(-37.6, 14.5, 7.6))
	p.rotation.y = 0.35
	await _frames(1)
	third.view.fresh()
	p.velocity = Vector3(-3.4, -6.3, -9.4)
	Input.action_press("move_forward")
	var view = third.view
	var space: PhysicsDirectSpaceState3D = view.get_world_3d().direct_space_state
	var least := INF
	var inside := false   # (where he'll be if he goes on like this, the camera has no room behind him: it's the ledge)
	for i in 30:
		await _frames(1)
		least = minf(least, view._over.x)
		var him: Vector3 = p.global_position + Vector3.UP * (view._high - 0.15)
		var soon: Vector3 = view._go(space, him, p.velocity * view.LOOKS_AHEAD) + Basis(Vector3.UP, p.rotation.y).x * view.side
		inside = inside or view._free(space, soon, view.global_basis.z * 3.8) < 0.5
	Input.action_release("move_forward")
	p.rotation.y = 0.0
	_check_all("third person: falling close past an edge the view doesn't swing aside", {"the edge was near": inside, "still over his shoulder": least > view.side * 0.9}, {"metres to his right at least": least})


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
	await _as_him(third)
	var p = _p()
	p.buttons.always_read = true   # (no mouse is caught in a test)
	p.arsenal.set_weapon(Weapons.slot_of(&"sword"))
	await _frames(5)
	_bounce_checks()
	_no_snap_checks()
	_flow_checks()
	_whole_body_checks()
	await _alive_checks(third.body, p)
	var short := await _feet_checks(third.body.him, p)
	await _cut_checks(third.body, p)
	await _past_him_checks(third.body, p)
	await _broken_cut_checks(third.body, p)
	await _dash_checks(third.body, p)
	await _turn_checks(third.body.him, p)
	await _double_jump_checks(third.body.him, p)
	await _climb_checks(third.body, p)
	await _crouch_checks(third.body.him, p)
	await _dive_checks(third.body, p)
	await _broken_off_checks(third.body.him, p)
	_check("third person: what's painted on the floor isn't painted on him", third.body.him.figure.find_children("*", "GeometryInstance3D", true, false).all(
		func(g: Node) -> bool: return (g as GeometryInstance3D).layers & Layers.WORLD == 0))
	for i in 2:
		short = maxf(short, third.body.him.falls_short[i])
	_check("third person: his hands reach what they hold", short < 0.03, short)
	await _wades_checks(third.body, p)
	root.get_node("Lab").set_value("Your body", "who", PlayerBody.KERES)
	await _frames(20)
	await _past_him_checks(third.body, p, "third person, Keres")
	root.get_node("Lab").set_value("Your body", "who", null)
	await _mode_back()


## In water so shallow that he swims with his feet on the bottom: he stands and runs there, as on any floor.
func _wades_checks(body, p) -> void:
	var pool = (load("res://scenes/level_kit/liquids/water.tscn") as PackedScene).instantiate()
	root.add_child(pool)
	pool.global_position = Vector3(0, 0, 40)
	var there: Array[Rect2] = [Rect2(-10, -30, 20, 40)]
	pool.rects = there
	pool.top = 1.33
	pool.depth = 1.33
	await _frames(4)
	_put(p, Vector3(0, 0.05, 40))
	p.rotation.y = 0.0
	await _frames(60)
	var both := 0
	var stands := 0
	for i in 30:
		await _frames(1)
		if p.swim.swimming() and p.is_on_floor():
			both += 1
			stands += int(body._state.on_floor)
	pool.queue_free()
	await _frames(20)
	_check_all("third person: swimming with his feet on the bottom he stands on it", {"he did": both > 10, "he stands": stands == both}, {"frames": [both, stands]})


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


## Three cuts in a row, running: on its way back to his side the blade goes round him, not through him.
func _past_him_checks(body, p, me := "third person") -> void:
	_put(p, Vector3(2, 0.1, 44))
	await _frames(20)
	Input.action_press("move_forward")
	var him = body.him
	var nearest := INF
	var back := 0
	var made := {}
	for i in 200:
		if i % 10 == 0:
			Input.action_press("fire")
		elif i % 10 == 5:
			Input.action_release("fire")
		await process_frame
		var s = body._state
		if s.act != "swing" or s.swing == null or s.act_t > s.act_length:
			continue
		if s.act_t < s.swing.cuts_till():
			made[s.swing.step] = true
			continue
		back += 1
		var blade: Transform3D = him.figure.global_transform.affine_inverse() * him.held.global_transform
		var along := blade.basis.y.normalized()
		var two := Geometry3D.get_closest_points_between_segments(blade.origin + along * 0.12, blade.origin + along, him._pelvis.origin, him._head.origin)
		nearest = minf(nearest, two[0].distance_to(two[1]))
		if made.size() >= 3 and s.act_t > s.act_length - 0.03:
			break
	Input.action_release("fire")
	Input.action_release("move_forward")
	await _frames(30)
	_check_all(me + ": after a cut the blade goes round the body, not through it", {"he cut": made.size() >= 3, "it came back": back > 10, "round him": nearest > 0.09},
		{"different cuts": made.size(), "metres from his spine at least": nearest})


## A punch in the middle of a cut: the blade goes back to his side bit by bit. His guard right after a cut: up from where the blade is.
func _broken_cut_checks(body, p) -> void:
	_put(p, Vector3(-9, 0.1, 40))
	await _frames(40)
	var him = body.him
	Input.action_press("fire")
	await _until(func() -> bool: return body._state.act == "swing" and body._state.act_t < 0.1, 20)
	Input.action_release("fire")
	await _until(func() -> bool: return body._state.act_t > body._state.swing.cuts_till() + 0.03, 20)
	var at: Vector3 = him._from_chest().affine_inverse() * him._blade_at.origin
	body._act("punch")
	await process_frame
	await process_frame
	var just: Vector3 = him._from_chest().affine_inverse() * him._blade_at.origin
	await _frames(20)
	var rest: Vector3 = him._from_chest().affine_inverse() * him._blade_at.origin
	_check_all("third person: a punch breaks off a cut without the blade jumping to his side", {"it had a way to go": at.distance_to(rest) > 0.3, "it's still on its way": just.distance_to(rest) > 0.12},
		{"metres from his side": [at.distance_to(rest), just.distance_to(rest)]})
	await _frames(30)
	Input.action_press("fire")
	await _until(func() -> bool: return body._state.act == "swing" and body._state.act_t < 0.1, 20)
	Input.action_release("fire")
	Input.action_press("aim")
	var guards := await _until(func() -> bool: return body._state.guard, 60)
	await process_frame
	_check_all("third person: his guard goes up right after a cut", {"it's up": guards, "and he's done cutting": body._state.act_t >= body._state.act_length and him._spin.turning()}, {})
	Input.action_release("aim")
	await _frames(20)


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


## Running he goes up and down a little with his steps, the same at any number of frames a second.
func _bounce_checks() -> void:
	var high := {}
	for fps: int in [60, 240]:
		high[fps] = _goes_up_and_down(fps, 1.0)
	var none := _goes_up_and_down(60, 0.0)
	_check_all("third person: he goes up and down a little when he runs, the same at 60 and 240 frames a second", {"he does": high[60] > 0.02, "a little": high[60] < 0.06,
		"the same": absf(high[60] - high[240]) < 0.006, "set to 0, next to nothing": none < 0.01}, {"metres": high, "set to 0": none})


## One move breaking off another: he goes from one into the next, he doesn't jump there in one frame.
func _no_snap_checks() -> void:
	var him := ThirdPersonBody.FIGURE.instantiate() as ThirdPersonFigure
	root.add_child(him)
	him.fresh()
	var s := ThirdPersonFigure.Doing.new()
	s.on_floor = false
	var was := Quaternion.IDENTITY
	var most := 0.0
	var over := 1.0
	for f in 360:   # (at 240 frames a second: a turn, another one in the middle of it, and he lands in the middle of that)
		if f == 20 or f == 60:
			him.flip(Vector3.RIGHT, -1.0, 0.42)
		if f == 100:
			him.landed(8.0)
			s.on_floor = true
		him.stand(s, 1.0 / 240.0)
		him.reach(1.0 / 240.0)
		var now: Quaternion = him._turned.get_rotation_quaternion()
		most = maxf(most, was.angle_to(now))
		over = minf(over, him._turned.y.y)
		was = now
	_check_all("third person: a turn in the air broken off by another one or by the floor runs out, it doesn't snap", {"he was upside down": over < -0.5, "no snap": most < 0.5,
		"upright at the end": him._turned.y.y > 0.99}, {"radians in one frame at most": most})
	him._cut_from = Transform3D.IDENTITY
	him._goes_round = Quaternion.IDENTITY
	most = 0.0
	was = him._into_cut(Transform3D(Basis(Vector3.UP, PI * 0.8)), 0.5).basis.get_rotation_quaternion()
	for i in 70:   # (its cut turns on, past half a turn away from where it was)
		var now := him._into_cut(Transform3D(Basis(Vector3.UP, PI * (0.8 + 0.01 * i))), 0.5).basis.get_rotation_quaternion()
		most = maxf(most, was.angle_to(now))
		was = now
	_check("third person: half a turn from its cut, the blade keeps to the way round it took", most < 0.1, most)
	him.free()


## From one move into the next, at 180 frames a second: his elbows, knees and feet go there, they never jump. (A sudden change of speed: how far
## a part is from where it would have been, going on as it went.)
func _flow_checks() -> void:
	var him := ThirdPersonBody.FIGURE.instantiate() as ThirdPersonFigure
	root.add_child(him)
	him.fresh()
	var s := ThirdPersonFigure.Doing.new()
	s.on_floor = true
	var moves := {   # what he does, each for so many frames
		"stands": [60, func() -> void: s.velocity = Vector3.ZERO],
		"runs": [120, func() -> void: s.velocity = Vector3(0.0, 0.0, -12.0)],
		"turns right round": [90, func() -> void: s.velocity = Vector3(0.0, 0.0, 12.0)],
		"slides": [90, func() -> void: s.velocity = Vector3(0.0, 0.0, -16.0); s.sliding = true],
		"runs on": [90, func() -> void: s.velocity = Vector3(0.0, 0.0, -12.0); s.sliding = false],
		"jumps": [60, func() -> void: s.velocity = Vector3(0.0, 14.0, -12.0); s.on_floor = false],
		"falls": [70, func() -> void: s.velocity = Vector3(0.0, -14.0, -12.0)],
		"slams": [50, func() -> void: s.velocity = Vector3(0.0, -38.0, 0.0); s.slamming = true],
		"dashes": [40, func() -> void: s.velocity = Vector3(30.0, 0.0, 0.0); s.slamming = false; s.dash = 1.0],
		"stands again": [60, func() -> void: s.velocity = Vector3.ZERO; s.dash = 0.0; s.on_floor = true],
	}
	var parts := {"right elbow": 5, "left elbow": 7, "right knee": 9, "left knee": 13, "right foot": 10, "left foot": 14}
	var worst := {}
	var far := {}
	var one := {}
	var two := {}
	for move: String in moves:
		moves[move][1].call()
		for f: int in moves[move][0]:
			him.stand(s, 1.0 / 180.0)
			him.reach(1.0 / 180.0)
			for part: String in parts:
				var at: Vector3 = (him.bones.global_transform * him.bones.get_bone_global_pose(parts[part])).origin
				if two.has(part):
					var jump: float = (at - 2.0 * one[part] + two[part]).length()
					if jump > 0.12:
						worst["%s, he %s" % [part, move]] = maxf(worst.get("%s, he %s" % [part, move], 0.0), jump)
					far[part] = maxf(far.get(part, 0.0), (at - him.global_position).length())
				if one.has(part):
					two[part] = one[part]
				one[part] = at
	him.free()
	_check("third person: from one move into the next his elbows, knees and feet never jump", worst.is_empty() and far.size() == 6, worst)


## Standing still he cuts three times: his body never stops dead in it, and his coat flies out with his hips.
func _alive_checks(body, p) -> void:
	var him: ThirdPersonFigure = body.him
	_put(p, Vector3(0, 0.1, 44))
	await _frames(40)
	var still := 0
	var longest := 0
	var cuts := 0
	var flies := 0.0
	for i in 3:
		Input.action_press("fire")
		cuts += int(await _until(func() -> bool: return body._state.act == "swing" and body._state.act_t < 0.1, 30))
		Input.action_release("fire")
		var was := him._lean
		while body._state.act_t < body._state.act_length:
			await process_frame
			still = 0 if him._lean.distance_to(was) > 0.0015 else still + 1
			longest = maxi(longest, still)
			was = him._lean
			flies = maxf(flies, absf(him._blow.x))
		await _frames(6)
	_check_all("third person: a cut goes on through all of him, he's never still in it, and his coat flies out", {"he cut": cuts == 3, "never still": longest < 4, "his coat": flies > 0.35}, {"frames still": longest, "coat": flies})


## What he does, all of him does: he leans the way he runs, a broken guard and a killing blow tear him open before he folds over, a punch goes in with his
## hips, and along the hook's chain he rolls and gets his knees up to land.
func _whole_body_checks() -> void:
	var left := _acts(func(s, _t: float) -> void: s.velocity = Vector3(-10, 0, 0), [1.0])[0] as PackedVector3Array
	var right := _acts(func(s, _t: float) -> void: s.velocity = Vector3(10, 0, 0), [1.0])[0] as PackedVector3Array
	var lean := [left[BodyPose.CHEST].z, right[BodyPose.CHEST].z]
	var hips := [left[BodyPose.HIPS].y, right[BodyPose.HIPS].y]
	_check_all("third person: running sideways all of him leans and turns that way", {"he leans": lean[0] - lean[1] > 0.35, "his hips turn": hips[0] - hips[1] > 0.8}, {"chest": lean, "hips": hips})
	var broken := _acts(func(s, _t: float) -> void: s.broken = 1.0, [0.0, 0.14, 0.55])   # (his guard is broken for 0.8 s, the last 0.25 he straightens up)
	var killed := _acts(func(s, _t: float) -> void:
		s.dead = true
		s.lying = true, [0.0, 0.14, 1.2])
	for row: Array in [["a broken guard", broken], ["what kills him", killed]]:
		var bow: Array = row[1].map(func(a: PackedVector3Array) -> float: return a[BodyPose.CHEST].x)
		_check_all("third person: %s tears him open, then he folds over" % row[0], {"thrown back": bow[1] > bow[0] + 0.15, "folded over": bow[2] < -0.45}, {"chest": bow})
	var punch := _acts(func(s, t: float) -> void:
		s.act = "punch"
		s.act_t = t, [0.0, 0.1])
	_check_all("third person: his hips and his shoulders go in with a punch", {"his hips": punch[1][BodyPose.HIPS_AT].z < punch[0][BodyPose.HIPS_AT].z - 0.08,
		"his shoulders": punch[1][BodyPose.CHEST].y < punch[0][BodyPose.CHEST].y - 0.4}, {"before": [punch[0][BodyPose.HIPS_AT], punch[0][BodyPose.CHEST]], "in it": [punch[1][BodyPose.HIPS_AT], punch[1][BodyPose.CHEST]]})
	var flies := func(s, t: float) -> void:
		s.on_floor = false
		s.pulled = true
		s.velocity = Vector3(0, 9, -18)
		s.rope = Vector3(0, 11.3, -20) * maxf(1.0 - t, 0.02)
	var fly := _acts(flies, [0.05, 0.45, 0.75, 0.97])
	var straight_up := _acts(func(s, t: float) -> void:
		flies.call(s, t)
		s.velocity = Vector3(0, 20, 0)
		s.rope = Vector3(0, 1.3 + 20.0 * maxf(1.0 - t, 0.02), -0.1), [0.45, 0.97])
	var turns: Array = fly.map(func(a: PackedVector3Array) -> float: return a[BodyPose.HIPS].y)
	_check_all("third person: along the hook's chain he rolls, and his knees come up before he's there", {"he rolls": turns.max() - turns.min() > 0.25,
		"his back foot comes up under him": fly[3][BodyPose.FOOT_L].y > fly[1][BodyPose.FOOT_L].y + 0.2,
		"straight up too": straight_up[1][BodyPose.FOOT_L].y > straight_up[0][BodyPose.FOOT_L].y + 0.2}, {"hips": turns, "back foot": fly.map(func(a: PackedVector3Array) -> Vector3: return a[BodyPose.FOOT_L])})


## He alone with the sword, stood still for a second, then `what`.call(what he does, seconds into it) every frame: where every part of him is at those seconds.
func _acts(what: Callable, at: Array) -> Array:
	var him := ThirdPersonBody.FIGURE.instantiate() as ThirdPersonFigure
	root.add_child(him)
	var sword := Weapons.def(Weapons.slot_of(&"sword"))
	var model := sword.make_friend_model()
	him.held.add_child(model)
	him.hold(sword, model)
	him.fresh()
	var s := ThirdPersonFigure.Doing.new()
	for f in 60:
		him.stand(s, 1.0 / 60.0)
		him.reach(1.0 / 60.0)
	var out := []
	var t := 0.0
	while out.size() < at.size():
		if t >= at[out.size()]:
			out.append(him._now.duplicate())
		t += 1.0 / 60.0
		what.call(s, t)
		him.stand(s, 1.0 / 60.0)
		him.reach(1.0 / 60.0)
	him.free()
	return out


## How far his head goes up and down (metres) in a second of running at 10 m/s.
func _goes_up_and_down(fps: int, bounce: float) -> float:
	var him := ThirdPersonBody.FIGURE.instantiate() as ThirdPersonFigure
	him.bounce = bounce
	root.add_child(him)
	him.fresh()
	var s := ThirdPersonFigure.Doing.new()
	s.velocity = Vector3(0.0, 0.0, -10.0)
	var low := INF
	var high := -INF
	for f in fps * 2:
		him.stand(s, 1.0 / fps)
		him.reach(1.0 / fps)
		if f >= fps:
			var y: float = him._head.origin.y
			low = minf(low, y)
			high = maxf(high, y)
	him.free()
	return high - low


## Jumping again in the air he goes over once.
func _double_jump_checks(him, p) -> void:
	var was: bool = p.double_jump.double_jump
	p.double_jump.double_jump = true
	_put(p, Vector3(-9, 0.1, 40))
	await _frames(20)
	var before: int = him.flips
	var again := [0]
	var count := func() -> void: again[0] += 1
	p.double_jumped.connect(count)
	for i in 2:
		Input.action_press("jump")
		await _frames(3)
		Input.action_release("jump")
		await _frames(10)
	p.double_jumped.disconnect(count)
	p.double_jump.double_jump = was
	_check("third person: a double jump turns him over once", again[0] == 1 and him.flips == before + 1, [again[0], him.flips - before])


## Up a ledge, straight and at a slant: his left hand is on its edge (Up/Block1 in the place: its top at 1.4, its near side at z 31.5), and he faces the way he goes over it.
func _climb_checks(body, p) -> void:
	var was := [p.mantle.mantle_enabled, p.mantle.mantle_from_ground]
	p.mantle.mantle_enabled = true
	p.mantle.mantle_from_ground = true
	for from: Array in [["straight", Vector3(14, 0.1, 36), 0.0], ["at a slant", Vector3(15.6, 0.1, 36), 0.6]]:
		_put(p, from[1])
		p.rotation.y = from[2]
		await _frames(25)
		Input.action_press("move_forward")
		var climbed := await _until(func() -> bool: return p.mantle.active(), 90)
		var nearest := INF
		var turned := -1.0
		for i in 60:
			var him = body.him
			if p.mantle.active() and p.mantle.phase_t() > 0.5:
				turned = maxf(turned, absf(angle_difference(body.facing, from[2])))
			if him._hand_for[1] == &"edge" and p.mantle.active():
				var hand: Vector3 = him.figure.global_transform * (him._hand_at[1] as Transform3D).origin
				nearest = minf(nearest, absf(hand.y - 1.4) + absf(hand.z - 31.5) + him.falls_short[1])
			await _frames(1)
			if not p.mantle.active():
				break
		Input.action_release("move_forward")
		_check_all("third person: he climbs a ledge with his hand on its edge, facing it (%s)" % from[0], {"he climbed": climbed, "his hand was on it": nearest < 0.12, "facing it": turned >= 0.0 and turned < 0.3},
			{"metres from the edge at best": nearest, "radians turned away": turned})
		await _until(func() -> bool: return p.is_on_floor(), 60)
	p.rotation.y = 0.0
	p.mantle.mantle_enabled = was[0]
	p.mantle.mantle_from_ground = was[1]


## Low and slow he walks: one foot after the other, he doesn't glide.
func _crouch_checks(him, p) -> void:
	_put(p, Vector3(2, 0.1, 44))
	await _frames(5)
	Input.action_press("slide")
	await _frames(12)
	Input.action_press("move_forward")
	var steps := [0, 0]
	var low := true
	var was := [false, false]
	for f in 80:
		await _frames(1)
		low = low and p.is_low() and not p.sliding
		for i in 2:
			if him.stride.stands[i] and not was[i] and him._steps >= 1.0:
				steps[i] += 1
			was[i] = him.stride.stands[i]
	Input.action_release("move_forward")
	Input.action_release("slide")
	await _frames(5)
	_check_all("third person: crouched he walks, he doesn't glide", {"he was low": low, "both feet stepped": steps[0] > 0 and steps[1] > 0}, {"steps": steps})


## The sword's dive is his slam, blade down: no cut, no arc.
func _dive_checks(body, p) -> void:
	var st = p.sword.st
	var was: bool = st.plunge
	st.plunge = true
	_put(p, Vector3(-9, 14.0, 40))
	p.head.rotation.x = -1.35
	await _frames(3)
	var before: int = body.arcs.drawn
	Input.action_press("fire")
	var dived := await _until(func() -> bool: return p.slam.active(), 20)
	Input.action_release("fire")
	await _frames(6)
	var down: float = body.him.held.global_basis.y.normalized().y
	var dives: bool = body._state.dives and p.slam.active()
	var made: int = body.arcs.drawn - before
	p.head.rotation.x = 0.0
	st.plunge = was
	await _until(func() -> bool: return p.is_on_floor(), 90)
	_check_all("third person: the sword's dive goes blade down and is no cut", {"he dived": dived and dives, "blade down": down < -0.8, "no arc": made == 0}, {"the blade points": down, "arcs": made})


## A turn in the air ends when he does something else: slamming, he's upright at once.
func _broken_off_checks(him, p) -> void:
	_put(p, Vector3(-9, 16.0, 40))
	await _frames(3)
	him.flip(Vector3.RIGHT, -1.0, 0.8)
	await _frames(20)
	var over: float = him._turned.y.y
	Input.action_press("slide")
	var slammed := await _until(func() -> bool: return p.slam.active(), 20)
	Input.action_release("slide")
	await _frames(12)
	var after: float = him._turned.y.y
	var still: bool = him.flipping()
	var falling: bool = p.slam.active()
	await _until(func() -> bool: return p.is_on_floor(), 90)
	_check_all("third person: a slam ends his turn in the air", {"he was over": over < 0.3, "he slammed": slammed and falling, "it ended": not still and after > 0.8}, {"upright then": over, "after": after})
