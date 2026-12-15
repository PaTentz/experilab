extends "res://tests/smoke/second_shot.gd"
## The Winch, the second new enemy (docs/enemies_and_bosses_talk.md), and the shared cord it
## brought (Tether): the drag after a missed leap, the crash when you throw the corded one up, the
## snap, the fall when nobody is left, and the close-up hit that ends it.

const WINCH := "res://scenes/kit/winch.tscn"


## A HASP `gap` metres in front of you and a Winch up behind it, awake, the cord on (unless `tie` is off).
func _winch_at(player, at: Vector3, gap: float, tie := true, hasp_values := {}) -> Array:
	var f = await _hasp_at(player, at, gap, hasp_values)
	f.reflexes.reflexes.clear()
	var w = _spawn_fighter(at + Vector3(0, 7, -2), {}, WINCH)
	w.target = player
	f.notice()
	w.notice()
	f.brain_on = true
	f.moves.clear()   # (it walks and circles; it only attacks when the test says so)
	w.brain_on = true
	await _frames(3)
	if tie and w.tether.on != f:
		_check("winch: (its cord should be on the HASP by now)", false, [w.situation, w.tether.cord])
	return [f, w]


## A real leap; you step aside once it's in the air (or stay: `hit`). How far it is from you at its
## landing, and at each tenth of a second after, for a second. Its follow-ups are off.
func _leap_gaps(f, player, at: Vector3, stay := false) -> Array:
	var leap = f.def.moves[0].duplicate()
	leap.after_miss_chance = 0.0
	leap.followup_chance = 0.0
	f.start_move(leap)
	await _until(func() -> bool: return f.leaping(), 60)
	if not stay:
		_put(player, at + Vector3(3.5, 0.1, 8))
	await _hasp_stage(f, 3)
	var out := []
	for i in 10:
		out.append(Vector2(f.global_position.x - player.global_position.x, f.global_position.z - player.global_position.z).length())
		await _frames(6)
	return out


func _winch_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var Combat2 = _combat()
	var gun = player.gun
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var slot_was: int = player.arsenal.weapon
	player.invulnerable = true
	var at := Vector3(0, 300, 1100)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	await _frames(2)

	# Where it flies: about 7 m up, behind the HASPs as you see them, however they stand; it does you no harm.
	var duo: Array = await _winch_at(player, at, 12.0)
	var f = duo[0]
	var w = duo[1]
	_put(player, at + Vector3(0, 0.1, -14))   # (round to the other side: it goes round too)
	await _frames(240)
	var off: Vector3 = w.global_position - f.global_position
	_check("winch: it hovers about 7 m over its HASP, on the far side from you, and has no attacks",
		absf(off.y - 7.0) < 1.0 and off.z > 0.8 and off.z < 4.0 and absf(off.x) < 1.5 and w.def.moves.is_empty(), [off, w.def.moves.size()])
	await _crowd_free([f, w])

	# The drag: a leap that misses you is dragged about 5 m further off, not before a third of a second;
	# without a Winch it stays where it skidded to; a leap that hit you isn't dragged.
	var gaps := {}
	var drags := [0]
	for how: String in ["alone", "corded", "hit"]:
		if how == "alone":
			f = await _hasp_at(player, at, 8.0)
			f.reflexes.reflexes.clear()
			w = null
		else:
			duo = await _winch_at(player, at, 8.0)
			f = duo[0]
			w = duo[1]
			w.tether.dragged.connect(func(_x) -> void: drags[0] += 1)
		gaps[how] = await _leap_gaps(f, player, at, how == "hit")
		gaps[how + "_drags"] = drags[0]
		drags[0] = 0
		await _crowd_free([f, w] if w != null else [f])
		await _hitstop_over()
	var c: Array = gaps["corded"]
	var a: Array = gaps["alone"]
	_check("winch: a corded HASP's leap that misses you leaves it in reach for a third of a second, then the cord drags it 4 m or more further off; without a Winch, or when it hit you, nothing drags it",
		absf(c[3] - a[3]) < 0.4 and c[9] - a[9] > 3.0 and c[9] - c[3] > 3.0 and absf(a[9] - a[3]) < 1.0 and gaps["corded_drags"] == 1 and gaps["hit_drags"] == 0, gaps)

	# A wall behind it: the drag stops there.
	duo = await _winch_at(player, at, 8.0)
	f = duo[0]
	w = duo[1]
	var wall = _test_box(at + Vector3(-3.0, 5, 8), Vector3(0.5, 10, 40))   # (you step to its right: it's dragged left, into this)
	await _leap_gaps(f, player, at)
	_check("winch: a wall stops the drag", f.global_position.x > at.x - 2.8 and f.global_position.x < at.x - 1.2, f.global_position - at)
	wall.queue_free()
	await _crowd_free([f, w])

	# Pop, crash, punch: with the real pistol and the real fist.
	await _hold_weapon(player, W.slot_of(&"pistol"))
	duo = await _winch_at(player, at, 6.0)
	f = duo[0]
	w = duo[1]
	var crashes := [0]
	w.tether.crashed.connect(func(_x) -> void: crashes[0] += 1)
	await _second_ready(player, gun, at + Vector3(0, 0.1, 6), 0.0)
	_aim_at(player, Combat2.center(f))
	await _frames(2)
	gun.try_second()
	var popped: float = 200.0 - f.health.health
	var caught: bool = await _until(func() -> bool: return crashes[0] > 0, 90)
	var said: String = str(player.style.feed)
	var high: float = f.global_position.y - at.y
	var both: bool = f.is_down() and w.is_down()
	var took: float = 200.0 - f.health.health - popped
	await _hitstop_over()
	var landed: bool = await _until(func() -> bool: return w.is_on_floor() and f.is_on_floor(), 120)
	var beside: bool = w.global_position.y - at.y < 0.2 and f.global_position.y - at.y < 0.2
	var open_for := 0
	while f.is_down() and open_for < 240:
		await physics_frame
		open_for += 1
	var up_again: bool = await _until(func() -> bool: return w.global_position.y - at.y > 4.0, 240)
	_check("winch: Pop the HASP on its cord and it's reeled up into the Winch: 60 damage (120: the Pop marked it), both fall to the floor side by side, down; left alone they get up and the Winch flies off",
		popped > 0.0 and caught and high > 3.5 and both and is_equal_approx(took, 120.0) and landed and beside and open_for > 60 and open_for < 150 and up_again, [popped, caught, high, both, took, landed, beside, open_for, up_again, w.health.health])
	_check("winch: the crash is in the style feed", said.contains("CRASHED"), said)
	await _crowd_free([f, w])

	# Without the cord the Pop only throws it up.
	duo = await _winch_at(player, at, 6.0)
	f = duo[0]
	w = duo[1]
	w.tether._let_go()
	crashes[0] = 0
	w.tether.crashed.connect(func(_x) -> void: crashes[0] += 1)
	await _second_ready(player, gun, at + Vector3(0, 0.1, 6), 0.0)
	_aim_at(player, Combat2.center(f))
	await _frames(2)
	gun.try_second()
	var went_up: bool = f.conditions.has_id(&"launched")
	await _frames(100)
	_check("winch: while its cord is resting, a Pop only throws the HASP up", went_up and crashes[0] == 0 and not w.is_down(), [went_up, crashes[0]])
	await _crowd_free([f, w])

	# The snap: 60 damage on the core as it folds knocks it down, the cord is gone for 4 s, then it's back.
	duo = await _winch_at(player, at, 8.0, true, {"max_health": 5000.0})
	f = duo[0]
	w = duo[1]
	var snaps := [0]
	w.tether.snapped.connect(func(_x) -> void: snaps[0] += 1)
	f.force_move(&"leap")
	await _frames(20)
	f.receive_hit(Combat2.hit_info(&"hit", 45.0, f.get_weak_spot()[0]))
	var cut: bool = f.is_down() and w.tether.on == null and not w.is_down()
	await _hitstop_over()
	var gone := 0
	while w.tether.on == null and gone < 400:
		await physics_frame
		gone += 1
	_check("winch: knock its HASP down and the cord snaps, for 4 s; the Winch itself stays up", cut and snaps[0] == 1 and gone > 225 and gone < 260, [cut, snaps[0], gone])
	await _crowd_free([f, w])

	# Nobody left: it drops and stays down; somebody new comes: it's up again, with a cord on them.
	duo = await _winch_at(player, at, 10.0)
	f = duo[0]
	w = duo[1]
	f.health.take_damage(99999.0, f.global_position, false)
	await _frames(300)
	var lies: bool = w.is_down() and w.is_on_floor() and w.tether.lonely
	var f2 = await _hasp_at(player, at + Vector3(3, 0, 0), 10.0)
	f2.reflexes.reflexes.clear()
	f2.notice()
	var rose: bool = await _until(func() -> bool: return w.global_position.y - at.y > 5.0 and w.tether.on == f2, 400)
	_check("winch: its last HASP dead, it drops to the floor and lies there; another one comes and it's up and tied to that one", lies and rose, [lies, rose, w.situation])
	await _crowd_free([f, f2, w])

	# How it dies: a bullet only does its damage; one punch, cut or slam ends it and gives you 40 back, also
	# up in the air; with your health full you get no more than full.
	var ends := {}
	for how: String in ["hit", "punch", "slam"]:
		duo = await _winch_at(player, at, 10.0)
		f = duo[0]
		w = duo[1]
		player.health = 30.0
		player.healing.rally_amount = 0.0
		Combat2.strike_bare(w, StringName(how), 10.0, Combat2.center(w))
		ends[how] = [w.health.health, player.health]
		player.health = player.max_health
		await _crowd_free([f, w])
		await _hitstop_over()
	_check("winch: a bullet takes 10 of its 250; one punch or slam ends it and gives you 40 health",
		is_equal_approx(ends["hit"][0], 240.0) and is_equal_approx(ends["hit"][1], 30.0) and ends["punch"] == [0.0, 70.0] and ends["slam"] == [0.0, 70.0], ends)

	# Two Winches never hang on the same HASP.
	duo = await _winch_at(player, at, 8.0)
	f = duo[0]
	w = duo[1]
	var w2 = _spawn_fighter(at + Vector3(4, 7, -2), {}, WINCH)
	w2.target = player
	w2.notice()
	w2.brain_on = true
	await _frames(20)
	var alone2: bool = w2.tether.on == null and not w2.is_down()
	var f3 = await _hasp_at(player, at + Vector3(-5, 0, 0), 8.0)
	f3.reflexes.reflexes.clear()
	f3.notice()
	await _frames(20)
	_check("winch: two of them never tie themselves to the same HASP", alone2 and w.tether.on == f and w2.tether.on == f3, [alone2, w.tether.on, w2.tether.on])
	await _crowd_free([f, f3, w, w2])

	floor_box.queue_free()
	await _hold_weapon(player, slot_was)
	_put(player, was_at)
	player.invulnerable = inv


## Its fight: its own big room, one HASP and a Winch, then three and a Winch, playing by themselves.
func _winch_mode_checks() -> void:
	await _switch_mode(16, 20)
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var a = run.fight
	run.warmup_left = 0.01
	await _frames(5)
	var up := func() -> Array: return a.all_fighters().filter(func(x) -> bool: return not x.health.is_dead)
	var kinds := func() -> Array: return [up.call().filter(func(x) -> bool: return x.def.title == "Winch").size(), up.call().filter(func(x) -> bool: return x.def.title == "Hasp").size()]
	var first: Array = kinds.call()
	var right: bool = a.main_fighter() != null and a.main_fighter().def == Modes.get_mode(16).fighter
	await _winch_room_checks(player, a)
	var tel = root.get_node("Telemetry")
	var tel_run = tel._run if is_instance_valid(tel._run) else null
	tel._run = run   # (recording is off in tests: hooked by hand)
	tel._kit_boss()
	var d0: float = tel._run_stats.get("cord_drags", 0.0)
	for x in up.call():
		x.notice()
	# You stand about and step aside from every leap: the HASP does the rest by itself, and the cord drags.
	var drags := [0]
	for x in up.call():
		if x.tether != null:
			x.tether.dragged.connect(func(_y) -> void: drags[0] += 1)
	var leaps := [0, 0, 0]
	for x in up.call():
		if x.tether == null:
			x.move_started.connect(func(id) -> void: if id == &"leap": leaps[0] += 1)
			x.struck.connect(func(_h) -> void: leaps[1] += 1)
			x.knocked_down.connect(func(_h) -> void: leaps[2] += 1)
	var out_of_room := 0
	var dodged := false
	for i in 1500:
		await physics_frame
		for x in up.call():
			if x.leaping() and not dodged:
				dodged = true
				var side: Vector3 = x.global_basis.x * 4.0
				if absf(player.global_position.x + side.x) > 28.0 or absf(player.global_position.z + side.z) > 28.0:
					side = -side
				_put(player, player.global_position + side)
			elif x.tether == null and not x.leaping():
				dodged = false
		for x in up.call():
			var p: Vector3 = x.global_position - a.global_position
			if absf(p.x) > 32.5 or absf(p.z) > 32.5 or p.y < -0.5 or p.y > 23.0:
				out_of_room += 1
	var heard: float = tel._run_stats.get("cord_drags", 0.0) - d0
	tel._run = tel_run
	tel._kit = null
	_check("winch mode: one HASP and a Winch come first; in 25 s of you stepping aside most leaps that miss are dragged off, the recording hears each, and nobody leaves the room",
		first == [1, 1] and right and drags[0] >= 4 and drags[0] >= leaps[0] - leaps[1] - 2 and heard == float(drags[0]) and out_of_room == 0, [first, right, drags[0], heard, out_of_room, leaps])
	for x in up.call():
		x.health.take_damage(99999.0, x.global_position, false)
	await _until(func() -> bool: return up.call().size() == 4, 400)
	var second: Array = kinds.call()
	for x in up.call():
		if x.def.title == "Hasp":
			x.health.take_damage(99999.0, x.global_position, false)
	await _frames(150)
	var last: Array = up.call()
	var lies: bool = last.size() == 1 and last[0].is_down() and last[0].is_on_floor() and not a.won
	for x in last:
		x.health.take_damage(99999.0, x.global_position, false)
	await _frames(5)
	_check("winch mode: then three HASPs and a Winch; the HASPs dead, the Winch lies on the floor; it's won when that's dead too", second == [1, 3] and lies and a.won, [second, lies, a.won])
	Progress.beaten.erase("WINCH")
	await _mode_back(10)


## Its room (64 x 64 m, 24 high): closed, something to hook in reach from anywhere, the ledges you
## can stand on low enough for a HASP's leap (max_rise), the high things above where the Winch flies.
func _winch_room_checks(player, a) -> void:
	var space: PhysicsDirectSpaceState3D = a.get_world_3d().direct_space_state
	var open_at := []
	var no_hook := []
	# (Running, the level has merged its pieces: where they are is read from the scene itself.)
	var plan = load(a.scene_file_path).instantiate()
	var boxes := {}   # name: [place, size]
	for n in plan.get_node("Level").get_children():
		if n.get("size") is Vector3:
			boxes[String(n.name)] = [a.global_position + n.position, n.size]
	plan.free()
	var hooks: Array = boxes.keys().filter(func(k: String) -> bool: return k.contains("Hook"))
	for x in range(-30, 31, 10):
		for z in range(-30, 31, 10):
			for y: float in [1.7, 11.0, 22.0]:
				var from: Vector3 = a.global_position + Vector3(x + 0.8, y, z + 0.8)
				for way: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3(1, 1, 0), Vector3(0, 1, -1), Vector3(-1, 1, 1)]:
					var ray := PhysicsRayQueryParameters3D.create(from, from + way * 120.0, 1)
					ray.hit_from_inside = true
					if space.intersect_ray(ray).is_empty():
						open_at.append([from, way])
				# A hook post in the hook's reach that you can see from here.
				var seen := false
				for h in hooks:
					var to: Vector3 = boxes[h][0] + Vector3.UP * 0.3
					var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to + (to - from).normalized() * 0.4, 1))
					if from.distance_to(to) <= player.grapple.grapple_range and not r.is_empty() and (r["position"] as Vector3).distance_to(to) < 1.0:
						seen = true
				if not seen:
					no_hook.append(from)
	_check("winch room: closed all round, and a hook post in reach and in sight from nearly anywhere (9 in 10 of the spots, all of them up high)",
		open_at.is_empty() and hooks.size() == 6 and no_hook.size() <= 14 and no_hook.all(func(p: Vector3) -> bool: return p.y < 5.0), [open_at.slice(0, 3), hooks.size(), no_hook.size(), no_hook])
	# The high things leave the Winch's flying height free.
	var high: Array = boxes.keys().filter(func(k: String) -> bool: return k.begins_with("Beam") or k.begins_with("HangHook"))
	var low: Array = high.filter(func(k: String) -> bool: return boxes[k][0].y - a.global_position.y < 12.0)
	_check("winch room: what hangs is well above the Winch", high.size() == 11 and low.is_empty(), [high.size(), low])
	# On each ledge a HASP still comes for you.
	var leap = null
	for f in a.all_fighters():
		if f.tether == null:
			leap = f
	var was: Vector3 = player.global_position
	var got := {}
	for id: String in ["LedgeNorth", "LedgeWest", "LedgeEast", "Roof"]:
		var top: Vector3 = boxes[id][0] + Vector3.UP * (boxes[id][1].y + 0.05)
		var began := [0, 0]
		var on_start := func(m) -> void: began[0] += 1 if m == &"leap" else 0
		var on_hit := func(_h) -> void: began[1] += 1
		leap.move_started.connect(on_start)
		leap.struck.connect(on_hit)
		leap.notice()
		_put(player, top)
		for i in 1200:
			await physics_frame
			if began[1] > 0:
				break
		got[id] = began + [snappedf(player.global_position.y - a.global_position.y, 0.1)]
		leap.move_started.disconnect(on_start)
		leap.struck.disconnect(on_hit)
	_check("winch room: standing on any ledge, or the roof, a HASP's leap still hits you", got.values().all(func(v: Array) -> bool: return v[1] > 0), got)
	_put(player, was)
	await _frames(5)
