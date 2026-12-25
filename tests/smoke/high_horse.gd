extends "res://tests/helpers/comic_suite.gd"
## High Horse: ten metres up on planted feet, over you; a red hoof where you're about to be; a leg you cut through brings all of it down to you.

const IT := "res://scenes/enemies/high_horse.tscn"
const HALL := "res://scenes/enemies/rooms/pick_hall.tscn"

var _your_speed := 10.0


func sections() -> Array:
	return [
		section("high_horse", "High Horse walks after you on feet that never slide, and stands over you", func() -> void: await _walks(_p())).on_main(),
		section("high_horsestomp", "High Horse's hoof: where you're about to be, one leg after another, and what saves you", func() -> void: await _stomps(_p())).on_main(),
		section("high_horseleg", "Two cuts snap a leg of High Horse: it comes down, lies in reach, gets up on what it has left", func() -> void: await _legs(_p())).on_main(),
		section("high_horsedead", "High Horse dies by anything, and its body stays", func() -> void: await _dies(_p())).on_main(),
		section("high_horsehall", "High Horse in the hall: round the pillars, never stuck, never out of it", func() -> void: await _in_the_hall(_p())).on_main(),
		section("high_horseblocks", "High Horse on a block, at its edge, beside one, and you under a roof", func() -> void: await _on_blocks(_p())).on_main(),
		section("high_horsedown", "High Horse up on a block of the endless hall, you at its foot: it walks down to you", func() -> void: await _comes_down()).on_main(),
		section("high_horseramps", "High Horse on the floor and the ramps of the endless hall: how far a leg gets to you, where its hooves go", func() -> void: await _on_ramps()).on_main(),
		section("high_horsegates", "High Horse and the low gates of the endless hall: round them, never through the stone, and it still gets to you", func() -> void: await _round_gates()).on_main(),
		section("high_horsefriend", "A High Horse a friend's game runs: its broken legs and its stomps are the same on your screen", func() -> void: await _with_a_friend(_p())).on_main(),
	]


func _rig(f):
	return f.get_node("Body/Rig")


# You hold the key and look `way`: you really go that fast (your run speed is RUN until _stop).
func _go(player, way: Vector3) -> void:
	player.run_speed = RUN
	player.rotation.y = atan2(-way.x, -way.z)
	Input.action_press("move_forward")


func _stop(player) -> void:
	Input.action_release("move_forward")
	player.run_speed = _your_speed


func _pace(player) -> float:
	return Vector2(player.get_real_velocity().x, player.get_real_velocity().z).length()


# How far the hooves that stand moved since the last tick, how many stand, how far its trunk is from you over the floor.
func _watch(player, f, seen: Dictionary) -> void:
	var rig = _rig(f)
	var stand := 0
	for l in rig.legs:
		var stands: bool = l.gone >= 1.0 and l != rig.raised and not l.broken
		var at: Vector3 = l.hoof.global_position
		if stands:
			stand += 1
			if seen.has(l.name) and rig.stomps == seen["stomps"]:
				seen["slid"] = maxf(seen["slid"], at.distance_to(seen[l.name]))
			seen[l.name] = at
			seen["off"] = maxf(seen["off"], absf(at.y - rig.SOLE - l.at.y) + Vector2(at.x - l.at.x, at.z - l.at.z).length())
		else:
			seen.erase(l.name)
	seen["stomps"] = rig.stomps
	seen["fewest"] = mini(seen["fewest"], stand)
	var d: Vector3 = rig.chest.global_position - player.global_position
	seen["near"].append(Vector2(d.x, d.z).length())
	seen["high"].append(rig.chest.global_position.y - f.global_position.y)


func _seen_new() -> Dictionary:
	return {"slid": 0.0, "off": 0.0, "stomps": 0, "fewest": 4, "near": [], "high": []}


func _walks(player) -> void:
	_your_speed = player.run_speed
	await _start(player)
	player.invulnerable = true
	var f = await _meet(player, IT, 40.0)
	var seen := _seen_new()
	var t := 0
	while t < 600 and (seen["near"].is_empty() or seen["near"].back() > 2.0):
		await physics_frame
		_watch(player, f, seen)
		t += 1
	_check_all("high_horse: it walks to you from forty metres and stands over you", {"there": seen["near"].back() <= 2.0, "soon": t < 420, "high up": seen["high"].min() > 7.5 and seen["high"].max() < 11.5},
		{"seconds": t / 60.0, "low": seen["high"].min(), "high": seen["high"].max()})
	_check_all("high_horse: a foot that stands never slides, and it always stands on two at least", {"never": seen["slid"] < 0.03, "on its spot": seen["off"] < 0.05, "two": seen["fewest"] >= 2}, seen.duplicate().merged({"near": 0, "high": 0}, true))

	# You run rings and turns at your own speed: it stays near enough to get at you, most of the time.
	seen = _seen_new()
	for m in f.moves:
		f.blocked.erase(m.id)
	var a := 0.0
	var pace := 0.0
	for i in 60 * 9:
		a += (1.1 if i % 240 < 120 else -0.7) / 60.0
		_go(player, Vector3(sin(a), 0, cos(a)))
		await physics_frame
		_watch(player, f, seen)
		pace += _pace(player) / (60.0 * 9.0)
	_stop(player)
	var in_reach: float = seen["near"].filter(func(d: float) -> bool: return d < 11.0).size() / float(seen["near"].size())
	_check_all("high_horse: you run in curves at full speed: it stays over you, stomping", {"at your speed": pace > RUN * 0.95, "near": in_reach > 0.75, "stomps": _rig(f).stomps >= 6, "no foot slides": seen["slid"] < 0.03},
		{"pace": pace, "in reach": in_reach, "furthest": seen["near"].max(), "stomps": _rig(f).stomps, "slid": seen["slid"], "fewest": seen["fewest"]})

	# Straight on, you get away from it.
	var from: float = seen["near"].back()
	_go(player, Vector3.FORWARD)
	for i in 240:
		await physics_frame
		_watch(player, f, seen)
	_stop(player)
	_check("high_horse: straight on at full speed you slowly get away from it", seen["near"].back() > from + 1.5 and seen["near"].back() < 40.0, [from, seen["near"].back()])
	_go(player, Vector3.FORWARD)
	Input.action_press("dash")
	await _frames(12)
	Input.action_release("dash")
	_stop(player)
	await _frames(2)
	_watch(player, f, seen)
	_check("high_horse: a dash gets you out from under it", seen["near"].back() > seen["near"][-2] + 5.0, [seen["near"][-2], seen["near"].back()])
	f.queue_free()
	player.invulnerable = false
	await _over(player)


# It does its stomp while you run `way`; `doing` is called every tick with the seconds until the hoof lands. What you lost.
func _stomped_on(player, f, way: Vector3, doing := Callable()) -> float:
	player.health = player.max_health
	_put(player, f.global_position - way * 6.0 + Vector3.UP * 0.05)
	_go(player, way)
	await _frames(8)
	var before: int = _rig(f).stomps
	if not _does(f, &"stomp"):
		_stop(player)
		return -1.0
	var t := 0
	while t < 90 and (_rig(f).stomps == before or f.stage == 2):
		if doing.is_valid():
			doing.call(f.falls_in())
		await physics_frame
		t += 1
	_stop(player)
	await _hitstop_over()
	await _until(func() -> bool: return f.move == null, 90)
	return player.max_health - player.health if _rig(f).stomps > before else -1.0


func _stomps(player) -> void:
	_your_speed = player.run_speed
	await _start(player)
	var f = await _meet(player, IT, 8.0, false, {"walk_speed": 0.0, "keeps_up": 0.0})
	await _frames(30)
	var got := {}
	got["straight"] = await _stomped_on(player, f, Vector3.FORWARD)
	got["another way"] = await _stomped_on(player, f, Vector3(0.7, 0, 0.7))
	got["guarding"] = await _stomped_on(player, f, Vector3.FORWARD, func(left: float) -> void: player.sword.force_guard = left < 0.4)
	player.sword.force_guard = false
	got["jumping"] = await _stomped_on(player, f, Vector3.RIGHT, func(left: float) -> void:
		if left < 0.25:
			Input.action_press("jump"))
	Input.action_release("jump")
	_check("high_horse: the hoof comes down on where you'll be, at full speed: running straight, guarding or jumping, it gets you", got.values().all(func(x: float) -> bool: return x > 20.0), got)
	got = {}
	got["turned"] = await _stomped_on(player, f, Vector3.FORWARD, func(left: float) -> void:
		if left < 0.24:
			_go(player, Vector3.RIGHT))
	got["stopped"] = await _stomped_on(player, f, Vector3.FORWARD, func(left: float) -> void:
		if left < 0.24:
			Input.action_release("move_forward"))
	got["dashed"] = await _stomped_on(player, f, Vector3.FORWARD, func(left: float) -> void:
		if left < 0.18:
			Input.action_press("dash"))
	Input.action_release("dash")
	_check("high_horse: turning, stopping or a dash as it comes down saves you", got.values().all(func(x: float) -> bool: return x == 0.0), got)
	_check("high_horse: it's red: only a dodge", f.def.moves[0].hits[0].flags == 6, f.def.moves[0].hits[0].flags)
	f.queue_free()

	# You stay under it: one leg after another, no rest.
	_put(player, HERE)
	player.invulnerable = true
	f = await _meet(player, IT, 5.0, true)
	await _frames(60)
	var used: Array[String] = []
	var held: Array[float] = []
	var rig = _rig(f)
	var last := [null, 0]
	for i in 360:
		await physics_frame
		if rig._last != null and rig.stomps != last[1]:
			used.append(rig._last.name)
			last = [rig._last, rig.stomps]
			held.append(0.0)
		elif not held.is_empty() and last[0].gone >= 1.0 and last[0] != rig.raised:
			held[-1] += 1 / 60.0
	var twice := range(1, used.size()).filter(func(i: int) -> bool: return used[i] == used[i - 1]).size()
	_check_all("high_horse: under it there's no rest: six seconds, one leg after another", {"often": used.size() >= 5 and used.size() <= 8, "never one twice": twice == 0, "the hoof stays": held.slice(0, -2).min() > 0.8}, {"legs": used, "stood": held})
	f.queue_free()

	# You close behind a cover: its hoof comes down beside you over that, and stands there as long.
	await _start(player)
	var cover = _test_box(HERE + Vector3(0, 1.25, -1.9), Vector3(12, 2.5, 2))
	f = await _meet(player, IT, 7.0, false, {"walk_speed": 0.0, "keeps_up": 0.0})
	await _frames(40)
	rig = _rig(f)
	var before: int = rig.stomps
	_does(f, &"stomp")
	await _until(func() -> bool: return rig.stomps > before, 120)
	var l = rig._last
	var stood := 0
	var crossed := false
	while l != null and l.gone >= 1.0 and l != rig.raised and stood < 200:
		crossed = crossed or l.caught
		await physics_frame
		stood += 1
	_check("high_horse: you behind a cover: the hoof that came over it stays down as long, for you to cut", rig.stomps > before and crossed and stood > rig.hoof_stays * 60.0 * 0.8, [rig.stomps - before, crossed, stood / 60.0])
	cover.queue_free()
	f.queue_free()
	player.invulnerable = false
	await _over(player)


func _cut_leg(f, l) -> int:
	var cuts := 0
	while cuts < 6 and not l.broken:
		_combat().strike(f, &"sword", 10.0, l.bones[4].global_transform * Vector3(0, -1.2, 0))
		cuts += 1
		await _frames(3)
		await _hitstop_over()
	return cuts


func _legs(player) -> void:
	_your_speed = player.run_speed
	await _start(player)
	var f = await _meet(player, IT, 4.0, false, {"max_health": 5000.0})
	await _frames(60)
	var rig = _rig(f)
	var stood := [rig.chest.global_position.y - f.global_position.y]
	var up_there: float = f.health.health
	_combat().strike(f, &"sword", 10.0, rig.chest.global_position)
	up_there -= f.health.health
	var fell: Array[float] = []
	var lay: Array[float] = []
	for n in 3:
		var l = rig.legs.filter(func(x) -> bool: return not x.broken)[0]
		_put(player, f.global_position + Vector3(0, 0.05, 0.5))   # (right under it)
		player.health = player.max_health
		await _frames(2)
		var cuts: int = await _cut_leg(f, l)
		var t := 0
		while t < 180 and not rig.lies():
			await physics_frame
			t += 1
		fell.append(t / 60.0)
		var low: float = rig.chest.global_position.y - f.global_position.y
		await _frames(30)
		var beside: Vector3 = rig.chest.global_position - player.global_position
		var hp: float = f.health.health
		_combat().strike(f, &"sword", 10.0, rig.chest.global_position)
		var takes: float = hp - f.health.health
		_check_all("high_horse: leg %d: two cuts and it snaps, and all of it comes down without hurting you" % (n + 1), {"two cuts": cuts == 2, "down": f.is_down() and low < 1.6, "time to get out": fell[n] > 0.4 and fell[n] < 1.2, "not hurt": player.health >= player.max_health,
			"every hit counts": takes >= 9.9 and up_there < 6.0, "head in reach": rig.head.global_position.y - f.global_position.y < 2.0, "beside you": Vector2(beside.x, beside.z).length() > 1.8}, {"beside": beside, "cuts": cuts, "chest": low, "fell": fell[n], "lost": player.max_health - player.health, "takes": takes, "up there": up_there, "head": rig.head.global_position.y - f.global_position.y})
		await _hitstop_over()
		t = 0
		while t < 480 and rig.lies():
			await physics_frame
			t += 1
		lay.append(t / 60.0)
		if n < 2:
			await _until(func() -> bool: return rig._lying <= 0.0, 200)
			await _frames(60)
			stood.append(rig.chest.global_position.y - f.global_position.y)
	_check_all("high_horse: it lies there about four seconds, gets up lower each time, and stays down with its third leg gone",
		{"four seconds": lay[0] > 3.0 and lay[0] < 5.0 and lay[1] > 3.0 and lay[1] < 5.0, "lower": stood[0] > stood[1] + 0.6 and stood[1] > stood[2] + 0.6, "up again": stood[2] > 5.0, "stays down": lay[2] >= 8.0 and f.is_down()}, {"lay": lay, "stood": stood})
	f.queue_free()

	# Lame on two legs it still stomps.
	_put(player, HERE)
	f = await _meet(player, IT, 5.0, true, {"max_health": 5000.0})
	rig = _rig(f)
	for i: int in [0, 3]:
		await _cut_leg(f, rig.legs[i])
		f.get_up()
		await _until(func() -> bool: return rig._lying <= 0.0 and not f.is_down(), 300)
	var before: int = rig.stomps
	player.health = player.max_health
	await _until(func() -> bool: return player.health < player.max_health, 360)
	await _frames(12)
	_check("high_horse: on two legs it still puts a hoof on you", rig.broken() == 2 and rig.stomps > before and player.health < player.max_health, [rig.broken(), rig.stomps - before, player.max_health - player.health])

	# It walks away over you, you run through its legs: nothing holds you.
	player.invulnerable = true
	var from: Vector3 = f.global_position + Vector3(0, 0.05, 12)
	_put(player, from)
	await _hitstop_over()
	var slowest := INF
	_go(player, Vector3.FORWARD)
	for i in 100:
		await physics_frame
		if i > 6:
			slowest = minf(slowest, _pace(player))
	_stop(player)
	_check("high_horse: you run right through its legs, never held up", slowest > RUN * 0.95 and player.global_position.distance_to(from) > 21.0, [slowest, player.global_position.distance_to(from)])
	f.queue_free()
	player.invulnerable = false
	await _over(player)


func _dies(player) -> void:
	await _start(player)
	player.invulnerable = true
	var how := {}
	var b
	for kind: StringName in [&"shot", &"sword", &"punch", &"explosion"]:
		var f = await _meet(player, IT, 9.0)
		await _frames(20)
		b = await _body_of(player, f, kind)
		how[kind] = b.pieces.size() if b != null else 0
		await _frames(70)
		var still: bool = is_instance_valid(b) and not b.is_queued_for_deletion()
		if not still or how[kind] < 12:
			how["%s: what is left" % kind] = still
		if kind != &"explosion" and still:
			b.queue_free()
	_check("high_horse: a shot, a cut, a punch and an explosion all kill it, and its body stays", how.size() == 4, how)
	var low: float = b.pieces.map(func(p) -> float: return p.middle().y - HERE.y).max() if is_instance_valid(b) else 99.0
	var bits: int = await _shot_to_bits(player, b, 24) if is_instance_valid(b) else 0
	_check("high_horse: it lies on the floor, and bursts in the end", low < 5.0 and bits >= 3 and bits <= 16, [low, bits])
	await _frames(10)
	var rest := root.find_children("*HighHorse*", "", true, false).size()
	_check("high_horse: nothing of it is left", rest == 0, rest)
	player.invulnerable = false
	await _over(player)


func _in_the_hall(player) -> void:
	await _start(player)
	player.invulnerable = true
	var hall = load(HALL).instantiate()
	hall.position = HERE + Vector3(0, 60, 0)
	root.get_node("Main").add_child(hall)
	await _frames(20)
	var mid: Vector3 = hall.global_position
	_put(player, mid + Vector3(0, 1.2, 30))
	var f = await _meet(player, IT, 30.0, true)
	var out := 0
	var clip := 0
	var got: Array[float] = []
	for spot: Vector3 in [Vector3(-46, 5.2, 0), Vector3(40, 0.2, 40), Vector3(-10, 3.2, -36), Vector3(24, 0.2, 24), Vector3(0, 1.2, 0)]:
		_put(player, mid + spot)
		var t := 0
		var before: int = _rig(f).stomps
		while t < 1200 and _rig(f).stomps < before + 2:
			await physics_frame
			t += 1
			var p: Vector3 = _rig(f).chest.global_position - mid
			out += int(absf(p.x) > 52.0 or absf(p.z) > 52.0 or p.y < -1.0)
			for l in _rig(f).legs:
				var q: Vector3 = l.at - mid
				clip += int(absf(q.x) > 52.1 or absf(q.z) > 52.1 or q.y < -0.3)
		got.append(t / 60.0)
	_check_all("high_horse: in the hall it gets to you wherever you are, and never out of it", {"everywhere": got.max() < 19.9, "inside": out == 0, "its hooves too": clip == 0}, {"seconds": got, "out": out, "hooves": clip})
	f.queue_free()
	hall.queue_free()
	await _frames(5)
	player.invulnerable = false
	await _over(player)


# ---------------------------------------------------------------- on blocks

func _in_a_wall(f, at: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at
	q.collision_mask = Layers.SOLID
	return f.get_world_3d().direct_space_state.intersect_point(q, 8).any(func(h: Dictionary) -> bool: return not h.collider is CharacterBody3D)


# One second of it: hooves with nothing under them, hooves off their legs, steps, its trunk or its head in a wall (how many times).
func _a_second_of(f) -> Dictionary:
	var rig = _rig(f)
	var space = f.get_world_3d().direct_space_state
	var seen := {"on nothing": 0, "off its leg": 0, "steps": 0, "in a wall": 0}
	for i in 60:
		var stood: Array = rig.legs.map(func(l) -> bool: return l.gone >= 1.0)
		await physics_frame
		for n in 4:
			var l = rig.legs[n]
			seen["steps"] += int(stood[n] and l.gone < 1.0)
			seen["on nothing"] += int(l.gone >= 1.0 and not LevelRay.blocked(f, space, l.at + Vector3.UP * 0.3, l.at + Vector3.DOWN * 0.4))
			seen["off its leg"] += int((l.bones[4].global_transform * Vector3(0, -2.1, 0)).distance_to(l.hoof.global_position) > 0.3)
		for n in [rig.chest, rig.hips, rig.head]:
			seen["in a wall"] += int(_in_a_wall(f, n.global_position))
	return seen


func _on_blocks(player) -> void:
	await _start(player)
	player.invulnerable = true
	var boxes := [_test_box(HERE + Vector3(40, 5, 0), Vector3(16, 10, 16)), _test_box(HERE + Vector3(-40, 2.25, 0), Vector3(16, 4.5, 16)), _test_box(HERE + Vector3(0, 10, 40), Vector3(16, 20, 16))]
	await _frames(2)
	var stands := {}
	var lies := {}
	for one: Array in [["at the edge of a high block", Vector3(33, 10, 7), Vector3(37, 10, 3)], ["at the edge of a low one", Vector3(-33, 4.5, 0), Vector3(-37, 4.5, 0)], ["its middle over the edge", Vector3(-31.4, 4.5, 0), Vector3(-37, 4.5, 0)], ["beside a tall one", Vector3(0, 0, 30.8), Vector3(0, 0, 26.5)]]:
		_put(player, HERE + one[2] + Vector3.UP * 0.05)
		var f = _spawn_fighter(HERE + one[1], {"walk_speed": 0.0, "keeps_up": 0.0}, IT)
		f.target = player
		f.brain_on = true
		f.notice()
		for m in f.moves:
			f.blocked[m.id] = true
		await _frames(180)   # (it turns to you, steps off the wall, and finds its footing)
		stands[one[0]] = await _a_second_of(f)
		f.knock_down(4.0)
		await _until(func() -> bool: return _rig(f).lies(), 120)
		await _frames(40)
		lies[one[0]] = await _a_second_of(f)
		var trunk: Vector3 = _rig(f).chest.global_position
		lies[one[0]]["over the edge"] = int(not LevelRay.blocked(f, f.get_world_3d().direct_space_state, trunk, trunk + Vector3.DOWN * 2.0)) if _rig(f).lies() else 99
		f.queue_free()
		await _frames(2)
	var fine := func(seen: Dictionary) -> bool: return seen.values().all(func(n: int) -> bool: return n == 0)
	_check_all("high_horse: beside a block and at its edge it stands still, every hoof on something and on its leg, nothing of it in the wall", _each(stands, fine), stands)
	_check_all("high_horse: down there it lies where you can get at it: not in the wall, not out over the edge", _each(lies, fine), lies)
	for b in boxes:
		b.queue_free()
	await _head_round_a_pillar(player)
	await _under_a_roof(player)
	await _through_and_up(player)
	player.invulnerable = false
	await _over(player)


# A way between two walls as narrow as its paths allow, at its walk: it gets through. And up a ramp of 1 in 2 it runs as fast as on the floor.
func _through_and_up(player) -> void:
	var got := {}
	for wide: float in [3.8, 4.4, 5.0]:
		var walls := [_test_box(HERE + Vector3(10 + wide * 0.5, 8, -20), Vector3(20, 16, 4)), _test_box(HERE + Vector3(-10 - wide * 0.5, 8, -20), Vector3(20, 16, 4))]
		_put(player, HERE + Vector3(0, 0.05, -45))
		var f = _spawn_fighter(HERE + Vector3(0, 0.1, 0), {"walk_speed": 9.0, "keeps_up": 0.0}, IT)
		f.target = player
		f.brain_on = true
		f.notice()
		for m in f.moves:
			f.blocked[m.id] = true
		var t := 0
		while f.global_position.z > HERE.z - 26.0 and t < 900:
			await physics_frame
			t += 1
		got[wide] = t / 60.0
		f.queue_free()
		for w in walls:
			w.queue_free()
		await _frames(2)
	_check("high_horse: a way between two walls it only just fits through: slower, but it gets through", got.values().all(func(s: float) -> bool: return s < 6.0), got)
	var ramp = _test_box(HERE + Vector3(0, 0, 0), Vector3(12, 1, 60))
	ramp.rotation.x = atan(0.5)
	ramp.global_position = HERE + Vector3(0, 12.0, -30)
	await _frames(3)
	_put(player, HERE + Vector3(0, 26, -56))
	var f = _spawn_fighter(HERE + Vector3(0, 4.5, -14), {"walk_speed": 14.0, "keeps_up": 0.0}, IT)
	f.target = player
	f.brain_on = true
	f.notice()
	for m in f.moves:
		f.blocked[m.id] = true
	var fastest := 0.0
	for i in 120:
		await physics_frame
		fastest = maxf(fastest, Vector2(f.velocity.x, f.velocity.z).length() if f.is_on_floor() else 0.0)
	_check("high_horse: a ramp isn't a wall to it: up it at full speed", fastest > 13.0 and f.global_position.y > HERE.y + 8.0, [fastest, f.global_position - HERE])
	f.queue_free()
	ramp.queue_free()


func _each(of: Dictionary, asks: Callable) -> Dictionary:
	var out := {}
	for k in of:
		out[k] = asks.call(of[k])
	return out


# It stands, you're on its one side, then on its other, a pillar right before its neck: its head swings over to you round that, not through it.
func _head_round_a_pillar(player) -> void:
	_put(player, HERE + Vector3(-9, 0.1, -9))
	var f = _spawn_fighter(HERE, {"walk_speed": 0.0, "keeps_up": 0.0}, IT)
	f.target = player
	f.brain_on = true
	f.notice()
	for m in f.moves:
		f.blocked[m.id] = true
	await _frames(60)
	f.brain_on = false
	f.velocity = Vector3.ZERO
	f.rotation.y = 0.0
	await _frames(120)
	var rig = _rig(f)
	var sides := []
	for side: float in [-1.0, 1.0]:   # (where its head is with you there)
		_put(player, HERE + Vector3(side * 9.0, 0.1, -9))
		await _frames(120)
		sides.append(rig.head.global_position)
	var pillar = _test_box((sides[0] + sides[1]) * 0.5, Vector3(0.8, 6, 0.8))
	await _frames(2)
	var seen := {"apart": snappedf(sides[0].distance_to(sides[1]), 0.1), "in it": 0, "furthest step": 0.0, "over there": false}
	for side: float in [-1.0, 1.0, -1.0]:
		_put(player, HERE + Vector3(side * 9.0, 0.1, -9))
		for i in 120:
			var was: Vector3 = rig.head.global_position
			await physics_frame
			seen["in it"] += int(_in_a_wall(f, rig.head.global_position))
			seen["furthest step"] = maxf(seen["furthest step"], snappedf(was.distance_to(rig.head.global_position), 0.01))
	seen["over there"] = rig.head.global_position.distance_to(sides[0]) < 0.8
	_check_all("high_horse: its head swings from one side to the other round a pillar, not through it, and never jumps", {"it swings": seen["apart"] > 2.0, "round it": seen["in it"] <= 3, "no jumps": seen["furthest step"] < 0.8, "it gets there": seen["over there"]}, seen)
	pillar.queue_free()
	f.queue_free()
	await _frames(2)


# A ledge four metres over you: the hoof comes down on it. The ledge gone, the same stomp gets you.
func _under_a_roof(player) -> void:
	var you := HERE + Vector3(0, 0.05, -20)
	_put(player, you)
	var roof = _test_box(HERE + Vector3(0, 4.75, -20), Vector3(10, 1.5, 10))
	var f = _spawn_fighter(HERE + Vector3(0, 0, -12), {"walk_speed": 0.0, "keeps_up": 0.0}, IT)
	f.target = player
	f.brain_on = true
	f.notice()
	for m in f.moves:
		f.blocked[m.id] = true
	await _frames(30)
	var got := {}
	for what: String in ["under it", "without it"]:
		if what == "without it":
			roof.queue_free()
			await _frames(3)
		player.invulnerable = false
		player.health = player.max_health
		var before: int = _rig(f).stomps
		_does(f, &"stomp")
		await _until(func() -> bool: return _rig(f).stomps > before, 120)
		await _frames(10)
		await _hitstop_over()
		var hoof: Vector3 = _rig(f)._last.at - you if _rig(f).stomps > before else Vector3.INF
		got[what] = [player.max_health - player.health, snappedf(hoof.y, 0.1), snappedf(Vector2(hoof.x, hoof.z).length(), 0.1)]
		await _until(func() -> bool: return f.move == null, 90)
	_check_all("high_horse: a ledge over you keeps its hoof off: it comes down on top of that, right over you", {"not hurt": got["under it"][0] == 0.0, "on the ledge": got["under it"][1] > 5.0 and got["under it"][1] < 6.0 and got["under it"][2] < 1.0,
		"and without it, it gets you": got["without it"][0] > 20.0}, got)
	f.queue_free()


# Ten metres down its leg doesn't get to you: up there it lifts none, it takes the ramp. (A stomp that may reach any depth is tried up there: that's what you'd see.)
func _comes_down() -> void:
	var player = await _switch_mode(33, 20)
	var a = get_first_node_in_group("run").fight
	a.set_physics_process(false)
	a.layouts.change_to(0, 0.1, 0.1)
	await _until(func() -> bool: return a.layouts.is_ready(), 1200)
	await _frames(60)
	player.invulnerable = true
	_put(player, Vector3(33, 0.1, 0))
	var got := {}
	for deep: float in [0.0, 3.5]:
		var f = _spawn_fighter(Vector3(24, 10.1, 0), {}, IT, a)
		await _frames(2)
		var stomp = f.move_by_id(&"stomp")
		var as_it_is: float = stomp.max_drop
		if deep == 0.0:
			stomp.max_drop = 0.0
		f.target = player
		f.brain_on = true
		f.notice()
		var hits := [0]
		f.struck.connect(func(_h) -> void: hits[0] += 1)
		var vain := 0
		var t := 0
		while t < (240 if deep == 0.0 else 900) and hits[0] == 0:
			var before: int = _rig(f).stomps
			await physics_frame
			t += 1
			vain += int(_rig(f).stomps > before and f.global_position.y > player.global_position.y + 3.8)
		got["any depth" if deep == 0.0 else "as it is"] = {"in vain": vain, "hits": hits[0], "after": t / 60.0, "high": snappedf(f.global_position.y, 0.1), "reaches down": as_it_is}
		stomp.max_drop = as_it_is
		f.queue_free()
		await _frames(2)
	_check_all("high_horse: ten metres over you it doesn't stomp in vain: it walks down to you, and gets you there", {"it would": got["any depth"]["in vain"] > 0, "it doesn't": got["as it is"]["in vain"] == 0, "down to you": got["as it is"]["high"] < 1.0, "gets you": got["as it is"]["hits"] > 0}, got)
	await _mode_back(10)


# A place of the endless hall, standing still, nobody else in it.
func _hall_as(a, place: int) -> void:
	a.layouts.change_to(place, 0.1, 0.1)
	await _until(func() -> bool: return a.layouts.is_ready(), 1200)
	await _frames(30)


# The hall's floor is at 0, its ramps go down 1 in 2: both ask more of a hoof than the big bare floor of the other sections.
func _on_ramps() -> void:
	var player = await _switch_mode(33, 20)
	var a = get_first_node_in_group("run").fight
	a.set_physics_process(false)
	player.invulnerable = true
	await _hall_as(a, 0)
	var far := {}
	far["on the floor"] = await _stomps_far_off(player, a, Vector3(-9, 0.1, 31), Vector3(5, 0.1, 31), 0.0)
	far["walking"] = await _stomps_far_off(player, a, Vector3(-9, 0.1, 31), Vector3(9, 0.1, 31), 10.5)
	far["on a block"] = await _stomps_far_off(player, a, Vector3(-7, 5.1, -4), Vector3(7, 5.1, 4), 0.0)
	var hooves := {}
	hooves["down 5 over 10"] = await _walks_a_ramp(player, a, Vector3(20, 10.1, 0), Vector3(0, 5.1, 0), 6.0)
	await _hall_as(a, 2)
	far["down a ramp"] = await _stomps_far_off(player, a, Vector3(-13, 8.1, 12), Vector3(-13, 0.5, 28), 0.0)
	far["up a ramp"] = await _stomps_far_off(player, a, Vector3(-13, 0.1, 30), Vector3(-13, 8.1, 12), 0.0)
	hooves["down 8 over 16"] = await _walks_a_ramp(player, a, Vector3(-13, 8.1, 6), Vector3(-13, 0.1, 33), 10.5)
	hooves["the same, slowly"] = await _walks_a_ramp(player, a, Vector3(-13, 8.1, 6), Vector3(-13, 0.1, 33), 6.0)
	hooves["up 8 over 16"] = await _walks_a_ramp(player, a, Vector3(-13, 0.1, 33), Vector3(-13, 8.1, 4), 10.5)
	var on_you := await _walks_down_at(player, a, 11.0)
	var least := {"walking": 6.0, "down a ramp": 4.0, "up a ramp": 10.0}   # (metres toward you, from its middle; walking, it's nearer as the hoof lands)
	_check_all("high_horse: you further off than its leg gets: the hoof is always meant for as near to you as it gets, never for beside its own feet", _each(far, func(got: Dictionary) -> bool:
		return got["stomped"] and got["least"] > least.get(far.find_key(got), 7.0) and got["jumps"] < 0.5 and got["leg"] < 12.9), far)
	_check_all("high_horse: down a steep ramp its front hooves come down well in front of it, as up it, none off its leg", _each(hooves, func(got: Dictionary) -> bool:
		return got["there"] and got["front"].size() >= 3 and got["front"].min() > 2.0 and got["hind"].min() > -1.0 and got["off its leg"] == 0), hooves)
	_check("high_horse: it walks down a ramp at you: the hoof comes down on you", on_you < 1.0, on_you)
	await _mode_back(10)


# You're right behind a wall, a gate in it five metres high. Walking wherever the others do it comes straight through that, its legs in the stone over it;
# as it is it goes round. And under the bridge (seven metres up) it stands beside you.
func _round_gates() -> void:
	var player = await _switch_mode(33, 20)
	var a = get_first_node_in_group("run").fight
	a.set_physics_process(false)
	player.invulnerable = true
	await _hall_as(a, 2)
	var got := {}
	for how: String in ["as the others walk", "as it is", "you under the bridge"]:
		var f = _spawn_fighter(Vector3(-5, 0.1, 9), {}, IT, a)
		f.rng.seed = 100
		f.mover.needs_room = 0.0 if how == "as the others walk" else f.mover.needs_room
		f.mover.keeps_off = 0.0 if how == "as the others walk" else f.mover.keeps_off
		_put(player, Vector3(0, 0.1, 0) if how == "you under the bridge" else Vector3(-24, 0.1, 0))
		f.target = player
		await _until(func() -> bool: return f.mover.needs_room <= 0.0 or NavigationServer3D.map_get_iteration_id(LevelNav.map_with_room(f, f.mover.needs_room)) > 1, 600)
		await _frames(20)
		f.brain_on = true
		f.notice()
		var seen := {"through the gate": 0, "trunk in stone": 0, "legs in stone": 0, "hoof by you": INF, "after": 0.0, "stood": INF}
		var t := 0
		while t < (420 if how == "you under the bridge" else 1200) and (seen["hoof by you"] > 1.5 or how == "you under the bridge"):
			var stomps: int = _rig(f).stomps
			await physics_frame
			t += 1
			var at: Vector3 = f.global_position
			seen["through the gate"] += int(absf(at.x + 13.0) < 2.5 and absf(at.z) < 13.0 and at.y < 2.0)
			for n in [_rig(f).chest, _rig(f).hips, _rig(f).head]:
				seen["trunk in stone"] += int(_in_a_wall(f, n.global_position))
			for l in _rig(f).legs:
				seen["legs in stone"] += int(l.bones.any(func(b) -> bool: return _in_a_wall(f, b.global_position)))
			if _rig(f).stomps > stomps:
				seen["hoof by you"] = minf(seen["hoof by you"], Vector2(_rig(f)._last.at.x - player.global_position.x, _rig(f)._last.at.z - player.global_position.z).length())
			seen["stood"] = Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length()
		seen["after"] = t / 60.0
		seen["legs in stone"] = snappedf(seen["legs in stone"] / (t * 4.0), 0.001)
		got[how] = seen
		f.queue_free()
		await _frames(2)
	var not_so: Dictionary = got["as the others walk"]
	var it: Dictionary = got["as it is"]
	var under: Dictionary = got["you under the bridge"]
	_check_all("high_horse: a low gate between you: it goes round it, never through the stone, and its hoof still gets to you", {"it would go through": not_so["through the gate"] > 10 and not_so["legs in stone"] > 0.15,
		"it goes round": it["through the gate"] == 0, "its trunk is clear": it["trunk in stone"] <= 3, "its legs nearly always": it["legs in stone"] < 0.08, "it gets to you": it["hoof by you"] < 1.5 and it["after"] < 15.0}, got)
	_check_all("high_horse: you under a bridge: it stands beside that, not in it", {"near": under["stood"] > 4.0 and under["stood"] < 11.0, "clear of it": under["trunk in stone"] <= 3}, under)

	# It comes running at you under that bridge from far off: it stops before it. And you jump there: it stays by you, it doesn't run off to the way up onto it.
	_put(player, Vector3(0, 0.1, 0))
	var runs = _spawn_fighter(Vector3(4, 0.1, 31), {"walk_speed": 13.6, "keeps_up": 0.0}, IT, a)
	runs.rng.seed = 100
	runs.target = player
	await _frames(20)
	runs.brain_on = true
	runs.notice()
	for m in runs.moves:
		runs.blocked[m.id] = true
	var over := [INF, 0, 0.0, 0.0, 0.0, 0.0, 0]   # (nearest its middle came to under it, ticks with a leg in stone, its fastest, furthest off while you stand, while you jump, how high you jump, ticks with a leg in stone once it stands)
	for i in 900:
		await physics_frame
		var at: Vector3 = runs.global_position
		over[0] = minf(over[0], absf(at.z))
		over[2] = maxf(over[2], Vector2(runs.velocity.x, runs.velocity.z).length())
		over[1] += int(_rig(runs).legs.any(func(l) -> bool: return l.bones.any(func(b) -> bool: return _in_a_wall(runs, b.global_position))))
		over[6] = over[1] if i <= 360 else over[6]
		var off := Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length()
		if i > 420 and i <= 600:
			over[3] = maxf(over[3], off)
		elif i > 600:
			if player.is_on_floor() and i % 10 == 0:
				Input.action_press("jump")
			elif i % 10 == 5:
				Input.action_release("jump")
			over[5] = maxf(over[5], player.global_position.y)
			over[4] = maxf(over[4], off)
	_check_all("high_horse: it runs at you under a bridge: it stops before it, and stays there while you jump", {"at a run": over[2] > 12.0, "not in under it": over[0] > 4.6, "its legs touch it for a moment at most as it comes": over[1] < 130, "never as it stands": over[1] == over[6], "by you": over[3] < 9.0, "you jump": over[5] > 2.5 and over[4] < over[3] + 1.5}, {"nearest": over[0], "legs in stone": over[1], "fastest": over[2], "standing": over[3], "jumping": over[4], "as high as": over[5]})
	Input.action_release("jump")
	runs.queue_free()

	# With parts that move while you fight: round the room of those that only come down to its trunk too.
	a.layouts.change_to(0, 0.1, 0.1, 1.0)
	await _until(func() -> bool: return a.layouts.is_ready(), 1200)
	var tall = _spawn_fighter(Vector3(-24, 0.1, 30), {}, IT, a)
	await _frames(3)
	var map: RID = LevelNav.map_with_room(tall, tall.mover.needs_room)
	var on := NavigationServer3D.map_get_iteration_id(map)
	await _until(func() -> bool: return a.layouts._plans.has(a.layouts._paths(0, true, tall.mover.needs_room)) and NavigationServer3D.map_get_iteration_id(map) > on, 900)
	await _frames(30)
	var hang := {}
	for b in a.layouts._movers:
		for r: AABB in b.rooms:
			if r.position.y >= 4.0 and r.position.y < tall.mover.needs_room:
				var mid := Vector3(r.get_center().x, 0.0, r.get_center().z)
				hang[mid] = NavigationServer3D.map_get_closest_point(map, mid).distance_to(mid) > 2.0 and NavigationServer3D.map_get_closest_point(a.nav if "nav" in a and a.nav is RID else tall.get_world_3d().navigation_map, mid).distance_to(mid) < 1.0
	_check("high_horse: what comes down to its trunk while you fight is in its way, not in the others'", hang.size() >= 4 and hang.values().all(func(ok: bool) -> bool: return ok), hang)
	tall.queue_free()

	# Deep under a low ledge (it was thrown there): it comes out.
	_put(player, Vector3(-10, 0.1, -28))
	tall = _spawn_fighter(Vector3(-32.5, 0.1, -22), {"walk_speed": 9.0}, IT, a)
	tall.target = player
	tall.brain_on = true
	tall.notice()
	for m in tall.moves:
		tall.blocked[m.id] = true
	var deep: bool = LevelRay.blocked(tall, tall.get_world_3d().direct_space_state, tall.global_position + Vector3.UP, tall.global_position + Vector3.UP * 5.0)
	var out: bool = await _until(func() -> bool: return tall.global_position.x > -20.0, 600)
	_check("high_horse: under a ledge it comes out from there", deep and out, [deep, tall.global_position])
	tall.queue_free()
	await _mode_back(10)

	# An arena far from the middle of the world (as the console builds them) has such a map too.
	var far = load("res://scripts/lab/fight_commands.gd").new()
	root.add_child(far)
	var arena = far.build_arena("pick_arena")
	await _frames(10)
	tall = _spawn_fighter(arena.global_position + Vector3(0, 0.1, 0), {}, IT, arena)
	var has: bool = await _until(func() -> bool: return LevelNav.map_with_room(tall, tall.mover.needs_room).is_valid(), 300)
	var walks := func() -> bool:
		var its := LevelNav.map_with_room(tall, tall.mover.needs_room)
		return NavigationServer3D.map_get_iteration_id(its) > 0 and NavigationServer3D.map_get_closest_point(its, tall.global_position).distance_to(tall.global_position) < 3.0
	has = has and await _until(walks, 900)
	_check("high_horse: in an arena far off it has its own paths as well", has, arena.global_position)
	await _frames(30)
	far._clear_arenas()
	far.queue_free()
	await _mode_back(10)


func _one_in_the_hall(player, a, at: Vector3, you: Vector3, pace: float):
	_put(player, you)
	var f = _spawn_fighter(at, {"walk_speed": pace, "keeps_up": 0.0}, IT, a)
	f.target = player
	f.look_at(Vector3(you.x, at.y, you.z))
	await _frames(2)
	f.brain_on = true
	f.notice()
	for m in f.moves:
		f.blocked[m.id] = true
	return f


# Its stomp from `at` with you at `you`: how far toward you the hoof was meant to go, at the least, in any tick from the lift to the floor.
func _stomps_far_off(player, a, at: Vector3, you: Vector3, pace: float) -> Dictionary:
	var f = await _one_in_the_hall(player, a, at, you, pace)
	var rig = _rig(f)
	await _frames(40 if pace == 0.0 else 12)
	_put(player, you)
	_does(f, &"stomp")
	var got := {"least": INF, "jumps": 0.0}
	var last := Vector3.INF
	var t := 0
	while t < 90 and rig.stomps == 0:
		await physics_frame
		t += 1
		var way: Vector3 = ((you - f.global_position) * Vector3(1, 0, 1)).normalized()
		var on: Vector3 = rig._ends_at if rig.stomps == 0 else rig._last.at
		if rig.raised != null or rig.stomps > 0:
			got["least"] = minf(got["least"], (on - f.global_position).dot(way))
			if last != Vector3.INF:
				got["jumps"] = maxf(got["jumps"], last.distance_to(on))
			last = on
	got["stomped"] = rig.stomps == 1
	got["leg"] = rig._hip(rig._last).distance_to(rig._last.at + Vector3.UP * rig.SOLE) if rig._last != null else INF
	f.queue_free()
	await _frames(2)
	return got


# It comes down the ramp, you stand on it, `off` metres away as it lifts its leg: how far from you the hoof lands.
func _walks_down_at(player, a, off: float) -> float:
	var you := Vector3(-13, 2.05, 25)
	var f = await _one_in_the_hall(player, a, Vector3(-13, 8.1, 10), you, 10.5)
	var rig = _rig(f)
	await _until(func() -> bool: return f.global_position.z > you.z - off, 200)
	_put(player, you)
	_does(f, &"stomp")
	await _until(func() -> bool: return rig.stomps > 0, 90)
	var out: float = rig._last.at.distance_to(player.global_position) if rig._last != null else INF
	f.queue_free()
	await _frames(2)
	return out


# It walks from `at` to you: how far in front of its middle each hoof came down (metres).
func _walks_a_ramp(player, a, at: Vector3, you: Vector3, pace: float) -> Dictionary:
	var f = await _one_in_the_hall(player, a, at, you, pace)
	var rig = _rig(f)
	var got := {"front": [], "hind": [], "off its leg": 0, "there": false}
	var t := 0
	while t < 400 and not got["there"]:
		var stood: Array = rig.legs.map(func(l) -> bool: return l.gone >= 1.0)
		await physics_frame
		t += 1
		for n in 4:
			var l = rig.legs[n]
			if l.gone < 1.0:
				continue
			got["off its leg"] += int((l.bones[4].global_transform * Vector3(0, -2.1, 0)).distance_to(l.hoof.global_position) > 0.3)
			if not stood[n]:
				got["front" if l.front else "hind"].append(snappedf((l.at - f.global_position).dot((rig._go * Vector3(1, 0, 1)).normalized()), 0.1))
		got["there"] = Vector2(f.global_position.x - you.x, f.global_position.z - you.z).length() < 3.0
	f.queue_free()
	await _frames(2)
	return got


# ---------------------------------------------------------------- with a friend

# One your game runs, and ninety metres off its copy as a friend's game shows it, each tick told what goes over the line. What its parts say is there at
# once, how it stands and moves a moment later: `late` ticks (Net.smoothing).
func _with_a_friend(player) -> void:
	await _start(player)
	player.invulnerable = true
	var strings: GDScript = load("res://scripts/enemies/fighter/fighter_strings.gd")
	var NW: GDScript = load("res://scripts/net/net_waves.gd")
	var off := Vector3(0, 0, 90)
	var there = await _meet(player, IT, 95.0, false, {"max_health": 5000.0, "walk_speed": 0.0, "keeps_up": 0.0})
	var here = await _meet(player, IT, 5.0, false, {"max_health": 5000.0, "walk_speed": 0.0, "keeps_up": 0.0})
	var e = NW.Foe.new()
	e.f = there
	e.names = NetWatch.names_of(there)
	there._anim.animation_finished.connect(func(id: StringName) -> void: e.ended = id)
	var hits: Array = []
	var late := [6]
	var frames := []
	strings.put_on(here, func() -> Array:
		var out := StreamPeerBuffer.new()
		NW._write(out, e)
		out.seek(2)
		var frame: Array = NW._row_in(out, 0.0)
		frame[NetWatch.AT] = there.global_position + off   # (this floor is too high up for the line's own numbers)
		frames.append(frame)
		while frames.size() > late[0] + 1:
			frames.pop_front()
		return frames[0], func() -> Node3D: return player, func(h, r) -> void: hits.append([h, r]))
	var told := [[], 0]
	var line := func() -> void:
		var now: Array = there.get_node("Legs").tells()
		if now != told[0]:
			told[0] = now
			told[1] += 1
			here.get_node("Legs").shows(bytes_to_var(var_to_bytes(now.map(func(v: Variant) -> Variant: return v.translated(off) if v is Transform3D else v))))
	physics_frame.connect(line)
	await _frames(60)
	var rigs := [_rig(there), _rig(here)]
	var tall: Array = rigs.map(func(rig) -> float: return rig._up)

	# Its stomps: the same leg, on the same spot, though you stand somewhere else than what it's after there. Also when the spot is said before you even see the leg go up.
	told[1] = 0
	await _frames(60)
	var idle: int = told[1]
	var goal := CharacterBody3D.new()
	root.add_child(goal)
	there.target = goal
	var ways: Array[Vector3] = [Vector3(3, 0, -5), Vector3(-4, 0, -4), Vector3(4, 0, -2), Vector3(-2, 0, -6)]
	var same := {}
	for one: Array in [["as it is", 0.27, 1.0, 6], ["it lets go as it lifts", 1.0, 1.0, 6], ["twice as fast", 0.27, 2.0, 6], ["on a slow line", 0.27, 1.0, 27]]:
		goal.global_position = there.global_position + ways[same.size()]
		for rig in rigs:
			rig.lets_go = one[1]
		there.def.attack_speed = one[2]
		late[0] = one[3]
		await _frames(30)
		var before: Array = rigs.map(func(rig) -> int: return rig.stomps)
		told[1] = 0
		_does(there, &"stomp")
		var spots := [Vector3.INF, Vector3.ZERO]   # (where each hoof was as it landed)
		var with := ["", "-"]
		var t := 0
		while t < 150 and (rigs[0].stomps == before[0] or rigs[1].stomps == before[1]):
			await physics_frame
			t += 1
			for i in 2:
				if with[i].length() < 2 and rigs[i].stomps > before[i]:
					spots[i] = rigs[i].hits.global_position
					with[i] = rigs[i]._last.name
		same[one[0]] = {"both": rigs[0].stomps == before[0] + 1 and rigs[1].stomps == before[1] + 1, "same leg": with[0] == with[1],
			"apart": snappedf(spots[1].distance_to(spots[0] + off), 0.01), "from you": snappedf(spots[1].distance_to(player.global_position), 0.1), "said": told[1]}
		await _until(func() -> bool: return here.move == null and there.move == null, 120)
	_check_all("high_horse with a friend: it stomps with the same leg on the same spot on your screen as in their game, whenever that was said", _each(same, func(got: Dictionary) -> bool:
		return got["both"] and got["same leg"] and got["apart"] < 0.1 and got["from you"] > 3.0 and got["said"] <= 2).merged({"says nothing before": idle == 0}), same)
	there.target = player
	goal.queue_free()
	late[0] = 6

	# You cut through a leg on your screen: it breaks there, and by that here.
	var l = rigs[1].legs[0]
	var cuts := 0
	while cuts < 4 and not rigs[0].legs[0].broken:
		_combat().strike(here, &"sword", 10.0, l.bones[4].global_transform * Vector3(0, -1.2, 0))
		await _hitstop_over()
		for h: Array in hits:
			strings.lands(there, strings.unpack(there, bytes_to_var(var_to_bytes(strings.pack(here, h[0]))), player), h[1].damage, h[1].killed)
		hits.clear()
		cuts += 1
		await _frames(3)
	var snapped: Array = rigs.map(func(rig) -> int: return rig.broken())
	await _until(func() -> bool: return rigs[1].lies(), 90)
	var lay: bool = rigs[1].lies() and rigs[0].lies()
	await _until(func() -> bool: return rigs.all(func(rig) -> bool: return rig._lying <= 0.0), 480)
	await _frames(60)
	_check_all("high_horse with a friend: a leg you cut through snaps on your screen as in their game, and it gets up lower on three", {"two cuts": cuts == 2, "in both": snapped == [1, 1] and l.broken, "you see it": l.ends.all(func(n) -> bool: return n.visible), "it falls": lay,
		"up again": not here.is_down(), "lower": rigs[1]._up < tall[1] - 1.0 and absf(rigs[1]._up - rigs[0]._up) < 0.1}, {"cuts": cuts, "broken": snapped, "stood": tall, "stands": rigs.map(func(rig) -> float: return rig._up)})

	# It turns to you: your game runs it from now on, with the leg gone. After its third one it stays down, whoever runs it.
	physics_frame.disconnect(line)
	here.strings.take_off()
	await _frames(30)
	var mine: Array = [rigs[1].broken(), rigs[1]._up]
	var one = _spawn_fighter(HERE + Vector3(20, 0, 0), {}, IT)
	var says: Array = one.get_node("Legs").tells()
	var lame := [0.0, 7.5, 0.0, 0.0, 1, Transform3D(Basis.IDENTITY, HERE + Vector3(22, 0, 0))]
	var snaps := [0]
	one.part_broken.connect(func(_p) -> void: snaps[0] += 1)
	one.get_node("Legs").shows(lame)   # (in its very first tick, in the game that runs it)
	var again: bool = one.get_node("Legs").tells() == lame and says != lame
	one.target = player
	one.brain_on = true
	one.notice()
	for m in one.moves:
		one.blocked[m.id] = true
	await _until(func() -> bool: return _rig(one).lies(), 120)
	await _frames(120)
	var stays: bool = one.is_down() and _rig(one).lies() and _rig(one).broken() == 3
	_check_all("high_horse with a friend: when it turns to you its broken legs stay broken, and one with three gone never stands up", {"three legs": mine[0] == 1 and mine[1] < tall[1] - 1.0, "said is so": again, "nobody broke them just now": snaps[0] == 0, "stays down": stays}, {"it": mine, "the other": [one.is_down(), _rig(one).broken()]})
	for f in [there, here, one]:
		f.queue_free()
	player.invulnerable = false
	await _over(player)
