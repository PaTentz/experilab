extends "res://tests/helpers/fight_suite.gd"
## Many fighters (docs/history/fix_first_2026-12-14.md, part 1): the one list (Fighters), the Lab taking
## a new one of a kind into its tabs without rebuilding them, attack tickets, the pack, the
## spread, the fight's music and clearing, awake levels, giving up, the movers.

var FS   # (Fighters, loaded by path when the section runs: the kit names autoloads)


func sections() -> Array:
	return [
		section("crowd", "Many enemies at once: the one list, taking turns to attack, the pack, giving up", func() -> void: await _crowd_checks(_p())).on_main(),
	]


func _crowd_checks(player) -> void:
	FS = load("res://scripts/enemies/fighter/fighters.gd")
	var lab = root.get_node("Lab")
	var keep := [player.invulnerable, FS.attack_tickets, FS.pack_range, FS.shooters]
	player.invulnerable = true
	FS.attack_tickets = 3
	FS.pack_range = 12.0
	var def = load("res://resources/enemies/test_dummy/test_dummy.tres").duplicate()
	def.tier = 0
	def.title = "Crowd Dummy"
	def.set("phases", def.phases.filter(func(_p) -> bool: return false))   # (no phases: a fresh empty list of the same type; the shared file keeps its own)
	var home: Vector3 = player.global_position

	# The list: they join as they come, leave as they go, near() finds them; its events say so.
	var joined := [0]
	var left := [0]
	var on_join := func(f) -> void: if f.def == def: joined[0] += 1   # (only its own: another section's may come or go meanwhile)
	var on_left := func(f) -> void: if f.def == def: left[0] += 1
	FS.events.joined.connect(on_join)
	FS.events.left.connect(on_left)
	var rebuilds0: int = lab.enemy_tabs.rebuilds
	var fs: Array = await _crowd(5, home + Vector3(0, 0, -30), 4.0, def)
	await _frames(2)
	var listed: int = FS.all().filter(func(f) -> bool: return fs.has(f)).size()
	var found: int = FS.near(home + Vector3(0, 0, -30), 5.0).size()
	var rebuilds: int = lab.enemy_tabs.rebuilds - rebuilds0   # (a new kind only adds its own tabs: the others' are never built again in a fight)
	lab.set_value("Crowd Dummy", "size", 1.5)   # (the Lab's number for its kind reaches a newcomer too)
	var extra: Array = await _crowd(1, home + Vector3(0, 0, -36), 0.0, def)
	await _frames(2)
	var rebuilds_after: int = lab.enemy_tabs.rebuilds - rebuilds0
	var lab_on_new: float = extra[0].size
	lab.set_value("Crowd Dummy", "size", null)
	var back_own: float = extra[0].size
	var extra_id: int = extra[0].get_instance_id()
	await _crowd_free(extra)
	var stale: bool = FS.all().any(func(f) -> bool: return not is_instance_valid(f) or f.get_instance_id() == extra_id)   # (freed: off the list)
	var gone: int = FS.all().filter(func(f) -> bool: return f.def == def).size()
	FS.events.joined.disconnect(on_join)
	FS.events.left.disconnect(on_left)
	_check_all("crowd: every fighter is on one list as it comes (5 + 1 joined), near() finds them, it leaves the list when freed; a new one of a kind joins the Lab's tabs without rebuilding them (none for a new kind either) and gets the Lab's numbers (size 1.5, then back to its own 1)",
		{"five are listed": listed == 5, "near() finds five": found == 5, "six joined": joined[0] == 6, "one left": left[0] == 1, "five are listed after it": gone == 5,
			"the freed one isn't": not stale, "no tabs rebuilt": rebuilds == 0 and rebuilds_after == 0, "the new one has the Lab's number": is_equal_approx(lab_on_new, 1.5), "and then its own": is_equal_approx(back_own, 1.0)},
		{"listed": listed, "found": found, "joined": joined[0], "left": left[0], "after": gone, "rebuilds": [rebuilds, rebuilds_after], "size": [lab_on_new, back_own]})

	# Tickets, by hand: 3 may attack at once, the 4th waits until one is done; a boss (cost 0)
	# never waits; one alone may always attack, whatever its cost.
	var attack = null
	for m in def.moves:
		if m != null and m.is_attack():
			attack = m
			break
	for f in fs:
		f.target = player
	var hold := func(f) -> void:
		f.situation = &"move"
		f.move = attack
	var t: Array = []
	for i in 4:
		var ok: bool = FS.take_ticket(fs[i])
		if ok:
			hold.call(fs[i])
		t.append(ok)
	var taken: int = FS.tickets_taken(player)
	fs[0].situation = &"fight"   # (its attack is over)
	fs[0].move = null
	FS.release(fs[0])
	var fourth_now: bool = FS.take_ticket(fs[3])
	for f in fs:
		FS.release(f)
		f.situation = &"idle"
		f.move = null
	var boss_def = def.duplicate()
	boss_def.attack_cost = 0
	fs[4].def = boss_def
	for i in 3:
		FS.take_ticket(fs[i])
		hold.call(fs[i])
	var boss_may: bool = FS.take_ticket(fs[4])
	for f in fs:
		FS.release(f)
		f.situation = &"idle"
		f.move = null
	fs[4].def = def
	var big_def = def.duplicate()
	big_def.attack_cost = 5
	fs[3].def = big_def
	var big_alone: bool = FS.take_ticket(fs[3])
	FS.release(fs[3])
	fs[3].def = def
	_check("crowd tickets: three take a ticket, the fourth waits; one done, the fourth may; a boss (cost 0) attacks whatever the others do; a big one (cost 5) alone may attack",
		t == [true, true, true, false] and taken == 3 and fourth_now and boss_may and big_alone,
		[t, taken, fourth_now, boss_may, big_alone])

	# Live: 5 brains round you never hold more than 3 tickets; some wait their turn, further out.
	for i in fs.size():
		var a := TAU * float(i) / float(fs.size())
		fs[i].place_at(home + Vector3(cos(a), 0.0, sin(a)) * 3.0)
		fs[i].brain_on = true
		fs[i].notice()
	var most := 0
	var waited := false
	var attacked := 0
	for i in 240:
		await physics_frame
		most = maxi(most, FS.tickets_taken(player))
		for f in fs:
			waited = waited or f._waiting
			if f.move != null and f.move.is_attack():
				attacked += 1
	for f in fs:
		f.brain_on = false
		f.cancel_move()
	_check("crowd live: five dummies round you attack (%d frames of attacks) but never more than 3 tickets at once (most: %d), and some wait their turn" % [attacked, most],
		most <= 3 and most >= 2 and waited and attacked > 0, [most, waited, attacked])
	await _crowd_free(fs)

	# Live: 6 that only shoot and 4 up close together (the user, 2026-12-23: shooting has its own limit). Up close stays at 3 while up to 4 shoot;
	# with 1 it's one at a time; and the others up close never keep a shooter waiting.
	var gun_def = load("res://resources/enemies/gunner_dummy/gunner_dummy.tres").duplicate()
	gun_def.tier = 0
	gun_def.title = "Crowd Gunner"
	gun_def.set("phases", gun_def.phases.filter(func(_p) -> bool: return false))
	gun_def.moves = gun_def.moves.filter(func(m) -> bool: return m.id in [&"aimed", &"fan3"])
	gun_def.rest_min = 0.1
	gun_def.rest_max = 0.3
	for m in gun_def.moves.size():
		gun_def.moves[m] = gun_def.moves[m].duplicate()
		gun_def.moves[m].cooldown = 0.0
		gun_def.moves[m].needs_sight = false
	var seen := {}   # how many may shoot -> [the most that shot at once, the most up close, the most of both together]
	for may: int in [4, 1]:
		FS.shooters = may
		var near_ones: Array = await _crowd(4, home, 3.0, def)
		var far_ones: Array = []
		for i in 6:
			var g = load("res://scenes/enemies/gunner_dummy.tscn").instantiate()
			g.def = gun_def
			g.brain_on = false
			root.add_child(g)
			g.global_position = home + Vector3(cos(i * 1.05), 0.0, sin(i * 1.05)) * 11.0
			far_ones.append(g)
		await _frames(2)
		for f in near_ones + far_ones:
			f.brain_on = true
			f.notice()
		var top := [0, 0, 0]
		for i in 300:
			await physics_frame
			var shoot: int = far_ones.filter(func(f) -> bool: return f.situation == &"move" and f.move != null and f.move.only_shoots()).size()
			var close: int = FS.tickets_taken(player)
			top = [maxi(top[0], shoot), maxi(top[1], close), maxi(top[2], shoot + close)]
			if shoot != FS.tickets_taken(player, true):
				top[0] = 99   # (the count and what they do are two things)
		seen[may] = top
		await _crowd_free(near_ones + far_ones)
	load("res://scripts/projectiles/volley.gd").clear_all(player.get_tree())
	_put(player, home)   # (they pushed the player aside)
	_check("crowd shooters: up to 4 shoot while others attack up close, together more than either may alone, and never more than 3 up close; with 1 they shoot one at a time",
		seen[4][0] == 4 and seen[4][1] in [2, 3] and seen[4][2] > 4 and seen[1][0] == 1 and seen[1][1] in [2, 3], seen)

	# The last of its kind gone, then another one: nothing is built anew while the Lab is closed (it stopped the game for 30 to 45 ms),
	# and the newcomer has the Lab's numbers. Opened, the Lab shows what's there now.
	var built0: int = lab.enemy_tabs.rebuilds
	lab.set_value("Crowd Dummy", "size", null)
	var none_left: bool = not lab.has_section("Crowd Dummy")
	lab._overrides["Crowd Dummy"] = {"size": 1.5}
	var back: Array = await _crowd(1, home + Vector3(0, 0, -30), 0.0, def)
	await _frames(2)
	var back_time: float = back[0].size
	lab.set_value("Crowd Dummy", "size", null)
	var back_now: float = back[0].size
	var none_built: bool = lab.enemy_tabs.rebuilds == built0
	lab.open()
	var once: int = lab.enemy_tabs.rebuilds - built0
	var shown: bool = lab.has_section("Crowd Dummy") and lab.find_section("Crowd Dummy").objects == back and lab.has_section("Crowd Dummy: stats")
	lab.close()
	await _crowd_free(back)
	_check("crowd: the last of a kind goes and another comes: the Lab's tabs aren't built anew until it's opened, and the newcomer has its numbers",
		none_left and is_equal_approx(back_time, 1.5) and is_equal_approx(back_now, 1.0) and none_built and once == 1 and shown,
		[none_left, back_time, back_now, none_built, once, shown])
	await _hitstop_over()

	# The pack: one notices you, the idle ones within 12 m come too; one 20 m off doesn't.
	var far := home + Vector3(60, 0, 0)
	var pack: Array = await _crowd(4, far, 3.0, def)
	var loner: Array = await _crowd(1, far + Vector3(0, 0, 20), 0.0, def)
	for f in pack + loner:
		f.brain_on = true
	pack[0].notice()
	var came: int = pack.filter(func(f) -> bool: return f.situation != &"idle").size()
	var loner_idle: bool = loner[0].situation == &"idle"
	_check("crowd pack: one notices you, the 3 near it come too (4 in the fight); one 20 m away stays where it is",
		came == 4 and loner_idle, [came, loner_idle])
	await _crowd_free(pack + loner)

	# The spread: two put on the same spot, fighting, move apart (their def's spread).
	var walker = def.duplicate()   # (no moves: it only walks to you and keeps its place; attacks would lunge them together)
	walker.set("moves", def.moves.filter(func(_m) -> bool: return false))
	walker.spread = 3.0   # (wide: well past where bodies alone push each other)
	var pair: Array = await _crowd(2, home + Vector3(0, 0, -6), 0.05, walker)
	for f in pair:
		f.brain_on = true
		f.notice()
	var apart := 0.0
	for i in 240:
		await physics_frame
		apart = maxf(apart, (pair[0].global_position - pair[1].global_position).length())
	for f in pair:
		f.brain_on = false
	_check("crowd spread: two fighters put on one spot move apart (widest %.1f m, spread 3; without it ~1.7 m)" % apart, apart >= 2.5, apart)
	await _crowd_free(pair)
	await _hitstop_over()

	# Fight music follows the fighters: two with their own tracks, the stronger one's plays;
	# it dies, the other's takes over (not silence); both gone, the place's music is back.
	var music = root.get_node("Music")
	var calm = music.track
	var weak_def = def.duplicate()
	weak_def.music = AudioStreamWAV.new()
	var strong_def = def.duplicate()
	strong_def.music = AudioStreamWAV.new()
	strong_def.tier = 2
	var duo: Array = await _crowd(1, home + Vector3(0, 0, -40), 0.0, weak_def)
	duo.append_array(await _crowd(1, home + Vector3(4, 0, -40), 0.0, strong_def))
	duo[0].notice()
	var weak_plays: bool = music.track == weak_def.music
	duo[1].notice()
	var strong_wins: bool = music.track == strong_def.music
	duo[1].health.take_damage(99999.0, duo[1].global_position, false)
	var weak_back: bool = music.track == weak_def.music
	duo[0].health.take_damage(99999.0, duo[0].global_position, false)
	var calm_back: bool = music.track == calm
	await _crowd_free(duo)
	await _hitstop_over()
	var leaver: Array = await _crowd(1, home + Vector3(0, 0, -40), 0.0, weak_def)
	leaver[0].notice()
	var leaver_plays: bool = music.track == weak_def.music
	await _crowd_free(leaver)   # (taken away mid-fight: an arena left, a group cleared)
	var calm_after_leave: bool = music.track == calm
	_check("crowd music: one fighter's track plays; a stronger one's wins; it dies and the other's takes over; both dead, the place's music is back; one taken away mid-fight gives it back too",
		weak_plays and strong_wins and weak_back and calm_back and leaver_plays and calm_after_leave,
		[weak_plays, strong_wins, weak_back, calm_back, leaver_plays, calm_after_leave])

	# A fight's end clears what its own fighters made and an enemy's whose maker is gone, not
	# another fight's.
	var VO = load("res://scripts/projectiles/volley.gd")
	var two: Array = await _crowd(2, home + Vector3(0, 0, -50), 3.0, def)
	var gone_one: Array = await _crowd(1, home + Vector3(0, 0, -56), 0.0, def)
	var mine := Node3D.new()
	var theirs := Node3D.new()
	var orphan := Node3D.new()
	for pr in [[mine, two[0]], [theirs, two[1]], [orphan, gone_one[0]]]:
		pr[0].add_to_group("volley_marks")
		pr[0].set_meta(&"from", pr[1])
		root.add_child(pr[0])
	gone_one[0].free()
	VO.clear_all(tree, [two[0]])
	var cleared := [mine.is_queued_for_deletion(), theirs.is_queued_for_deletion(), orphan.is_queued_for_deletion()]
	theirs.queue_free()
	await _crowd_free(two)
	_check("crowd clear: a fight's end clears its own fighters' marks and those of an enemy that's gone, not another fight's",
		cleared == [true, false, true], cleared)

	# Awake levels: one 80 m off sleeps (its cooldowns stand still), one 45 m off dozes (they
	# run, in steps), one 10 m off is fully awake; the sleeper brought near wakes and notices.
	var far_floor := _test_box(home + Vector3(0, -0.5, -80), Vector3(12, 1, 12))
	var mid_floor := _test_box(home + Vector3(0, -0.5, -45), Vector3(12, 1, 12))
	var sleeper: Array = await _crowd(1, home + Vector3(0, 0.1, -80), 0.0, def)
	var dozer: Array = await _crowd(1, home + Vector3(0, 0.1, -45), 0.0, def)
	var near_one: Array = await _crowd(1, home + Vector3(0, 0.1, -10), 0.0, def)
	for f in sleeper + dozer + near_one:
		f.brain_on = true
		f.def.sight_range = 30.0
	await _frames(90)   # (settled on their floors, each has looked at least once)
	for f in sleeper + dozer + near_one:
		f.cooling[&"probe"] = 5.0
	var steps := {}   # (how many different values the dozer's cooldown took: in steps, not every frame)
	for i in 60:
		await physics_frame
		steps[snappedf(dozer[0].cooling[&"probe"], 0.001)] = true
	var levels := [sleeper[0].awake, dozer[0].awake, near_one[0].awake]
	var slept: float = sleeper[0].cooling[&"probe"]
	var dozed: float = dozer[0].cooling[&"probe"]
	var full: float = near_one[0].cooling[&"probe"]
	sleeper[0].place_at(home + Vector3(0, 0.1, -3))   # (brought within its hearing)
	var woke := false
	for i in 80:
		await physics_frame
		if sleeper[0].fighting():
			woke = true
			break
	_check("crowd awake: 80 m off it sleeps (nothing runs: %.2f s left of 5), 45 m off it dozes (runs in %d steps a second: %.2f left), 10 m off it's fully awake (%.2f left); brought near, the sleeper wakes and fights within ~1 s" % [slept, steps.size(), dozed, full],
		levels == [0, 1, 2] and is_equal_approx(slept, 5.0) and dozed < 4.2 and dozed > 3.7 and steps.size() <= 8 and full < 4.1 and woke,
		[levels, slept, dozed, steps.size(), full, woke])
	await _crowd_free(sleeper + dozer + near_one)
	far_floor.queue_free()
	mid_floor.queue_free()
	await _hitstop_over()

	# A condition stops one that never saw you (frozen in place): when it lets go, it stands
	# again; it doesn't start a fight it never began.
	var short_sight = def.duplicate()   # (20 m off, it can't see you, and it's well inside its give-up range)
	short_sight.sight_range = 8.0
	var calm_one: Array = await _crowd(1, home + Vector3(0, 0.1, -20), 0.0, short_sight)
	calm_one[0].brain_on = true
	calm_one[0].condition_hold()
	var was_held: bool = calm_one[0].situation == &"held"
	await _frames(3)
	var idle_again: bool = calm_one[0].situation == &"idle"
	_check("crowd held: a condition holds one that never saw you; let go, it stands idle again, not fighting",
		was_held and idle_again, [was_held, calm_one[0].situation])
	await _crowd_free(calm_one)

	# Giving up: it chases you; you get further than its give_up_range from its home and it walks
	# back (its music stops) and stands there; it won't take you on again from there while you're
	# that far; a hit on the way home starts the fight again. In an arena it never gives up.
	var leash_def = weak_def.duplicate()
	leash_def.give_up_range = 10.0
	leash_def.set("moves", def.moves.filter(func(_m) -> bool: return false))   # (it only walks)
	var runner: Array = await _crowd(1, home + Vector3(0, 0.1, -6), 0.0, leash_def)
	var r = runner[0]
	var r_home: Vector3 = r.home
	r.brain_on = true
	r.notice()
	var gave := [0]
	r.gave_up.connect(func() -> void: gave[0] += 1)
	await _frames(30)
	var chased: bool = r.fighting() and r.global_position.distance_to(r_home) > 0.5
	_put(player, home + Vector3(0, 0, 12))   # (18 m from its home)
	await _frames(3)
	var walking: bool = gave[0] == 1 and r.situation == &"home" and not r.fighting() and music.track == calm
	for i in 300:
		await physics_frame
		if r.situation == &"idle":
			break
	var back_home: bool = r.situation == &"idle" and r.global_position.distance_to(r_home) < 1.2
	await _frames(30)
	var stays: bool = r.situation == &"idle" and gave[0] == 1   # (not taking you on and giving up over and over)
	_put(player, home)
	r.notice()   # (a hit on the way does this)
	await _frames(5)
	var fights_again: bool = r.fighting()
	var arena_kept := false
	if true:   # in an arena it never gives up
		r.arena = load("res://scripts/enemies/arena/fight_arena.gd").new()
		_put(player, home + Vector3(0, 0, 12))
		await _frames(5)
		arena_kept = r.fighting()
		r.arena.free()
		r.arena = null
	_put(player, home)
	_check("crowd give up: it chases you; you get 18 m from its home (give up at 10): it walks back (music stops), stands there and leaves you be at that distance; a hit starts it again; in an arena it never gives up",
		chased and walking and back_home and stays and fights_again and arena_kept,
		[chased, walking, back_home, stays, fights_again, arena_kept])
	await _crowd_free(runner)
	await _hitstop_over()

	# Movers: one with no mover is rooted (it falls, it turns, it never walks); a flyer comes at
	# you at its height, no gravity, and flying doesn't count as "in the air" (rip x2), its
	# distance counts height.
	var walker2 = def.duplicate()
	walker2.set("moves", def.moves.filter(func(_m) -> bool: return false))
	var rooted: Array = await _crowd(1, home + Vector3(0, 2.0, -8), 0.0, walker2, "none")
	var fly = load("res://scripts/enemies/movers/fly_mover.gd").new()
	fly.height = 3.0
	fly.bob = 0.0
	var flyer: Array = await _crowd(1, home + Vector3(6, 0.1, -14), 0.0, walker2, fly)
	var r0: Vector3 = rooted[0].global_position
	for f in rooted + flyer:
		f.brain_on = true
		f.notice()
	await _frames(240)
	var rf = rooted[0]
	var ff = flyer[0]
	var rooted_ok: bool = rf.get_node("Mover").get_script() == load("res://scripts/enemies/movers/mover.gd") \
		and Vector2(rf.global_position.x - r0.x, rf.global_position.z - r0.z).length() < 0.1 \
		and rf.is_on_floor() and rf.global_position.y < r0.y - 1.0
	var fly_h: float = ff.global_position.y - player.global_position.y
	var fly_flat: float = Vector2(ff.global_position.x - player.global_position.x, ff.global_position.z - player.global_position.z).length()
	var fly_dist: float = ff.distance()
	var fly_ok: bool = absf(fly_h - 3.0) < 0.6 and fly_flat < 6.0 and not ff.in_air() \
		and is_equal_approx(fly_dist, ff.global_position.distance_to(player.global_position))
	_check("crowd movers: no mover = rooted (fell %.1f m, stayed put, on the floor); a flyer comes at you %.1f m up (3), %.1f m off flat, not 'in the air' for flying, its distance counts height (%.1f)" % [r0.y - rf.global_position.y, fly_h, fly_flat, fly_dist],
		rooted_ok and fly_ok, [rooted_ok, fly_h, fly_flat, ff.in_air(), fly_dist])
	# Launched ends on landing: the grounded one is up for a while; the flyer is back in its
	# hover (counts as landed) almost at once.
	var launched = load("res://resources/conditions/launched.tres")
	for f in rooted + flyer:
		f.conditions.apply(launched)
	await _frames(24)   # (0.4 s)
	var ground_up: bool = rf.conditions.has(launched)
	var flyer_down: bool = not ff.conditions.has(launched)
	_check("crowd movers launched: 0.4 s after a launch the grounded one is still up, the flyer is back in its hover (its mover says it's landed)",
		ground_up and flyer_down, [ground_up, flyer_down])
	await _crowd_free(rooted + flyer)

	await _group_checks(player, def, home)
	await _fix_checks(player, def, home)

	player.invulnerable = keep[0]
	FS.attack_tickets = keep[1]
	FS.shooters = keep[3]
	FS.pack_range = keep[2]
	_put(player, home)


func _group_checks(player, def, home: Vector3) -> void:
	var walker = def.duplicate()   # (no moves: nobody lunges about during the checks)
	walker.set("moves", def.moves.filter(func(_m) -> bool: return false))
	walker.give_up_range = 0.0

	# START: it brings 3 in when the level starts (you're 40 m off), in a ring round it, each one's
	# home its own spot, children of the group, on the one fighter list.
	var g1 = _group(home + Vector3(0, 0, -40), walker, func(g) -> void: g.pack[0].count = 3)
	var came := [0]
	g1.spawned.connect(func(fs: Array) -> void: came[0] = fs.size())
	await _frames(30)
	var ring_ok: bool = g1.fighters.size() == 3 and g1.fighters.all(func(f) -> bool:
		return f.get_parent() == g1 and absf(Vector2(f.home.x - g1.global_position.x, f.home.z - g1.global_position.z).length() - 3.0) < 0.05 \
			and FS.all().has(f))
	_check("crowd group start: a group brings its 3 in as the level starts, round it (ring 3 m), each one's home its spot, on the fighter list",
		came[0] == 3 and ring_ok, [came[0], ring_ok])

	# Its encounter: its music while they fight (over theirs), cleared when the last one dies:
	# their marks go, 'cleared' once, and with no respawn time it never comes back.
	var music = root.get_node("Music")
	var calm = music.track
	g1.music = AudioStreamWAV.new()
	for f in g1.fighters:
		f.group_music = g1.music
	g1.fighters[0].notice()
	var group_plays: bool = music.track == g1.music
	var mark := Node3D.new()
	mark.add_to_group("volley_marks")
	mark.set_meta(&"from", g1.fighters[1])
	root.add_child(mark)
	var cleared := [0]
	g1.cleared.connect(func() -> void: cleared[0] += 1)
	_group_kill(g1)
	var mark_gone: bool = mark.is_queued_for_deletion()
	var calm_back: bool = music.track == calm
	await _frames(60)
	_check("crowd group encounter: its music plays while they fight; the last death clears their marks, says 'cleared' once, gives the music back; no respawn time = gone for good",
		group_plays and mark_gone and cleared[0] == 1 and calm_back and g1.waves == 1 and g1.alive() == 0,
		[group_plays, mark_gone, cleared[0], calm_back, g1.waves, g1.alive()])
	if is_instance_valid(mark):
		mark.queue_free()

	# NEAR, with spots: nothing while you're 30 m off; within 20 m they come (the first time even
	# right by it: an ambush), standing on its spots in order, round again (3 on 2 spots).
	var g2 = _group(home + Vector3(0, 0, -30), walker, func(g) -> void:
		g.trigger = 1   # NEAR
		g.trigger_range = 20.0
		g.respawn_after = 0.5
		for p in [Vector3(-2, 0, 0), Vector3(2, 0, 0)]:
			var s = load("res://scenes/level_kit/enemies/enemy_spot.tscn").instantiate()
			s.position = p
			g.add_child(s))
	await _frames(40)
	var none_far: bool = g2.waves == 0
	_put(player, home + Vector3(0, 0, -21))   # (9 m from it: inside its unseen range, the first time doesn't care)
	await _frames(30)
	var spots: Array = g2.get_children().filter(func(c) -> bool: return c.has_method("as_point"))
	var on_spots: bool = g2.fighters.size() == 3 and g2.fighters[0].home.is_equal_approx(spots[0].global_position) \
		and g2.fighters[1].home.is_equal_approx(spots[1].global_position) and g2.fighters[2].home.is_equal_approx(spots[0].global_position)
	_check("crowd group near: nothing while you're 30 m off; 9 m off they come (an ambush), on its spots in order and round again",
		none_far and g2.waves == 1 and on_spots, [none_far, g2.waves, on_spots])

	# Respawn: cleared, 0.5 s later it may come back, but not while you stand by it; you walk off
	# (still in its trigger range, out of its unseen range) and they're back.
	_group_kill(g2)
	await _frames(60)
	var held_back: bool = g2.waves == 1
	_put(player, home + Vector3(0, 0, -12))   # (18 m: in range, unseen)
	await _frames(30)
	var back: bool = g2.waves == 2 and g2.alive() == 3
	_check("crowd group respawn: cleared, it comes back after its time, never while you stand by it; out of its way, they're back",
		held_back and back, [held_back, g2.waves, g2.alive()])

	# CALLED: never by itself; bring_in() brings them; while they live it won't double them.
	var g3 = _group(home + Vector3(0, 0, -50), walker, func(g) -> void:
		g.trigger = 2   # CALLED
		g.pack[0].count = 2)
	await _frames(40)
	var waits: bool = g3.waves == 0
	g3.bring_in()
	g3.bring_in()
	await _frames(3)
	_check("crowd group called: it waits to be called; called, its 2 come (called twice: still 2)",
		waits and g3.waves == 1 and g3.alive() == 2, [waits, g3.waves, g3.alive()])

	# A mixed pack: two of one kind and one of another, from one group, each with its own data.
	var other = walker.duplicate()
	other.title = "Other"
	var g4 = _group(home + Vector3(12, 0, -50), walker, func(g) -> void:
		g.trigger = 2   # CALLED
		g.pack[0].count = 2
		var e2 = load("res://scripts/levels/enemies/pack_entry.gd").new()
		e2.fighter = g.pack[0].fighter
		e2.def = other
		g.pack.append(e2))
	g4.bring_in()
	await _frames(3)
	var kinds: Array = g4.fighters.map(func(f) -> String: return f.def.title)
	_check("crowd group mixed: one group brings two kinds (2 + 1), each with its own data",
		g4.size() == 3 and kinds == [walker.title, walker.title, "Other"] and g4.alive() == 3, [kinds, g4.alive()])

	_put(player, home)
	for g in [g1, g2, g3, g4]:
		g.queue_free()
	await _frames(3)
	await _hitstop_over()


func _fix_checks(player, def, home: Vector3) -> void:
	var fx = root.get_node("Fx")
	var Feel = load("res://scripts/enemies/fighter/fighter_feel.gd")
	# Chilled (slower) it also flinches, recovers and leaps slower: they go by its pace, not its
	# phase speed alone.
	var two: Array = await _crowd(2, home + Vector3(0, 0.1, -30), 3.0, def)
	var cold = two[1]
	cold.conditions.apply(load("res://resources/conditions/chilled.tres"))
	await _frames(2)
	var pace: float = cold.pace()
	two[0].flinch()
	cold.flinch()
	var flinch_ratio: float = cold._flinch_left / two[0]._flinch_left
	var AS = load("res://scripts/enemies/arena/arena_spot.gd")
	var spots := []
	for f in two:
		var s = AS.new()
		root.add_child(s)
		s.global_position = f.global_position + Vector3(4, 0, 0)
		f.spot = s
		f.leap(1.0)
		spots.append(s)
	var leap_ratio: float = cold.flight.time / two[0].flight.time
	_check("crowd fixes pace: chilled (pace %.2f) it flinches and leaps slower: flinch x%.2f, leap x%.2f (1 / pace)" % [pace, flinch_ratio, leap_ratio],
		pace < 0.95 and absf(flinch_ratio - 1.0 / pace) < 0.02 and absf(leap_ratio - 1.0 / pace) < 0.02, [pace, flinch_ratio, leap_ratio])
	for s in spots:
		s.queue_free()

	# A crowd hitting you freezes the game once per gap, not on every hit.
	await _hitstop_over()
	Feel._you_stopped_at = -100.0
	var t0: float = fx.speed._frozen_until
	two[0].feel.hit_you(20.0)
	var first: float = fx.speed._frozen_until
	two[1].feel.hit_you(40.0)   # (a bigger one right after: would freeze longer)
	var second: float = fx.speed._frozen_until
	_check("crowd fixes hit-stop: one enemy's hit on you freezes the game; another's right after doesn't (the gap)",
		first > t0 and is_equal_approx(second, first), [first - t0, second - first])
	await _hitstop_over()

	# Its habits read its file's numbers (the Lab changes them live).
	var h = two[0].habits
	h._t.clear()
	h.watch(6.0, 0.0, 0.5)   # (6 m off: far by the default 4 m)
	var far_by_default: bool = h.current().has("far")
	var wide = def.duplicate()
	wide.close_within = 8.0
	h.def = wide
	h._t.clear()
	h.watch(6.0, 0.0, 0.5)
	var close_by_file: bool = h.current().has("close")
	h.def = def
	_check("crowd fixes habits: 6 m off is 'far' by the usual 4 m; with its file's close_within at 8 it's 'close'",
		far_by_default and close_by_file, [far_by_default, close_by_file])

	# A normal enemy on a boss's body dies plainly: no kill moment (that's for mini-bosses and bosses).
	two[0].feel.kill_moment = true   # (its body has the boss kill moment)
	var feel_kill: bool = two[0].feel.kill_moment
	two[0].health.take_damage(99999.0, two[0].global_position, false)
	await _frames(2)
	var no_moment: bool = not fx.kill_moment.active()
	_check("crowd fixes kill moment: a normal enemy whose body has the boss kill moment dies without it",
		feel_kill and no_moment, [feel_kill, no_moment])
	await _crowd_free(two)
	await _hitstop_over()
	# Move animations live in a body's own library file (resources/enemies/anims), so another enemy
	# on the same body shares its swipe instead of copying it.
	var libs := []
	for pair in [["res://scenes/enemies/test_dummy.tscn", "res://resources/enemies/anims/dummy_body.tres", &"swipe"],
			["res://scenes/enemies/gunner_dummy.tscn", "res://resources/enemies/anims/gunner_body.tres", &"RESET"]]:
		var n = load(pair[0]).instantiate()
		var lib = n.get_node("Moves").get_animation_library(&"")
		libs.append(lib != null and lib.resource_path == pair[1] and lib.has_animation(pair[2]))
		n.free()
	_check("crowd fixes animations: each kit body's moves come from its own library file, shared by any enemy on that body",
		libs == [true, true], libs)
