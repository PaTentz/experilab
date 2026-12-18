extends "res://tests/smoke/whole.gd"
## The first boss, its first body (docs/enemies_and_bosses_talk.md): every swing says from its first moment whether you
## can parry it, a wide flying cut you can send back, and it keeps up with you.

const BLADE_BOSS := "res://scenes/kit/blade.tscn"
const CAN_PARRY: Array[StringName] = [&"side", &"tall", &"behind", &"rush"]
const ONLY_DODGE: Array[StringName] = [&"side_big", &"tall_big"]


func _blade_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var here := at + Vector3(0, 0.1, 3.5)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	player.invulnerable = false

	# Each swing, stood in: what it costs, and what its body shows while it winds up.
	var cost := {}
	var shows := {}
	for id: StringName in CAN_PARRY + ONLY_DODGE:
		var f = await _beast_at(player, BLADE_BOSS, at, 12.0 if id == &"rush" else 3.5)
		f.reflexes.reflexes.clear()
		var rig = f.get_node("Body/Rig")
		var seen := {"hands": 0.0, "heat": 0.0, "wind_up": 0.0, "danger": f._by_id[id].hits[0].flags & 6 == 6}
		cost[id] = await _through(player, f, id, func(who) -> void:
			if who.stage == 1:
				seen["hands"] = maxf(seen["hands"], rig._shown["both"])
				seen["heat"] = maxf(seen["heat"], rig._shown["heat"])
				seen["wind_up"] = who._anim.current_animation_position)
		shows[id] = seen
		await _crowd_free([f])
	_check("the blade: standing in any of its swings costs you, the ones you can only dodge about twice as much",
		CAN_PARRY.all(func(id) -> bool: return cost[id] > 15.0 and cost[id] < 30.0) and ONLY_DODGE.all(func(id) -> bool: return cost[id] >= 39.0), cost)
	_check("the blade: one you can only dodge shows it all the way (both hands, the blade burning, over twice the wind-up); one you can parry never does",
		CAN_PARRY.all(func(id) -> bool: return not shows[id]["danger"] and shows[id]["hands"] < 0.05 and shows[id]["heat"] < 0.3 and shows[id]["wind_up"] < 0.55)
		and ONLY_DODGE.all(func(id) -> bool: return shows[id]["danger"] and shows[id]["hands"] > 0.95 and shows[id]["heat"] > 0.9 and shows[id]["wind_up"] > 0.9), shows)

	# The flat ones go over a slide.
	var under := {}
	for id: StringName in [&"side", &"side_big", &"tall", &"tall_big"]:
		var f = await _beast_at(player, BLADE_BOSS, at, 3.5)
		f.reflexes.reflexes.clear()
		var slid := [false]
		under[id] = [await _through(player, f, id, func(who) -> void:
			if who.stage == 1 and not player.sliding:
				player.global_position = here + Vector3(-3, 0, 0)
				player.velocity = Vector3(15, 0, 0)
			Input.action_press("slide")
			if who.stage == 2:
				slid[0] = slid[0] or (player.sliding and player.collider.shape.height < 1.0)
				who.global_position = at   # (it led you, sliding: for the blow both are held in front of each other)
				who.rotation.y = PI
				player.global_position = at + Vector3(0, 0.02, 2.8)), slid[0]]
		Input.action_release("slide")
		player.velocity = Vector3.ZERO
		await _crowd_free([f])
		await _frames(20)
	_check("the blade: you slide under its flat swings, not under the tall ones", under[&"side"] == [0.0, true] and under[&"side_big"] == [0.0, true] and [&"tall", &"tall_big"].all(func(id) -> bool: return under[id][0] > 15.0 and under[id][1]), under)

	# Your parry: it opens for a moment, and a rip takes a bite, not its life. The other kind can't be met with a fist.
	var parried := {}
	for id: StringName in CAN_PARRY + ONLY_DODGE:
		var f = await _beast_at(player, BLADE_BOSS, at, 12.0 if id == &"rush" else 3.5)
		f.reflexes.reflexes.clear()
		await _frames(40)
		var pressed := [false]
		var lost := await _through(player, f, id, func(who) -> void:
			_aim_at(player, who.global_position + Vector3.UP * 1.5)
			if not pressed[0] and ((who._glinted and who.parry_now() > 0.0) or (ONLY_DODGE.has(id) and who.stage == 2)):
				pressed[0] = true
				player.melee.punch())
		await _frames(3)
		var row := {"lost": lost, "pressed": pressed[0], "down": f.is_down(), "for": snappedf(f._flinch_left, 0.1), "counted": float(f.habits._t.get("parries", 0.0)) > 0.5}
		if id == &"side":
			var hp: float = f.health.health
			player.melee._rip(f)
			row["rip"] = snappedf(hp - f.health.health, 0.01)
			row["lives"] = not f.health.is_dead
		parried[id] = row
		await _hitstop_over()
		await _crowd_free([f])
	_check("the blade: your parry stops every swing that can be parried and opens it for under a second; the others go through it",
		CAN_PARRY.all(func(id) -> bool: return parried[id]["pressed"] and parried[id]["down"] and parried[id]["lost"] == 0.0 and parried[id]["for"] < 1.0 and parried[id]["counted"])
		and ONLY_DODGE.all(func(id) -> bool: return parried[id]["pressed"] and not parried[id]["down"] and parried[id]["lost"] >= 39.0), parried)
	_check("the blade: a rip takes 3 of its health at most, it lives", parried[&"side"]["rip"] == 3.0 and parried[&"side"]["lives"], parried[&"side"])

	# What it learns: you always parry, so the ones you can't come more.
	var f = await _beast_at(player, BLADE_BOSS, at, 3.5)
	var share := {}
	for how: String in ["", "parries", "dodges"]:
		f.habits._t.clear()
		for i in 4 if how != "" else 0:
			f.habits.answered(how)
		var n := 0
		for i in 600:
			var m = load("res://scripts/kit/move_picker.gd").pick_followup(f._by_id[&"side"], f._by_id, f.rng, {}, f.habits.current())
			n += 1 if ONLY_DODGE.has(m.id) else 0
		share[how] = n / 600.0
	_check("the blade: always parry and the swings you can only dodge come more, always dodge and they come less", share["parries"] > share[""] + 0.12 and share["dodges"] < share[""] - 0.08, share)
	await _crowd_free([f])

	await _flying_cut_checks(player, at)
	floor_box.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


func _flying_cut_checks(player, at: Vector3) -> void:
	var out := {}
	var tall := 0.0
	for how: String in ["stand", "near its end", "past its end", "slide", "jump", "parry", "parry its end"]:
		var f = await _beast_at(player, BLADE_BOSS, at, 14.0)
		f.reflexes.reflexes.clear()
		await _frames(30)
		player.health = player.max_health
		var hp: float = f.health.health
		f.force_move(&"cut")
		var shot = null
		await _until(func() -> bool: return get_nodes_in_group("kit_shots").any(func(s) -> bool: return s.shooter == f), 90)
		for s in get_nodes_in_group("kit_shots"):
			shot = s if s.shooter == f else shot
		var aside := {"near its end": 2.2, "past its end": 4.0, "parry its end": 2.0}.get(how, 0.0) as float
		_put(player, at + Vector3(aside, 0.1, 14.0))
		if how == "slide":
			player.global_position.x = -3.0 + at.x
			player.velocity = Vector3(15, 0, 0)
			Input.action_press("slide")
		var sent := false
		for i in 120:
			if not is_instance_valid(shot) or shot._ended:
				break
			if how == "jump":
				player.global_position.y = at.y + 2.2
				player.velocity = Vector3.ZERO
			if how == "slide":
				player.global_position.x = at.x
				tall = player.collider.shape.height
			if how.begins_with("parry") and not sent:
				_aim_at(player, f.global_position + Vector3.UP * 1.5)
				if player.melee._active <= 0.0 and shot.nearest(player.camera.global_position).distance_to(player.camera.global_position) < 3.0:
					player.melee.punch()
				sent = shot.is_parried
			await physics_frame
		Input.action_release("slide")
		await _frames(3)
		out[how] = [snappedf(player.max_health - player.health, 0.1), sent, snappedf(hp - f.health.health, 0.01)]
		await _hitstop_over()
		player.velocity = Vector3.ZERO
		for s in get_nodes_in_group("kit_shots"):
			s.queue_free()
		await _crowd_free([f])
		await _frames(30)
	_check("flying cut: it hits you anywhere along its length and not past its end; slide under it, jump over it",
		out["stand"][0] > 20.0 and out["near its end"][0] > 20.0 and out["past its end"][0] == 0.0 and out["slide"][0] == 0.0 and tall < 1.0 and out["jump"][0] == 0.0, out)
	_check("flying cut: your fist sends it back, from its middle or near its end, and it hurts the one who cut it",
		["parry", "parry its end"].all(func(h: String) -> bool: return out[h][1] and out[h][0] == 0.0 and out[h][2] > 0.0), out)


## The fight itself: it's alone in a round room, and at your speeds (run 15, slides at 25 and more) you don't lose it.
func _blade_mode_checks() -> void:
	var player = await _switch_mode(29, 20)
	var ar = get_first_node_in_group("fight_arenas")
	var run = get_first_node_in_group("run")
	run.warmup_left = 0.01
	await _until(func() -> bool: return not ar.all_fighters().is_empty() and ar.all_fighters()[0].brain_on, 200)
	var f = ar.all_fighters()[0]
	_check("the blade: alone in its room, a boss with its bar", ar.all_fighters().size() == 1 and ar.has_boss() and f.def.tier == 3)
	var tps := Engine.physics_ticks_per_second
	var out := {}
	for pace: float in [15.0, 27.0]:
		f.notice_if_idle()
		player.max_health = 1.0e6
		player.health = 1.0e6
		_put(f, ar.global_position + Vector3(0, 0.1, -24))
		_put(player, ar.global_position + Vector3(0, 0.1, 24))
		var way := PackedVector3Array()
		for i in 24:
			way.append(ar.global_position + Vector3(sin(i * TAU / 24.0), 0, cos(i * TAU / 24.0)) * 24.0)
		var i := 0
		var near := 0
		var first := -1.0
		var tried := {}
		var idle := 0.0
		var longest := 0.0
		for t in 20 * tps:
			i = _run_on(player, way, i, pace)
			await physics_frame
			if f._dist() < 8.0:
				near += 1
				first = float(t) / tps if first < 0.0 else first
			if f.move != null:
				tried[f.move.id] = true
			idle = 0.0 if f.move != null else idle + 1.0 / tps
			longest = maxf(longest, idle)
		out[pace] = {"first near": snappedf(first, 0.1), "near": snappedf(float(near) / (20 * tps), 0.01), "lost": 1.0e6 - player.health, "moves": tried.size(), "longest quiet": snappedf(longest, 0.1)}
	_check("the blade: run laps at 15 or at 27 m/s and it's on you within 4 s, hits you, and never goes quiet for 2 s",
		out.values().all(func(r: Dictionary) -> bool: return r["first near"] >= 0.0 and r["first near"] < 4.0 and r["near"] > 0.2 and r["lost"] > 20.0 and r["longest quiet"] < 2.0), out)
	await _mode_back()
