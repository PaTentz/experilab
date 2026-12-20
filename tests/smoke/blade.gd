extends "res://tests/smoke/whole.gd"
## The first boss, its first body (docs/enemies_and_bosses_talk.md): every swing says from its first moment whether you
## can parry it, a wide flying cut you can send back, and it keeps up with you.

const BLADE_BOSS := "res://scenes/kit/blade.tscn"
const CAN_PARRY: Array[StringName] = [&"side", &"tall", &"back", &"side_next", &"tall_next", &"behind", &"rush"]
const SENDS_A_CUT: Array[StringName] = [&"side", &"tall", &"back", &"side_next", &"tall_next", &"behind", &"side_big", &"tall_big"]   # (only the cut that flies off the blade hurts)
const ONLY_DODGE: Array[StringName] = [&"side_big", &"tall_big"]


# It can only do this one: nothing follows it, and no cut from the one before is still in the air.
func _just_this(f, id: StringName) -> void:
	for s in get_nodes_in_group("kit_shots"):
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
	_check("the blade: your parry stops every swing that can be parried and opens it for 1.4 seconds; the others go through it",
		CAN_PARRY.all(func(id) -> bool: return parried[id]["pressed"] and parried[id]["down"] and parried[id]["lost"] == 0.0 and parried[id]["for"] > 1.2 and parried[id]["for"] < 1.5 and parried[id]["counted"])
		and ONLY_DODGE.all(func(id) -> bool: return parried[id]["pressed"] and not parried[id]["down"] and parried[id]["lost"] >= 50.0), parried)
	_check("the blade: a rip into that opening goes as deep as a cut (9), it lives", parried[&"side"]["rip"] == 9.0 and parried[&"side"]["lives"], parried[&"side"])

	# What it learns: you always parry, so the ones you can't come more. Dodging never buys you easier ones.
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
			for s in get_nodes_in_group("kit_shots"):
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
			var edge = f._hit_shapes[&"Edge"]
			for i in 150:
				if f.move == null or f.stage == 3:
					break
				f.global_position = at
				f.velocity = Vector3.ZERO
				for s in get_nodes_in_group("kit_shots"):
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
	var note := func(who, node, left: float) -> void: seen.append([who, node.is_in_group("kit_shots"), left])
	var events = load("res://scripts/kit/fighters.gd").events   # (not by its name: this file is read before the game's own parts are there)
	events.glint.connect(note)
	for id: StringName in [&"side", &"tall_next", &"side_big"]:
		for d: float in [1.3, 3.0, 13.0]:
			for how: String in (["late dash"] if ONLY_DODGE.has(id) else ["guard", "punch"]):
				var f = await _beast_at(player, BLADE_BOSS, at, d)
				_just_this(f, id)
				player.sword._lowered_t = 9.0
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
						for s in get_nodes_in_group("kit_shots"):
							if not did and s.shooter == f and s.global_position.distance_to(player.global_position + Vector3.UP) < 2.6:
								did = true
								player.dash.charges = 3.0
								player.dash.start(player.velocity, (f.global_position - player.global_position).normalized())
					elif not did and not seen.is_empty():
						did = true
						if how == "guard":
							player.sword.force_guard = true
						else:
							player.melee.punch()
					await physics_frame
					open = open or f.is_down()
					if open:
						break
				player.sword.force_guard = false
				player.velocity = Vector3.ZERO
				got["%s %.1f m, %s" % [id, d, how]] = {"did": did, "open": open, "lost": player.max_health - player.health, "last moment": slips[0], "glints": seen.size(), "on the cut": not seen.is_empty() and seen[0][1]}
				await _hitstop_over()
				await _crowd_free([f])
				_clear("kit_shots")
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
	f.move_started.connect(func(_id: StringName) -> void: blows.append([clock[0] + f.acts_at(_id), _id]))
	f.force_move(&"side")
	var most := 0
	var near_at := -1.0
	var first_cut := -1.0
	for i in 60 * 5:
		clock[0] += 1.0 / 60.0
		most = maxi(most, f.shots_coming())
		if first_cut < 0.0 and most > 0:
			first_cut = clock[0]
		if near_at < 0.0 and f._dist() < 3.6:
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
		off.append(rad_to_deg((-f.global_basis.z).angle_to(f._flat_to_target())))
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
	var Last = load("res://scripts/kit/last_dodge.gd")
	var Sight = load("res://scripts/kit/foresight.gd")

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
		var early = f._answer()
		var got = null
		for i in 80:
			got = f._answer()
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
		load("res://scripts/kit/last_dodge.gd").of(player)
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
		if started < 0.0 and f._answer() != null:
			f._answered = -1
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
					if f.move != null and f._glinted:
						did = true
						player.melee.punch()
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


## Only the right answer hurts it: cuts you didn't earn scratch; a parry opens it (a dodge never), and the next cut
## goes deep. Keep cutting and it parries you; its answer can be parried.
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
	_check("the blade: a cut you didn't earn scratches it and gives no health back", scratch > 0.05 and scratch < 0.6 and player.health < 50.5, [scratch, player.health])
	await _crowd_free([f])

	# A perfect guard opens it: nothing comes at you, and the next cut, standing still, goes deep.
	f = await _beast_at(player, BLADE_BOSS, at, 3.2)
	_just_this(f, &"side")
	player.health = 50.0
	player.healing.clear()
	hp = f.health.health
	var opened := await _guarded(player, f, &"side")
	var for_s: float = f._flinch_left
	await _hitstop_over()
	var clean: bool = get_nodes_in_group("kit_shots").filter(func(s) -> bool: return s.shooter == f and not s.is_queued_for_deletion()).is_empty()
	var before: float = player.health
	await _cut(player, f)
	var deep: float = hp - f.health.health
	var healed: float = player.health - before
	await _frames(25)
	await _cut(player, f)
	var second: float = hp - f.health.health - deep
	_check("the blade: your perfect guard opens it for over a second, its cuts in the air are gone; your next cut takes 9 standing still and gives 25 health; the one after scratches",
		opened and for_s > 1.0 and clean and deep >= 9.0 and healed >= 24.0 and second < 1.5, [opened, for_s, clean, deep, healed, second])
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
			var left: float = f.acts_at(row[0]) - (f._anim.current_animation_position if f.move != null else 0.0)
			if not went and f.move != null and (get_nodes_in_group("kit_shots").any(func(s) -> bool: return s.shooter == f) if row[1] == "late" else left < 0.5):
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
	var after_one = f._guard_wanted()
	await _cut(player, f)
	var after_two = f._guard_wanted()
	f.force_move(&"guard")
	await _until(func() -> bool: return f.guards(), 60)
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
	await _until(func() -> bool: return f.guards(), 60)
	hp = f.health.health
	var res = C.strike(f, &"hit", 1.0, f.global_position + Vector3(0, 1.5, 0.3), 1, shot)
	await _frames(2)
	var coming: Array = get_nodes_in_group("kit_shots").filter(func(s) -> bool: return s.shooter == f)
	var sent: bool = res.warded and f.health.health == hp and coming.size() == 1 and coming[0].parryable() and coming[0].velocity.dot(player.global_position - coming[0].global_position) > 0.0
	for s in coming:
		s.queue_free()
	var behind = f.global_position - Vector3(0, 0, 4)
	_put(player, behind)
	f.rotation.y = PI
	var from_behind = C.strike(f, &"punch", 1.0, f.global_position + Vector3(0, 1.5, -0.3), 1, S2.of(load("res://scripts/weapons/weapons.gd").def(load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))))
	_check("the blade: its guard sends a bullet back at you as a shot you can parry; from behind it, your cut lands", sent and not from_behind.warded and from_behind.damage > 0.0, [res.warded, coming.size(), from_behind.warded, from_behind.damage])
	await _crowd_free([f])

	# Everybody else is as before: all of a hit counts, no deep cuts, no guard.
	var other = load("res://scenes/kit/headsman.tscn").instantiate()
	var d = other.def
	_check("only this boss has it: for everybody else every hit counts in full", d.unearned_damage == 1.0 and d.opens_for == 0.0 and d.deep_cut == 0.0 and d.guards_after == 0 and R == 60.0)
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
			await _until(func() -> bool: return f.guards(), 60)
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
			up += 1 if f.guards() else 0
			await physics_frame
		got[how] = {"guards": began.count(&"guard"), "up for": snappedf(up / 60.0, 0.01), "attacks": began.filter(func(id) -> bool: return id != &"guard" and id != &"slip").size()}
		await _crowd_free([f])
		_clear("kit_shots")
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
		player.sword._lowered_t = 9.0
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
			for s in get_nodes_in_group("kit_shots"):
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
							player.melee.punch()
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
		_clear("kit_shots")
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
	player.sword._lowered_t = 9.0
	if id != &"":
		f.force_move(id)
	var open := false
	for i in 120:
		_aim_at(player, f.global_position + Vector3.UP * 1.5)
		player.sword.force_guard = f.move != null and f._glinted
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
		_clear("kit_shots")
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
		if f._dist() > 22.0:
			_put(player, f.global_position * Vector3(1, 0, 1) + Vector3(0, at.y + 0.1, 6))
			put_at = i
		await physics_frame
		if Engine.time_scale < 0.99 or f._body_n > 1 or i - put_at < 12:   # (far off behind you its body moves every other tick, on purpose: nobody sees that; and here you were just put somewhere else: its head whips round)
			was.clear()
			step.clear()
			continue
		for k: String in parts:
			var p: Vector3 = rig.global_transform.affine_inverse() * (parts[k].global_transform * Vector3(0, -0.3, -0.3))
			if was.has(k):
				var s: Vector3 = p - was[k]
				if step.has(k):
					if (s - step[k]).length() > jolt.get(k, 0.0):
						when[k] = "%s %.2f s, tick %d, %.0f m" % [f.move.id if f.move != null else f.situation, f._anim.current_animation_position if f._anim.is_playing() else 0.0, i, f._dist()]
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
	_clear("kit_shots")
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
				await _until(func() -> bool: return f.guards(), 60)
			"open":
				f.knock_down(1.4)
		var parried := [0]
		var count := func(_at: Vector3) -> void: parried[0] += 1
		f.hook_parried.connect(count)
		player.velocity = Vector3.ZERO
		_aim_at(player, f.global_position + Vector3.UP * 1.5)
		await _frames(2)   # (the view turns on the next frame)
		var hp: float = f.health.health
		var gap: float = f._dist()
		var threw: bool = g.fire()
		var pulled := 0.0   # (how fast, at most, it moved you toward the boss)
		var caught := false
		var least := INF
		var back_in := -1
		for i in 80:
			await physics_frame
			caught = caught or g.state == 2
			pulled = maxf(pulled, player.velocity.dot((f.global_position - player.global_position).normalized()))
			least = minf(least, f._dist())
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
	_check("the blade: open, the hook catches and pulls you in from 15 m in time for the deep cut", got["open"]["parried"] == 0 and got["open"]["caught"] and got["open"]["still open"] and got["open"]["deep"] >= 9.0, got["open"])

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
	await _until(func() -> bool: return g.state == 3 or g.state == 2, 30)
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var knocked: bool = g.state == 3 and g.last_catch == "parried"
	await _frames(40)
	player.velocity = Vector3.ZERO
	_put(player, at + Vector3(0, 0.1, 10))
	var mid: Vector3 = _combat().center(f)
	_aim_at(player, mid + Vector3(1.6, 0.8, 0))
	await _frames(3)
	var beside: Dictionary = g._find_target()
	_aim_at(player, mid)
	await _frames(3)
	var cue: bool = g.aim_hit
	f.knock_down(3.0)
	_aim_at(player, mid + Vector3(1.6, 0.8, 0))
	await _frames(3)
	var beside_open: Dictionary = g._find_target()
	_check("the blade: a parried hook costs you no speed; aiming beside it hooks the wall, not it, till it's open; no catch is shown on it",
		knocked and speed > 12.0 and beside.get("collider") == boxes[1] and not cue and beside_open.get("collider") == f, [knocked, speed, beside.get("collider"), cue, beside_open.get("collider")])
	await _crowd_free([f])
	for b in boxes:
		b.queue_free()
	g.release()
	g.hold_to_hang = hold
	_put(player, was_at)
	player.invulnerable = inv


## The colour of an attack says what you can do about it, the same for everybody (AttackColors): red = only dodge, nothing else is red.
func _attack_color_checks(player) -> void:
	var Colors = load("res://scripts/kit/attack_colors.gd")
	var red: Color = Colors.LOOK.only_dodge
	_check("attack colors: red is red, white is white", _reads_red(red) and Colors.LOOK.parry.s < 0.1 and Colors.of(6) == red and Colors.of(2) == red and Colors.of(0) == Colors.LOOK.parry)
	var star = load("res://scripts/abilities/parry_glint.gd").new()
	_check("attack colors: the white glint is all there right as you can parry (0.2 s before the blow), not as it lands", star.color == Color.WHITE and star.size_at(0.05) > 0.9 and star.size_at(0.15) > 0.6 and star.size_at(0.33) < 0.05, [star.size_at(0.05), star.size_at(0.15), star.size_at(0.33)])
	star.free()
	var wrong := []
	var too_long := []
	var n := {"shots": 0, "red shots": 0, "lights": 0, "moves only dodged": 0}
	for file: String in DirAccess.get_files_at("res://resources/kit/shots"):
		var def = load("res://resources/kit/shots/" + file)
		var k = load("res://scripts/kit/kit_shot.gd").new()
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
	for file: String in DirAccess.get_files_at("res://scenes/kit"):
		var probe = load("res://scenes/kit/" + file).instantiate() if file.ends_with(".tscn") else null
		if probe == null or not probe.has_method("force_move") or probe.def == null:
			if probe != null:
				probe.free()
			continue
		probe.free()
		var f = await _beast_at(player, "res://scenes/kit/" + file, at, 6.0)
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
			f.force_move(m.id)
			await _frames(1)
			if f.move != m:
				continue
			var only: bool = Colors.is_only_dodge(f.move_flags())
			n["moves only dodged"] += 1 if only else 0
			if f.stage == 1 and f.feel != null and f.feel.burning() != only:
				wrong.append([file, m.id, "burns" if f.feel.burning() else "doesn't burn"])
			f.cancel_move()
		_clear("kit_shots")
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
			if f._dist() < 8.0:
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
			var said: float = f._acts_in()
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
		var w: float = f.winds_until(id)
		var one: Array = took[[id, [1.0, 1.0]]]
		for k: float in [2.0, 0.5]:
			var now: Array = took[[id, [k, 1.0]]]
			right = right and w > 0.2 and absf(now[0] - one[0] - w * (k - 1.0)) < 0.05 and absf(now[1] - one[1]) < 0.05 and absf(now[2] - one[2] - w * (k - 1.0)) < 0.02
		var quick: Array = took[[id, [1.0, 1.5]]]
		right = right and absf(quick[0] - one[0] / 1.5) < 0.05 and absf(quick[1] - one[1] / 1.5) < 0.05 and absf(quick[2] - one[2] / 1.5) < 0.02
	_check("blade in the Lab: Wind-Up Time makes only its wind-up longer or shorter (the blow lasts as long, and it knows when it falls); Attack Speed makes all of it faster", right, took)
	# Every shot it fires is reached, each on its own, under a name of its own.
	var mine: Array = lab.kit.names.filter(func(s: String) -> bool: return s.begins_with(T + ": "))
	var shots := {}
	for m in f.def.moves + f.def.phases[0].add_moves:
		for v in m.volleys:
			shots[v.shot] = true
			for pale in v.one_is:
				shots[pale.shot] = true
	shots[f.def.guard_sends.shot] = true
	var homes := {}
	for s: String in mine:
		var o = lab._sections[s]["objects"][0]
		if shots.has(o):
			homes[o] = s
	var called := {}
	for s: String in mine:
		called[load("res://scripts/lab/lab_layout.gd").short_name(s)] = true
	var shots_ok: bool = shots.size() == 16 and homes.size() == 16 and called.size() == mine.size() and lab._sections.size() > 0
	if homes.size() == 16:
		var first = homes.keys()[0]
		var others: Array = homes.keys().slice(1).map(func(o): return o.damage)
		lab.set_value(homes[first], "damage", 77.0)
		shots_ok = shots_ok and is_equal_approx(first.damage, 77.0) and homes.keys().slice(1).map(func(o): return o.damage) == others
		lab.set_value(homes[first], "damage", null)
	# its rush in the hall and the one off its wall are two
	var rushes: Array = [by_id[&"rush"], f.def.phases[0].add_moves.filter(func(m) -> bool: return m.id == &"rush")[0]]
	lab.set_value(T + ": move rush", "cooldown", 7.0)
	lab.set_value(T + ": move rush in phase 2", "cooldown", 8.0)
	shots_ok = shots_ok and rushes[0].cooldown == 7.0 and rushes[1].cooldown == 8.0
	lab.set_value(T + ": move rush", "cooldown", null)
	lab.set_value(T + ": move rush in phase 2", "cooldown", null)
	_check("blade in the Lab: each of its flying cuts (nine in the hall, seven in the fall) has its own settings (the one it sends back too), and no two things of it share a name", shots_ok, [shots.size(), homes.values(), called.size(), mine.size()])
	# What does nothing on a move isn't there; what does is.
	var has := func(id: String, prop: String) -> bool: return not lab._prop_info("%s: move %s" % [T, id], prop).is_empty()
	var left_out: bool = not has.call("side", "leap_far") and has.call("rush", "leap_far") and has.call("side", "step_stops_at") and not has.call("rush", "step_stops_at") \
		and has.call("side", "weight") and not has.call("after_dash", "weight") and not has.call("guard", "windup") and has.call("landing", "times_to_landing") and not has.call("side", "times_to_landing")
	var vol := T + ": move side volley 1"
	var rows_of_one: bool = not lab.needs_met(vol, "rain_height") and not lab.needs_met(vol, "rows") and lab.needs_met(vol, "lead_up")
	var says: String = by_id[&"side"].lab_readout()
	lab.set_value(T + ": move side", "windup", 2.0)
	var says_2: String = by_id[&"side"].lab_readout()
	lab.set_value(T + ": move side", "windup", null)
	_check("blade in the Lab: a move shows no setting that does nothing on it (a leap's, on one that never leaps), and says how long you have to read it",
		left_out and rows_of_one and has.call("side", "pause_after") and not has.call("guard", "pause_after") and absf(says.to_float() - f._seconds(by_id[&"side"], 0.0, f.acts_at(&"side"))) < 0.01 and says_2.to_float() > says.to_float() + 0.3, [left_out, rows_of_one, says, says_2])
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
			waits[[id, k]] = [t[0] / 60.0, t[1] / 60.0, f.ends_at(id) - f.stops_at(id)]
			_clear("kit_shots")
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
			if f._dist() > 5.0:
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
		_clear("kit_shots")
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
			var shot_out: bool = get_nodes_in_group("kit_shots").any(func(s) -> bool: return s.shooter == f)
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
				row["ring"] = row["ring"] or get_first_node_in_group("hud").ring.marks.has(line.get_instance_id())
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
	_volley().clear_all(self, [f])
	await _frames(2)
	var after_fight := [get_nodes_in_group("cut_scars").size(), get_nodes_in_group("cut_slits").size()]
	_volley().clear_all(self)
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
	return load("res://scripts/kit/volley.gd")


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
	var events = load("res://scripts/kit/fighters.gd").events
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
		_clear("kit_shots")
		var f = await _beast_at(player, BLADE_BOSS, at, 18.0)
		_just_this(f, id)
		var chance: float = f._by_id[id].followup_chance
		f._by_id[id].followup_chance = 0.0
		player.health = player.max_health
		player.dash.charges = 3.0
		player.sword._lowered_t = 9.0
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
			for s in get_nodes_in_group("kit_shots"):
				shot = s if s.shooter == f and not s._ended else shot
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
							player.melee.punch()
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
			var m = load("res://scripts/kit/move_picker.gd").pick(g.moves, &"fight", g.phase, dist, 0.0, {}, g.rng)
			n += 1 if m != null and m.id in [&"cross", &"wheel", &"wide"] else 0
		picks[dist] = n / 600.0
	_check("the blade: it draws its shapes only from far off, and then about one time in three", picks[8.0] == 0.0 and picks[20.0] > 0.25 and picks[20.0] < 0.6, picks)
	await _crowd_free([g])
	_clear("kit_shots")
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
		_clear("kit_shots")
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
			for s in get_nodes_in_group("kit_shots"):
				if s.shooter == f:
					if not shots.has(s.get_instance_id()):
						shots[s.get_instance_id()] = i
					if not s.aside and not s._ended:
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
			if did and get_nodes_in_group("kit_shots").is_empty() and f.move == null:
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


## Half its health is gone (LastAct): it cuts round the hall, the floor breaks along the fight's scars, you both fall, it gets dark, and it goes on in
## the shaft: the same boss, the same health, its phase 2. Nothing can hurt you meanwhile. Only there can it be beaten. The next try is in the hall again.
func _ending_checks() -> void:
	var player = await _switch_mode(29, 20)
	var run = get_first_node_in_group("run")
	var slit = load("res://resources/kit/slits/blade_line.tres")
	var out := {}
	var cracks := []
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
		var plane: float = player.kill_plane_y
		_put(player, ar.global_position + Vector3(6, 0.1, 10))
		await _frames(10)
		var scars := [[Vector2(-20, -9), Vector2(24, 3)], [Vector2(5, -25), Vector2(-9, 26)]]
		for s: Array in scars:   # (as its red cuts leave them)
			var c = load("res://scripts/kit/cut_slit.gd").new()
			c.def = slit
			c.shooter = f
			ar.add_child(c)
			for i in 41:
				var p: Vector2 = (s[0] as Vector2).lerp(s[1], i / 40.0)
				c.points.append(fl.to_global(Vector3(p.x, 0.02, p.y)))
				c.normals.append(Vector3.UP)
			c.put_out()
		var row := {"stood": true, "won early": false, "clock": 0.0, "hurt him": false, "fell": 0.0, "dark": false, "ticks": 0, "pieces": 0, "acted": false}
		player.health = 63.0
		var clock: float = run.time
		var full: float = f.health.max_health
		f.health.take_damage(1.0e6, f.global_position)   # (one hit, however big, stops there)
		row["left"] = f.health.health / full
		await physics_frame
		await physics_frame
		var act = get_first_node_in_group("last_acts")
		row["acted"] = act != null
		for t in 900:
			if ar.place == 2 and not ar.last_act:
				break
			if act != null and act.state < 4:
				row["stood"] = row["stood"] and player.global_position.y > ar.global_position.y - 0.6
				row["hurt him"] = row["hurt him"] or f.health.take_damage(5.0, f.global_position) or f.health.health < full * 0.5
			player.take_hit(50.0, Vector3.FORWARD, "test")
			if how == "hanging on a wall" and act.state in [4, 5]:
				_put(player, ar.global_position + Vector3(0, 8, 30))
			if ar.place == 1:
				row["pieces"] = fl.slabs.size()
				row["fell"] = maxf(row["fell"], ar.global_position.y - player.global_position.y)
				row["dark"] = row["dark"] or act != null and act.dark > 0.9
				row["clock"] = run.time - clock
			row["ticks"] += 1
			if t == 60 and ar.place == 1:
				for s: Array in scars:
					var way: Vector2 = ((s[1] as Vector2) - s[0]).normalized().orthogonal()
					var mid: Vector2 = (s[0] as Vector2).lerp(s[1], 0.7)
					var of_point := func(p: Vector2) -> int:
						for i in fl.slabs.size():
							if Geometry2D.is_point_in_polygon(p, fl.slabs[i].way):
								return i
						return -1
					cracks.append([of_point.call(mid + way * 0.2), of_point.call(mid - way * 0.2)])
			await physics_frame
		var health: float = player.health
		player.invulnerable = true
		await _until(func() -> bool: return player.is_on_floor(), 120)
		var shaft = _fall_of(ar)
		row["goes on"] = [ar.all_fighters() == [f], not ar.won and run.state == run.State.FIGHT, f.phase == 2, is_equal_approx(f.health.health, full * 0.5), not f.health.is_dead, health == 63.0, ar.get_node_or_null("LooseFloor") == null, shaft != null]
		row["you're on a piece"] = shaft != null and player.is_on_floor() and player.global_position.y > shaft.heights().x - 0.3
		f.brain_on = true
		row["it's up there"] = await _until(func() -> bool: return f._mover.on, 60)
		row["along the scars"] = _along(shaft, scars) if shaft != null else []
		f.receive_hit(load("res://scripts/combat/combat.gd").hit_info(&"hit", 6.0, f.global_position + Vector3.UP))
		row["you hurt it there"] = f.health.health < full * 0.5
		# and there it's beaten: it goes limp and comes apart, no burst, no confetti (its real end isn't built yet)
		f.brain_on = false
		f.cancel_move()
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
		after.append([player.global_position.y > now.global_position.y - 0.3, player.is_on_floor(), player.process_mode != Node.PROCESS_MODE_DISABLED, is_equal_approx(player.kill_plane_y, plane),
			now.place == 1 and now.all_fighters()[0].phase == 1, not now.get_node("LooseFloor").loose, get_nodes_in_group("last_acts").is_empty(), now.all_fighters()[0]._by_id.has(&"cut")])
	var a: Dictionary = out["on the floor"]
	_check("the blade breaks the floor: at half its health, however hard the hit; it goes round, you stand and can't be hurt, nor can it, and your time stands still",
		a["acted"] and a["left"] == 0.5 and a["stood"] and not a["hurt him"] and a["clock"] == 0.0, a)
	_check("the blade breaks the floor: along the scars the fight left in it, and the pieces you land among are broken along them too", a["pieces"] >= 9 and cracks.size() >= 2 and cracks.all(func(c: Array) -> bool: return c[0] >= 0 and c[1] >= 0 and c[0] != c[1])
		and a["along the scars"][0] == 0 and a["along the scars"][1] >= 2, [cracks, a["along the scars"]])
	_check("the blade breaks the floor: you fall, it gets dark, and within 8 seconds you're in the shaft", a["dark"] and a["fell"] > 10.0 and a["ticks"] < 8 * Engine.physics_ticks_per_second, a)
	for how: String in out:
		var r: Dictionary = out[how]
		_check("the blade's phase 2 (%s): the same boss goes on with the health it had, you with yours, on a piece, it up on its wall" % how, r["goes on"].all(func(x: bool) -> bool: return x) and r["you're on a piece"] and r["it's up there"], r)
		_check("the blade's phase 2 (%s): there you can hurt it, and beat it: it goes limp and comes apart without a burst or confetti, and you've won" % how, r["you hurt it there"] and r["limp"] and r["won"], r)
	_check("the blade breaks the floor: switched off you're both down there at once", not out["switched off"]["acted"] and out["switched off"]["ticks"] < 10, out["switched off"])
	_check("the blade: the next try is in its hall again, from the beginning, and you're as you were", after.all(func(r: Array) -> bool: return r.all(func(x: bool) -> bool: return x)), after)
	await _mode_back()


# The shaft it's in now, or null.
func _fall_of(ar):
	var found: Array = ar.find_children("*", "FallingFloor", true, false)
	return found[0] if not found.is_empty() else null


# Pieces a scar goes through, and pieces with an edge along one: [through, along].
func _along(fl, scars: Array) -> Array:
	var through := 0
	var beside := 0
	for line: Array in scars:
		var a: Vector2 = line[0]
		var long: float = a.distance_to(line[1])
		var way: Vector2 = ((line[1] as Vector2) - a).normalized()
		for s in fl.slabs.filter(func(x) -> bool: return fl._sets[fl.slabs.find(x)] == 0):   # (the upper ones, where you land)
			var sides := [0.0, 0.0]
			for p: Vector2 in s.way:
				var d := way.cross(p - a)
				sides = [minf(sides[0], d), maxf(sides[1], d)]
			var about: float = way.dot(fl._centre(s.way) - a)
			if about > 4.0 and about < long - 4.0:
				if sides[0] < -0.6 and sides[1] > 0.6:
					through += 1
				elif minf(absf(sides[0]), absf(sides[1])) < 0.6:
					beside += 1
	return [through, beside]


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
	_clear("kit_shots")   # (only the one it sends now)
	w.list().clear()
	w._again()
	await _frames(60)
	player.invulnerable = true
	var light_closed: float = w.lamps().map(func(l) -> float: return l.light_energy).max()
	_put(player, ar.global_position + Vector3(0, 0.1, 6))
	_put(f, ar.global_position + Vector3(0, 0.1, -8))
	await _frames(5)
	f.force_move(&"cut")
	await _until(func() -> bool: return not get_nodes_in_group("kit_shots").is_empty(), 200)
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
	var FA = load("res://scripts/kit/fight_arena.gd")
	var records_was: Dictionary = FA.records
	var loaded_was: bool = FA._records_loaded
	FA.records_path = "user://test_wall_cuts.json"
	FA.records = {}
	FA._records_loaded = true
	w = run.fight.get_node("WallCuts")
	await _until(func() -> bool: return w._ready_now, 30)
	w._again()
	for i in 3:
		w.add(run.fight.global_position + Vector3(sin(i + 1.0) * 31.5, 4.0, cos(i + 1.0) * 31.5), Vector3(0, 3, 0), i)
	var put: Array = w.list().duplicate(true)
	FA._save_records()
	FA.records = {}
	FA._records_loaded = false
	w._again()
	var read: Array = w.list()
	var same: bool = put.size() == 3 and read.size() == 3 and w._shown.size() == 3
	for i in mini(put.size(), read.size()):
		for k in 5:
			same = same and absf(float(put[i][k]) - float(read[i][k])) < 0.001
	DirAccess.remove_absolute(FA.records_path)
	FA.records_path = FA.RECORDS_PATH
	FA.records = records_was
	FA._records_loaded = loaded_was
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

# ---------------------------------------------------------------- phase 2, the fall (docs/boss_kit.md, 5q)

func _fall_checks() -> void:
	await _switch_mode(30, 1)
	await _until(func() -> bool:
		var r = get_first_node_in_group("run")
		return r != null and r.fight != null and is_instance_valid(r.fight) and not r.fight.all_fighters().is_empty(), 300)
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	var usual: bool = run.way_in == null and run.fight.practicing()
	run.warmup_left = 0.05
	await _until(func() -> bool: return run.state == run.State.FIGHT, 60)
	var ar = run.fight
	var f = ar.all_fighters()[0]
	f.brain_on = false
	f.break_off()
	player.invulnerable = true
	await _until(func() -> bool: return player.is_on_floor() and f._mover.on, 120)
	var fl = _fall_of(ar)
	var n: int = fl.slabs.size()
	var space = player.get_world_3d().direct_space_state
	var skip := [player.get_rid(), f.get_rid()]
	var highs := range(n)   # (the highest first: from the top one nothing hangs between you and him)
	highs.sort_custom(func(a: int, b: int) -> bool: return fl.top_of(a).y > fl.top_of(b).y)
	var holes := []
	for i in n:
		var down := PhysicsRayQueryParameters3D.create(fl.top_of(i) + Vector3.UP * 2.0, fl.top_of(i) + Vector3.DOWN * 2.0, 1, skip)
		var hit = space.intersect_ray(down)
		if hit.is_empty() or absf(hit["position"].y - fl.top_of(i).y) > 0.05:
			holes.append(i)
	var ways_up := 0   # (from how many a jump gets you to a higher one)
	var out := 0.0   # (how far out a piece gets)
	for i in n:
		ways_up += int(range(n).any(func(j: int) -> bool:
			var way: Vector3 = fl.top_of(j) - fl.top_of(i)
			return way.y > 0.5 and way.y <= maxf(6.5, player.jump_height * 0.85) and fl.gap(i, j) <= maxf(6.0, player.run_speed * 0.6)))
		for p: Vector2 in fl.slabs[i].way:
			var q: Vector3 = fl.top_of(i) - fl.global_position + Vector3(p.x, 0, p.y) - Vector3(fl.slabs[i].middle.x, 0, fl.slabs[i].middle.z)
			out = maxf(out, Vector2(q.x, q.z).length())
	var tall: float = fl.heights().y - fl.heights().x
	var low_over := []   # (room to stand under each)
	for i in n:
		var up := PhysicsRayQueryParameters3D.create(fl.top_of(i) + Vector3.UP * 0.5, fl.top_of(i) + Vector3.UP * 4.5, 1, skip)
		if not space.intersect_ray(up).is_empty():
			low_over.append(i)
	var big: float = range(n).map(func(i: int) -> float: return fl._area(fl.slabs[i].way)).max()
	var off: float = player.global_position.distance_to(f.global_position)
	_check("the fall: small pieces spread round you and up and down hold you, half of them have a higher one you can jump to, none comes near a wall, and it waits for you on the wall",
		usual and n >= fl.pieces - 5 and n <= fl.pieces and holes.is_empty() and low_over.is_empty() and tall > fl.spread * 0.95 and big < 75.0 and ways_up >= n * 0.5 and out < fl.shaft - 6.0 and f._mover.on and off > 14.0 and off < 40.0, [usual, n, holes, low_over, tall, big, ways_up, out, fl.shaft, f._mover.on, off])
	# off the edge: the draught has you, and a wall takes you back up
	var wall_at: Vector3 = fl.global_position + Vector3(fl.shaft - 1.0, 0, 0)
	_put(player, wall_at + Vector3.UP * 10.0)
	player.rotation.y = -PI / 2 + 1.0   # (along the wall, a bit into it)
	player.head.rotation.x = 0.0
	var low := 0.0
	for i in 480:
		await physics_frame
		low = minf(low, player.global_position.y)
	var under: float = fl.heights().x - low
	_check("the fall: falling off never kills you: the air under the pieces holds you up", player.health > 0.0 and under > fl.caught_under and under < fl.caught_under + fl.caught_over + 1.5 and absf(player.velocity.y) < 3.0, [player.health, under, player.velocity.y])
	_check("the fall: ...and it came down the wall after you", f._mover.on and absf(f.global_position.y - player.global_position.y - f._mover.height - f._mover._lift) < 2.5, [f._mover._lift, f._mover.on, f.global_position.y, player.global_position.y])
	Input.action_press("move_forward")
	var fastest := 0.0
	var top := -100.0
	var let_go := false
	for i in 60 * 12:
		await physics_frame
		if player.wallrun.active():
			fastest = maxf(fastest, player.velocity.y)
		elif top > fl.heights().y:
			let_go = true
			break
		top = maxf(top, player.global_position.y)
	Input.action_release("move_forward")
	_check("the fall: run on a wall and it carries you up past the pieces, and lets go of you up there", top > fl.heights().y + 4.0 and top < fl.heights().y + fl.walls_carry_to + 3.0 and fastest > fl.fall_speed * 0.9 and let_go, [top, fl.heights().y, fastest, let_go])
	await _frames(20)
	_check("the fall: ...and back up again, no higher than over the highest piece", absf(f.global_position.y - fl.heights().y - f._mover.height) < 2.5, [f.global_position.y, fl.heights().y])
	await _fall_below(ar, f, player, fl)
	await _fall_sees_you(f, player, fl)
	# it lives on the wall
	_put(player, fl.top_of(highs[0]) + Vector3.UP * 0.1)
	player.velocity = Vector3.ZERO
	await _frames(20)
	var tally := {}
	f.move_started.connect(func(id) -> void: tally[id] = tally.get(id, 0) + 1)
	f.rng.seed = 5
	f.brain_on = true
	f.notice()
	var up := 0
	var went := 0.0
	var was: Vector3 = f.global_position
	for i in 60 * 25:
		await physics_frame
		up += int(f._mover.on)
		if f._mover.on:
			went += minf(was.distance_to(f.global_position), 1.0)
		was = f.global_position
	var flew: int = [&"flurry", &"crosses", &"wheels", &"wides"].reduce(func(sum: int, id: StringName) -> int: return sum + int(tally.get(id, 0)), 0)
	_check("the fall: it lives on the wall: it runs round it and cuts the air at you from there", up > 60 * 25 * 0.7 and went > 70.0 and flew >= 3, [up / 1500.0, went, tally])
	# cut after cut, a run all of one family, red but for one
	f.brain_on = false
	f.break_off()
	_clear("kit_shots")
	_clear("volleys")
	await _until(func() -> bool: return f._mover.on, 120)
	var ran := {}
	var runs_ok := true
	for what: Array in [[&"flurry", 5, "flying cut", 0.45], [&"crosses", 4, "cross", 0.6], [&"wheels", 3, "wheel", 0.8], [&"wides", 3, "wide cut", 0.8]]:
		var pales_at := []
		for again in 2:
			var seen := []
			var pale := []
			var names := {}
			var off_at := []
			f.force_move(what[0])
			for i in 60 * 5:
				await physics_frame
				for s in get_nodes_in_group("kit_shots"):
					if s.shooter == f and not seen.has(s):
						if s.parryable():
							pale.append(seen.size())
						seen.append(s)
						off_at.append(i)
						names[s.def.title()] = true
				if f.move == null:
					break
			_clear("kit_shots")
			ran["%s %d" % [what[0], again]] = [seen.size(), pale, names.keys()]
			pales_at.append(pale)
			runs_ok = runs_ok and seen.size() == what[1] and pale.size() == (0 if what[0] == &"wheels" else 1) and names.keys().all(func(n) -> bool: return n.ends_with(what[2])) \
				and absf((off_at[-1] - off_at[0]) / 60.0 - what[3] * (what[1] - 1)) < 0.1
	_check("the fall: it cuts the air several times in a row, a run all of one family (plain, crosses, wheels, wide), one of them pale, but the wheels never", runs_ok, ran)
	# the pale one sent back takes it off its wall, and then it's up there again
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	var opened := -1.0
	var pales := 0
	var reds := 0
	var fell_to := Vector3.INF
	var counted := {}
	f.brain_on = true   # (it runs on as it cuts)
	var by_kind := {}
	var how_it_went := {}
	for kind: StringName in [&"crosses", &"wides", &"flurry"]:
		opened = -1.0
		f.brain_on = true   # (opened, it gets back up onto its wall by itself)
		await _until(func() -> bool: return f._mover.on and not f.is_down() and not f.leaping(), 60 * 8)
		f.break_off()
		_clear("kit_shots")
		f.brain_on = false
		f.health.health = f.health.max_health
		var began: bool = f.force_move(kind) != false
		var up_there: bool = f._mover.on
		var ended := 0
		var parried := false
		var how_well := false
		player.sword._lowered_t = 9.0
		for i in 60 * 7:
			_aim_at(player, f.global_position + Vector3.UP * 1.5)
			for s in get_nodes_in_group("kit_shots"):
				if s.shooter == f and not counted.has(s.get_instance_id()):
					counted[s.get_instance_id()] = true
					pales += int(s.parryable())
					reds += int(not s.parryable())
				if s.is_parried:
					parried = true
					how_well = how_well or s.sent_well
				if s.shooter == f and s.parryable() and not s.is_parried and s.nearest(player.camera.global_position).distance_to(player.camera.global_position) < 3.4:
					player.sword.force_guard = true
			ended = i
			await physics_frame
			if f.is_down() or (f.move == null or f.move.id != kind) and i > 30 and get_nodes_in_group("kit_shots").is_empty():   # (its last cut may still be on its way when its swing is over)
				if not f.is_down():
					await _until(func() -> bool: return f.is_down(), 60)
				if f.is_down():
					opened = f._flinch_left
				break
		player.sword.force_guard = false
		by_kind[kind] = snappedf(opened, 0.01)
		how_it_went[kind] = {"began": began, "on the wall": up_there, "ticks": ended, "pales so far": pales, "parried": parried, "on time": how_well, "you": player.global_position.snapped(Vector3.ONE), "him": f.global_position.snapped(Vector3.ONE)}
		if kind != &"flurry":
			await _frames(40)
	await _hitstop_over()
	await _until(func() -> bool: return not f.leaping(), 120)
	await _frames(3)
	fell_to = f.global_position
	var lies: float = f._flinch_left if f.is_down() else 0.0
	_check("the fall: the pale one of every family but the wheels can be sent back, and opens it", by_kind.size() == 3 and by_kind.values().min() > 1.5, [by_kind, how_it_went])
	f.brain_on = true
	_check("the fall: one of its cuts is pale, the others red; send that one back and it drops off the wall onto a piece, and lies there open",
		pales >= 1 and reds >= pales and opened > 1.5 and lies > 1.4 and f.is_on_floor() and Vector2(fell_to.x - fl.global_position.x, fell_to.z - fl.global_position.z).length() < fl.shaft - 6.0, [pales, reds, opened, lies, f.is_on_floor(), fell_to])
	var up_again := await _until(func() -> bool: return f._mover.on and not f.is_down(), 60 * 6)
	_check("the fall: then it leaps back up onto the wall", up_again, f.global_position)
	# you run on its wall and cut it
	f.brain_on = false
	f.break_off()
	_clear("kit_shots")
	await _until(func() -> bool: return f._mover.on and not f.leaping(), 120)
	player.sword._lowered_t = 9.0
	var took := f.health.health as float
	for i in 60:
		var inward: Vector3 = ((fl.global_position - f.global_position) * Vector3(1, 0, 1)).normalized()
		_put(player, f.global_position + inward.cross(Vector3.UP) * 2.0 + inward * 0.6)
		player.velocity = Vector3.ZERO
		_aim_at(player, f.global_position + Vector3.UP * 1.2 + inward)
		if i % 20 == 2:
			player.sword.slash()
		await physics_frame
		if f.is_down():
			break
	_check("the fall: up on its wall your blade takes it off it, open", f.is_down() and not f._mover.on and took - f.health.health < 5.0, [f.is_down(), f._mover.on, took, f.health.health])
	await _hitstop_over()
	var answers_at: float = f.def.answer_chance
	f.def.answer_chance = 0.0   # (its answers have their own test, further down)
	# it leaps at you: parried it's open right there; let by, it's off to another wall
	var landed := []
	var sent_off := {"guard": [], "punch": []}
	var cut_you := []
	for at_piece in [["guard", 0], ["punch", 0], ["guard", 3], ["punch", 1], ["", 0], ["", 1], ["", 2], ["", 3], ["", 4], ["", 5]]:
		var how: String = at_piece[0]
		var parries := how != ""
		f.brain_on = false
		_put(player, fl.top_of(highs[at_piece[1]]) + Vector3.UP * 0.1)
		player.velocity = Vector3.ZERO
		await _until(func() -> bool: return not f.is_down() and not f.leaping(), 60 * 5)
		f.force_move(&"away")
		await _until(func() -> bool: return f._mover.on and f.move == null, 60 * 4)
		player.sword._lowered_t = 9.0
		for again in 6:   # (it ran behind a piece as it wound up and called it off: again)
			await _way_open(f, player)
			f.force_move(&"rush")
			for i in 120:
				_aim_at(player, f.global_position + Vector3.UP * 1.5)
				if f.leaping() or f.move == null:
					break
				await physics_frame
			if f.leaping():
				break
		var left_from: Vector3 = f.came_from
		player.health = player.max_health
		player.invulnerable = false
		var near := INF
		var is_open := false
		var punched := false
		var struck := [0]
		var hits := func(_h) -> void: struck[0] += 1
		f.struck.connect(hits)
		var glints := 0
		var gone_for := INF
		for i in 60 * 4:
			_aim_at(player, f.global_position + Vector3.UP * 1.5)
			near = minf(near, f.global_position.distance_to(player.global_position))
			glints += int(f.glinting())
			if how == "guard" and glints > 5:   # (you see it, then you press)
				player.sword.force_guard = true
			elif how == "punch" and glints > 5 and not punched:
				punched = true
				player.melee.punch()
			await physics_frame
			if f.is_down():
				is_open = true
				break
			if near < 5.0 and f._mover.on:
				gone_for = i / 60.0
				break
		player.sword.force_guard = false
		player.invulnerable = true
		var lost: float = player.max_health - player.health
		f.struck.disconnect(hits)
		await _hitstop_over()
		if parries:
			await _frames(60)
			is_open = is_open and f.is_down() and f.global_position.y > fl.heights().x - 1.0
			sent_off[how].append([is_open and lost <= 0.0 and near < 7.0 and f.global_position.distance_to(player.global_position) < 7.0, [is_open, near, f.global_position.distance_to(player.global_position)]])
		else:
			var a := Vector2(left_from.x - fl.global_position.x, left_from.z - fl.global_position.z)
			var b := Vector2(f.global_position.x - fl.global_position.x, f.global_position.z - fl.global_position.z)
			landed.append(roundi(rad_to_deg(absf(a.angle_to(b)))))
			cut_you.append([not is_open and near < 5.0 and struck[0] >= 1 and lost > 10.0 and gone_for < 3.6, [is_open, near, struck, lost, gone_for]])
	# ...at someone who doesn't stand still (real keys): it steers after you, and a dash as it glints still gets you away (off a
	# jump: on the ground it can end on the edge of the next piece)
	_check("the fall: it leaps off its wall right at you; parry that cut (guard or punch) and it's open there, next to you", sent_off.values().all(func(a: Array) -> bool: return a.any(func(r: Array) -> bool: return r[0])), sent_off)
	_check("the fall: don't parry it and it cuts you and is off to another wall at once (5 of 6 at least)", cut_you.filter(func(r: Array) -> bool: return r[0]).size() >= 5, cut_you)
	var caught := {}
	var hit_how := []
	var dashed := [0]
	var calls := 0
	for way: Array in [["strafes", [["move_right", 0.2, 2.0]]], ["turns back", [["move_right", 0.1, 0.36], ["move_left", 0.36, 2.0]]], ["stops", [["move_right", 0.15, 0.48]]],
			["jumps", [["jump", 0.25, 0.35]]], ["dashes", [["jump", 0.35, 0.45], ["move_right", 0.5, 2.0], ["dash", -1.0, 0.06]]]]:
		caught[way[0]] = [0, 0.0]
		for at_piece in [0, 1, 2]:
			var moved := 0.0
			for again in 8:
				f.brain_on = false
				player.invulnerable = true
				_put(player, fl.top_of(highs[at_piece]) + Vector3.UP * 0.1)
				await _until(func() -> bool: return f._mover.on and f.move == null and not f.leaping() and not f.is_down(), 60 * 6)
				_put(player, fl.top_of(highs[at_piece]) + Vector3.UP * 0.1)
				player.health = player.max_health
				player.invulnerable = false
				await _frames(6)
				await _way_open(f, player)
				var stood: Vector3 = player.global_position
				moved = 0.0
				var left := false
				f.force_move(&"rush")
				var glinted := -1
				var by := func(_h) -> void: hit_how.append([way[0], at_piece, "its swing at", snappedf(f._anim.current_animation_position, 0.01), "you", player.global_position.snapped(Vector3.ONE * 0.1), "it", f.global_position.snapped(Vector3.ONE * 0.1), "speed", roundi(player.velocity.length()), "since the dash", snappedf(player.dash.since_start(), 0.01)])
				var on_dash := func() -> void: dashed[0] += 1
				player.dashed.connect(on_dash)
				f.struck.connect(by)
				for i in 60 * 3:
					if f.move == null or f.move.id != &"rush":
						break
					var at: float = f._anim.current_animation_position
					if glinted < 0 and f.glinting():
						glinted = i
					for k: Array in way[1]:
						var on: bool = (glinted >= 0 and (i - glinted) / 60.0 < k[2]) if k[1] < 0.0 else at >= k[1] and at < k[2]
						if on and not Input.is_action_pressed(k[0]):
							Input.action_press(k[0])
						elif not on and Input.is_action_pressed(k[0]):
							Input.action_release(k[0])
					_aim_at(player, f.global_position + Vector3.UP * 1.5)
					await physics_frame
					left = left or f.leaping()
					moved = maxf(moved, stood.distance_to(player.global_position))
				for k: Array in way[1]:
					Input.action_release(k[0])
				f.struck.disconnect(by)
				player.dashed.disconnect(on_dash)
				if left:   # (else you got behind a piece as it wound up and it called it off: again)
					break
				player.invulnerable = true
				calls += 1
			caught[way[0]][0] += int(player.health < player.max_health)
			caught[way[0]][1] = maxf(caught[way[0]][1], snappedf(moved, 0.1))
			player.invulnerable = true
			await _hitstop_over()
	_check("the fall: its leap gets you though you run, turn back, stop or jump (two of three each, at least)", ["strafes", "turns back", "stops", "jumps"].all(func(w: String) -> bool: return caught[w][0] >= 2 and caught[w][1] > 1.0), caught)
	_check("the fall: a dash as it glints gets you away from it", caught["dashes"][0] == 0 and caught["dashes"][1] > 5.0 and dashed[0] == 3, [caught["dashes"], dashed, hit_how.filter(func(h: Array) -> bool: return h[0] == "dashes")])
	_check("the fall: and it lands on another side of the shaft, never the one it came from", landed.size() == 6 and landed.min() > 80, landed)
	f.brain_on = true
	# all it has in the hall it has here too: the very same moves, but for the ones it does from its wall now
	var here: Dictionary = f._by_id
	var instead := {"cut": "flurry", "cross": "crosses", "wheel": "wheels", "wide": "wides", "landing": "landing_leap", "after_dash": "dash_leap", "rush": "rush"}
	var lacks: Array = f.def.moves.filter(func(m) -> bool: return here.get(StringName(instead.get(String(m.id), m.id))) == null or not instead.has(String(m.id)) and here[m.id] != m).map(func(m) -> String: return String(m.id))
	var twice: Array = f.moves.map(func(m) -> String: return String(m.id)).filter(func(id: String) -> bool: return f.moves.filter(func(m) -> bool: return String(m.id) == id).size() > 1)
	_check("the fall: it's the same boss, with every move of the hall's", f.phase == 2 and lacks.is_empty() and twice.is_empty() and here[&"rush"] != f.def.moves.filter(func(m) -> bool: return m.id == &"rush")[0], [f.phase, lacks, twice])
	# you dash, jump or slide: it has the move for that, from its wall, and each gets you if you just go on
	var answered := {}
	var by_floor := []   # (is there floor ahead of your slide, and what it answered)
	var runway := _longest_floor(player, fl)   # (a slide needs floor ahead: the blade comes up out of it)
	f.def.answer_chance = 1.0
	for how: String in ["nothing", "dash", "jump", "slide", "slide off"]:
		f.brain_on = true   # (back up on its wall, by itself)
		player.invulnerable = true
		await _until(func() -> bool: return f._mover.on and f.move == null and not f.leaping() and not f.is_down(), 60 * 12)
		f.brain_on = false
		_clear("kit_shots")
		_clear("volleys")
		_put(player, runway if how == "slide" else fl.top_of(highs[0]) + Vector3.UP * 0.1)
		player.velocity = Vector3.ZERO
		await _way_open(f, player)
		_aim_at(player, fl.global_position + Vector3.UP * 1.5)
		for i in 20:
			f._answer()
			await physics_frame
		player.health = player.max_health
		player.invulnerable = false
		var got = null
		var from_wall := false
		if how != "nothing":
			if how == "slide":   # (slowly: it stays on its piece; the other one goes off it)
				player.velocity = Vector3(SLOW_SLIDE, 0, 0)
				Input.action_press("slide")
				for i in 3:
					await physics_frame
			else:
				await _do_dodge(player, how.get_slice(" ", 0))
			if how == "slide off":   # (not so fast that it's the far wall you slide into)
				player.velocity = Vector3(16, 0, 0)
		for i in 60 * 2:
			if got == null:
				var stab = f._by_id[&"floor"]
				var floor_there: bool = load("res://scripts/kit/floor_stab.gd").has_floor(stab.stabs[0], player, f._seconds(stab, 0.0, f.acts_at(&"floor")))
				got = f._answer()
				if got != null:
					from_wall = f._mover.on
					if got.answers == "slide":
						by_floor.append([floor_there, String(got.id)])
					f.start_move(got)
			await physics_frame
		Input.action_release("slide")
		answered[how] = [String(got.id) if got != null else "", from_wall, snappedf(player.max_health - player.health, 0.1)]
		player.invulnerable = true
		f.break_off()
		f.brain_on = true
		await _hitstop_over()
	f.def.answer_chance = answers_at
	_check("the fall: you dash, jump or slide and it answers from its wall with the move for that; just go on and it gets you",
		answered["nothing"][0] == "" and answered["dash"][0] == "dash_leap" and answered["jump"][0] == "landing_leap" and by_floor.size() == 2 and by_floor.all(func(s: Array) -> bool: return s[1] == ("floor" if s[0] else "slide_leap"))
		and ["dash", "jump", "slide", "slide off"].filter(func(h: String) -> bool: return answered[h][1]).size() >= 3
		and ["dash", "jump", "slide", "slide off"].filter(func(h: String) -> bool: return answered[h][2] >= 20.0).size() >= 3, [answered, by_floor])
	# the side you always dash to: one more cut waits there
	var sent := {}
	f.brain_on = false
	for times: int in [2, 3]:
		await _until(func() -> bool: return f._mover.on and f.move == null and not f.leaping() and not f.is_down(), 60 * 6)
		_clear("kit_shots")
		_clear("volleys")
		_put(player, fl.top_of(highs[0]) + Vector3.UP * 0.1)
		f.habits._dashes.clear()
		for i in times:
			f.habits.dashed(8.0, 8.0, 0.15)
		var saw := {}
		var aside := 0
		f.force_move(&"flurry")
		for i in 60 * 4:
			await physics_frame
			for s in get_nodes_in_group("kit_shots"):
				if s.shooter == f and not saw.has(s.get_instance_id()):
					saw[s.get_instance_id()] = true
					aside += int(s.aside and not s.parryable())
			if f.move == null:
				break
		sent[times] = [saw.size(), aside]
	f.habits._dashes.clear()
	_check("the fall: it has seen you dash to one side three times: its run of cuts has one more, red, for where you always dash; after two it hasn't", sent[2] == [5, 0] and sent[3] == [6, 1], sent)
	# it slips aside along the wall
	await _until(func() -> bool: return f._mover.on and f.move == null, 60 * 4)
	_clear("kit_shots")
	_clear("volleys")
	f.force_move(&"slip")
	var slid := 0.0
	var held := true
	for i in 18:
		var at_: Vector3 = f.global_position
		await physics_frame
		slid = maxf(slid, at_.distance_to(f.global_position) * 60.0)
		held = held and f._mover.on
	_check("the fall: it slips aside along its wall, and stays on it", held and slid > 22.0, [held, slid])
	# knocked off its piece
	f.break_off()
	f.brain_on = true
	_put(f, Vector3(fl.global_position.x, fl.heights().x - 12.0, fl.global_position.z))
	var back := await _until(func() -> bool: return f._mover.on and f.global_position.y > fl.heights().x, 60 * 6)
	_check("the fall: if it ever falls, it gets back onto the wall", back, f.global_position)
	# its settings, and the next try
	var lab = root.get_node("Lab")
	var page: String = f.def.title + ": fall"
	var homes := [lab.path_of(page, "fall_speed"), lab.path_of(f.def.title + ": hall", "cuts_kept")]
	lab.set_value(page, "fall_speed", 30.0)
	lab.set_value(page, "pieces", 4)
	var now_fast: float = fl._wall.speed
	ar._on_player_died()
	await _frames(5)
	ar.retry()
	await _frames(10)
	ar = run.fight
	fl = _fall_of(ar)
	var still := [fl._wall.speed, fl.slabs.size() <= 4, ar.place, ar.all_fighters()[0].phase]
	lab.set_value(page, "fall_speed", null)
	lab.set_value(page, "pieces", null)
	_check("the fall: its page is in the Lab, the hall's too, and keeps its numbers on the next try, which starts here again", not homes.has("") and now_fast == 30.0 and still == [30.0, true, 2, 2] and fl.fall_speed != 30.0, [homes, now_fast, still, fl.fall_speed])
	ar.all_fighters()[0].brain_on = false
	player = get_first_node_in_group("player")
	player.invulnerable = false
	await _switch_mode(1, 8)
	player = get_first_node_in_group("player")
	_check("the fall: anywhere else, falling out of the world is still the end", player.kill_plane_y > -1000.0, player.kill_plane_y)


# It only runs round its wall until a leap at you has its way open.
func _way_open(f, player) -> void:
	for id in f.move_names():
		f.blocked[id] = true
	f.brain_on = true
	if not f._mover.on:   # (but up there first)
		f.force_move(&"away")
	await _until(func() -> bool: return f._mover.on and f.move == null and load("res://scripts/kit/fighter_leaps.gd").air_clear(f, player.global_position) and absf(f.global_position.y - player.global_position.y) < 12.0, 60 * 12)
	f.brain_on = false
	f.blocked.clear()


# You hang far under the pieces: it's down there with you, fights you there, and opened there it hangs in the air near you, not up on a piece.
func _fall_below(ar, f, player, fl) -> void:
	var deep: Vector3 = fl.global_position + Vector3(6, fl.heights().x - fl.global_position.y - fl.caught_under - fl.caught_over, 0)
	_put(player, deep)
	player.velocity = Vector3.ZERO
	f.rng.seed = 3
	f.brain_on = true
	f.notice()
	var did := {}
	var count := func(id) -> void: did[id] = did.get(id, 0) + 1
	f.move_started.connect(count)
	var near := 0
	var hurt := {}
	player.invulnerable = false
	var most: float = player.max_health
	player.max_health = 1000.0   # (two can land at once)
	player.health = player.max_health
	for i in 60 * 20:
		await physics_frame
		near += int(absf(f.global_position.y - player.global_position.y) < 14.0)
		if player.health < player.max_health:
			hurt[player.last_hurt_source] = hurt.get(player.last_hurt_source, 0) + 1
			player.health = player.max_health
	player.invulnerable = true
	player.max_health = most
	player.health = most
	f.move_started.disconnect(count)
	var deepest: float = fl.heights().x - player.global_position.y
	_check("the fall: hang far under the pieces and it fights you down there", deepest > fl.caught_under and near > 60 * 20 * 0.9 and did.values().reduce(func(a, b): return a + b, 0) >= 6 and hurt.size() >= 2, [deepest, near / 1200.0, did, hurt])
	f.brain_on = false
	f.break_off()
	_clear("kit_shots")
	_clear("volleys")
	await _until(func() -> bool: return f._mover.on and not f.leaping() and not f.is_down(), 60 * 6)
	await _frames(30)
	_put(player, Vector3(player.global_position.x, deep.y, player.global_position.z))
	_put(f, Vector3(f.global_position.x * 0.8, deep.y + 5.0, f.global_position.z * 0.8))   # (in the air next to its wall)
	f.knock_down(1.9)
	var far := INF
	for i in 60:
		await physics_frame
		far = minf(far, absf(f.global_position.y - player.global_position.y))
	_check("the fall: opened down there it hangs in the air, at your height", f.is_down() and not f._mover.on and far < 3.0 and f.global_position.y < fl.heights().x, [f.is_down(), f._mover.on, far, f.global_position, player.global_position])
	f.brain_on = true
	var back: bool = await _until(func() -> bool: return f._mover.on and not f.is_down(), 60 * 6)
	_check("the fall: ...and then it's back on its wall, still down there with you", back and absf(f.global_position.y - player.global_position.y) < 14.0, [back, f.global_position, player.global_position])
	# down on the lowest piece with you on the highest: it doesn't stay there
	var by_height := range(fl.slabs.size())
	by_height.sort_custom(func(a: int, b: int) -> bool: return fl.top_of(a).y > fl.top_of(b).y)
	var slow := 0.0
	for k in [1, 2, 3]:
		f.brain_on = false
		f.break_off()
		await _until(func() -> bool: return f._mover.on and not f.leaping(), 120)
		_put(player, fl.top_of(by_height[0]) + Vector3.UP * 0.1)
		_put(f, fl.top_of(by_height[-k]) + Vector3.UP * 0.1)
		f.velocity = Vector3.ZERO
		await _frames(20)
		var lies: bool = f.is_on_floor() and not f._mover.on
		f.brain_on = true
		f.notice()
		var i := 0
		while i < 60 * 8 and not (f._mover.on and f.global_position.y > player.global_position.y):
			i += 1
			await physics_frame
		slow = maxf(slow, i / 60.0 if lies else INF)
	_check("the fall: left far under you on a piece it's back up at your height soon", slow < 6.0, slow)
	f.brain_on = false
	f.break_off()
	_clear("kit_shots")
	_clear("volleys")


# Wherever you stand it gets to where it has a free way to you, also round something put right between you, and no cut of a row flies into it.
func _fall_sees_you(f, player, fl) -> void:
	for id in f.move_names():   # (it only runs)
		f.blocked[id] = true
	f.brain_on = true
	var cut: Resource = load("res://resources/kit/volleys/fall_cut.tres").duplicate()
	cut.aim = 1
	cut.aim_up = 1.2
	cut.repeats = 4
	cut.every = 0.3
	var open := 0
	var ticks := 0
	var longest := 0
	var closed := 0
	for i in fl.slabs.size():
		_put(player, fl.top_of(i) + Vector3.UP * 0.1)
		player.velocity = Vector3.ZERO
		await _until(func() -> bool: return f._mover.on and not f.leaping() and absf(f.global_position.y - player.global_position.y) < 18.0, 60 * 5)
		await _frames(45)
		closed = 0
		for k in 90:
			await physics_frame
			ticks += 1
			var free: bool = f.clear_shot(cut, f._chest())
			open += int(free)
			closed = 0 if free else closed + 1
			longest = maxi(longest, closed)
	_check("the fall: on any piece it runs where it has a free way to you", open > ticks * 0.85 and longest < 60, [open, ticks, longest])
	# a slab right between you two as a row begins
	var box := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(7, 7, 0.5)
	box.add_child(shape)
	box.collision_layer = 1
	var sent := 0
	var into := 0
	var was_shut := 0
	for i in 4:
		_put(player, fl.top_of(i) + Vector3.UP * 0.1)
		player.velocity = Vector3.ZERO
		await _until(func() -> bool: return f._mover.on and not f.leaping() and f.clear_shot(cut, f._chest()) and absf(f.global_position.y - player.global_position.y) < 14.0, 60 * 5)
		player.get_parent().add_child(box)
		var you: Vector3 = player.global_position + Vector3.UP * 1.2
		box.look_at_from_position(you + (f._chest() - you).normalized() * 6.0, you)
		await physics_frame
		await physics_frame
		was_shut += int(not f.clear_shot(cut, f._chest()))
		_clear("kit_shots")
		_volley().start(cut, f, f, player, null, f._chest(), Vector3.FORWARD, player.get_parent())
		var flying := {}   # (each: where it was last, and how far from you)
		for k in 60 * 5:
			await physics_frame
			var now := {}
			for s in get_nodes_in_group("kit_shots"):
				if not s._ended:
					now[s.get_instance_id()] = [s.global_position, s.velocity]
			for id in now:
				sent += int(not flying.has(id))
			for id in flying:
				var to_you: Vector3 = player.global_position + Vector3.UP * 1.2 - flying[id][0]
				into += int(not now.has(id) and to_you.length() > 3.0 and to_you.dot(flying[id][1]) > 0.0)
			flying = now
		player.get_parent().remove_child(box)
		_clear("kit_shots")
	box.queue_free()
	f.blocked.clear()
	f.brain_on = false
	_check("the fall: something right between you: it holds the row till it's round it, and no cut goes into it", was_shut >= 3 and sent >= 10 and into == 0, [was_shut, sent, into])


const SLOW_SLIDE := 6.0

# Where the pieces have the most floor in a row to your right (+X), a little in from its edge.
func _longest_floor(player, fl) -> Vector3:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var best := 0.0
	var out: Vector3 = fl.top_of(0)
	for i in fl.slabs.size():
		for z in [-2.0, -1.0, 0.0, 1.0, 2.0]:
			var from := INF
			for s in 60:
				var p: Vector3 = fl.top_of(i) + Vector3(s * 0.5 - 15.0, 1.0, z)
				if space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 2.0, 1, [player.get_rid()])).is_empty():
					from = INF
					continue
				from = minf(from, p.x)
				if p.x - from > best:
					best = p.x - from
					out = Vector3(from + 0.7, fl.top_of(i).y + 0.1, p.z)
	return out
