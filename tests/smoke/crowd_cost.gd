extends "res://tests/smoke/crowd.gd"
## What many fighters cost (docs/fix_first_2_2026-12-14.md, part 2): the savings each keep the
## same behaviour. (The timings themselves: tests/perf/crowd.gd, bash tests/run_perf.sh.)


func _crowd_cost_checks(player) -> void:
	FS = load("res://scripts/kit/fighters.gd")
	var keep_inv: bool = player.invulnerable
	player.invulnerable = true
	var home: Vector3 = player.global_position

	# A fighter with nothing it can do from where it is (only a 2.6 m slam, you 20 m off) looks
	# again in a moment, not every tick: its rest is set after an empty pick.
	var def = load("res://resources/kit/test_dummy/test_dummy.tres").duplicate()
	def.tier = 0
	def.set("phases", def.phases.filter(func(_p) -> bool: return false))
	def.set("moves", def.moves.filter(func(m) -> bool: return m.id == &"slam"))
	def.walk_speed = 0.0   # (it stays 20 m off)
	var far: Array = await _crowd(1, home + Vector3(0, 0, -20), 0.0, def)
	far[0].brain_on = true
	far[0].notice()
	await _frames(6)
	var rest: float = far[0]._rest
	var still_fighting: bool = far[0].situation == &"fight"
	var again: float = far[0].PICK_AGAIN
	await _crowd_free(far)
	_check("crowd cost: a fighter with no move it can use from where it is waits a moment before it looks again (not a full pick every tick)",
		still_fighting and rest > 0.0 and rest <= again, [still_fighting, rest])

	# Near and keeping apart go through a grid of 4 m cells: two either side of a cell's edge
	# still find each other, and each is pushed away from the other.
	var floor_box := _test_box(Vector3(1004.0, -0.5, 1000.0), Vector3(20, 1, 20))
	var pair: Array = await _crowd(2, Vector3(1000.0, 0.0, 1000.0), 0.0, def)
	var a = pair[0]
	var b = pair[1]
	a.global_position = Vector3(1003.9, 0.0, 1000.0)   # (cell x 250)
	b.global_position = Vector3(1004.4, 0.0, 1000.0)   # (cell x 251)
	await physics_frame
	await physics_frame
	var found: Array = FS.near(a.global_position, 1.0)
	var too_far: Array = FS.near(a.global_position, 0.3)
	var push: Vector3 = FS.push_apart(a, 2.0)
	var grid_ok: bool = found.has(b) and found.has(a) and not too_far.has(b) and push.x < -1.0 and absf(push.z) < 0.01
	await _crowd_free(pair)
	floor_box.queue_free()
	_check("crowd cost: near() and keeping apart (a grid of 4 m cells): one across a cell's edge is found, one too far isn't, and the push points away from it",
		grid_ok, [found.size(), too_far.size(), push])

	# The Lab's kit tabs listen to the fighter list, which outlives the Lab as the game closes:
	# with its Lab gone, a fighter coming and going is ignored (it was a script error at quit).
	var gone_lab := Node.new()
	var tabs = load("res://scripts/autoload/lab_kit_tabs.gd").new(gone_lab)
	gone_lab.free()
	var passer: Array = await _crowd(1, home + Vector3(0, 0, -30), 0.0, def)
	await _crowd_free(passer)
	_check("crowd cost: the Lab's kit tabs with their Lab gone ignore a fighter coming and going (no error as the game closes)", tabs.rebuilds == 0, tabs.rebuilds)
	tabs = null

	# A walker's path: on a small navmesh made here, a walker standing off it (2 m up, a ledge)
	# with a goal that stays put asks for a path once, not every tick; the goal moving 2 m asks again.
	var region := NavigationRegion3D.new()
	var mesh := NavigationMesh.new()
	var o := Vector3(2000, 0, 2000)
	mesh.vertices = PackedVector3Array([o + Vector3(-10, 0, -10), o + Vector3(10, 0, -10), o + Vector3(10, 0, 10), o + Vector3(-10, 0, 10)])
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = mesh
	root.add_child(region)
	var body := Node3D.new()
	root.add_child(body)
	body.global_position = o + Vector3(0, 3.0, 0)
	for i in 4:
		await physics_frame
	var NP = load("res://scripts/game/nav_path.gd")
	var nav = NP.new()
	var q0: int = NP.queries
	for i in 60:   # (one second)
		nav.next(body, o + Vector3(5, 0, 5), 1.0 / 60.0)
	var still_goal: int = NP.queries - q0
	for i in 30:   # (half a second, the goal 2 m off)
		nav.next(body, o + Vector3(7, 0, 5), 1.0 / 60.0)
	var moved_goal: int = NP.queries - q0 - still_goal
	body.queue_free()
	region.queue_free()
	player.invulnerable = keep_inv
	_check("crowd cost: a walker off the navmesh with a goal that stays put asks for a path once a second at most (asked %d times); the goal 2 m off asks again (%d)" % [still_goal, moved_goal],
		still_goal == 1 and moved_goal == 1, [still_goal, moved_goal])

	# What a shot leaves on the floor (a fire patch) is read ahead as its fighter comes, through a
	# volley, the shot and what it splits into: the first one landing mid-fight read fire.tscn
	# then (~56 ms, a hitch). Proven on a scene nothing else has loaded yet.
	var fresh := ""
	for f: String in ["res://scenes/hazards/sweeping_laser.tscn", "res://scenes/hazards/moving_saw.tscn", "res://scenes/hazards/event_zone.tscn", "res://scenes/hazards/falling_platform.tscn"]:
		if not ResourceLoader.has_cached(f) and ResourceLoader.load_threaded_get_status(f) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			fresh = f
			break
	var inner = load("res://scripts/kit/shot_def.gd").new()
	inner.leave = fresh
	var split = load("res://scripts/kit/volley_def.gd").new()
	split.shot = inner
	var outer = load("res://scripts/kit/shot_def.gd").new()
	outer.split = split
	var vol = load("res://scripts/kit/volley_def.gd").new()
	vol.shot = outer
	var mv = def.moves[0].duplicate()
	mv.volleys.append(vol)
	var wdef = def.duplicate()
	wdef.set("moves", def.moves.filter(func(_m) -> bool: return false))
	wdef.moves.append(mv)
	var warmer: Array = await _crowd(1, home + Vector3(0, 0, -40), 0.0, wdef)
	var status: int = ResourceLoader.load_threaded_get_status(fresh) if fresh != "" else -1
	var read_ahead: bool = fresh != "" and (ResourceLoader.has_cached(fresh) or status == ResourceLoader.THREAD_LOAD_IN_PROGRESS or status == ResourceLoader.THREAD_LOAD_LOADED)
	await _crowd_free(warmer)
	if fresh != "" and status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_get(fresh)   # (collect it: a request left open is kept)
	_check("crowd cost: what a fighter's shots leave on the floor starts loading as it comes (through its volley, the shot, what it splits into), not as the first lands%s" % ("" if fresh != "" else " - INVALID: every candidate scene was already loaded"),
		read_ahead, [fresh, status])
