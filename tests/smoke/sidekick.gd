extends "res://tests/helpers/comic_suite.gd"
## Sidekick: runs with you, half a step ahead; one white kick; parried, his hands go from under him and he tumbles on.

const HIM := "res://scenes/enemies/sidekick.tscn"


func sections() -> Array:
	return [
		section("sidekick", "Sidekick keeps half a step ahead of you, and what shakes him off", func() -> void: await _runs_with_you(_p())).on_main(),
		section("sidekickway", "Sidekick gets to you: up a ramp to your floor, round a wall, and three of them share your sides", func() -> void: await _gets_there(_p())).on_main(),
		section("sidekickmore", "Several Sidekicks: on both your sides again after a wall, off none of your edges, and steady while they wait their turn", func() -> void: await _several(_p())).on_main(),
		section("sidekickkick", "Sidekick's kick, your parry, his tumble and his body", func() -> void: await _kicks(_p())).on_main(),
	]


func _runs_with_you(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 80))
	player.invulnerable = true
	var way := Vector3.FORWARD
	var f = await _meet(player, HIM, 10.0)
	var at: Array[Vector3] = []
	var fast := await _run(player, way, 4.5, RUN, func(i: int) -> void:
		if i > 100:
			at.append(_seen(player, f, way)))
	var good := at.filter(func(p: Vector3) -> bool: return p.z > 0.8 and p.z < 3.5 and absf(p.x) > 1.0 and absf(p.x) < 3.2).size() / float(at.size())
	var turned := rad_to_deg(atan2(absf(at.back().x), at.back().z))
	_check("sidekick: running at your full speed, he's half a step ahead of you and to one side, where you see him (30 to 65 degrees off)", fast > RUN - 1.0 and good > 0.9 and turned > 30.0 and turned < 65.0, [snappedf(fast, 0.1), snappedf(good, 0.01), at.back(), snappedf(turned, 1.0)])

	# A dash leaves him behind for a moment, then he's there again.
	var furthest := [0.0]
	await _run(player, way, 0.35, 60.0, func(_i: int) -> void: furthest[0] = maxf(furthest[0], -_seen(player, f, way).z))
	var back := [-1.0]
	await _run(player, way, 3.0, RUN, func(i: int) -> void:
		furthest[0] = maxf(furthest[0], -_seen(player, f, way).z)
		if back[0] < 0.0 and _seen(player, f, way).z > 0.8:
			back[0] = i / 60.0)
	_check("sidekick: your dash leaves him behind for a moment, no longer", furthest[0] > 4.0 and back[0] > 0.3 and back[0] < 2.2, [snappedf(furthest[0], 0.1), back[0]])

	# Up in the air he's under you, and doesn't kick at what he can't reach.
	var under: Array[Vector3] = []
	for m in f.moves:
		f.blocked.erase(m.id)
	var kicks := [0]
	f.move_started.connect(func(_id) -> void: kicks[0] += 1)
	await _until(func() -> bool: return f.move == null, 90)
	kicks[0] = 0
	await _run(player, way, 2.5, RUN, func(i: int) -> void:
		player.global_position.y = HERE.y + 6.0
		player.velocity.y = 0.0
		if i > 70:
			under.append(_seen(player, f, way)))
	_check("sidekick: with you up in the air he runs under you and doesn't kick", kicks[0] == 0 and under.all(func(p: Vector3) -> bool: return absf(p.x) < 1.6 and absf(p.z) < 3.5 and p.y < -4.0), [kicks[0], under.back()])
	for m in f.moves:
		f.blocked[m.id] = true

	# You stand still: he walks round you, near.
	_put(player, Vector3(player.global_position.x, HERE.y, 0.0))
	await _until(func() -> bool: return _seen(player, f, way).length() < 4.0, 900)
	await _frames(60)
	var far: Array[float] = []
	var went := 0.0
	var last: float = atan2(f.global_position.x - player.global_position.x, f.global_position.z - player.global_position.z)
	for i in 120:
		await physics_frame
		var a := atan2(f.global_position.x - player.global_position.x, f.global_position.z - player.global_position.z)
		went += absf(angle_difference(last, a))
		last = a
		far.append(_seen(player, f, way).length())
	_check("sidekick: standing still you have him walking round you, two to five metres off", far.min() > 1.5 and far.max() < 5.5 and went > 0.9, [snappedf(far.min(), 0.1), snappedf(far.max(), 0.1), snappedf(went, 0.1)])

	# A wall on his side: he's on your other side, never in it.
	var side := signf(_seen(player, f, way).x)
	var wall = _test_box(player.global_position + Vector3(side * 1.6 + side * 0.5, 2.0, -60.0), Vector3(1.0, 6.0, 140.0))
	f.place_at(player.global_position + way * 2.5)
	await _run(player, way, 2.5, RUN)
	var beside := _seen(player, f, way)
	_check("sidekick: with a wall on one side of you he takes the other", beside.z > 0.5 and signf(beside.x) == -side, [beside, side])
	wall.queue_free()
	f.queue_free()
	player.invulnerable = false
	await _over(player)


func _gets_there(player) -> void:
	await _start(player)
	player.invulnerable = true
	# A block of 4 m with a ramp up one side, and three walls round a pocket.
	var lvl = load("res://scripts/levels/level.gd").new()
	lvl.wants_nav = true
	lvl.position = HERE
	for b: Array in [[Vector3(0, -1, 0), Vector3(90, 1, 90)], [Vector3(20, 0, 0), Vector3(16, 4, 16)], [Vector3(-20, 0, 0), Vector3(1, 6, 11)], [Vector3(-23, 0, 5), Vector3(5, 6, 1)], [Vector3(-23, 0, -5), Vector3(5, 6, 1)]]:
		var piece = load("res://scripts/levels/pieces/box_piece.gd").new()
		piece.position = b[0]
		piece.size = b[1]
		lvl.add_child(piece)
	var ramp = load("res://scripts/levels/pieces/ramp_piece.gd").new()
	ramp.position = Vector3(20, 0, 18)
	ramp.width = 5.0
	ramp.rise = 4.0
	ramp.run = 10.0
	lvl.add_child(ramp)
	current_scene.add_child(lvl)
	var map: RID = lvl.get_world_3d().navigation_map
	var on_top: Vector3 = lvl.position + Vector3(20, 4, 0)
	var t0 := Time.get_ticks_msec()
	while (not lvl.nav_ready or NavigationServer3D.map_get_closest_point(map, on_top).distance_to(on_top) > 1.0) and Time.get_ticks_msec() - t0 < 30000:
		await physics_frame
	await _frames(3)

	# You run small rounds up there: he comes up the ramp to you, and runs with you there.
	_put(player, on_top + Vector3(4, 0.1, 0))
	var f = await _meet(player, HIM, 4.0)
	f.place_at(lvl.position + Vector3(20, 0, -12))
	var up := [-1.0, 0]
	await _run(player, Vector3.FORWARD, 9.0, 8.0, func(i: int) -> void:
		_on_a_round(player, on_top, 4.0, 8.0)
		if f.global_position.y > on_top.y - 0.3:
			up[1] += 1
			if up[0] < 0.0:
				up[0] = snappedf(i / 60.0, 0.1))
	_check("sidekick: you run round on a block four metres up: he comes up the ramp to you and stays", up[0] > 1.0 and up[0] < 6.0 and up[1] > 120 and f.global_position.y > on_top.y - 0.3, [up, f.global_position - lvl.position])

	# He's in the pocket, you're behind its wall: out of it and round, not into the wall.
	f.queue_free()
	_put(player, lvl.position + Vector3(-17, 0, 0))
	f = await _meet(player, HIM, 4.0)
	f.place_at(lvl.position + Vector3(-23.5, 0, 0))
	var round_it := [-1.0]
	await _run(player, Vector3.FORWARD, 4.0, 7.0, func(i: int) -> void:
		_on_a_round(player, lvl.position + Vector3(-15.5, 0, 0), 2.5, 7.0)
		if round_it[0] < 0.0 and f.global_position.x > lvl.position.x - 19.0:
			round_it[0] = snappedf(i / 60.0, 0.1))
	_check("sidekick: in a pocket with a wall between him and you: he comes out and round it", round_it[0] > 0.7 and round_it[0] < 3.0, [round_it[0], f.global_position - lvl.position])
	f.queue_free()
	lvl.queue_free()

	# Three of them, you running: some on each side, and none in the other.
	await _start(player, HERE + Vector3(0, 0, 80))
	player.invulnerable = true
	var way := Vector3.FORWARD
	var three := []
	for i in 3:
		three.append(await _meet(player, HIM, 9.0 + i))
	var near := [INF, INF, 0, 0]   # (nearest to each other, nearest to you, ticks looked at, ticks with one on each side)
	await _run(player, way, 5.0, RUN, func(i: int) -> void:
		if i < 120:
			return
		near[2] += 1
		var xs := three.map(func(g) -> float: return _seen(player, g, way).x)
		near[3] += int(xs.min() < -0.8 and xs.max() > 0.8)
		for a in 3:
			near[1] = minf(near[1], Vector2(_seen(player, three[a], way).x, _seen(player, three[a], way).z).length())
			for b in range(a + 1, 3):
				near[0] = minf(near[0], three[a].global_position.distance_to(three[b].global_position)))
	_check("sidekick: three of them share your two sides and keep out of each other and of you", near[0] > 1.8 and near[1] > 1.3 and near[3] == near[2] and three.all(func(g) -> bool: return _seen(player, g, way).length() < 8.0),
		[near, three.map(func(g) -> Vector3: return _seen(player, g, way).snappedf(0.1))])
	for g in three:
		g.queue_free()
	player.invulnerable = false
	await _over(player)


func _several(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 150))
	player.invulnerable = true
	var way := Vector3.FORWARD
	var on := func(them: Array) -> Array: return them.map(func(g) -> float: return snappedf(_seen(player, g, way).x, 0.1))
	var both := func(xs: Array) -> bool: return xs.min() < -0.8 and xs.max() > 0.8

	# A wall along your right for 40 m: all of them on your left. It ends: some on each side again. The only one on a side dies: another one takes its place.
	var wall = _test_box(HERE + Vector3(2.1, 3.0, 100.0), Vector3(1.0, 6.0, 40.0))
	var three := []
	for i in 3:
		three.append(await _meet(player, HIM, 9.0 + i))
	await _run(player, way, 4.4)
	var beside: Array = on.call(three)
	await _run(player, way, 3.0)
	var after: Array = on.call(three)
	_check("sidekick: a wall beside you takes all three to your other side, and when it ends there are some on each side again", beside.max() < -0.8 and player.global_position.z < HERE.z + 80.0 and both.call(after), [beside, after])
	wall.queue_free()
	var alone = three.reduce(func(a, b): return b if after.filter(func(x: float) -> bool: return signf(x) == signf(_seen(player, b, way).x)).size() == 1 else a)
	_combat().strike(alone, &"sword", 100.0, _combat().center(alone))
	var died: bool = alone.health.is_dead
	three.erase(alone)
	await _run(player, way, 1.5)
	_check("sidekick: the only one on that side dead, another one takes its place", died and both.call(on.call(three)), [died, on.call(three)])
	await _no_more(three)

	# Between two walls, 2.7 m to each, and all of them waiting their turn: none runs pressed into one.
	_put(player, HERE + Vector3(0, 0, 150))
	var walls := [_test_box(HERE + Vector3(3.2, 3.0, 90.0), Vector3(1.0, 6.0, 140.0)), _test_box(HERE + Vector3(-3.2, 3.0, 90.0), Vector3(1.0, 6.0, 140.0))]
	for i in 3:
		three.append(await _meet(player, HIM, 9.0 + i * 2.0, true))
	var busy = await _takes_all_turns(player)
	var pressed := [0, 0]   # (of 627: one in a wall, one near you waiting)
	await _run(player, way, 5.0, RUN, func(i: int) -> void:
		if i > 90:
			for g in three:
				pressed[0] += int(g.is_on_wall())
				pressed[1] += int(g._waiting and _seen(player, g, way).length() < 6.0))
	_check("sidekick: between two walls none of them runs pressed into one", pressed[0] < 20 and pressed[1] > 300, pressed)
	for w in walls:
		w.queue_free()
	await _no_more(three)
	busy.queue_free()

	# On a block ten metres wide, you 2.9 m from its right edge and then 1.2: nobody goes over, not even while they all wait their turn.
	var block = _test_box(HERE + Vector3(0, 3.0, 50.0), Vector3(10.0, 6.0, 220.0))
	await _frames(3)
	var up := HERE.y + 6.0
	var over := {}
	for from_edge: float in [2.9, 1.2]:
		_put(player, Vector3(HERE.x + 5.0 - from_edge, up, HERE.z + 150.0))
		for i in 3:
			three.append(await _meet(player, HIM, 7.0 + i * 2.0, true))
			three[i].global_position.x = HERE.x
		busy = await _takes_all_turns(player)
		var seen := [0, 0, 0]   # (ticks one was over the edge, ticks one waited, ticks)
		await _run(player, way, 5.0, RUN, func(_i: int) -> void:
			seen[0] += int(three.any(func(g) -> bool: return g.global_position.y < up - 0.5))
			seen[1] += int(three.any(func(g) -> bool: return g._waiting))
			seen[2] += 1)
		over[from_edge] = seen + [on.call(three)]
		await _no_more(three)
		busy.queue_free()
	_check("sidekick: on a block with you near its edge none of them runs over it", over.values().all(func(s: Array) -> bool: return s[0] == 0 and s[1] > s[2] * 0.5), over)
	block.queue_free()

	# Others hold every turn to attack you: it runs a bit further out, and stays there. The same when you stand still.
	_put(player, HERE + Vector3(0, 0, 100))
	var f = await _meet(player, HIM, 6.0, true)
	busy = await _takes_all_turns(player)
	var out: Array[float] = []
	var waits := [0]
	await _run(player, way, 5.0, RUN, func(i: int) -> void:
		if i >= 120:
			out.append(absf(_seen(player, f, way).x))
			waits[0] += int(f._waiting))
	_check("sidekick: running, waiting its turn it keeps to one place a little further out", out.max() - out.min() < 0.3 and out.min() > 2.3 and waits[0] > 170, [snappedf(out.min(), 0.01), snappedf(out.max(), 0.01), waits[0]])
	await _frames(90)
	out.clear()
	waits[0] = 0
	for i in 180:
		await physics_frame
		out.append(_seen(player, f, way).length())
		waits[0] += int(f._waiting)
	_check("sidekick: the same with you standing still", out.max() - out.min() < 1.0 and out.min() > 2.6 and waits[0] > 170, [snappedf(out.min(), 0.01), snappedf(out.max(), 0.01), waits[0]])
	f.def.wait_distance = 4.0   # (its kick reaches 4.2 m, and that would be 6.6)
	await _frames(90)
	out.clear()
	waits[0] = 0
	for i in 180:
		await physics_frame
		out.append(_seen(player, f, way).length())
		waits[0] += int(f._waiting)
	_check("sidekick: told to wait far off, it stays as far as its kick reaches and doesn't swing in and out", out.max() - out.min() < 1.0 and out.min() > 3.0 and out.max() < 4.4 and waits[0] > 170, [snappedf(out.min(), 0.01), snappedf(out.max(), 0.01), waits[0]])
	f.queue_free()
	busy.queue_free()
	player.invulnerable = false
	await _over(player)


func _no_more(them: Array) -> void:
	for g in them:
		g.queue_free()
	them.clear()
	await _frames(3)


# One far off that is in the middle of an attack for good and holds every turn there is.
func _takes_all_turns(player):
	var busy = _spawn_fighter(HERE + Vector3(150, 0, 0), {"attack_cost": 99})
	busy.target = player
	await _frames(2)
	busy.situation = &"move"
	busy.move = busy.def.moves[0]
	busy.set_physics_process(false)
	Fighters.take_ticket(busy)
	return busy


# You, running a round of `r` metres about `mid` (called from _run's `each`).
func _on_a_round(player, mid: Vector3, r: float, pace: float) -> void:
	var d: Vector3 = (player.global_position - mid) * Vector3(1, 0, 1)
	var out := d.normalized() if d.length() > 0.1 else Vector3.RIGHT
	var way := (out.cross(Vector3.UP) - out * (d.length() - r) * 0.8).normalized()
	player.velocity = Vector3(way.x * pace, player.velocity.y, way.z * pace)
	player.rotation.y = atan2(-way.x, -way.z)


func _kicks(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 80))
	var way := Vector3.FORWARD
	var f = await _meet(player, HIM, 6.0, false, {"max_health": 5000.0})
	# Running, his kick gets you.
	await _run(player, way, 1.6)
	player.health = player.max_health
	_does(f, &"kick")
	await _run(player, way, 0.75)
	_check("sidekick: his kick hits you at full speed", player.health < player.max_health - 10.0, player.max_health - player.health)

	# Guarded in time: nothing lost, his hands go from under him, he tumbles on and lies open.
	await _run(player, way, 1.0)
	await _hitstop_over()
	player.health = player.max_health
	_does(f, &"kick")
	var was := [0.0, Vector3.ZERO]
	await _run(player, way, 0.75, RUN, func(i: int) -> void:
		player.sword.force_guard = i >= 20
		if f.is_down() and was[1] == Vector3.ZERO:
			was[1] = f.global_position)
	player.sword.force_guard = false
	var down: bool = f.is_down()
	await _frames(45)
	var slid: float = f.global_position.distance_to(was[1])
	var rig = f.get_node("Body/Rig")
	_check_all("sidekick: you parry his kick", {"nothing lost": player.health >= player.max_health, "he's down": down and f.is_down(), "he tumbled on": slid > 3.0, "he lies on the floor": rig.get_node("Chest").global_position.y - f.global_position.y < 0.9},
		{"lost": player.max_health - player.health, "slid": slid, "chest": rig.get_node("Chest").global_position.y - f.global_position.y})
	var hp: float = f.health.health
	_combat().strike(f, &"sword", 10.0, rig.get_node("Chest").global_position)
	_check("sidekick: lying there he takes more from a cut", hp - f.health.health > 15.0, hp - f.health.health)
	await _until(func() -> bool: return not f.is_down(), 200)
	await _frames(40)
	_check("sidekick: then he's back on his hands", rig.get_node("Chest").global_position.y - f.global_position.y > 1.4, rig.get_node("Chest").global_position.y - f.global_position.y)
	f.queue_free()

	# By himself.
	_put(player, HERE)
	f = await _meet(player, HIM, 12.0, true)
	var got := await _comes_and_hits(player, f)
	_check("sidekick: he comes and kicks by himself", got[0] > 10.0, got)

	# Dead.
	player.invulnerable = true
	var b = await _body_of(player, f)
	var pieces: int = b.pieces.size() if b != null else 0
	await _frames(60)
	var bits: int = await _shot_to_bits(player, b) if b != null else 0
	_check("sidekick: his body stays, all in pieces you can shoot off, and bursts in the end", pieces >= 12 and bits >= 3 and bits <= 12, [pieces, bits])
	player.invulnerable = false
	await _over(player)
