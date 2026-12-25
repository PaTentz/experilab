extends "res://tests/helpers/comic_suite.gd"
## Windbag: a bag of skin full of nails. He breathes in, and they all fly out; popped while he's full he flies round the room and lies there empty.

const HIM := "res://scenes/enemies/windbag.tscn"
const ROOM := Vector3(44, 16, 44)   ## (inside)

var _walls: Array[Node] = []


func sections() -> Array:
	return [
		section("windbag", "Windbag hops after you, breathes in and shoots all his nails", func() -> void: await _blows(_p())).on_main(),
		section("windbagfar", "Windbag from further off: his nails reach you there, and you can still go in and cut him", func() -> void: await _from_further_off(_p())).on_main(),
		section("windbagback", "Windbag's nails sent back at him: a good bite out of him and never his end; anybody else's shot does what it always does", func() -> void: await _sent_back(_p())).on_main(),
		section("windbagpop", "Windbag popped while he's full: he flies round the room and lies there", func() -> void: await _pops(_p())).on_main(),
		section("windbagdead", "Windbag dead by every kind of hit: his empty skin, his nails, nothing left", func() -> void: await _dies(_p())).on_main(),
	]


## Four walls and a ceiling round `HERE`.
func _room() -> void:
	var h := ROOM * 0.5
	for s: float in [-1.0, 1.0]:
		_walls.append(_test_box(HERE + Vector3(s * (h.x + 1.0), h.y, 0), Vector3(2, ROOM.y, ROOM.z + 4.0)))
		_walls.append(_test_box(HERE + Vector3(0, h.y, s * (h.z + 1.0)), Vector3(ROOM.x + 4.0, ROOM.y, 2)))
	_walls.append(_test_box(HERE + Vector3(0, ROOM.y + 1.0, 0), Vector3(ROOM.x + 4.0, 2, ROOM.z + 4.0)))


func _no_room() -> void:
	for w in _walls:
		w.queue_free()
	_walls.clear()


func _rig(f) -> Node3D:
	return f.get_node("Body/Rig")


## His breath, to `share` of the way to the nails (1 = they're off).
func _breathes_to(f, share: float) -> void:
	_does(f, &"breath")
	await _until(func() -> bool: return _rig(f).breath >= share or f.stage == 3 or f.move == null, 120)


## All of his breath with you standing at `at`: what it cost you.
func _nails_at(player, f, at: Vector3) -> float:
	await _until(func() -> bool: return f.move == null, 300)
	Volley.clear_all(tree)
	_put(player, at)
	f.look_at(Vector3(at.x, f.global_position.y, at.z))
	player.health = player.max_health
	await _breathes_to(f, 1.0)
	await _frames(75)
	return player.max_health - player.health


func _blows(player) -> void:
	await _start(player)
	player.invulnerable = true
	var f = await _meet(player, HIM, 45.0, false, {"max_health": 5000.0})
	var rig := _rig(f)
	# He comes: hopping, as fast as his file says.
	await _frames(60)
	var from: Vector3 = f.global_position
	var high := [0.0, INF, 0.0]
	for i in 114:   # (two hops)
		await physics_frame
		high = [maxf(high[0], rig.position.y), minf(high[1], rig.position.y), maxf(high[2], absf(rig._sway.at.z))]
	var fast: float = (f.global_position - from).length() / 1.9
	_check_all("windbag: he comes hopping", {"10 to 13 m/s": fast > 9.5 and fast < 13.5, "off the floor": high[0] > 0.6, "and down on it": high[1] < 0.05, "his skin hangs behind": high[2] > 0.15}, {"fast": fast, "high": high})
	await _until(func() -> bool: return f.distance() < 6.0, 240)
	player.invulnerable = false

	# Near him many hit you; far off there are gaps, and one goes where you run; behind a wall none.
	var you: Vector3 = player.global_position
	f.place_at(you + Vector3(0, 0, -30))
	var him: Vector3 = f.global_position
	var near: Array[float] = []
	for i in 3:
		near.append(await _nails_at(player, f, him + Vector3(3.0 * cos(i * 2.1), 0, 3.0 * sin(i * 2.1))))
	var shot: int = _nails_of(f)
	var far: Array[float] = []
	for i in 3:
		far.append(await _nails_at(player, f, him + Vector3(26.0 * cos(i * 2.1 + 0.4), 0, 26.0 * sin(i * 2.1 + 0.4))))
	var pillar = _test_box(him + Vector3(5.0, 3.0, 0), Vector3(2, 6, 4))
	await _frames(3)
	var hid := await _nails_at(player, f, him + Vector3(8.0, 0, 0))
	var stuck: int = rig.nails().count()
	pillar.queue_free()
	_check_all("windbag: his nails", {"three metres off they hurt": near.min() >= 8.0 and _sum(near) >= 60.0, "you live": near.max() < 90.0, "far off hardly": far.max() <= 16.0, "behind a pillar not": hid == 0.0, "all of them": shot >= 75, "they stick": stuck >= 8},
		{"near": near, "far": far, "hid": hid, "shot": shot, "stuck": stuck})

	# Running past him at your speed costs you; your guard sends them back.
	var past: Array[float] = []
	for i in 4:
		await _until(func() -> bool: return f.move == null, 300)
		f.place_at(him)
		_put(player, him + Vector3(3.5, 0, 19.0))
		player.health = player.max_health
		_does(f, &"breath")
		await _run(player, Vector3.FORWARD, 1.6)
		past.append(player.max_health - player.health)
	await _until(func() -> bool: return f.move == null, 300)
	Volley.clear_all(tree)
	_put(player, him + Vector3(0, 0, 3.0))
	player.health = player.max_health
	var hp: float = f.health.health
	_does(f, &"breath")
	await _frames(74)
	player.sword.force_guard = true
	await _frames(30)
	player.sword.force_guard = false
	var guarded: float = player.max_health - player.health
	_check("windbag: running past him at your full speed as he blows they get you", _sum(past) >= 24.0, past)
	_check("windbag: guarded as they come they don't", guarded == 0.0 and f.health.health < hp, [guarded, hp - f.health.health])

	# Then he's empty, flat and open.
	await _until(func() -> bool: return f.move == null, 300)
	_put(player, him + Vector3(0, 0, 30.0))
	await _breathes_to(f, 1.0)
	await _frames(40)
	hp = f.health.health
	_combat().strike(f, &"sword", 10.0, _combat().center(f))
	_check_all("windbag: after his nails he lies there empty", {"open": f.is_open(), "flat": rig.shows() < -0.9, "takes more": hp - f.health.health > 20.0, "it doesn't drop him": not f.is_down()}, {"shows": rig.shows(), "took": hp - f.health.health})
	var t := 0
	while f.is_open() and t < 300:
		await physics_frame
		t += 1
	_check("windbag: about two seconds, then he's full of air again", t > 90 and t < 190 and rig.shows() > -0.3, [t, rig.shows()])

	# His breath pulls you a little, never more than its setting; walking away works.
	await _until(func() -> bool: return f.move == null, 300)
	f.place_at(him)
	_put(player, him + Vector3(0, 0, 8.0))
	await _frames(3)
	var was: Vector3 = player.global_position
	_does(f, &"breath")
	await _frames(70)
	var pulled: float = was.distance_to(player.global_position)
	_check("windbag: his breath pulls you a little", pulled > 0.3 and pulled < 2.5, pulled)
	f.queue_free()

	# By himself.
	_put(player, HERE)
	Volley.clear_all(tree)
	f = await _meet(player, HIM, 14.0, true)
	var got := await _comes_and_hits(player, f)
	_check("windbag: he comes and blows by himself", got[0] >= 8.0, got)
	f.queue_free()
	await _over(player)


func _nails_of(f) -> int:
	var n: int = tree.get_nodes_in_group("shots").filter(func(s) -> bool: return s.shooter == f).size()
	n += ShotField.list().filter(func(s: Dictionary) -> bool: return s["shooter"] == f).size()
	return maxi(n, _rig(f).nails().count())


func _sum(of: Array[float]) -> float:
	return of.reduce(func(a: float, b: float) -> float: return a + b, 0.0)


func _from_further_off(player) -> void:
	await _start(player)
	var f = await _meet(player, HIM, 14.0, true, {"max_health": 5000.0})
	var him: Vector3 = f.global_position
	# You run rounds of him at your full speed, 26 m wide: he begins from further off, and his nails come your way.
	var began: Array[float] = []
	var near := [INF, 0]
	f.move_started.connect(func(_id) -> void: began.append(snappedf(f.distance(), 0.1)))
	_put(player, HERE + Vector3(26, 0, 0))
	f.place_at(HERE + Vector3(-26, 0, 0))
	await _run(player, Vector3.FORWARD, 22.0, RUN, func(_i: int) -> void:
		var d: Vector3 = (player.global_position - HERE) * Vector3(1, 0, 1)
		var way := (d.normalized().cross(Vector3.UP) - d.normalized() * (d.length() - 26.0) * 0.3).normalized()
		player.velocity = Vector3(way.x * RUN, player.velocity.y, way.z * RUN)
		player.rotation.y = atan2(-way.x, -way.z)
		player.health = player.max_health
		if f.move != null and f.stage >= 2:
			near[0] = minf(near[0], _nearest_nail(player, f)))
	_check("windbag: running rounds of 26 m at your full speed you meet him again and again, and his nails come close", began.size() >= 3 and began.max() > 12.0 and near[0] < 3.5, [began, near])

	# Running straight across his way at 16 m, they get you; turning off as he blows, hardly; your guard up and your eyes on him, never.
	for m in f.moves:
		f.blocked[m.id] = true
	f.brain_on = false
	var got := {"straight on": [], "turned off": [], "guarded": []}
	for how: String in got:
		for i in 3:
			await _until(func() -> bool: return f.move == null, 300)
			Volley.clear_all(tree)
			f.place_at(him)
			var side := 1.0 if i % 2 == 0 else -1.0
			_put(player, him + Vector3(16.0, 0, 12.0 * side))
			player.health = player.max_health
			f.brain_on = true
			_does(f, &"breath")
			var off := [false]
			var saw := func(_v) -> void: off[0] = true
			f.shot_fired.connect(saw)
			var ahead := Vector3(0, 0, -side)
			await _run(player, ahead, 2.3, RUN, func(_t: int) -> void:
				if off[0] and how == "turned off":
					player.velocity = Vector3(1, 0, 0) * RUN
					player.rotation.y = atan2(-1.0, 0.0)
				if off[0] and how == "guarded":
					var to_him: Vector3 = f.global_position - player.global_position
					player.rotation.y = atan2(-to_him.x, -to_him.z)
					player.sword.force_guard = true)
			player.sword.force_guard = false
			f.shot_fired.disconnect(saw)
			got[how].append(player.max_health - player.health)
			f.brain_on = false
	_check("windbag: sixteen metres off, running straight on they get you, not when you turn off or guard", got["straight on"].min() >= 8.0 and got["straight on"].max() <= 24.0 and got["turned off"].filter(func(x: float) -> bool: return x > 0.0).size() <= 1 and got["guarded"].max() == 0.0, got)

	# You go for him the moment he begins, 16 m off: you're there while he's full, and nothing hits you.
	await _until(func() -> bool: return f.move == null, 300)
	Volley.clear_all(tree)
	f.place_at(him)
	_put(player, him + Vector3(0, 0, 15.5))
	player.health = player.max_health
	f.brain_on = true
	_does(f, &"breath")
	var cut := [0.0]
	await _run(player, Vector3.FORWARD, 1.25, RUN, func(i: int) -> void:
		if cut[0] == 0.0 and _seen(player, f, Vector3.FORWARD).length() < 3.0:
			_combat().strike(f, &"sword", 10.0, _combat().center(f))
			cut[0] = i / 60.0)
	_check("windbag: from where he begins you can be there in time and pop him", cut[0] > 0.5 and f.mover.state != 0 and player.health >= player.max_health, [cut[0], f.mover.state, player.max_health - player.health])
	f.queue_free()
	await _over(player)


func _sent_back(player) -> void:
	await _start(player)
	# With the health he has: one guard, or your fist, near him takes a third to two thirds of it, however fast you go; from further off fewer come your way.
	var near := {}
	var far := {}
	for c: Array in [["guard", 2.4, 0.0], ["guard", 5.0, 0.0], ["guard", 2.4, RUN], ["guard", 5.0, RUN], ["guard", 5.0, 40.0], ["guard", 5.0, 60.0], ["fist", 2.4, 0.0], ["fist", 5.0, 0.0], ["guard", 9.0, 0.0], ["fist", 9.0, 0.0]]:
		var gap: float = c[1]
		var pace: float = c[2]
		Volley.clear_all(tree)
		await _hitstop_over()
		_put(player, HERE)
		player.rotation.y = 0.0
		var f = await _meet(player, HIM, gap)
		f.brain_on = false
		_put(player, HERE)
		f.place_at(HERE + Vector3(0, 0, -gap))
		await _frames(10)
		f.brain_on = true
		_does(f, &"breath")
		var full: float = f.health.health
		var answered := false
		for t in 120:
			var left := 78 - t
			if pace > 0.0 and left == 40:
				_put(player, HERE + Vector3(0, 0, 40.0 / 60.0 * pace))
			if pace > 0.0 and left <= 40 and left > 0:
				await _run(player, Vector3.FORWARD, 1.0 / 60.0, pace)
			else:
				if left > 0 and pace <= 0.0:
					player.global_position = Vector3(HERE.x, player.global_position.y, HERE.z)
				await physics_frame
			if not answered and _nearest_nail(player, f) < 3.8:
				answered = true
				if c[0] == "fist":
					player.fist.punch()
				else:
					player.sword.force_guard = true
		player.sword.force_guard = false
		(near if gap < 6.0 else far)["%s, %.1f m, %.0f m/s" % c] = [answered, snappedf((full - f.health.health) / full, 0.01)]
		f.queue_free()
		await _frames(3)
	_check("windbag: one guard or punch at his nails near him takes a third to two thirds of his health, and never more from nine metres off", near.values().all(func(c: Array) -> bool: return c[0] and c[1] >= 0.33 and c[1] <= 0.67) and far.values().all(func(c: Array) -> bool: return c[0] and c[1] <= 0.67), [near, far])

	# One at a time, from sixteen metres off: his own nail, and somebody else's bone, do what one slash of yours does.
	Volley.clear_all(tree)
	await _hitstop_over()
	_put(player, HERE)
	player.rotation.y = 0.0
	var f = await _meet(player, HIM, 16.0)
	var other = await _meet(player, "res://scenes/enemies/backbreaker.tscn", 40.0)
	other.brain_on = false
	f.brain_on = false
	var slash: float = player.sword.st.cut_damage(player.sword.power(), 1.0)
	var nail: ShotDef = load("res://resources/enemies/windbag/nail.tres")
	var bone: ShotDef = load("res://resources/enemies/backbreaker/bone.tres")
	var one := {"his nail": await _sends_into(player, f, nail, f), "a bone": await _sends_into(player, f, bone, other)}
	_check("windbag: one nail sent back from sixteen metres off counts as one slash, and so does somebody else's bone", one.values().all(func(took: float) -> bool: return absf(took - slash) < 0.5), [slash, one])

	# Empty on the floor everything does more to him. His nails stop at half his health, till his next breath; a bone after them does all it can.
	_put(player, HERE + Vector3(0, 0, 9.0))
	var got := {}
	for breath in 2:
		f.brain_on = true
		await _until(func() -> bool: return f.move == null, 300)
		f.place_at(HERE + Vector3(0, 0, 1.0))
		await _breathes_to(f, 1.0)
		Volley.clear_all(tree)
		await _frames(25)
		f.health.health = f.health.max_health
		got[breath] = [await _sends_into(player, f, nail, f, 6), await _sends_into(player, f, nail, f), await _sends_into(player, f, bone, other), f.is_open()]
	var most: float = f.health.max_health * f.mover.own_nails_most
	_check("windbag: lying there empty, his nails take half his health and no more, in every breath again, and a bone after them does all it can", slash * f.def.open_damage * 6.0 > most and got.values().all(func(g: Array) -> bool:
		return absf(g[0] - most) < 0.1 and g[1] == 0.0 and absf(g[2] - slash * f.def.open_damage) < 0.1 and g[3]), [slash, most, got])
	# Another Windbag's nails: a lot of them in one go stop at half his health too. A good while later the next ones count again.
	var second = await _meet(player, HIM, 40.0)
	second.brain_on = false
	f.brain_on = true
	await _until(func() -> bool: return f.move == null and not f.is_open(), 600)
	f.brain_on = false
	f.place_at(HERE + Vector3(0, 0, -3.0))
	_put(player, HERE + Vector3(0, 0, 9.0))
	f.health.health = f.health.max_health
	await _frames(110)
	var from_another := [await _sends_into(player, f, nail, second, 24), f.health.is_dead]
	await _frames(110)
	from_another.append(await _sends_into(player, f, nail, second))
	_check("windbag: another Windbag's nails sent into him, all in one go: half his health and no more", slash * 24.0 > f.health.max_health and absf(from_another[0] - most) < 0.1 and not from_another[1] and absf(from_another[2] - slash) < 0.5, [most, from_another])
	f.queue_free()
	other.queue_free()
	second.queue_free()
	await _over(player)


# `many` shots of `whose` come at you, and your perfect guard sends them into him: what they took off him.
func _sends_into(player, f, def: ShotDef, whose, many := 1) -> float:
	await _hitstop_over()
	await _frames(14)   # (your guard has to be down before it can be a perfect one again)
	var hp: float = f.health.health
	var eye: Vector3 = player.camera.global_position
	var to: Vector3 = _combat().center(f) - eye
	player.rotation.y = atan2(-to.x, -to.z)
	var them := []
	for i in many:
		var s := Shot.new()
		s.def = def
		s.shooter = whose
		s.source = whose
		s.target = player
		s.spawn_at = eye + to.normalized() * 6.0 + Vector3.RIGHT.rotated(to.normalized(), i) * 0.2 * i
		s.velocity = -to.normalized() * def.speed
		root.add_child(s)
		them.append(s)
	player.sword.force_guard = true
	await _until(func() -> bool: return not them.any(func(s) -> bool: return is_instance_valid(s)), 90)
	player.sword.force_guard = false
	await _frames(2)
	return snappedf(hp - f.health.health, 0.01)


# How near the nearest of his nails in the air is to your eyes, metres.
func _nearest_nail(player, f) -> float:
	var eye: Vector3 = player.global_position + Vector3.UP * 1.6
	var near := INF
	for s in tree.get_nodes_in_group("shots"):
		if s.shooter == f and not s.is_parried:
			near = minf(near, s.global_position.distance_to(eye))
	for s: Dictionary in ShotField.list():
		if s["shooter"] == f and not s.get("is_parried", false):
			near = minf(near, (s["at"] as Vector3).distance_to(eye))
	return near


func _left_of_him() -> int:
	return tree.get_nodes_in_group("projectiles_left").filter(func(n) -> bool: return (n is WindbagNails or n is WindbagAir) and not n.is_queued_for_deletion()).size()


func _pops(player) -> void:
	await _start(player)
	_room()
	await _frames(3)
	var f = await _meet(player, HIM, 4.0, false, {"max_health": 5000.0})
	var rig := _rig(f)
	# Too early: a cut is only a cut.
	await _breathes_to(f, 0.35)
	_combat().strike(f, &"sword", 10.0, _combat().center(f))
	await _frames(2)
	_check("windbag: a cut early in his breath doesn't pop him", not f.is_down() and f.move != null, [f.is_down(), rig.breath])
	await _until(func() -> bool: return f.move == null, 300)
	Volley.clear_all(tree)

	# Full: every kind of hit pops him, and off he goes, never out of the room, for no longer than his settings say.
	var mover = f.mover
	var hit_walls := 0
	for kind: StringName in [&"sword", &"shot", &"punch"]:
		await _until(func() -> bool: return f.move == null and not f.is_down(), 500)
		await _frames(30)
		_put(player, HERE + Vector3(0, 0, 4.0))
		f.place_at(HERE)
		await _frames(4)
		player.health = player.max_health
		var before: int = _shots_of(f)
		await _breathes_to(f, 0.7)
		var big: float = rig.shows()
		_combat().strike(f, kind, 10.0, _combat().center(f))
		var flew: bool = mover.state == 1
		var was: Vector3 = f.global_position
		var went := 0.0
		var ticks := 0
		var out := -INF
		var bumps := [0]
		var count := func(_at, _n) -> void: bumps[0] += 1
		mover.bumped.connect(count)
		var most := 0
		while mover.state == 1 and ticks < 600:
			await physics_frame
			ticks += 1
			went += was.distance_to(f.global_position)
			was = f.global_position
			var d: Vector3 = (was - HERE).abs()
			out = maxf(out, maxf(maxf(d.x, d.z) - ROOM.x * 0.5, was.y - HERE.y - ROOM.y))
			most = maxi(most, _shots_of(f) - before)
		mover.bumped.disconnect(count)
		hit_walls += bumps[0]
		await _until(func() -> bool: return mover.state == 3, 240)
		var lies: bool = f.is_down() and f.is_on_floor() and rig.shows() < -0.5
		await _frames(30)
		var hp: float = f.health.health
		_combat().strike(f, &"sword", 10.0, _combat().center(f))
		var took: float = hp - f.health.health
		var open := 30
		while f.is_down() and open < 600:
			await physics_frame
			open += 1
		_check_all("windbag: popped by a %s he flies off" % kind, {"he was full": big > 0.5, "off he goes": flew, "a good way": went > 30.0, "no further than he may": went <= mover.flies_far + 2.0, "no longer": ticks <= mover.flies_for * 60.0 + 3, "never out of the room": out < 0.0,
			"few nails that hurt": most <= 14, "then he lies there": lies, "takes a lot": took > 20.0, "about three seconds": open > 150 and open < 210},
			{"big": big, "went": went, "ticks": ticks, "out": out, "bumps": bumps[0], "shots": most, "took": took, "open": open})
	_check("windbag: he bounces off what he runs into", hit_walls >= 2, hit_walls)
	await _until(func() -> bool: return rig.shows() > -0.1, 120)
	_check("windbag: then he's up and full of air again", rig.shows() > -0.15 and absf(rig.rotation.z) < 0.3 and rig.position.y < 1.0, [rig.shows(), rig.rotation, rig.position])
	f.queue_free()
	_no_room()
	await _in_a_corridor(player)
	await _over(player)


# Three metres between the walls and three to the ceiling: he fills up and pops in there without getting into them, or under the floor.
func _in_a_corridor(player) -> void:
	_walls.append(_test_box(HERE + Vector3(2.5, 1.5, 0), Vector3(2, 3, 60)))
	_walls.append(_test_box(HERE + Vector3(-2.5, 1.5, 0), Vector3(2, 3, 60)))
	_walls.append(_test_box(HERE + Vector3(0, 4.0, 0), Vector3(7, 2, 60)))
	for z: float in [-31.0, 31.0]:
		_walls.append(_test_box(HERE + Vector3(0, 1.5, z), Vector3(7, 3, 2)))
	await _frames(3)
	var f = await _meet(player, HIM, 4.0, false, {"max_health": 5000.0})
	var furthest := [Vector3.ZERO]
	var deep := [0]
	var in_it := func() -> bool:   # (a step of his is over half a metre: for one he may be a little into the floor)
		var d: Vector3 = f.global_position - HERE
		furthest[0] = Vector3(maxf(furthest[0].x, absf(d.x)), minf(furthest[0].y, d.y), maxf(furthest[0].z, d.y))
		deep[0] = deep[0] + 1 if d.y < -0.1 else 0
		return absf(d.x) < 1.5 and d.y > -0.6 and d.y < 3.0 and deep[0] < 4
	var ok := true
	_does(f, &"breath")
	for i in 90:
		await physics_frame
		ok = ok and in_it.call()
	var blew: bool = f.stage == 3
	var flew := 0
	var went: Array[float] = []
	var lay := 0
	for k in 3:
		await _until(func() -> bool: return f.move == null and f.mover.state == 0, 300)
		await _breathes_to(f, 0.7)
		_combat().strike(f, &"sword", 10.0, _combat().center(f))
		flew += int(f.mover.state == 1)
		var from: Vector3 = f.global_position
		went.append(0.0)
		for i in 260:
			await physics_frame
			ok = ok and in_it.call()
			went[k] = maxf(went[k], from.distance_to(f.global_position))
		lay += int(f.mover.state == 3 and f.is_on_floor())
	_check_all("windbag: in a narrow corridor", {"he blows": blew, "he flies": flew == 3 and went.min() > 5.0, "never in a wall": ok, "he lies on the floor": lay == 3}, {"went": went, "side, down, up": furthest[0], "at": f.global_position - HERE, "lay": lay})
	f.queue_free()
	_no_room()


func _shots_of(f) -> int:
	return tree.get_nodes_in_group("shots").filter(func(s) -> bool: return s.shooter == f).size() + ShotField.list().filter(func(s: Dictionary) -> bool: return s["shooter"] == f).size()


func _dies(player) -> void:
	await _start(player)
	player.invulnerable = true
	var got := {}
	var ok := {}
	_put(player, HERE + Vector3(0, 0, 5.0))
	var on_edge = await _body_of(player, await _meet(player, HIM, 5.0), &"sword")
	await _frames(60)
	var skin = on_edge.pieces[0]
	skin.global_transform = Transform3D(Basis(Vector3.FORWARD, PI * 0.5), HERE + Vector3(0, 1.5, -4.0))
	skin.linear_velocity = Vector3.ZERO
	skin.angular_velocity = Vector3.ZERO
	await _frames(3)
	var stood: float = absf(skin.global_basis.y.y)
	await _frames(150)
	got["stood on its edge, then"] = [snappedf(stood, 0.01), snappedf(absf(skin.global_basis.y.y), 0.01), skin.tipped]
	ok["his skin doesn't stay standing on its edge"] = stood < 0.1 and absf(skin.global_basis.y.y) > 0.9
	for kind: StringName in [&"sword", &"shot", &"punch", &"explosion"]:
		_put(player, HERE + Vector3(0, 0, 5.0))
		var f = await _meet(player, HIM, 5.0)
		if kind == &"punch":   # (full)
			await _breathes_to(f, 0.5)
		elif kind == &"explosion":   # (in the air)
			await _breathes_to(f, 0.7)
			_combat().strike(f, &"sword", 1.0, _combat().center(f))
			await _frames(30)
		var nails = _rig(f).nails()
		var b = await _body_of(player, f, kind)
		await _frames(75)
		if b != null:   # (thrown a long way: till it lies)
			await _until(func() -> bool: return not is_instance_valid(b) or (b.pieces[0].linear_velocity.length() < 0.5 and b.pieces[0].middle().y - HERE.y < 0.9), 400)
		var flat := INF
		if b != null and is_instance_valid(b):
			flat = b.pieces[0].middle().y - HERE.y
		var spilt: int = nails.count() if is_instance_valid(nails) else 0
		if spilt > 0 and flat < INF and kind != &"explosion":   # (round it; a blast throws it far, with a trail of them)
			var by: Vector3 = b.pieces[0].middle()
			spilt = range(nails._is.size()).filter(func(i: int) -> bool: return nails._is[i] != 0 and nails._at[i].distance_to(by) < 7.0).size()
		got[kind] = [b != null, snappedf(flat, 0.01), spilt]
		if flat > 0.9 and flat < INF:
			got["it lies " + kind] = [b.pieces[0].global_position - HERE, b.pieces[0].global_basis, b.pieces[0].linear_velocity]
		ok["dead by " + kind] = b != null and flat < 0.9 and spilt >= 12
		if b != null and kind == &"explosion":
			var bits: int = await _shot_to_bits(player, b)
			got["bits"] = bits
			ok["it bursts in the end"] = bits >= 3
	_check_all("windbag: dead he's an empty skin on the floor with his nails round it", ok, got)

	# Blown up high in the air: his nails come down too, all of them.
	_put(player, HERE + Vector3(0, 0, 5.0))
	Volley.clear_all(tree)
	var up = await _meet(player, HIM, 5.0)
	var high = _rig(up).nails()
	var spills: int = _rig(up).spills
	up.global_position = HERE + Vector3(0, 30.0, 0)
	var falls = await _body_of(player, up, &"shot")
	falls.pieces[0].linear_velocity = Vector3.UP * 16.0
	var landed := [0, 0.0]
	for i in 330:
		await physics_frame
		if not is_instance_valid(high):   # (all of them gone already)
			break
		for n in high._is.size():
			landed[1] = maxf(landed[1], high._at[n].y - HERE.y if high._is[n] == WindbagNails.FLIES else 0.0)
	landed[0] = 0 if not is_instance_valid(high) else range(high._is.size()).filter(func(i: int) -> bool: return high._is[i] == WindbagNails.LIES).size()
	_check("windbag: dead high up in the air, the nails that spill out of him all come down and lie there", landed[1] > 30.0 and landed[0] >= spills, landed)

	# What he left goes by itself, also when he's only taken away.
	Volley.clear_all(tree)
	await _frames(3)
	var g = await _meet(player, HIM, 5.0)
	_rig(g).nails_lie_for = 0.5
	await _breathes_to(g, 1.0)
	await _frames(10)
	var lay: Array[int] = [_left_of_him()]
	Volley.clear_all(tree, [player])   # (somebody else's fight ends)
	await _frames(3)
	lay.append(_left_of_him())
	g.queue_free()
	await _frames(3)
	Volley.clear_all(tree, [player])   # (it ends after he's gone)
	await _frames(3)
	lay.append(_left_of_him())
	_check("windbag: gone before the fight ends, his nails and his air go with it all the same", lay[0] >= 2 and lay[1] == lay[0] and lay[2] == 0, lay)
	Volley.clear_all(tree)
	await _frames(5)
	var left: Array = tree.get_nodes_in_group("projectiles_left").filter(func(n) -> bool: return n is WindbagNails or n is WindbagAir)
	_check("windbag: his fight over, nothing of him is left", left.filter(func(n) -> bool: return not n.is_queued_for_deletion()).is_empty(), left.size())
	player.invulnerable = false
	await _over(player)
