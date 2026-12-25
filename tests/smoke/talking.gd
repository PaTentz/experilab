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
	await _letter_checks(talk, player, c)
	await _crowd_checks(talk, player, park)
	await _e_checks(talk, player, park, c)
	await _meant_checks(talk, player, park, c)
	await _run_checks(talk, player, c)
	await _place_checks(talk, player, c)
	await _breath_checks(talk, player, c)
	await _act_checks(player, c)
	await _elsewhere_checks(talk, player, park, c)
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
		"all on the screen, off your health": spots.all(func(r: Rect2) -> bool: return r.position.x > 0.0 and r.position.y > 0.0 and r.end.x < 1152.0 and r.end.y < 560.0),
		"no room at all: it waits": not passing.room_for(want, all, view).is_finite(),
	}, {"found room": spots.size()})


## The comic's letters: every sign that's in someone's words or on something you can use, small enough to fit, loud where it's in capitals.
func _letter_checks(talk, player, c) -> void:
	var box = talk._box
	var look = box.look
	var words := ""
	for f in DirAccess.get_files_at("res://dialogue"):
		if f.ends_with(".dialogue"):
			for l in FileAccess.get_file_as_string("res://dialogue/" + f).split("\n"):
				if not l.strip_edges().begins_with("#") and not l.begins_with("~"):   # (a note, a title: nobody says those)
					words += l.replace("{{", "").replace("}}", "").replace("\\:", ":")
	for n in get_nodes_in_group("interactables"):
		words += str(n.interact_prompt())
	var missing := {}
	for i in words.length():
		var code := words.unicode_at(i)
		if code > 32 and not (look.font.has_char(code) and look.loud.has_char(code)):
			missing[words[i]] = true
	_check("talking: the comic's letters have every sign that's in the people's words and on what you can use", words.length() > 5000 and missing.is_empty(), [words.length(), missing.keys()])
	var heavy: Array = box.loud_words(PackedStringArray(["So", "I", "SAID", "I", "WANT", "a", "TV.", "A", "lot"]))
	_check_all("talking: words in CAPITALS come out heavy, and a line that is mostly in capitals is a yell", {
		"only those": heavy == [false, false, true, true, true, false, true, false, false],
		"a yell": box.is_yell("THE GROUND HIT ME!") and box.is_yell("MAYBE?! LADS, he said it!"),
		"no yell": not box.is_yell("Don't squeeze. DON'T SQUEEZE. Not that hard, champ.") and not box.is_yell("I am.") and not box.is_yell("..."),
	}, {"heavy": heavy})
	box.fill("Say it")
	var round_one: int = box._shape.size()
	box.fill("Say it TWICE")
	var wide: float = look.font.get_string_size("Say it ", HORIZONTAL_ALIGNMENT_LEFT, -1, look.words_size).x + look.loud.get_string_size("TWICE", HORIZONTAL_ALIGNMENT_LEFT, -1, look.words_size + 1).x
	var in_heavy: bool = absf(box._para.get_non_wrapped_size().x - wide) < 2.0
	box.fill("SAY IT TWICE")
	var spiky: bool = box._shape.size() != round_one and box._shape == load("res://scripts/ui/speech/ink.gd").yell(box._body, box._luck, look.spikes)
	var word := "CONGRATULATIONSCONGRATULATIONS!!!"
	box.fill(word + " Good job, lad, well done.")
	var holds: bool = box._body.size.x > look.loud.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, look.words_size + 1).x
	_check_all("talking: the bubble itself does all that, and is never narrower than its longest word", {"heavy letters": in_heavy, "spikes": spiky, "the longest word fits": holds}, {"wide": box._body.size.x})
	# The jump of a new line, in a talk and as you pass: small, then its own size, the place it takes the same all the time. Off: just there.
	var was: float = talk.line_pop_time
	var sizes := {}
	_put(player, c.global_position + Vector3(0, 0.1, -2.5))
	_aim_at(player, c._bark.global_position)
	await _frames(3)
	for time: float in [0.3, 0.0]:
		talk.line_pop_time = time
		c.interact(player)
		await process_frame
		var first: float = box._page.scale.x
		var place: Vector2 = box.size
		await _frames(30)
		sizes["talk %s" % time] = [first < 0.7, box._page.scale.x == 1.0, box.size == place]
		talk.stop(true)
		await _frames(2)
		c._bark.say("A line as you pass, %s." % time)
		await process_frame
		await process_frame
		var passing = talk.passing.box_of(c._bark)
		first = passing._page.scale.x if passing != null else -1.0
		await _frames(30)
		sizes["pass %s" % time] = [first > 0.0 and first < 0.75, passing != null and passing._page.scale.x == 1.0, true]
		c._bark.hide_line()
		await _frames(2)
	talk.line_pop_time = was
	_check("talking: a new line jumps out at you and stands still after, and with Line Pop Time at 0 it's just there", was > 0.0 and sizes["talk 0.3"] == [true, true, true] \
		and sizes["pass 0.3"] == [true, true, true] and sizes["talk 0.0"] == [false, true, true] and sizes["pass 0.0"] == [false, true, true], sizes)


## Seven leprechauns round you all talking, you strafing and turning, then in a talk with one: every frame, nothing lies on anything.
func _crowd_checks(talk, player, park) -> void:
	park.grab_delay = 9999.0
	park.bark_every = 9999.0
	var here := Vector3(-14, 0.05, 104)
	var near: Array = park.leps.slice(0, 7)
	var most := {"passing": 0, "in a talk": 0}
	var over := {"passing": 0, "in a talk": 0}
	var faces := 0
	var e_up := 0
	var widget = root.find_child("InteractPrompt", true, false)
	var lines := ["Short one.", "A line of a usual length, for a leprechaun.", "And one that is a good deal longer than that, so it takes two or three rows and has to go somewhere."]
	var had_answers := false
	for part: String in most:
		_put(player, here)
		player.head.rotation.x = -0.2
		player.rotation.y = 0.0
		for i in near.size():
			near[i]._leave_spot()
			near[i].global_position = here + (Vector3(-2.4 + i * 0.8, 0, -3.0 - (i % 2) * 0.8) if i < 6 else Vector3(0.9, 0, -1.7))   # (one right in front of the others: its words want to go where their faces are)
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
			var rects: Array[Rect2] = []
			if talk.is_open:
				rects.append(talk._box.get_rect())
				rects.append(talk._answers.get_rect())
			if widget.on_screen.has_area():
				rects.append(widget.on_screen)
				e_up += 1
			var talkers: Array[Rect2] = []
			var up := 0
			for l in near:
				var box = talk.passing.box_of(l._bark)
				if box != null:
					up += 1
					rects.append(box.get_rect())
					talkers.append(box.get_rect())
			var cam := root.get_camera_3d()
			for l in near:   # (the middle of the head of everyone who has something to say)
				var head: Vector3 = l._bark.global_position + Vector3.DOWN * 0.2
				if (l.talking or talk.passing.box_of(l._bark) != null) and not cam.is_position_behind(head):
					var at := cam.unproject_position(head)
					faces += talkers.filter(func(r: Rect2) -> bool: return r.has_point(at)).size()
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
		"none on the face of anyone who talks": faces == 0,
		"an E was up": e_up > 30,
	}, {"at once": most, "over": over, "on a face": faces, "pictures with an E": e_up})
	for l in park.leps:
		l.hide_line()
		l.snub_t = 9999.0
		l.noticed = false
	await _frames(3)


## The E: on the thing, with its name; under the crosshair with the thing off the screen; pressed a moment too soon it still counts.
func _e_checks(talk, player, park, c) -> void:
	var widget = root.find_child("InteractPrompt", true, false)
	var one = park.leps[2]
	one.set_physics_process(false)   # (it stands still)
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
	one.set_physics_process(true)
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


## An early E is for what you were looking at, not for whoever comes in reach first; in a dash it isn't lost.
func _meant_checks(talk, player, park, c) -> void:
	var other = park.leps[3]
	var spot := Vector3(20, 0.05, 124)
	other.set_physics_process(false)
	park.leps[4].set_physics_process(false)
	c.mind.from_dict({})
	var got := []
	for aims_at_it: bool in [false, true]:
		_put(player, spot)
		other.global_position = spot + Vector3(2.4, 0, -4.0)
		await _frames(2)
		_aim_at(player, other.interact_point() if aims_at_it else spot + Vector3(0, 1.0, -9.0))
		await _frames(2)
		var out_of_reach: bool = player.interactor.current == null
		if not aims_at_it:   # (what you look at: further off, straight ahead)
			park.leps[4].global_position = spot + Vector3(0, 0, -7.0)
			await _frames(2)
		await _press_e()
		other.global_position = spot + Vector3(1.4, 0, -2.0)
		await _frames(6)
		got.append([out_of_reach, player.interactor.current == other, talk.is_open])
		talk.stop(true)
		await _frames(2)
	park.leps[4].global_position = spot + Vector3(0, 0, 30.0)
	other.global_position = spot + Vector3(4, 0, 30.0)
	other.set_physics_process(true)
	park.leps[4].set_physics_process(true)
	# In a dash nothing can be used: pressed then, it counts as the dash is over.
	var was: bool = player.dash.dash_only
	player.dash.dash_only = true
	_put(player, c.global_position + Vector3(0, 0.1, -2.5))
	_aim_at(player, c.interact_point())
	await _frames(3)
	player.dash._timer = 0.1   # (standing still in it: it doesn't carry you off)
	var dashes: bool = player.dash.stops_all()
	await _press_e()
	var waits: bool = not talk.is_open
	await _frames(12)
	var after: bool = talk.is_open
	player.dash.dash_only = was
	talk.stop(true)
	await _frames(2)
	_check_all("talking: an E pressed too soon is for what you were looking at, not for whoever is near first; pressed in a dash it counts as the dash ends", {
		"someone else came in reach": got[0][0] and got[0][1], "not for them": not got[0][2], "the one you looked at": got[1] == [true, true, true],
		"in a dash": dashes and waits, "after it": after}, {"got": got, "dash": [dashes, waits, after]})


## Where his line is: over him with its tail at him, beside him when there's no room over his head, over the crosshair with its tail on his side when
## you look away. And his name over his head whenever no bubble of his is on your screen.
func _place_checks(talk, player, c) -> void:
	c.mind.from_dict({})
	_put(player, c.global_position + Vector3(0, 0.1, -2.5))
	_aim_at(player, c._bark.global_position)
	await _frames(3)
	c.interact(player)
	await _frames(30)
	var cam := root.get_camera_3d()
	var on_face := []
	var tails := []
	var aside := false
	var straight: float = player.head.rotation.x
	for i in 40:   # (looking slowly down past him, till his head is off the top)
		player.head.rotation.x = straight - i * 0.02
		await _frames(2)
		var line: Rect2 = talk._box.get_rect()
		var tip: Vector2 = cam.unproject_position(c._bark.global_position)
		if not talk.over_head():
			break
		aside = aside or absf(line.get_center().x - tip.x) > 60.0
		if line.has_point(tip + Vector2(0, 25)):
			on_face.append(i)
		if tip.distance_to(talk._box.points_at) > 3.0:
			tails.append(i)
	var sides := []
	for turn: float in [1.4, -1.4]:
		_aim_at(player, c._bark.global_position)
		player.rotation.y += turn
		await _frames(3)
		sides.append(signf(talk._box.points_at.x - talk._box.get_rect().get_center().x))
	talk.stop(true)
	var passes := []
	for far: float in [3.0, 8.0]:
		_put(player, c.global_position + Vector3(0, 0.1, -far))
		_aim_at(player, c._bark.global_position)
		await _frames(3)
		c._bark.say("As you pass.")
		await _frames(20)
		var box = talk.passing.box_of(c._bark)
		var tip: Vector2 = cam.unproject_position(c._bark.global_position)
		passes.append([box != null, box != null and tip.distance_to(box.points_at) < 3.0 and absf(box.get_rect().get_center().x - tip.x) < 3.0 and box.get_rect().end.y < tip.y, c._tag.visible])
		c._bark.hide_line()
		await _frames(2)
	_check_all("talking: a line is over whoever says it with its tail at them, beside his face when there's no room over it, and on his side when you look away", {
		"its tail at him": tails.is_empty(), "never on his face": on_face.is_empty(), "it had to go beside him": aside, "turned left he's right, turned right he's left": sides == [1.0, -1.0],
		"in passing too": passes[0].slice(0, 2) == [true, true]}, {"on his face": on_face, "tails": tails, "sides": sides, "passing": passes})
	_check("talking: his name is over his head when you're too far to see what he says, and on the bubble when you're not", passes[0][2] == false and passes[1] == [false, false, true], passes)


## He breathes, and his head goes up and down with it. You stand still in front of him, wherever you look: his line doesn't go from over his head to
## beside it and back with every breath, in a talk or as you pass, it doesn't come and go once he's all but off the screen, and the E doesn't hop over the
## crosshair. (Here his words go up and down with him, as they would on anyone whose words aren't held still: _breathe.)
func _breath_checks(talk, player, c) -> void:
	var widget = root.find_child("InteractPrompt", true, false)
	var lines := ["One row.", "Three rows of it: he owns the lava, the sky over the lava, and the bit of floor you're standing on now.",
		"Five rows of it: he owns the lava, the sky over the lava, the bit of floor you're standing on now, both of your shoes, the shadow under them, and a small hut on the moon with a view of his other hut."]
	c.mind.from_dict({})
	_put(player, c.global_position + Vector3(0, 0.1, -2.0))
	_aim_at(player, c._bark.global_position)
	await _frames(3)
	c._bark.position.y = c._words_at   # (or it's the breath he was in just now that decides how far they go)
	var runs: bool = c.is_physics_processing()
	c.set_physics_process(false)
	var seen := {}
	var hops := {}
	var goes := 0.0   # how far his words go up and down at the edge of the screen, in pixels
	for what: String in ["talk", "passing", "E"]:
		if what == "talk":
			c.interact(player)
			await _frames(3)
		elif what == "passing":
			c._bark.say(lines[1], 60.0)
		for i in (110 if what != "E" else 190):   # (the E: from the bottom edge of the screen to the top one; his words: till he's far off the top of it)
			player.head.rotation.x = 0.1 - i * 0.007 if what != "E" else 0.95 - i * 0.01
			await _frames(2)
			if what == "E" and player.interactor.current != c:
				continue
			for n: int in ([0, 1, 2] if what != "E" else [0]):
				if what == "talk":
					talk._box.fill(lines[n], "")
				elif what == "passing":
					c._bark.text = lines[n]
				var last := Vector2.INF
				var high := []
				for step in 90:   # (three breaths; the first one is for it to find its place)
					c._body.scale.y = c.SIZE * (1.0 + sin(step * TAU / 30.0) * 0.015)
					var at := Vector2.ZERO
					if what == "talk":
						talk._place(0.13)
						at = talk._box.get_rect().get_center()
						seen["over the crosshair" if not talk.over_head() else "beside him" if absf(at.x - talk._box.points_at.x) > 60.0 else "over him"] = true
					elif what == "passing":
						high.append(root.get_camera_3d().unproject_position(c._bark.at()).y)
						talk.passing._process(0.13)
						var box = talk.passing.box_of(c._bark)
						at = box.get_rect().get_center() if box != null else Vector2.ZERO
						seen["none as you pass" if box == null else "beside him as you pass" if absf(at.x - box.points_at.x) > 60.0 else "over him as you pass"] = true
					else:
						widget._process(0.13)
						at = widget._at
						seen["E over the crosshair" if at.y < widget.middle().y else "E under it"] = true
						if at.y < 60.0 or at.y > widget.size.y - 60.0:
							seen["E at the top edge" if at.y < 60.0 else "E at the bottom edge"] = true
					if step >= 30 and last.distance_to(at) > 30.0:
						var key := "%s, %d rows, %.2f" % [what, n * 2 + 1, player.head.rotation.x]
						hops[key] = hops.get(key, 0) + 1
					last = at
				if what == "passing" and high.min() < -PassingLines.OFF_SCREEN and high.max() > -PassingLines.OFF_SCREEN:
					goes = maxf(goes, high.max() - high.min())
		talk.stop(true)
		c._bark.hide_line()
		await _frames(2)
	c.set_physics_process(runs)
	var all := ["over him", "beside him", "over the crosshair", "over him as you pass", "beside him as you pass", "none as you pass", "E over the crosshair", "E under it", "E at the top edge", "E at the bottom edge"]
	var ups := {"head": [], "words": [], "E": []}
	for step in 30:
		c._breathe(step * TAU / 30.0 / 1.6)
		ups["head"].append(c._head.global_position.y)
		ups["words"].append(c._bark.global_position.y)
		ups["E"].append(c.interact_point().y)
	var moves := {}
	for k: String in ups:
		moves[k] = snappedf(ups[k].max() - ups[k].min(), 0.0001)
	_check("talking: the Consultant's head goes up and down as he breathes, his words and the E on him don't", moves["head"] > 0.03 and moves["words"] < 0.001 and moves["E"] < 0.001, moves)
	_check("talking: he breathes and you stand still, looking anywhere: his line and the E stay where they are", hops.is_empty() and goes > 40.0 and all.all(func(k: String) -> bool: return seen.has(k)),
		{"hops": hops.size(), "where": hops, "at the edge": roundi(goes), "seen": seen.keys()})


## Whatever he's up to while nobody talks to him, on the floor behind his desk too: his words come from over his head and not out of the desk, and his title is
## over them, off the E. From as far as you can read them you read them all along: they don't grow and shrink as he goes up and down. Once he's up again they're
## back where his scene has them.
func _act_checks(player, c) -> void:
	var catches: float = c.catch_range
	c.catch_range = 0.0   # (you can stand and watch)
	_put(player, c.global_position - c.global_basis.z * (c.text_range - 0.1) + Vector3(0, 0.1, 0))
	c._bark.hide_line()
	await _frames(3)
	var title_at: Vector3 = c._tag.position
	var desk: float = c.get_node("DeskSolid").global_position.y + c.get_node("DeskSolid").shape.size.y * 0.5
	var off := {}
	var lowest := 9.0
	var reads := []
	var back := []
	for act: String in ["mirror", "pushups", "phone", "boxing", "nap"]:
		c.start_act(act)
		c.idle.length = 60.0
		for i in 460:   # (three push-ups, and then he just lies there)
			await physics_frame
			var head: Vector3 = c._head.global_position
			var words: Vector3 = c._bark.global_position - head
			var title: Vector3 = c._tag.global_position - c._bark.global_position
			reads.append(snappedf(PassingLines._reads(c._bark), 0.01))
			if act == "pushups":
				lowest = minf(lowest, head.y - c.global_position.y)
			if Vector2(words.x, words.z).length() > 0.5 or words.y < 0.3 or words.y > 0.8 or c._bark.global_position.y - c.global_position.y < desk - 0.05 or Vector2(title.x, title.z).length() > 0.1 or title.y < 0.2:
				off[act] = [i, words.snappedf(0.01), title.snappedf(0.01)]
		c._stop_act()
		await _frames(60)
		c._bark.hide_line()
		back.append(c._bark.position.distance_to(Vector3(0, c._words_at, 0)) < 0.04 and c._tag.position.distance_to(title_at) < 0.001)
	c.catch_range = catches
	_check("talking: whatever the Consultant is up to, lying behind his desk too, his words and his title are over his head, out of the desk, and stay as big; and up again they're where they were",
		off.is_empty() and reads.min() == 1.0 and lowest < desk and back.all(func(b: bool) -> bool: return b), {"off": off, "his head at the lowest": snappedf(lowest, 0.01), "the desk": desk, "read": [reads.min(), reads.max()], "back": back})


## You run off in the middle of it to something else: E is for that. And it's over when you're put somewhere else, or the one you talk to is gone.
func _elsewhere_checks(talk, player, park, c) -> void:
	var widget = root.find_child("InteractPrompt", true, false)
	var one = park.leps[5]
	var other = park.leps[6]
	var spot := Vector3(20, 0.05, 124)
	for l in [one, other]:
		l.mind.from_dict({})
		l.set_physics_process(false)
	one.global_position = spot + Vector3(0, 0, -2.0)
	other.global_position = spot + Vector3(0, 0, -14.0)
	_put(player, spot)
	_aim_at(player, one.interact_point())
	await _frames(3)
	one.interact(player)
	await _talk_to_answers(talk)
	await _frames(30)
	_put(player, spot + Vector3(0, 0, -12.0))
	_aim_at(player, other.interact_point())
	await _frames(4)
	var shows: bool = talk.is_open and not talk._root.visible and not talk.choosing() and widget.on_screen.has_area() and player.interactor.current == other
	_put(player, spot)
	await _frames(4)
	var back: bool = talk.is_open and talk._root.visible and talk.choosing()
	_put(player, spot + Vector3(0, 0, -12.0))
	_aim_at(player, other.interact_point())
	await _frames(4)
	await _press_e()
	await _frames(8)
	var now: bool = talk.is_open and talk.bubble == other._bark and one.mind.answer == ""
	for l in [one, other]:
		l.set_physics_process(true)
	other.pop()
	await _frames(3)
	var gone: bool = not talk.is_open
	_put(player, c.global_position + Vector3(0, 0.1, -2.5))
	await _frames(2)
	c.interact(player)
	await _frames(3)
	var again: bool = talk.is_open
	player.respawn()
	var over: bool = not talk.is_open
	await _frames(3)
	_check_all("talking: run off to something else and E is for that, not for an answer to the one you left; the talk ends when they're popped or you're put somewhere else", {
		"the other's E shows and the talk is out of sight": shows, "back in time it's there again": back, "E talks to the other one": now, "popped: over": gone, "you died: over": again and over},
		{"state": [shows, back, now, gone, again, over]})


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
	# Through his goodbye the same way: it doesn't start all over.
	talk.stop(true)
	await _frames(2)
	c.interact(player)
	var last: Array = await _talk_to_answers(talk)
	talk.choose(last.find("See you around."))
	await _frames(2)
	var byes := 0
	while talk.is_open and byes < 20:
		byes += 1
		await _press_e()
	await _press_e()
	await _press_e()
	var over: bool = not talk.is_open and player.interactor.current == c
	await _frames(int(talk.answer_delay * 60.0) + 2)
	await _press_e()
	await _frames(2)
	_check("talking: E pressed fast through his goodbye doesn't start it all again; a moment later it does", over and byes >= 1 and talk.is_open, [byes, over, talk.is_open])
	talk.stop(true)
	await _frames(2)
	# A long Answer Delay, and he was asked for with an early E: once you picked one yourself, E says it.
	var delay: float = talk.answer_delay
	talk.answer_delay = 2.0
	talk.hold_e()
	c.interact(player)
	await _talk_to_answers(talk)
	talk.hold_e()
	menu = talk.line
	await _press_e()
	var held: bool = talk.line == menu and talk.choosing()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	Input.parse_input_event(wheel)
	await _frames(2)
	var second: bool = talk.pick == 1
	await _press_e()
	await _frames(2)
	_check("talking: with a long Answer Delay E waits, but not once you picked an answer yourself", held and second and talk.line != menu, [held, second, talk.line != menu])
	talk.answer_delay = delay
	talk.stop(true)
	await _frames(2)
	# The Lab pauses the game: what you change on the E still shows at once.
	var widget = root.find_child("InteractPrompt", true, false)
	var size_was: float = widget.prompt_size
	root.get_tree().paused = true
	widget.prompt_size = 2.0
	root.get_tree().call_group(&"pop_ups", "queue_redraw")
	await process_frame
	await process_frame
	var bigger: bool = widget._mark.visible and widget._mark.scale.x == 2.0
	widget.prompt_size = size_was
	root.get_tree().call_group(&"pop_ups", "queue_redraw")
	await process_frame
	await process_frame
	root.get_tree().paused = false
	_check("talking: the E's size changes at once in the Lab, with the game paused", bigger and widget._mark.scale.x == size_was, [bigger, widget._mark.scale.x])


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
