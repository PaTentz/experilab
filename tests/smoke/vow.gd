extends "res://tests/helpers/fight_suite.gd"
## THE VOW, phase 1 (docs/design/enemies_and_bosses_talk.md, docs/bosses.md, "Two that are one boss"): the bride and the groom are one boss. They keep you between them,
## your parry goes through them both when they stand in line, and the phase ends after 600 damage to the two together.

const VOW := 32
const HIS := {&"swing": 28.0, &"tall": 28.0, &"round": 50.0, &"throw": 28.0}
const HERS := {&"stab": 25.0, &"leap": 25.0, &"cut": 22.0, &"stab_big": 50.0}


func sections() -> Array:
	return [
		section("vow", "The Vow: two of them, one boss; how it begins, standing in line, one health", func() -> void: await _vow_checks()).on_main(),
		section("vowline", "The Vow's blows: what each costs you, and what gets you out of it", func() -> void: await _vow_line_checks()).on_main(),
		section("vowend", "The Vow: phase 1 ends after what the two took together", func() -> void: await _vow_end_checks()).on_main(),
	]


# Into the chapel, up the aisle, and they've turned round. Quiet: they stand where they stand, and only do what a test tells them to.
func _to_the_altar(quiet := true) -> Array:
	var player = await _switch_mode(VOW, 12)
	await _until(func() -> bool:
		var r = get_first_node_in_group("run")
		return r != null and r.fight != null and r.fight.pair != null, 600)
	player = get_first_node_in_group("player")
	var run = get_first_node_in_group("run")
	var pair = run.fight.pair
	player.arsenal.set_weapon(load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	if quiet:
		pair.def = pair.def.duplicate()   # (this fight's own: the file stays as it is)
		pair.def.strings = pair.def.strings.duplicate()   # (a copied resource still shares its lists)
		pair.def.strings.clear()
		pair.def.strikes_when_passed = false
		pair.def.scratches = 0
		_put(player, Vector3(0, 0.1, 0))
		pair.start_now()
		await _until(func() -> bool: return pair.apart() > 150.0 and pair.both[0].distance() < 8.0 and pair.both[1].distance() < 8.0, 400)
	return [player, pair, run]


# You stand still and it does this. What it cost you.
func _one_blow(player, pair, f, id: StringName, far := 0.0, meanwhile := Callable()) -> float:
	await _until(func() -> bool: return f.situation == &"fight", 200)
	player.health = player.max_health
	player.velocity = Vector3.ZERO
	_put(player, Vector3(0, 0.1, 0))
	pair.near_one = f
	if far > 0.0:
		_put(f, Vector3(0, 0.1, -far))
	else:
		await _until(func() -> bool: return pair.apart() > 150.0 and f.distance() < 6.0, 240)
	_aim_at(player, f.global_position + Vector3.UP * 1.6)
	pair.strike(f, id, 1.0, true)
	for i in 200:
		if f.move == null or f.move.id != id or f.stage == 3:
			break
		if meanwhile.is_valid():
			meanwhile.call()
		await physics_frame
	await _frames(3)
	return player.max_health - player.health


func _vow_checks() -> void:
	var player = await _switch_mode(VOW, 12)
	await _until(func() -> bool:
		var r = get_first_node_in_group("run")
		return r != null and r.fight != null and r.fight.pair != null, 600)
	player = get_first_node_in_group("player")
	var run = get_first_node_in_group("run")
	var pair = run.fight.pair
	await _frames(90)
	var waits: bool = pair.state == 0 and not pair.both[0].brain_on
	var backs: bool = pair.both.all(func(f) -> bool: return (-f.global_basis.z).dot((player.global_position - f.global_position).normalized()) < -0.8)
	var hand: float = (pair.rig_of(pair.both[1]).takes_arm as Node3D).global_position.distance_to(pair.both[0].global_position) if pair.rig_of(pair.both[1]).takes_arm != null else 99.0
	var page: String = load("res://scripts/ui/codex_data.gd").entries().filter(func(p) -> bool: return p["title"] == "THE VOW")[0]["body"]
	_check("the vow: its codex page has both of them, and the rush they do together once", page.contains("The Groom") and page.contains("The Bride") and page.contains("overhead") and page.contains("whole-body stab") and page.count("both of them go down low") == 1, page.left(400))
	_check("the vow: two of them, one boss; they wait at the altar with their backs to you, her hand at his arm, and there's no 3-2-1",
		pair.both.size() == 2 and run.fight.has_boss() and waits and backs and hand < 2.5 and run.state == 2, [waits, backs, hand, run.state])
	_put(player, Vector3(0, 0.1, 1))
	await _until(func() -> bool: return pair.state == 2, 200)
	var ui = root.find_children("*", "FightUi", true, false)[0]
	await _frames(20)
	_check("the vow: halfway up the aisle they turn round and it begins: a health bar for each, 900 each, one above the other, his on top",
		pair.state == 2 and ui.bar.visible and ui.bar_2.visible and ui.bar.position.x == ui.bar_2.position.x and ui.bar.size == ui.bar_2.size and ui.bar.position.y + ui.bar.size.y + 15.0 < ui.bar_2.position.y and pair.both[0].health.max_health == 900.0 and pair.both[1].health.max_health == 900.0,
		[pair.state, ui.bar.get_rect(), ui.bar_2.get_rect()])

	# A while of it, you turning to the nearer one now and then: who strikes when.
	player.max_health = 1.0e6
	player.health = 1.0e6
	var blows := []   # [when, which of them, seen, the string's number]
	var string := [0]
	pair.string_began.connect(func(_s) -> void: string[0] += 1)
	var struck := {}
	var began := {}   # (could you see it as it began?)
	for f in pair.both:
		f.move_started.connect(func(_id) -> void: began[f] = pair.seen(f))
	var around := 0
	var ticks := 60 * 30
	var used := {}
	for i in ticks:
		await physics_frame
		if i % 45 == 0:
			_aim_at(player, pair.near_one.global_position + Vector3.UP * 1.6)
		around += int(pair.apart() > 120.0)
		for k in 2:
			var f = pair.both[k]
			var on: bool = f.move != null and f.move.is_attack() and f._struck
			if on and not struck.get(f, false):
				blows.append([i / 60.0, k, began.get(f, true), string[0], f.move.id])
				used[f.move.id] = true
			struck[f] = on
	var close := []
	var hidden := {}
	for i in blows.size():
		if i > 0 and blows[i][1] != blows[i - 1][1] and blows[i][4] != &"rush" and blows[i][0] - blows[i - 1][0] < 0.42:
			close.append([blows[i - 1], blows[i]])
		if not blows[i][2] and blows[i][4] != &"rush" and blows[i][4] != &"cut_back":
			hidden[blows[i][3]] = hidden.get(blows[i][3], 0) + 1
	# (which strings come is chance: 0.58 to 0.91 of the time in 18 runs)
	_check("the vow: they keep you between them, go on without a rest (a blow every 2 seconds or more often), and two blows never land at once",
		float(around) / ticks > 0.5 and blows.size() >= 15 and close.is_empty(), {"between": float(around) / ticks, "blows": blows.size(), "too close": close})
	_check("the vow: at most one blow of a string begins behind your back", hidden.values().all(func(n: int) -> bool: return n <= 1) and string[0] >= 6, hidden)
	_check("the vow: the strings use his moves and hers", used.size() >= 6 and used.has(&"swing") and (used.has(&"stab") or used.has(&"stab_big")), used.keys())

	# You run laps through the hall: they don't lose you.
	var way := PackedVector3Array()
	for i in 24:
		way.append(Vector3(sin(i * TAU / 24.0) * 12.0, 0, cos(i * TAU / 24.0) * 26.0))
	var on_you := {}
	for pace: float in [10.0, 24.0]:
		var at := 0
		var near := 0
		_put(player, way[0] + Vector3.UP * 0.1)
		await _frames(30)
		for t in 60 * 10:
			at = _run_on(player, way, at, pace)
			await physics_frame
			near += int(minf(pair.both[0].distance(), pair.both[1].distance()) < 9.0)
		on_you[pace] = snappedf(near / 600.0, 0.01)
	_check("the vow: run laps at 10 or at 24 m/s and one of them is within 9 m of you at least half the time", on_you.values().all(func(k: float) -> bool: return k > 0.5), on_you)
	await _mode_back()


func _vow_line_checks() -> void:
	var got := await _to_the_altar()
	var player = got[0]
	var pair = got[1]
	var he = pair.both[0]
	var she = pair.both[1]
	var inv: bool = player.invulnerable
	player.invulnerable = false
	var cost := {}
	for id: StringName in HIS:
		cost[id] = await _one_blow(player, pair, he, id, 15.0 if id == &"throw" else 0.0)
	for id: StringName in HERS:
		cost[id] = await _one_blow(player, pair, she, id, 14.0 if id == &"leap" else 0.0)
	var want := HIS.merged(HERS)
	_check("the vow: stand in any of their blows and it costs you what it should (a red one half your health)", want.keys().all(func(id: StringName) -> bool: return is_equal_approx(cost[id], want[id])), cost)
	# The clapper round the floor: jump.
	var jumped := [false]
	var over := await _one_blow(player, pair, he, &"round", 0.0, func() -> void:
		if not jumped[0] and he.falls_in() < 0.12:
			jumped[0] = true
			Input.action_press("jump")
		elif jumped[0]:
			Input.action_release("jump"))
	Input.action_release("jump")
	_check("the vow: you jump over the clapper going round the floor", jumped[0] and over == 0.0, [jumped[0], over])
	await _until(func() -> bool: return player.is_on_floor(), 120)

	# A move typed wrong in their file is said as they come in: an answer, a blow of a string, the rush of a blow that names none.
	var quiet = pair.def
	var said := {}
	for wrong: String in ["none", "his answer", "her answer", "a blow", "no move", "the rush"]:
		pair.def = quiet.duplicate()
		var own = load("res://scripts/enemies/bosses/pair_string.gd").new()
		var blow = load("res://scripts/enemies/bosses/pair_beat.gd").new()   # (who: the first)
		blow.moves.assign([&"swnig" if wrong == "a blow" else &"swing"])
		own.beats.append(blow)
		pair.def.strings = quiet.strings.duplicate()
		pair.def.strings.append(own)
		if wrong.ends_with("answer"):
			pair.def.set("first_answers" if wrong == "his answer" else "second_answers", &"swnig")
		var rush = he._by_id.get(&"rush")
		if wrong in ["no move", "the rush"]:
			blow.moves.clear()
		if wrong == "the rush":   # (both at once, and he hasn't got it now)
			blow.who = 3
			he._by_id.erase(&"rush")
		var caught := _ErrorCount.new()
		OS.add_logger(caught)
		pair._check_moves()
		OS.remove_logger(caught)
		he._by_id[&"rush"] = rush
		said[wrong] = caught.n
	pair.def = quiet
	_check("the vow: a move typed wrong in their file is said as they come in (an answer, a blow, one that names none, the rush), and nothing is said when all is right",
		said == {"none": 0, "his answer": 1, "her answer": 1, "a blow": 1, "no move": 1, "the rush": 1}, said)

	# Up on a wall (6 m, 12 m away) you're not out of reach.
	var up := func() -> void: _put(player, Vector3(0, 6.0, 0))
	var high := {"throw": await _one_blow(player, pair, he, &"throw", 12.0, up), "leap": await _one_blow(player, pair, she, &"leap", 12.0, up)}
	_check("the vow: up on a wall his thrown clapper and her leap reach you", high["throw"] == 28.0 and high["leap"] == 25.0, high)
	_put(player, Vector3(0, 0.1, 0))
	await _until(func() -> bool: return player.is_on_floor() and pair.both.all(func(f) -> bool: return f.situation == &"fight"), 200)

	# Out of line: a parry only throws that one back.
	var one := await _parry_him(player, pair, he, false)
	_check("the vow: parry one while the other is behind you and it's only thrown back: neither is open", one["thrown"] == 1 and one["through"] == 0 and not one["he"] and not one["she"] and one["away"] > 2.0 and one["lost"] == 0.0, one)
	# In line: it goes through both, and each takes one deep cut.
	var both := {}
	for f in [he, she]:
		both[f.def.title] = await _parry_him(player, pair, f, true)
		for g in [pair.other(f), f]:   # (one swing can reach them both)
			if g.health.max_health - g.health.health < 50.0:
				await _cut_it(player, g)
		both[f.def.title]["cuts"] = [snappedf(he.health.max_health - he.health.health, 0.1), snappedf(she.health.max_health - she.health.health, 0.1)]
		for g in [he, she]:
			g.health.health = g.health.max_health
		await _until(func() -> bool: return not he.is_down() and not she.is_down(), 200)
	_check("the vow: in line, your parry goes through the near one into the other: both open, whichever is in front",
		both.values().all(func(r: Dictionary) -> bool: return r["through"] == 1 and r["thrown"] == 0 and r["he"] and r["she"] and r["lost"] == 0.0 and r["cuts"].all(func(c: float) -> bool: return c >= 90.0)), both)

	# You dash past one: the other stays in line for a moment, then it's behind you again.
	var passes := {}
	for f in [he, she]:
		var o = pair.other(f)
		pair._last_passed = null
		pair.learned = null
		var n := [0]
		var count := func(w, _times: int) -> void: n[0] += 1 if w == f else 0
		pair.passed.connect(count)
		var dashed := await _dash_past(player, pair, f)
		var near: float = f.distance()
		var lined := 0
		var back := -1.0
		for i in 240:
			await physics_frame
			if pair.in_line():
				lined += 1
				back = -1.0
			elif back < 0.0 and pair.apart() > 140.0:
				back = i / 60.0
		pair.passed.disconnect(count)
		passes[f.def.title] = {"dashed": dashed, "counted": n[0], "in line": snappedf(lined / 60.0, 0.01), "behind again after": snappedf(back, 0.01), "stopped this near": snappedf(near, 0.1), "stays": pair.def.first_stays if o == he else pair.def.second_stays}
	_check("the vow: dash past one and they stand in line for about as long as the other stays (he longer than she), then it's behind you again",
		passes.values().all(func(r: Dictionary) -> bool: return r["dashed"] and r["counted"] == 1 and r["in line"] > r["stays"] * 0.7 and r["behind again after"] > 0.0 and r["behind again after"] < 3.0), passes)

	# Past the same one again and again: it learns.
	pair._last_passed = null
	pair.learned = null
	pair._times = 0
	var held := []
	for i in 3:
		await _dash_past(player, pair, he)
		pair.strike(he, &"swing", 1.0, true)
		var most := 0
		var at_blow := -1.0
		for k in 240:
			await physics_frame
			most += int(he.holds_back)
			if he._struck and at_blow < 0.0:
				at_blow = pair.apart()
				break
		held.append([pair._times, most, snappedf(at_blow, 1.0), pair.learned == he])
		await _until(func() -> bool: return he.situation == &"fight" and pair.apart() > 150.0, 300)
	_check("the vow: past the same one twice and from then on it holds its blow until the other is behind you again",
		held[0][1] == 0 and held[1][1] == 0 and held[2][3] and held[2][1] > 5 and held[2][2] > 90.0, held)
	await _dash_past(player, pair, she)
	_check("the vow: go past the other one and it forgets", pair.learned == null, pair.learned)

	# You cut one without an opening: a scratch; twice, and the other attacks.
	await _until(func() -> bool: return pair.apart() > 150.0 and he.situation == &"fight" and she.situation == &"fight", 300)
	pair.def.scratches = 2
	var first := await _cut_it(player, he)
	var early: bool = she.move != null
	await _frames(25)
	await _cut_it(player, he)
	_check("the vow: a cut without an opening only scratches; the second one and the other attacks you", first > 0.0 and first < 90.0 * 0.5 and not early and she.move != null and she.move.is_attack(), [first, early, she.move.id if she.move != null else &""])
	player.invulnerable = inv
	await _mode_back()


# You step up to it and cut it once, at once. What it lost.
func _cut_it(player, f) -> float:
	await _until(func() -> bool: return not player.sword.swinging(), 60)
	var off: Vector3 = player.global_position - f.global_position
	off.y = 0.0
	_put(player, f.global_position + off.normalized() * 2.4 + Vector3.UP * 0.05)
	for i in 3:   # (the camera trails a frame behind, and a swing pulls you along where you look)
		_aim_at(player, f.global_position + Vector3.UP * 1.5)
		await physics_frame
	var h: float = f.health.health
	player.sword.slash()
	await _until(func() -> bool: return not player.sword.swinging(), 60)
	await _hitstop_over()
	return snappedf(h - f.health.health, 0.1)


# It swings at you and you guard as the blow falls; in line or with the other one behind you.
func _parry_him(player, pair, f, lined: bool) -> Dictionary:
	var o = pair.other(f)
	await _until(func() -> bool: return f.situation == &"fight" and o.situation == &"fight", 200)
	player.velocity = Vector3.ZERO
	_put(player, Vector3(0, 0.1, 0))
	_put(f, Vector3(0, 0.1, -4.5))
	_put(o, Vector3(0, 0.1, -8.5 if lined else 6.0))
	pair.near_one = f
	pair._late[o] = 5.0 if lined else 0.0
	player.health = player.max_health
	player.sword.guard._lowered = 9.0
	var out := {"through": 0, "thrown": 0}
	var a := func(_n, _f) -> void: out["through"] += 1
	var b := func(_w) -> void: out["thrown"] += 1
	pair.went_through.connect(a)
	pair.threw_back.connect(b)
	pair.strike(f, pair.def.first_answers if f == pair.both[0] else pair.def.second_answers, 1.0, true)
	var from := 0.0
	for i in 160:
		_aim_at(player, f.global_position + Vector3.UP * 1.6)
		pair._late[o] = 5.0 if lined else 0.0
		player.sword.force_guard = f._struck
		await physics_frame
		if out["through"] + out["thrown"] > 0:
			from = f.distance()
			break
	out["he"] = pair.both[0].is_down()
	out["she"] = pair.both[1].is_down()
	await _hitstop_over()
	player.sword.force_guard = false
	pair._late[o] = 0.0
	if not lined:
		await _frames(24)
		out["away"] = f.distance() - from
	out["lost"] = player.max_health - player.health
	pair.went_through.disconnect(a)
	pair.threw_back.disconnect(b)
	return out


# You dash past this one (a little to its side). True: you did.
func _dash_past(player, pair, f) -> bool:
	pair.near_one = f
	await _until(func() -> bool: return pair.apart() > 150.0 and f.distance() < 6.0 and f.situation == &"fight", 300)
	await _until(func() -> bool: return player.dash.charges >= 1.0, 200)
	await _frames(55)
	var to: Vector3 = f.global_position - player.global_position
	to.y = 0.0
	_aim_at(player, player.head.global_position + to.normalized().rotated(Vector3.UP, 0.15) * 5.0)
	Input.action_press("move_forward")
	Input.action_press("dash")
	var from: Vector3 = player.global_position
	await _frames(12)
	Input.action_release("dash")
	Input.action_release("move_forward")
	return player.global_position.distance_to(from) > to.length()


func _vow_end_checks() -> void:
	var got := await _to_the_altar()
	var player = got[0]
	var pair = got[1]
	var run = got[2]
	var arena = run.fight
	player.invulnerable = true
	var gate = arena.find_child("Gate", true, false)
	var gate_y: float = gate.global_position.y
	pair.both[0].health.health -= 400.0
	await _frames(10)
	var still: bool = pair.state == 2
	player.invulnerable = false
	player.health = player.max_health
	load("res://scripts/combat/combat.gd").strike(pair.both[1], &"hit", 99999.0, pair.both[1].global_position + Vector3.UP * 1.5)   # (however big a hit is)
	await _frames(10)
	var lives: bool = is_equal_approx(pair.both[1].health.health, 700.0)
	var leaves: bool = pair.state == 3
	player.take_hit(1.0e6, Vector3.FORWARD, "test")   # (anything still in the hall: dead now, you'd lie there for good)
	await _frames(3)
	var safe := [arena.in_interlude, player.health == player.max_health, not arena.lost]
	var hp: float = pair.lost()
	for f in pair.both:
		await _cut_it(player, f)
	await _until(func() -> bool: return pair.going != null and pair.going.leg == 1, 400)
	await _frames(40)
	var arm: bool = pair.rig_of(pair.both[1]).takes_arm != null
	var side: float = pair.both[0].global_position.distance_to(pair.both[1].global_position)
	var backs: bool = pair.both.all(func(f) -> bool: return -f.global_basis.z.z > 0.0 or (-f.global_basis.z).dot(Vector3.FORWARD) > 0.8)
	await _until(func() -> bool: return pair.state == 4, 900)
	_check("the vow: at 600 damage to the two together (not before) they stop fighting, you can't hurt them any more, and they walk down behind the altar arm in arm, the gate up",
		still and lives and leaves and is_equal_approx(pair.lost(), hp) and arm and side < 1.6 and backs and gate.global_position.y > gate_y + 4.0 and not pair.both[0].visible,
		[still, lives, leaves, pair.lost() - hp, arm, side, backs, gate.global_position.y - gate_y])
	_check("the vow: nothing can hurt you while they walk out, and then it can again", not safe.has(false) and not arena.in_interlude and not player.is_spared(), [safe, arena.in_interlude, player.is_spared()])
	_check("the vow: then phase 1 is won, but the boss doesn't count as beaten", arena.won and arena.only_phase and not arena.lost, [arena.won, arena.only_phase])
	await _mode_back()

	# You die to them and go again: they've turned round already.
	got = await _to_the_altar(false)
	player = got[0]
	pair = got[1]
	run = got[2]
	player.invulnerable = false
	_put(player, Vector3(0, 0.1, 0))
	await _until(func() -> bool: return pair.state == 2, 200)
	player.take_hit(1.0e6, Vector3.FORWARD, "THE GROOM")
	await _until(func() -> bool: return run.fight != null and run.fight.lost, 200)
	await _frames(90)
	var line: String = (root.find_children("*", "FightUi", true, false)[0].end_screen.get_node("%DeathLine") as Label).text
	_check("the vow: dead, the screen has their own line", line == "KISSED THE BRIDE", line)
	for i in 3:   # (shots of yours that were still in the air)
		load("res://scripts/combat/combat.gd").strike(pair.both[1], &"hit", 5.0, pair.both[1].global_position + Vector3.UP * 1.5)
		await _frames(5)
	_check("the vow: once you've died, late hits on one of them don't make the other one strike", pair.lost() > 4.0 and pair.both[0].move == null, [pair.lost(), pair.both[0].move])
	pair.both[0].health.health -= 595.0
	load("res://scripts/combat/combat.gd").strike(pair.both[1], &"hit", 20.0, pair.both[1].global_position + Vector3.UP * 1.5)
	await _frames(10)
	_check("the vow: once you've died, a late hit that reaches the end of phase 1 doesn't send them off", pair.lost() >= 600.0 and pair.state == 2 and not run.fight.in_interlude, [pair.lost(), pair.state, run.fight.in_interlude])
	run.fight.retry()
	await _until(func() -> bool:
		run = get_first_node_in_group("run")
		return run != null and run.fight != null and run.fight.pair != null and run.fight.pair != pair, 400)
	var next = run.fight.pair
	player = get_first_node_in_group("player")
	await _until(func() -> bool: return next.state != 0, 200)
	_check("the vow: after a death they're turned round as you start again, from the doors", next.state != 0 and player.global_position.z > 30.0 and next.lost() == 0.0, [next.state, player.global_position.z, next.lost()])
	await _mode_back()

	# Phase 1 Damage set to more than the two of them have.
	got = await _to_the_altar()
	pair = got[1]
	got[0].invulnerable = true
	pair.def.ends_after = 2000.0
	var ends := []
	for f in pair.both:
		load("res://scripts/combat/combat.gd").strike(f, &"hit", 99999.0, f.global_position + Vector3.UP * 1.5)
		await _frames(5)
		ends.append([pair.state, f.health.health, pair.progress()])
	_check("the vow: with Phase 1 Damage at more than they have together, phase 1 ends when neither can lose any more", ends[0][0] == 2 and ends[1] == [3, 1.0, 1.0], ends)
	await _mode_back()
