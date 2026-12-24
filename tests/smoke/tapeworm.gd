extends "res://tests/helpers/comic_suite.gd"
## Tapeworm: goes exactly the way you went, some seconds behind you, closer and closer; bites when it's there or you stop. Cut, all of it behind the cut dies.

const IT := "res://scenes/enemies/tapeworm.tscn"


func sections() -> Array:
	return [
		section("tapeworm", "Tapeworm goes the way you went: your jumps, a wall run, a teleport", func() -> void: await _goes_your_way(_p())).on_main(),
		section("tapewormcreeps", "Tapeworm comes closer the longer it's after you, bites you as you run, and falls back", func() -> void: await _creeps_up(_p())).on_main(),
		section("tapewormbite", "Tapeworm's bite, your parry, and it hangs there", func() -> void: await _bites(_p())).on_main(),
		section("tapewormmany", "Several Tapeworms after you: each in its own place, running, along a wall and round you as you stand; they bite one at a time", func() -> void: await _many(_p())).on_main(),
		section("tapewormround", "Four Tapeworms round you: on a ramp, in a narrow passage, under a ledge, at every setting; and knocked down each hangs still", func() -> void: await _round(_p())).on_main(),
		section("tapewormcut", "Tapeworm cut through: what's behind the cut dies, the rest goes on", func() -> void: await _is_cut(_p())).on_main(),
		section("tapewormgoat", "Tapeworm with a Scapegoat to take your hits for it: the goat gets them as you gave them", func() -> void: await _covered(_p())).on_main(),
		section("tapewormfriend", "Tapeworm fought with a friend online: cut on one screen, it's cut on the other", func() -> void: await _is_cut_by_a_friend(_p())).on_main(),
		section("tapewormdead", "Tapeworm killed by a shot, a cut, a punch and a blast", func() -> void: await _dies(_p())).on_main(),
	]


func _near_way(at: Vector3, way: PackedVector3Array) -> float:
	var best := INF
	for i in way.size() - 1:
		best = minf(best, Geometry3D.get_closest_point_to_segment(at, way[i], way[i + 1]).distance_to(at))
	return best


# The longest step from one of its joints to the next, against how long that segment is: torn apart it's far over 1.
func _torn(rig) -> float:
	var worst := 0.0
	for i in rig._n:
		worst = maxf(worst, rig._p[i].distance_to(rig._p[i + 1]) / (rig._from[i + 1] - rig._from[i]))
	return worst


func _goes_your_way(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 60))
	player.invulnerable = true
	var f = await _meet(player, IT, 14.0, true)
	f.mover.creeps_up = 0.0   # (what that does: _creeps_up)
	var rig = f.get_node("Body/Rig")
	var bites := [0]
	f.move_started.connect(func(_id) -> void: bites[0] += 1)
	var way := PackedVector3Array()
	var off := PackedFloat32Array()
	var late := PackedFloat32Array()
	var body_off := 0.0
	var high := 0.0
	var torn := 0.0
	for i in 660:   # (a wide snake over the floor, a jump each second and a half, and a stretch high up as along a wall)
		var a := sin(i / 60.0 * 1.1) * 1.2
		var go := Vector3(sin(a), 0.0, -cos(a))
		var up: float = player.velocity.y
		if i % 90 == 60:
			up = 12.0
		if i > 330 and i < 400:
			up = 5.0
		player.velocity = Vector3(go.x * RUN, up, go.z * RUN)
		await physics_frame
		way.append(player.global_position)
		if i == 150:   # (you ran past it first)
			bites[0] = 0
		if i > 330:
			off.append(_near_way(f.global_position, way))
			high = maxf(high, f.global_position.y - HERE.y)
			torn = maxf(torn, _torn(rig))
			var best := 0
			for k in range(0, way.size()):
				if way[k].distance_to(f.global_position) < way[best].distance_to(f.global_position):
					best = k
			late.append((way.size() - 1 - best) / 60.0)
		if i == 640:
			for k in range(8, rig._n):   # (its body: over the way too, but for the waves that run down it)
				body_off = maxf(body_off, _near_way(rig._p[k] - Vector3.UP * rig.rides_at, way))
	var worst := Array(off).max() as float
	_check("tapeworm: it goes exactly the way you went, your jumps and what's high up too", worst < 0.4 and high > 3.5, [snappedf(worst, 0.01), snappedf(high, 0.1)])
	_check("tapeworm: it's two and a half seconds behind you", Array(late).min() > 2.0 and Array(late).max() < 3.0, [Array(late).min(), Array(late).max()])
	_check("tapeworm: all its body lies on that way, and nothing of it tears", body_off < 1.6 and torn < 1.35, [snappedf(body_off, 0.01), snappedf(torn, 0.01)])
	_check("tapeworm: it never gets you while you run, if it doesn't creep up", bites[0] == 0 and rig._n == 57, [bites[0], rig._n])

	# Far away all at once: it flies over, in one piece, and is on your way again.
	_put(player, HERE + Vector3(45, 0, -60))
	var most := [0.0, 0.0]   # (its longest step in one tick, and how far it was torn)
	var last := [f.global_position]
	var on := [-1.0]
	await _run(player, Vector3.BACK, 8.0, RUN, func(i: int) -> void:
		most[0] = maxf(most[0], f.global_position.distance_to(last[0]))
		last[0] = f.global_position
		most[1] = maxf(most[1], _torn(rig))
		if on[0] < 0.0 and i > 30 and f.mover.on_your_way:
			on[0] = i / 60.0)
	_check("tapeworm: you're far off all at once: it flies over to where your way begins and isn't torn across the place", most[0] > 0.2 and most[0] < 1.0 and most[1] < 1.35 and on[0] > 0.5 and on[0] < 7.5, [snappedf(most[0], 0.01), snappedf(most[1], 0.01), on[0]])

	# Round in a circle so small that you catch up with its end, on the very same way: it bends aside, you see where you go.
	_put(player, HERE + Vector3(0, 0, 60))
	f.place_at(HERE + Vector3(0, 0.1, 80))
	var beside := PackedFloat32Array()
	for i in 900:
		var a := i / 60.0 * RUN / 9.5
		player.velocity = Vector3(cos(a) * RUN, player.velocity.y, -sin(a) * RUN)
		await physics_frame
		if i > 500:
			var near := INF
			for k in range(12, rig._n):
				near = minf(near, rig._p[k].distance_to(player.global_position + Vector3.UP))
			if near < 4.0:
				beside.append(near)
	beside.sort()
	var usual: float = beside[beside.size() / 10] if not beside.is_empty() else 0.0
	_check("tapeworm: round and round you run along its own end: it bends aside for you", beside.size() > 200 and usual > 0.8, [beside.size(), snappedf(usual, 0.01), beside[0] if not beside.is_empty() else -1.0])

	# Shut in, with your way outside: it gets out.
	_put(player, HERE + Vector3(0, 0, 60))
	var walls := []
	for w: Array in [[Vector3(6, 4, 0), Vector3(1, 8, 12)], [Vector3(-6, 4, 0), Vector3(1, 8, 12)], [Vector3(0, 4, 6), Vector3(12, 8, 1)], [Vector3(0, 4, -6), Vector3(12, 8, 1)], [Vector3(0, 8.5, 0), Vector3(12, 1, 12)]]:
		walls.append(_test_box(HERE + Vector3(-60, 0, 0) + w[0], w[1]))
	f.place_at(HERE + Vector3(-60, 0.1, 0))
	var shut: bool = not f.mover.on_your_way
	await _run(player, Vector3.FORWARD, 10.5)
	_check("tapeworm: shut in behind walls it comes through them after a while, and is after you again", shut and f.mover.on_your_way, [shut, f.global_position - player.global_position])
	for w in walls:
		w.queue_free()
	# It gives up looking for a way round just as it flies fast the other way: it turns at once, it doesn't swing far out (through the outer wall of a hall, or its floor).
	_put(player, HERE + Vector3(0, 0, -60))
	f.place_at(HERE + Vector3(0, 0.1, 0))
	await _run(player, Vector3.FORWARD, 0.5)
	var from: Vector3 = f.global_position
	f.velocity = Vector3(0, -8, 20)
	f.mover._through = true
	var swings := [0.0, 0.0]
	await _run(player, Vector3.FORWARD, 1.0, RUN, func(_i: int) -> void:
		swings[0] = maxf(swings[0], f.global_position.z - from.z)
		swings[1] = maxf(swings[1], from.y - f.global_position.y))
	_check("tapeworm: through walls it turns sharply, never far out of its way", swings[0] > 0.2 and swings[0] < 2.0 and swings[1] < 1.0 and f.global_position.z < from.z - 5.0, [swings, f.global_position.z - from.z])

	var needs: Dictionary = rig.lab_needs()
	_check("tapeworm: the Lab shows what its waves are like only while it has any", needs.size() == 3 and needs.keys().all(func(k: String) -> bool: return k in rig and needs[k] == {"wave": [LabKnobs.SOME]}), needs)

	# What it costs each tick.
	var t0 := Time.get_ticks_usec()
	for i in 200:
		rig._pose_body(1.0 / 60.0)
	var ms := (Time.get_ticks_usec() - t0) / 200000.0
	_check("tapeworm: moving all of it costs well under a millisecond a tick", ms < 0.9, snappedf(ms, 0.001))
	var there: int = root.find_children("*", "TapewormRig", true, false).size()
	f.queue_free()
	await _frames(3)
	_check("tapeworm: taken away, nothing of it is left", there == 1 and root.find_children("*", "TapewormRig", true, false).is_empty() and not is_instance_valid(rig), there)
	player.invulnerable = false
	await _over(player)


# You run round and round, and never look back at it.
func _creeps_up(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 50))
	var f = await _meet(player, IT, 14.0, true)
	var bit := []       # when it bit you, seconds
	var hurt := [0.0]
	f.struck.connect(func(h) -> void: hurt[0] += h.amount)
	var bites := []     # when each bite began, and how fast you were then
	f.move_started.connect(func(_id) -> void: bites.append([bit.size(), snappedf(player.velocity.length(), 0.1)]))
	var closest := PackedFloat32Array()
	var after := 0.0
	var clock := 0.0
	var yours: float = player.run_speed
	player.run_speed = RUN
	Input.action_press("move_forward")
	for i in 60 * 24:
		var out: Vector3 = player.global_position - HERE
		var way := Vector3(out.z, 0, -out.x).normalized() + Vector3(out.x, 0, out.z).normalized() * clampf((50.0 - Vector2(out.x, out.z).length()) * 0.1, -0.5, 0.5)   # (round and round, fifty metres out)
		player.rotation.y = atan2(-way.x, -way.z)
		await physics_frame
		clock += 1.0 / 60.0
		if hurt[0] > 0.0 and bit.is_empty():
			bit.append(snappedf(clock, 0.1))
			after = 0.0
		if not bit.is_empty() and after < 3.0:
			after += 1.0 / 60.0
			closest.append(f.global_position.distance_to(player.global_position))
			if after >= 3.0:
				break
	Input.action_release("move_forward")
	player.run_speed = yours
	_check("tapeworm: run on and on and it creeps up on you, and bites you as you run", bit.size() == 1 and bit[0] > 8.0 and bit[0] < 20.0 and bites.back()[1] > 12.0, [bit, bites, hurt[0]])
	_check("tapeworm: then it falls back again", not closest.is_empty() and closest[-1] > 18.0 and f.mover.late > 1.7, [snappedf(closest[-1], 0.1) if not closest.is_empty() else -1.0, f.mover.late])
	f.queue_free()
	await _over(player)


func _bites(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 60))
	var f = await _meet(player, IT, 12.0, true, {"max_health": 5000.0})
	# It has your way, then you stand.
	player.invulnerable = true
	await _run(player, Vector3.FORWARD, 3.0)
	player.invulnerable = false
	player.velocity = Vector3.ZERO
	var got := await _comes_and_hits(player, f, 8.0)
	_check("tapeworm: you stand still, it catches up and bites", got[0] > 15.0 and got[1] < 6.0, got)

	# From here on it bites when it's told to.
	for m in f.moves:
		f.blocked[m.id] = true
	await _until(func() -> bool: return f.move == null, 120)
	await _hitstop_over()
	# You run on as it draws back.
	player.health = player.max_health
	var began := _does(f, &"bite")
	await _run(player, player.global_position - f.global_position, 1.3)
	_check("tapeworm: you run on as it draws back: it bites nothing", began and player.health >= player.max_health, [began, player.max_health - player.health])
	# Guarded in time.
	player.velocity = Vector3.ZERO
	var beside := await _until(func() -> bool: return f.move == null and f.global_position.distance_to(player.global_position) < 3.0, 600)
	player.look_at(Vector3(f.global_position.x, player.global_position.y, f.global_position.z))
	player.health = player.max_health
	began = _does(f, &"bite")
	var rig = f.get_node("Body/Rig")
	var glint := -1
	for i in 60:   # (you guard at its white glint)
		if glint < 0 and f.parry_now() > 0.0:
			glint = i
		player.sword.force_guard = glint >= 0
		await physics_frame
	player.sword.force_guard = false
	await _frames(40)
	var low: float = rig.head_at().y - f.global_position.y
	_check_all("tapeworm: you parry its bite", {"it was beside you": beside and began, "it glints": glint > 10, "nothing lost": player.health >= player.max_health, "it hangs there": f.is_down() and rig.down > 0.8, "its head low": low < 1.3, "its hooks spread": rig._spread > 0.6},
		{"lost": player.max_health - player.health, "glint": glint, "down": rig.down, "head": low, "hooks": rig._spread})
	var hp: float = f.health.health
	_combat().strike(f, &"sword", 10.0, rig.head_at())
	_check("tapeworm: a cut at its head then hurts it, and takes nothing off", hp - f.health.health > 12.0 and rig._n == 57, [hp - f.health.health, rig._n])
	# You guard too early and stand there with it down: hit.
	await _until(func() -> bool: return not f.is_down(), 240)
	await _frames(30)
	await _hitstop_over()
	player.health = player.max_health
	_does(f, &"bite")
	for i in 75:
		player.sword.force_guard = i < 8
		await physics_frame
	player.sword.force_guard = false
	_check("tapeworm: your guard down again before it bites: it has you", player.health < player.max_health - 15.0, player.max_health - player.health)
	f.queue_free()
	await _over(player)


# How much of these lies inside another one: the share of their joints that have a joint of another one right beside them.
func _knotted(all: Array) -> float:
	var n := 0
	var by_another := 0
	for f in all:
		var its: PackedVector3Array = f.get_node("Body/Rig")._p
		for i in range(0, its.size(), 4):
			n += 1
			by_another += int(all.any(func(o) -> bool: return o != f and Array(o.get_node("Body/Rig")._p).any(func(p: Vector3) -> bool: return p.distance_to(its[i]) < 0.8)))
	return float(by_another) / n


# How near the heads of two of them are, at the nearest.
func _heads_apart(all: Array) -> float:
	var near := INF
	for f in all:
		for o in all:
			if o != f:
				near = minf(near, f.get_node("Body/Rig").head_at().distance_to(o.get_node("Body/Rig").head_at()))
	return near


func _many(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 70))
	var all := []
	for x: float in [-7.0, 0.0, 7.0]:
		var f = await _meet(player, IT, 14.0, true)
		f.place_at(HERE + Vector3(x, 0.1, 56))
		all.append(f)
	player.invulnerable = true
	# You haven't moved yet: they come straight at you.
	await _frames(150)
	var stood: bool = all.all(func(f) -> bool: return not f.mover.on_your_way and f.global_position.distance_to(player.global_position) < 3.4)
	var heads := PackedFloat32Array()
	for i in 100:
		await physics_frame
		heads.append(_heads_apart(all))
	heads.sort()
	_check("tapeworm: three come at you from one side, and you never moved: each head has its own place", stood and heads[5] > 1.4, [stood, snappedf(heads[0], 0.01), snappedf(heads[5], 0.01), snappedf(heads[50], 0.01)])

	# You run a wide snake.
	var knots := PackedFloat32Array()
	var on_it := [0, 0]   # (how often all of them were after you on your way, of how often looked)
	for i in 480:
		var a := sin(i / 60.0 * 1.1) * 1.2
		player.velocity = Vector3(sin(a) * RUN, player.velocity.y, -cos(a) * RUN)
		await physics_frame
		if i > 240 and i % 20 == 0:
			knots.append(_knotted(all))
			on_it[0] += int(all.all(func(f) -> bool: return f.mover.on_your_way))
			on_it[1] += 1
	var knotted := Array(knots).reduce(func(a: float, b: float) -> float: return a + b) / knots.size() as float
	_check("tapeworm: three after you as you run: you see three, side by side, not one knot", on_it[0] > on_it[1] * 0.8 and knotted < 0.1, [on_it, snappedf(knotted, 0.01)])

	var t0 := Time.get_ticks_usec()
	for i in 200:
		all[2].mover._go_aside(all[2], all[2].global_position, 0.0)
	var ms := (Time.get_ticks_usec() - t0) / 200000.0
	_check("tapeworm: keeping beside the others costs next to nothing", all[2].mover.lane == 2 and ms < 0.15, snappedf(ms, 0.001))

	# Right along a wall: none of them flies inside it, and they're still three.
	_put(player, HERE + Vector3(0, 0, 70))
	var wall := _test_box(HERE + Vector3(4.0, 10, 0), Vector3(6, 20, 160))
	for x: int in 3:
		all[x].place_at(HERE + Vector3(-12.0 + x * 4.0, 0.1, 80))
	knots.clear()
	var there := [0, 0.0]   # (joints inside the wall, and the highest one)
	await _run(player, Vector3.FORWARD, 7.0, RUN, func(i: int) -> void:
		if i < 330 or i % 10 != 0:
			return
		knots.append(_knotted(all))
		for f in all:
			for p: Vector3 in f.get_node("Body/Rig")._p:
				there[0] += int(p.x - HERE.x > 1.0)
				there[1] = maxf(there[1], p.y - HERE.y))
	var by_wall := Array(knots).reduce(func(a: float, b: float) -> float: return a + b) / knots.size() as float
	_check("tapeworm: three after you along a wall: none inside it, one flies over the others", there[0] == 0 and there[1] > 2.8 and by_wall < 0.25, [there, snappedf(by_wall, 0.01)])
	wall.queue_free()

	# You stop: each has a place of its own round you, all of them get to bite, and never two at once.
	player.invulnerable = false
	var hits := {}
	for f in all:
		f.struck.connect(func(_h) -> void: hits[f.name] = hits.get(f.name, 0) + 1)
	var near := PackedFloat32Array()
	var at_once := 0
	var too_far := 0.0
	for i in 540:
		player.velocity = Vector3.ZERO
		player.health = player.max_health
		await physics_frame
		at_once = maxi(at_once, all.filter(func(f) -> bool: return f.move != null and f.stage != 3).size())   # (Fighter.Stage.RECOVER)
		if i > 180:
			near.append(_heads_apart(all))
			for f in all:
				too_far = maxf(too_far, f.global_position.distance_to(player.global_position))
	near.sort()
	_check("tapeworm: you stand, and three heads hang round you, each where you can tell it from the others", near[near.size() / 20] > 1.4 and too_far < 3.4, [snappedf(near[0], 0.01), snappedf(near[near.size() / 20], 0.01), snappedf(near[near.size() / 2], 0.01), snappedf(too_far, 0.01)])
	_check("tapeworm: all three bite you, one at a time", hits.size() == 3 and at_once == 1, [hits, at_once])

	# The one on your way is dead: another one moves in.
	player.invulnerable = true
	var mid = all.filter(func(f) -> bool: return f.mover.lane == 0)[0]
	mid.health.take_damage(9999.0, mid.global_position)
	all.erase(mid)
	var way := PackedVector3Array()
	var off := [0.0, 0.0]
	await _run(player, Vector3.LEFT, 5.0, RUN, func(i: int) -> void:
		way.append(player.global_position)
		if i > 240:
			for k in 2:
				off[k] = maxf(off[k], _near_way(all[k].global_position, way)))
	off.sort()
	_check("tapeworm: the one right on your way dead, another one goes exactly your way", off[0] < 0.4 and off[1] > 1.5 and off[1] < 3.0, off)
	for f in all:
		f.queue_free()
	player.invulnerable = false
	await _over(player)


# How four of them are placed now: how far their feet are from you (the nearest and the furthest) and from each other (the nearest two).
func _places(player, all: Array) -> Dictionary:
	var out := {"nearest": INF, "furthest": 0.0, "apart": INF}
	for f in all:
		var d: float = f.global_position.distance_to(player.global_position)
		out.nearest = minf(out.nearest, d)
		out.furthest = maxf(out.furthest, d)
		for o in all:
			if o != f:
				out.apart = minf(out.apart, f.global_position.distance_to(o.global_position))
	return out


# You run that way from there with four of them after you, and stand. `each`: called every tick you run, how many went by. Back: how they hang round you then.
func _stand_with_four(player, all: Array, from: Vector3, way: Vector3, seconds: float, each := Callable()) -> Dictionary:
	_put(player, from)
	for i in 4:
		all[i].place_at(from - way * 10.0 + Vector3(i * 0.5 - 0.75, 0.1, 0))
	await _run(player, way, seconds, RUN, each)
	for i in 110:
		player.velocity = Vector3(0, player.velocity.y, 0)
		await physics_frame
	var out := _places(player, all)
	out["you"] = player.global_position - HERE
	out["on your way"] = all.filter(func(f) -> bool: return f.mover.on_your_way).size()
	return out


func _round(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 60))
	player.invulnerable = true
	var all := []
	for i in 4:
		all.append(await _meet(player, IT, 14.0))
		all[i].mover.behind = 1.0
		all[i].mover.creeps_up = 0.0

	# Every setting: they hang round you, all of them just as far from you, and none in another's place.
	var got := {}
	got["as they are"] = await _stand_with_four(player, all, HERE + Vector3(0, 0, 60), Vector3.FORWARD, 1.5)
	var wrong := []
	for set_to: Array in [[1.0, 2.4], [1.4, 2.4], [2.7, 4.7], [2.7, 5.0], [6.0, 5.0], [2.7, 1.0]]:
		for f in all:
			f.mover.stops_at = set_to[0]
			f.mover.apart = set_to[1]
		await _run(player, Vector3.FORWARD, 0.6)
		for i in 100:
			player.velocity = Vector3(0, player.velocity.y, 0)
			await physics_frame
		var its := _places(player, all)
		got[set_to] = its
		if its.apart < minf(set_to[1], set_to[0] * sqrt(2.0)) - 0.15 or its.nearest < set_to[0] - 0.15 or its.furthest > set_to[0] + 0.15:   # (four round you: a quarter of the way round is all there is for each)
			wrong.append(set_to)
	_check("tapeworm: Stops At and Apart set to anything, four of them hang round you, each in a place of its own and as near as the rest", wrong.is_empty() and got["as they are"]["on your way"] == 4, [wrong, got])
	for f in all:
		f.mover.stops_at = 2.7
		f.mover.apart = 2.4

	# Knocked down each hangs where it is, wherever you go.
	await _run(player, Vector3.FORWARD, 0.6)
	for i in 100:
		player.velocity = Vector3(0, player.velocity.y, 0)
		await physics_frame
	for f in all:
		f.knock_down(2.4)
	await _frames(3)
	var hung: Array = all.map(func(f) -> Vector3: return f.global_position)
	var slid := [0.0, 0.0, 0.0, 0.0]
	await _run(player, Vector3(1, 0, -1), 1.5, RUN, func(_i: int) -> void:
		for k in 4:
			slid[all[k].mover.lane] = maxf(slid[all[k].mover.lane], all[k].global_position.distance_to(hung[k])))
	_check("tapeworm: knocked down it hangs still as you run off, also the ones that aren't right on your way", all.all(func(f) -> bool: return f.is_down()) and slid.max() < 0.1 and all[0].global_position.distance_to(player.global_position) > 15.0, slid)

	# On a ramp, up and down (1 up for every 2 along).
	var slope := atan(0.5)
	var ramp := _test_box(HERE + Vector3(0, 20.0 * sin(slope) - 0.5 * cos(slope), -0.5 * sin(slope) - 20.0 * cos(slope)), Vector3(30, 1, 40))
	ramp.rotation.x = slope
	await _frames(2)
	got = {}
	got["up"] = await _stand_with_four(player, all, HERE + Vector3(0, 0, 14), Vector3.FORWARD, 1.9)
	got["up"]["in it"] = all.map(func(f) -> float: return snappedf(f.global_position.y - HERE.y + (f.global_position.z - HERE.z) * 0.5, 0.01)).min()
	got["down"] = await _stand_with_four(player, all, HERE + Vector3(0, 17, -34), Vector3.BACK, 1.1)
	got["down"]["in it"] = all.map(func(f) -> float: return snappedf(f.global_position.y - HERE.y + (f.global_position.z - HERE.z) * 0.5, 0.01)).min()
	_check("tapeworm: you stand on a ramp: all four round you, near enough to bite, none in the ramp", got.values().all(func(g) -> bool: return g.you.y > 3.0 and g.furthest < 3.0 and g.nearest > 2.3 and g.apart > 1.9 and g["in it"] > -0.2), got)
	ramp.queue_free()

	# A passage just 2.8 m wide, a wall at its end: they fly over each other, and hang over you.
	var walls := [_test_box(HERE + Vector3(-1.9, 10, 20), Vector3(1, 20, 80)), _test_box(HERE + Vector3(1.9, 10, 20), Vector3(1, 20, 80)), _test_box(HERE + Vector3(0, 10, -20.5), Vector3(2.8, 20, 1))]
	var runs := {"apart": INF, "in a wall": 0, "highest": 0.0}
	got = await _stand_with_four(player, all, HERE + Vector3(0, 0, 58), Vector3.FORWARD, 3.0, func(i: int) -> void:
		if i < 120:
			return
		runs.apart = minf(runs.apart, _places(player, all).apart)
		for f in all:
			runs.highest = maxf(runs.highest, f.global_position.y - HERE.y)
			for p: Vector3 in Array(f.get_node("Body/Rig")._p).slice(0, 20):
				runs["in a wall"] += int(absf(p.x - HERE.x) > 1.4))
	_check("tapeworm: four after you through a narrow passage: over each other, none in a wall or in another's place", runs.apart > 1.8 and runs["in a wall"] == 0 and runs.highest > 6.0, runs)
	got["lost"] = []
	player.invulnerable = false
	for f in all:
		player.health = player.max_health
		_does(f, &"bite")
		await _until(func() -> bool: return player.health < player.max_health, 90)
		got["lost"].append(snappedf(player.max_health - player.health, 0.1))
	player.invulnerable = true
	_check("tapeworm: you stand there: all four over you and behind you, each in a place of its own, and each can bite you from there", got.furthest < 3.0 and got.nearest > 2.3 and got.apart > 1.7 and got["lost"].min() > 15.0, got)
	# You jumped on the spot, so your last metres are straight down: in there, and with a wall close by on one side only.
	var jumped := {"in the passage": await _stand_after_a_jump(player, all, HERE + Vector3(0, 0, 30))}
	walls.append(_test_box(HERE + Vector3(-1.4, 10, 130), Vector3(1, 20, 60)))
	jumped["beside a wall"] = await _stand_after_a_jump(player, all, HERE + Vector3(0, 0, 130))
	walls.append(_test_box(HERE + Vector3(0.4, 10, 99.5), Vector3(4.6, 20, 1)))
	jumped["in a corner"] = await _stand_after_a_jump(player, all, HERE + Vector3(0, 0, 112))
	_check("tapeworm: the same after a jump on the spot: one right over you, none of the others in its place", jumped.values().all(func(g) -> bool: return g.jumped > 4.0 and g.apart > 1.25 and g.nearest > 2.3 and g.furthest < 3.0 and g["on your way"] == 4), jumped)
	# With the wall at its end right before you, and then a low roof as well.
	got = {"wall": await _stand_with_four(player, all, HERE + Vector3(0, 0, 20), Vector3.FORWARD, 2.8)}
	walls.append(_test_box(HERE + Vector3(0, 4, 20), Vector3(2.8, 1, 80)))
	got["wall and roof"] = await _stand_with_four(player, all, HERE + Vector3(0, 0, 20), Vector3.FORWARD, 2.8)
	got["highest"] = all.map(func(f) -> float: return Array(f.get_node("Body/Rig")._p).map(func(p: Vector3) -> float: return p.y - HERE.y).max()).max()
	_check("tapeworm: at its end, and under a low roof: none in the wall or the roof, none in your face", got["wall"].you.z < -18.5 and got["wall"].apart > 1.0 and got["wall"].nearest > 2.3 and got["wall and roof"].nearest > 2.3 and got["wall and roof"].furthest < 3.0 and got["wall and roof"].apart > 0.5 and got["wall and roof"]["on your way"] == 4 and got["highest"] < 3.4
		and all.all(func(f) -> bool: return f.global_position.z - HERE.z > -19.5), got)
	for w in walls:
		w.queue_free()

	# Along a wall and under a ledge, 4 m high: they go up over each other as far as there's room, with all of their body.
	walls = [_test_box(HERE + Vector3(1.0, 10, 0), Vector3(1, 20, 160)), _test_box(HERE + Vector3(-2.0, 4.5, -10), Vector3(6, 1, 60))]
	runs = {"highest feet": 0.0, "highest": 0.0, "apart": INF}
	got = await _stand_with_four(player, all, HERE + Vector3(0, 0, 60), Vector3.FORWARD, 5.0, func(i: int) -> void:
		if i < 200:
			return
		runs.apart = minf(runs.apart, _places(player, all).apart)
		for f in all:
			if f.global_position.z - HERE.z < 14.0:
				runs["highest feet"] = maxf(runs["highest feet"], f.global_position.y - HERE.y)
			for p: Vector3 in f.get_node("Body/Rig")._p:
				if p.z - HERE.z < 14.0:
					runs.highest = maxf(runs.highest, p.y - HERE.y))
	_check("tapeworm: under a ledge beside a wall: one over the other, and all of their bodies under it", runs["highest feet"] > 1.2 and runs.highest < 3.9 and runs.highest > 2.5 and runs.apart > 0.6 and got.furthest < 3.0 and got.nearest > 2.3 and got.apart > 1.2, [runs, got])
	for w in walls:
		w.queue_free()
	for f in all:
		f.queue_free()
	player.invulnerable = false
	await _over(player)


## The same places (_places) after you ran a little and then jumped 5 m straight up and down.
func _stand_after_a_jump(player, all: Array, at: Vector3) -> Dictionary:
	_put(player, at)
	await _run(player, Vector3.FORWARD, 0.8)
	var from: Vector3 = player.global_position
	var high := 0.0
	for i in 210:
		var t := i / 60.0
		player.velocity = Vector3.ZERO
		if t < 1.0:   # (up for half a second, down for half a second)
			player.global_position = Vector3(from.x, from.y + 5.0 * (1.0 - pow(2.0 * t - 1.0, 2.0)), from.z)
		high = maxf(high, player.global_position.y - from.y)
		await physics_frame
	var its := _places(player, all)
	its["jumped"] = high
	its["on your way"] = all.filter(func(f) -> bool: return f.mover.on_your_way).size()
	return its


# One cut of a blade there, straight across.
func _slashed(f, at: Vector3) -> void:
	var blow := Strike.new()
	blow.cut = BladeCut.make(at, Vector3.UP, Vector3.RIGHT, Color.WHITE)
	_combat().strike(f, &"sword", 10.0, at, blow)


# It after you, all of it stretched out along your way.
func _stretched(player, health := 40.0):
	_put(player, HERE + Vector3(0, 0, 70))
	var f = await _meet(player, IT, 8.0, false, {"max_health": health})
	await _run(player, Vector3.FORWARD, 5.0)
	return f


# One that a friend's game runs, and that same one there: what goes over the line goes from the one to the other here.
func _is_cut_by_a_friend(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 70))
	player.invulnerable = true
	var strings: GDScript = load("res://scripts/enemies/fighter/fighter_strings.gd")
	var there = await _stretched(player)
	var here = await _stretched(player)
	var told: Array = []
	strings.put_on(here, func() -> Array: return [], func() -> Node3D: return player, func(h, r) -> void: told.append([h, r]))
	await _frames(3)
	var rig_here = here.get_node("Body/Rig")
	var rig_there = there.get_node("Body/Rig")
	_slashed(here, rig_here.head_at().lerp(rig_here._p[30], 1.0))
	await _hitstop_over()
	var cut_here: int = rig_here.segments()
	var before: int = rig_there.segments()
	var h: HitInfo = told[0][0]
	strings.lands(there, strings.unpack(there, bytes_to_var(var_to_bytes(strings.pack(here, h))), player), told[0][1].damage, told[0][1].killed)
	await _frames(2)
	_check("tapeworm: you cut a friend's in two: at once on your screen, and theirs in the same place", told.size() == 1 and before == 57 and cut_here < 40 and absi(rig_there.segments() - cut_here) <= 2 and not there.health.is_dead
		and absf(there.health.health - here.health.health) < 0.5, [before, cut_here, rig_there.segments(), there.health.health, here.health.health])
	# It bites, and you cut it on your screen: there its bite is over too, as it would be if they had cut it.
	await _until(func() -> bool: return there.situation == &"fight", 120)
	var struck := [0]
	there.struck.connect(func(_h) -> void: struck[0] += 1)
	there.place_at(player.global_position + Vector3(0, 0, 3.0))
	await _frames(2)
	var began := _does(there, &"bite")
	await _until(func() -> bool: return there.stage == 1, 30)   # (Fighter.Stage.TELL)
	var bites: bool = there.move != null
	var was: int = rig_there.segments()
	told.clear()
	_slashed(here, rig_here._p[rig_here.segments() - 4])
	await _hitstop_over()
	h = told[0][0]
	strings.lands(there, strings.unpack(there, bytes_to_var(var_to_bytes(strings.pack(here, h))), player), told[0][1].damage, told[0][1].killed)
	var over: bool = there.move == null and there.situation == &"flinch"
	await _frames(50)
	_check("tapeworm: a friend cuts it as it bites you: it flinches and its bite is over", began and bites and rig_there.segments() < was and over and struck[0] == 0, [began, bites, was, rig_there.segments(), over, struck[0]])
	# Cut there, it's cut here: its mover says how long it still is.
	_slashed(there, rig_there._p[23])
	await _hitstop_over()
	here.mover.shows(bytes_to_var(var_to_bytes(there.mover.tells())))
	await _frames(2)
	_check("tapeworm: a friend cuts theirs: it's as short on your screen", rig_there.segments() < 26 and rig_here.segments() == rig_there.segments() and not here.health.is_dead, [rig_there.segments(), rig_here.segments()])
	here.queue_free()
	there.queue_free()
	await _over(player)


# A Scapegoat near it takes what you do to it: a hit is what it was, not the piece of the worm it would have cost.
func _covered(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 70))
	player.invulnerable = true
	var f = await _stretched(player)
	var rig = f.get_node("Body/Rig")
	var goat = await _meet(player, "res://scenes/enemies/scapegoat.tscn", 12.0, false, {"max_health": 5000.0})
	goat.brain_on = false
	var lost := func(doing: Callable) -> Array:
		var was := [goat.health.health, f.health.health]
		doing.call()
		await _hitstop_over()
		return [snappedf(was[0] - goat.health.health, 0.01), snappedf(was[1] - f.health.health, 0.01), rig.segments()]
	var got := {"asked": await lost.call(func() -> void: f._is_covered())}
	got["a slash behind its head"] = await lost.call(func() -> void: _slashed(f, rig._p[9]))
	got["a slash in its middle"] = await lost.call(func() -> void: _slashed(f, rig._p[30]))
	for i in 3:
		got["a shot at its body, %d" % i] = await lost.call(func() -> void: _combat().strike(f, &"shot", 10.0, rig._p[40].lerp(rig._p[41], 0.5)))
	_check("tapeworm: a goat near it: each slash and shot costs the goat what it cost any other enemy, and the worm nothing", got.keys().all(func(k: String) -> bool: return got[k] == [0.0 if k == "asked" else 10.0, 0.0, 57]), got)
	# The goat too far off: your hits are the worm's own again, and those before left no wound on it.
	goat.place_at(f.global_position + Vector3(0, 0.1, -60))
	await _frames(2)
	got = {"a shot": await lost.call(func() -> void: _combat().strike(f, &"shot", 10.0, rig._p[40].lerp(rig._p[41], 0.5)))}
	got["a slash"] = await lost.call(func() -> void: _slashed(f, rig._p[30]))
	_check("tapeworm: the goat too far off: one shot doesn't cut it, a slash does", Fighter.bears.is_valid() and got["a shot"][0] == 0.0 and got["a shot"][1] > 0.0 and got["a shot"][2] == 57 and got["a slash"][0] == 0.0 and got["a slash"][1] > 5.0 and got["a slash"][2] < 35, got)
	goat.queue_free()
	f.queue_free()
	player.invulnerable = false
	await _over(player)


func _is_cut(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 70))
	player.invulnerable = true
	var bodies: Script = load("res://scripts/fx/dead/dead_bodies.gd")
	var f = await _stretched(player)
	var rig = f.get_node("Body/Rig")
	var length: float = rig.length()

	# Your own sword, running across it.
	var place := 34
	var mid: Vector3 = rig._p[place]
	player.global_position = Vector3(mid.x - 4.5, HERE.y, mid.z - 4.0)
	var parts: int = f.parts.size()
	var before: int = bodies.all.size()
	await _run(player, Vector3.RIGHT, 0.7, RUN, func(i: int) -> void:
		if i == 4:
			player.sword.slash())
	await _hitstop_over()
	_check("tapeworm: running across it with your sword cuts it through", rig._n < 57 and rig._n > 8 and bodies.all.size() == before + 1, [rig._n, bodies.all.size() - before])
	var left: float = rig.length()
	var share: float = f.health.health / f.health.max_health
	_check("tapeworm: what it loses of its length it loses of its health", absf(share - (left - rig.shortest) / (length - rig.shortest)) < 0.08 and f.parts.size() < parts, [snappedf(share, 0.01), snappedf(left, 0.1), f.parts.size(), parts])
	var b = bodies.all.back() if bodies.all.size() > before else null
	await _run(player, Vector3.RIGHT, 2.0)
	var ys: Array = b.pieces.map(func(p) -> float: return p.middle().y - HERE.y) if b != null and is_instance_valid(b) else [9.0]
	var gaps := 0.0
	if b != null and is_instance_valid(b):
		for i in b.pieces.size() - 1:
			gaps = maxf(gaps, b.pieces[i].middle().distance_to(b.pieces[i + 1].middle()))
	_check("tapeworm: the part cut off lies on the floor, whole, not through it", ys.max() < 1.0 and ys.min() > 0.0 and gaps < 1.3 and ys.size() == 57 - rig._n, [snappedf(ys.max(), 0.01), snappedf(ys.min(), 0.01), snappedf(gaps, 0.01), ys.size()])
	await _run(player, Vector3.RIGHT, 1.5)
	_check("tapeworm: the rest comes after you, shorter", not f.health.is_dead and f.mover.on_your_way and absf(rig.length() - left) < 0.01, [f.health.is_dead, f.mover.on_your_way])

	# Guns: the first shot only wounds the place, the second takes it off.
	var n: int = rig._n
	var hp: float = f.health.health
	var spot: int = n - 6
	_combat().strike(f, &"shot", 10.0, rig._p[spot].lerp(rig._p[spot + 1], 0.5))
	var after_one: int = rig._n
	var lost: float = hp - f.health.health
	_combat().strike(f, &"shot", 10.0, rig._p[spot].lerp(rig._p[spot + 1], 0.5))
	_check("tapeworm: one shot at its body does little, the second at the same place takes it off there", after_one == n and lost < 4.0 and lost > 0.0 and rig._n == spot, [n, after_one, lost, rig._n])

	# Right behind its head: too little is left.
	before = bodies.all.size()
	_slashed(f, rig._p[8].lerp(rig._p[9], 0.5))
	await _frames(20)
	_check("tapeworm: cut right behind its head it's dead, one body", f.health.is_dead and bodies.all.size() == before + 1, [f.health.is_dead, bodies.all.size() - before])
	await _frames(30)
	_check("tapeworm: nothing of it goes on by itself", not is_instance_valid(f) or not rig.is_physics_processing(), is_instance_valid(f))
	if is_instance_valid(f):
		f.queue_free()
	player.invulnerable = false
	await _over(player)


func _dies(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 70))
	player.invulnerable = true
	var out := {}
	for kind: StringName in [&"shot", &"sword", &"punch", &"explosion"]:
		root.get_node("Fx").clear()
		var f = await _stretched(player, 20.0)
		var rig = f.get_node("Body/Rig")
		var had: int = rig._n
		var bodies: Script = load("res://scripts/fx/dead/dead_bodies.gd")
		var before: int = bodies.all.size()
		f.health.health = 0.05
		_combat().strike(f, kind, 10.0, rig.head_at())
		await _until(func() -> bool: return bodies.all.size() > before, 60)
		var b = bodies.all.back() if bodies.all.size() > before else null
		var row := {"dead": f.health.is_dead, "body": b != null, "all of it": b != null and b.pieces.size() >= had}
		await _frames(100)
		row["on the floor"] = b != null and is_instance_valid(b) and b.pieces.all(func(p) -> bool: return p.middle().y > HERE.y - 0.05 and p.middle().y < HERE.y + 1.0)
		if kind == &"shot":
			var bits: int = await _shot_to_bits(player, b) if b != null else 0
			row["bursts"] = bits >= 3 and bits <= 12
		out[kind] = row
		if is_instance_valid(f):
			f.queue_free()
		await _frames(3)
	_check("tapeworm: a shot, a cut, a punch and a blast at its head kill it; its body stays, lies on the floor and bursts in the end", out.values().all(func(r) -> bool: return r.values().all(func(v) -> bool: return v)), out)
	player.invulnerable = false
	await _over(player)
