extends "res://tests/helpers/suite.gd"
## How talking and the E work, whoever it is: words that never lie on each other, a talk you can run about in, the E on the thing it works on.
## (What each person says and does: npcs.gd.)


func sections() -> Array:
	return [
		section("talking", "People's words never lie on each other, a talk goes on while you run, and the E is on the thing it's for", func() -> void: await _talking_checks()).on_main(),
	]


func _talking_checks() -> void:
	await _switch_mode(7, 12)
	var talk = root.get_node("Talk")
	var player = get_first_node_in_group("player")
	var park = current_scene.find_child("LeprechaunPark", true, false)
	var c = current_scene.find_child("Consultant", true, false)
	player.invulnerable = true
	c.barks = false
	c.mind.from_dict({})
	_room_checks(talk.passing)
	await _crowd_checks(talk, player, park)
	await _e_checks(talk, player, park, c)
	await _run_checks(talk, player, c)
	await _hurry_checks(talk, player, c)
	await _behind_checks(talk, player, c)
	await _mode_back(10)


## Where a bubble goes when its place is taken.
func _room_checks(passing) -> void:
	var view: Rect2 = passing.inside(Vector2(1152, 648))
	var want := Rect2(500, 300, 200, 50)
	var taken: Array[Rect2] = []
	var free: Vector2 = passing.room_for(want, taken, view)
	var spots: Array[Rect2] = []
	for i in 8:
		var at: Vector2 = passing.room_for(want, taken, view)
		if at.is_finite():
			spots.append(Rect2(at, want.size))
			taken.append(spots[-1])
	var apart := true
	for a in spots.size():
		for b in range(a + 1, spots.size()):
			apart = apart and not spots[a].intersects(spots[b])
	var all: Array[Rect2] = [view]
	_check_all("talking: a bubble with its place taken goes up or aside, never down over who says it, and waits when there's no room near", {
		"its own place while that's free": free == want.position,
		"most of eight at the same head find room": spots.size() >= 5,
		"none on another": apart,
		"none lower than its place": spots.all(func(r: Rect2) -> bool: return r.position.y <= want.position.y),
		"all on the screen, off your health": spots.all(func(r: Rect2) -> bool: return view.encloses(r)),
		"no room at all: it waits": not passing.room_for(want, all, view).is_finite(),
	}, {"found room": spots.size()})


## Seven leprechauns round you all talking, you strafing and turning, then in a talk with one: every frame, nothing lies on anything.
func _crowd_checks(talk, player, park) -> void:
	park.grab_delay = 9999.0
	park.bark_every = 9999.0
	var here := Vector3(-14, 0.05, 104)
	var near: Array = park.leps.slice(0, 7)
	var most := {"passing": 0, "in a talk": 0}
	var over := {"passing": 0, "in a talk": 0}
	var faces := 0
	var lines := ["Short one.", "A line of a usual length, for a leprechaun.", "And one that is a good deal longer than that, so it takes two or three rows and has to go somewhere."]
	var had_answers := false
	for part: String in most:
		_put(player, here)
		player.head.rotation.x = -0.2
		player.rotation.y = 0.0
		for i in near.size():
			near[i]._leave_spot()
			near[i].global_position = here + Vector3(-2.4 + i * 0.8, 0, -3.0 - (i % 2) * 0.8)
			near[i].state = "follow"
			near[i].noticed = true
		await _frames(10)
		if part == "in a talk":
			Input.action_release("move_left")
			Input.action_release("move_right")
			near[3].interact(player)
			had_answers = (await _talk_to_answers(talk)).size() == 2
			await process_frame   # (the first picture with the talk in it)
		for f in 150:
			for i in near.size():
				if not near[i].talking and not near[i]._bark.saying():
					near[i].show_line(lines[i % 3])
			if part == "passing":
				Input.action_press("move_left" if f % 60 < 30 else "move_right")
				Input.action_release("move_right" if f % 60 < 30 else "move_left")
			player.rotation.y += sin(f * 0.05) * 0.01
			await process_frame
			var rects: Array[Rect2] = talk.taken()
			var up := 0
			for l in near:
				var box = talk.passing.box_of(l._bark)
				if box != null:
					up += 1
					rects.append(box.get_rect())
					faces += int(box.get_rect().has_point(box.points_at + Vector2(0, 3)))
			most[part] = maxi(most[part], up)
			for a in rects.size():
				for b in range(a + 1, rects.size()):
					over[part] += int(rects[a].grow(-1.0).intersects(rects[b].grow(-1.0)))
	Input.action_release("move_left")
	Input.action_release("move_right")
	talk.stop(true)
	_check_all("talking: a crowd all talking at once, you strafing and turning: no words on other words, on the E, on a face, on the talk or on your answers", {
		"four or more at once (or it proves nothing)": most["passing"] >= 4,
		"two or more while you talk": most["in a talk"] >= 2,
		"the talk had its answers up": had_answers,
		"none on another": over["passing"] == 0,
		"none on the talk": over["in a talk"] == 0,
		"none on the head of who says it": faces == 0,
	}, {"at once": most, "over": over, "on a head": faces})
	for l in park.leps:
		l.hide_line()
		l.snub_t = 9999.0
		l.noticed = false
	await _frames(3)


## The E: on the thing, with its name; under the crosshair with the thing off the screen; pressed a moment too soon it still counts.
func _e_checks(talk, player, park, c) -> void:
	var widget = root.find_child("InteractPrompt", true, false)
	var one = park.leps[2]
	one.state = "go"
	one.global_position = Vector3(20, 0, 118)
	_put(player, Vector3(20, 0.05, 120))
	await _frames(2)
	_aim_at(player, one.interact_point() + Vector3(0.7, 0.6, 0.0))
	await _frames(3)
	var screen: Vector2 = root.get_visible_rect().size
	var on_it: Vector2 = root.get_camera_3d().unproject_position(one.interact_point())
	var mark: Rect2 = widget.on_screen
	var words: String = player.interactor.prompt_words()
	var held: bool = player.interactor.current == one
	var beside: bool = absf(mark.get_center().x - on_it.x) < 30.0 and mark.position.y > on_it.y and mark.get_center().y - on_it.y < 80.0 and on_it.distance_to(screen * 0.5) > 40.0
	player.rotation.y += PI   # (right by it: you can still use it with your back to it)
	one.global_position = player.global_position + player.global_basis.z * 0.4
	await _frames(3)
	var behind: Rect2 = widget.on_screen
	var under: bool = player.interactor.current == one and absf(behind.get_center().x - screen.x * 0.5) < 2.0 and behind.position.y > screen.y * 0.5
	one.interact(player)
	await _talk_to_answers(talk)
	await _frames(2)
	var gone: bool = talk.is_open and not widget.on_screen.has_area()
	talk.stop(true)
	await _frames(2)
	_check_all("talking: the E is on the thing it's for and says who, under the crosshair with that off the screen, and not there while you talk", {
		"you're looking past it, at one in reach": held, "its name": words == "talk to " + one.mind.name, "on it": beside, "behind you: under the crosshair": under, "gone in a talk": gone},
		{"thing": on_it, "E": mark, "behind": behind, "words": words})
	# An E pressed a little before he's in reach.
	var far: Vector3 = c.global_position + Vector3(0, 0.1, -9.0)
	var near: Vector3 = c.global_position + Vector3(0, 0.1, -2.5)
	var got := {}
	for wait: float in [0.1, 0.6]:
		_put(player, far)
		_aim_at(player, c.interact_point())
		await _frames(3)
		var none: bool = player.interactor.current == null
		await _press_e()
		await _frames(int(wait * 60.0))
		var not_yet: bool = not talk.is_open
		_put(player, near)
		await _frames(6)
		got[wait] = [none and not_yet, talk.is_open]
		talk.stop(true)
		await _frames(2)
	_check_all("talking: an E pressed just before he's in reach counts as you get there; one from long before doesn't", {
		"nothing in reach when it's pressed": got[0.1][0] and got[0.6][0], "a moment before": got[0.1][1], "long before": not got[0.6][1]}, got)


## What someone says as you pass is read from where you are, not from where the camera is.
func _behind_checks(talk, player, c) -> void:
	var there := {}
	for third: int in [0, 1]:
		root.get_node("Settings").set_value("third_person", third)
		for far: float in [c._bark.read_from - 0.6, c._bark.read_from + 1.5]:
			var from: Vector3 = c._bark.global_position
			_put(player, Vector3(from.x, c.global_position.y + 0.1, from.z - far))
			_aim_at(player, from)
			await _frames(8)
			c._bark.say("What he says as you pass.")
			await _frames(4)
			there["%s, %s" % ["behind him" if third else "his eyes", "near" if far < c._bark.read_from else "far"]] = talk.passing.box_of(c._bark) != null
	root.get_node("Settings").reset()
	c._bark.hide_line()
	await _frames(3)
	_check("talking: a passing line shows when YOU are near enough to read it, in first and third person", there.values() == [true, false, true, false], there)


## Out of his reach for a moment (a dash, a lap round him): the talk is still there. For good: it ends.
func _run_checks(talk, player, c) -> void:
	var near: Vector3 = c.global_position + Vector3(0, 0.1, -2.5)
	var off: Vector3 = c.global_position + Vector3(0, 0.1, -(talk.walk_away_range + 3.0))
	var time: int = int(talk.walk_away_time * 60.0)
	_put(player, near)
	await _frames(2)
	c.interact(player)
	await _talk_to_answers(talk)
	var opened: bool = talk.is_open
	var lasts := true
	for i in 2:   # (twice: the time you were away the first time isn't held against you)
		_put(player, off)
		await _frames(int(time * 0.7))
		lasts = lasts and talk.is_open
		_put(player, near)
		await _frames(3)
	_put(player, off)
	await _frames(time + 5)
	_check_all("talking: run off and back and the talk is still there; stay away and it ends", {"it began": opened, "back in time": lasts, "stayed away": not talk.is_open}, {"seconds": talk.walk_away_time})
	talk.stop(true)
	# Wherever you look, his line is never on your answers.
	_put(player, near)
	await _frames(2)
	c.interact(player)
	await _talk_to_answers(talk)
	var on_answers := []
	var places := {}
	for yaw in 12:
		for pitch: float in [-1.4, -0.7, 0.0, 0.7, 1.4]:
			player.rotation.y = yaw * TAU / 12.0
			player.head.rotation.x = pitch
			await _frames(2)
			places[talk.over_head()] = true
			var line: Rect2 = talk._box.get_rect()
			if line.intersects(talk._answers.get_rect()) or not Rect2(Vector2.ZERO, talk._root.size).encloses(line):
				on_answers.append([yaw, pitch])
	_check_all("talking: wherever you look, what he says is on the screen and never on what you can answer", {
		"looked at him and away from him": places.size() == 2, "never on your answers": on_answers.is_empty()}, {"at": on_answers})
	talk.stop(true)
	await _frames(2)


## Pressing E fast to get through what he says doesn't also pick an answer; a number key does at once.
func _hurry_checks(talk, player, c) -> void:
	c.mind.from_dict({})
	_put(player, c.global_position + Vector3(0, 0.1, -2.5))
	_aim_at(player, c.interact_point())
	await _frames(3)
	await _press_e()
	var heard := 0
	for i in 60:
		if not talk.answers().is_empty():
			break
		heard += 1
		await _press_e()
	var menu = talk.line
	await _press_e()   # (one too many)
	var stays: bool = talk.is_open and talk.line == menu
	await _frames(int(talk.answer_delay * 60.0) + 2)
	await _press_e()
	await _frames(2)
	var then: bool = talk.line != menu
	await _talk_to_answers(talk)
	menu = talk.line
	var again: bool = talk.is_open and not talk.answers().is_empty()
	_key(KEY_2)
	await _frames(2)
	var number: bool = talk.line != menu
	_check_all("talking: E pressed fast goes through his lines and stops at your answers; a moment later it says one, and a number key says one at once", {
		"through his lines": heard >= 2 and menu != null, "one E too many picks nothing": stays, "a moment later it does": then, "a number at once": again and number}, {"lines": heard})
	talk.stop(true)
	await _frames(2)


func _press_e() -> void:
	_key(KEY_E)
	await _frames(1)


## Down and up again, as the keyboard sends it.
func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var k := InputEventKey.new()
		k.physical_keycode = code
		k.keycode = code
		k.pressed = down
		Input.parse_input_event(k)
