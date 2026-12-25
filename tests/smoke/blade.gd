extends "res://tests/helpers/fight_suite.gd"
## The first boss, its first body (docs/design/enemies_and_bosses_talk.md): every swing says from its first moment whether you
## can parry it, a wide flying cut you can send back, and it keeps up with you.

const BLADE_BOSS := "res://scenes/enemies/blade.tscn"
const CAN_PARRY: Array[StringName] = [&"side", &"tall", &"back", &"side_next", &"tall_next", &"behind", &"rush"]
const SENDS_A_CUT: Array[StringName] = [&"side", &"tall", &"back", &"side_next", &"tall_next", &"behind", &"side_big", &"tall_big"]   # (only the cut that flies off the blade hurts)
const ONLY_DODGE: Array[StringName] = [&"side_big", &"tall_big"]


func sections() -> Array:
	return [
		section("blade", "The Blade: every swing, what it costs you and what gets you out of it", func() -> void: await _blade_checks(_p())).on_main(),
		section("bladebody", "The Blade goes first and its body is dragged after it, without shaking", func() -> void: await _body_drag_checks(_p())),
		section("bladehook", "The Blade parries your hook unless it's open", func() -> void: await _hook_parry_checks(_p())),
		section("bladelab", "The Blade's settings in the Lab each do what they say", func() -> void: await _blade_lab_checks(_p())),
		section("bladeearned", "Only the right answer hurts the Blade; cut on and it parries you", func() -> void: await _earned_checks(_p())),
		section("bladeanswers", "The Blade answers what you did to get out of the way: a dash, a jump, a slide", func() -> void: await _answer_checks(_p())).on_main(),
		section("bladeline", "The line its red tall cut leaves: it burns, blades come up, a scar stays", func() -> void: await _line_checks(_p())).on_main(),
		section("bladeshapes", "The Blade's shapes from far off: the cross, the wheel, the cut as wide as the hall", func() -> void: await _shape_checks(_p())).on_main(),
		section("bladeside", "The Blade learns which side you always dash to", func() -> void: await _side_checks(_p())).on_main(),
		section("attackcolors", "The colour of an attack means the same for everybody: red is only dodge", func() -> void: await _attack_color_checks(_p())),
		section("openlight", "A boss that lies open is lit light blue for exactly that long", func() -> void: await _open_light_checks(_p())).on_main(),
		section("edgelight", "Before a blow you can parry, the edge that will hit you fills with light", func() -> void: await _edge_light_checks(_p())).on_main(),
		section("fallcuts", "The Blade's cuts mark the fall's wall and light the room", func() -> void: await _fall_cut_checks()).on_main(),
		section("bladepurple", "The Blade's own colour is purple in every phase; red only for what you can only dodge", func() -> void: await _purple_checks()).on_main(),
		section("hitparts", "Your hits land on the Blade's body, wherever that is", func() -> void: await _hit_parts_checks()).on_main(),
		section("guardhits", "A perfect guard hits like one slash of yours", func() -> void: await _guard_hits_checks(_p())).on_main(),
		section("blademode", "The Blade's fight: alone in its hall, and you don't lose it at your speeds", func() -> void: await _blade_mode_checks()).on_main(),
		section("bladeending", "Half its health gone: the hall comes down, and it goes on in the shaft", func() -> void: await _ending_checks()).on_main(),
		section("bladehall", "The way in: it cuts through the wall, and its cuts stay there from try to try", func() -> void: await _hall_checks()).on_main(),
		section("bladefall", "Phase 2 is the same boss, to the last move and number", func() -> void: await _fall_checks()).on_main(),
		section("bladerally", "The rally: parry it and it answers, faster each time", func() -> void: await _rally_checks(_p())).on_main(),
		section("bladedark", "Phase 3: it sheds its hide and it gets dark", func() -> void: await _dark_checks()).on_main(),
	]


# It can only do this one: nothing follows it, and no cut from the one before is still in the air.
func _just_this(f, id: StringName) -> void:
	for s in _shots():
		s.free()
	f.reflexes.reflexes.clear()
	for m in f.def.moves:
		if m.id != id:
			f.blocked[m.id] = true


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
		_just_this(f, id)
		var rig = f.get_node("Body/Rig")
		var seen := {"hands": 0.0, "heat": 0.0, "wind_up": 0.0, "danger": (f._by_id[id].volleys[0].shot if SENDS_A_CUT.has(id) else f._by_id[id].hits[0]).flags & 6 == 6}
		cost[id] = await _through(player, f, id, func(who) -> void:
			if who.stage == 1:
				seen["hands"] = maxf(seen["hands"], rig._shown["both"])
				seen["heat"] = maxf(seen["heat"], rig._shown["heat"])
				seen["wind_up"] = who._anim.current_animation_position)
		await _frames(10)
		cost[id] = player.max_health - player.health
		shows[id] = seen
		await _crowd_free([f])
	_check("the blade: standing in any of its swings costs you once: the flying cut (25, a red one 50); the rush hits with the blade (30)",
		CAN_PARRY.all(func(id) -> bool: return is_equal_approx(cost[id], 30.0 if id == &"rush" else 25.0)) and ONLY_DODGE.all(func(id) -> bool: return is_equal_approx(cost[id], 50.0)), cost)
	_check("the blade: one you can only dodge shows it all the way (both hands, the blade burning, over twice the wind-up); one you can parry never does",
		CAN_PARRY.all(func(id) -> bool: return not shows[id]["danger"] and shows[id]["hands"] < 0.05 and shows[id]["heat"] == 0.0 and shows[id]["wind_up"] < 0.55)
		and ONLY_DODGE.all(func(id) -> bool: return shows[id]["danger"] and shows[id]["hands"] > 0.95 and shows[id]["heat"] > 0.9 and shows[id]["wind_up"] > 0.9), shows)

	# The flat ones go over a slide.
	var under := {}
	for id: StringName in [&"side", &"side_big", &"tall", &"tall_big"]:
		var f = await _beast_at(player, BLADE_BOSS, at, 3.5)
		_just_this(f, id)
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
				player.velocity = Vector3(0, 0, player.velocity.length())   # (sliding straight away from it: its cut is aimed where you go)
				player.global_position = at + Vector3(0, 0.02, 2.8)), slid[0]]
		Input.action_release("slide")
		player.velocity = Vector3.ZERO
		await _crowd_free([f])
		await _frames(20)
	_check("the blade: you slide under its flat swings, not under the tall ones", under[&"side"] == [0.0, true] and under[&"side_big"] == [0.0, true] and [&"tall", &"tall_big"].all(func(id) -> bool: return under[id][0] >= 25.0 and under[id][1]), under)

	# Your parry: it opens for a moment, and a rip takes a bite, not its life. The other kind can't be met with a fist.
	var parried := {}
	for id: StringName in CAN_PARRY + ONLY_DODGE:
		var f = await _beast_at(player, BLADE_BOSS, at, 12.0 if id == &"rush" else 3.5)
		_just_this(f, id)
		await _frames(40)
		var pressed := [false]
		var seen := [0]   # (frames since the glint: the rush is met a moment after it; on its very first frame is a hair too soon, 0.2 s before the blow)
		var lost := await _through(player, f, id, func(who) -> void:
			_aim_at(player, who.global_position + Vector3.UP * 1.5)
			seen[0] += 1 if who.parry_window.open else 0
			if not pressed[0] and ((seen[0] > (5 if id == &"rush" else 0) and who.parry_now() > 0.0) or (ONLY_DODGE.has(id) and who.stage == 2)):
				pressed[0] = true
				player.fist.punch())
		await _frames(3)
		var row := {"lost": lost, "pressed": pressed[0], "down": f.is_down(), "for": snappedf(f._flinch_left, 0.1), "counted": float(f.habits._t.get("parries", 0.0)) > 0.5}
		if id == &"side":
			var hp: float = f.health.health
			player.fist._rip(f)
			row["rip"] = snappedf(hp - f.health.health, 0.01)
			row["lives"] = not f.health.is_dead
		parried[id] = row
		await _hitstop_over()
		await _crowd_free([f])
	_check("the blade: your parry stops every swing that can be parried and opens it for 1.4 seconds; the others go through it",
		CAN_PARRY.all(func(id) -> bool: return parried[id]["pressed"] and parried[id]["down"] and parried[id]["lost"] == 0.0 and parried[id]["for"] > 1.2 and parried[id]["for"] < 1.5 and parried[id]["counted"])
		and ONLY_DODGE.all(func(id) -> bool: return parried[id]["pressed"] and not parried[id]["down"] and parried[id]["lost"] >= 50.0), parried)
	_check("the blade: a rip into that opening takes what a rip takes of it (Rip Most, 30), it lives", parried[&"side"]["rip"] == 30.0 and parried[&"side"]["lives"], parried[&"side"])

	# What it learns: you always parry, so the ones you can't come more. Dodging never buys you easier ones.
	var f = await _beast_at(player, BLADE_BOSS, at, 3.5)
	var share := {}
	for how: String in ["", "parries", "dodges"]:
		f.habits._t.clear()
		for i in 4 if how != "" else 0:
			f.habits.answered(how)
		var n := 0
		for i in 600:
			var m = load("res://scripts/enemies/moves/move_picker.gd").pick_followup(f._by_id[&"side"], f._by_id, f.rng, {}, f.habits.current())
			n += 1 if ONLY_DODGE.has(m.id) else 0
		share[how] = n / 600.0
	_check("the blade: always parry and the swings you can only dodge come more; always dodge and they come no less", share["parries"] > share[""] + 0.12 and share["dodges"] > share[""] - 0.06 and share[""] > 0.35, share)
	await _crowd_free([f])

	await _flying_cut_checks(player, at)
	await _cuts_from_swings_checks(player, at)
	floor_box.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


func _flying_cut_checks(player, at: Vector3) -> void:
	var out := {}
	var tall := 0.0
	for how: String in ["stand", "near its end", "past its end", "slide", "jump", "parry", "parry its end"]:
		var f = await _beast_at(player, BLADE_BOSS, at, 14.0)
		_just_this(f, &"cut")
		await _frames(30)
		player.health = player.max_health
		var hp: float = f.health.health
		f.force_move(&"cut")
		var shot = null
		await _until(func() -> bool: return _shots().any(func(s) -> bool: return s.shooter == f), 90)
		for s in _shots():
			shot = s if s.shooter == f else shot
		var aside := {"near its end": 2.2, "past its end": 4.0, "parry its end": 2.0}.get(how, 0.0) as float
		_put(player, at + Vector3(aside, 0.1, 14.0))
		if how == "slide":
			player.global_position.x = -3.0 + at.x
			player.velocity = Vector3(15, 0, 0)
			Input.action_press("slide")
		var sent := false
		for i in 120:
			if not is_instance_valid(shot) or shot.ended:
				break
			if how == "jump":
				player.global_position.y = at.y + 2.2
				player.velocity = Vector3.ZERO
			if how == "slide":
				player.global_position.x = at.x
				tall = player.collider.shape.height
			if how.begins_with("parry") and not sent:
				_aim_at(player, f.global_position + Vector3.UP * 1.5)
				if player.fist._active <= 0.0 and shot.nearest(player.camera.global_position).distance_to(player.camera.global_position) < 3.0:
					player.fist.punch()
				sent = shot.is_parried
			await physics_frame
		Input.action_release("slide")
		await _frames(3)
		out[how] = [snappedf(player.max_health - player.health, 0.1), sent, snappedf(hp - f.health.health, 0.01)]
		await _hitstop_over()
		player.velocity = Vector3.ZERO
		for s in _shots():
			s.queue_free()
		await _crowd_free([f])
		await _frames(30)
	_check("flying cut: it hits you anywhere along its length and not past its end; slide under it, jump over it",
		out["stand"][0] > 20.0 and out["near its end"][0] > 20.0 and out["past its end"][0] == 0.0 and out["slide"][0] == 0.0 and tall < 1.0 and out["jump"][0] == 0.0, out)
	_check("flying cut: your fist sends it back, from its middle or near its end, and it hurts the one who cut it",
		["parry", "parry its end"].all(func(h: String) -> bool: return out[h][1] and out[h][0] == 0.0 and out[h][2] > 0.0), out)


## Every swing lets its cut go, in its own shape; it comes in behind it; a string goes on from where the blade is.
func _cuts_from_swings_checks(player, at: Vector3) -> void:
	var out := {}
	for id: StringName in [&"side", &"tall", &"back", &"side_next", &"tall_next", &"behind", &"side_big", &"tall_big"]:
		var f = await _beast_at(player, BLADE_BOSS, at, 12.0)
		_just_this(f, id)
		f.force_move(id)
		var made = null
		for i in 100:
			f.global_position = at   # (it would come at you: here only its cut does)
			f.velocity = Vector3.ZERO
			for s in _shots():
				if s.shooter == f and made == null:
					made = s
					out[id] = {"slant": s.def.slant, "send_back": s.parryable(), "block": s.blockable(), "red": s.def.color.r > s.def.color.b + 0.5}
			await physics_frame
		out[id]["lost"] = player.max_health - player.health
		player.health = player.max_health
		await _crowd_free([f])
	_check("the blade: what its swings cut flies on at you, lying as the swing did; pale ones can be sent back, the burning ones can't be sent back or blocked",
		out.size() == 8 and out.keys().all(func(id) -> bool: return (out[id]["slant"] == 90.0) == String(id).begins_with("tall") and out[id]["send_back"] != ONLY_DODGE.has(id) and out[id]["block"] == out[id]["send_back"] and out[id]["red"] == ONLY_DODGE.has(id) and out[id]["lost"] >= (30.0 if ONLY_DODGE.has(id) else 15.0)), out)

	await _only_the_cut_checks(player, at)
	await _string_checks(player, at)
	await _turning_checks(player, at)


# A string you only watch: how far apart its blows fall, how close behind its cuts it comes, and never two cuts coming at once.
## The blade of a swing that sends a cut does nothing to you; the cut does, once, from right up against it to far off.
func _only_the_cut_checks(player, at: Vector3) -> void:
	var lost := {}
	var through := {}
	for id: StringName in SENDS_A_CUT:
		for d: float in [1.2, 2.0, 3.0, 4.5, 0.0]:   # (0: at 2 m, its cut taken away the moment it's there: only the blade is left)
			var f = await _beast_at(player, BLADE_BOSS, at, 2.0 if d == 0.0 else d)
			_just_this(f, id)
			await _frames(10)
			player.health = player.max_health
			player.velocity = Vector3.ZERO
			f.force_move(id)
			var inside := false
			var edge = f.hit_shape(&"Edge")
			for i in 150:
				if f.move == null or f.stage == 3:
					break
				f.global_position = at
				f.velocity = Vector3.ZERO
				for s in _shots():
					if d == 0.0 and s.shooter == f:
						s.free()
				inside = inside or (f.stage == 2 and not edge.players_inside().is_empty())
				await physics_frame
			await _frames(10)
			if d == 0.0:
				through[id] = [inside, player.max_health - player.health]
			else:
				lost["%s %.1f" % [id, d]] = player.max_health - player.health
			await _crowd_free([f])
	_check("the blade: from 1.2 to 4.5 m a swing hits you exactly once, with its flying cut (25, red 50)",
		lost.size() == 32 and lost.keys().all(func(k: String) -> bool: return is_equal_approx(lost[k], 50.0 if k.contains("big") else 25.0)), lost)
	_check("the blade: the blade of a swing that sends a cut goes right through you and does nothing",
		through.size() == 8 and through.values().all(func(r: Array) -> bool: return r[0] and r[1] == 0.0), through)
	# It glints 0.2 s before it's on you, close (the blade) or far (the cut itself): guard or punch at the glint and it's open. A red one never glints; dash through it late and it's open.
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	var got := {}
	var seen := []
	var slips := [0]
	var slip := func() -> void: slips[0] += 1
	player.perfect_dodged.connect(slip)
	var note := func(who, node, left: float) -> void: seen.append([who, node.is_in_group("shots"), left])
	var events = load("res://scripts/enemies/fighter/fighters.gd").events   # (not by its name: this file is read before the game's own parts are there)
	events.glint.connect(note)
	for id: StringName in [&"side", &"tall_next", &"side_big"]:
		for d: float in [1.3, 3.0, 13.0]:
			for how: String in (["late dash"] if ONLY_DODGE.has(id) else ["guard", "punch"]):
				var f = await _beast_at(player, BLADE_BOSS, at, d)
				_just_this(f, id)
				player.sword.guard._lowered = 9.0
				player.health = player.max_health
				player.velocity = Vector3.ZERO
				await _frames(30)
				seen.clear()
				slips[0] = 0
				f.force_move(id)
				var did := false
				var open := false
				for i in 170:
					if not did:
						f.global_position = at
						f.velocity = Vector3.ZERO
					_aim_at(player, f.global_position + Vector3.UP * 1.5)
					if how == "late dash":
						for s in _shots():
							if not did and s.shooter == f and s.global_position.distance_to(player.global_position + Vector3.UP) < 2.6:
								did = true
								player.dash.charges = 3.0
								player.dash.start(player.velocity, (f.global_position - player.global_position).normalized())
					elif not did and not seen.is_empty():
						did = true
						if how == "guard":
							player.sword.force_guard = true
						else:
							player.fist.punch()
					await physics_frame
					open = open or f.is_down()
					if open:
						break
				player.sword.force_guard = false
				player.velocity = Vector3.ZERO
				got["%s %.1f m, %s" % [id, d, how]] = {"did": did, "open": open, "lost": player.max_health - player.health, "last moment": slips[0], "glints": seen.size(), "on the cut": not seen.is_empty() and seen[0][1]}
				await _hitstop_over()
				await _crowd_free([f])
				_clear("shots")
				await _frames(20)
	events.glint.disconnect(note)
	player.perfect_dodged.disconnect(slip)
	_check("the blade: a swing's cut glints once as you can parry it, close on the blade, far off on the cut itself; a guard or a punch at the glint costs you nothing and opens it; a red one never glints, and a dash through it at the last moment saves you but doesn't open it",
		got.size() == 15 and got.keys().all(func(k: String) -> bool:
			var g: Dictionary = got[k]
			return g["did"] and g["open"] == not k.contains("dash") and g["last moment"] == int(k.contains("dash")) and g["lost"] == 0.0 and g["glints"] == (0 if k.contains("dash") else 1) and g["on the cut"] == (k.contains("13.0") and not k.contains("dash"))), got)


func _string_checks(player, at: Vector3) -> void:
	var f = await _beast_at(player, BLADE_BOSS, at, 11.0)
	f.reflexes.reflexes.clear()
	player.max_health = 1.0e6
	player.health = 1.0e6
	var chances := {}
	for m in f.def.moves:
		chances[m] = m.followup_chance
		m.followup_chance = 1.0
		if not String(m.id).begins_with("side") and not String(m.id).begins_with("tall") and m.id != &"back":
			f.blocked[m.id] = true
	f.blocked[&"side_big"] = true
	f.blocked[&"tall_big"] = true
	var blows := []
	var clock := [0.0]
	f.move_started.connect(func(_id: StringName) -> void: blows.append([clock[0] + f.timeline(_id).acts_at, _id]))
	f.force_move(&"side")
	var most := 0
	var near_at := -1.0
	var first_cut := -1.0
	for i in 60 * 5:
		clock[0] += 1.0 / 60.0
		most = maxi(most, f.shots_coming())
		if first_cut < 0.0 and most > 0:
			first_cut = clock[0]
		if near_at < 0.0 and f.distance() < 3.6:
			near_at = clock[0]
		await physics_frame
	var gaps := []
	for i in range(1, blows.size()):
		gaps.append(snappedf(blows[i][0] - blows[i - 1][0], 0.01))
	_check("the blade: in a string a blow falls every half second or so, never faster than a guard can follow (0.45 s)", gaps.size() >= 6 and gaps.all(func(g: float) -> bool: return g >= 0.45 and g <= 0.62), [gaps, blows.map(func(b) -> StringName: return b[1])])
	_check("the blade: from 11 m it's on you within 1.3 s, right behind its first cut; never two of its cuts coming at you at once", near_at > 0.0 and near_at < 1.3 and first_cut > 0.0 and near_at > first_cut and most == 1, {"first cut": first_cut, "on you": near_at, "most cuts at once": most})
	for m in chances:
		m.followup_chance = chances[m]
	player.max_health = 100.0
	player.health = 100.0
	await _crowd_free([f])


# You dash and strafe round it, close: it comes round to you with weight, never jerking one way and back (its body looked jittery).
func _turning_checks(player, at: Vector3) -> void:
	var light := await _round_it(player, at, {"turn_ease": 0.0})
	var heavy := await _round_it(player, at, {})
	_check("the blade: however you dash round it, it never twitches one way and back in a tick (without its weight it does), or shivers, and it still comes round to you",
		light["twitches"] > 3 and heavy["twitches"] == 0 and heavy["shivers"] <= 5 and heavy["put back"] < 40 and heavy["fastest turn a tick"] > 10.0 and heavy["usually off by"] < 60.0, {"without": light, "with": heavy})


func _round_it(player, at: Vector3, values: Dictionary) -> Dictionary:
	var f = await _beast_at(player, BLADE_BOSS, at, 4.0, values)
	f.reflexes.reflexes.clear()
	f.brain_on = true
	f.notice_if_idle()
	player.max_health = 1.0e6
	player.health = 1.0e6
	var was: float = f.rotation.y
	var rate := 0.0
	var twitches := 0
	var put_back := 0
	var turns := PackedFloat32Array()
	var most := 0.0
	var off := PackedFloat32Array()
	for i in 60 * 12:
		var round := Vector3(sin(i * 0.11), 0, cos(i * 0.11)) * (1.0 if (i / 70) % 2 == 0 else -1.0)
		player.velocity = round * (60.0 if i % 45 < 8 else 16.0)
		if player.global_position.distance_to(f.global_position) > 20.0:
			put_back += 1
			_put(player, f.global_position * Vector3(1, 0, 1) + Vector3(0, at.y + 0.1, 4))
			was = INF
		await physics_frame
		var r: float = rad_to_deg(angle_difference(was, f.rotation.y)) if was != INF else rate
		if Engine.time_scale > 0.99:
			twitches += 1 if r * rate < 0.0 and absf(r - rate) > TWITCH else 0
		rate = r
		turns.append(r if Engine.time_scale > 0.99 else 0.0)
		most = maxf(most, absf(r))
		was = f.rotation.y
		off.append(rad_to_deg((-f.global_basis.z).angle_to(f.flat_to_target())))
	off.sort()
	player.max_health = 100.0
	player.health = 100.0
	player.velocity = Vector3.ZERO
	await _crowd_free([f])
	return {"twitches": twitches, "shivers": _shivers(turns), "put back": put_back, "fastest turn a tick": snappedf(most, 0.1), "usually off by": snappedf(off[off.size() / 2], 1.0)}


# How red a colour is: nothing but red in it, or nearly.
func _reads_red(c: Color) -> bool:
	return c.s > 0.55 and (c.h < 0.055 or c.h > 0.955) and c.v > 0.4


## Its next attack answers the last thing you did to get out of the way: a dash, a jump, a slide, each with its own way out.
func _answer_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(300, 1, 300))
	player.invulnerable = false
	var Last = load("res://scripts/enemies/reactions/last_dodge.gd")
	var Sight = load("res://scripts/enemies/reactions/foresight.gd")

	# What it sees you do.
	_put(player, at + Vector3(0, 0.1, 40))
	for i in 10:
		Last.of(player)
		await physics_frame
	var saw := []
	for how: String in ["dash", "jump", "slide"]:
		var d = Last.of(player)
		var n0: int = d.n
		await _do_dodge(player, how)
		saw.append([how, String(d.what), d.n - n0, d.since() < 0.3])
		for i in 90:
			Last.of(player)
			await physics_frame
		Input.action_release("slide")
		player.velocity = Vector3.ZERO
		await _frames(20)
	_check("it sees what you did to get out of the way: a dash, a jump, a slide, each once", saw.all(func(s: Array) -> bool: return s[0] == s[1] and s[2] == 1 and s[3]), saw)

	# It picks the move made for it (Answer Chance at 1), never before it can have seen it, and nothing of the kind when you did nothing.
	var picked := {}
	for how: String in ["nothing", "dash", "jump", "slide"]:
		var f = await _beast_at(player, BLADE_BOSS, at, 12.0, {"answer_chance": 1.0})
		f.reflexes.reflexes.clear()
		for i in 5:
			await physics_frame
		if how != "nothing":
			await _do_dodge(player, how)
		var early = f.answers.pick()
		var got = null
		for i in 80:
			got = f.answers.pick()
			if got != null:
				break
			await physics_frame
		picked[how] = [early == null, String(got.id) if got != null else "", snappedf(Last.of(player).since(), 0.01) if got != null else 0.0]
		Input.action_release("slide")
		player.velocity = Vector3.ZERO
		await _crowd_free([f])
		await _frames(60)
	_check("the blade: you dash, jump or slide and it has the move for that, no sooner than it can have seen it (0.2 s)",
		picked["nothing"][1] == "" and picked["dash"][1] == "after_dash" and picked["jump"][1] == "landing" and picked["slide"][1] == "floor"
		and ["dash", "jump", "slide"].all(func(h: String) -> bool: return picked[h][0] and picked[h][2] >= 0.19), picked)

	# Each gets you if you just go on, and each has its way out: at the speeds it ships with and at the user's (a jump of 7 m, a dash of 60 m/s).
	for fast: bool in [false, true]:
		await _ways_out(player, at, fast)
	floor_box.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


func _ways_out(player, at: Vector3, fast: bool) -> void:
	var were := [player.jump_height, player.jump_rise_time, player.run_speed, player.dash.dash_speed, player.dash.dash_time, player.dash.dash_keep]
	if fast:
		player.jump_height = 7.0
		player.jump_rise_time = 0.667
		player.run_speed = 15.0
		player.dash.dash_speed = 60.0
		player.dash.dash_time = 0.15
		player.dash.dash_keep = 0.0
	var at_speed := "at the user's speeds" if fast else "at the speeds it ships with"
	var out := {}
	for row: Array in [["dash", "go on"], ["dash", "parry"], ["dash", "dash another way"], ["jump", "go on"], ["jump", "dash in the air"], ["jump", "parry"], ["slide", "go on"], ["slide", "jump out"], ["slide", "guard"]]:
		out["%s: %s" % row] = await _answered(player, at, row[0], row[1])
	_check("the blade: each of its answers hits you if you just go on, %s" % at_speed, out["dash: go on"]["lost"] >= 30.0 and out["jump: go on"]["lost"] >= 30.0 and out["slide: go on"]["lost"] >= 50.0, out)
	_check("the blade: each of its answers has its way out: another dash or a parry, a dash in the air or a parry, a jump out of the slide; a guard doesn't stop the floor, %s" % at_speed,
		out["dash: parry"]["lost"] == 0.0 and out["dash: dash another way"]["lost"] == 0.0 and out["jump: dash in the air"]["lost"] == 0.0 and out["jump: parry"]["lost"] == 0.0 and out["slide: jump out"]["lost"] == 0.0 and out["slide: guard"]["lost"] >= 50.0, out)
	_check("the blade: its cut at your landing falls as you land (within 0.2 s), %s" % at_speed, absf(out["jump: go on"]["blow"] - out["jump: go on"]["landed"]) < 0.2, out["jump: go on"])
	_check("the blade: the floor burns red for half a second before the blade comes up, %s" % at_speed, out["slide: go on"]["burned"] >= 0.45, out["slide: go on"])
	player.jump_height = were[0]
	player.jump_rise_time = were[1]
	player.run_speed = were[2]
	player.dash.dash_speed = were[3]
	player.dash.dash_time = were[4]
	player.dash.dash_keep = were[5]


# You dash to the side, jump, or slide, for real.
func _do_dodge(player, how: String) -> void:
	match how:
		"dash":
			player.dash.charges = 3.0
			player.dash.start(player.velocity, Vector3.RIGHT)
		"jump":
			player.velocity = Vector3(10, 0, 0)
			await _tap_jump()
		"slide":
			player.velocity = Vector3(24, 0, 0)
			Input.action_press("slide")
	for i in 3:
		load("res://scripts/enemies/reactions/last_dodge.gd").of(player)
		await physics_frame


# You dodge one way, it answers, you do `then`: what it cost you, and when.
func _answered(player, at: Vector3, how: String, then: String) -> Dictionary:
	var id: StringName = {"dash": &"after_dash", "jump": &"landing", "slide": &"floor"}[how]
	var f = await _beast_at(player, BLADE_BOSS, at, 10.0, {"answer_chance": 1.0})
	_just_this(f, id)
	player.health = player.max_health
	await _frames(45)
	await _do_dodge(player, how)
	var clock := 0.0
	var started := -1.0
	var landed := -1.0
	var blow := -1.0
	var burned := -1.0
	var tall_early := false   # (its light stood up right away)
	var did := false
	var acted := -1.0   # (when you did it: an answer too late would be no answer)
	for i in 150:
		if started < 0.0 and f.answers.pick() != null:
			f.answers._answered = -1
			f.force_move(id)
			started = clock
			f.blocked[id] = true   # (once: in a fight it answers your next dodge too)
		var t: float = f._anim.current_animation_position if f.move != null and f.move.id == id else -1.0
		if blow < 0.0 and f.stage == 2 and how != "slide":
			blow = clock + 0.06
		if landed < 0.0 and how == "jump" and player.is_on_floor() and clock > 0.2:
			landed = clock
		var stabs: Array = get_nodes_in_group("floor_stabs")
		if how == "slide" and not stabs.is_empty() and burned < 0.0:
			if stabs[0]._t > 0.1 and stabs[0]._t < 0.2 and stabs[0]._light.scale.y > stabs[0].def.height * 0.45:
				tall_early = true
			if stabs[0].live():
				burned = stabs[0]._t if tall_early else 0.0
		if how != "slide" and not did and started >= 0.0:
			_aim_at(player, f.global_position + Vector3.UP * 1.5)
		if how == "dash" and then != "dash another way" or how == "jump" and then == "parry":
			player.velocity.x = 0.0 if not player.is_dashing() else player.velocity.x
			player.velocity.z = 0.0 if not player.is_dashing() else player.velocity.z
		if not did:
			match then:
				"parry":
					if f.move != null and f.parry_window.open:
						did = true
						player.fist.punch()
				"dash another way":
					if t > 0.31 and not player.dash.waiting():   # (as soon as its cooldown lets you)
						did = true
						player.dash.charges = 3.0
						player.dash.start(player.velocity, Vector3.BACK)
				"dash in the air":
					if t > 0.30:
						did = true
						player.dash.charges = 3.0
						player.dash.start(player.velocity, Vector3.BACK)
				"jump out":
					if not stabs.is_empty() and stabs[0]._t > 0.2:
						did = true
						Input.action_press("jump")
				"guard":
					Input.action_press("aim")
		if did and acted < 0.0:
			acted = clock
		clock += 1.0 / 60.0
		await physics_frame
		if started >= 0.0 and f.move == null and get_nodes_in_group("floor_stabs").is_empty():
			break
	for a: String in ["slide", "jump", "aim"]:
		Input.action_release(a)
	var lost: float = player.max_health - player.health
	player.health = player.max_health
	player.velocity = Vector3.ZERO
	for s in get_nodes_in_group("floor_stabs"):
		s.queue_free()
	await _hitstop_over()
	await _crowd_free([f])
	await _frames(50)
	return {"lost": lost, "started": snappedf(started, 0.01), "did": did, "acted": snappedf(acted, 0.01), "blow": snappedf(blow, 0.01), "landed": snappedf(landed, 0.01), "burned": snappedf(burned, 0.01)}


## Only the right answer hurts it: cuts you didn't earn scratch; a parry opens it (a dodge never), and while it's open
## every cut does its normal damage, no more. Keep cutting and it parries you; its answer can be parried.
func _earned_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(300, 1, 300))
	player.invulnerable = false
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	var sw = player.sword
	var as_made = load(BLADE_BOSS).instantiate()
	var R: float = as_made.def.max_health * (1.0 - as_made.def.phases[0].at_health)   # (what it has in the hall)
	as_made.free()

	# A cut into a boss that isn't open.
	var f = await _beast_at(player, BLADE_BOSS, at, 2.6)
	_just_this(f, &"none")
	player.health = 50.0
	player.healing.rally_amount = 40.0
	var hp: float = f.health.health
	await _cut(player, f)
	var scratch: float = hp - f.health.health
	_check("the blade: a cut you didn't earn scratches it and gives no health back", scratch > 0.5 and scratch < 6.0 and player.health < 50.5, [scratch, player.health])
	await _crowd_free([f])

	# A perfect guard opens it: nothing comes at you, and every cut while it's open does its normal damage; then they scratch again.
	f = await _beast_at(player, BLADE_BOSS, at, 3.2)
	_just_this(f, &"side")
	player.health = 50.0
	player.healing.clear()
	var given: float = sw.st.perfect_heal
	sw.st.perfect_heal = 0.0
	hp = f.health.health
	var opened := await _guarded(player, f, &"side")
	var for_s: float = f._flinch_left
	await _hitstop_over()
	var clean: bool = _shots().filter(func(s) -> bool: return s.shooter == f and not s.is_queued_for_deletion()).is_empty()
	f._flinch_left = 2.2   # (the check waits half a second before each cut, to forget your speed)
	var cuts := []   # ([still open as it's cut, what it took, what it should: speed, move and riposte, health back])
	for k in 3:
		player.healing.clear()
		player.health = 50.0
		if k == 1:   # (you were hit just before: what a normal cut wins back, no more)
			player.healing.rally_amount = 40.0
			player.healing._rally_peak = 40.0
		if k == 2:
			await _until(func() -> bool: return not f.is_down(), 120)
		hp = f.health.health
		var was_open: bool = f.is_down()
		await _cut(player, f)
		cuts.append([was_open, hp - f.health.health, sw.st.cut_damage(sw.swing.power, sw.move_bonus(sw.swing.move, sw.swing.is_finisher()), sw.swing.riposte), player.health - 50.0])
	sw.st.perfect_heal = given
	_check("the blade: your perfect guard opens it for over a second, its cuts in the air are gone; every cut while it's open does its normal damage (speed, move, riposte), no more, and gives health back: more if you were hit just before, less at any other time",
		opened and for_s > 1.0 and clean and cuts[0][0] and cuts[1][0] and absf(cuts[0][1] - cuts[0][2]) < 0.02 and absf(cuts[1][1] - cuts[1][2]) < 0.02 and cuts[0][1] < 50.0 \
		and cuts[0][3] > 1.0 and cuts[1][3] > cuts[0][3] * 1.5 and cuts[1][3] < 40.0, [opened, for_s, clean, cuts])
	_check("...and once it's up again they scratch, and give nothing back", not cuts[2][0] and absf(cuts[2][1] - cuts[2][2] * f.def.unearned_damage) < 0.02 and cuts[2][3] < 0.1, cuts[2])
	await _crowd_free([f])

	# Every swing you can parry opens it. A dodge never does, not a red one at the last moment either.
	var opens := {}
	var perfect := [0]
	var dodged := func() -> void: perfect[0] += 1
	player.perfect_dodged.connect(dodged)
	for id: StringName in [&"tall", &"back", &"side_next", &"tall_next", &"behind", &"swing_back"]:
		f = await _beast_at(player, BLADE_BOSS, at, 3.2)
		_just_this(f, id)
		opens[id] = await _guarded(player, f, id)
		await _hitstop_over()
		await _crowd_free([f])
	for row: Array in [[&"side_big", "late"], [&"tall_big", "late"], [&"side_big", "early"]]:
		f = await _beast_at(player, BLADE_BOSS, at, 2.8)
		_just_this(f, row[0])
		player.health = player.max_health
		f.force_move(row[0])
		var went := false
		var open := false
		for i in 150:
			var left: float = f.timeline(row[0]).acts_at - (f._anim.current_animation_position if f.move != null else 0.0)
			if not went and f.move != null and (_shots().any(func(s) -> bool: return s.shooter == f) if row[1] == "late" else left < 0.5):
				went = true
				player.dash.charges = 3.0
				player.dash.start(player.velocity, Vector3.RIGHT if row[1] == "early" else (f.global_position - player.global_position).normalized())
			open = open or f.is_down()
			await physics_frame
			if open:
				break
		opens["%s, dodged %s" % row] = open
		player.velocity = Vector3.ZERO
		await _frames(60)
		await _crowd_free([f])
	player.perfect_dodged.disconnect(dodged)
	_check("the blade: every swing you can parry opens it when you do; dodging never does, not a red one at the last moment either (both of those were last-moment dodges)",
		opens.keys().all(func(k) -> bool: return opens[k] == not String(k).contains("dodged")) and perfect[0] == 2, [opens, perfect[0]])

	# Two cuts it didn't have to take: its guard comes up. It catches the next one and swings back; parry that and it's open.
	f = await _beast_at(player, BLADE_BOSS, at, 2.6)
	f.reflexes.reflexes.clear()
	for m in f.def.moves:
		if not [&"guard", &"swing_back"].has(m.id):
			f.blocked[m.id] = true
	player.invulnerable = true
	await _cut(player, f)
	var after_one = f.guard.wanted()
	await _cut(player, f)
	var after_two = f.guard.wanted()
	f.force_move(&"guard")
	await _until(func() -> bool: return f.guard.is_up(), 60)
	hp = f.health.health
	var caught := [0]
	f.guarded.connect(func(_h) -> void: caught[0] += 1)
	player.invulnerable = false
	player.health = player.max_health
	_aim_at(player, f.global_position + Vector3.UP * 1.5)
	sw.slash()
	await _until(func() -> bool: return f.move != null and f.move.id == &"swing_back", 30)
	var back: bool = f.move != null and f.move.id == &"swing_back"
	var stopped: bool = not sw.swinging()
	var none: bool = f.health.health == hp
	var parried := await _guarded(player, f, &"")
	_check("the blade: after two cuts you didn't earn (not one) it puts its guard up; your next cut meets its blade: no damage, your swing stops, it swings back; parry that in time and it's open",
		after_one == null and after_two != null and after_two.id == &"guard" and caught[0] == 1 and back and stopped and none and parried and player.health >= player.max_health - 0.1, [after_one, after_two, caught[0], back, stopped, none, parried, player.health])
	await _hitstop_over()
	await _crowd_free([f])

	await _guard_once_checks(player, at)
	await _sent_back_checks(player, at)

	# Its guard only meets what comes from in front; a bullet comes back, and you can parry it.
	f = await _beast_at(player, BLADE_BOSS, at, 12.0)
	_just_this(f, &"guard")
	player.invulnerable = true
	var C = _combat()
	var S2 = load("res://scripts/combat/strike.gd")
	var shot = S2.of(load("res://scripts/weapons/weapons.gd").def(load("res://scripts/weapons/weapons.gd").slot_of(&"pistol")))
	f.force_move(&"guard")
	await _until(func() -> bool: return f.guard.is_up(), 60)
	hp = f.health.health
	var res = C.strike(f, &"hit", 1.0, f.global_position + Vector3(0, 1.5, 0.3), shot)
	await _frames(2)
	var coming: Array = _shots().filter(func(s) -> bool: return s.shooter == f)
	var sent: bool = res.warded and f.health.health == hp and coming.size() == 1 and coming[0].parryable() and coming[0].velocity.dot(player.global_position - coming[0].global_position) > 0.0
	for s in coming:
		s.queue_free()
	var behind = f.global_position - Vector3(0, 0, 4)
	_put(player, behind)
	f.rotation.y = PI
	var from_behind = C.strike(f, &"punch", 1.0, f.global_position + Vector3(0, 1.5, -0.3), S2.of(load("res://scripts/weapons/weapons.gd").def(load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))))
	_check("the blade: its guard sends a bullet back at you as a shot you can parry; from behind it, your cut lands", sent and not from_behind.warded and from_behind.damage > 0.0, [res.warded, coming.size(), from_behind.warded, from_behind.damage])
	await _crowd_free([f])

	# Everybody else is as before: all of a hit counts, no deep cuts, no guard.
	var other = load("res://scenes/enemies/headsman.tscn").instantiate()
	var d = other.def
	_check("only this boss has it: for everybody else every hit counts in full", d.unearned_damage == 1.0 and d.opens_for == 0.0 and d.deep_cut == 0.0 and d.guards_after == 0 and absf(R - 600.0) < 0.01, R)
	other.free()
	floor_box.queue_free()
	_put(player, was_at)
	player.health = player.max_health
	player.invulnerable = inv


# Its guard is an answer to you attacking it: only when it sees you coming, once for two cuts. Stop, or step back, and it drops it and
# attacks. (The user, 2026-12-19: "if it keeps using parry even when i m not hitting it, it looks like a dumb boss not a smart one".)
func _guard_once_checks(player, at: Vector3) -> void:
	var got := {}
	for how: String in ["keeps coming", "stands there", "far off", "stops at its raised blade", "backs off from its raised blade"]:
		var f = await _beast_at(player, BLADE_BOSS, at, 2.6, {"answer_chance": 0.0})
		f.reflexes.reflexes.clear()
		for m in f.def.moves:
			f.blocked[m.id] = true
		player.invulnerable = true
		await _cut(player, f)
		await _cut(player, f)
		f.blocked.clear()
		var began := []
		f.move_started.connect(func(id: StringName) -> void: began.append(id))
		_put(player, f.global_position - f.global_basis.z * (14.0 if how == "far off" else 4.0) + Vector3(0, 0.1, 0))
		await _frames(40)   # (the cuts are a while ago)
		if how.ends_with("raised blade"):
			f.force_move(&"guard")
			await _until(func() -> bool: return f.guard.is_up(), 60)
		f.brain_on = true
		f._rest = 0.0
		if not how.ends_with("raised blade"):
			f._go(&"fight")
		var up := 0
		for i in 60 * 3:
			var to: Vector3 = (f.global_position - player.global_position) * Vector3(1, 0, 1)
			if how == "keeps coming":
				_aim_at(player, f.global_position + Vector3.UP * 1.5)
				player.velocity = to.normalized() * 10.0
				if to.length() < 2.6:
					_put(player, f.global_position - to.normalized() * 5.0 + Vector3(0, 0.1, 0))
			elif how == "backs off from its raised blade" and i == 3:
				_put(player, f.global_position - to.normalized() * 14.0 + Vector3(0, 0.1, 0))
			elif how == "far off" and to.length() < 9.0:
				_put(player, f.global_position - to.normalized() * 14.0 + Vector3(0, 0.1, 0))
			up += 1 if f.guard.is_up() else 0
			await physics_frame
		got[how] = {"guards": began.count(&"guard"), "up for": snappedf(up / 60.0, 0.01), "attacks": began.filter(func(id) -> bool: return id != &"guard" and id != &"slip").size()}
		await _crowd_free([f])
		_clear("shots")
	player.velocity = Vector3.ZERO
	player.invulnerable = false
	_check("the blade: it guards when it sees you coming, once for two cuts; stand there or stay far and it doesn't guard at all, it attacks",
		got["keeps coming"]["guards"] == 1 and got["stands there"]["guards"] == 0 and got["far off"]["guards"] == 0 and ["keeps coming", "stands there", "far off"].all(func(h: String) -> bool: return got[h]["attacks"] > 0), got)
	_check("the blade: stop in front of its raised blade, or back off from it, and it drops it within half a second and attacks",
		["stops at its raised blade", "backs off from its raised blade"].all(func(h: String) -> bool: return got[h]["guards"] == 1 and got[h]["up for"] < 0.5 and got[h]["attacks"] > 0), got)


# A flying cut sent back on time (a perfect guard, a punch) opens it when it hits; a guard that was just up, or a slash, sends it back too
# but doesn't open it. In time you get to it: at the default speeds too, with one dash.
func _sent_back_checks(player, at: Vector3) -> void:
	var got := {}
	for how: String in ["perfect guard", "punch", "guard held up", "slash"]:
		var f = await _beast_at(player, BLADE_BOSS, at, 14.0)
		_just_this(f, &"cut")
		player.health = player.max_health
		player.sword.guard._lowered = 9.0
		player.sword.force_guard = how == "guard held up"
		await _frames(40)
		f.force_move(&"cut")
		f.blocked[&"cut"] = true
		var sent := false
		var well := false
		var opened := -1.0
		var did := false
		for i in 60 * 4:
			_aim_at(player, f.global_position + Vector3.UP * 1.5)
			for s in _shots():
				if s.shooter != f:
					continue
				if s.is_parried:
					sent = true
					well = well or s.sent_well
				elif not did and s.nearest(player.camera.global_position).distance_to(player.camera.global_position) < 3.4:
					did = true
					match how:
						"perfect guard":
							player.sword.force_guard = true
						"punch":
							player.fist.punch()
						"slash":
							player.sword.slash()
			await physics_frame
			if f.is_down():
				opened = f._flinch_left
				break
		player.sword.force_guard = false
		got[how] = {"sent back": sent, "on time": well, "open for": snappedf(opened, 0.01)}
		await _hitstop_over()
		await _crowd_free([f])
		_clear("shots")
	_check("the blade: a flying cut you send back on time (a perfect guard, a punch) opens it when it hits; one your raised guard or a slash bounces back doesn't",
		got.values().all(func(g: Dictionary) -> bool: return g["sent back"]) and got["perfect guard"]["open for"] > 1.2 and got["punch"]["open for"] > 1.2 and got["guard held up"]["open for"] < 0.0 and got["slash"]["open for"] < 0.0, got)


# One slash of yours at it, standing still.
func _cut(player, f) -> void:
	player.velocity = Vector3.ZERO
	_put(player, f.global_position - f.global_basis.z * 2.6 + Vector3(0, 0.05, 0))
	await _frames(30)   # (your speed is forgotten)
	_aim_at(player, f.global_position + Vector3.UP * 1.5)
	player.sword.slash()
	await _until(func() -> bool: return not player.sword.swinging(), 60)
	await _hitstop_over()


# It does `id` ("" = what it's doing already) and your guard comes up as it glints: did that open it?
func _guarded(player, f, id: StringName) -> bool:
	player.velocity = Vector3.ZERO
	player.sword.guard._lowered = 9.0
	if id != &"":
		f.force_move(id)
	var open := false
	for i in 120:
		_aim_at(player, f.global_position + Vector3.UP * 1.5)
		player.sword.force_guard = f.move != null and f.parry_window.open
		await physics_frame
		if f.is_down():
			open = true
			break
	player.sword.force_guard = false
	return open


## The blade is the boss, the body only what it wears (the user, 2026-12-19: "some feel too robotic"; "i hope you wont make stuf jittery again..."):
## the blade goes first and the body is dragged after it, it never moves where the blade is, and nothing of it shakes.
func _body_drag_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(300, 1, 300))
	player.invulnerable = true
	var paths := {}
	var late := {}
	for d: float in [0.0, 1.0]:
		var f = await _beast_at(player, BLADE_BOSS, at, 9.0, {"answer_chance": 0.0})
		_just_this(f, &"none")
		var rig = f.get_node("Body/Rig")
		rig.dragged = d
		for id: StringName in [&"side", &"tall", &"side_big", &"tall_big", &"back"]:
			for i in 60:
				f.global_position = at
				f.velocity = Vector3.ZERO
				await physics_frame
			f.blocked.erase(id)
			f.force_move(id)
			var path := []
			var fastest := [0.0, 0, 0.0, 0]   # (the blade's fastest turn and when, the hips' and when)
			while f.move != null and f.move.id == id and path.size() < 140:
				f.global_position = at
				f.velocity = Vector3.ZERO
				f.rotation.y = PI
				await physics_frame
				path.append([rig.blade.transform, rig.hips.rotation.y])
				var n := path.size()
				if n > 1 and f.stage == 2:
					var b: float = (path[n - 1][0].basis.z as Vector3).angle_to(path[n - 2][0].basis.z)
					if b > fastest[0]:
						fastest[0] = b
						fastest[1] = n
				if n > 1 and f.stage >= 2:
					var h: float = absf(path[n - 1][1] - path[n - 2][1])
					if h > fastest[2]:
						fastest[2] = h
						fastest[3] = n
			f.blocked[id] = true
			paths[[id, d]] = path
			if d > 0.0 and String(id).begins_with("side"):
				late[id] = (fastest[3] - fastest[1]) / 60.0
		await _crowd_free([f])
		_clear("shots")
	var off := {}
	for id: StringName in [&"side", &"tall", &"side_big", &"tall_big", &"back"]:
		var a: Array = paths[[id, 0.0]]
		var b: Array = paths[[id, 1.0]]
		var most := 0.0
		for i in range(10, mini(a.size(), b.size())):
			most = maxf(most, (a[i][0] * Vector3(0, 0, -2.95)).distance_to(b[i][0] * Vector3(0, 0, -2.95)))
		off[id] = snappedf(most, 0.001)
	_check("the blade: the body is dragged after the blade (its hips turn fastest a moment after the blade does) and never moves where the blade is (its point within 5 cm)",
		late.values().all(func(s: float) -> bool: return s >= 0.03) and off.values().all(func(m: float) -> bool: return m < 0.05), [late, off])

	# A fight: you dash round it, it attacks.
	var f = await _beast_at(player, BLADE_BOSS, at, 6.0)
	var rig = f.get_node("Body/Rig")
	f.brain_on = true
	f.notice_if_idle()
	var parts := {"hips": rig.hips, "chest": rig.chest, "head": rig.head, "arm": rig.arm}
	var was := {}
	var step := {}
	var back_at := {}
	var shakes := {}
	var jolt := {}
	var when := {}   # (where in the fight each part jumped hardest)
	var put_at := -99
	for i in 60 * 15:
		f.health.health = f.health.max_health
		player.velocity = Vector3(sin(i * 0.05), 0, cos(i * 0.05)) * (1.0 if (i / 200) % 2 == 0 else -1.0) * (60.0 if i % 70 < 8 else 15.0)
		if f.distance() > 22.0:
			_put(player, f.global_position * Vector3(1, 0, 1) + Vector3(0, at.y + 0.1, 6))
			put_at = i
		await physics_frame
		if Engine.time_scale < 0.99 or f.body._step_in > 1 or i - put_at < 12:   # (far off behind you its body moves every other tick, on purpose: nobody sees that; and here you were just put somewhere else: its head whips round)
			was.clear()
			step.clear()
			continue
		for k: String in parts:
			var p: Vector3 = rig.global_transform.affine_inverse() * (parts[k].global_transform * Vector3(0, -0.3, -0.3))
			if was.has(k):
				var s: Vector3 = p - was[k]
				if step.has(k):
					if (s - step[k]).length() > jolt.get(k, 0.0):
						when[k] = "%s %.2f s, tick %d, %.0f m" % [f.move.id if f.move != null else f.situation, f._anim.current_animation_position if f._anim.is_playing() else 0.0, i, f.distance()]
					jolt[k] = maxf(jolt.get(k, 0.0), (s - step[k]).length())
					if s.dot(step[k]) < 0.0 and s.length() > 0.004 and step[k].length() > 0.004:
						if i - int(back_at.get(k, -99)) <= 3:   # (one way, back, and one way again within 3 ticks)
							shakes[k] = shakes.get(k, 0) + 1
						back_at[k] = i
				step[k] = s
			was[k] = p
	_check("the blade: in a fight its body doesn't shake (hips, chest, head, arm), and no part of it jumps",
		["hips", "chest", "head"].all(func(k: String) -> bool: return shakes.get(k, 0) <= 2 and jolt[k] < (0.16 if k == "head" else 0.10))   # (ten fights measured 2026-12-19: 2, 0.07 and 0.13 at most; the stiff body 2, 0.08 and 0.16)
		 and shakes.get("arm", 0) <= 4 and jolt["arm"] < 0.45, {"shakes": shakes, "hardest jolt, m": jolt, "in": when})
	await _crowd_free([f])
	# From standing straight into its sidestep, wherever the sway of its run is.
	var slips := []
	for ph: float in [0.0, 0.25, 0.5, 0.75]:
		f = await _beast_at(player, BLADE_BOSS, at, 12.0, {"answer_chance": 0.0})
		_just_this(f, &"slip")
		f.blocked[&"slip"] = true
		rig = f.get_node("Body/Rig")
		await _frames(30)
		f.blocked.erase(&"slip")
		rig.phase = ph
		f.force_move(&"slip")
		var from: Vector3 = f.global_position
		var last := []
		var most := 0.0
		for i in 20:
			await physics_frame
			last.append(rig.global_transform.affine_inverse() * (rig.head.global_transform * Vector3(0, -0.3, -0.3)))
			if last.size() > 2:
				most = maxf(most, (last[-1] - 2.0 * last[-2] + last[-3]).length())
		slips.append([snappedf(most, 0.001), f.global_position.distance_to(from) > 3.0])
		await _crowd_free([f])
	_check("the blade: from standing straight into its sidestep, its body doesn't jerk (the sway of its run comes on softly)", slips.all(func(s: Array) -> bool: return s[1] and s[0] < 0.08), slips)
	_clear("shots")
	floor_box.queue_free()
	player.velocity = Vector3.ZERO
	_put(player, was_at)
	player.invulnerable = inv


## It parries your hook unless it's open (the user, 2026-12-19: "when i shoot the grappler at him, he should be able to PARRY IT", "unless he is open").
func _hook_parry_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var boxes := [_test_box(at + Vector3(0, -0.5, 0), Vector3(300, 1, 300)), _test_box(at + Vector3(0, 10, -12), Vector3(60, 22, 2))]   # floor, a wall behind it
	player.invulnerable = true
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	var g = player.grapple
	var hold: bool = g.hold_to_hang
	g.hold_to_hang = false   # (nobody holds the key here)
	var got := {}
	for how: String in ["waits", "winds up", "swings", "guards", "open"]:
		var f = await _beast_at(player, BLADE_BOSS, at, 15.0, {"answer_chance": 0.0})
		_just_this(f, &"none")
		g._cd = 0.0
		await _frames(20)
		match how:
			"winds up":
				f.force_move(&"side_big")
				await _frames(20)
			"swings":
				f.force_move(&"side_big")
				await _until(func() -> bool: return f.stage == 2, 120)
			"guards":
				f.force_move(&"guard")
				await _until(func() -> bool: return f.guard.is_up(), 60)
			"open":
				f.knock_down(1.4)
		var parried := [0]
		var count := func(_at: Vector3) -> void: parried[0] += 1
		f.hook_parried.connect(count)
		player.velocity = Vector3.ZERO
		_aim_at(player, f.global_position + Vector3.UP * 1.5)
		await _frames(2)   # (the view turns on the next frame)
		var hp: float = f.health.health
		var gap: float = f.distance()
		var threw: bool = g.fire()
		var pulled := 0.0   # (how fast, at most, it moved you toward the boss)
		var caught := false
		var least := INF
		var back_in := -1
		for i in 80:
			await physics_frame
			caught = caught or g.state == 2
			pulled = maxf(pulled, player.velocity.dot((f.global_position - player.global_position).normalized()))
			least = minf(least, f.distance())
			if back_in < 0 and g.state == 0 and g._cd <= 0.0:
				back_in = i
			if how == "open" and least < 3.2:
				break
		var row := {"threw": threw, "parried": parried[0], "caught": caught, "again after": snappedf(back_in / 60.0, 0.01), "near": snappedf(least, 0.1), "nearer by": snappedf(gap - least, 0.1), "pulled": snappedf(pulled, 0.1), "still open": f.is_down()}
		if how == "open":
			_aim_at(player, f.global_position + Vector3.UP * 1.5)
			player.sword.slash()
			await _until(func() -> bool: return not player.sword.swinging(), 60)
			row["deep"] = hp - f.health.health
		got[how] = row
		g.release()
		player.velocity = Vector3.ZERO
		await _hitstop_over()
		await _frames(30)
		await _crowd_free([f])
	_check("the blade: it parries your hook whatever it's doing (waits, winds up, swings, guards): it holds on to nothing, doesn't pull you at all, and you can throw it again within half a second",
		["waits", "winds up", "swings", "guards"].all(func(h: String) -> bool: return got[h]["threw"] and got[h]["parried"] == 1 and not got[h]["caught"] and got[h]["pulled"] < 0.1 and got[h]["nearer by"] < 0.2 and got[h]["again after"] >= 0.0 and got[h]["again after"] <= 0.5), got)
	_check("the blade: open, the hook catches and pulls you in from 15 m in time for a cut that does its full damage", got["open"]["parried"] == 0 and got["open"]["caught"] and got["open"]["still open"] and got["open"]["deep"] >= 0.9, got["open"])

	# Your speed stays yours, and the wall beside it is still yours to hook.
	var f = await _beast_at(player, BLADE_BOSS, at, 10.0, {"answer_chance": 0.0})
	_just_this(f, &"none")
	await _frames(20)
	_put(player, at + Vector3(0, 6.0, 10))
	player.velocity = Vector3(14, 0, -4)
	_aim_at(player, f.global_position + Vector3.UP * 1.5)
	g._cd = 0.0
	await _frames(2)
	g.fire()
	var took := 0   # (frames till it's knocked away)
	while took < 30 and g.state != 3 and g.state != 2:
		await physics_frame
		took += 1
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var knocked: bool = g.state == 3 and g.last_catch == "parried"
	await _frames(40)
	# (the same flight with no hook thrown: what the air alone leaves you, no key held)
	_put(player, at + Vector3(0, 6.0, 10))
	player.velocity = Vector3(14, 0, -4)
	await _frames(2)
	for i in took:
		await physics_frame
	var without: float = Vector2(player.velocity.x, player.velocity.z).length()
	player.velocity = Vector3.ZERO
	_put(player, at + Vector3(0, 0.1, 10))
	var mid: Vector3 = _combat().center(f)
	_aim_at(player, mid + Vector3(1.6, 0.8, 0))
	await _frames(3)
	var beside: Dictionary = g.aiming.find()
	_aim_at(player, mid)
	var cue_was: bool = g.catch_cue
	g.catch_cue = true
	await _frames(3)
	var cue: bool = g.aim_hit
	g.catch_cue = cue_was
	f.knock_down(3.0)
	_aim_at(player, mid + Vector3(1.6, 0.8, 0))
	await _frames(3)
	var beside_open: Dictionary = g.aiming.find()
	_check("the blade: a parried hook costs you no speed; aiming beside it hooks the wall, not it, till it's open; no catch is shown on it",
		knocked and speed > 1.0 and speed > without - 0.5 and beside.get("collider") == boxes[1] and not cue and beside_open.get("collider") == f, [knocked, speed, without, took, beside.get("collider"), cue, beside_open.get("collider")])
	await _crowd_free([f])
	for b in boxes:
		b.queue_free()
	g.release()
	g.hold_to_hang = hold
	_put(player, was_at)
	player.invulnerable = inv


## The colour of an attack says what you can do about it, the same for everybody (AttackColors): red = only dodge, nothing else is red.
func _attack_color_checks(player) -> void:
	var Colors = load("res://scripts/combat/attack_colors.gd")
	var red: Color = Colors.LOOK.only_dodge
	_check("attack colors: red is red, white is white", _reads_red(red) and Colors.LOOK.parry.s < 0.1 and Colors.of(6) == red and Colors.of(2) == red and Colors.of(0) == Colors.LOOK.parry)
	var star = load("res://scripts/fx/parry_glint.gd").new()
	_check("attack colors: the white glint is all there right as you can parry (0.2 s before the blow), not as it lands", star.color == Color.WHITE and star.size_at(0.05) > 0.9 and star.size_at(0.15) > 0.6 and star.size_at(0.33) < 0.05, [star.size_at(0.05), star.size_at(0.15), star.size_at(0.33)])
	star.free()
	var wrong := []
	var too_long := []
	var n := {"shots": 0, "red shots": 0, "lights": 0, "moves only dodged": 0}
	for file: String in DirAccess.get_files_at("res://resources/enemies/shots"):
		var def = load("res://resources/enemies/shots/" + file)
		var k = load("res://scripts/projectiles/shot.gd").new()
		k.def = def
		n["shots"] += 1
		n["red shots"] += 0 if k.parryable() else 1
		if _reads_red(k.shown_color()) == k.parryable():
			wrong.append([file, k.shown_color()])
		k.free()
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	var inv: bool = player.invulnerable
	player.invulnerable = true
	for file: String in DirAccess.get_files_at("res://scenes/enemies"):
		var probe = load("res://scenes/enemies/" + file).instantiate() if file.ends_with(".tscn") else null
		if probe == null or not probe.has_method("force_move") or probe.def == null:
			if probe != null:
				probe.free()
			continue
		probe.free()
		var f = await _beast_at(player, "res://scenes/enemies/" + file, at, 6.0)
		for m in f.find_children("*", "MeshInstance3D", true, false):   # (a stitch on the first boss's head missed it and went on for millions of kilometres: a line across the screen)
			if m.mesh is ArrayMesh:
				n["meshes"] = n.get("meshes", 0) + 1
				if m.mesh.get_aabb().get_longest_axis_size() > 30.0:
					too_long.append([file, String(m.name), m.mesh.get_aabb().size])
		for l in f.find_children("*", "StateLight", false, false):
			n["lights"] += 1
			if _reads_red(l.warn):
				wrong.append([file, "its light warns red for what you can parry"])
		for m in f.def.moves:
			if m == null or not m.is_attack() or f._anim == null or not f._anim.has_animation(m.id):
				continue
			if f.mover is WalkFlyMover:   # (some it only does in the air: MoveDef.only_from)
				f.mover.now = WalkFlyMover.Way.AIR if m.only_from == MoveDef.From.AIR else WalkFlyMover.Way.GROUND
			f.force_move(m.id)
			if f.legs.waits:   # (it runs at you first: its warning begins with its wind-up)
				await _until(func() -> bool: return not f.legs.waits, 120)
			await _frames(1)
			if f.move != m:
				if f.mover is WalkFlyMover:
					wrong.append([file, m.id, "never started"])
				continue
			var only: bool = Colors.is_only_dodge(f.move_flags())
			n["moves only dodged"] += 1 if only else 0
			if f.stage == 1 and f.feel != null and f.feel.burning() != only:
				wrong.append([file, m.id, "burns" if f.feel.burning() else "doesn't burn"])
			f.cancel_move()
		_clear("shots")
		await _crowd_free([f])
	_check("attack colors: every shot you can't send back is red and no other is; every body burns red for what you can only dodge and for nothing else; no light warns red for what you can parry",
		wrong.is_empty() and n["shots"] > 15 and n["red shots"] >= 5 and n["lights"] >= 6 and n["moves only dodged"] >= 4, [wrong, n])
	_check("no enemy has a part that goes on for tens of metres (a thread that missed its body)", too_long.is_empty() and n.get("meshes", 0) > 50, [too_long, n.get("meshes", 0)])
	player.invulnerable = inv
	floor_box.queue_free()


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
		var drew := 0.0   # (seconds it stood and drew a shape: that comes at you instead of it)
		var tried := {}
		var idle := 0.0
		var longest := 0.0
		for t in 20 * tps:
			i = _run_on(player, way, i, pace)
			await physics_frame
			if f.distance() < 8.0:
				near += 1
				first = float(t) / tps - drew if first < 0.0 else first
			if f.move != null:
				tried[f.move.id] = true
				drew += 1.0 / tps if f.move.id in [&"cross", &"wheel", &"wide"] else 0.0
			idle = 0.0 if f.move != null else idle + 1.0 / tps
			longest = maxf(longest, idle)
		out[pace] = {"first near": snappedf(first, 0.1), "near": snappedf(float(near) / (20 * tps), 0.01), "lost": 1.0e6 - player.health, "moves": tried.size(), "longest quiet": snappedf(longest, 0.1)}
	_check("the blade: run laps at 15 or at 27 m/s and it's on you within 4 s (not counting the shapes it stops to draw), hits you, and never goes quiet for 2 s",
		out.values().all(func(r: Dictionary) -> bool: return r["first near"] >= 0.0 and r["first near"] < 4.0 and r["near"] > 0.2 and r["lost"] > 20.0 and r["longest quiet"] < 2.0), out)
	await _again_checks(player, run)
	await _mode_back()


## Dead, Space or a click starts the fight again. That press is the death screen's: you don't jump or slash with it,
## held or let go of. The next one is yours.
func _again_checks(player, run) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var read_was: bool = player.buttons.always_read
	player.buttons.always_read = true
	player.arsenal.set_weapon(W.slot_of(&"sword"))
	var did := []
	var on_jump := func() -> void: did.append("jump")
	var on_use := func(_d, what) -> void: did.append(String(what))
	player.jumped.connect(on_jump)
	player.arsenal.used.connect(on_use)
	var out := {}
	for key: String in ["jump", "fire"]:
		for held: bool in [false, true]:
			var ar = run.fight
			var which: int = ar.get_instance_id()   # (it goes as the new one comes)
			player.invulnerable = false
			player.take_hit(1.0e9, Vector3.FORWARD, "test")
			var dead: bool = await _until(func() -> bool: return ar.can_retry(), 400)
			did.clear()
			_again_key(key, true)
			var back: bool = await _until(func() -> bool: return run.fight.get_instance_id() != which and player.process_mode != Node.PROCESS_MODE_DISABLED, 30)
			if not held:
				_again_key(key, false)
			await _frames(40)
			var first := did.duplicate()
			_again_key(key, false)
			player.invulnerable = true
			await _frames(5)
			did.clear()
			_again_key(key, true)
			await _frames(5)
			_again_key(key, false)
			await _frames(30)
			out["%s, %s" % [key, "held" if held else "let go"]] = [dead, back, first, did.duplicate()]
	player.jumped.disconnect(on_jump)
	player.arsenal.used.disconnect(on_use)
	player.buttons.always_read = read_was
	_check("dead, Space or a click starts the fight again without jumping or slashing; the next press does",
		out.values().all(func(r: Array) -> bool: return r[0] and r[1] and r[2].is_empty() and not r[3].is_empty()), out)


func _again_key(action: String, down: bool) -> void:
	var ev: InputEvent
	if action == "jump":
		ev = InputEventKey.new()
		ev.physical_keycode = KEY_SPACE
		ev.keycode = KEY_SPACE
	else:
		ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	Input.parse_input_event(ev)


# Its settings in the Lab: how long it winds up, how fast it attacks, every cut that flies on its own, nothing that does nothing.
func _blade_lab_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(300, 1, 300))
	player.invulnerable = true
	var f = await _beast_at(player, BLADE_BOSS, at, 9.0, {"answer_chance": 0.0})
	await _frames(3)
	var lab = root.get_node("Lab")
	var T: String = f.def.title
	_just_this(f, &"none")
	var by_id := {}
	for m in f.def.moves:
		by_id[m.id] = m
	# [the move, wind-up, attack speed] -> [seconds until it strikes, seconds the strike lasts]
	var took := {}
	for id: StringName in [&"side", &"side_big", &"rush"]:
		for how: Array in [[1.0, 1.0], [2.0, 1.0], [0.5, 1.0], [1.0, 1.5]]:
			lab.set_value("%s: move %s" % [T, id], "windup", how[0])
			lab.set_value(T + ": stats", "attack_speed", how[1])
			for i in 40:
				f.global_position = at
				f.velocity = Vector3.ZERO
				await physics_frame
			f.blocked.erase(id)
			f.force_move(id)
			var said: float = f.acts_in()
			var t := [0, 0]
			while f.move != null and f.move.id == id and f.stage != 3 and t[0] < 400:
				t[0] += 1
				t[1] += int(f.stage == 2)
				await physics_frame
			f.cancel_move()
			f.blocked[id] = true
			took[[id, how]] = [(t[0] - t[1]) / 60.0, t[1] / 60.0, said]
		lab.set_value("%s: move %s" % [T, id], "windup", null)
		lab.set_value(T + ": stats", "attack_speed", null)
	var right := true
	for id: StringName in [&"side", &"side_big", &"rush"]:
		var w: float = f.timeline(id).winds_until
		var one: Array = took[[id, [1.0, 1.0]]]
		for k: float in [2.0, 0.5]:
			var now: Array = took[[id, [k, 1.0]]]
			right = right and w > 0.2 and absf(now[0] - one[0] - w * (k - 1.0)) < 0.05 and absf(now[1] - one[1]) < 0.05 and absf(now[2] - one[2] - w * (k - 1.0)) < 0.02
		var quick: Array = took[[id, [1.0, 1.5]]]
		right = right and absf(quick[0] - one[0] / 1.5) < 0.05 and absf(quick[1] - one[1] / 1.5) < 0.05 and absf(quick[2] - one[2] / 1.5) < 0.02
	_check("blade in the Lab: Wind-Up Time makes only its wind-up longer or shorter (the blow lasts as long, and it knows when it falls); Attack Speed makes all of it faster", right, took)
	# Every shot it fires is reached, each on its own, under a name of its own.
	var mine: Array = lab.section_titles().filter(func(s: String) -> bool: return s.begins_with(T + ": ") and lab.find_section(s).of_fight)
	var shots := {}
	for m in f.def.moves:
		for v in m.volleys:
			shots[v.shot] = true
	shots[f.def.guard_sends.shot] = true
	var homes := {}
	for s: String in mine:
		var o = lab.find_section(s).objects[0]
		if shots.has(o):
			homes[o] = s
	var called := {}
	for s: String in mine:
		called[lab.short_name(s)] = true
	var shots_ok: bool = shots.size() == 9 and homes.size() == 9 and called.size() == mine.size()
	if homes.size() == 9:
		var first = homes.keys()[0]
		var others: Array = homes.keys().slice(1).map(func(o): return o.damage)
		lab.set_value(homes[first], "damage", 77.0)
		shots_ok = shots_ok and is_equal_approx(first.damage, 77.0) and homes.keys().slice(1).map(func(o): return o.damage) == others
		lab.set_value(homes[first], "damage", null)
	_check("blade in the Lab: each of its flying cuts has its own settings (the one it sends back too), and no two things of it share a name", shots_ok, [shots.size(), homes.values(), called.size(), mine.size()])
	# What does nothing on a move isn't there; what does is.
	var has := func(id: String, prop: String) -> bool: return not lab.setting_info("%s: move %s" % [T, id], prop).is_empty()
	var left_out: bool = not has.call("side", "leap_far") and has.call("rush", "leap_far") and has.call("side", "step_stops_at") and not has.call("rush", "step_stops_at") \
		and has.call("side", "weight") and not has.call("after_dash", "weight") and not has.call("guard", "windup") and has.call("landing", "times_to_landing") and not has.call("side", "times_to_landing")
	var vol := T + ": move side volley 1"
	var rows_of_one: bool = not lab.needs_met(vol, "rain_height") and not lab.needs_met(vol, "rows") and lab.needs_met(vol, "lead_up") and not lab.needs_met(vol, "width")
	var of_many := []   # (what's between bursts and layers: only with more than one)
	for many: int in [1, 2]:
		lab.set_value(vol, "repeats", many)
		lab.set_value(vol, "layers", many)
		of_many.append(["every", "turn", "re_aim", "layer_slow"].map(func(s: String) -> bool: return lab.needs_met(vol, s)))
	lab.set_value(vol, "repeats", null)
	lab.set_value(vol, "layers", null)
	rows_of_one = rows_of_one and of_many == [[false, false, false, false], [true, true, true, true]]
	var says: String = by_id[&"side"].lab_readout()
	lab.set_value(T + ": move side", "windup", 2.0)
	var says_2: String = by_id[&"side"].lab_readout()
	lab.set_value(T + ": move side", "windup", null)
	_check("blade in the Lab: a move shows no setting that does nothing on it (a leap's, on one that never leaps), and says how long you have to read it",
		left_out and rows_of_one and has.call("side", "pause_after") and not has.call("guard", "pause_after") and absf(says.to_float() - f.seconds_of(by_id[&"side"], 0.0, f.timeline(&"side").acts_at)) < 0.01 and says_2.to_float() > says.to_float() + 0.3, [left_out, rows_of_one, says, says_2])
	# Pause After: only getting back from it when nothing follows. [until it stops, from there until it's done]
	var waits := {}
	for id: StringName in [&"side", &"side_big", &"cut"]:
		var chance: float = by_id[id].followup_chance
		var again: float = by_id[id].after_miss_chance
		by_id[id].followup_chance = 0.0
		by_id[id].after_miss_chance = 0.0
		for k: float in [1.0, 2.0]:
			lab.set_value("%s: move %s" % [T, id], "pause_after", k)
			for i in 40:
				f.global_position = at
				f.velocity = Vector3.ZERO
				await physics_frame
			f.blocked.erase(id)
			f.force_move(id)
			var t := [0, 0]
			while f.move != null and f.move.id == id and t[0] + t[1] < 400:
				t[int(f.stage == 3)] += 1
				await physics_frame
			f.blocked[id] = true
			waits[[id, k]] = [t[0] / 60.0, t[1] / 60.0, f.timeline(id).ends_at - f.timeline(id).stops_at]
			_clear("shots")
		lab.set_value("%s: move %s" % [T, id], "pause_after", null)
		by_id[id].followup_chance = chance
		by_id[id].after_miss_chance = again
	_check("blade in the Lab: Pause After makes only getting back from an attack longer (twice as long at 2), not its wind-up or its blow", waits.keys().all(func(w: Array) -> bool:
		return absf(waits[w][0] - waits[[w[0], 1.0]][0]) < 0.04 and absf(waits[w][1] - waits[[w[0], 1.0]][1] - waits[w][2] * (w[1] - 1.0)) < 0.05 and waits[w][2] > 0.3), waits)
	# Longest String: never more in a row than that, then it stops; and what follows comes as soon, however long the pause is.
	var rows := {}
	var follow_at := {}
	var cuts := [&"side", &"tall", &"back", &"side_next", &"tall_next", &"side_big", &"tall_big"]
	var kept := {}
	for id: StringName in cuts:
		kept[id] = by_id[id].followup_chance
		by_id[id].followup_chance = 1.0
		f.blocked.erase(id)
	f.reflexes.reflexes.clear()
	var began := []   # [tick, it came straight out of another]
	var tick := [0]
	var busy := [false]
	var note := func(_id: StringName) -> void: began.append([tick[0], busy[0]])
	f.move_started.connect(note)
	for how: Array in [[0, 1.0], [3, 1.0], [0, 4.0]]:
		lab.set_value(T + ": stats", "longest_string", how[0])
		for id: StringName in cuts:
			lab.set_value("%s: move %s" % [T, id], "pause_after", how[1])
		f.break_off()   # (its brain is off: back to idle)
		_put(f, at)
		_put(player, at + Vector3(0, 0.1, 3))
		began.clear()
		f.brain_on = true
		f.notice_if_idle()
		for i in 60 * 10:
			tick[0] += 1
			busy[0] = f.move != null
			player.velocity = Vector3.ZERO
			if f.distance() > 5.0:
				_put(player, f.global_position * Vector3(1, 0, 1) + Vector3(0, at.y + 0.1, 3))
			await physics_frame
		f.brain_on = false
		var most := 0
		var now := 0
		var gaps := []
		for i in began.size():
			now = now + 1 if began[i][1] else 1
			most = maxi(most, now)
			if began[i][1] and i > 0:
				gaps.append(began[i][0] - began[i - 1][0])
		rows[how] = [most, began.size(), began.filter(func(b: Array) -> bool: return not b[1]).size()]
		follow_at[how] = gaps.min() / 60.0 if not gaps.is_empty() else -1.0
	f.move_started.disconnect(note)
	for id: StringName in cuts:
		by_id[id].followup_chance = kept[id]
		lab.set_value("%s: move %s" % [T, id], "pause_after", null)
	lab.set_value(T + ": stats", "longest_string", null)
	_check("blade in the Lab: Longest String 3: never more than three in a row, then it stops and starts anew (0: it goes on); a long Pause After doesn't make what follows come later",
		rows[[0, 1.0]][0] > 6 and rows[[3, 1.0]][0] == 3 and rows[[3, 1.0]][2] >= 3 and absf(follow_at[[0, 4.0]] - follow_at[[0, 1.0]]) < 0.04, [rows, follow_at])
	player.invulnerable = inv
	player.global_position = was_at
	floor_box.queue_free()
	await _crowd_free([f])


## The line its red tall cut leaves when it misses you: it burns, blades come up through it once, a scar stays.
func _line_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	var wall = _test_box(at + Vector3(0, 10, 30.5), Vector3(80, 22, 1))
	player.invulnerable = false
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	var slit_of := func(f) -> Resource: return f._by_id[&"tall_big"].volleys[0].shot.slit
	var out := {}
	for how: String in ["on it", "beside it", "jump", "late dash", "up the wall", "beside it on the wall", "it got you", "you opened it", "switched off"]:
		_clear("cut_scars")
		_clear("cut_slits")
		_clear("shots")
		var f = await _beast_at(player, BLADE_BOSS, at, 8.0)
		_just_this(f, &"tall_big")
		var red = f._by_id[&"tall_big"]
		var chances := [red.followup_chance, red.after_miss_chance]
		red.followup_chance = 0.0
		red.after_miss_chance = 0.0
		var d = slit_of.call(f)
		if how == "switched off":
			d.on = false
		player.health = player.max_health
		player.dash.charges = 3.0
		await _frames(20)
		f.force_move(&"tall_big")
		f.blocked[&"tall_big"] = true
		var row := {"lost": 0.0, "burned": 0.0, "hits": 0, "line": false, "ring": false, "wall": 0.0, "early": false}
		var here := at + Vector3(0, 0.02, 8)
		var slipped := false
		var away := false
		for i in 260:
			f.global_position = at
			f.velocity = Vector3.ZERO
			var shot_out: bool = _shots().any(func(s) -> bool: return s.shooter == f)
			if shot_out and not away and how != "it got you":   # (you step aside of the cut itself)
				away = true
			var lines: Array = get_nodes_in_group("cut_slits")
			var line = lines[0] if not lines.is_empty() else null
			row["line"] = row["line"] or line != null
			var left: float = line.def.warn - line._t if line != null and line.state == 1 else INF
			var spot := here + Vector3(4, 0, 0) if away else here
			if line != null and line.state > 0:
				match how:
					"on it", "late dash", "jump", "you opened it":
						spot = here
					"beside it":
						spot = here + Vector3(1.6, 0, 0)
					"up the wall":
						spot = at + Vector3(0, 3.0, 29.3)
					"beside it on the wall":
						spot = at + Vector3(1.6, 3.0, 29.3)
				if how == "jump" and (left < 0.1 or line.state == 2):
					spot = here + Vector3.UP * 2.0
				if how == "you opened it" and left < 0.5 and not f.is_down():
					f.knock_down(1.4)
				for p in line.points:
					row["wall"] = maxf(row["wall"], p.y - at.y)
				row["ring"] = row["ring"] or get_first_node_in_group("hud").threat_ring.marks.has(line.get_instance_id())
			if line != null and line.state == 1:
				row["burned"] = maxf(row["burned"], line._t)
			var before: float = player.health
			if how == "late dash" and left < 0.06 and not slipped:
				slipped = true
				player.dash.start(Vector3.ZERO, Vector3.RIGHT)
			if not slipped:
				player.global_position = spot
				player.velocity = Vector3.ZERO
			await physics_frame
			if player.health < before - 0.01:
				row["hits"] += 1
				row["lost"] += before - player.health
				row["early"] = row["early"] or (how != "it got you" and (line == null or not is_instance_valid(line) or line._t > 0.2 and line.state == 1))
			if i > 70 and get_nodes_in_group("cut_slits").is_empty() and not shot_out and (away or row["hits"] > 0) and f.move == null:
				break
		row["scars"] = get_nodes_in_group("cut_scars").size()
		row["blades left"] = get_nodes_in_group("cut_scars").any(func(s) -> bool: return s._blades != null or s._light != null)
		out[how] = row
		d.on = true
		red.followup_chance = chances[0]
		red.after_miss_chance = chances[1]
		player.velocity = Vector3.ZERO
		await _hitstop_over()
		await _crowd_free([f])
		await _frames(15)
	var one := func(how: String, lost: float) -> bool: return out[how]["lost"] == lost and out[how]["hits"] == (1 if lost > 0.0 else 0)
	_check("the blade: its red tall cut misses you and its line burns a second on the floor and up the wall; then blades come up through all of it, once: 50 on it, on the floor and on the wall; beside it nothing",
		["on it", "up the wall"].all(func(h) -> bool: return one.call(h, 50.0) and not out[h]["early"]) and ["beside it", "beside it on the wall"].all(func(h) -> bool: return one.call(h, 0.0) and out[h]["line"])
		and absf(out["beside it"]["burned"] - 1.0) < 0.05 and out["beside it"]["wall"] > 4.5, out)
	_check("the blade: you get out of that line with a jump over it or a dash at the last moment", ["jump", "late dash"].all(func(h) -> bool: return one.call(h, 0.0) and out[h]["burned"] > 0.9), [out["jump"], out["late dash"]])
	_check("the blade: no blades come out of it when the cut got you, when you opened the boss, or with its switch off", one.call("it got you", 50.0) and out["it got you"]["burned"] == 0.0
		and one.call("you opened it", 0.0) and out["you opened it"]["burned"] > 0.3 and out["you opened it"]["burned"] < 0.7 and one.call("switched off", 0.0) and not out["switched off"]["line"] and out["switched off"]["scars"] == 0,
		[out["it got you"], out["you opened it"], out["switched off"]])
	_check("the blade: a scar stays of every line, nothing of it burns any more; standing on one that burns is on the ring",
		["on it", "beside it", "jump", "you opened it"].all(func(h) -> bool: return out[h]["scars"] == 1 and not out[h]["blades left"]) and out["on it"]["ring"] and not out["beside it"]["ring"],
		out.keys().map(func(h) -> Array: return [h, out[h]["scars"], out[h]["ring"]]))
	# Only that cut, again and again, by its own brain: never two lines burning at once, and no more scars than the setting says. A fight that ends leaves the scars, a new one doesn't.
	_clear("cut_scars")
	player.invulnerable = true
	var f = await _beast_at(player, BLADE_BOSS, at, 8.0, {"answer_chance": 0.0})
	_just_this(f, &"tall_big")
	f.brain_on = true
	var d = slit_of.call(f)
	var were: int = d.scars
	d.scars = 3
	var most := 0
	var sent := {}
	for i in 1500:
		player.global_position = at + Vector3(sin(i * 0.03) * 12.0, 0.02, 4.0 + cos(i * 0.03) * 12.0)
		var now: Array = get_nodes_in_group("cut_slits")
		for s in now:
			sent[s.get_instance_id()] = true
		most = maxi(most, now.filter(func(s) -> bool: return s.state == 1 or s.state == 2).size())
		await physics_frame
	var scars := get_nodes_in_group("cut_scars").size()
	_volley().clear_all(tree, [f])
	await _frames(2)
	var after_fight := [get_nodes_in_group("cut_scars").size(), get_nodes_in_group("cut_slits").size()]
	_volley().clear_all(tree)
	await _frames(2)
	_check("the blade: red tall cuts one after the other never burn two lines at once; the scars stop at the setting (3), stay when the fight ends and are gone for the next",
		sent.size() >= 5 and most == 1 and scars == 3 and after_fight[0] >= 3 and after_fight[1] == 0 and get_nodes_in_group("cut_scars").is_empty(), [sent.size(), most, scars, after_fight, get_nodes_in_group("cut_scars").size()])
	d.scars = were
	await _crowd_free([f])
	floor_box.queue_free()
	wall.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


func _volley() -> Script:
	return load("res://scripts/projectiles/volley.gd")


## The shapes it draws in the air from far off: a cross, a wheel, a cut as wide as the hall. Each has its own way out, and a hole in it is a hole.
func _shape_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1500)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	player.invulnerable = false
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	var glints := [0]
	var count := func(_f, _at, _left) -> void: glints[0] += 1
	var events = load("res://scripts/enemies/fighter/fighters.gd").events
	events.glint.connect(count)
	var out := {}
	# [move, where you are once it's off (from where you stood), what else you do]
	var ways := {
		"cross: stand": [&"cross", Vector3.ZERO], "cross: on an arm": [&"cross", Vector3(2.8, 2.2, 0)], "cross: between its arms": [&"cross", Vector3(2.3, 0, 0)],
		"cross: punch": [&"cross", Vector3.ZERO], "cross: in it as it's drawn": [&"cross", Vector3(12, 0, 0)], "cross: you opened it": [&"cross", Vector3.ZERO],
		"wheel: stand": [&"wheel", Vector3.ZERO], "wheel: through its middle": [&"wheel", Vector3(0, 2.0, 0)], "wheel: its side": [&"wheel", Vector3(5.9, 5.5, 0)],
		"wide: stand": [&"wide", Vector3.ZERO], "wide: far aside": [&"wide", Vector3(26, 0, 0)], "wide: slide": [&"wide", Vector3.ZERO], "wide: jump": [&"wide", Vector3(0, 2.2, 0)], "wide: dash": [&"wide", Vector3.ZERO],
		"cut: stand": [&"cut", Vector3.ZERO]}
	for how: String in ways:
		var id: StringName = ways[how][0]
		_clear("shots")
		var f = await _beast_at(player, BLADE_BOSS, at, 18.0)
		_just_this(f, id)
		var chance: float = f._by_id[id].followup_chance
		f._by_id[id].followup_chance = 0.0
		player.health = player.max_health
		player.dash.charges = 3.0
		player.sword.guard._lowered = 9.0
		await _frames(15)
		glints[0] = 0
		f.force_move(id)
		f.blocked[id] = true
		var here := at + Vector3(0, 0.02, 18)
		var row := {"lost": 0.0, "drawn for": 0.0, "lost as it's drawn": 0.0, "sent": false, "opened": false, "tall": 9.0}
		var did := false
		var seen := false
		for i in 260:
			f.global_position = at
			f.velocity = Vector3.ZERO
			var shot = null
			for s in _shots():
				shot = s if s.shooter == f and not s.ended else shot
			seen = seen or shot != null
			var drawing: bool = shot != null and shot.drawing()
			var near: float = absf(shot.global_position.z - here.z) if shot != null else INF
			var spot: Vector3 = here + (ways[how][1] if seen and not drawing else Vector3.ZERO)
			if drawing:
				row["drawn for"] += 1.0 / 60.0
				if how == "cross: in it as it's drawn":
					spot = Vector3(at.x, at.y + 0.02, shot.global_position.z)
				if how == "cross: you opened it" and row["drawn for"] > 0.4 and not did:
					did = true
					f.knock_down(1.4)
			elif shot != null and not did:
				match how:
					"cross: punch":
						_aim_at(player, f.global_position + Vector3.UP * 1.5)
						if glints[0] > 0:
							did = true
							player.fist.punch()
					"wide: dash":
						if near < 2.0:
							did = true
							player.dash.start(Vector3.ZERO, Vector3.FORWARD)
					"wide: slide":
						if near < 9.0:
							did = true
							player.velocity = Vector3(15, 0, 0)
							Input.action_press("slide")
			if shot != null and shot.is_parried:
				row["sent"] = true
			row["opened"] = row["opened"] or (f.is_down() and how == "cross: punch")
			if how == "wide: slide" and shot != null and not drawing and near < 3.0:
				row["tall"] = minf(row["tall"], player.collider.shape.height)
			if not (did and how == "wide: dash"):
				player.global_position = spot
				if not (did and how == "wide: slide"):
					player.velocity = Vector3.ZERO
			var before: float = player.health
			await physics_frame
			var lost: float = maxf(before - player.health, 0.0)
			row["lost"] += lost
			if drawing:
				row["lost as it's drawn"] += lost
			if seen and shot == null and f.move == null and (how != "cross: punch" or row["opened"]):
				break
		Input.action_release("slide")
		row["glints"] = glints[0]
		out[how] = row
		f._by_id[id].followup_chance = chance
		player.velocity = Vector3.ZERO
		await _hitstop_over()
		await _crowd_free([f])
		await _frames(10)
	events.glint.disconnect(count)
	var lost_is := func(how: String, n: float) -> bool: return absf(out[how]["lost"] - n) < 0.1
	_check("the blade's cross: its arms hit you (25), between them you're safe; a punch as it glints sends it back and opens the boss",
		lost_is.call("cross: stand", 25.0) and lost_is.call("cross: on an arm", 25.0) and lost_is.call("cross: between its arms", 0.0)
		and lost_is.call("cross: punch", 0.0) and out["cross: punch"]["sent"] and out["cross: punch"]["opened"], out)
	_check("the blade's wheel: 50 from its bottom and from its side, nothing in its middle", lost_is.call("wheel: stand", 50.0) and lost_is.call("wheel: its side", 50.0) and lost_is.call("wheel: through its middle", 0.0), out)
	_check("the blade's wide cut: 50 wherever you stand, and sliding doesn't get you under it; a jump or a dash does it",
		lost_is.call("wide: stand", 50.0) and lost_is.call("wide: far aside", 50.0) and lost_is.call("wide: slide", 50.0) and out["wide: slide"]["tall"] < 1.0 and lost_is.call("wide: jump", 0.0) and lost_is.call("wide: dash", 0.0), out)
	_check("the blade: a shape does nothing to you while it's drawn (about a second), and opening the boss wipes it out",
		["cross: stand", "wheel: stand", "wide: stand"].all(func(h) -> bool: return out[h]["drawn for"] > 0.85 and out[h]["drawn for"] < 1.2) and out.values().all(func(r) -> bool: return r["lost as it's drawn"] == 0.0)
		and lost_is.call("cross: in it as it's drawn", 0.0) and lost_is.call("cross: you opened it", 0.0) and out["cross: you opened it"]["drawn for"] < 0.6, out)
	_check("the blade: what you can parry from far off glints once, its flying cut too; the red ones never",
		["cross: stand", "cut: stand"].all(func(h) -> bool: return out[h]["glints"] == 1) and ["wheel: stand", "wide: stand"].all(func(h) -> bool: return out[h]["glints"] == 0), out.keys().map(func(h) -> Array: return [h, out[h]["glints"]]))
	# Only from far off.
	var g = await _beast_at(player, BLADE_BOSS, at, 18.0)
	var picks := {}
	for dist: float in [8.0, 20.0]:
		var n := 0
		for i in 600:
			var m = load("res://scripts/enemies/moves/move_picker.gd").pick(g.moves, &"fight", g.phase, dist, 0.0, {}, g.rng)
			n += 1 if m != null and m.id in [&"cross", &"wheel", &"wide"] else 0
		picks[dist] = n / 600.0
	_check("the blade: it draws its shapes only from far off, and then about one time in three", picks[8.0] == 0.0 and picks[20.0] > 0.25 and picks[20.0] < 0.6, picks)
	await _crowd_free([g])
	_clear("shots")
	floor_box.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


## It learns which side you always dash to: then each of its red cuts has a second one behind it, where that dash would end.
func _side_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1700)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	var l := Vector3.LEFT     # (you stand on its +z side and look at it: your left is -x)
	var r := Vector3.RIGHT
	var fw := Vector3.FORWARD
	var out := {}
	# [the dashes it has seen, its red cut, where you dash from it this time]
	var ways := {"never dashed": [[], &"tall_big", l], "two to the left": [[l, l], &"tall_big", l],
		"left, again left": [[l, l, l], &"tall_big", l], "left, now right": [[l, l, l], &"tall_big", r], "right, again right": [[r, r, r], &"tall_big", r],
		"left, again left (flat cut)": [[l, l, l], &"side_big", l], "left, now right (flat cut)": [[l, l, l], &"side_big", r],
		"left, now standing": [[l, l, l], &"tall_big", Vector3.ZERO],
		"mixed": [[l, l, l, r, r], &"tall_big", l], "at it": [[fw, fw, fw], &"tall_big", l], "long ago": [[l, l, l], &"tall_big", l],
		"wall there": [[l, l, l], &"tall_big", r], "switched off": [[l, l, l], &"tall_big", l]}
	for how: String in ways:
		_clear("shots")
		_clear("cut_slits")
		_clear("cut_scars")
		var f = await _beast_at(player, BLADE_BOSS, at, 10.0)
		f.def.dash_habit_after = 0 if how == "switched off" else 3
		var id: StringName = ways[how][1]
		_just_this(f, id)
		var m = f._by_id[id]
		var chances := [m.followup_chance, m.after_miss_chance]
		m.followup_chance = 0.0
		m.after_miss_chance = 0.0
		f._go(&"fight")
		var here := at + Vector3(0, 0.02, 10)
		player.invulnerable = true
		for d: Vector3 in ways[how][0]:
			_put(player, here)
			player.velocity = Vector3.ZERO
			await _frames(3)
			player.dash.charges = 3.0
			player.dash.start(Vector3.ZERO, d)
			await _until(func() -> bool: return not player.dash.active(), 60)
			await _frames(2)
		if how == "long ago":
			for i in int(f.def.habit_memory * 60.0) + 60:
				f.habits._fade(1.0 / 60.0)
		var wall = _test_box(here + Vector3(-2.5, 3, 0), Vector3(1, 6, 12)) if how == "wall there" else null
		player.invulnerable = false
		player.health = player.max_health
		player.dash.charges = 3.0
		_put(player, here)
		await _frames(5)
		f._go(&"fight")
		f.force_move(id)
		f.blocked[id] = true
		var shots := {}
		var row := {"cuts": 0, "lost": 0.0, "apart": 0.0}
		var did := false
		for i in 240:
			f.global_position = at
			f.velocity = Vector3.ZERO
			var first = null
			for s in _shots():
				if s.shooter == f:
					if not shots.has(s.get_instance_id()):
						shots[s.get_instance_id()] = i
					if not s.aside and not s.ended:
						first = s
			if first != null and not did and (here.z - first.global_position.z) / first.velocity.length() < 0.1:
				did = true
				if ways[how][2] != Vector3.ZERO:
					player.dash.start(Vector3.ZERO, ways[how][2])
			if not did:
				player.global_position = here
				player.velocity = Vector3.ZERO
			var before: float = player.health
			_clear("cut_slits")   # (the line it leaves is another check's)
			await physics_frame
			row["lost"] += maxf(before - player.health, 0.0)
			if did and _shots().is_empty() and f.move == null:
				break
		row["cuts"] = shots.size()
		row["apart"] = snappedf((shots.values().max() - shots.values().min()) / 60.0, 0.01) if not shots.is_empty() else -1.0
		row["dashed"] = did
		out[how] = row
		m.followup_chance = chances[0]
		m.after_miss_chance = chances[1]
		f.def.dash_habit_after = 3
		if wall != null:
			wall.queue_free()
		player.velocity = Vector3.ZERO
		await _hitstop_over()
		await _crowd_free([f])
		await _frames(10)
	_check("the blade: it has seen you dash to one side three times: its red cuts have a second one, a moment later, that gets you as you dash there again (50)",
		["left, again left", "right, again right", "left, again left (flat cut)"].all(func(h) -> bool: return out[h]["cuts"] == 2 and out[h]["lost"] == 50.0 and out[h]["apart"] >= 0.06), out)
	_check("the blade: dash the other way and both cuts miss you", ["left, now right", "left, now right (flat cut)"].all(func(h) -> bool: return out[h]["cuts"] == 2 and out[h]["lost"] == 0.0 and out[h]["dashed"]), out)
	_check("the blade: stand still and only the first one gets you (50)", out["left, now standing"]["cuts"] == 2 and out["left, now standing"]["lost"] == 50.0, out["left, now standing"])
	_check("the blade: no second cut before it's sure, when you mix your sides, dash at it, when it's long ago, with a wall on that side, or switched off",
		["never dashed", "two to the left", "mixed", "at it", "long ago", "wall there", "switched off"].all(func(h) -> bool: return out[h]["cuts"] == 1), out)
	_clear("cut_slits")
	_clear("cut_scars")
	floor_box.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


## Half its health is gone (LastAct): it cuts round the hall, the whole floor comes loose and goes down with you both on it, it gets dark, and it goes on
## in the shaft, on that floor: the same boss, the same health, its phase 2. Nothing can hurt you meanwhile. Only there can it be beaten. The next try
## is in the hall again.
func _ending_checks() -> void:
	var player = await _switch_mode(29, 20)
	var run = get_first_node_in_group("run")
	var slit = load("res://resources/enemies/slits/blade_line.tres")
	var out := {}
	var after := []
	for how: String in ["on the floor", "hanging on a wall", "switched off"]:
		await _until(func() -> bool: return run.fight != null and not run.fight.all_fighters().is_empty(), 200)
		await _countdown_over()
		player = get_first_node_in_group("player")
		var ar = run.fight
		var f = ar.all_fighters()[0]
		var fl = ar.get_node("LooseFloor")
		f.brain_on = false
		var breaks = f.def.phases[0].last_act
		breaks.on = how != "switched off"
		player.invulnerable = false
		var plane: float = player.fall_height()
		_put(player, ar.global_position + Vector3(6, 0.1, 10))
		await _frames(10)
		var scars := [[Vector2(-20, -9), Vector2(24, 3)], [Vector2(5, -25), Vector2(-9, 26)]]
		for s: Array in scars:   # (as its red cuts leave them)
			var c = load("res://scripts/projectiles/cut_slit.gd").new()
			c.def = slit
			c.shooter = f
			ar.add_child(c)
			for i in 41:
				var p: Vector2 = (s[0] as Vector2).lerp(s[1], i / 40.0)
				c.points.append(fl.to_global(Vector3(p.x, 0.02, p.y)))
				c.normals.append(Vector3.UP)
			c.put_out()
		var row := {"wide": fl.cut_radius, "stood": true, "won early": false, "clock": 0.0, "hurt him": false, "fell": 0.0, "dark": false, "ticks": 0, "holes": [], "off it": 0, "rides": 0, "acted": false}
		player.health = 63.0
		var clock: float = run.time
		var full: float = f.health.max_health
		var mark: float = f.def.phases[0].at_health
		f.health.take_damage(1.0e6, f.global_position)   # (one hit, however big, stops there)
		row["left"] = f.health.health / full
		await physics_frame
		await physics_frame
		var act = get_first_node_in_group("last_acts")
		row["acted"] = act != null
		var stood_at: Vector3 = player.global_position
		var was_at := [Vector3.ZERO, Vector3.ZERO]   # (you and he, from the middle of the floor)
		var lab = root.get_node("Lab")
		for t in 900:
			if ar.place == 2 and not ar.in_interlude:
				break
			if t == 40 and how == "on the floor":   # (F2, twice: all your numbers go on the game again. Nothing can hurt you all the same)
				lab.ab_swap()
				lab.ab_swap()
				lab.ab_stop()
				row["falls as far as it goes"] = player.fall_height() < -1000.0
			if act != null and act.state < 4:
				row["stood"] = row["stood"] and player.global_position.y > ar.global_position.y - 0.6
				row["hurt him"] = row["hurt him"] or f.health.take_damage(50.0, f.global_position) or f.health.health < full * mark - 0.01
			player.take_hit(50.0, Vector3.FORWARD, "test")
			if how == "hanging on a wall" and act.state in [4, 5]:
				_put(player, ar.global_position + Vector3(0, 8, 30))
			if ar.place == 1:
				row["fell"] = maxf(row["fell"], ar.global_position.y - player.global_position.y)
				row["dark"] = row["dark"] or act != null and act.dark > 0.9
				row["clock"] = run.time - clock
			row["ticks"] += 1
			if ar.place == 1 and act != null and how == "on the floor":
				if act.state in [4, 5]:   # (as it goes down you stand on it as on any floor, and so does he)
					row["rides"] += 1
					row["off it"] += int(absf(player.global_position.y - fl.top().y) > 0.1 or absf(f.global_position.y - fl.top().y) > 0.1 or player.global_position.distance_to(stood_at) > 0.1 + absf(player.global_position.y - stood_at.y))
					if act.state == 4 and row["holes"].is_empty() and fl.top().y < -2.0:
						row["holes"] = _holes(ar, fl.top(), fl.cut_radius - 0.5, [player, f])
				was_at = [player.global_position - fl.top(), f.global_position - fl.top()]
			await physics_frame
		var health: float = player.health
		player.invulnerable = true
		await _until(func() -> bool: return player.is_on_floor(), 120)
		var shaft = _fall_of(ar)
		row["goes on"] = [ar.all_fighters() == [f], not ar.won and run.state == run.State.FIGHT, f.phase == 2, absf(f.health.health - full * mark) < 0.01, not f.health.is_dead, health == 63.0, ar.get_node_or_null("LooseFloor") == null, shaft != null]
		row["both on the floor"] = shaft != null and absf(player.global_position.y - shaft.global_position.y) < 0.3 and await _until(func() -> bool: return f.is_on_floor(), 60)
		if how == "on the floor" and shaft != null:
			row["kept places"] = maxf((player.global_position - shaft.global_position).distance_to(was_at[0]), (f.global_position - shaft.global_position).distance_to(was_at[1]))
			row["scars"] = shaft.scars.size()
		f.receive_hit(load("res://scripts/combat/combat.gd").hit_info(&"hit", 60.0, f.global_position + Vector3.UP))
		row["you hurt it there"] = f.health.health < full * mark - 0.01
		# and there it's beaten (through phase 3, at a third of its health): it goes limp and comes apart, no burst, no confetti (its real end isn't built yet)
		f.brain_on = false
		f.cancel_move()
		f.skip_to_phase(3)
		await physics_frame
		var pace := 1.0
		f.health.take_damage(1.0e6, f.global_position)
		row["limp"] = f._anim.current_animation == "end_limp"
		for i in 60:
			pace = minf(pace, Engine.time_scale)
			await physics_frame
		row["won"] = ar.won and run.state == run.State.WON and pace == 1.0 and not f.feel.kill_look().kill_bursts_enabled and not f.get_node("Body").visible
		out[how] = row
		breaks.on = true
		var which: int = ar.get_instance_id()
		run.fight.retry()
		await _until(func() -> bool: return run.fight != null and is_instance_valid(run.fight) and run.fight.get_instance_id() != which, 60)
		await _frames(30)
		player = get_first_node_in_group("player")
		player.invulnerable = false
		var now = run.fight
		after.append([player.global_position.y > now.global_position.y - 0.3, player.is_on_floor(), player.process_mode != Node.PROCESS_MODE_DISABLED, is_equal_approx(player.fall_height(), plane),
			now.place == 1 and now.all_fighters()[0].phase == 1, not now.get_node("LooseFloor").loose, get_nodes_in_group("last_acts").is_empty(), now.all_fighters()[0]._by_id.has(&"cut")])
	var a: Dictionary = out["on the floor"]
	_check("the blade breaks the floor: at its mark (two thirds of its health), however hard the hit; it goes round, you stand and can't be hurt (F2 in the middle of it changes nothing), nor can it, and your time stands still",
		a["falls as far as it goes"] and a["acted"] and absf(a["left"] - 2.0 / 3.0) < 0.001 and a["stood"] and not a["hurt him"] and a["clock"] == 0.0, a)
	_check("the blade breaks the floor: it goes down whole, one round piece 30 m from its middle to its edge, with you both standing on it as on any floor, and within 8 seconds it's dark and you're in the shaft",
		a["holes"] == ["none"] and is_equal_approx(a["wide"], 30.0) and a["rides"] > 60 and a["off it"] == 0 and a["dark"] and a["fell"] > 10.0 and a["ticks"] < 8 * Engine.physics_ticks_per_second, a)
	_check("the blade breaks the floor: in the shaft it's that same floor: each of you where you were on it, and the fight's scars are still in it", a["kept places"] < 0.3 and a["scars"] == 2, a)
	for how: String in out:
		var r: Dictionary = out[how]
		_check("the blade's phase 2 (%s): the same boss goes on with the health it had, you with yours, both on the floor" % how, r["goes on"].all(func(x: bool) -> bool: return x) and r["both on the floor"], r)
		_check("the blade's phase 2 (%s): there you can hurt it, and (after phase 3) beat it: it goes limp and comes apart without a burst or confetti, and you've won" % how, r["you hurt it there"] and r["limp"] and r["won"], r)
	_check("the blade breaks the floor: switched off you're both down there at once", not out["switched off"]["acted"] and out["switched off"]["ticks"] < 10, out["switched off"])
	_check("the blade: the next try is in its hall again, from the beginning, and you're as you were", after.all(func(r: Array) -> bool: return r.all(func(x: bool) -> bool: return x)), after)
	await _mode_back()
	await _lost_is_over_checks()


# You set it on fire, then you die: the burn takes it to its mark behind the death screen, and nothing begins there any more.
func _lost_is_over_checks() -> void:
	await _fights_like_start(29)
	var ar = get_first_node_in_group("run").fight
	var f = ar.all_fighters()[0]
	var player = get_first_node_in_group("player")
	var mark: float = f.def.phases[0].at_health * f.health.max_health
	f.health.health = mark + 3.0
	f.conditions.apply(load("res://resources/conditions/burning.tres"), player)
	player.invulnerable = false
	player.take_hit(1.0e6, Vector3.FORWARD, "test")
	await _until(func() -> bool: return ar.lost, 60)
	var over: bool = ar.lost and f.health.health > mark
	var lies_at: Vector3 = player.global_position
	await _until(func() -> bool: return f.health.health <= mark, 400)
	var burned: bool = f.health.health <= mark
	await _frames(10)
	_check("the blade: once you've died a burn that takes it to its mark begins no phase: the hall stays, and you stay where you fell",
		over and burned and f.phase == 1 and ar.place == 1 and not ar.in_interlude and player.global_position.distance_to(lies_at) < 0.1,
		[over, burned, f.phase, ar.place, ar.in_interlude, player.global_position.distance_to(lies_at)])
	await _mode_back()


# The shaft it's in now, or null.
func _fall_of(ar):
	var found: Array = ar.find_children("*", "PitRoom", true, false)
	return found[0] if not found.is_empty() else null


# Where there's no floor at that height, out to `far` metres from `mid`: ["none"] if it's all there.
func _holes(ar, mid: Vector3, far: float, besides: Array) -> Array:
	var out := []
	var space: PhysicsDirectSpaceState3D = ar.get_world_3d().direct_space_state
	var skip: Array = besides.map(func(b) -> RID: return b.get_rid())
	for ring in 13:
		for i in 48:
			var p := mid + Vector3(sin(i * TAU / 48), 0, cos(i * TAU / 48)) * far * ring / 12.0
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.0, p + Vector3.DOWN * 1.0, 1, skip))
			if hit.is_empty() or absf(hit["position"].y - mid.y) > 0.05:
				out.append(p.snapped(Vector3.ONE))
	return out if not out.is_empty() else ["none"]


## Its hall (WayIn, WallCuts): no 3-2-1, it cuts its way in through the wall while you can already move; its flying cuts stay in the wall from try
## to try; a retry has the hall's own light again.
func _hall_checks() -> void:
	await _switch_mode(29, 1)
	await _until(func() -> bool:
		var r = get_first_node_in_group("run")
		return r != null and r.fight != null and is_instance_valid(r.fight) and r.way_in != null, 300)
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	var first = await _way_in_seen(run, player)
	_check("the blade: no 3-2-1: it cuts its way in through the wall, about 3 s the first time; you can move meanwhile", first["came"] and first["free"] and first["moved"] > 2.0 and first["no count"] and absf(first["took"] - 3.0) < 0.15, first)
	_check("the blade: until it's in it's behind the wall, then in the hole, and nothing hurts it; then it stands in its place and fights", first["behind"] and first["in the hole"] and first["whole"] and first["at its place"] < 0.6 and first["fights"], first)
	# its flying cuts stay in the wall
	var ar = run.fight
	var f = ar.all_fighters()[0]
	var w = ar.get_node("WallCuts")
	w.list().clear()
	w._again()
	await _frames(150)   # (an earlier section's light in it goes first)
	f.brain_on = false
	f.cancel_move()
	_clear("shots")   # (only the one it sends now)
	w.list().clear()
	w._again()
	await _frames(60)
	player.invulnerable = true
	var light_closed: float = w.lamps().map(func(l) -> float: return l.light_energy).max()
	_put(player, ar.global_position + Vector3(0, 0.1, 6))
	_put(f, ar.global_position + Vector3(0, 0.1, -8))
	await _frames(5)
	f.force_move(&"cut")
	await _until(func() -> bool: return not _shots().is_empty(), 200)
	_put(player, ar.global_position + Vector3(20, 0.1, 6))   # (you're out of its way)
	await _until(func() -> bool: return not w.list().is_empty(), 300)
	var own: Array = w.list().duplicate(true)
	f.brain_on = false
	f.cancel_move()
	_check("the blade: a flying cut that gets past you stays in the wall where it hit", own.size() == 1 and w._shown.size() == 1 and absf(angle_difference(own[0][0], 0.0)) < 0.5 and absf(own[0][2]) > 0.5 if not own.is_empty() else false, own)
	for i in 50:
		var a: float = i * 0.31
		w.add(ar.global_position + Vector3(sin(a) * 31.5, 4.0, cos(a) * 31.5), Vector3.UP * 3.0)
	await _frames(150)
	var light_open: float = w.lamps().map(func(l) -> float: return l.light_energy).max()
	var kept: Array = w.list().duplicate(true)
	var low: bool = kept.all(func(c) -> bool: return c[1] - absf(c[3]) > -8.0)
	_check("the blade: only so many stay (the oldest closes), and they light the hall, up to a limit", kept.size() == w.cuts_kept and w._shown.size() == kept.size() and not kept.has(own[0] if not own.is_empty() else null) and low
		and light_open > light_closed + 1.0 and light_open <= w.light_when_closed + w.light_from_cuts + 0.01, [kept.size(), w._shown.size(), light_closed, light_open])
	var bright_was: float = w.cut_brightness
	w.cut_brightness = 0.0
	await _frames(150)
	var light_dark_cuts: float = w.lamps().map(func(l) -> float: return l.light_energy).max()
	w.cut_brightness = bright_was
	_check("the blade: how bright the cuts themselves are changes nothing in how much they light the hall", absf(light_dark_cuts - light_open) < 0.05, [light_open, light_dark_cuts])
	# a death, and again
	var skies = root.get_node("Skies")
	var sky_was := [skies.active(), skies._cur.get("ambient_color"), skies._cur.get("ambient_energy")]
	ar._on_player_died()
	await _frames(5)
	ar.retry()
	player = get_first_node_in_group("player")
	var again = await _way_in_seen(run, player)
	_check("the blade: after a death it comes in again, in about 1 s", again["came"] and again["free"] and again["no count"] and absf(again["took"] - 1.0) < 0.15 and again["in the hole"] and again["whole"] and again["at its place"] < 0.6 and again["fights"], again)
	ar = run.fight
	w = ar.get_node("WallCuts")
	_check("the blade: the cuts in the wall are still there on the next try", w.list() == kept and w._shown.size() == kept.size(), [w.list().size(), w._shown.size()])
	ar.all_fighters()[0].brain_on = false
	await _frames(180)
	var sky_now := [skies.active(), skies._cur.get("ambient_color"), skies._cur.get("ambient_energy")]
	_check("a boss's place has its own light again after a death", sky_was[0] and sky_now[0] and (sky_was[1] as Color).is_equal_approx(sky_now[1]) and absf(sky_was[2] - sky_now[2]) < 0.02, [sky_was, sky_now])
	# you stand where it lands
	ar._on_player_died()
	await _frames(5)
	ar.retry()
	ar = run.fight
	player.invulnerable = true
	for i in 100:
		if run.way_in == null:
			break
		_put(player, ar.global_position + Vector3(0.5, 0.1, -16))
		await physics_frame
	f = ar.all_fighters()[0]
	var gap := Vector2(f.global_position.x - player.global_position.x, f.global_position.z - player.global_position.z).length()
	var mid := Vector2(f.global_position.x - ar.global_position.x, f.global_position.z - ar.global_position.z).length()
	_check("the blade: stand where it comes down and it lands short of you, inside the hall", gap >= 5.0 and mid < 31.0, [gap, mid])
	# switched off: as any other boss
	var lab = root.get_node("Lab")   # (as you do it: its value is on the next try's boss too)
	var title: String = ar.all_fighters()[0].def.title
	var way := title + ": way in"
	lab.set_value(way, "on", false)
	w = ar.get_node("WallCuts")
	w.on = false
	var none: bool = w._shown.is_empty()
	w.add(ar.global_position + Vector3(0, 4, 31.5), Vector3.UP * 3.0)
	none = none and w._shown.is_empty() and w.list().size() == kept.size()
	w.on = true
	var back: bool = w._shown.size() == kept.size()
	f = ar.all_fighters()[0]   # (not the one before: that try is gone)
	run.start_warmup()
	var usual := [run.way_in == null, player.controls_locked]
	await _countdown_over()
	ar._on_player_died()
	await _frames(5)
	ar.retry()
	await physics_frame
	usual.append_array([run.state == run.State.FIGHT, run.way_in == null, run.fight.all_fighters()[0].visible])
	lab.set_value(way, "on", null)
	_check("the blade: its way in switched off is the usual 3-2-1, and straight in after a death; the cuts in the wall have their own switch", none and back and not usual.has(false), [none, back, usual])
	w = run.fight.get_node("WallCuts")
	w.list().clear()
	# the game closed and opened again: they're in the file of your tries
	var FR = load("res://scripts/enemies/arena/fight_records.gd")
	var records_was: Dictionary = FR.all
	var loaded_was: bool = FR.loaded
	FR.path = "user://test_wall_cuts.json"
	FR.all = {}
	FR.loaded = true
	w = run.fight.get_node("WallCuts")
	await _until(func() -> bool: return w._ready_now, 30)
	w._again()
	for i in 3:
		w.add(run.fight.global_position + Vector3(sin(i + 1.0) * 31.5, 4.0, cos(i + 1.0) * 31.5), Vector3(0, 3, 0), i)
	var put: Array = w.list().duplicate(true)
	FR.save()
	FR.all = {}
	FR.loaded = false
	w._again()
	var read: Array = w.list()
	var same: bool = put.size() == 3 and read.size() == 3 and w._shown.size() == 3
	for i in mini(put.size(), read.size()):
		for k in 5:
			same = same and absf(float(put[i][k]) - float(read[i][k])) < 0.001
	DirAccess.remove_absolute(FR.path)
	FR.path = FR.PATH
	FR.all = records_was
	FR.loaded = loaded_was
	await _frames(5)
	run.fight.retry()
	await _frames(20)
	w = run.fight.get_node("WallCuts")
	w._again()
	_check("the blade: the cuts in the wall are still there after the game was closed", same, [put, read])
	var homes := [lab.path_of(way, "time_first_try"), lab.path_of(title + ": hall", "cuts_kept")]
	_check("the blade: its way in and its hall are in the Lab, under it", homes == ["Enemies  ›  %s  ›  Way in  ›  time_first_try" % title, "Enemies  ›  %s  ›  Hall  ›  cuts_kept" % title], homes)
	await _mode_back()


func _way_in_seen(run, player) -> Dictionary:
	var out := {"came": run.way_in != null and run.state == run.State.WARMUP, "free": not player.controls_locked, "no count": true, "behind": false, "in the hole": false, "whole": true}
	if not out["came"]:
		return out
	var f = run.fight.all_fighters()[0]
	var place: Vector3 = run.fight.spots(1)[0].global_position
	var combat = load("res://scripts/combat/combat.gd")
	var mid: Vector3 = run.fight.global_position
	player.invulnerable = true
	out["behind"] = not f.visible and f.global_position.distance_to(mid) > 34.0
	var counts := []
	var seen := func(n: int) -> void: counts.append(n)
	run.countdown_tick.connect(seen)
	var health: float = f.health.health
	var from: Vector3 = player.global_position
	var left0: float = run.warmup_left
	var ticks := 0
	Input.action_press("move_forward")
	while run.state == run.State.WARMUP and ticks < 400:
		if f.visible and not out["in the hole"]:
			out["in the hole"] = f.global_position.distance_to(mid) > 28.0 and f.global_position.y > mid.y + 1.0
		out["whole"] = out["whole"] and not combat.can_hurt(f)   # (what every hit of yours asks)
		ticks += 1
		if ticks == 30:
			Input.action_release("move_forward")
		await physics_frame
	Input.action_release("move_forward")
	run.countdown_tick.disconnect(seen)
	out["moved"] = snappedf(player.global_position.distance_to(from), 0.1)
	out["took"] = snappedf(ticks / 60.0, 0.01)
	out["asked for"] = left0
	out["no count"] = counts.is_empty()
	out["whole"] = out["whole"] and is_equal_approx(f.health.health, health) and combat.can_hurt(f)
	out["at its place"] = snappedf(Vector2(f.global_position.x - place.x, f.global_position.z - place.z).length(), 0.01)
	out["fights"] = f.visible and f.brain_on and f.is_physics_processing()
	return out

# ---------------------------------------------------------------- phase 2, the fall (docs/bosses.md, "The hole under the hall")

## The same boss, to the last move and number, on one whole round floor that touches the walls. It has landed: nothing in there falls.
func _fall_checks() -> void:
	var hall := await _fights_like(29)
	var here := await _fights_like(30)
	var run = get_first_node_in_group("run")
	var ar = run.fight
	var f = ar.all_fighters()[0]
	var fl = _fall_of(ar)
	var player = get_first_node_in_group("player")
	f.brain_on = false
	f.break_off()
	_clear("shots")
	_clear("volleys")
	var p = f.def.phases[0]
	var same: Array = [f.phase == 2, f.moves == f.def.moves, p.add_moves.is_empty(), p.remove_moves.is_empty(), p.speed == 1.0, f.attack_pace() == hall["pace"], f.mover.get_script() == hall["mover"], f.mover.accel == hall["accel"], p.opening_move == &""]
	# It picks its moves as often as in the hall too, from near and from far off, and they cool as long.
	var MP = load("res://scripts/enemies/moves/move_picker.gd")
	var picks := func(phase: int, dist: float) -> Dictionary:
		var r := RandomNumberGenerator.new()
		r.seed = 5
		var got := {}
		for i in 600:
			var m = MP.pick(f.def.moves, &"fight", phase, dist, 0.0, {}, r)
			got[m.id] = got.get(m.id, 0) + 1
		return got
	var far_hall: Dictionary = picks.call(1, 20.0)
	var far_fall: Dictionary = picks.call(2, 20.0)
	var near_hall: Dictionary = picks.call(1, 5.0)
	var near_fall: Dictionary = picks.call(2, 5.0)
	f.start_move(f._by_id[&"cross"])
	var cools_here: float = f.cooling[&"cross"]
	f.break_off()
	_clear("shots")
	_clear("volleys")
	_check("the fall: it picks its moves as often as in the hall, near and from far off, and they cool as long",
		far_hall.size() > 3 and near_hall.size() > 3 and far_hall == far_fall and near_hall == near_fall and is_equal_approx(cools_here, f._by_id[&"cross"].cooldown),
		[far_hall, far_fall, near_hall, near_fall, cools_here, f._by_id[&"cross"].cooldown])
	_check("the fall: it's the same boss: its moves are the hall's and no others, as fast, walking as it did", not same.has(false), same)
	var likes := func(what: String, most: float) -> bool: return here[what] < hall[what] * most and hall[what] < here[what] * most
	_check("the fall: ...and against the same somebody it fights as in the hall: as often, as near, with as many different moves", likes.call("moves", 1.35) and likes.call("near", 1.5) and likes.call("kinds", 1.4) and here["moves"] > 20, [hall, here])
	# the floor
	_put(player, fl.global_position + Vector3(0, 0.1, 20))
	player.velocity = Vector3.ZERO
	player.invulnerable = true
	await _frames(10)
	var space: PhysicsDirectSpaceState3D = ar.get_world_3d().direct_space_state
	var to_wall := []
	for i in 24:
		var out := Vector3(sin(i * TAU / 24), 0, cos(i * TAU / 24))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(fl.global_position + Vector3.UP + out * 20.0, fl.global_position + Vector3.UP + out * 40.0, 1, [player.get_rid(), f.get_rid()]))
		to_wall.append(snappedf(Vector2(hit["position"].x - fl.global_position.x, hit["position"].z - fl.global_position.z).length(), 0.1) if not hit.is_empty() else -1.0)
	var holes := _holes(ar, fl.global_position, 29.9, [player, f])
	_check("the fall: one whole round floor, 30 m from its middle to the walls, without a hole, touching them all round", holes == ["none"] and to_wall.min() >= 29.8 and to_wall.max() <= 30.1, [holes, to_wall])
	# as high as the hall, and solid up there
	var over := space.intersect_ray(PhysicsRayQueryParameters3D.create(fl.global_position + Vector3.UP, fl.global_position + Vector3.UP * 200.0, 1, [player.get_rid(), f.get_rid()]))
	var high: float = over["position"].y - fl.global_position.y if not over.is_empty() else -1.0
	_put(player, fl.global_position + Vector3(0, 2, 10))
	var up_to := 0.0
	for i in 90:
		player.velocity = Vector3.UP * 60.0
		await physics_frame
		up_to = maxf(up_to, player.global_position.y - fl.global_position.y)
	_check("the fall: it's as high as the hall, 30 m, and you can't go past its top", absf(high - 30.0) < 0.2 and absf(hall["high"] - high) < 1.0 and up_to > 25.0 and up_to < 30.0, [hall["high"], high, up_to])
	# it has landed: nothing goes by, and a wall is like any other
	var where := func() -> Array: return fl._cuts.map(func(n: Node3D) -> Vector3: return n.global_position)
	var were: Array = where.call()
	await _frames(60)
	var sunk: Array = fl._in_wall.map(func(b: Node3D) -> Array:
		var m := b.get_child(0) as MeshInstance3D
		var near := INF
		var lo := INF
		var hi := -INF
		for k in 8:
			var c: Vector3 = fl.to_local(m.global_transform * m.mesh.get_aabb().get_endpoint(k))
			near = minf(near, Vector2(c.x, c.z).length())
			lo = minf(lo, c.y)
			hi = maxf(hi, c.y)
		return [snappedf(near, 0.01), lo > -0.5 and hi < fl.height * 0.75])
	_check("the fall: bodies sunk into its wall, never more than a hand past where you touch it, none hanging", sunk.size() == 10 and sunk.all(func(r: Array) -> bool: return r[0] >= fl.shaft - 0.4 and r[0] < fl.shaft and r[1]) and fl.find_children("*", "HangingBodies", true, false).is_empty(), sunk)
	_check("the fall: the floor has landed: the cuts in the wall stay where they are, all of them over the floor", were.size() >= 3 and were == where.call() and were.all(func(p: Vector3) -> bool: return p.y > fl.global_position.y + 2.0 and p.y < fl.global_position.y + fl.height), were)
	_put(player, fl.global_position + Vector3(fl.shaft - 1.0, 1.5, 0))
	player.rotation.y = -PI / 2 + 1.0   # (along the wall, a bit into it)
	player.head.rotation.x = 0.0
	player.velocity = -player.global_basis.z * 15.0
	Input.action_press("move_forward")
	var ran := 0
	var top := -100.0
	for i in 60 * 3:
		await physics_frame
		ran += int(player.wallrun.active())
		top = maxf(top, player.global_position.y - fl.global_position.y)
	Input.action_release("move_forward")
	var landed := await _until(func() -> bool: return player.is_on_floor(), 60 * 6)
	_check("the fall: you can run on its walls, and they don't carry you up", ran > 20 and top < 5.0 and landed and absf(player.global_position.y - fl.global_position.y) < 0.2, [ran, top, landed, player.global_position])
	# you slam down and he runs into you: on the floor, never under it
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var under := 0
	var ran_into := 0
	for k in 120:
		var at: Vector3 = fl.global_position + Vector3(sin(k * 1.7), 0, cos(k * 1.7)) * rng.randf_range(0.0, 29.0)
		_put(f, at + Vector3.UP * 0.05)
		_put(player, (at + Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))).limit_length(29.4) + Vector3.UP * rng.randf_range(2.5, 6.0))
		player.velocity = Vector3(0, -38, 0)
		var close := false
		for i in 16:
			f.health.health = f.health.max_health * 0.5
			f.velocity = (player.global_position - f.global_position) * Vector3(1, 0, 1) * 20.0
			f.move_and_slide()
			await physics_frame
			var apart: Vector3 = player.global_position - f.global_position
			close = close or Vector2(apart.x, apart.z).length() < 1.0 and apart.y < 2.0
			if player.global_position.y < fl.global_position.y - 0.3:
				under += 1
				break
		ran_into += int(close)
	_check("the blade: it runs into you as you come down hard: you land on the floor, you never go through it", under == 0 and ran_into >= 10, [under, ran_into])
	# its settings, and the next try
	var lab = root.get_node("Lab")
	var page: String = f.def.title + ": fall"
	var homes := [lab.path_of(page, "light"), lab.path_of(f.def.title + ": hall", "cuts_kept")]
	lab.set_value(page, "light", 3.0)
	lab.set_value(page, "shaft", 36.0)
	var now_lit: float = fl._top.light_energy
	ar._on_player_died()
	await _frames(5)
	ar.retry()
	await _frames(10)
	ar = run.fight
	fl = _fall_of(ar)
	player = get_first_node_in_group("player")
	var still := [fl._top.light_energy, fl.shaft, ar.place, ar.all_fighters()[0].phase, _holes(ar, fl.global_position, 35.9, [player, ar.all_fighters()[0]]) == ["none"]]
	lab.set_value(page, "light", null)
	lab.set_value(page, "shaft", null)
	_check("the fall: its page is in the Lab, the hall's too, and keeps its numbers on the next try, which starts here again", not homes.has("") and now_lit == 3.0 and still == [3.0, 36.0, 2, 2, true] and fl.light != 3.0, [homes, now_lit, still, fl.light])
	ar.all_fighters()[0].brain_on = false
	player.invulnerable = false
	await _mode_back()


## The rally (RallyDef, phase 2): parry it and it answers, faster each time; win it and it's open. Never in phase 1.
func _rally_checks(player) -> void:
	var was_at: Vector3 = player.global_position
	var inv: bool = player.invulnerable
	var at := Vector3(2300, 0, 2300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	player.invulnerable = false
	var held: int = player.arsenal.weapon
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	var got := {}
	for how: String in ["phase 1", "near", "far", "fist", "missed", "dodged", "off", "one"]:
		got[how] = await _rallied(player, at, how)
	var one := func(how: String) -> bool: return got[how]["parries"] == 1 and got[how]["open"] > 1.2 and got[how]["gave"] == 0
	_check("the rally: not in phase 1, nor switched off, nor at one parry: your first parry opens it", one.call("phase 1") and one.call("off") and one.call("one"), [got["phase 1"], got["off"], got["one"]])
	var won := func(how: String) -> bool: return got[how]["parries"] == 3 and got[how]["gave"] == 2 and got[how]["open"] > 1.2 and got[how]["lost"] == 0.0
	var gaps := func(how: String) -> Array: return [snappedf(got[how]["at"][1] - got[how]["at"][0], 0.01), snappedf(got[how]["at"][2] - got[how]["at"][1], 0.01)] if got[how]["at"].size() == 3 else [0.0, 9.0]
	_check("the rally: in phase 2 it catches your parry and swings back, sooner each time but never sooner than a guard can follow (0.45 s); your third opens it as long as ever, with the guard and with the fist",
		["near", "fist"].all(func(how: String) -> bool: return won.call(how) and got[how]["answers"] == [&"side", &"swing_back", &"swing_back"] and gaps.call(how)[1] < gaps.call(how)[0] and gaps.call(how)[1] >= 0.45),
		[got["near"], gaps.call("near"), got["fist"], gaps.call("fist")])
	_check("the rally: from far off it sends your cut back and comes running behind it", won.call("far") and got["far"]["answers"].count(&"cut") == 2 and got["far"]["answers"].back() == &"rush" and gaps.call("far")[1] >= 0.45, [got["far"], gaps.call("far")])
	_check("the rally: miss one (it hits you, or you get out of its way) and the next parry is the first again", got["missed"]["lost"] > 0.0 and ["missed", "dodged"].all(func(how: String) -> bool: return got[how]["n after a miss"] == 0 and got[how]["open"] < 0.0) and got["dodged"]["lost"] == 0.0, [got["missed"], got["dodged"]])
	_check("the rally: what it answers with isn't used up: it picks its moves as often as ever", got.values().all(func(g: Dictionary) -> bool: return g["cools the same"]), got["near"])
	_check("the rally: the open light comes only when you win it, never on a parry it answers", got.values().all(func(g: Dictionary) -> bool: return not g["lit early"]) and ["near", "far", "fist", "phase 1"].all(func(h: String) -> bool: return got[h].get("lit", false)), got.values().map(func(g: Dictionary) -> Array: return [g["lit early"], g.get("lit")]))
	_check("the rally: its page is in the Lab, under it", got["near"]["lab"] != "", got["near"]["lab"])
	await _hold_weapon(player, held)
	floor_box.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


## A boss that lies open shows it, every one the same (AttackColors): lit light blue all over for exactly as long as it's open, fainter as that
## runs out, its mark on the ring too. Nobody smaller, nothing with the switch off, and not a body it left behind.
func _open_light_checks(player) -> void:
	var look = load("res://scripts/combat/attack_colors.gd").LOOK
	var Tier = load("res://scripts/enemies/fighter/fighter_def.gd").Tier
	var ring = get_first_node_in_group("hud").threat_ring
	var boss_col := func() -> Variant: return ring.marks["boss"].col if ring.marks.has("boss") else null
	var was_at: Vector3 = player.global_position
	var inv: bool = player.invulnerable
	var on_was: bool = look.open_light
	var at := Vector3(2300, 0, 2600)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	player.invulnerable = true
	look.open_light = true
	var got := {}
	for how: String in ["open", "cut", "deep cut", "killed", "switched off", "a normal one", "behind you"]:
		var f = await _beast_at(player, BLADE_BOSS, at, 6.0)
		var tier: int = f.def.tier
		var deep: float = f.def.deep_cut
		f.def.deep_cut = 9.0 if how == "deep cut" else 0.0   # (some have one: the Bride and the Groom)
		f.brain_on = false
		f.break_off()
		f.situation = &"idle"
		f.notice()
		if how == "a normal one":
			f.def.tier = Tier.NORMAL
		look.open_light = how != "switched off"
		_aim_at(player, f.global_position + Vector3.UP * 1.5)
		if how == "behind you":
			player.rotation.y += PI
		await _frames(20)
		var skin: MeshInstance3D = f.feel._meshes[0]
		var lit := func() -> float:   # (a light over him, or in his paint if he's drawn: the comic)
			if not f.feel.lit_open() or f.feel._over != f.feel._open_mat:
				return 0.0
			return f.feel.painted().a if f.feel._drawn.has(skin) else skin.material_overlay.albedo_color.a if skin.material_overlay == f.feel._open_mat else 0.0
		var row := {"before": lit.call(), "mark before": boss_col.call(), "alpha": [], "wrong": 0, "down for": 0, "mark": null}
		f.knock_down(1.0)
		row["at once"] = lit.call()
		row["color"] = f.feel._open_mat.albedo_color
		for i in 100:
			await physics_frame
			await process_frame
			if i == 12 and how in ["cut", "deep cut"]:
				f.receive_hit(load("res://scripts/combat/hit_info.gd").make(20.0, Vector3.FORWARD, "test", 0, PackedStringArray(["melee"])))
			if i == 12 and how == "killed":
				f.health.health = 5.0
				_combat().strike(f, &"melee", 200.0, f.global_position + Vector3.UP * 1.2)
			if not is_instance_valid(f) or f.health.is_dead:
				row["left on the body"] = is_instance_valid(skin) and is_instance_valid(f) and (skin.material_overlay == f.feel._open_mat or f.feel._over == f.feel._open_mat)
				break
			if i == 10:
				row["mark"] = boss_col.call()
			row["down for"] += int(f.is_down())
			if i % 10 == 5:
				row["alpha"].append(snappedf(lit.call(), 0.01))
			if i > 14 and f.feel.lit_open() != f.is_down() and i % 2 == 0:
				row["wrong"] += 1
		if is_instance_valid(f):
			row["after"] = lit.call()
			f.notice()   # (its mind is off: it stood there as if it had lost you)
			await _frames(12)
			row["mark after"] = boss_col.call()
			f.def.tier = tier
			f.def.deep_cut = deep
		got[how] = row
		await _hitstop_over()
		await _crowd_free([f])
	look.open_light = on_was
	var o: Dictionary = got["open"]
	_check("the open light: a boss that falls open is lit light blue all over at once, fainter as its time runs out, gone as it gets up",
		o["before"] == 0.0 and is_equal_approx(o["at once"], look.open_strength) and o["color"].b > o["color"].r + 0.4 and not _reads_red(o["color"]) and o["alpha"][0] > o["alpha"][2] and o["alpha"][2] > o["alpha"][4] and o["alpha"][4] > 0.0
		and o["wrong"] <= 1 and o["after"] == 0.0 and o["down for"] > 50, o)
	_check("the open light: a cut that isn't a deep one leaves it open and lit", got["cut"]["down for"] > 50 and got["cut"]["wrong"] <= 1, got["cut"])
	_check("the open light: a deep cut ends it (whoever has one), as it ends the opening", got["deep cut"]["down for"] < 45 and got["deep cut"]["wrong"] <= 1 and got["deep cut"]["after"] == 0.0 and got["deep cut"]["alpha"][0] > 0.0, got["deep cut"])
	_check("the open light: killed while it's open, the body it leaves isn't lit", got["killed"].has("left on the body") and not got["killed"]["left on the body"], got["killed"])
	_check("the open light: not with the switch off, not on a normal enemy", ["switched off", "a normal one"].all(func(h: String) -> bool: return got[h]["at once"] == 0.0 and got[h]["down for"] > 50 and got[h]["alpha"].max() == 0.0), [got["switched off"], got["a normal one"]])
	_check("the open light: behind you, its mark on the ring turns light blue while it's open, then purple again", got["behind you"]["mark before"] == look.boss and got["behind you"]["mark"] == look.open and got["behind you"]["mark after"] == look.boss, got["behind you"])
	_check("the open light: its settings are in the Lab, with what the colors mean", root.get_node("Lab").path_of("Attack colors", "open_light").contains("Attack warnings"), root.get_node("Lab").path_of("Attack colors", "open_light"))
	floor_box.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


# You in front of it, it does one move, and you parry whatever comes at the last moment (your guard, or your fist): what you parried, what it
# answered and when its blows fell, and what it took to open it.
func _rallied(player, at: Vector3, how: String) -> Dictionary:
	var far := how == "far"
	var f = await _beast_at(player, BLADE_BOSS, at, 18.0 if far else 3.5)
	f.reflexes.reflexes.clear()
	f.brain_on = false
	f.break_off()
	_clear("shots")
	var r = f.def.phases[0].rally
	var was := [r.on, r.parries]
	r.on = true
	r.parries = 3
	if how != "phase 1":
		f.skip_to_phase(2)
	if how == "off":
		r.on = false
	if how == "one":
		r.parries = 1
	player.invulnerable = false
	player.health = player.max_health
	player.sword.guard._lowered = 9.0
	var cools: Dictionary = {&"cut": f.cooling.get(&"cut", 0.0), &"swing_back": f.cooling.get(&"swing_back", 0.0)}
	var out := {"lab": root.get_node("Lab").path_of(f.def.title + ": rally", "parries") if how == "near" else "", "parries": 0, "answers": [], "at": [], "open": -1.0, "lost": 0.0, "n after a miss": -1}
	var did := [0]
	var on_parry := func(_n: int, perfect: bool) -> void: did[0] += int(perfect)
	var on_punch := func(_n: int) -> void: did[0] += 1
	var on_block := func(perfect: bool) -> void: did[0] += int(perfect)
	player.sword.deflected.connect(on_parry)
	player.sword.blocked.connect(on_block)
	player.fist.parried.connect(on_punch)
	var glint := [-10.0, 0.0]   # (its last glint: when, and how long before the blow)
	var tick := [0]
	var on_glint := func(who, _where, left: float) -> void:
		if who == f:
			glint[0] = tick[0] / 60.0
			glint[1] = left
	var events = load("res://scripts/enemies/fighter/fighters.gd").events
	events.glint.connect(on_glint)
	f.move_started.connect(func(id: StringName) -> void: out["answers"].append(id))
	f.force_move(&"cut" if far else &"side")
	var seen := 0
	for i in 60 * 8:
		_aim_at(player, f.global_position + Vector3.UP * 1.5)
		player.velocity = Vector3.ZERO
		tick[0] = i
		var due: float = glint[0] + glint[1] - i / 60.0
		var soon := due < 0.04 and due > -0.25
		var skip: bool = how in ["missed", "dodged"] and did[0] == 1
		if how == "dodged" and skip and f.move != null and f.move.id == &"swing_back":
			_put(player, at + Vector3(0, 0.1, 30))
		if how == "fist":
			if soon:
				player.fist.punch()
		else:
			player.sword.force_guard = soon and not skip
		await physics_frame
		if did[0] > seen:
			seen = did[0]
			glint[0] = -10.0
			out["at"].append(snappedf(i / 60.0, 0.01))
		out["lit early"] = out.get("lit early", false) or (f.feel.lit_open() and not f.is_down())
		if f.is_down():
			out["lit"] = f.feel.lit_open()
			out["open"] = snappedf(f._flinch_left, 0.1)
			break
		if skip and f.rally.n == 0:
			out["n after a miss"] = 0
			break
	out["parries"] = did[0]
	out["lost"] = player.max_health - player.health
	out["gave"] = f.rally.answers
	out["cools the same"] = far or f.cooling.get(&"cut", 0.0) <= cools[&"cut"]
	player.sword.force_guard = false
	events.glint.disconnect(on_glint)
	player.sword.deflected.disconnect(on_parry)
	player.sword.blocked.disconnect(on_block)
	player.fist.parried.disconnect(on_punch)
	r.on = was[0]
	r.parries = was[1]
	await _hitstop_over()
	await _crowd_free([f])
	_clear("shots")
	return out


# Half a minute against somebody who runs round, jumps and dashes, the same in either place: how it fights.
func _fights_like(mode: int) -> Dictionary:
	await _switch_mode(mode, 1)
	await _until(func() -> bool:
		var r = get_first_node_in_group("run")
		return r != null and r.fight != null and is_instance_valid(r.fight) and not r.fight.all_fighters().is_empty(), 300)
	await _countdown_over()
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	var f = run.fight.all_fighters()[0]
	player.invulnerable = true
	_put(player, run.fight.global_position + Vector3(0, 0.1, 18))
	_put(f, run.fight.global_position + Vector3(0, 0.1, -16))
	f.rng.seed = 11
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var tally := {}
	f.move_started.connect(func(id) -> void: tally[id] = tally.get(id, 0) + 1)
	f.brain_on = true
	f.notice()
	var near := 0
	var ticks := 60 * 40
	for i in ticks:
		if i % 30 == 0:
			for k: String in ["move_left", "move_right", "move_forward"]:
				Input.action_release(k)
			Input.action_press(["move_left", "move_right", "move_forward"][rng.randi() % 3])
		for k: String in ["jump", "dash"]:
			if Input.is_action_pressed(k):
				Input.action_release(k)
			elif rng.randf() < 0.012:
				Input.action_press(k)
		_aim_at(player, f.global_position + Vector3.UP * 1.5)
		await physics_frame
		near += int(player.global_position.distance_to(f.global_position) < 10.0)
	for k: String in ["move_left", "move_right", "move_forward", "jump", "dash"]:
		Input.action_release(k)
	var over_it: Dictionary = run.fight.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(run.fight.global_position + Vector3.UP * 3.0, run.fight.global_position + Vector3.UP * 200.0, 1, [player.get_rid(), f.get_rid()]))
	return {"high": over_it["position"].y - run.fight.global_position.y if not over_it.is_empty() else -1.0, "moves": tally.values().reduce(func(a, b): return a + b, 0), "kinds": tally.size(), "near": snappedf(near / float(ticks), 0.01), "pace": f.attack_pace(), "mover": f.mover.get_script(), "accel": f.mover.accel, "did": tally}


# The last streak of light of one cut, a moment before it's gone into the blade and as only a hair of it is left: [drawn, drawn, errors].
func _last_streak(shed) -> Array:
	var S = load("res://scripts/enemies/bosses/shed.gd")
	var took: float = shed.def.takes
	var was: float = shed._t
	var born: float = S.LIGHT_FROM * took + shed._first[0] + S.FLOWS * took * 0.92 * (S.STRANDS - 1) / S.STRANDS
	var out := []
	var caught := _ErrorCount.new()
	OS.add_logger(caught)
	for left: float in [0.1, S.SHORTEST * 0.5]:
		shed._t = born + (1.0 + S.TAIL - left) * S.MOTE_TIME
		shed._flow()
		out.append(shed._streams[0].mesh.get_surface_count())
	OS.remove_logger(caught)
	shed._t = was
	return out + [caught.n]


## Phase 3 (ShedDef, docs/bosses.md, "The dark phase"): at a third of its health, in phase 2's room, it stands, its hide falls off in strips, the light runs
## out of the cuts in the wall into its blade and it's dark; what was under the hide hangs dead off the blade, which does exactly what it did.
## Its flying cuts that miss you leave scars of light in the wall.
func _dark_checks() -> void:
	var as_made = load(BLADE_BOSS).instantiate()
	var d = as_made.def
	var marks := [d.max_health, d.phases[0].at_health * d.max_health, d.phases[1].at_health * d.max_health, d.phases[1].rally == d.phases[0].rally, d.phases[1].sheds != null]
	as_made.free()
	_check("the blade: 600 health in each of its three phases (1800 in all), and phase 3 has phase 2's rally", marks[0] == 1800.0 and absf(marks[1] - 1200.0) < 0.01 and absf(marks[2] - 600.0) < 0.01 and marks[3] and marks[4], marks)
	var out := {}
	for how: String in ["plays", "off"]:
		await _fights_like_start(30)
		var run = get_first_node_in_group("run")
		var ar = run.fight
		var f = ar.all_fighters()[0]
		var fl = _fall_of(ar)
		var rig = f.get_node("Body/Rig")
		var player = get_first_node_in_group("player")
		var sd = f.def.phases[1].sheds
		var was := [sd.on, sd.strips_stay]
		sd.on = how != "off"
		sd.strips_stay = 2.0
		f.health.health = 700.0
		var row := {"lit before": [fl._top.light_energy, fl._lamps.map(func(l) -> float: return l.light_energy)], "strips": 0}
		var hurt_was: bool = player.is_spared()
		var clock: float = run.time
		f.health.take_damage(1.0e6, f.global_position)   # (one hit, however big, stops at the mark)
		row["left"] = snappedf(f.health.health, 0.01)
		await physics_frame
		await physics_frame
		var shed = get_first_node_in_group("sheds")
		row["shed"] = shed != null
		if shed != null:
			row["last bit"] = _last_streak(shed)
		row["went dark at"] = [-1.0, -1.0, -1.0]
		row["hurt him"] = false
		row["glow"] = []
		var t := 0.0
		for i in 60 * 6:
			if shed == null or not is_instance_valid(shed):
				break
			row["hurt him"] = row["hurt him"] or f.health.take_damage(50.0, f.global_position) or f.health.health < 599.9
			player.take_hit(50.0, Vector3.FORWARD, "test")
			for k in fl._lamps.size():
				if row["went dark at"][k] < 0.0 and fl._lamps[k].light_energy < 0.01:
					row["went dark at"][k] = snappedf(t, 0.01)
			if i % 30 == 0:
				row["glow"].append(snappedf(rig.steel.get_instance_shader_parameter(&"inner_light"), 0.01))
			var drawn: Array = shed._streams.map(func(s) -> int: return s.mesh.get_surface_count())
			row["streaks at once"] = maxi(row.get("streaks at once", 0), drawn.reduce(func(n: int, x: int) -> int: return n + x, 0))
			row["sources"] = shed._streams.size()
			row["bodies in the wall"] = shed._cuts.size() - shed._n_cuts
			row["streaks are lines"] = row.get("streaks are lines", true) and shed._streams.all(func(s) -> bool: return s.mesh is ImmediateMesh)
			row["stood"] = row.get("stood", true) and ar.in_interlude and run.time == clock
			row["strips"] = maxi(row["strips"], get_nodes_in_group("shed_strips").size())
			var far := 0.0
			for s in get_nodes_in_group("shed_strips"):
				far = maxf(far, ((s.global_position - s._from) * Vector3(1, 0, 1)).length() if s._lay >= 0.0 else 0.0)
			row["strips farthest"] = maxf(row.get("strips farthest", 0.0), Vector2(far, 0).x)
			t += 1.0 / 60.0
			await physics_frame
		row["took"] = snappedf(t, 0.01)
		await physics_frame
		row["after"] = {"phase": f.phase, "fights": f.situation, "place": ar.place, "dead": f.health.is_dead, "time runs": not ar.in_interlude, "you as you were": player.is_spared() == hurt_was, "brain": f.situation == (&"fight" if f.brain_on else &"idle"),
			"top": fl._top.light_energy, "cuts": fl._lamps.map(func(l) -> float: return l.light_energy), "on him": fl._on_it.light_energy if fl._on_it != null else 0.0,
			"dark mood": root.get_node("Skies").has_mood(fl.DARK_MOOD), "hangs": rig.hangs, "drunk": rig.drunk, "under": rig.hide_pieces().all(func(m) -> bool: return PixelLook.own(m.material_override) == rig.under),
			"same moves": f.moves == f.def.moves, "speed": f.speed, "rally": f.def.phases[1].rally == f.def.phases[0].rally}
		player.invulnerable = true
		# the same boss: its blade goes exactly where it would with the body holding it
		f.brain_on = true
		f.notice()
		var same := 0
		var looked := 0
		var hips_off := 0.0
		var hung := 0
		for i in 60 * 10:
			if i % 20 == 7:
				var h0: float = rig.hangs
				rig.hangs = 0.0
				rig._place_trunk(0.0, 0.0)
				var holding: Transform3D = rig.blade.transform
				rig.hangs = 1.0
				rig._place_trunk(0.0, 0.0)
				same += int(rig.blade.transform.is_equal_approx(holding))
				looked += 1
				rig.hangs = h0
			if i % 6 == 0:
				var grip: Vector3 = rig.to_global(rig._elbow_at)
				hung += int(rig.hips.global_position.y < grip.y + 0.1)
				hips_off = maxf(hips_off, Vector2(rig.chest.global_position.x - f.global_position.x, rig.chest.global_position.z - f.global_position.z).length())
			await physics_frame
		row["blade the same"] = [same, looked]
		row["hips under the blade"] = [hung, 100]
		row["chest from where hits land"] = snappedf(hips_off, 0.01)
		row["walks"] = rig._walks()
		row["strips left"] = get_nodes_in_group("shed_strips").size()
		# its missed cuts light the wall again
		f.brain_on = false
		f.break_off()
		_clear("shots")
		var w = load("res://scripts/enemies/arena/wall_cuts.gd").of(ar)
		row["scars"] = [w != null and w.get_parent() == fl, w.list().size() if w != null else -1]
		if w != null:
			var lit_before: float = w.lamps().map(func(l) -> float: return l.light_energy).max()
			w.list().clear()
			w._again()
			var a := 0.3
			w.add(fl.to_global(Vector3(sin(a), 0, cos(a)) * fl.shaft + Vector3.UP * 4.0), Vector3(cos(a), 0.0, -sin(a)) * 5.0, 0)
			await _frames(200)
			row["scars"].append_array([w.list().size(), snappedf(lit_before, 0.01), snappedf(w.lamps().map(func(l) -> float: return l.light_energy).max(), 0.01)])
		sd.on = was[0]
		sd.strips_stay = was[1]
		out[how] = row
		await _mode_back()
	var a: Dictionary = out["plays"]
	var o: Dictionary = out["off"]
	var lit_before: bool = a["lit before"][0] > 0.0 and (a["lit before"][1] as Array).all(func(e: float) -> bool: return e > 0.0)
	_check("the blade's phase 3: the light runs into the blade as streaks of light (not balls), from every cut and every body sunk in the wall", a.get("streaks are lines", false) and a.get("bodies in the wall", 0) == 10 and a.get("sources", 0) == a["went dark at"].size() + 10 and a.get("streaks at once", 0) == a.get("sources", -1), [a.get("streaks at once"), a.get("sources"), a.get("bodies in the wall")])
	_check("the blade's phase 3: as the last bit of light goes into the blade there's nothing left to draw, and no error", a["last bit"] == [1, 0, 0], a["last bit"])
	_check("the blade's phase 3: at a third of its health, however hard the hit, it stands and sheds; nothing hurts either of you and your time stands",
		a["left"] == 600.0 and a["shed"] and not a["hurt him"] and a["stood"] and absf(a["took"] - 4.0) < 0.1, a)
	_check("the blade's phase 3: its hide falls off in strips that land near it and sink into the floor after a while; what was under it shows",
		a["strips"] >= 14 and a["strips farthest"] <= 2.5 + 0.01 and a["strips left"] == 0 and a["after"]["under"], [a["strips"], a["strips farthest"], a["strips left"]])
	var dark: Array = a["went dark at"]
	_check("the blade's phase 3: the light runs out of the cuts in the wall one after another into its blade, which glows a little more than before; then it's dark",
		lit_before and dark.all(func(x: float) -> bool: return x > 0.5) and dark[0] < dark[1] and dark[1] < dark[2] and a["after"]["top"] < 0.01 and a["after"]["on him"] < 0.01 \
		and a["after"]["dark mood"] and (a["glow"] as Array).slice(-3).max() > (a["glow"] as Array).slice(0, 3).max() * 1.8 and a["glow"].max() < 1.0, [dark, a["glow"], a["after"]])
	_check("the blade's phase 3: the same boss goes on in the same room, with its moves, its speed and phase 2's rally", a["after"]["phase"] == 3 and a["after"]["brain"] and a["after"]["place"] == 2 \
		and not a["after"]["dead"] and a["after"]["time runs"] and a["after"]["you as you were"] and a["after"]["same moves"] and a["after"]["speed"] == 1.0 and a["after"]["rally"], a["after"])
	_check("the blade's phase 3: its blade goes exactly where it went; the body hangs dead under it, doesn't walk, and stays near where hits land",
		a["blade the same"][0] == a["blade the same"][1] and a["blade the same"][1] > 20 and a["hips under the blade"][0] >= 90 and not a["walks"] and a["after"]["hangs"] == 1.0 and a["chest from where hits land"] < 2.6,
		[a["blade the same"], a["hips under the blade"], a["chest from where hits land"], a["walks"]])
	_check("the blade's phase 3: a flying cut that ends in the wall leaves a scar of light there, its own and empty on each try, and the room gets lighter",
		a["scars"][0] and a["scars"][1] == 0 and a["scars"][2] == 1 and a["scars"][4] > a["scars"][3] + 0.5, a["scars"])
	_check("the blade's phase 3: with the shedding off it's there at once: dark, the body hanging, no strips", not o["shed"] and o["after"]["phase"] == 3 and o["after"]["top"] < 0.01 and o["after"]["hangs"] == 1.0 and o["strips"] == 0, o)
	await _shed_in_the_air_checks()
	# The bodies hung in the hall are dead: his skin, but no light round their edges (it shows in the dark); his own body keeps it. In the fall
	# none hang: it's a hole, only blackness above.
	var hung := []
	var room: Node = load("res://scenes/enemies/arenas/blade_arena.tscn").instantiate()
	var heights: Array = room.find_children("*", "Marker3D", true, false).filter(func(m) -> bool: return m.get_parent() is HangingBodies).map(func(m) -> float: return m.position.y)
	_check("the hall: bodies hang at many heights (low ones too)", heights.size() >= 12 and heights.max() - heights.min() > 12.0, [heights.size(), heights.min(), heights.max()])
	for h in room.find_children("*", "HangingBodies", true, false):
		var look = h.body.surface_get_material(0)
		hung.append([look.get_shader_parameter("rim"), look.get_shader_parameter("meat") == load("res://assets/materials/blade/blade.tres").get_shader_parameter("meat")])
	room.free()
	var fall: Node = load("res://scenes/enemies/rooms/blade_fall.tscn").instantiate()
	var floors := fall.find_children("*", "PitRoom", true, false)
	var in_fall := fall.find_children("*", "HangingBodies", true, false).size()
	fall.free()
	_check("no bodies hang in the fall (phases 2 and 3): it's a hole, only blackness above", in_fall == 0 and floors.size() == 1, [in_fall, floors.size()])
	_check("the hung bodies in the hall have his skin with no light round their edges; his own body keeps it",
		hung.size() >= 1 and hung.all(func(r: Array) -> bool: return r[0] == 0.0 and r[1]) and load("res://assets/materials/blade/blade.tres").get_shader_parameter("rim") > 0.0, hung)
	# practice from phase 3: in the fall at once, already dark; the hall keeps its own cuts
	var player = await _switch_mode(31, 1)
	await _until(func() -> bool:
		var r = get_first_node_in_group("run")
		return r != null and r.fight != null and is_instance_valid(r.fight) and not r.fight.all_fighters().is_empty(), 300)
	await _frames(10)
	var ar = get_first_node_in_group("run").fight
	var f = ar.all_fighters()[0]
	var fl = _fall_of(ar)
	var lab = root.get_node("Lab")
	var practice := [ar.place, f.phase, fl != null and fl._top.light_energy < 0.01, f.get_node("Body/Rig").hangs, get_nodes_in_group("shed_strips").size(), get_nodes_in_group("sheds").size(),
		lab.path_of(f.def.title + ": sheds its hide", "strips"), lab.path_of(f.def.title + ": fall", "scars_of_light"), ar.parts_like("WallCuts").size()]
	await _countdown_over()
	_check("the blade from phase 3: it starts in the fall, already dark, the body hanging, and its pages are in the Lab", practice[0] == 2 and practice[1] == 3 and practice[2] and practice[3] == 1.0 \
		and practice[4] == 0 and practice[5] == 0 and practice[6] != "" and practice[7] != "", practice)
	f.brain_on = false
	player.invulnerable = false
	await _mode_back()


# A hit takes it to phase 3 high up in a leap: down it comes at once, and its hide lies on the floor, not in the air.
func _shed_in_the_air_checks() -> void:
	await _fights_like_start(30)
	var ar = get_first_node_in_group("run").fight
	var f = ar.all_fighters()[0]
	var ground: float = _fall_of(ar).global_position.y
	f.health.health = 700.0
	f.flight = load("res://scripts/enemies/fighter/fighter_leaps.gd").Leap.new(f.global_position, f.global_position + Vector3(0, 0, 10), 1.0, 4.5)
	await _until(func() -> bool: return f.global_position.y - ground > 3.0, 60)
	f.push.slide(Vector3(15, 0, 0))   # (your hit pushes it as well)
	var up: float = f.global_position.y - ground
	f.health.take_damage(1.0e6, f.global_position)
	await _frames(2)
	var hung_at: Vector3 = f.global_position
	var sheds: bool = get_first_node_in_group("sheds") != null
	await _frames(36)   # (the hit freezes it for the first of them)
	var down: float = f.global_position.y - ground
	var lying := []
	for i in 400:
		if get_first_node_in_group("sheds") == null:
			break
		lying.append_array(get_nodes_in_group("shed_strips").filter(func(s) -> bool: return s._lay >= 0.0).map(func(s) -> float: return s.global_position.y - ground))
		await physics_frame
	await _frames(20)
	var off: float = ((f.global_position - hung_at) * Vector3(1, 0, 1)).length()
	_check("the blade's phase 3: reached high up in a leap, it drops to the floor at once, its strips lie on the floor too, and it goes on right there",
		sheds and up > 3.0 and absf(down) < 0.05 and lying.size() > 14 and lying.max() < 0.1 and f.phase == 3 and off < 0.1, [sheds, up, down, lying.size(), lying.max(), f.phase, off])
	await _mode_back()


## The arena of a mode, with its fighter still and you out of the way.
func _fights_like_start(mode: int) -> void:
	await _switch_mode(mode, 1)
	await _until(func() -> bool:
		var r = get_first_node_in_group("run")
		return r != null and r.fight != null and is_instance_valid(r.fight) and not r.fight.all_fighters().is_empty(), 300)
	await _countdown_over()
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	var f = run.fight.all_fighters()[0]
	player.invulnerable = true
	f.brain_on = false
	f.break_off()
	_clear("shots")
	_clear("volleys")
	_put(player, run.fight.global_position + Vector3(0, 0.1, 18))
	_put(f, run.fight.global_position + Vector3(0, 0.1, -16))
	await _frames(5)


## Before a blow you can parry, the edge of what will hit you fills with light (EdgeLight, AttackColors.edge_light): it starts with the wind-up,
## only grows, runs along the blade from its root, is full as it glints and then goes. Never on one you can only dodge, never with it off.
func _edge_light_checks(player) -> void:
	var look = load("res://scripts/combat/attack_colors.gd").LOOK
	var was_at: Vector3 = player.global_position
	var inv: bool = player.invulnerable
	var on_was: bool = look.edge_light
	var at := Vector3(2300, 0, 2900)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	player.invulnerable = true
	var got := {}
	for how: String in ["side", "tall", "cut far", "side_big", "off"]:
		look.edge_light = how != "off"
		var id: StringName = &"cut" if how == "cut far" else (&"side" if how == "off" else StringName(how))
		var f = await _beast_at(player, BLADE_BOSS, at, 14.0 if how == "cut far" else 3.2)
		f.reflexes.reflexes.clear()
		f.brain_on = false
		f.break_off()
		_clear("shots")
		f.notice()
		f.brain_on = false
		var glint := [-1.0]
		var tick := [0]
		var on_glint := func(who, _w, _left: float) -> void:
			if who == f and glint[0] < 0.0:
				glint[0] = tick[0]
		var events = load("res://scripts/enemies/fighter/fighters.gd").events
		events.glint.connect(on_glint)
		f.force_move(id)
		var row := {"first": -1, "full": -1, "gone": -1, "shrank": false, "on the blade": true, "glint": -1}
		var was := 0.0
		for i in 150:
			tick[0] = i
			_aim_at(player, f.global_position + Vector3.UP * 1.5)
			await process_frame
			await physics_frame
			var e: Vector2 = f.parry_window.edge_light()
			if e.y > 0.0 and row["first"] < 0:
				row["first"] = i
			if row["full"] < 0 and e.x >= 0.999:
				row["full"] = i
			if row["first"] >= 0 and row["gone"] < 0 and e.y <= 0.0:
				row["gone"] = i
			row["shrank"] = row["shrank"] or (e.x < was - 0.001 and e.y > 0.0 and row["full"] < 0)
			was = e.x
			if e.y > 0.0 and f.parry_window.light.ends().size() == 2:
				var edge = f.parry_window.light.at
				var ends: Array = f.parry_window.light.ends()
				row["on the blade"] = row["on the blade"] and edge.name == &"Edge" \
					and ends[0].distance_to(f.global_position + Vector3.UP) < ends[1].distance_to(f.global_position + Vector3.UP)
		row["glint"] = glint[0]
		events.glint.disconnect(on_glint)
		got[how] = row
		await _crowd_free([f])
		_clear("shots")
	look.edge_light = true
	var stopped = await _beast_at(player, BLADE_BOSS, at, 3.2)   # (its blow is called off halfway up)
	stopped.reflexes.reflexes.clear()
	stopped.break_off()
	stopped.notice()
	stopped.brain_on = false
	stopped.force_move(&"side")
	var lit := 0.0
	for i in 60:
		_aim_at(player, stopped.global_position + Vector3.UP * 1.5)
		await process_frame
		await physics_frame
		lit = stopped.parry_window.edge_light().y
		if lit > 0.3:
			break
	stopped.cancel_move()
	stopped._go(&"fight")
	for i in 3:
		await process_frame
		await physics_frame
	var after = stopped.parry_window.light
	_check("...and it's out at once when that blow is called off halfway", lit > 0.3 and lit < 1.0 and not after.visible and after.bright == 0.0 and after.at == null, [lit, after.visible, after.bright])
	await _crowd_free([stopped])
	look.edge_light = on_was
	var white := func(how: String) -> bool:
		var r: Dictionary = got[how]
		return r["first"] >= 0 and r["full"] > r["first"] + 5 and absi(r["full"] - r["glint"]) <= 1 and r["gone"] > r["full"] and r["gone"] <= r["full"] + 10 and not r["shrank"] and r["on the blade"]
	_check("a blow you can parry: the edge of the blade fills with light from its root as it winds up, only growing, full as it glints, then gone", white.call("side") and white.call("tall"), [got["side"], got["tall"]])
	var far: Dictionary = got["cut far"]
	_check("...a flying cut from far: the blade's edge is full as the cut leaves it", far["first"] >= 0 and far["full"] > far["first"] + 5 and not far["shrank"] and far["gone"] > far["full"], far)
	_check("...never on one you can only dodge, and not with it off", got["side_big"]["first"] < 0 and got["off"]["first"] < 0, [got["side_big"], got["off"]])
	floor_box.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


## Phase 2: his cuts that end in the fall's wall mark it and light the room, as in the hall; at the shed their light runs into him with the rest
## (dark lines, no light); his cuts in phase 3 light it again.
func _fall_cut_checks() -> void:
	await _switch_mode(30, 1)
	await _until(func() -> bool: return get_first_node_in_group("run") != null and get_first_node_in_group("run").fight != null and not get_first_node_in_group("run").fight.all_fighters().is_empty(), 400)
	await _frames(20)
	var ar = get_first_node_in_group("run").fight
	var f = ar.all_fighters()[0]
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	f.brain_on = false
	f.break_off()
	var fl = ar.find_children("*", "PitRoom", true, false)[0]
	var w = load("res://scripts/enemies/arena/wall_cuts.gd").of(ar)
	var lit := func() -> float: return w.lamps().map(func(l) -> float: return l.light_energy).max()
	var row := {"there": w != null and w.get_parent() == fl and f.phase == 2}
	var L = load("res://scripts/enemies/arena/wall_cuts.gd").LIGHT
	row["violet"] = w != null and (w.lamps() + fl._lamps).all(func(l) -> bool: return l.light_color.is_equal_approx(L)) and fl._lamps.size() == 3
	if w != null:
		row["lit before"] = snappedf(lit.call(), 0.01)
		w.add(fl.to_global(Vector3(sin(0.3), 0, cos(0.3)) * fl.shaft + Vector3.UP * 4.0), Vector3(cos(0.3), 0.0, -sin(0.3)) * 5.0, 0)
		await _frames(200)
		row["cuts"] = w.list().size()
		row["lit phase 2"] = snappedf(lit.call(), 0.01)
		var first = w._shown[0] if not w._shown.is_empty() else null
		f.health.take_damage(1.0e6, f.global_position)
		await _until(func() -> bool: return f.phase == 3 and not ar.find_children("Shed", "", true, false).size() > 0, 600)
		await _frames(120)
		row["phase"] = f.phase
		row["drunk"] = first.get_meta(&"drunk", -1.0) if first != null and is_instance_valid(first) else -2.0
		row["still a line"] = first != null and is_instance_valid(first) and first.is_inside_tree()
		row["lit after shed"] = snappedf(lit.call(), 0.01)
		f.brain_on = false
		f.break_off()
		w.add(fl.to_global(Vector3(sin(2.0), 0, cos(2.0)) * fl.shaft + Vector3.UP * 4.0), Vector3(cos(2.0), 0.0, -sin(2.0)) * 5.0, 0)
		await _frames(200)
		row["new one lit"] = w._shown.back().get_meta(&"drunk", 0.0) == 0.0
		row["lit phase 3"] = snappedf(lit.call(), 0.01)
	_check("the fall: his cuts that end in its wall mark it from phase 2 and light the room, as in the hall; the light in all its cuts is his (WallCuts.LIGHT)",
		row["there"] and row["violet"] and row.get("cuts", 0) == 1 and row.get("lit phase 2", 0.0) > row.get("lit before", 0.0) + 0.5, row)
	_check("...at the shed their light runs into him: dark lines, no light; his cuts in phase 3 light it again",
		row.get("phase", 0) == 3 and row.get("drunk", 0.0) == 1.0 and row.get("still a line", false) and row.get("lit after shed", 9.0) < 0.2 \
		and row.get("new one lit", false) and row.get("lit phase 3", 0.0) > 0.5, row)
	player.invulnerable = false
	await _mode_back()


## His colour is purple (the boss's on the ring), in every phase: the nerves of his blade at rest and the light round his body's edge; red only
## while he winds up one you can only dodge. The hide he sheds has no light round its edge. The light in his cuts is the same everywhere (WallCuts.LIGHT).
func _purple_checks() -> void:
	var look = load("res://scripts/combat/attack_colors.gd").LOOK
	await _switch_mode(29, 1)
	await _until(func() -> bool: return get_first_node_in_group("run") != null and get_first_node_in_group("run").fight != null and not get_first_node_in_group("run").fight.all_fighters().is_empty(), 400)
	await _frames(30)
	var ar = get_first_node_in_group("run").fight
	var f = ar.all_fighters()[0]
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	f.brain_on = false
	f.break_off()
	await _frames(30)
	var rig = f.get_node("Body/Rig")
	var col := func() -> Color: return rig.steel.get_instance_shader_parameter(&"inner_now")
	var rest: Color = col.call()
	_put(f, ar.global_position + Vector3(0, 0.1, -3))
	_put(player, ar.global_position + Vector3(0, 0.1, 3))
	f.force_move(&"side_big")
	var hot := Color.BLACK
	for i in 90:
		await physics_frame
		if rig._shown["heat"] > 0.9:
			hot = col.call()
			break
	var close := func(a: Color, b: Color) -> bool: return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() < 0.05
	var skin = load("res://assets/materials/blade/blade.tres")
	var under = load("res://assets/materials/blade/under.tres")
	var purple := func(m) -> bool:
		var c: Color = m.get_shader_parameter(&"rim_colour")
		return c.is_equal_approx(Color(rig.nerves_colour.r * 0.65, rig.nerves_colour.g * 0.65, rig.nerves_colour.b * 0.65)) and m.get_shader_parameter(&"rim") > 0.0
	_check("his colour: the nerves of his blade glow at rest in his own colour, red only while he winds up one you can only dodge; his body's edge glows in it too",
		close.call(rest, rig.nerves_colour) and rig.nerves_colour.r > 0.5 and rig.nerves_colour.g > 0.5 and close.call(hot, look.only_dodge) and purple.call(skin) and purple.call(under), [rest, hot, skin.get_shader_parameter(&"rim_colour"), under.get_shader_parameter(&"rim_colour")])
	var dead = load("res://scripts/enemies/bosses/shed.gd").dead_hide(skin)
	_check("...the hide he sheds keeps his skin but has no light round its edge", dead != skin and dead.get_shader_parameter(&"rim") == 0.0 and dead.get_shader_parameter(&"meat") == skin.get_shader_parameter(&"meat"), dead.get_shader_parameter(&"rim"))
	var W = load("res://scripts/enemies/arena/wall_cuts.gd")
	var w = W.of(ar)
	var hall: Array = w.lamps().map(func(l) -> bool: return l.light_color.is_equal_approx(W.LIGHT)) if w != null else []
	var WI = load("res://scripts/enemies/bosses/way_in.gd")
	hall.append(WI._hole_look != null and WI._hole_look.get_shader_parameter(&"colour").is_equal_approx(W.LIGHT) and WI._shaft_look.get_shader_parameter(&"colour").is_equal_approx(W.LIGHT))
	_check("...the light in his cuts in the hall is his (the cuts, the light in the air, the hall's lamps, the hole he cuts to come in)", hall.size() >= 5 and hall.all(func(x: bool) -> bool: return x) \
		and w._line_look.get_shader_parameter(&"colour").is_equal_approx(W.LIGHT) and w._air_look.get_shader_parameter(&"colour").is_equal_approx(W.LIGHT), hall)
	var bright: float = w._line_look.get_shader_parameter(&"bright")
	var in_the_air: float = w._air_look.get_shader_parameter(&"power")
	var fall = W.new()   # (the scars in the fall are another one)
	fall.cut_brightness = bright + 1.0
	fall.light_in_the_air = in_the_air + 0.5
	var each := [w._line_look.get_shader_parameter(&"bright") - bright, w._air_look.get_shader_parameter(&"power") - in_the_air, fall._line_look.get_shader_parameter(&"bright") - bright]
	fall.free()
	_check("...and how bright the cuts are is each place's own: a change in the fall leaves the hall as it is", each == [0.0, 0.0, 1.0], each)
	player.invulnerable = false
	await _mode_back()


## Your hits land on the Blade's body (FighterDef.hits_on_parts), wherever it is: in the hall where he stands in his body, and in phase 3
## where his body hangs off the blade, away from where he stands. A swing at the body hits it; a shot through the empty spot where he stands
## flies on; a shot at the body hits.
func _hit_parts_checks() -> void:
	var C = load("res://scripts/combat/combat.gd")
	var out := {}
	for mode: int in [29, 31]:
		var player = await _switch_mode(mode, 1)
		await _until(func() -> bool: return get_first_node_in_group("run") != null and get_first_node_in_group("run").fight != null and not get_first_node_in_group("run").fight.all_fighters().is_empty(), 600)
		await _countdown_over()
		var ar = get_first_node_in_group("run").fight
		var f = ar.all_fighters()[0]
		var rig = f.get_node("Body/Rig")
		if mode == 31:
			await _until(func() -> bool: return f.phase == 3 and rig.hangs >= 1.0, 600)
		player.invulnerable = true
		await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
		var row := {"on": f.hit_on_parts()}
		# he fights; at a moment his body is well away from where he stands (phase 3), he's held still there
		f.brain_on = true
		f.notice()
		var swung := func() -> float:
			var c: Vector3 = rig.chest.global_position - f.global_position
			return Vector2(c.x, c.z).length()
		for i in 60 * 20:
			player.health = player.max_health
			f.health.health = maxf(f.health.health, 1500.0 if mode == 29 else 500.0)
			if i % 240 == 0:
				_put(player, f.global_position + Vector3(sin(i * 0.013) * 7.0, 0.1, cos(i * 0.013) * 7.0))
			await physics_frame
			if (mode == 29 and i > 120 and f.situation == &"fight") or (mode == 31 and swung.call() > 0.75):
				break
		for n: Node in [f, rig]:   # (still: nothing of him moves; his shapes stay in the world)
			n.set_process(false)
			n.set_physics_process(false)
		row["held in"] = [f.situation, f.stage, f.move.id if f.move != null else &""]
		await _frames(2)
		var chest: Vector3 = rig.chest.global_position
		var axis := Vector3(f.global_position.x, chest.y, f.global_position.z)
		var off := (chest - axis) * Vector3(1, 0, 1)
		row["chest off where he stands"] = snappedf(off.length(), 0.01)
		var way := off.normalized() if off.length() > 0.05 else Vector3.FORWARD
		var side := way.cross(Vector3.UP).normalized()
		# the empty spot: where he stands, on a line through it that misses every part of his body by more than the margin
		var shapes := []
		for p in f.parts:
			for c in p.get_children():
				if c is CollisionShape3D:
					shapes.append(load("res://scripts/combat/shape_math.gd").capsule_of(c))
		var empty := Vector3.INF
		var across := side
		for h: float in [1.2, 0.8, 1.6, 2.0, 2.4]:
			for k in 12:
				var d := Vector3(cos(k * PI / 12.0), 0, sin(k * PI / 12.0))
				var p := Vector3(f.global_position.x, f.global_position.y + h, f.global_position.z)
				var clear := shapes.all(func(s: Array) -> bool:
					var near := Geometry3D.get_closest_points_between_segments(p - d * 3.0, p + d * 3.0, s[0], s[1])
					return near[0].distance_to(near[1]) > float(s[2]) + f.def.part_reach + 0.05)
				if clear and empty == Vector3.INF:
					empty = p
					across = d
		row["a clear line where he stands"] = empty != Vector3.INF
		row["on the body"] = C.surface_distance(f, chest) < 0.0
		row["the empty spot"] = snappedf(C.surface_distance(f, empty), 0.01) if empty != Vector3.INF else -1.0
		# a sword swing at his body
		var was: float = f.health.health
		_put(player, chest - side * 1.5 + Vector3.DOWN * (chest.y - f.global_position.y) + Vector3.UP * 0.1)
		await _frames(10)
		_aim_at(player, chest)
		var sw = player.sword
		sw.swing.step = 0
		sw.since_end = 99.0
		sw.slash()
		await _frames(40)
		row["sword on the body"] = snappedf(was - f.health.health, 0.01)
		# a shot through the empty spot, and one at his body
		was = f.health.health
		if empty != Vector3.INF:
			_fire_bullet(player, empty + across * 3.0, -across, 10.0)
		await _frames(3)
		row["shot through the empty spot"] = snappedf(was - f.health.health, 0.01)
		was = f.health.health
		var ray := PhysicsRayQueryParameters3D.create(chest + side * 3.0, chest - side * 3.0, 1 | 64, [player.get_rid()])
		var seen: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
		row["ray finds"] = [str(seen.get("collider").get_class()), snappedf(chest.distance_to(seen.get("position", Vector3.ZERO)), 0.01)] if not seen.is_empty() else []
		_fire_bullet(player, chest + side * 3.0, -side, 10.0)
		await _frames(3)
		row["shot at the body"] = snappedf(was - f.health.health, 0.01)
		for n: Node in [f, rig]:
			n.set_process(true)
			n.set_physics_process(true)
		out[mode] = row
		await _mode_back()
	var hall: Dictionary = out[29]
	var dark: Dictionary = out[31]
	_check("the blade: your hits land on his body (Hits Land On Its Body): in the hall a swing and a shot at him hit",
		hall["on"] and hall["on the body"] and hall["sword on the body"] > 0.0 and hall["shot at the body"] > 0.0, hall)
	_check("...in phase 3 where his body hangs away from where he stands: a swing and a shot at the body hit, a shot through the empty spot flies on",
		dark["on"] and dark["chest off where he stands"] > 0.7 and dark["on the body"] and dark["a clear line where he stands"] and dark["the empty spot"] > 0.0 and dark["sword on the body"] > 0.0 \
		and dark["shot at the body"] > 0.0 and dark["shot through the empty spot"] == 0.0, dark)


## A perfect guard hits like one normal slash of yours, your speed counted (BladeStats perfect_shot_slash, perfect_blow_slash): a flying cut sent
## back, a cut that got all the way to you, a rush met on your blade. What it takes wins back lost health like any hit. Off: as it was.
func _guard_hits_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(300, 1, 300))
	player.invulnerable = false
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	var sw = player.sword
	var keep := {}
	for k: String in ["perfect_shot_slash", "perfect_blow_slash", "perfect_damage_mult", "perfect_heal"]:
		keep[k] = sw.st.get(k)
	var as_made = load("res://scripts/weapons/sword/blade_stats.gd").new()
	sw.st.perfect_heal = 0.0
	sw.st.perfect_damage_mult = 2.0
	var keep_memory: float = player.momentum.speed_memory
	player.momentum.speed_memory = 0.35   # (the speeds below are ones you just had; MAIN may forget them at once)
	var got := {}
	var said := {}
	for row: Array in [["shot, standing", &"cut", 14.0, 0.0, true], ["shot, running", &"cut", 14.0, player.run_speed, true], ["shot, fast", &"cut", 14.0, 40.0, true], ["shot, off", &"cut", 14.0, 40.0, false],
			["up close, fast", &"side", 3.2, 40.0, true], ["blow, standing", &"rush", 12.0, 0.0, true], ["blow, fast", &"rush", 12.0, 40.0, true], ["blow, off", &"rush", 12.0, 40.0, false]]:
		sw.st.perfect_shot_slash = row[4]
		sw.st.perfect_blow_slash = row[4]
		var f = await _beast_at(player, BLADE_BOSS, at, row[2])
		_just_this(f, row[1])
		sw.guard._lowered = 9.0
		sw.force_guard = false
		await _frames(40)
		player.healing.clear()
		player.health = 40.0
		player.healing.rally_amount = 60.0
		player.healing._rally_peak = 60.0
		player.healing._rally_t = -20.0   # (none of it fades while it winds up)
		var hp: float = f.health.health
		var answers := []   # (what your guard's own hits say they are)
		f.hit_taken.connect(func(h, _r) -> void:
			if h.has("guard hit") and h.weapon != null:
				answers.append("%s/%s" % [h.weapon.id, h.action]))
		var perfect := [0]
		var count := func(what: StringName) -> void: perfect[0] += int(what == &"perfect_guard")
		player.did.connect(count)
		f.force_move(row[1])
		f.blocked[row[1]] = true
		var eye: Node3D = player.camera
		var glinted := 0
		for i in 60 * 4:
			_aim_at(player, f.global_position + Vector3.UP * 1.5)
			sw._peak = row[3]
			if row[1] == &"cut":
				for s in _shots():
					if s.shooter == f and not s.is_parried and s.nearest(eye.global_position).distance_to(eye.global_position) < 3.4:
						sw.force_guard = true
			else:
				glinted += int(f.parry_window.open)
				sw.force_guard = sw.force_guard or glinted > 5
			await physics_frame
			if f.health.health < hp or f.is_down():
				await _frames(3)
				break
		sw.force_guard = false
		player.did.disconnect(count)
		said[row[0]] = answers
		got[row[0]] = [perfect[0], snappedf(hp - f.health.health, 0.01), snappedf(sw.st.cut_damage(sw.power_at(row[3]), 1.0), 0.01), snappedf(player.health - 40.0, 0.1), f.is_down()]
		await _hitstop_over()
		await _crowd_free([f])
		_clear("shots")
	player.momentum.speed_memory = keep_memory
	for k: String in keep:
		sw.st.set(k, keep[k])
	_check("perfect guard: a cut you send back, one that got right up to you and a rush you meet each do one normal slash's damage, more the faster you are, and win back health like a hit",
		["shot, standing", "shot, running", "shot, fast", "up close, fast", "blow, standing", "blow, fast"].all(func(k: String) -> bool: return got[k][0] == 1 and absf(got[k][1] - got[k][2]) < 0.08 and got[k][3] > 0.5 and got[k][4])
		and got["shot, fast"][1] > got["shot, running"][1] and got["shot, running"][1] > got["shot, standing"][1] and got["blow, fast"][1] > got["blow, standing"][1], got)
	_check("perfect guard: the slash it gives back for a blow says it's the sword's guard (what the style meter and rip it out tell hits apart by)",
		said["blow, standing"] == ["sword/guard"] and said["blow, fast"] == ["sword/guard"] and said["blow, off"].is_empty(), said)
	_check("perfect guard: switched off, a cut sent back does its own damage times Perfect Guard Damage and a blow you meet does nothing; both still open it",
		got["shot, off"][0] == 1 and absf(got["shot, off"][1] - 25.0) < 0.02 and got["blow, off"][1] == 0.0 and got["blow, off"][0] == 1 and got["shot, off"][4] and got["blow, off"][4], got)
	var lab = root.get_node("Lab")
	_check("perfect guard: both switches are on from the start and in the Lab", as_made.perfect_shot_slash and as_made.perfect_blow_slash and lab.path_of("Sword", "perfect_shot_slash") != "" and lab.path_of("Sword", "perfect_blow_slash") != "",
		[lab.path_of("Sword", "perfect_shot_slash"), lab.path_of("Sword", "perfect_blow_slash")])
	player.invulnerable = inv
	player.health = player.max_health
	player.healing.clear()
	floor_box.queue_free()
	_put(player, was_at)
