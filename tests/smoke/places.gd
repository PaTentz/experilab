extends "res://tests/helpers/suite.gd"
## Places: VERTIGO (doors, lava, districts, a door trip), skies, the arcade, level parts.

# What these tests expect of VERTIGO's placed pieces (scenes/levels/vertigo/vertigo.tscn). Moving one of
# these in the editor = update it here too (the test then checks the new spot still works).
const VG_OFFICE_H := 5.0                    # the office walls (their roof is 0.5 m on top)
const VG_ALLEY_Z := -85.0                   # the long alley's middle line (kept clear end to end)
const VG_TOWER := Vector3(0, 0, -72)        # the water tower in the north street
const VG_TOWER_TOP := 6.5
const VG_ARCADE := Rect2(-22, 66, 9, 12)    # the arcade by the spawn (x, z, width, depth)
const VG_OFFICE_ROOMS: Array[Vector2] = [Vector2(-77, -8), Vector2(-77, 8), Vector2(-63, -8), Vector2(-63, 8), Vector2(-35, -8), Vector2(-35, 8)]   # under each skylight


func sections() -> Array:
	return [
		section("vertigo", "VERTIGO: the street, the doors, updrafts, lava, a trip through a door and back", func() -> void: await _vertigo_checks()),
		section("sky", "The worlds' skies, their light and events", func() -> void: await _sky_checks()).on_main(),
		section("parts", "Level parts placed as in the editor: doors, enemy spots, cabinets, groups", func() -> void: await _level_part_checks()).on_main(),
		section("pieces", "Level pieces become solid ground, with their holes", func() -> void: await _piece_checks()),
	]


func _hub_door_checks(hub: String) -> void:
	var space: PhysicsDirectSpaceState3D = get_first_node_in_group("player").get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule
	q.collision_mask = 1
	var bad: Array = []
	for d in get_nodes_in_group("portals") + get_nodes_in_group("reserved_doors"):
		var at: Vector3 = d.exit_point()
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 1.0, 1)
		q.transform = Transform3D(Basis(), at + Vector3.UP * 1.0)
		if space.intersect_ray(ray).is_empty() or not space.intersect_shape(q, 1).is_empty():
			bad.append("%s %s" % [d.name, at])
	_check(hub + " doors: floor and headroom where you come out of every door", bad.is_empty(), bad)
	# Console "goto <boss>": in front of that door, looking at it (it's what E would use).
	var cmds = root.get_node("Lab").console
	var player = get_first_node_in_group("player")
	var at_all := true
	var why := []
	for t: String in cmds.goto_tokens():
		var went: bool = cmds.cmd_goto(t)
		at_all = at_all and went
		await _frames(3)
		var door = get_nodes_in_group("portals").filter(func(d): return cmds._door_word(d) == t)[0]
		at_all = at_all and player.interactor.current == door
		why.append([t, went, player.interactor.current, player.global_position])
	_check(hub + " console: goto <boss> stands you at that door, looking at it; a boss not here says so", at_all \
		and cmds.goto_tokens().size() == get_nodes_in_group("portals").size() and not cmds.cmd_goto("nobody"), why)


## VERTIGO's moving spotlights (club, palace, Neighbourhood Watch): they move, never stand straight up like the
## air columns, nothing about them is solid, and they go with the city look. The last one comes after you:
## it has you when you stand still and loses you when you run.
func _vertigo_spotlight_checks(lvl) -> void:
	var look = root.get_node("Look")
	var lights: Array = lvl.get_node("Skin").find_children("*", "CitySpotlight", true, false)
	var watch = null
	var solid := 0
	var still := []
	for l in lights:
		var all: Array = [l]
		while not all.is_empty():
			var n: Node = all.pop_back()
			solid += 1 if n is CollisionObject3D else 0
			all.append_array(n.get_children(true))
		if l.has_method("_clear"):
			watch = l
			continue
		var turned := 0.0
		var from_up := 180.0
		for i in 200:
			var to: Vector3 = l._way(i * 0.5)
			turned = maxf(turned, rad_to_deg(to.angle_to(l._way(0.0))))
			from_up = minf(from_up, rad_to_deg(to.angle_to(Vector3.UP)))
		if turned < 20.0 or from_up < 8.0:
			still.append([l.name, turned, from_up])
	_check("city lights: six moving spotlights, none solid, none ever straight up like an air column", lights.size() == 6 and watch != null and solid == 0 and still.is_empty(),
		[lights.size(), solid, still])
	if watch == null:
		return
	var p = get_first_node_in_group("player")
	var tps := Engine.physics_ticks_per_second
	_put(p, Vector3(-41, 0.1, -36))
	var caught: bool = await _until(func() -> bool: return watch.has_you, 8 * tps)
	var lit: bool = caught and watch._circle.is_visible_in_tree() and watch._circle.global_position.distance_to(p.global_position) < 2.0
	var lost := 0.0
	var seen := true
	for i in int(1.5 * tps):   # (running at 15 m/s, in its sight all the way)
		_put(p, Vector3(-41 + 15.0 * i / tps, 0.1, -41))
		await physics_frame
		seen = seen and watch.sees_you
		lost = maxf(lost, watch.at.distance_to(p.global_position))
	var ran_free: bool = not watch.has_you
	var again: bool = await _until(func() -> bool: return watch.has_you, 8 * tps)
	_check("city lights: Neighbourhood Watch's has you when you stand still, loses you while you run past, finds you again; its light lies on the ground round you", caught and lit and seen and ran_free and lost > 5.0 and again,
		[caught, lit, seen, ran_free, lost, again])
	look.city_look = false
	await _frames(2)
	var off: bool = lights.all(func(l): return not l.is_visible_in_tree() and not l.can_process())
	look.city_look = true
	await _frames(2)
	_check("city lights: they go off with the city look, and come back", off and lights.all(func(l): return l.is_visible_in_tree() and l.can_process()), [off])
	_put(p, lvl.spawn)


## The pause menu's "Back to VERTIGO": there only in a fight; pressed in the middle of one, you come out of the door you went in by.
func _pause_back_checks() -> void:
	var pause = root.get_node("Pause")
	var button: Button = pause.part("BackToVertigo")
	await _until(func() -> bool: return not root.get_node("Transition").busy(), 600)
	pause.set_open(true)
	var in_town: bool = button.is_visible_in_tree()
	pause.set_open(false)
	var went: bool = await _door_enter("BladeDoor")
	await _until(func() -> bool: return get_first_node_in_group("fight_arenas") != null, 1500)
	await _countdown_over()
	await _until(func() -> bool: return not root.get_node("Transition").busy(), 600)
	pause.set_open(true)
	await process_frame
	var in_fight: bool = button.is_visible_in_tree()
	# All its buttons there can be in a fight, the recordings' too: nothing lies over the build's name at the bottom.
	pause._rec_button.visible = true
	await process_frame
	await process_frame
	var tall: float = ProjectSettings.get_setting("display/window/size/viewport_height")   # (the test's own window is another size)
	var pages: Control = pause.part("Pages")
	var top: float = (tall - pages.size.y) * 0.5
	var room: float = tall + pause._stamp.offset_top - (top + pages.size.y)
	button.pressed.emit()
	var home: bool = await _until(func() -> bool:
		var r = get_first_node_in_group("run")
		return r != null and r.mode == 7 and current_scene.find_child("BladeDoor", true, false) != null, 600)
	await _frames(30)
	var at: Vector3 = get_first_node_in_group("player").global_position
	_check("pause: Back to VERTIGO is there only in a fight; it takes you out of it, out of the door you went in by, the game running",
		not in_town and went and in_fight and home and not pause.is_open and not paused
		and at.distance_to(current_scene.find_child("BladeDoor", true, false).exit_point()) < 1.0, [in_town, went, in_fight, home, paused, at])
	_check("pause: with every button there, the menu still fits the screen", room >= 0.0 and top >= 0.0, [room, top])


## The first boss's door on VERTIGO's plaza, used like you would: E at the door, the boss is there and no door
## is (Lab door_back_in_fights off); "leave" (E) after losing, and after winning, brings you back out of it.
func _blade_door_checks() -> void:
	var door = current_scene.find_child("BladeDoor", true, false)
	_check("vertigo: the door on the plaza is THE BLADE's: open, with its beam", door != null and not door.locked() and door.get_node_or_null("Beam") != null \
		and door.interact_prompt() == "enter blade", [door])
	var beaten_was: Dictionary = Progress.beaten.duplicate()
	var W = load("res://scripts/weapons/weapons.gd")
	for win: bool in [false, true]:
		await _until(func() -> bool: return not root.get_node("Transition").busy(), 600)   # (a door does nothing while the screen fades)
		# What's in your hands comes with you, in and out again: the hand cannon in, the sword out; then the sword in, and out with the
		# hand cannon still on its way up.
		var bring: int = W.slot_of(&"sword" if win else &"pistol")
		var back: int = W.slot_of(&"pistol" if win else &"sword")
		get_first_node_in_group("player").arsenal.set_weapon(bring)
		var left = get_first_node_in_group("player")
		var went: bool = await _door_enter("BladeDoor")
		await _until(func() -> bool: return get_first_node_in_group("fight_arenas") != null and not get_first_node_in_group("fight_arenas").all_fighters().is_empty(), 1500)
		var run = get_first_node_in_group("run")
		var ar = get_first_node_in_group("fight_arenas")
		var there: bool = went and run.mode == 29 and run.trip and ar != null and ar.has_boss() and ar.all_fighters().size() == 1
		await _frames(10)
		var no_door: bool = get_nodes_in_group("portals").is_empty()
		# While it comes in, and with your hands held as in any other boss's 3-2-1: what you hold is what you see, and nothing else (user: "when the boss fucking loads i load with the AR, WHICH IS
		# DISABLED FROM THE GAME"). It moves with your view like in the fight.
		var me = get_first_node_in_group("player")
		var seen := [run.state == run.State.WARMUP, run.way_in != null and not me.controls_locked]
		me.controls_locked = true
		await _frames(2)
		seen.append_array([me.arsenal.weapon == bring,
			me.gun.view.is_visible_in_tree() == me.gun.in_hand(), me.sword.view.pivot.is_visible_in_tree() == me.sword.in_hand(),
			me.gun.view.shown() == null or me.gun.view.shown() == me.gun.view._models[me.arsenal.weapon]])
		var shown_at: Transform3D = me.sword.view.pivot.transform if win else me.gun.view.transform
		for i in 6:
			me.turn(0.15, 0.0)
			await process_frame
		seen.append(not (me.sword.view.pivot.transform if win else me.gun.view.transform).is_equal_approx(shown_at))
		me.controls_locked = false
		if win:   # Backspace in the middle of it: this fight from its start, not VERTIGO; and still the same trip, so "leave" goes home
			var old_run: int = run.get_instance_id()
			await _countdown_over()
			var key := InputEventKey.new()
			key.physical_keycode = KEY_BACKSPACE
			key.pressed = true
			root.push_input(key)
			await _until(func() -> bool:
				var r = get_first_node_in_group("run")
				var a = get_first_node_in_group("fight_arenas")
				return r != null and r.get_instance_id() != old_run and a != null and not a.all_fighters().is_empty(), 1500)
			await _frames(10)
			run = get_first_node_in_group("run")
			ar = get_first_node_in_group("fight_arenas")
			me = get_first_node_in_group("player")
			me.invulnerable = true
			_check("vertigo: Backspace in THE BLADE's fight starts that fight again, still on the trip by its door",
				run.get_instance_id() != old_run and run.mode == 29 and run.trip and ar != null and ar.has_boss() and not ar.won and me.arsenal.weapon == bring,
				[run.mode, run.trip, ar, me.arsenal.weapon])
		_check("vertigo: before THE BLADE's fight starts you see %s in your hands, and it moves with your view" % W.title_of(bring), not seen.has(false), seen)
		await _countdown_over()
		var held_in: int = me.arsenal.weapon
		var in_hand: bool = me.held_handler() != null and me.held_handler().in_hand()
		var fresh: bool = not is_instance_valid(left)   # (a new player, not the one you were)
		if win:
			me.arsenal.switch_to(back)
			me.arsenal.process_mode = Node.PROCESS_MODE_DISABLED   # (held there: half-way through the switch as you leave)
		else:
			me.arsenal.set_weapon(back)
		if there and win:
			var boss = ar.all_fighters()[0]
			await _until(func() -> bool:   # (one blow only takes it to the fall, where it goes on)
				if not ar.won:   # (while it falls it counts as dead)
					boss.health.take_damage(1.0e6, me.global_position)
				return ar.won, 900)
		elif there:
			me.invulnerable = false
			me.take_hit(10000.0, Vector3.ZERO, "test")
		var ended: bool = there and await _until(func() -> bool: return (ar.won if win else ar.lost) and ar.since_end() >= ar.retry_delay, 600)
		var e := InputEventAction.new()
		e.action = "interact"
		e.pressed = true
		Input.parse_input_event(e)
		var home: bool = await _until(func() -> bool:
			var r = get_first_node_in_group("run")
			return r != null and r.mode == 7 and current_scene.find_child("BladeDoor", true, false) != null, 600)
		e = InputEventAction.new()
		e.action = "interact"
		Input.parse_input_event(e)
		await _frames(30)
		var at: Vector3 = get_first_node_in_group("player").global_position
		var held_out: int = get_first_node_in_group("player").arsenal.weapon
		_check("vertigo: the weapon in your hands comes with you into THE BLADE's fight (%s) and back out (%s)" % [W.title_of(bring), W.title_of(back)],
			there and home and fresh and in_hand and held_in == bring and held_out == back, [fresh, in_hand, W.title_of(held_in), W.title_of(held_out)])
		_check("vertigo: into THE BLADE's fight by its door, no door in there, %s, E on that screen: out of the same door" % ("win" if win else "lose"),
			there and no_door and ended and home and at.distance_to(current_scene.find_child("BladeDoor", true, false).exit_point()) < 1.0,
			[went, there, no_door, ended, home, at])
	Progress.beaten = beaten_was
	await _pause_back_checks()
	Trip.clear()
	# One that's off in its own file and on in the Lab (the rail) comes along too; turned off while you're away, you hold the
	# first one you carry instead.
	var lab = root.get_node("Lab")
	var rail: int = W.slot_of(&"rail")
	var off_at_first: bool = not get_first_node_in_group("player").arsenal.loadout().has(rail)
	lab.set_value("Rail", "in_loadout", true)
	get_first_node_in_group("player").arsenal.set_weapon(rail)
	var held: Array = []
	for on: bool in [true, false]:
		var old: int = get_first_node_in_group("player").get_instance_id()
		if not on:
			lab._overrides["Rail"]["in_loadout"] = false   # (only for the next place: the one you're in doesn't hear it)
		await _until(func() -> bool: return not root.get_node("Transition").busy(), 600)
		root.get_node("Transition").reload()
		await _until(func() -> bool:
			var now = get_first_node_in_group("player")
			return now != null and now.get_instance_id() != old and now.is_node_ready(), 600)
		await _frames(20)
		var ars = get_first_node_in_group("player").arsenal
		held.append([W.def(ars.weapon).id, ars.loadout().has(ars.weapon), ars.weapon == ars.loadout()[0]])
	_check("vertigo: a weapon you turned on in the Lab comes with you too; one that's off in the new place: you hold the first you carry",
		off_at_first and held[0][0] == &"rail" and held[0][1] and held[1][0] != &"rail" and held[1][2], [off_at_first, held])
	lab.set_value("Rail", "in_loadout", null)


## THE PIT's door, the other one on the plaza: in, win, up through the torn ceiling into THE THROAT, back down the hole into the Pit, lose, "leave":
## out of the same door, however far you went.
func _pit_door_checks() -> void:
	var door = current_scene.find_child("PitDoor", true, false)
	_check("vertigo: the other door on the plaza is THE PIT's: open, its own colour, with its beam", door != null and not door.locked() and door.get_node_or_null("Beam") != null
		and door.interact_prompt() == "enter THE PIT" and not door.color.is_equal_approx(current_scene.find_child("BladeDoor", true, false).color), [door])
	if door == null:
		return
	var beaten_was: Dictionary = Progress.beaten.duplicate()
	var in_mode := func(m: int) -> bool:
		var r = get_first_node_in_group("run")
		var q = get_first_node_in_group("player")
		return r != null and is_instance_valid(r) and r.mode == m and q != null and q.is_node_ready() and not root.get_node("Transition").busy()
	await _until(func() -> bool: return not root.get_node("Transition").busy(), 600)
	var went: bool = await _door_enter("PitDoor")
	var there: bool = await _until(func() -> bool: return in_mode.call(17) and get_first_node_in_group("fight_arenas") != null and not get_first_node_in_group("fight_arenas").all_fighters().is_empty(), 1500)
	var trip: bool = there and get_first_node_in_group("run").trip
	await _countdown_over()
	var up := false
	var down := false
	var still := false
	if there:
		var ar = get_first_node_in_group("fight_arenas")
		get_first_node_in_group("player").invulnerable = true
		for i in 300:
			for f in ar.all_fighters():
				if is_instance_valid(f) and not f.health.is_dead:
					f.health.take_damage(1.0e6, f.global_position, false)
			if ar.won:
				break
			await _frames(5)
		var draught = ar.find_child("Draught", true, false)
		await _until(func() -> bool: return is_instance_valid(draught) and draught.blowing, 600)
		if ar.won and draught.blowing:
			_put(get_first_node_in_group("player"), ar.global_position + Vector3(-18, 30.1, 14))   # (the perch under the hole)
			up = await _until(in_mode.bind(23), 1200)
	if up:
		get_first_node_in_group("player").invulnerable = true
		await _until(func() -> bool: return get_first_node_in_group("player").is_on_floor(), 400)
		await _frames(60)
		_put(get_first_node_in_group("player"), Vector3(0, 1.0, 32.2))   # (over the hole in the bone hall)
		down = await _until(func() -> bool: return in_mode.call(17) and get_first_node_in_group("fight_arenas") != null, 1200)
	if down:
		still = get_first_node_in_group("run").trip
		await _countdown_over()
		var ar = get_first_node_in_group("fight_arenas")
		var me = get_first_node_in_group("player")
		await _until(func() -> bool: return get_first_node_in_group("run").state == get_first_node_in_group("run").State.FIGHT, 300)
		me.invulnerable = false
		me.take_hit(1.0e6, Vector3.ZERO, "test")
		await _until(func() -> bool: return ar.lost and ar.since_end() >= ar.retry_delay, 600)
		ar.leave()
	var home: bool = down and await _until(func() -> bool: return in_mode.call(7) and current_scene.find_child("PitDoor", true, false) != null, 1500)
	await _frames(30)
	var at: Vector3 = get_first_node_in_group("player").global_position
	_check("vertigo: in by THE PIT's door, up through its ceiling into THE THROAT, back down the hole, and \"leave\" still takes you out of that door",
		went and there and trip and up and down and still and home and at.distance_to(current_scene.find_child("PitDoor", true, false).exit_point()) < 1.0,
		{"went": went, "there": there, "trip": trip, "up": up, "down": down, "still": still, "home": home, "at": at})
	Progress.beaten = beaten_was
	Trip.clear()
	Trip.fight_left = -1


## ENDLESS, the third one: in, the waves begin, you die, "leave": out of the same door.
func _endless_door_checks() -> void:
	var door = current_scene.find_child("EndlessDoor", true, false)
	_check("vertigo: the endless mode's door is on the plaza: open, its own colour, with its beam", door != null and not door.locked() and door.get_node_or_null("Beam") != null
		and door.interact_prompt() == "enter ENDLESS" and ["BladeDoor", "PitDoor"].all(func(n: String) -> bool: return not door.color.is_equal_approx(current_scene.find_child(n, true, false).color)), [door])
	if door == null:
		return
	var FR = load("res://scripts/enemies/arena/fight_records.gd")
	var kept := [FR.all.duplicate(true), FR.path, FR.loaded]
	FR.path = "user://test_endless_door.json"
	FR.all = {}
	FR.loaded = true
	var in_mode := func(m: int) -> bool:
		var r = get_first_node_in_group("run")
		var q = get_first_node_in_group("player")
		return r != null and is_instance_valid(r) and r.mode == m and q != null and q.is_node_ready() and not root.get_node("Transition").busy()
	await _until(func() -> bool: return not root.get_node("Transition").busy(), 600)
	var went: bool = await _door_enter("EndlessDoor")
	var there: bool = await _until(func() -> bool: return in_mode.call(33) and get_first_node_in_group("fight_arenas") != null and get_first_node_in_group("fight_arenas").number == 1, 1500)
	var trip: bool = there and get_first_node_in_group("run").trip
	var over := false
	if there:
		var ar = get_first_node_in_group("fight_arenas")
		var me = get_first_node_in_group("player")
		me.invulnerable = false
		me.take_hit(1.0e6, Vector3.ZERO, "test")
		over = await _until(func() -> bool: return ar.lost and ar.since_end() >= ar.retry_delay, 600)
		ar.leave()
	var home: bool = over and await _until(func() -> bool: return in_mode.call(7) and current_scene.find_child("EndlessDoor", true, false) != null, 1500)
	await _frames(30)
	var at: Vector3 = get_first_node_in_group("player").global_position
	_check("vertigo: in by the endless mode's door, the first wave begins, you die, and \"leave\" takes you out of that door again",
		went and there and trip and over and home and at.distance_to(current_scene.find_child("EndlessDoor", true, false).exit_point()) < 1.0, [went, there, trip, over, home, at])
	FR.all = kept[0]
	FR.path = kept[1]
	FR.loaded = kept[2]
	Trip.clear()


## VERTIGO: the tall hub. One fight door for now, THE BLADE's (2026-12-19): its other frames
## are sealed. Spawn on the street, the model city, updrafts (lift, top out,
## give air jumps back, Lab switch), time per height band, and a trip out of a door and back
## (a sealed frame opened as a door to the test dummy for it).
func _vertigo_checks() -> void:
	var lab = root.get_node("Lab")
	await _switch_mode(7, 12)
	var lvl = current_scene.get_node_or_null("Vertigo")
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	_check("vertigo: built, three doors open (THE BLADE's, THE PIT's, the endless mode's) and eight frames sealed, no boss in it", lvl != null and get_nodes_in_group("portals").size() == 3 \
		and get_nodes_in_group("reserved_doors").size() == 8 and get_nodes_in_group("fighters").is_empty(),
		[lvl, get_nodes_in_group("portals").size(), get_nodes_in_group("reserved_doors").size()])
	_check("vertigo: you start on the street, the spire's room holds the model city", player.is_on_floor() and absf(player.global_position.y) < 0.3 \
		and lvl.get_node("ModelCity").get_child_count() > 5, [player.global_position])
	await _hub_door_checks("vertigo")
	# A sealed frame has no beam and no sign; the beam knobs are still there for fight doors.
	var sealed_quiet: bool = get_nodes_in_group("reserved_doors").all(func(d): return d.get_node_or_null("Beam") == null and not d.is_in_group("interactables"))
	_check("vertigo doors: sealed frames have no beam and can't be used; Lab door_beacons / door_beacon_strength still described",
		sealed_quiet and lab.knob_doc("Lab", "door_beacons") != "" and lab.knob_doc("Lab", "door_beacon_strength") != "", sealed_quiet)
	# Updraft: carries you up, tops out near its top, gives air jumps back; Lab switch off.
	var u = null
	for c in get_nodes_in_group("updrafts"):
		if c.global_position.is_equal_approx(Vector3(0, 0, 12)):
			u = c
	_put(player, u.global_position + Vector3.UP * 0.2)
	player.air_jump._left = false
	player.double_jump._left = false
	await _frames(45)
	var rising: bool = player.global_position.y > 6.0 and player.double_jump.is_ready() and player.air_jump.is_ready()
	await _frames(150)
	var y_top: float = player.global_position.y
	_check("vertigo: an updraft lifts you, gives your air jumps back, lets you float off its top", rising \
		and y_top > u.height - 4.0 and y_top < u.height + 2.5, [rising, y_top, u.height])
	# A slam goes straight through: mid-slam, the updraft leaves your fall speed alone.
	_put(player, u.global_position + Vector3.UP * 12.0)
	await physics_frame
	await physics_frame
	var could: bool = player.slam.can_slam() and u._inside.has(player)
	player.slam.start()
	var vy_before: float = player.velocity.y
	u._physics_process(0.1)
	var vy_after: float = player.velocity.y
	player.slam.stop()
	_check("vertigo: a slam goes straight through an updraft (the lift leaves its fall speed alone)", could and vy_before < -10.0 \
		and is_equal_approx(vy_after, vy_before), [could, vy_before, vy_after])
	# Something else leaving it (a friend's body is a StaticBody3D): ignored, you stay in its list
	# (it threw a typed-array error each time: 83 in a session online, 2026-12-13).
	var other := StaticBody3D.new()
	u.body_exited.emit(other)
	other.free()
	_check("vertigo: something that isn't a player leaving an updraft is ignored (you stay lifted)", u._inside.has(player))
	lab.set_value("Updrafts", "enabled", false)
	_put(player, u.global_position + Vector3.UP * 0.2)
	await _frames(30)
	var off_y: float = player.global_position.y
	lab.set_value("Updrafts", "enabled", null)
	_check("vertigo: Lab > Updrafts switch turns them off (and has a description)", off_y < 1.0 and u.enabled \
		and lab.knob_doc("Updrafts", "lift_speed") != "", [off_y])
	var lt: Dictionary = lvl.layer_time
	_check("vertigo: time per height band is counted (street / city / scaffold / sky / air)", lt["city"] > 0.0 and lt["scaffold"] > 0.0 \
		and lt["air"] > 0.0 and lvl.layer_of(0.0) == "street" and lvl.layer_of(40.0) == "sky", lt)
	for i in 900:
		if lvl.nav_ready:
			break
		await physics_frame
	_check("vertigo: navmesh bakes, roofs have jump links; the enemy spots are kept (online respawns use them)", lvl.nav_ready and lvl.jump_links.size() >= 15 \
		and lvl.spawn_points.size() > 60 and lvl.respawn_spots().size() > 40, [lvl.nav_ready, lvl.nav.bake_ms, lvl.jump_links.size(), lvl.spawn_points.size()])
	# Built in the editor (scenes/levels/vertigo/vertigo.tscn): its pieces became the city (none left as
	# nodes), the hook posts are counted from the purple ones, its doors are the placed parts.
	var left_pieces: int = lvl.find_children("*", "Piece", true, false).size()
	_check("vertigo: built from its scene: 400+ pieces taken in, none left; hook points from the purple posts; the placed doors (THE BLADE's, THE PIT's, the endless mode's, eight sealed)",
		lvl.pieces_taken > 400 and left_pieces == 0 and lvl.hook_points.size() >= 10 and lvl.door_spots().keys() == ["blade", "beast", "endless"] and _sealed_doors(lvl) == 8,
		[lvl.pieces_taken, left_pieces, lvl.hook_points.size(), lvl.door_spots().keys(), _sealed_doors(lvl)])
	_check("vertigo: no enemies are sent in (the old ones are in legacy/)", current_scene.find_child("Encounters", true, false) == null \
		and get_nodes_in_group("enemies").is_empty())
	await _vertigo_district_checks(lvl)
	await _vertigo_city_checks(lvl)
	await _vertigo_spotlight_checks(lvl)
	await _vertigo_fog_checks()
	await _coin_checks()
	await _arcade_checks()
	await _blade_door_checks()
	await _pit_door_checks()
	await _endless_door_checks()
	# A trip with the door back switched on (off for now): it lands you at the door you took in VERTIGO.
	lab.set_value("Lab", "door_back_in_fights", true)
	var test_door = _open_test_door("Sealed1", "dummy")
	var went: bool = await _door_enter("Sealed1")
	var run_node = get_first_node_in_group("run")
	var in_fight: bool = went and run_node.mode == 12 and run_node.trip
	await _frames(40)
	var back_door: Node = current_scene.find_child("DoorBack", true, false)
	var back_window: bool = back_door != null and back_door._pane.material_override is ShaderMaterial \
		and (back_door._pane.material_override as ShaderMaterial).get_shader_parameter("horizon_color") == load("res://resources/skies/hollow_city.tres").horizon_color
	var back_ok: bool = await _use_door(current_scene.find_child("DoorBack", true, false))
	await _frames(10)
	run_node = get_first_node_in_group("run")
	player = get_first_node_in_group("player")
	_check("vertigo: a door trip comes back to VERTIGO, out of the same door", in_fight and back_ok and run_node.mode == 7 \
		and player.global_position.distance_to(current_scene.find_child("Sealed1", true, false).exit_point()) < 1.0, [in_fight, back_ok, run_node.mode, player.global_position])
	lab.set_value("Lab", "door_back_in_fights", null)
	_check("vertigo: the door back is a window into VERTIGO's own sky (the Hollow City)", back_window)
	test_door = _open_test_door("Sealed1", "dummy")
	await _door_window_checks(lab, test_door)
	# Touching a door does nothing (doors take E). A gated door opens once the four tutorial fights
	# are beaten (or the Lab knob): no door is gated now, so the test door is gated for the check.
	test_door._armed = 0.0
	_put(player, test_door.global_position + Vector3.UP * 0.1)
	await _frames(5)
	var touch_stays: bool = get_first_node_in_group("run").mode == 7
	test_door.gated = true
	var gate_was: Array = Progress.GATE_NEEDS
	Progress.GATE_NEEDS = ["FIGHT A", "FIGHT B"]   # (no tutorial fights now: a made-up pair, for the gate itself)
	var gate: Array = Progress.GATE_NEEDS
	var beaten_was: Dictionary = Progress.beaten.duplicate()
	Progress.beaten.clear()
	for b: String in gate.slice(0, gate.size() - 1):
		Progress.beaten[b] = true
	var shut_short: bool = test_door.locked()
	Progress.beaten[gate[-1]] = true
	var open_all: bool = not test_door.locked()
	Progress.beaten.clear()
	lab.level_tuning.doors_unlocked = true
	var lab_open: bool = not test_door.locked()
	lab.level_tuning.doors_unlocked = false
	var shut_again: bool = test_door.locked()
	test_door.gated = false
	Progress.beaten = beaten_was
	Progress.GATE_NEEDS = gate_was
	_check("vertigo doors: touch does nothing; a gated door opens once every fight it needs is beaten (not one short), or by the switch that opens them all",
		touch_stays and shut_short and open_all and lab_open and shut_again and not test_door.locked(), [touch_stays, shut_short, open_all, lab_open, shut_again, gate])
	# Dying on a trip: the fight's death screen; its "leave" takes you back, out of that door.
	await _door_enter("Sealed1")
	player = get_first_node_in_group("player")
	run_node = get_first_node_in_group("run")
	var died_in_fight: bool = run_node.mode == 12 and run_node.fight != null
	await _countdown_over()
	player.invulnerable = false
	player.take_hit(10000.0, Vector3.ZERO, "test")
	await _frames(20)
	var lost: bool = get_first_node_in_group("run").state == get_first_node_in_group("run").State.LOST
	if died_in_fight:
		run_node.fight.leave()
	await _frames(30)
	run_node = get_first_node_in_group("run")
	player = get_first_node_in_group("player")
	_check("vertigo doors: dying on a trip shows the fight's death screen; leave goes back to VERTIGO at that door", died_in_fight and lost and run_node.mode == 7 \
		and player.global_position.distance_to(current_scene.find_child("Sealed1", true, false).exit_point()) < 1.5, [died_in_fight, lost, run_node.mode, player.global_position])
	player.invulnerable = true
	Trip.clear()
	await _mode_back(8)


## Coins: the wallet earns and spends (nothing saved in test runs); the HUD shows them. (Kills
## paid them: the old enemies, now in legacy/. The Fight Kit's enemies don't pay yet.)
func _coin_checks() -> void:
	var w = root.get_node("Wallet")
	var start: int = w.coins
	var file_before: String = FileAccess.get_file_as_string(w.PATH) if FileAccess.file_exists(w.PATH) else "(none)"
	var seen := []
	var on_change := func(total: int, delta: int) -> void: seen.append([total, delta])
	w.changed.connect(on_change)
	w.earn(10)
	var broke: bool = not w.spend(start + 11)
	var paid: bool = w.spend(4)
	var wallet_ok: bool = w.coins == start + 6 and broke and paid and w.can_afford(start + 6) and not w.can_afford(start + 7) \
		and seen == [[start + 10, 10], [start + 6, -4]] and (FileAccess.get_file_as_string(w.PATH) if FileAccess.file_exists(w.PATH) else "(none)") == file_before
	_check("coins: the wallet earns, spends, refuses what you can't afford (nothing saved in test runs)", wallet_ok, [w.coins - start, broke, paid, seen])
	var hud = get_first_node_in_group("hud")
	await physics_frame
	var shown: bool = hud.counters.coins_label.visible
	hud.counters.coin_counter = false
	var hidden: bool = not hud.counters.coins_label.visible
	hud.counters.coin_counter = true
	_check("coins: the HUD shows them in gold under the kill counter, from the first coin (Lab switch hides it)",
		shown and hidden and hud.counters.coins_label.visible and hud.counters.coins_label.text == "coins: %d" % w.coins and hud.counters.coins_label.position.y >= hud.counters.kills_label.position.y
		and hud.counters.coin_counter == true, [hud.counters.coins_label.visible, hud.counters.coins_label.text, w.coins])
	w.changed.disconnect(on_change)
	w.coins = start
	await _hud_panel_checks()


## VERTIGO's haze: on its own copy of the environment (the shared one stays clear, so other
## levels have none), thicker low down, driven live by the Lab's Fog knobs.
func _vertigo_fog_checks() -> void:
	var look = root.get_node("Look")
	var lab = root.get_node("Lab")
	var env: Environment = look.fog_env()
	var we: WorldEnvironment = root.find_children("*", "WorldEnvironment", true, false)[0]
	var shared: Environment = load("res://assets/environment/arena_env.tres")
	_check("vertigo fog: on, on VERTIGO's own environment, the sky left clear; the shared one stays clear",
		env != null and we.environment == env and env.fog_enabled and is_equal_approx(env.fog_density, look.fog_density) \
		and is_equal_approx(env.fog_height_density, look.fog_low) and env.fog_sky_affect == 0.0 and env != shared and not shared.fog_enabled,
		[env, shared.fog_enabled])
	lab.set_value("Look", "fog_density", 0.012)
	var thick: float = env.fog_density
	lab.set_value("Look", "fog", false)
	var off: bool = not env.fog_enabled
	lab.set_value("Look", "fog_density", null)
	lab.set_value("Look", "fog", null)
	_check("vertigo fog: Lab knobs change it live; switch off clears it, back on returns (described)",
		is_equal_approx(thick, 0.012) and off and env.fog_enabled and is_equal_approx(env.fog_density, look.fog_density) \
		and lab.knob_doc("Look", "fog") != "" and lab.knob_doc("Look", "fog_low") != "", [thick, off])
	# Its colour goes with the sky (it kept the sky's when that was switched off, until a fog setting moved).
	var skies = root.get_node("Skies")
	var with_sky: Array = [env.fog_light_color, skies.haze_color()]
	lab.set_value("Sky", "enabled", false)
	var no_sky: Color = env.fog_light_color
	lab.set_value("Sky", "enabled", null)
	_check("vertigo fog: the haze has the sky's colour, its own with the sky switched off, and the sky's again when it's back on",
		skies.active() and with_sky[0].is_equal_approx(with_sky[1]) and no_sky.is_equal_approx(look.fog_color) and not no_sky.is_equal_approx(with_sky[0]) \
		and env.fog_light_color.is_equal_approx(with_sky[0]), [with_sky, no_sky, env.fog_light_color])
	lab.set_value("Look", "fog_own_color", true)
	lab.set_value("Look", "fog_color", Color(0.9, 0.1, 0.1))
	await _frames(3)   # (the sky lights the place anew every frame)
	var own: Color = env.fog_light_color
	lab.set_value("Look", "fog_own_color", null)
	lab.set_value("Look", "fog_color", null)
	await _frames(3)
	_check("vertigo fog: with Fog Own Color on it has the colour you set and keeps it, off it has the sky's again",
		skies.active() and own.is_equal_approx(Color(0.9, 0.1, 0.1)) and env.fog_light_color.is_equal_approx(skies.haze_color()), [own, env.fog_light_color])


## VERTIGO's districts: the foundry's lava (burns, islands safe, never more
## than a few metres from a way out), the dig (floor 6 m down, out by ramp or updraft), the
## offices (every room reachable on foot, vents only by sliding, skylights to drop through),
## the alley (a clear line end to end), low cover, the water tower (blast jump yes, jump +
## grab no), every enemy spot sane.
func _vertigo_city_checks(lvl) -> void:
	var lab = root.get_node("Lab")
	var look = lvl.get_node("Skin")
	var covers: Array = look.find_children("*", "CityCover", true, false)
	var idle: Array = covers.filter(func(c): return c.covered == 0).map(func(c): return c.name)
	_check("city look: every cover in VERTIGO found the blocks it's for", covers.size() >= 108 and idle.is_empty(), [covers.size(), idle])
	# The signs' boards: the same size is one shape, the same colour one material (170 of each were 0.3 ms a frame).
	var signs: Array = lvl.find_children("*", "CitySign", true, false).filter(func(s: Node) -> bool: return s.board.x > 0.0 and s.board.y > 0.0)
	var boards := {}
	var off := []
	for s: CitySign in signs:
		var b: MeshInstance3D = s.get_children(true).filter(func(c: Node) -> bool: return c is MeshInstance3D)[0]
		boards[b.mesh] = true
		boards[b.material_override] = true
		if not (b.mesh as BoxMesh).size.is_equal_approx(Vector3(s.board.x, s.board.y, 0.06)) or (b.material_override as StandardMaterial3D).albedo_color != s.board_color:
			off.append(s.name)
	_check("city signs: each has its own size and colour of board, and those that are the same share them", signs.size() > 100 and off.is_empty() and boards.size() < signs.size(), [signs.size(), boards.size(), off])
	# The low walls and loose blocks on the dark street (they vanished in black iron): a pale look, none left dark.
	var pale: ShaderMaterial = load("res://assets/materials/city/low_block.tres")
	var pale_ones: int = covers.reduce(func(n, c): return n + (c.covered if c.material == pale else 0), 0)
	var dark_ones: Array = covers.filter(func(c): return c.instead_of == load("res://resources/surfaces/block.tres") and c.material == load("res://assets/materials/city/ledge.tres")).map(func(c): return c.name)
	var paint: Color = pale.get_shader_parameter("iron")
	_check("city look: the 17 low blocks on the dark street have the pale look, none the black iron", pale_ones == 17 and dark_ones.is_empty() \
		and paint.get_luminance() > 0.3, [pale_ones, dark_ones, paint])
	# Only the look. Each building (x, height, z): its block is still there, a ray down its middle meets
	# the roof, one from the street north of it its wall.
	var wrong := []
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	for b: Vector3 in [Vector3(-52, 12, 74), Vector3(-74, 15, 74), Vector3(-52, 15, 52), Vector3(-74, 12, 52),
			Vector3(-30, 15, 74), Vector3(-30, 15, 52), Vector3(-30, 12, 30), Vector3(-52, 15, 30), Vector3(-74, 15, 30),
			Vector3(-30, 6, -30), Vector3(-30, 15, -52), Vector3(-30, 9, -74), Vector3(-52, 15, -30), Vector3(-52, 12, -52),
			Vector3(-52, 12, -74), Vector3(-74, 9, -30), Vector3(-74, 15, -52), Vector3(-74, 15, -74)]:
		var blocks: int = lvl.parts.filter(func(p): return p["xf"].origin.is_equal_approx(Vector3(b.x, b.y * 0.5, b.z)) and p["size"].is_equal_approx(Vector3(16, b.y, 16))).size()
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(b + Vector3(0, 1, 0), b - Vector3(0, 2, 0), 1))
		var side := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(b.x, 1.0, b.z - 10.0), Vector3(b.x, 1.0, b.z), 1))
		if blocks != 1 or absf(down.get("position", Vector3.ZERO).y - b.y) > 0.1 or absf(side.get("position", Vector3.ZERO).z - b.z + 8.0) > 0.1:
			wrong.append([b, blocks, down.get("position"), side.get("position")])
	# The lava spa: decks (x, top, z), a soap bar and a block in the lava from above, a mural from its side.
	for at: Vector3 in [Vector3(30, 15, 48), Vector3(52, 18, 48), Vector3(74, 12, 26), Vector3(74, 6, 70), Vector3(66, 30, 66), Vector3(34.5, 25, 41.8), Vector3(63, 1.5, 85)]:
		var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1, 0), at - Vector3(0, 1, 0), 1))
		if absf(top.get("position", Vector3.ZERO).y - at.y) > 0.1:
			wrong.append([at, top.get("position")])
	for z: float in [32.0, 48.0]:
		var mural := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(60.5, 3, z), Vector3(63, 3, z), 1))
		if absf(mural.get("position", Vector3.ZERO).x - 62.6) > 0.1:
			wrong.append(["mural", z, mural.get("position")])
	# The terraces: the spiral's steps, the knitted house's frame, a bridge from above; the lips round an air column
	# aren't a step: the street is still the street there.
	for at: Vector3 in [Vector3(-60, 22, -60), Vector3(-66.4, 38, -56.3), Vector3(-74, 18, -74), Vector3(0, 15, -52), Vector3(-52, 15, 0),
			Vector3(-86.5, 9, -85), Vector3(-43.35, 0, -41), Vector3(-60.65, 0, -63)]:
		var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1, 0), at - Vector3(0, 1, 0), 1))
		if absf(top.get("position", Vector3.INF).y - at.y) > 0.1:
			wrong.append([at, top.get("position")])
	# The offices: the roof, and through every skylight down to the floor. The frames the walls' look paints are round
	# real openings: each door and vent it knows is open, and beside and above it there's wall.
	for at: Vector3 in [Vector3(-70, 5.5, 1), Vector3(-35, 5.5, -13), Vector3(-25.5, 2.6, 0), Vector3(-87, 2.6, 10), Vector3(-46, 0, 2.1),
			Vector3(-77, 0, -8), Vector3(-77, 0, 8), Vector3(-63, 0, -8), Vector3(-63, 0, 8), Vector3(-35, 0, -8), Vector3(-35, 0, 8)]:
		var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, 7, at.z), at - Vector3(0, 1, 0), 1))
		if absf(top.get("position", Vector3.INF).y - at.y) > 0.1:
			wrong.append(["office", at, top.get("position")])
	var gaps := RegEx.create_from_string("vec4\\(([-.0-9]+), ([-.0-9]+), ([-.0-9]+), ([-.0-9]+)\\)").search_all(
		_shader_text("res://assets/shaders/city/office_walls.gdshader").get_slice("GAP[16] = {", 1).get_slice("}", 0))
	for g in gaps:
		var mid := Vector3(g.get_string(1).to_float(), 0.0, g.get_string(2).to_float())
		var wide := g.get_string(3).to_float()
		var high := g.get_string(4).to_float()
		var along := Vector3(1, 0, 0) if wide > 0.0 else Vector3(0, 0, 1)
		var over := Vector3(0, 0, 1) if wide > 0.0 else Vector3(1, 0, 0)
		for p: Array in [[0.0, high - 0.15, false], [absf(wide) * 0.5 - 0.15, 0.5, false], [0.15 - absf(wide) * 0.5, 0.5, false],
				[absf(wide) * 0.5 + 0.15, 0.5, true], [-absf(wide) * 0.5 - 0.15, 0.5, true], [0.0, high + 0.15, true]]:
			var at: Vector3 = mid + along * p[0] + Vector3(0, p[1], 0)
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(at - over * 0.9, at + over * 0.9, 1)).is_empty() == p[2]:
				wrong.append(["office gap", mid, p])
	if gaps.size() != 16:
		wrong.append(["office gaps", gaps.size()])
	# The spire: the lamp above it, the top, the collar's step, the desk inside; both vents open and only there. Each of
	# the twelve tongues is a ledge right where the tower's look paints a mouth (its lists: FIRST, FOOT).
	for at: Vector3 in [Vector3(0, 62, 2), Vector3(0, 40, 1), Vector3(4.5, 7.2, 4.5), Vector3(7, 4.2, 7), Vector3(0, 0.9, 2.5)]:
		var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.6, 0), at - Vector3(0, 1, 0), 1))
		if absf(top.get("position", Vector3.INF).y - at.y) > 0.1:
			wrong.append(["spire", at, top.get("position")])
	for v: Array in [[Vector3(0, 0.6, 7.5), Vector3(0, 0, 1), true], [Vector3(7.5, 0.6, 0), Vector3(1, 0, 0), true],
			[Vector3(0, 0.6, -7.5), Vector3(0, 0, 1), false], [Vector3(-7.5, 0.6, 0), Vector3(1, 0, 0), false],
			[Vector3(1.8, 0.6, 7.5), Vector3(0, 0, 1), false], [Vector3(7.5, 1.4, 0), Vector3(1, 0, 0), false]]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(v[0] - v[1], v[0] + v[1], 1)).is_empty() != v[2]:
			wrong.append(["spire vent", v[0]])
	var faces: String = _shader_text("res://assets/shaders/city/committee.gdshader")
	var first: PackedFloat64Array = faces.get_slice("FIRST[4] = {", 1).get_slice("}", 0).split_floats(",")
	var foot := faces.get_slice("FOOT = ", 1).to_float()
	for i in 12:
		var out: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)][i % 4]
		var under := foot + first[i % 4] + floorf(i / 4.0) * 10.0
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(out * 4.5 + Vector3(0, under - 1.5, 0), out * 4.5 + Vector3(0, under + 1.0, 0), 1))
		if absf(up.get("position", Vector3.INF).y - under) > 0.05:
			wrong.append(["tongue", i, under, up.get("position")])
	# The dig: its floor, both crate stacks, the long walls' tops, the toilet, the bridge from above; the planks lead out;
	# the fossils are painted on walls that are there; the bright line round the hole is where the street really ends.
	for at: Vector3 in [Vector3(32, -6, 0), Vector3(60, -6, -10), Vector3(50.5, 0, 0), Vector3(64.5, 1, 0), Vector3(40, 7, 6), Vector3(70, 7, -6),
			Vector3(64, 4, -18.5), Vector3(52, 15, 5), Vector3(87, 0, 0), Vector3(60, 0, 15.5)]:
		var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1, 0), at - Vector3(0, 1, 0), 1))
		if absf(top.get("position", Vector3.INF).y - at.y) > 0.1:
			wrong.append(["dig", at, top.get("position")])
	var planks := []
	for x: float in [58.0, 70.0, 82.0]:
		planks.append(space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 2, 10), Vector3(x, -5.9, 10), 1)).get("position", Vector3.INF).y)
	if not (planks[0] < planks[1] and planks[1] < planks[2] and planks[2] < 0.2):
		wrong.append(["dig planks", planks])
	var bones: String = _shader_text("res://assets/shaders/city/fossils.gdshader")
	var foot_at := Vector3(bones.get_slice("MIDDLE = ", 1).to_float(), bones.get_slice("FOOT = ", 1).to_float(), 0)
	var tall := bones.get_slice("TALL = ", 1).to_float()
	for z: float in [-6.0, 6.0]:
		var there: Array = lvl.parts.filter(func(p): return p["size"].is_equal_approx(Vector3(44, tall, 1)) and p["xf"].origin.is_equal_approx(foot_at + Vector3(0, tall * 0.5, z)))
		var side := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(45, 3, z - 2.0), Vector3(45, 3, z), 1))
		if there.size() != 1 or absf(side.get("position", Vector3.INF).z - z + 0.5) > 0.1:
			wrong.append(["dig wall", z, there.size(), side.get("position")])
	for m: String in ["street_dig", "street_spire"]:
		var hole: Vector4 = (load("res://assets/materials/city/%s.tres" % m) as ShaderMaterial).get_shader_parameter("hole")
		for e: Array in [[Vector3(hole.x, 0, -10), Vector3(1, 0, 0)], [Vector3(hole.z, 0, -10), Vector3(-1, 0, 0)], [Vector3(46, 0, hole.y), Vector3(0, 0, 1)], [Vector3(46, 0, hole.w), Vector3(0, 0, -1)]]:
			for way: float in [-0.1, 0.1]:
				var y: float = space.intersect_ray(PhysicsRayQueryParameters3D.create(e[0] + e[1] * way + Vector3(0, 1, 0), e[0] + e[1] * way - Vector3(0, 8, 0), 1)).get("position", Vector3.INF).y
				if absf(y - (0.0 if way < 0.0 else -6.0)) > 0.1:
					wrong.append(["dig edge", m, e, way, y])
	# The tall towers: each house the wet street knows (x, z, half as wide, height) has its roof and walls there; the
	# last one is hollow. Its look paints a way in: that's where it's really open, and only there.
	var tall_ones: PackedVector4Array = (load("res://assets/materials/city/street_towers.tres") as ShaderMaterial).get_shader_parameter("houses")
	for h: Vector4 in tall_ones.slice(0, 8):
		var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(h.x, h.w + 1.0, h.y), Vector3(h.x, h.w - 1.0, h.y), 1))
		if absf(top.get("position", Vector3.INF).y - h.w) > 0.05:
			wrong.append(["tower roof", h, top.get("position")])
		for out: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var foot_of := Vector3(h.x, 1.7, h.y)
			var face := space.intersect_ray(PhysicsRayQueryParameters3D.create(foot_of + out * (h.z + 2.0), foot_of, 1))
			if absf((face.get("position", Vector3.INF) - foot_of).dot(out) - h.z) > 0.05:
				wrong.append(["tower wall", h, out, face.get("position")])
	var palace: String = _shader_text("res://assets/shaders/city/palace_front.gdshader")
	var middle := palace.get_slice("vec2 middle = vec2(", 1).get_slice(")", 0).split_floats(",")
	var way_in := palace.get_slice("vec4 way_in = vec4(", 1).get_slice(")", 0).split_floats(",")
	var tall_at := palace.get_slice("float tall = ", 1).to_float()
	if tall_ones.size() != 9 or not is_equal_approx(tall_ones[8].x, middle[0]) or not is_equal_approx(tall_ones[8].y, middle[1]) or not is_equal_approx(tall_ones[8].w, tall_at):
		wrong.append(["palace", tall_ones, middle, tall_at])
	var palace_at := Vector3(middle[0], 0, middle[1])
	var gap_out := Vector3(way_in[0], 0, way_in[1])
	var gap_side := Vector3(-gap_out.z, 0, gap_out.x)
	for p: Array in [[gap_out, 0.0, way_in[3] - 0.15, false], [gap_out, way_in[2] - 0.15, 0.5, false], [gap_out, 0.15 - way_in[2], 0.5, false],
			[gap_out, way_in[2] + 0.15, 0.5, true], [gap_out, -way_in[2] - 0.15, 0.5, true], [gap_out, 0.0, way_in[3] + 0.15, true],
			[-gap_out, 0.0, 0.5, true], [gap_side, 0.0, 0.5, true], [-gap_side, 0.0, 0.5, true], [gap_out, 0.0, tall_at - 0.15, true], [-gap_out, 0.0, tall_at - 0.15, true]]:
		var across := Vector3(-p[0].z, 0, p[0].x)
		var at: Vector3 = palace_at + across * p[1] + Vector3(0, p[2], 0)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(at + p[0] * 8.0, at + p[0] * 4.5, 1)).is_empty() == p[3]:
			wrong.append(["palace wall", p])
	# ...the milk, its crate, a measuring post, the winners' stand, a low wall, the street.
	for at: Vector3 in [Vector3(0, 6.5, -72), Vector3(6, 1.2, -72), Vector3(42, 5, -83.4), Vector3(86.5, 5, -84.5), Vector3(9, 1.2, -65.5), Vector3(80, 0, -62)]:
		var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1, 0), at - Vector3(0, 1, 0), 1))
		if absf(top.get("position", Vector3.INF).y - at.y) > 0.1:
			wrong.append(["by the towers", at, top.get("position")])
	# The sewer: its look is painted from these numbers: the floor and every wall are really there; the bright lines in
	# the street are round its real ways down; the ground under the lava is right over its painted ceiling.
	var sewer: String = (load("res://assets/shaders/city/arrivals.gdshaderinc") as ShaderInclude).code
	var lane := sewer.get_slice("LANE = vec2(", 1).get_slice(")", 0).split_floats(",")
	var low := sewer.get_slice("FLOOR = ", 1).to_float()
	var far_end := sewer.get_slice("END = ", 1).to_float()
	var room_half := sewer.get_slice("ROOM = ", 1).to_float()
	var mid := (lane[0] + lane[1]) * 0.5
	for v: Array in [[Vector3(-30, low, mid), Vector3.DOWN], [Vector3(20, low, mid), Vector3.DOWN], [Vector3(0, low, 69), Vector3.DOWN],
			[Vector3(-20, low + 2, lane[0]), Vector3.FORWARD], [Vector3(30, low + 2, lane[0]), Vector3.FORWARD], [Vector3(-20, low + 2, lane[1]), Vector3.BACK], [Vector3(30, low + 2, lane[1]), Vector3.BACK],
			[Vector3(-far_end, low + 2, mid), Vector3.LEFT], [Vector3(far_end, low + 2, mid), Vector3.RIGHT],
			[Vector3(-room_half, low + 2, 69), Vector3.LEFT], [Vector3(room_half, low + 2, 69), Vector3.RIGHT], [Vector3(3, low + 2, 73), Vector3.BACK], [Vector3(31, -1, mid), Vector3.UP]]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(v[0] - v[1], v[0] + v[1] * 0.5, 1))
		if (hit.get("position", Vector3.INF) as Vector3).distance_to(v[0]) > 0.05:
			wrong.append(["sewer", v[0], hit.get("position")])
	var ways_down: PackedVector4Array = (load("res://assets/materials/city/street.tres") as ShaderMaterial).get_shader_parameter("more_holes")
	if ways_down.size() != 3:
		wrong.append(["ways down", ways_down])
	for h: Vector4 in ways_down:
		var c := Vector3((h.x + h.z) * 0.5, 0, (h.y + h.w) * 0.5)
		for out: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			for way: float in [-0.1, 0.1]:
				var at := c + out * (absf(out.x) * (h.z - h.x) * 0.5 + absf(out.z) * (h.w - h.y) * 0.5 + way)
				var y: float = space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.5, 0), at - Vector3(0, 8, 0), 1)).get("position", Vector3.INF).y
				if absf(y - (0.0 if way > 0.0 else low)) > 0.05:
					wrong.append(["way down", h, out, way, y])
	# Through the arch to the park the ground goes on: no gap between the street and the lawn.
	for x: float in [-9.8, -5.0, 0.0, 5.0, 9.8]:
		for z: float in [87.9, 88.1, 88.5, 88.9, 89.1]:
			var y: float = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 0.5, z), Vector3(x, -8, z), 1)).get("position", Vector3.INF).y
			if absf(y) > 0.05:
				wrong.append(["to the park", x, z, y])
	# The same wall from the park: the stones round the way through are painted where it's really open.
	var garden: String = _shader_text("res://assets/shaders/city/garden_wall.gdshader")
	var gate := garden.get_slice("vec2 gate = vec2(", 1).get_slice(")", 0).split_floats(",")
	for p: Array in [[gate[0] - 0.1, 4.0, false], [0.1 - gate[0], 4.0, false], [0.0, gate[1] - 0.1, false], [gate[0] + 0.1, 4.0, true], [-gate[0] - 0.1, 4.0, true], [0.0, gate[1] + 0.1, true]]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p[0], p[1], 92), Vector3(p[0], p[1], 88.5), 1)).is_empty() == p[2]:
			wrong.append(["the park's gate", p])
	# Nobody in the baths can be stood on or shot: the look has nothing solid in it.
	var solid: Array = look.find_children("*", "CollisionObject3D", true, false)
	var glass := []
	for ray in [[Vector3(-85, 20, 63), Vector3(-99, 20, 63)], [Vector3(-85, 30, 25), Vector3(-99, 30, 25)], [Vector3(-63, 20, 85), Vector3(-63, 20, 99)],
			[Vector3(50, 45, 85), Vector3(50, 45, 99)], [Vector3(85, 45, 50), Vector3(99, 45, 50)],
			[Vector3(-85, 50, -50), Vector3(-99, 50, -50)], [Vector3(-45, 30, -85), Vector3(-45, 30, -99)], [Vector3(85, 30, -5), Vector3(99, 30, -5)],
			[Vector3(43, 30, -85), Vector3(43, 30, -99)], [Vector3(85, 40, -55), Vector3(99, 40, -55)]]:
		glass.append(space.intersect_ray(PhysicsRayQueryParameters3D.create(ray[0], ray[1], 1)).get("position", Vector3.ZERO))
	_check("city look: the eighteen buildings, the lava spa, the terraces, the offices, the spire, the dig, the tall towers, the sewer and the glass walls are solid where the squares were, and nothing else is", wrong.is_empty() and solid.is_empty() \
		and absf(glass[0].x + 90.0) < 0.1 and absf(glass[1].x + 90.0) < 0.1 and absf(glass[2].z - 88.0) < 0.1 \
		and absf(glass[3].z - 88.0) < 0.1 and absf(glass[4].x - 90.0) < 0.1 \
		and absf(glass[5].x + 90.0) < 0.1 and absf(glass[6].z + 88.0) < 0.1 and absf(glass[7].x - 90.0) < 0.1 \
		and absf(glass[8].z + 88.0) < 0.1 and absf(glass[9].x - 90.0) < 0.1, [wrong, glass, solid])
	# A block that two covers touch is taken whole: nothing of the old south wall is still drawn behind its
	# glass (it was: the east glass, which cuts, only touched its end). The city's own wall is drawn there, at the same corner.
	var wall: Array = lvl.parts.filter(func(p): return p["xf"].origin.distance_to(Vector3(64, 35, 88.5)) < 1.0)
	var behind := 0
	var drawn := 0
	for m: MeshInstance3D in lvl.find_children("*", "MeshInstance3D", true, false):
		var citys: bool = m.get_parent() == look
		if wall.size() != 1 or m.mesh == null or look._squares.is_ancestor_of(m) or (look.is_ancestor_of(m) and not citys):
			continue
		for s in m.mesh.get_surface_count():
			if not citys and m.get_active_material(s) != wall[0]["mat"]:
				continue
			for v: Vector3 in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var there := int((m.global_transform * v).distance_to(Vector3(37, 70, 89)) < 0.1)
				drawn += there if citys else 0
				behind += 0 if citys else there
	_check("city look: the south wall isn't drawn a second time behind its glass", wall.size() == 1 and drawn > 0 and behind == 0, [wall.size(), drawn, behind])
	# The switch: one or the other, never both or neither; what's off doesn't run.
	var squares = look._squares
	var ship = look.get_node("Corner/Outside/Fish")
	var city: bool = look.visible and not squares.visible and ship.can_process()
	lab.set_value("Look", "city_look", false)
	var plain: bool = not look.visible and squares.visible and squares.get_child_count() > 0 and not ship.can_process()
	var was: Vector3 = ship.global_position
	await _frames(20)
	var still: bool = ship.global_position.is_equal_approx(was)
	lab.set_value("Look", "city_look", null)
	await _frames(20)
	_check("city look: the Lab switch brings the squares back and the city again (and is described)", city and plain and still \
		and look.visible and not squares.visible and not ship.global_position.is_equal_approx(was) and lab.knob_doc("Look", "city_look") != "",
		[city, plain, still, look.visible, squares.visible])


## Is p inside (or within `margin` of) any of the level's boxes? Turned ones (ramps, beams) count
## by their bounding box.
func _inside_solid(lvl, p: Vector3, margin := 0.0) -> bool:
	return lvl.parts.any(func(part: Dictionary) -> bool:
		var box: AABB = (part["xf"] as Transform3D) * AABB((part["size"] as Vector3) * -0.5, part["size"])
		return box.grow(margin).has_point(p))


## Is p over a liquid that hurts (its x/z)?
func _in_lava(lvl, p: Vector3) -> bool:
	return lvl.liquids.any(func(l) -> bool: return l.kind.hurts() and l.contains(p))


func _sealed_doors(lvl) -> int:
	return lvl.find_children("*", "Portal", true, false).filter(func(d) -> bool: return d.sealed).size()


func _vertigo_district_checks(lvl) -> void:
	var player = get_first_node_in_group("player")
	var map: RID = lvl.nav.get_navigation_map()
	var space := root.get_world_3d().direct_space_state
	var ray := func(a: Vector3, b: Vector3) -> Dictionary:
		var q := PhysicsRayQueryParameters3D.create(a, b)
		q.collision_mask = 1
		return space.intersect_ray(q)
	var path_to := func(a: Vector3, b: Vector3) -> bool:   # walkable all the way (the path ends where you asked)
		var p: PackedVector3Array = NavigationServer3D.map_get_path(map, a, b, true)
		return p.size() > 1 and p[-1].distance_to(b) < 1.0 and p[0].distance_to(a) < 1.0

	# Foundry: the lava field check, then "never stranded": every spot in the lava is
	# within 8 m of a way out (a ledge you can jump + grab, 0.4-3.2 m up; the street; an
	# updraft; the sewer hole).
	await _lava_field_checks("vertigo foundry", lvl, Vector3(52, 0.05, 41), Vector3(30, 1.6, 85))
	var outs: Array[Vector3] = []
	for part in lvl.parts:
		var top: float = part["xf"].origin.y + part["size"].y * 0.5
		if top >= 0.4 and top <= 3.2 and part["xf"].basis.is_equal_approx(Basis()):
			var c: Vector3 = part["xf"].origin
			var s: Vector3 = part["size"]
			for fx in [-0.5, 0.0, 0.5]:
				for fz in [-0.5, 0.0, 0.5]:
					outs.append(Vector3(c.x + s.x * fx, 0, c.z + s.z * fz))
	for u in lvl.updrafts:
		outs.append(Vector3(u.global_position.x, 0, u.global_position.z))
	var worst := 0.0
	var worst_at := Vector3.ZERO
	var x := 25.0
	while x < 90.0:
		var z := 25.0
		while z < 88.0:
			var p := Vector3(x, 0, z)
			if _in_lava(lvl, p):
				var d := minf(minf(p.x, p.z) - 24.0, 99.0)   # to the street at the foundry's edge
				for o: Vector3 in outs:
					d = minf(d, Vector2(o.x - p.x, o.z - p.z).length())
				if d > worst:
					worst = d
					worst_at = p
			z += 3.0
		x += 3.0
	_check("vertigo foundry: never stranded (every lava spot within 8 m of a ledge, the street or an updraft)", worst <= 8.0, [worst, worst_at])

	# PIQUE's crane stands in the lava: from the island by its mast a hop lands on its first
	# step; from the top step, jump then push forward and you're on the cab at the door.
	var hop := func(from: Vector3, yaw: float, forward_after: int) -> Vector3:
		_put(player, from + Vector3.UP * 0.1)
		player.rotation.y = yaw
		await _frames(6)
		if forward_after == 0:
			Input.action_press("move_forward")
			await _frames(2)
		Input.action_press("jump")
		await _frames(3)
		Input.action_release("jump")
		await _frames(maxi(forward_after - 3, 0))
		Input.action_press("move_forward")
		var left := false
		for f in 100:
			await physics_frame
			if not player.is_on_floor():
				left = true
			elif left:
				break
		Input.action_release("move_forward")
		await _frames(6)
		return player.global_position
	var step1: Vector3 = await hop.call(Vector3(63, 2.0, 59.5), atan2(-0.65, -0.76), 0)
	var cab: Vector3 = await hop.call(Vector3(67.5, 27.0, 63), atan2(1.0, 0.0), 10)
	_check("vertigo foundry: PIQUE's crane: the island by its mast hops onto the first step; the top step gets you onto the cab",
		absf(step1.y - 3.0) < 0.2 and absf(cab.y - 30.0) < 0.2 and absf(cab.x - 63.0) <= 4.0 and absf(cab.z - 63.0) <= 4.0, [step1, cab])

	# The dig: floor 6 m down; a walker gets out up the ramp, you get out on the updraft.
	var floor_hit: Dictionary = ray.call(Vector3(45, -2, 0), Vector3(45, -9, 0))
	var walk_out: bool = path_to.call(Vector3(31, -6, -10), Vector3(31, 0, -18.5))
	_put(player, Vector3(40, -5.9, 0))
	var top_y := -6.0
	for i in 120:
		await physics_frame
		top_y = maxf(top_y, player.global_position.y)
	_check("vertigo dig: floor 6 m down, walkers climb out by the ramp, the updraft carries you out", not floor_hit.is_empty() \
		and absf(floor_hit["position"].y + 6.0) < 0.05 and walk_out and top_y > 4.0, [floor_hit.get("position"), walk_out, top_y])

	# Offices: every room on foot from the plaza; a vent lets a slide through, not a walk;
	# a skylight lets you drop in, the roof round it holds you.
	var rooms_ok := true
	for c: Vector2 in VG_OFFICE_ROOMS:
		rooms_ok = rooms_ok and path_to.call(Vector3(-19, 0, 0), Vector3(c.x + 2.5, 0, c.y))
	var vent_low: bool = ray.call(Vector3(-72, 0.5, 6.5), Vector3(-68, 0.5, 6.5)).is_empty()
	var vent_high: bool = not ray.call(Vector3(-72, 1.5, 6.5), Vector3(-68, 1.5, 6.5)).is_empty()
	player.rotation.y = -PI * 0.5   # facing +x, at the A | B vent from the A side
	player.head.rotation.x = 0.0
	_put(player, Vector3(-73.5, 0.05, 6.5))
	Input.action_press("move_forward")
	for i in 50:
		await physics_frame
	var walked: float = player.global_position.x
	Input.action_press("slide")
	for i in 60:
		await physics_frame
		if player.global_position.x > -68.0:
			break
	var slid: float = player.global_position.x
	Input.action_release("slide")
	Input.action_release("move_forward")
	await _frames(10)
	var sky: Vector2 = VG_OFFICE_ROOMS[0]
	_put(player, Vector3(sky.x, VG_OFFICE_H + 2.0, sky.y))
	await _frames(50)
	var dropped: float = player.global_position.y
	_put(player, Vector3(sky.x + 4.0, VG_OFFICE_H + 1.0, sky.y))
	await _frames(40)
	var held: float = player.global_position.y
	_check("vertigo offices: every room reachable on foot; a vent: walk no, slide yes; drop through a skylight, the roof holds",
		rooms_ok and vent_low and vent_high and walked < -70.6 and slid > -68.0 and dropped < 0.5 and absf(held - VG_OFFICE_H - 0.5) < 0.2,
		[rooms_ok, vent_low, vent_high, walked, slid, dropped, held])

	# Alley: nothing on the middle line, end to end (a straight rail shot), and walkable.
	var clear: bool = ray.call(Vector3(-76, 1.0, VG_ALLEY_Z), Vector3(72, 1.0, VG_ALLEY_Z)).is_empty()
	_check("vertigo alley: 148 m straight with nothing in the way, walkable end to end, a perch and a balcony at the ends", clear \
		and path_to.call(Vector3(-70, 0, VG_ALLEY_Z), Vector3(70, 0, VG_ALLEY_Z)) and _inside_solid(lvl, Vector3(-86.5, 8.5, VG_ALLEY_Z)) \
		and _inside_solid(lvl, Vector3(86.5, 4.5, VG_ALLEY_Z)), [clear])

	# Low cover: 1.2 m blocks (crouch behind, hop over), ground on both sides.
	var covers: Array = lvl.parts.filter(func(p): return is_equal_approx(p["size"].y, 1.2) and absf(p["xf"].origin.y - 0.6) < 0.01)
	var cover_ok: bool = covers.size() >= 10
	for cv in covers:
		var o: Vector3 = cv["xf"].origin
		var s: Vector3 = cv["size"]
		var side := Vector3(0, 0, s.z * 0.5 + 1.0) if s.x > s.z else Vector3(s.x * 0.5 + 1.0, 0, 0)
		for sgn: float in [-1.0, 1.0]:
			var at: Vector3 = o + side * sgn
			cover_ok = cover_ok and not ray.call(at + Vector3.UP * 2.0, at + Vector3.DOWN * 1.0).is_empty() \
				and ray.call(at + Vector3.UP * 2.0, at + Vector3.DOWN * 1.0)["position"].y > -0.05
	_check("vertigo: low cover (1.2 m) round the plaza and streets, ground on both sides", cover_ok, covers.size())

	# Water tower: from the crate beside it, jump + double jump + grab can't reach its top;
	# with a Kickback in between (shotgun, right mouse, looking down) you climb onto it.
	var gun = player.gun
	var tw: Vector3 = VG_TOWER
	var reach_top := func(blast: bool) -> float:
		_put(player, Vector3(tw.x + 6.0, 1.25, tw.z))
		player.rotation.y = PI * 0.5   # facing -x, the tower
		player.head.rotation.x = 0.0
		await _frames(15)
		Input.action_press("move_forward")
		Input.action_press("jump")
		for i in 3:   # held a moment: the player reads it in its own physics step
			await physics_frame
		Input.action_release("jump")
		# 0 taking off, 1 rising, 2 blasted (waiting to rise), 3 rising again, 4 double-jumped
		var stage := 0
		for i in 180:
			await physics_frame
			var vy: float = player.velocity.y
			match stage:
				0:
					if vy > 2.0:
						stage = 1
				1:
					if vy < 0.5:   # the top of the jump: blast, or straight to the double jump
						if blast:
							player.head.rotation.x = -1.45
							await physics_frame   # the camera rig copies the head's pitch once a frame; the gun aims with the camera
							gun.ammo = gun.stats.magazine_size
							player.arsenal.instance(1).second_cooldown = 0.0
							root.get_node("Lab").set_value("Assault rifle", "right_mouse", 1)   # (its grenade, not Burn Out)
							gun.try_second()
							root.get_node("Lab").set_value("Assault rifle", "right_mouse", null)
							player.head.rotation.x = 0.0
							stage = 2
						else:
							Input.action_press("jump")   # double jump, held (reaching for the ledge)
							stage = 4
				2:
					if vy > 2.0:
						stage = 3
				3:
					if vy < 0.5:
						Input.action_press("jump")
						stage = 4
				4:
					if player.is_on_floor():
						break
		Input.action_release("jump")
		Input.action_release("move_forward")
		await _frames(30)
		return player.global_position.y
	gun.player.arsenal.switch_to(1)
	await _frames(40)
	var no_blast: float = await reach_top.call(false)
	var with_blast: float = await reach_top.call(true)
	gun.player.arsenal.switch_to(0)
	_check("vertigo water tower: jump + double jump + grab falls short, a Kickback gets you on top", no_blast < VG_TOWER_TOP - 1.0 \
		and absf(with_blast - VG_TOWER_TOP) < 0.3, [no_blast, with_blast, VG_TOWER_TOP])

	# Every enemy spot: not inside anything, standing on something (ground and roof), not in
	# lava, in a district.
	var bad := []
	for sp: Dictionary in lvl.spawn_points:
		var p: Vector3 = sp["pos"]
		var under: Dictionary = ray.call(p + Vector3.UP * 0.5, p + Vector3.DOWN * 0.7)
		if _inside_solid(lvl, p + Vector3.UP * 1.0, 0.3) \
				or (sp["slot"] != "air" and (under.is_empty() or (sp["slot"] == "ground" and _in_lava(lvl, p)))):
			bad.append(sp)
	_check("vertigo: every enemy spot clear, standing on something, out of the lava, in a district", bad.is_empty() \
		and lvl.spawn_points.any(func(s): return s["district"] == "pit") and lvl.spawn_points.any(func(s): return s["district"] == "alley")
		and lvl.spawn_points.any(func(s): return s["district"] == "offices"), [bad.size(), bad.slice(0, 3)])
	var kept: Node = load("res://scenes/levels/vertigo/vertigo.tscn").instantiate()
	var later := kept.get_node("PlacesForLater").find_children("*", "Marker3D", true, false).size()
	kept.free()
	_check("vertigo: every enemy spot is a place to come back at, and the 38 places kept for later enemies are only there in the editor",
		lvl.spawn_points.size() == lvl.get_node("EnemySpots").get_child_count() and later == 38 and lvl.get_node_or_null("PlacesForLater") == null,
		[lvl.spawn_points.size(), later])


## The worlds' skies (Skies): VERTIGO gets the Hollow City's sky and light, the moon where the
## light comes from, a hand light on your weapon only; events come and go; the Lab and the
## setting change it live; online the host's seed and events win; leaving puts the plain
## environment and the sun back; the port gets the Night Port.
func _sky_checks() -> void:
	var lab = root.get_node("Lab")
	var skies = root.get_node("Skies")
	var settings = root.get_node("Settings")
	var shared: Environment = load("res://assets/environment/arena_env.tres")
	var main_scene: Node = load("res://scenes/main.tscn").instantiate()   # (the plain sun, before any world moves it)
	var sun_plain: DirectionalLight3D = main_scene.get_node("Sun")
	var sun0 := [sun_plain.light_energy, sun_plain.light_color, sun_plain.transform.basis]
	main_scene.free()
	# Every place has its world; places of one world share it.
	var M = load("res://scripts/game/modes.gd")
	var world := {}
	for m in M.LIST:
		world[m.key] = m.sky.resource_path.get_file().get_basename() if m.sky != null else ""
	_check("sky: every place has its world (VERTIGO and the third-person trial the Hollow City; practice, the kit test fights and the weapon range the Proving Sky; the Throat its own; the hall of the new ones is indoors)",
		world == {"dummy": "proving_sky", "gunner": "proving_sky", "hasp": "proving_sky", "winch": "proving_sky", "beast": "proving_sky", "headsman": "proving_sky", "reunion": "proving_sky", "undertaker": "proving_sky", "hide": "proving_sky", "choir": "proving_sky", "witness": "proving_sky", "deepmouth": "proving_sky", "knock": "proving_sky", "blade": "proving_sky", "bladefall": "proving_sky", "bladedark": "proving_sky", "vow": "proving_sky", "throat": "throat", "range": "proving_sky", "vertigo": "hollow_city", "arena": "proving_sky", "endless": "proving_sky", "pick": "indoor", "third": "hollow_city"}, world)
	# The classic box (practice) gets its world too; taking the place away puts the plain sky and sun back.
	await _switch_mode(1, 8)
	var we: WorldEnvironment = root.find_children("*", "WorldEnvironment", true, false)[0]
	var sun: DirectionalLight3D = root.find_child("Sun", true, false)
	var box_world: String = skies.look.title if skies.look != null else ""
	var box_env: bool = we.environment != shared and we.environment.sky.sky_material is ShaderMaterial
	var box: Node = current_scene.get_node("Arena")
	current_scene.remove_child(box)
	var plain_back: bool = skies.look == null and we.environment == shared and is_equal_approx(sun.light_energy, sun0[0]) \
		and sun.light_color.is_equal_approx(sun0[1]) and sun.global_basis.is_equal_approx(sun0[2]) and _gone(root.get_viewport().get_camera_3d().get_node_or_null("HandLight"))
	current_scene.add_child(box)
	_check("sky: the practice box gets the Proving Sky; when a place goes, the plain environment, the sun and no hand light are back",
		box_world == "The Proving Sky" and box_env and plain_back, [box_world, box_env, plain_back, sun.light_energy, sun.light_color, sun0[1]])
	await _switch_mode(7, 12)
	we = root.find_children("*", "WorldEnvironment", true, false)[0]   # (a new mode: a new main scene)
	sun = root.find_child("Sun", true, false)
	var env: Environment = we.environment
	skies._tick(skies.fade_time + 0.1)   # (past the fade from wherever we were before)
	var hc = load("res://resources/skies/hollow_city.tres")
	var mat = env.sky.sky_material if env.sky != null else null
	var to_moon: Vector3 = sun.global_basis.z
	var up_deg := rad_to_deg(asin(clampf(to_moon.y, -1.0, 1.0)))
	_check("sky: VERTIGO gets the Hollow City's sky on its own environment; the sky doesn't light the world (fixed ambient), the moonlight is the look's, the moon high enough",
		skies.look == hc and env != shared and mat is ShaderMaterial and mat.shader.resource_path.ends_with("sky.gdshader") \
		and env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR and env.reflected_light_source == Environment.REFLECTION_SOURCE_DISABLED \
		and env.ambient_light_energy > 0.2 and sun.light_color.is_equal_approx(hc.moon_light_color) and up_deg > hc.moon_low - 0.5 and up_deg < hc.moon_high + 0.5 \
		and env.fog_light_color.is_equal_approx(hc.haze_color) and shared.sky.sky_material is ProceduralSkyMaterial,
		[skies.look, mat, env.ambient_light_source, up_deg, env.fog_light_color])
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	var hand: OmniLight3D = cam.get_node_or_null("HandLight")
	var gun_layers: Array = get_first_node_in_group("player").gun.view.find_children("*", "GeometryInstance3D", true, false).map(func(g) -> int: return g.layers)
	var friend = load("res://scripts/weapons/weapons.gd").def(0).make_friend_model()
	var friend_layers: Array = friend.find_children("*", "GeometryInstance3D", true, false).map(func(g) -> int: return g.layers)
	friend.free()
	var vl: int = Layers.HANDS
	_check("sky: the hand light sits on the camera and lights your own weapon only (it's on the view layer; a friend's model isn't)",
		hand != null and hand.light_cull_mask == vl and hand.light_energy > 0.0 and not gun_layers.is_empty() \
		and gun_layers.any(func(l: int) -> bool: return l & vl) and friend_layers.all(func(l: int) -> bool: return not (l & vl)),
		[hand, gun_layers.slice(0, 3), friend_layers.slice(0, 3)])
	# An event: fades in, changes the sky (the blood moon reddens it, its veins beat), then goes.
	var moon0: Color = mat.get_shader_parameter("moon_color")
	skies.start_event("blood_moon")
	skies._tick(10.0)
	var red: Color = mat.get_shader_parameter("moon_color")
	var beats := 0.0
	for i in 30:
		skies._age += 0.05
		skies._tick(0.0)
		beats = maxf(beats, float(mat.get_shader_parameter("pulse")))
	var during: String = skies.event
	skies._tick(200.0)
	skies._tick(0.0)
	_check("sky: the blood moon comes (the moon reddens, the veins beat), then goes by itself",
		during == "blood_moon" and red.g < moon0.g - 0.1 and beats > 0.3 and skies.event == "" \
		and (mat.get_shader_parameter("moon_color") as Color).is_equal_approx(moon0) and skies.event_count >= 1,
		[during, moon0, red, beats, skies.event])
	# Lightning flashes the sky and lights the world for a moment.
	var calm := env.ambient_light_energy   # (before: right after, the last strike may still be fading)
	skies.start_event("lightning")
	var flashed := 0.0
	var lit := 0.0
	for i in 120:
		skies._tick(1.0 / 30.0)
		flashed = maxf(flashed, float(mat.get_shader_parameter("flash")))
		lit = maxf(lit, env.ambient_light_energy)
	skies._moods.clear()
	skies._tick(0.0)
	_check("sky: lightning flashes the veins and lights the city for a moment", flashed > 0.5 and lit > calm * 1.3, [flashed, lit, calm])
	# A mood ended while it still fades in goes from where it is (you ran through a sky zone's corner); asked for again
	# while it goes, it comes back from where it is.
	var covered := func() -> float: return float(mat.get_shader_parameter("eclipse"))
	var begin := func() -> void: skies.mood("corner", {"eclipse": 1.0}, {}, INF, 1.0, 1.0)
	begin.call()
	skies._tick(0.3)
	var some: float = covered.call()
	skies.end_mood("corner")
	var peak := 0.0
	for i in 4:
		skies._tick(0.05)
		peak = maxf(peak, covered.call())
	var going: float = covered.call()
	begin.call()
	skies._tick(0.05)
	var again: float = covered.call()
	skies._tick(1.0)
	var whole: float = covered.call()
	skies.end_mood("corner")
	skies._tick(0.5)
	var half: float = covered.call()
	skies._tick(0.6)
	_check("sky: a mood ended half way in fades from there, and asked for again on its way out it comes back from there",
		is_equal_approx(some, 0.3) and peak < 0.3 and is_equal_approx(going, 0.1) and is_equal_approx(again, 0.15) and whole == 1.0 \
		and is_equal_approx(half, 0.5) and covered.call() == 0.0 and not skies.has_mood("corner"), [some, peak, going, again, whole, half])
	# The Lab and the setting.
	lab.set_value("Sky", "detail", 0)
	skies._tick(0.0)
	var plain_veins: float = mat.get_shader_parameter("veins")
	var plain_moon: float = mat.get_shader_parameter("moon")
	lab.set_value("Sky", "detail", null)
	skies._tick(0.0)
	var full_veins: float = mat.get_shader_parameter("veins")
	lab.set_value("Sky", "enabled", false)
	var off_ok: bool = env.sky == shared.sky and env.ambient_light_source == shared.ambient_light_source and hand.light_energy == 0.0
	lab.set_value("Sky", "enabled", null)
	skies._tick(0.0)
	settings.set_value("sky_detail", 1)
	var set_detail: int = skies.detail
	settings.reset()
	_check("sky: Lab knobs work live (detail plain: no veins, the moon stays; off: the old plain sky back, then on again); the setting picks the detail; every knob described",
		plain_veins == 0.0 and plain_moon > 0.0 and full_veins > 0.0 and off_ok and env.sky.sky_material == mat and set_detail == 1 \
		and lab.has_section("Sky") and ["enabled", "detail", "tide", "events", "hand_light", "world_light"].all(func(k: String) -> bool: return lab.knob_doc("Sky", k) != ""),
		[plain_veins, plain_moon, full_veins, off_ok, set_detail])
	# Online: a joiner takes the host's seed (the moon moves there) and its event.
	var basis0: Basis = sun.global_basis
	skies.apply_sync([12345, "aurora_storm", 99])
	_check("sky: online, the host's sky decides: its seed (the moon moves) and its event",
		skies.visit_seed == 12345 and skies.event == "aurora_storm" and not sun.global_basis.is_equal_approx(basis0) \
		and skies.sync_state() == [12345, "aurora_storm", skies.event_count], [skies.visit_seed, skies.event])
	skies._moods.clear()
	skies._host_sync = []
	skies._tick(0.0)
	# Leaving puts it all back; a fight has its own world (the test dummy's: the Proving Sky).
	await _switch_mode(12, 8)
	we = root.find_children("*", "WorldEnvironment", true, false)[0]
	sun = root.find_child("Sun", true, false)
	var mid_fade: float = sun.light_energy   # (VERTIGO's sky turns into the fight's over fade_time)
	skies._tick(skies.fade_time + 0.1)
	var ps = load("res://resources/skies/proving_sky.tres")
	var fight_env: Environment = we.environment
	_check("sky: the dummy's fight gets the Proving Sky, fading in from VERTIGO's (then its light, its ambient)",
		mid_fade < ps.moon_light_energy - 0.05 and skies.look == ps and fight_env != shared and is_equal_approx(sun.light_energy, ps.moon_light_energy) \
		and fight_env.ambient_light_color.is_equal_approx(ps.ambient_color), [skies.look, mid_fade, sun.light_energy])
	var fought: Node = skies.fight.arena
	await _fight_sky_checks(skies)
	await _mode_back(4)
	_check("sky: leaving the fight lets its moods go (the next place starts clean, following its own fight)",
		not skies.has_mood("fight_cleared") and not skies.has_mood("fight_phase") and not is_instance_valid(fought) and skies.fight.arena == get_first_node_in_group("fight_arenas") and skies.fight.phase == 1 and not skies.fight.cleared,
		[skies._moods.map(func(m: Dictionary) -> String: return m["name"]), skies.fight.arena, fought, skies.fight.phase, skies.fight.cleared])


## The sky follows the fight (the test dummy's): phases, warnings, the kill, cleared, low health.
func _fight_sky_checks(skies: Node) -> void:
	var mat: ShaderMaterial = skies._mat
	var arena: Node = get_first_node_in_group("fight_arenas")
	await _frames(2)
	var boss: Node = arena.main_fighter() if arena != null else null
	var fight: Node = skies.fight
	_check("sky fight: it follows the place's fight and its main fighter", boss != null and fight.arena == arena and fight.boss == boss and fight.phase == 1 and not fight.cleared, [arena, boss, fight.boss])
	if boss == null:
		return
	var glow0: float = mat.get_shader_parameter("horizon_glow")
	var top0: Color = mat.get_shader_parameter("top_color")
	boss.phase_changed.emit(2)
	skies._tick(2.0)
	var glow2: float = mat.get_shader_parameter("horizon_glow")
	var top2: Color = mat.get_shader_parameter("top_color")
	_check("sky fight: a new phase darkens the top and burns the horizon brighter, and stays",
		fight.phase == 2 and glow2 > glow0 * 1.3 and top2.v < top0.v * 0.8 and skies.has_mood("fight_phase"), [glow0, glow2, top0, top2])
	boss.phase_changed.emit(2)
	_check("sky fight: the same phase again changes nothing", fight.phase == 2)
	# A warning: the horizon floods the boss's colour, then drops.
	skies.flare(Color(1.0, 0.18, 0.04), 1.0)
	skies._tick(1.0)
	var flared: Color = mat.get_shader_parameter("horizon_color")
	skies._tick(3.0)
	_check("sky fight: a boss's warning floods the horizon its colour, then lets go",
		flared.is_equal_approx(Color(1.0, 0.18, 0.04)) and not skies.has_mood("flare"), [flared])
	skies.flares = false
	skies.flare(Color.RED, 1.0)
	var off_ok: bool = not skies.has_mood("flare")
	skies.flares = true
	skies.fight_sky = false
	skies.flare(Color.RED, 1.0)
	boss.phase_changed.emit(3)
	_check("sky fight: Lab 'flares' or 'fight_sky' off: no warnings, no phase change", off_ok and not skies.has_mood("flare") and fight.phase == 2)
	skies.fight_sky = true
	root.get_node("Net").foes._show_fx("sky", ["flare", Color(0.2, 0.9, 0.6), 1.0, 1.0, false])
	_check("sky fight: online, a friend's game shows the host's warning", skies.has_mood("flare"))
	skies._tick(4.0)
	# Lightning: the build, then one flash as it lands.
	skies.flare(Color(0.45, 0.6, 1.0), 0.5, 0.8, true)
	skies._tick(0.3)
	var before: float = skies._flash
	skies._tick(0.25)
	_check("sky fight: a lightning warning flashes the sky when it lands, not before", before == 0.0 and skies._flash > 0.5, [before, skies._flash])
	skies._tick(3.0)
	# The kill (the fight is won): the veins stop dead, then one pulse, then calm until you leave.
	arena.won_fight.emit()
	Progress.beaten.erase(get_first_node_in_group("run").boss_label())   # (the run counted the win)
	skies._tick(0.1)
	var frozen: bool = skies.has_mood("fight_freeze") and fight.cleared and not skies.has_mood("fight_cleared")
	fight._process(skies.kill_freeze + 0.05)
	skies._tick(0.2)
	var pulse: float = mat.get_shader_parameter("pulse")
	skies._tick(8.0)
	var glow_c: float = mat.get_shader_parameter("horizon_glow")
	_check("sky fight: the kill holds the sky still, then lets go in a pulse, then stays calm (calmer than the fight)",
		frozen and pulse > 1.0 and skies.has_mood("fight_cleared") and not skies.has_mood("fight_phase") and not skies.has_mood("fight_exhale") and glow_c < glow2,
		[frozen, pulse, glow_c, glow2])
	boss.phase_changed.emit(3)
	_check("sky fight: once cleared, nothing more changes it", fight.phase == 2)
	# Low on health: the colour drains (yours only); full: none.
	var p: Node = get_first_node_in_group("player")
	var hp: float = p.health
	p.health = p.max_health * 0.05
	var low: float = fight.drain()
	skies._tick(0.05)
	var drained: float = mat.get_shader_parameter("drain")
	p.health = p.max_health * 0.9
	var high: float = fight.drain()
	p.health = hp
	_check("sky fight: low on health, the sky's colour drains; healthy, it doesn't", low > 0.4 and is_equal_approx(drained, low) and high == 0.0, [low, drained, high])


## Gone, or going at the end of this frame (queue_free).
func _gone(n: Node) -> bool:
	return n == null or n.is_queued_for_deletion()


## A hub's fight doors are windows into the worlds behind them (`door`: one to the test dummy).
func _door_window_checks(lab: Node, door: Node) -> void:
	var sky = load("res://resources/modes/dummy.tres").sky
	var mat = door._pane.material_override
	_check("doors: a fight door is a window into its world's sky", mat is ShaderMaterial and mat.shader.resource_path.ends_with("sky_window.gdshader") \
		and mat.get_shader_parameter("top_color") == sky.top_color and mat.get_shader_parameter("noise") != null, [mat])
	var shown: Node = door
	lab.set_value("Lab", "door_windows", false)
	var plain: bool = shown._pane.material_override is StandardMaterial3D
	lab.set_value("Lab", "door_windows", null)
	_check("doors: Lab door_windows off gives the plain glowing pane back; on, the window again", plain and shown._pane.material_override is ShaderMaterial)
	var W = load("res://scripts/skies/sky_window.gd")
	var furnace = load("res://resources/skies/furnace.tres")
	var angry = W.material(furnace, Vector3(0, 0.2, -1), Color.RED, false)
	var calm = W.material(furnace, Vector3(0, 0.2, -1), Color.RED, true)
	_check("doors: a beaten boss's window shows its world calm (slower, fewer veins, the moon brighter)",
		calm.get_shader_parameter("speed") < angry.get_shader_parameter("speed") and calm.get_shader_parameter("veins") < angry.get_shader_parameter("veins") \
		and calm.get_shader_parameter("moon_bright") > angry.get_shader_parameter("moon_bright"))
	var skies = root.get_node("Skies")
	skies.detail = 0
	var plain_detail = W.material(furnace, Vector3(0, 0.2, -1), Color.RED, false)
	await _frames(2)
	var door_plain: float = shown._pane.material_override.get_shader_parameter("stars")   # (the dummy's sky: stars, no veins)
	skies.detail = 2
	await _frames(2)
	var door_full: float = shown._pane.material_override.get_shader_parameter("stars")
	_check("doors: windows follow the sky detail setting, right away (plain: no veins, no stars)",
		plain_detail.get_shader_parameter("veins") == 0.0 and plain_detail.get_shader_parameter("stars") == 0.0 and door_plain == 0.0 and door_full > 0.0, [door_plain, door_full])


## Wait (real frames) until `ready_now` says so, at most `cap` frames; whether it did.

## Press a key the way a player does (through the window: the cabinet hands it to its game).
func _press(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame


## A real click on the machine you're playing, at a spot of its game's picture (or a turn of the wheel there).
func _click_machine(cab, at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var r: Rect2 = cab._view.get_global_rect()
	var spot: Vector2 = cab._view.get_viewport().get_screen_transform() * (r.position + at * r.size / cab.viewport.get_visible_rect().size)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.position = spot
		e.global_position = spot
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame


## The arcade: THREE LEMONS on your coins. Idle it only looks (nobody's coins in it, playing by
## itself); E plays it on your real coins (a spin's bet leaves your wallet, coins from elsewhere
## meanwhile aren't overwritten); its WALK AWAY / a pad's back button leaves; offline the world pauses,
## online it goes on and you can't be hurt; pulled away mid-game you're let go; test runs
## never write its save.
func _arcade_checks() -> void:
	var w = root.get_node("Wallet")
	var net = root.get_node("Net")
	var mu = root.get_node("Music")
	var me = get_first_node_in_group("player")
	var cabs := get_nodes_in_group("arcade_cabinets")
	var named := func(t: String) -> Array: return cabs.filter(func(c): return c.title == t)
	var cab = named.call("three lemons")[0] if named.call("three lemons").size() == 1 else null
	var tower = named.call("a totally safe tower")[0] if named.call("a totally safe tower").size() == 1 else null
	var ritual = named.call("ritual loop")[0] if named.call("ritual loop").size() == 1 else null
	var arcade_rect: Rect2 = VG_ARCADE
	var quiet := func(pos: Vector3) -> bool:   # (inside some quiet zone: an enemy spawner sends nothing there)
		return get_nodes_in_group("quiet_zones").any(func(q): return q.global_position.distance_to(pos) < float(q.get("quiet_radius")))
	_check("arcade: three machines in VERTIGO's arcade by the spawn, the slot machine, the tower and RITUAL LOOP, far enough apart to stand at each",
		cabs.size() == 3 and cab != null and tower != null and ritual != null and cabs.all(func(c): return arcade_rect.has_point(Vector2(c.global_position.x, c.global_position.z)))
		and tower.global_position.distance_to(cab.global_position) > 2.4 and ritual.global_position.distance_to(cab.global_position) > 3.2, [cabs.size()])
	_check("arcade: the slot machine has its own quiet zone, its prompt, its sounds on its own bus",
		cab != null and arcade_rect.has_point(Vector2(cab.global_position.x, cab.global_position.z)) and quiet.call(cab.global_position)
		and cab.interact_prompt().begins_with("play three lemons") and AudioServer.get_bus_index(cab._bus) > 0,
		[cab.global_position if cab != null else null])
	if cab == null or tower == null or ritual == null:
		return
	var save := "user://three_lemons_wallet.save"
	var save_before: String = FileAccess.get_file_as_string(save) if FileAccess.file_exists(save) else "(none)"
	var start: int = w.coins
	var idle = cab.game
	var players: Array = idle.find_children("*", "AudioStreamPlayer", true, false)
	_check("arcade: nobody playing, it only looks: no coins in it (its 'no money' notice hidden), playing by itself, every sound on the machine's bus",
		cab.wallet.read_only and int(idle.m.credits) == 0 and not idle.get("_over").visible and idle.get("_attract")
		and players.size() > 0 and players.all(func(p): return p.bus == cab._bus) and w.coins == start,
		[cab.wallet.read_only, idle.m.credits, idle.get("_attract"), players.size()])
	# Far off (the street): its game stops and its screen keeps its last picture (no cost).
	me.global_position = Vector3(0, 0.1, 82)
	await process_frame
	await process_frame
	var far_off: bool = idle.process_mode == Node.PROCESS_MODE_DISABLED and cab.viewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS
	me.global_position = cab.global_position + cab.global_basis.z * 3.0 + Vector3.UP * 0.1
	await process_frame
	await process_frame
	var near_on: bool = idle.process_mode == Node.PROCESS_MODE_ALWAYS and cab.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS
	_check("arcade: from the street the machine stands still (its game costs nothing); inside the arcade its screen runs", far_off and near_on, [far_off, near_on])
	# Play it, offline.
	w.earn(50)
	me.global_position = cab.global_position + cab.global_basis.z * 1.6 + Vector3.UP * 0.1
	var hp: float = me.health
	cab.interact(me)
	var in_ok: bool = await _until(func(): return not cab._entering)
	var g = cab.game
	_check("arcade: E plays it: the screen fills yours, the world pauses, you can't be hurt, the music dips, a fresh game on your real coins",
		in_ok and cab.playing and paused and me.at_machine and mu._hush_want == 1.0 and cab._layer.visible and g != idle
		and not cab.wallet.read_only and int(g.m.credits) == w.coins and cab._view.size.is_equal_approx(cab._full_rect().size),
		[in_ok, paused, me.at_machine, g.m.credits, w.coins])
	var other_still: bool = [tower, ritual].all(func(c): return c.game.process_mode == Node.PROCESS_MODE_DISABLED and c.viewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS \
		and AudioServer.is_bus_mute(AudioServer.get_bus_index(c._bus)))
	_check("arcade: while you play one machine the others stand still and silent", other_still)
	g.m.rng.seed = 1   # (the same spins every run: a random big win's long show once outlasted the wait)
	g.m.ev_rng.seed = 1 + 7919
	var before: int = w.coins
	await _press(KEY_SPACE)
	var spun: bool = await _until(func(): return int(g.m.total_spins) >= 1 and not g.get("busy"), 900)
	w.earn(7)   # (a kill online pays you while you play: the machine mustn't overwrite it)
	await _press(KEY_SPACE)
	spun = await _until(func(): return int(g.m.total_spins) >= 2 and not g.get("busy"), 900) and spun
	var tries := 0
	while cab.wallet.lost < 1 and tries < 20:   # (free spins won in a row bet nothing: spin on until one is a real bet; 6 once ran out on a lucky streak)
		tries += 1
		await _press(KEY_SPACE)
		spun = await _until(func(): return int(g.m.total_spins) >= 2 + tries and not g.get("busy"), 900) and spun
	var drawing: bool = cab.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS   # (a frozen screen with the game running under it: the bug a friend build shipped with)
	var books: bool = w.coins == before - cab.wallet.lost + cab.wallet.won + 7 and cab.wallet.lost >= 1   # (>= 1: a spin can win a free spin, which bets nothing)
	_check("arcade: a spin's bet leaves your wallet and wins come back (coins earned meanwhile are kept), the screen draws every frame; Esc and F1 don't reach the pause menu or the Lab",
		spun and books and drawing and not root.get_node("Pause").is_open and not root.get_node("Lab").is_open,
		[spun, drawing, before, w.coins, cab.wallet.lost, cab.wallet.won])
	await _press(KEY_F1)   # (the game's help, not the Lab)
	var lab_shut: bool = not root.get_node("Lab").is_open and g.get("_help").visible
	await _press(KEY_ESCAPE)   # closes the help
	await _press(KEY_ESCAPE)   # opens the game's own panel
	var panel: bool = g.get("_menu").visible and cab.playing and not cab._leaving
	var walk: Array = g.get("_menu").find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("WALK AWAY"))
	await _click_machine(cab, walk[0].get_global_rect().get_center() if walk.size() == 1 else Vector2.ZERO)   # leaves
	var out_ok: bool = await _until(func(): return not cab.playing)
	_check("arcade: Esc opens the game's own panel, a click on its WALK AWAY leaves: back in the world (unpaused, hurtable, music up), the idle machine on the screen again; F1 was the game's help",
		lab_shut and panel and out_ok and not paused and not me.at_machine and mu._hush_want == 0.0 and not cab._layer.visible
		and cab.wallet.read_only and cab.game != g and not root.get_node("Pause").is_open,
		[lab_shut, panel, walk.size(), out_ok, paused, me.at_machine])
	# Online: the world goes on, you stand still and nothing hurts you; a pad's back button, twice, leaves.
	net.state = net.State.JOINED
	cab.interact(me)
	in_ok = await _until(func(): return not cab._entering)
	me.take_hit(25.0, Vector3.FORWARD, "test")
	var held: bool = not paused and me.process_mode == Node.PROCESS_MODE_DISABLED and me.health == hp
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_B
	var b_cancels: bool = pad.is_action("ui_cancel")
	for down in [true, false, true, false]:   # (its panel, then away)
		var b := InputEventJoypadButton.new()
		b.button_index = JOY_BUTTON_B
		b.pressed = down
		Input.parse_input_event(b)
		await process_frame
	out_ok = await _until(func(): return not cab.playing)
	var free_again: bool = me.process_mode == Node.PROCESS_MODE_INHERIT and not me.at_machine
	net.state = net.State.OFFLINE
	_check("arcade: online the world goes on, you wait at the machine and nothing hurts you; a pad's back button, twice, leaves",
		in_ok and held and b_cancels and out_ok and free_again, [in_ok, held, b_cancels, out_ok, free_again, me.health])
	# Pulled away mid-game (a scene change): you're let go, your coins as the game left them.
	var extra = _machine(cab.game_path, "test machine", Color.WHITE)
	current_scene.add_child(extra)
	var twin = _machine(cab.game_path, "its twin", Color.RED)
	current_scene.add_child(twin)
	# Its body is the scene; its own name on the marquee, its game on the glass, its neon on its own panel.
	var body_ok: bool = extra.get_node("%Marquee").text == "TEST MACHINE" and extra._screen.material_override.albedo_texture == extra.viewport.get_texture() \
		and extra.get_node("%LitPanel").material_override.emission == Color.WHITE \
		and twin.get_node("%Marquee").text == "ITS TWIN" and twin.get_node("%LitPanel").material_override.emission == Color.RED
	_check("arcade: a cabinet's body is its scene; its name, its screen and its neon panel are its own", body_ok,
		[extra.get_node("%Marquee").text, extra.get_node("%LitPanel").material_override.emission, twin.get_node("%LitPanel").material_override.emission])
	twin.queue_free()
	extra.global_position = me.global_position + Vector3(0, 0, -3)
	await process_frame
	extra.interact(me)
	await _until(func(): return not extra._entering)
	var bus: String = extra._bus
	extra.queue_free()
	await process_frame
	await process_frame
	_check("arcade: pulled away mid-game (the scene goes): unpaused, hurtable, music up, its sound bus gone; test runs never write its save",
		not paused and not me.at_machine and mu._hush_want == 0.0 and AudioServer.get_bus_index(bus) == -1
		and (FileAccess.get_file_as_string(save) if FileAccess.file_exists(save) else "(none)") == save_before,
		[paused, me.at_machine, AudioServer.get_bus_index(bus)])
	w.coins = start
	await _tower_machine_checks(tower, me)
	# Their games are read one at a time: three at once froze the game for good, 1 load in 4 (copies of two big scenes stand in:
	# one that was open before would be there at once).
	var reader = load("res://scripts/game/background_reader.gd")
	await _until(func(): return not reader.busy(), 900)
	var first = cab.get_script().new()
	var second = cab.get_script().new()
	first.game_path = "user://_smoke_game_1.tscn"
	second.game_path = "user://_smoke_game_2.tscn"
	DirAccess.copy_absolute("res://scenes/levels/throat.tscn", first.game_path)
	DirAccess.copy_absolute("res://scenes/enemies/rooms/pit.tscn", second.game_path)
	first._read_ahead()
	var busy: bool = reader.busy()
	second._read_ahead()
	var waited: bool = not second._asked
	var first_done: bool = await _until(func(): return not reader.busy(), 900)
	second._read_ahead()
	var second_done: bool = second._asked and await _until(func(): return not reader.busy(), 900)
	for c in [first, second]:
		reader.forget(c.game_path)
		DirAccess.remove_absolute(c.game_path)
		c.free()
	_check("arcade: the machines' games are read one at a time, the next when the one before is in", busy and waited and first_done and second_done, [busy, waited, first_done, second_done])
	var ahead := Array(Modes.get_mode(Modes.VERTIGO).read_ahead)
	var games: Array = root.find_children("*", "ArcadeCabinet", true, false).map(func(c: Node) -> String: return c.game_path)
	_check("arcade: the games on VERTIGO's machines are read ahead with it (its read_ahead list): read as you arrive they stutter, 0.4 s",
		games.size() == 3 and games.all(func(g: String) -> bool: return g in ahead) and ahead.all(func(g: String) -> bool: return g in games), [games, ahead])
	await _read_apart_checks()
	await _read_alone_checks()
	await _grandma_checks(cab, me)
	await _ritual_god_checks(ritual, me)
	await _ritual_machine_checks(ritual, me)


## A file read here while another is read on a thread: Godot can leave that one waiting for good (1 start in 150 did, and the next
## door froze the game). So the one that is on ends first, and the next starts only once nothing was read here for some frames.
func _read_apart_checks() -> void:
	var reader = load("res://scripts/game/background_reader.gd")
	var ahead := "user://_smoke_read_1.tscn"
	var here := "user://_smoke_read_2.tscn"
	DirAccess.copy_absolute("res://scenes/levels/throat.tscn", ahead)
	DirAccess.copy_absolute("res://scenes/enemies/rooms/pit.tscn", here)
	await _until(func(): return not reader.busy(), 900)
	reader.settle()
	var from := Engine.get_process_frames()
	reader.ask(ahead)
	var began: bool = await _until(func(): return reader._on == ahead or reader._kept.has(ahead), 300)
	var after := Engine.get_process_frames() - from
	var was_on: bool = reader._on == ahead
	var got: Resource = reader.here(here)
	var ended: bool = reader._on == "" and reader._kept.get(ahead) is PackedScene
	_check("reading: a file read here lets the one on another thread end first, and the next one waits till it's calm",
		began and was_on and after >= reader.CALM_FRAMES and got is PackedScene and ended, [began, was_on, after, got, ended])
	reader.forget(ahead)
	var held: int = reader._let_go.size()
	for i in 300:
		if reader._thread == null:
			break
		held = mini(held, reader._let_go.size())
		await process_frame
	_check("reading: what is let go right after it was read stays until its thread has ended (Godot still has calls waiting for it: errors otherwise)",
		held == 1 and reader._thread == null and reader._let_go.is_empty(), [held, reader._let_go.size()])
	# The same out of a deferred call: the others don't run meanwhile, and a read must not wait for one (the game would freeze: here, this test hangs).
	got = null   # (so that it is read again)
	reader.ask(ahead)
	await _until(func(): return reader._on == ahead, 300)
	var seen := [false, null]
	(func() -> void:
		seen[0] = reader._on == ahead and reader._got.is_empty()   # (still being read)
		seen[1] = reader.here(here)).call_deferred()
	await _until(func(): return seen[1] != null, 300)
	_check("reading: a file read here out of a deferred call lets the one on another thread end, too",
		seen[0] and seen[1] is PackedScene and reader._on == "" and reader._kept.get(ahead) is PackedScene, seen)
	reader.forget(ahead)
	for f: String in [ahead, here]:
		DirAccess.remove_absolute(f)


## One read is ONE thread, with all it brings in. Read by Godot's workers, a script and the scene it preloads can be two of them, and on
## a busy PC those wait for each other for good: the arcade stays dark, and the closed game never ends (31 of 34 starts kept to one core).
## Each script here notes who read it, as it is read.
func _read_alone_checks() -> void:
	var reader = load("res://scripts/game/background_reader.gd")
	var who := "static var read_by := [OS.get_thread_caller_id(), WorkerThreadPool.get_caller_task_id()]\n"
	var files := {
		"user://_smoke_in.gd": "extends Node\n" + who,
		"user://_smoke_in.tscn": '[gd_scene format=3]\n[ext_resource type="Script" path="user://_smoke_in.gd" id="1"]\n[node name="In" type="Node"]\nscript = ExtResource("1")\n',
		"user://_smoke_out.gd": 'extends Node\nconst IN := preload("user://_smoke_in.tscn")\n' + who,
	}
	for f: String in files:
		var file := FileAccess.open(f, FileAccess.WRITE)
		file.store_string(files[f])
		file.close()
	await _until(func(): return not reader.busy(), 900)
	reader.ask("user://_smoke_out.gd")
	await _until(func(): return not reader.busy(), 900)
	var out = reader._kept.get("user://_smoke_out.gd")
	var by: Array = [out.read_by, out.IN.instantiate(), OS.get_main_thread_id()] if out != null else []
	if out != null:
		var inner: Node = by[1]
		by[1] = inner.get_script().read_by
		inner.free()
	_check("reading: a script read ahead, and the scene it preloads, are read by one thread that is nobody else's (two of Godot's workers can wait for each other for good)",
		by.size() == 3 and by[0] == by[1] and by[0][0] != by[2] and by[0][1] == -1, by)
	reader.forget("user://_smoke_out.gd")
	for f: String in files:
		DirAccess.remove_absolute(f)


## A plain cabinet, set up as the Inspector would.
func _machine(game_path: String, title: String, neon: Color) -> Node3D:
	var c = load("res://scenes/arcade/arcade_cabinet.tscn").instantiate()
	c.game_path = game_path
	c.title = title
	c.neon = neon
	return c


## The slot machine is Grandma: down at the reels when nobody's near, her head turns to you when you come,
## now and then she yanks her lever arm and clacks her jaw; a statue when switched off or while you play.
func _grandma_checks(cab, me) -> void:
	var g = cab.get_node_or_null("Grandma")
	_check("grandma: she is the slot machine in VERTIGO, the game on the glass she holds", g != null and g.get_script().resource_path.ends_with("arcade/grandma.gd")
		and cab._screen.material_override.albedo_texture == cab.viewport.get_texture(), [g])
	if g == null:
		return
	var was := [g.grandma_moves, g.grandma_yank_every, g.grandma_turn_speed]
	g.grandma_turn_speed = 6.0
	await _until(func(): return g.yank_t < 0.0, 240)   # (one of her own going on: its end would set the wait anew)
	g._wait = 999.0
	var stand := func(side: float, out: float) -> void: me.global_position = cab.global_position + cab.global_basis.x * side + cab.global_basis.z * out + Vector3.UP * 0.1
	stand.call(0.0, g.grandma_notices + 1.5)
	var down: bool = await _until(func(): return not g.looking and g._head_at.is_equal_approx(g.DOWN), 240)
	var turns: Array = []
	for side: float in [1.5, -1.5]:
		stand.call(side, 2.0)
		await _until(func(): return g.looking and signf(g._head_at.y) == signf(side) and absf(g._head_at.y) > 0.4, 240)
		turns.append(g._head.rotation.y)
	_check("grandma: nobody near, she looks down at the reels; you come close, her head turns to the side you stand on",
		down and turns[0] > 0.4 and turns[1] < -0.4, [down, turns])
	g._wait = 0.0
	var most := Vector2.ZERO   # (how far her arm came down, how far her jaw dropped)
	var began: bool = await _until(func(): return g.yank_t >= 0.0, 30)
	while g.yank_t >= 0.0 and began:
		most = most.max(Vector2(g._arm.rotation.x, g._jaw.rotation.x))
		await process_frame
	await process_frame
	_check("grandma: she yanks her lever arm down, her jaw drops, and both go back; the next one is a while off",
		began and most.x > 0.9 and most.y > 0.25 and is_zero_approx(g._arm.rotation.x) and is_zero_approx(g._jaw.rotation.x) and g._wait > 0.6 * g.grandma_yank_every, [began, most, g._wait])
	g.grandma_moves = false
	g._wait = 0.0
	var head_was: Vector3 = g._head.rotation
	stand.call(1.5, 2.0)
	await _frames(30)
	var off_still: bool = g.yank_t < 0.0 and g._head.rotation == head_was
	g.grandma_moves = true
	me.at_machine = true   # (as when you play one: nothing of her moves behind the screen)
	await _frames(30)
	var play_still: bool = g.yank_t < 0.0 and g._head.rotation == head_was
	me.at_machine = false
	_check("grandma: switched off, or while you play, she's a statue", off_still and play_still, [off_still, play_still])
	g.grandma_moves = was[0]
	g.grandma_yank_every = was[1]
	g.grandma_turn_speed = was[2]


## The tower machine: A Totally Safe Tower (prototypes/tower, copied by its own project's
## tools/export_to_experilab.gd) in a cabinet of its own shape. Nobody playing, it only shows the climb; played, its knight flies
## though our world is paused (2D physics too); its own pause stops only itself; Esc leaves.
func _tower_machine_checks(cab, me) -> void:
	var save := "user://tower_rage.cfg"
	var save_before: String = FileAccess.get_file_as_string(save) if FileAccess.file_exists(save) else "(none)"
	var mu = root.get_node("Music")
	var w = root.get_node("Wallet")
	var coins: int = w.coins
	var idle = cab.game
	_check("tower machine: its own body (a lit name and no slot machine's panel), its game on its glass, its prompt; idle it only shows its main menu",
		cab.has_node("NameBig") and not cab.has_node("%LitPanel") and cab._screen.material_override.albedo_texture == cab.viewport.get_texture()
		and cab.interact_prompt().begins_with("play a totally safe tower") and cab.wallet.read_only and idle.idle and idle._menu.is_visible_in_tree() and idle._tower == null,
		[cab.interact_prompt(), cab.wallet.read_only, idle.idle])
	me.global_position = Vector3(0, 0.1, 82)
	await _frames(3)
	var far_off: bool = not idle._menu.can_process() and not idle._menu.get_node("MenuStorm").can_process()
	me.global_position = cab.global_position + cab.global_basis.z * 1.9 + Vector3.UP * 0.1
	await _frames(3)
	_check("tower machine: from the street it costs nothing; inside the arcade its screen runs", far_off and idle._menu.can_process(), [far_off])
	cab.interact(me)
	var in_ok: bool = await _until(func(): return not cab._entering)
	var g = cab.game
	var at_menu: bool = g._menu != null and g._tower == null
	await _click_machine(cab, g._menu._play.get_global_rect().get_center())
	at_menu = await _until(func(): return g._tower != null) and at_menu and g._menu == null
	_check("tower machine: E opens its main menu; a click on its climb button starts the climb", at_menu, [g._menu, g._tower])
	if g._tower == null:
		return
	var tw = g._tower
	await _until(func(): return tw._player.is_standing())
	var from: Vector2 = tw._player.global_position
	await _pull_machine(cab, Vector2(320, 200), Vector2(295, 260))
	var flew: bool = await _until(func(): return tw._player.global_position.distance_to(from) > 20.0, 120)
	_check("tower machine: you play it with our world paused; a pull of the mouse flings the knight",
		in_ok and paused and me.at_machine and g != idle and flew and mu._hush_want == 1.0, [in_ok, paused, flew, tw._player.global_position - from])
	var near_before: float = tw._player.view_zoom
	for i in 2:
		await _click_machine(cab, Vector2(320, 200), MOUSE_BUTTON_WHEEL_UP)
	var zoomed: bool = await _until(func(): return tw._player.view_zoom > near_before + 0.1, 120)
	var most: float = tw._player.view_zoom
	for i in 2:
		await _click_machine(cab, Vector2(320, 200), MOUSE_BUTTON_WHEEL_DOWN)
	_check("tower machine: the mouse wheel zooms its tower in and out again", zoomed and await _until(func(): return tw._player.view_zoom == near_before, 240), [near_before, most, tw._player.view_zoom])
	tw._hud._pause_btn.pressed.emit()
	await _frames(2)
	var at: Vector2 = tw._player.global_position
	await _frames(20)
	var held: bool = tw._hud._pause_panel.visible and tw._player.global_position == at and paused
	await _press(KEY_ESCAPE)   # closes its pause
	var on_again: bool = await _until(func(): return tw._player.global_position != at or tw._player.is_standing(), 60)
	on_again = on_again and cab.playing and not cab._leaving and not tw._hud._pause_panel.visible
	_check("tower machine: its own pause holds it in mid-air and lets go again; our world stays paused", held and on_again and paused, [held, on_again])
	await _press(KEY_ESCAPE)   # back to its main menu
	var menu_again: bool = await _until(func(): return g._menu != null and g._tower == null)
	_check("tower machine: Esc in the climb goes back to its main menu; you're still at the machine", menu_again and cab.playing and not cab._leaving and paused, [menu_again, cab.playing])
	for down in [true, false]:   # a pad's back button leaves from there (as Esc does)
		var b := InputEventJoypadButton.new()
		b.button_index = JOY_BUTTON_B
		b.pressed = down
		Input.parse_input_event(b)
		await process_frame
	var out_ok: bool = await _until(func(): return not cab.playing)
	_check("tower machine: back in its main menu leaves: back in the world (unpaused, hurtable, music up, time and sight as before), no coins moved, one player in the game, its save not touched by a test",
		out_ok and not paused and not me.at_machine and mu._hush_want == 0.0 and Engine.time_scale == 1.0 and cab.wallet.read_only and w.coins == coins
		and not root.get_node("Pause").is_open and get_nodes_in_group("player") == [me]
		and (FileAccess.get_file_as_string(save) if FileAccess.file_exists(save) else "(none)") == save_before,
		[out_ok, paused, me.at_machine, Engine.time_scale, get_nodes_in_group("player").size()])


## RITUAL LOOP's machine is the god on its title screen: its eye shut while nobody's near, the teeth locked; you come
## close, it snaps open, on you; it blinks; the flame goes round the seven rune stones and lights them; a statue when
## switched off or while you play.
func _ritual_god_checks(cab, me) -> void:
	var g = cab.get_node_or_null("God")
	_check("ritual god: it is RITUAL LOOP's machine in VERTIGO, the game on the glass its hands hold", g != null and g.get_script().resource_path.ends_with("arcade/ritual_god.gd")
		and cab._screen.material_override.albedo_texture == cab.viewport.get_texture() and g._stones.size() == 7, [g])
	if g == null:
		return
	var was := [g.ritual_god_moves, g.ritual_god_blink_every, g.ritual_god_flame_step]
	await _until(func(): return g.blink_t < 0.0, 240)   # (as with Grandma: its own blink first)
	g._wait = 999.0
	var stand := func(side: float, out: float) -> void: me.global_position = cab.global_position + cab.global_basis.x * side + cab.global_basis.z * out + Vector3.UP * 0.1
	stand.call(0.0, g.ritual_god_notices + 1.5)
	var shut: bool = await _until(func(): return not g.staring and g.opened == 0.0, 240) and is_zero_approx(g._upper.rotation.x) and is_zero_approx(g._lower.rotation.x)
	var turns: Array = []
	var took := 0.0
	for side: float in [1.2, -1.2]:
		stand.call(side, 2.2)
		var from := Engine.get_physics_frames()   # (steps of the game: a busy PC takes longer for each)
		await _until(func(): return g.opened >= 1.0, 240)
		took = maxf(took, (Engine.get_physics_frames() - from) / 60.0)
		await _until(func(): return signf(g._eye.rotation.y) == signf(side) and absf(g._eye.rotation.y) > 0.3, 240)
		turns.append(g._eye.rotation.y)
	_check("ritual god: nobody near, its eye is shut; you come close, it snaps open and is on the side you stand on",
		shut and g._upper.rotation.x < -0.6 and g._lower.rotation.x > 0.6 and turns[0] > 0.3 and turns[1] < -0.3 and took < 0.6, [shut, turns, took])
	g._wait = 0.0
	var least := 1.0
	var began: bool = await _until(func(): return g.blink_t >= 0.0, 30)
	while g.blink_t >= 0.0 and began:
		least = minf(least, g._upper.rotation.x / -g.WIDE.x)
		await process_frame
	await process_frame
	_check("ritual god: it blinks, the teeth right together, and its eye is open again", began and least < 0.15 and g._upper.rotation.x < -0.6 and g._wait > 0.4 * g.ritual_god_blink_every, [began, least, g._wait])
	g._wait = 999.0
	g.ritual_god_flame_step = 0.2
	var been := {}
	var lit_there := true
	await _until(func(): return g.stone == 0 and g._flare <= 0.0, 600)
	var round_done: bool = await _until(func():
		been[g.stone] = true
		if g._t > 0.15 and g._flare <= 0.0:
			lit_there = lit_there and g.lit[g.stone] > 0.9
		return g._flare > 0.0, 900)
	await _frames(2)
	_check("ritual god: the flame goes over all seven stones and lights each; the ring done, every stone flares", round_done and been.size() == 7 and lit_there
		and g.lit.all(func(l): return l > 1.0) and not g._flame.visible, [round_done, been.keys(), lit_there, g.lit])
	g.ritual_god_moves = false
	await _frames(3)
	var at: float = g._t
	await _frames(20)
	var off_still: bool = g.opened == 0.0 and is_zero_approx(g._upper.rotation.x) and g._t == at
	g.ritual_god_moves = true
	await _until(func(): return g.opened >= 1.0, 120)
	me.at_machine = true   # (as when you play one: nothing of it moves behind the screen)
	await _frames(2)
	at = g._t
	await _frames(20)
	var play_still: bool = g._t == at
	me.at_machine = false
	_check("ritual god: switched off it's a statue with its eye shut; while you play it stands still", off_still and play_still, [off_still, play_still])
	g.ritual_god_moves = was[0]
	g.ritual_god_blink_every = was[1]
	g.ritual_god_flame_step = was[2]
	g._wait = 3.0


## RITUAL LOOP (prototypes/ritual_loop, copied by its own project's tools/to_experilab.py) on its machine: nobody
## playing, it plays by itself; played, a night starts and a step goes off though our world is paused; its own menu;
## a pad's back button, twice, leaves; its save isn't touched by a test.
func _ritual_machine_checks(cab, me) -> void:
	var saves := func() -> String:
		var all := ""
		for f in DirAccess.get_files_at("user://ritual_loop") if DirAccess.dir_exists_absolute("user://ritual_loop") else PackedStringArray():
			all += f + FileAccess.get_file_as_string("user://ritual_loop/" + f)
		return all
	var save_before: String = saves.call()
	var mu = root.get_node("Music")
	var w = root.get_node("Wallet")
	var coins: int = w.coins
	var mouse_was := Input.mouse_mode
	var idle = cab.game
	_check("ritual loop machine: its prompt; nobody playing, it plays by itself and only looks", cab.interact_prompt().begins_with("play ritual loop") and cab.wallet.read_only
		and idle.only_show and idle.demo and idle.save_path == "", [cab.interact_prompt(), idle.only_show, idle.demo])
	me.global_position = Vector3(0, 0.1, 82)
	await _frames(3)
	var far_off: bool = not idle.can_process() and idle.vp.render_target_update_mode == SubViewport.UPDATE_DISABLED
	me.global_position = cab.global_position + cab.global_basis.z * 2.0 + Vector3.UP * 0.1
	await _frames(3)
	_check("ritual loop machine: from the street it costs nothing; inside the arcade its screen runs", far_off and idle.can_process() and idle.vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS, [far_off])
	cab.interact(me)
	var in_ok: bool = await _until(func(): return not cab._entering)
	var g = cab.game
	var on := func(n: String) -> bool: return g.screen != null and g.screen.get_script().resource_path.ends_with("screens/%s.gd" % n)
	var title: bool = on.call("title") and not g.only_show
	await _press(KEY_ENTER)   # NEW NIGHT
	var told: bool = await _until(func(): return on.call("episode"))
	for i in 2:   # (the first one shows all of its words at once)
		if on.call("episode"):
			await _press(KEY_ENTER)
			await _frames(2)
	var map: bool = await _until(func(): return on.call("map"))
	await _press(KEY_1)   # the first way
	var fight: bool = await _until(func(): return on.call("fight"))
	_check("ritual loop machine: E opens its title screen; a new night goes to its map and into a fight, our world paused", in_ok and title and told and map and fight and paused and me.at_machine
		and g != idle and mu._hush_want == 1.0, [in_ok, title, told, map, fight, paused])
	if fight:
		var steps: int = g.screen.f.steps
		await _press(KEY_SPACE)
		var stepped: bool = await _until(func(): return g.screen.f.steps == steps + 1 and not g.screen.busy, 600)
		_check("ritual loop machine: SPACE is a step: the rune goes off and the creature moves", stepped, [steps, g.screen.f.steps])
		# A new player's first fight waits until you've put the shield on the rune the big hit comes on (its lesson).
		var R = load("res://prototypes/ritual_loop/data/runes.gd")
		var T = load("res://prototypes/ritual_loop/view/table.gd")
		var f = g.screen.f
		var lesson: bool = f.lesson
		await _press(KEY_SPACE)
		await _frames(20)
		var waits: bool = f.steps == steps + 1
		var shield := -1
		for i in f.hand.size():
			if f.hand[i] < R.CURSE and R.fam(f.hand[i]) == R.WARD:
				shield = i
		var big: int = f.where(1)
		var seen := func(p: Vector2) -> Vector2:   # a spot of its picture, where it's seen on its curved glass (in the machine's screen)
			var k: Vector2 = cab.viewport.get_visible_rect().size / Vector2(640, 360)
			var at: Vector2 = p * k
			for i in 12:
				at += (p - g._to_picture(at)) * k
			return at
		if shield >= 0:
			await _pull_machine(cab, seen.call(T.hand_at(shield, f.hand.size())), seen.call(T.places(f.shape, f.ring.size())[big]))
		var placed: bool = f.ring[big] < R.CURSE and R.fam(f.ring[big]) == R.WARD
		await _press(KEY_SPACE)
		var went_on: bool = await _until(func(): return f.steps == steps + 2 and not g.screen.busy, 600)
		_check("ritual loop machine: its first fight waits for the shield; dragged with the mouse onto the rune the big hit comes on (through its curved glass), the fight goes on",
			lesson and waits and shield >= 0 and placed and went_on, [lesson, waits, shield, placed, went_on, f.steps])
	await _press(KEY_ESCAPE)
	await _frames(2)
	var menu: bool = g.over != null and g._menu.visible and cab.playing
	await _press(KEY_ESCAPE)
	await _frames(2)
	menu = menu and g.over == null and cab.playing and not cab._leaving and not root.get_node("Pause").is_open
	_check("ritual loop machine: Esc opens its own menu and closes it again; you're still at the machine", menu and paused, [menu])
	for down in [true, false, true, false]:   # (its menu, then away)
		var b := InputEventJoypadButton.new()
		b.button_index = JOY_BUTTON_B
		b.pressed = down
		Input.parse_input_event(b)
		await process_frame
		await process_frame
	var out_ok: bool = await _until(func(): return not cab.playing)
	_check("ritual loop machine: a pad's back button, twice, leaves: back in the world (unpaused, hurtable, music up, the mouse as before), no coins moved, it plays by itself again, its save not touched by a test",
		out_ok and not paused and not me.at_machine and mu._hush_want == 0.0 and Input.mouse_mode == mouse_was and cab.wallet.read_only and cab.game.demo and w.coins == coins
		and saves.call() == save_before, [out_ok, paused, me.at_machine, Input.mouse_mode, mouse_was, saves.call() == save_before])


## A real pull of the mouse on the machine you're playing, between two spots of its game's picture.
func _pull_machine(cab, a: Vector2, b: Vector2) -> void:
	var r: Rect2 = cab._view.get_global_rect()
	var spot := func(p: Vector2) -> Vector2:
		return cab._view.get_viewport().get_screen_transform() * (r.position + p * r.size / cab.viewport.get_visible_rect().size)
	for i in 10:
		var e: InputEventMouse
		if i == 0 or i == 9:
			e = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = i == 0
		else:
			e = InputEventMouseMotion.new()
			e.relative = ((spot.call(b) as Vector2) - (spot.call(a) as Vector2)) / 8.0
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if i < 9 else 0
		e.position = spot.call(a.lerp(b, clampf(i / 8.0, 0.0, 1.0)))
		e.global_position = e.position
		Input.parse_input_event(e)
		await process_frame


## The HUD overhaul: parts that don't change fade, changes bring them back, "always show"
## (Lab or pause menu) keeps them, the crosshair ring follows its setting, kills say "kills".
func _hud_panel_checks() -> void:
	var hud = get_first_node_in_group("hud")
	var ring = hud.health_ring
	var Settings = root.get_node("Settings")
	var player = get_first_node_in_group("player")
	var was_always: bool = Settings.get_value("hud_always_show")
	var was_ring: bool = Settings.get_value("crosshair_ring")
	Settings.set_value("hud_always_show", false)
	hud.always_show = false
	hud._changed["weapon"] = hud.now() - 10.0
	var faded: float = hud.shown("weapon")
	hud._changed["weapon"] = hud.now()
	var back: float = hud.shown("weapon")
	hud._changed["weapon"] = hud.now() - hud.fade_after - 0.25
	var mid: float = hud.shown("weapon")
	# A real hit (the player's hurt signal) brings up the ring's health side.
	hud._changed["ring_health"] = hud.now() - 10.0
	var before_hit: float = ring.alphas().x
	player.hurt.emit(1.0)
	var noted: bool = before_hit == 0.0 and ring.alphas().x == 1.0
	# Paused, the fade waits (the HUD's clock is game time).
	var t0: float = hud.now()
	paused = true
	await create_timer(0.3, true).timeout
	paused = false
	var clock_waits: bool = hud.now() - t0 < 0.1
	hud._changed["weapon"] = hud.now() - 10.0
	Settings.set_value("hud_always_show", true)
	var always_setting: float = hud.shown("weapon")
	Settings.set_value("hud_always_show", false)
	hud.always_show = true
	var always_lab: float = hud.shown("weapon")
	hud.always_show = false
	Settings.set_value("crosshair_ring", false)
	var ring_off: bool = not ring.crosshair_ring
	Settings.set_value("crosshair_ring", true)
	var ring_on: bool = ring.crosshair_ring
	# The crosshair ring's sides: a dash shows only the dash dots, a hit only the health arc.
	player.health = player.max_health
	var long_ago: float = hud.now() - 10.0
	hud._changed["ring_health"] = long_ago
	hud._changed["ring_dash"] = long_ago
	await process_frame
	# Real events: a dash spent shows the dots (its refill doesn't), a heal shows the arc (regen doesn't).
	player.dash.charges = maxf(player.dash.charges - 1.0, 0.0)
	await process_frame
	await process_frame
	var dash_only: Vector2 = ring.alphas()
	hud._changed["ring_dash"] = long_ago
	player.dash.charges = minf(player.dash.charges + 0.5, float(player.dash.max_charges()))
	await process_frame
	await process_frame
	var refill_quiet: bool = ring.alphas().y == 0.0
	player.health = player.max_health * 0.8
	hud._changed["ring_health"] = long_ago
	player.healing.give(5.0, "regen")
	var regen_quiet: bool = ring.alphas().x == 0.0
	player.healing.give(5.0, "flask")
	var health_only: Vector2 = ring.alphas()
	hud._changed["ring_health"] = long_ago
	player.health = player.max_health
	player.health = player.max_health * 0.1
	var low_keeps: Vector2 = ring.alphas()
	player.health = player.max_health
	var sides_ok: bool = refill_quiet and regen_quiet and dash_only == Vector2(0, 1) and health_only == Vector2(1, 0) and low_keeps.x > 0.5 and low_keeps.y == 0.0
	# Like ULTRAKILL's: Always Show keeps both sides up; the health arc fills upward from its lower end; the settings are in one group.
	ring.ring_always = true
	var always_ring: bool = ring.alphas() == Vector2.ONE
	ring.ring_always = false
	var lab_r = root.get_node("Lab")
	var ring_set: bool = always_ring and sin(ring.health_from()) > 0.3 and cos(ring.health_from()) < 0.0 and not ring.dashes_as_dots \
		and ["ring_thickness", "ring_arc", "dash_gap", "ring_edge", "ring_empty_color", "dash_box_width", "dash_box_height", "dash_box_gap", "ring_always", "dashes_as_dots"].all(func(k: String) -> bool: return lab_r.knob_doc("HUD", k) != "")
	# Its colours are the HUD's (Lab > HUD colors), no copies: a new health colour reaches the ring and the bar alike.
	var hp_was: Color = UiStyle.LOOK.health
	lab_r.set_value("HUD colors", "health", Color(0.9, 0.1, 0.8))
	var follows: bool = UiStyle.health_color(1.0).is_equal_approx(Color(0.9, 0.1, 0.8)) and not ("ring_health_color" in ring) and not ("ring_dash_color" in ring) and not ("ring_edge_color" in ring)
	lab_r.set_value("HUD colors", "health", null)
	_check("crosshair ring colours are the HUD colours (health, low health, dash = Move) and Crosshair Edge Color, not copies taken at the start: changing the health colour in the Lab changes the ring too", follows and UiStyle.LOOK.health.is_equal_approx(hp_was), [UiStyle.health_color(1.0)])
	_check("crosshair ring like ULTRAKILL's: dashes are arc pieces mirroring the health arc (Dashes As Dots brings the dots back); Always Show keeps it up; the health arc fills upward from its lower end (it emptied from the bottom); thickness, length, gap, edge and colours are settings", ring_set, [always_ring, ring.health_from()])
	# No hidden cap: Space From Spread off (0), the ring sits exactly at Ring Radius, even a tiny one;
	# at 12 it stays 12 px outside every weapon's spread circle (the sniper's hip-fire ring is ~50 px).
	var clear := true
	var radius_was: float = ring.ring_radius
	ring.ring_radius = 3.0
	var radii := []
	var held_was: int = player.arsenal.weapon
	for w in player.arsenal.loadout():
		player.arsenal.switch_to(w)
		await _frames(40)
		var st: int = hud.crosshair.style()
		var sp: float = hud.crosshair.spread_radius() + (7.0 if st == 1 else 0.0)
		var free_r: float = ring.radius()
		ring.ring_space_from_spread = 12.0
		var kept_r: float = ring.radius()
		ring.ring_space_from_spread = 0.0
		radii.append([w, st, snappedf(sp, 0.1), snappedf(free_r, 0.1), snappedf(kept_r, 0.1)])
		if free_r != 3.0 or kept_r < 3.0 or (st in [1, 2, 4] and kept_r < sp + 12.0):
			clear = false
	ring.ring_radius = radius_was
	player.arsenal.switch_to(held_was)
	await _frames(40)
	hud.counters.kills = 3
	hud.counters.show_kills()
	var kills_text: String = hud.counters.kills_label.text
	hud.counters.kills = 0
	hud.counters.show_kills()
	Settings.set_value("hud_always_show", was_always)
	Settings.set_value("crosshair_ring", was_ring)
	_check("HUD: an unchanged part fades out (0), a change brings it back (1), half-faded in between; a hit brings up the ring's health side; pausing doesn't eat a fade; always show (pause menu or Lab) keeps it; the ring follows its setting, its sides show on their own (a dash / a hit or real heal; dash refills and regen don't bring them back), low health keeps the health side, it sits exactly at Ring Radius however small (no hidden cap), and with Space From Spread on it stays outside every weapon's spread circle; kills read \"kills: n\"",
		faded == 0.0 and back == 1.0 and mid > 0.0 and mid < 1.0 and noted and clock_waits and always_setting == 1.0 and always_lab == 1.0
		and ring_off and ring_on and kills_text == "kills: 3" and sides_ok and clear,
		[faded, back, mid, noted, clock_waits, always_setting, always_lab, ring_off, ring_on, kills_text, dash_only, health_only, low_keeps, radii])


## Systems plan #6 part one: level parts placed like in the editor (scenes/level_kit). A small level
## built from them: a fight door takes everything from its mode (an unknown key: sealed), an enemy
## spot says where it is and what fits there, the cabinet's game is its own (and not a Lab knob), the Consultant stands where placed; no part keeps its
## editor-only look in the game.
func _level_part_checks() -> void:
	var lab = root.get_node("Lab")
	var lvl := Node3D.new()
	lvl.name = "PartsTest"
	var far := Vector3(0, 0, -400)   # (out of the way of the box)
	var door = load("res://scenes/level_kit/gameplay/boss_door.tscn").instantiate()
	door.mode_key = "dummy"
	door.position = far
	var bad_door = load("res://scenes/level_kit/gameplay/boss_door.tscn").instantiate()
	bad_door.name = "BadDoor"
	bad_door.mode_key = "no_such_boss"
	bad_door.position = far + Vector3(6, 0, 0)
	var holder := Node3D.new()   # (a part placed deeper in the scene still counts)
	holder.position = far
	var spot = load("res://scenes/level_kit/enemies/enemy_spot.tscn").instantiate()
	spot.slot = "roof"
	spot.district = "alley"
	spot.position = Vector3(10, 0, 0)
	holder.add_child(spot)
	var cab = load("res://scenes/arcade/arcade_cabinet.tscn").instantiate()
	cab.position = far + Vector3(0, 0, 8)
	var npc = load("res://scenes/npc/consultant.tscn").instantiate()
	npc.name = "PartsConsultant"
	npc.position = far + Vector3(4, 0, 8)
	for n: Node in [door, bad_door, holder, cab, npc]:
		lvl.add_child(n)
	current_scene.add_child(lvl)
	await _frames(6)
	lab._bind_scene()   # (as a scene load does: the cabinet's section)
	var fm: ModeInfo = Modes.get_mode(Modes.id_for_key("dummy"))
	var door_ok: bool = door.target_mode == fm.id and door.color == fm.door_color and door.gated == fm.door_gate \
		and door.title == "dummy" and door.world == fm.sky and door.is_in_group("quiet_zones") and door.is_in_group("portals") and not door.sealed
	var bad_ok: bool = bad_door.sealed and not bad_door.is_in_group("portals")
	var pt: Dictionary = spot.as_point()
	var spot_ok: bool = pt.get("slot", "") == "roof" and pt.get("district", "") == "alley" and (pt["pos"] as Vector3).distance_to(far + Vector3(10, 0, 0)) < 0.01
	var cab_ok: bool = cab.game_path == "res://prototypes/three_lemons/three_lemons.tscn" and cab.title == "three lemons" \
		and cab.is_in_group("arcade_cabinets") and lab.setting_info("Arcade", "neon").is_empty() and lab.setting_info("Arcade", "game_path").is_empty() \
		and not lab.setting_info("Arcade", "live_distance").is_empty()
	# The door's own settings (key, target, colour, sign) stay its own; its tuning is in Lab > Doors.
	cab_ok = cab_ok and lab.setting_info("Doors", "mode_key").is_empty() and lab.setting_info("Doors", "target_mode").is_empty() \
		and lab.setting_info("Doors", "color").is_empty() and not lab.setting_info("Doors", "exit_distance").is_empty()
	# Door size: each door's width and height are its own; the Lab's size grows every door.
	lab.set_value("Doors", "size", 2.0)
	var doors_grow: bool = door.scale.is_equal_approx(Vector3.ONE * 2.0) and lab.setting_info("Doors", "width").is_empty() and lab.setting_info("Doors", "height").is_empty()
	lab.set_value("Doors", "size", null)
	cab_ok = cab_ok and doors_grow and door.scale.is_equal_approx(Vector3.ONE)
	var npc_ok: bool = npc.is_in_group("npcs") and npc.global_position.distance_to(far + Vector3(4, 0, 8)) < 0.01
	var editor_looks := 0
	for n: Node in [door, bad_door, spot, cab, npc]:
		if n.get_node_or_null("EditorOnly") != null:
			editor_looks += 1
	_check("level parts: a fight door takes its mode (dummy: target, colour, gate, sky, quiet zone; an unknown key is sealed); an enemy spot says where it is and what fits there (a roof spot in the alley)",
		door_ok and bad_ok and spot_ok, [door_ok, bad_ok, pt])
	_check("level parts: the cabinet plays its own game (its game and colour aren't Lab knobs, its tuning is); the Consultant stands where placed; no editor-only look in the game",
		cab_ok and npc_ok and editor_looks == 0, [cab_ok, npc_ok, editor_looks])
	for i in 300:   # (its game loads on a thread: let it finish before the piece goes)
		if not load("res://scripts/game/background_reader.gd").is_reading(cab.game_path):
			break
		await _frames(1)
	# The way back from a door trip finds its door even placed deep in the level's scene.
	var rn = get_first_node_in_group("run")
	var keep_ret: String = Trip.door
	Trip.door = String(door.name)
	var deep_ok: bool = rn != null and rn.return_door(lvl) == door
	var deep_door = load("res://scenes/level_kit/gameplay/boss_door.tscn").instantiate()
	deep_door.name = "DeepDoor"
	deep_door.mode_key = "dummy"
	holder.add_child(deep_door)
	Trip.door = "DeepDoor"
	deep_ok = deep_ok and rn.return_door(lvl) == deep_door
	Trip.door = keep_ret
	_check("level parts: the way back from a door trip finds its door anywhere in the level (two levels deep too)", deep_ok)
	lvl.queue_free()
	await _frames(3)
	lab._bind_scene()


# The hill of the piece test: about as high as asked at its top, it comes out of the ground without a step and is nowhere too steep to run up; its path is level across and
# climbs evenly; what's solid is as high as it says it is (grass and flowers ask it), also with the piece itself gone.
func _hill_is_right(down: Callable) -> bool:
	var h = load("res://tests/levels/piece_test.tscn").instantiate().get_node("Hill")
	var land = h.land()
	var ok := true
	var top := 0.0
	var steepest := 0.0
	for i in range(-19, 20):
		for j in range(-17, 13):   # (further on the test level's floor ends)
			var p := Vector2(i, j) * 0.37   # (not in step with its points: both triangles of its squares get a turn)
			var y: float = maxf(land.at(p), 0.0)
			ok = ok and absf(down.call(p.x - 6.0, p.y + 15.0) - y) < 0.02
			top = maxf(top, y)
			steepest = maxf(steepest, Vector2(maxf(land.at(p + Vector2(0.25, 0)), 0.0) - y, maxf(land.at(p + Vector2(0, 0.25)), 0.0) - y).length() / 0.25)
	var last := -1.0
	for x: float in [5.0, 4.0, 3.0, 2.0, 1.0, 0.0]:   # (up its path)
		ok = ok and absf(land.at(Vector2(x, 0.6)) - land.at(Vector2(x, -0.6))) < 0.03 and land.at(Vector2(x, 0)) > last - 0.03
		last = land.at(Vector2(x, 0))
	h.owner.free()
	return ok and absf(top - 2.0) < 0.5 and steepest < tan(deg_to_rad(50.0)) and is_equal_approx(land.off_way(0.0, 0.0), -1.0)


# Level pieces (docs/level_pieces.md): a level made only of pieces placed in the editor
# (tests/levels/piece_test.tscn). In a Level they become its geometry: solid where
# they should be, open where their holes are, merged looks, enemy paths baked from them.
func _piece_checks() -> void:
	var lvl = load("res://tests/levels/piece_test.tscn").instantiate()
	var at := Vector3(0, 300, 0)   # (out of the way of the scene's own level)
	lvl.position = at
	root.add_child(lvl)
	await _frames(3)
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var down := func(x: float, z: float) -> float:   # height of what's under (x, z), level space; -99 = nothing
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(x, 20, z), at + Vector3(x, -20, z), 1))
		return (hit["position"].y - at.y) if not hit.is_empty() else -99.0
	var across := func(a: Vector3, b: Vector3) -> bool:   # something solid between a and b
		return not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + a, at + b, 1)).is_empty()
	var left: int = lvl.find_children("*", "Piece", true, false).filter(func(p: Node) -> bool: return not p.is_queued_for_deletion()).size()
	var taken: bool = lvl.pieces_taken == 17 and left == 0
	var floor_ok: bool = absf(down.call(0.0, 15.0)) < 0.01 and down.call(10.0, 10.0) == -99.0   # the floor; its hole
	var wall_ok: bool = not across.call(Vector3(0, 1, -5), Vector3(0, 1, -15)) and across.call(Vector3(5, 1, -5), Vector3(5, 1, -15)) \
		and across.call(Vector3(0, 4, -5), Vector3(0, 4, -15))   # the door goes through, the wall and above the door don't
	var ramp_ok: bool = absf(down.call(-12.0, 2.0) - 1.5) < 0.05   # half way up a 3 m ramp
	var stairs_ok: bool = absf(down.call(12.0, 3.5) - 1.5) < 0.01   # the third of six steps (0.5 m each)
	var turned_ok: bool = absf(down.call(6.0, -4.0) - 1.0) < 0.01 and absf(down.call(6.0 + 2.0, -4.0 - 2.0) - 1.0) < 0.01   # turned 45 degrees
	var post_ok: bool = absf(down.call(0.0, 0.0) - 8.0) < 0.01
	# Round ones: a pillar is round to stand on (its middle and 0.9 m out, not its "corner"), a
	# cone slopes, a ball, a dome (the top of a ball), a hill with a path up it, a rock, a fence you can't walk through but can
	# jump, a tree (trunk and crown), an invisible box (solid, not drawn), a look-only box.
	var pillar_ok: bool = absf(down.call(-15.0, -15.0) - 3.0) < 0.01 and absf(down.call(-14.1, -15.0) - 3.0) < 0.01 and absf(down.call(-14.2, -14.2)) < 0.01
	var cone_ok: bool = absf(down.call(15.0, -15.0) - 2.0) < 0.05 and absf(down.call(16.0, -15.0) - 1.0) < 0.1
	var ball_ok: bool = absf(down.call(4.0, -15.0) - 2.0) < 0.01
	var dome_ok: bool = absf(down.call(15.0, -8.0) - 1.0) < 0.02 and absf(down.call(17.0, -8.0) - 0.583) < 0.1 and absf(down.call(18.5, -8.0)) < 0.01
	var hill_ok: bool = _hill_is_right(down)
	var rock_ok: bool = down.call(9.0, 3.0) > 0.7 and down.call(9.0, 3.0) < 1.6 and absf(down.call(9.0, 5.5)) < 0.01 and across.call(Vector3(6, 0.3, 3), Vector3(12, 0.3, 3))
	var fence_ok: bool = across.call(Vector3(5, 0.5, 14), Vector3(5, 0.5, 16)) and not across.call(Vector3(5, 1.3, 14), Vector3(5, 1.3, 16))
	var tree_top: float = down.call(16.0, 16.0)
	var tree_ok: bool = across.call(Vector3(14, 1, 16), Vector3(18, 1, 16)) and absf(tree_top - (3.8 + 2.3 * 0.5 + 2.3 * 0.85)) < 0.02
	var ghost_ok: bool = absf(down.call(-6.0, -15.0) - 2.0) < 0.01 and absf(down.call(9.0, -15.0)) < 0.01
	var round_ok: bool = pillar_ok and cone_ok and ball_ok and dome_ok and hill_ok and rock_ok and fence_ok and tree_ok and ghost_ok
	var w: Node = lvl.get_node("Geometry")
	var meshes: int = w.find_children("*", "MeshInstance3D", false, false).size()
	var hook_drawn: bool = w.find_children("*", "MeshInstance3D", false, false).any(func(m: MeshInstance3D) -> bool: return m.material_override == load("res://assets/materials/hook.tres"))
	var surfaces := {}
	for m: MeshInstance3D in w.find_children("*", "MeshInstance3D", false, false):
		surfaces[m.material_override] = true
	var merged: bool = meshes > 0 and meshes <= surfaces.size() * 2 and hook_drawn and lvl.parts.size() >= 10   # (a mesh per surface per 48 m patch, not one per box; this level spans two patches)
	var leafy: bool = w.find_children("*", "MeshInstance3D", false, false).any(func(m: MeshInstance3D) -> bool: return m.material_override == load("res://assets/materials/leaves_1.tres") or m.material_override == load("res://assets/materials/leaves_2.tres") or m.material_override == load("res://assets/materials/leaves_3.tres") or m.material_override == load("res://assets/materials/leaves_4.tres"))   # (round looks merge too)
	var nav: bool = await _until(func(): return lvl.nav_ready, 600) and lvl.nav.navigation_mesh.get_polygon_count() > 0
	_check("level pieces: a level of pieces (floor with a hole, wall with a door, ramp, stairs, a turned box, a hook post, a pillar, a cone, a ball, a dome, a hill, a rock, a fence, a tree, an invisible box, a look-only box) is solid where it should be and open where it shouldn't; merged looks (fewer meshes than boxes, round ones too); enemy paths baked; the piece nodes are gone",
		taken and floor_ok and wall_ok and ramp_ok and stairs_ok and turned_ok and post_ok and round_ok and merged and leafy and nav,
		[taken, lvl.pieces_taken, left, floor_ok, wall_ok, ramp_ok, stairs_ok, turned_ok, post_ok, pillar_ok, cone_ok, ball_ok, dome_ok, hill_ok, rock_ok, fence_ok, tree_ok, tree_top, ghost_ok, meshes, hook_drawn, leafy, nav])
	lvl.queue_free()
	# A piece outside a level (an arena) builds its own solid body; the editor's drawing of a
	# piece has one box per box.
	var box = load("res://scripts/levels/pieces/box_piece.gd").new()   # (by path: pieces lean on the autoloads)
	box.size = Vector3(2, 2, 2)
	box.position = Vector3(0, 320, 0)
	root.add_child(box)
	await _frames(2)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 330, 0), Vector3(0, 310, 0), 1))
	var own: bool = not hit.is_empty() and absf(hit["position"].y - 322.0) < 0.01
	var wall = load("res://scripts/levels/pieces/wall_piece.gd").new()
	wall.openings = Array([Rect2(-1, 0, 2, 2)], TYPE_RECT2, "", null)
	root.add_child(wall)
	wall._redraw()
	var drum = load("res://scripts/levels/pieces/cylinder_piece.gd").new()
	drum.radius = 1.0
	drum.height = 2.0
	drum.position = Vector3(10, 320, 0)
	root.add_child(drum)
	var ghost = load("res://scripts/levels/pieces/box_piece.gd").new()
	ghost.drawn = false
	ghost.position = Vector3(20, 320, 0)
	root.add_child(ghost)
	await _frames(2)
	var drum_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(10.9, 330, 0), Vector3(10.9, 310, 0), 1))
	var drum_own: bool = not drum_hit.is_empty() and absf(drum_hit["position"].y - 322.0) < 0.01 and drum.get_node("Body").find_children("*", "MeshInstance3D", false, false).size() == 1
	var ghost_own: bool = ghost.get_node("Body").find_children("*", "MeshInstance3D", false, false).is_empty() and ghost.get_node("Body").find_children("*", "CollisionShape3D", false, false).size() == 1
	var tree = load("res://scripts/levels/pieces/tree_piece.gd").new()
	root.add_child(tree)
	tree._redraw()
	var tree_drawn: bool = tree._preview.get_child_count() == 6   # trunk, the crown's solid ball (pale), four clumps
	tree.queue_free()
	var grass = load("res://scripts/levels/props/scatter.gd").new()   # (a patch of grass; a hole in it leaves part bare)
	grass.radius = 4.0
	grass.count = 400
	root.add_child(grass)
	var all_in: int = grass.placed
	var hole = load("res://scripts/levels/props/scatter_hole.gd").new()
	hole.radius = 2.0
	grass.add_child(hole)
	grass._rebuild()
	var bare: bool = all_in == 400 and grass.placed < 340 and grass.placed > 250   # (a quarter of the area: about 100 left out)
	grass.queue_free()
	drum.queue_free()
	ghost.queue_free()
	var drawn: bool = wall._preview.get_child_count() == wall.boxes().size() and wall.boxes().size() == 3
	box.queue_free()
	wall.queue_free()
	_check("level pieces: one outside a level is solid by itself (round ones too; an invisible one is solid, not drawn); the editor draws each of its parts; grass leaves its holes bare", own and drawn and drum_own and ghost_own and tree_drawn and bare, [own, drawn, drum_own, ghost_own, tree_drawn, bare])
	# The movement ruler: its reach comes from the movement numbers in use (that it matches a real
	# jump: the movement section); the Lab's changes count (a higher jump = a higher mark); gone in
	# the game.
	var R = load("res://scripts/levels/pieces/movement_ruler.gd")
	var r: Dictionary = R.reach(R.numbers({}))
	var player = get_first_node_in_group("player")
	var higher: Dictionary = R.reach(R.numbers({"Player": {"jump_height": 2.6, "jump_rise_time": 0.46}}))
	var follows: bool = higher["jump_height"] > r["jump_height"] + 0.5 and higher["jump_distance"] > r["jump_distance"]
	var sane: bool = r["double_jump_height"] > r["jump_height"] and r["ledge_height"] > r["double_jump_height"] \
		and r["dash_jump_distance"] >= r["double_jump_distance"] and r["double_jump_distance"] > r["jump_distance"] and is_equal_approx(r["hook_range"], player.grapple.grapple_range)
	var ruler = R.new()
	root.add_child(ruler)
	await _frames(2)
	var gone: bool = not is_instance_valid(ruler) or ruler.is_queued_for_deletion()
	var shown = R.new()
	shown.show_in_game = true
	root.add_child(shown)
	await _frames(1)
	var draws: bool = shown._drawn != null and shown._drawn.get_child_count() >= 10
	shown.queue_free()
	_check("movement ruler: jump, double jump, highest ledge, distances and hook range make sense; Lab changes count; gone in the game unless asked",
		follows and sane and gone and draws, [follows, sane, gone, draws, r])
