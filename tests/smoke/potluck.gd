extends "res://tests/helpers/comic_suite.gd"
## Potluck: a tied-up sack with somebody in it. It's thrown this way and that, stabs through the cloth at whoever is near, and empties as you hit it.

const THINGS_ARE := "res://scripts/enemies/bodies/potluck_things.gd"
const RULES := {"lies": 25.0, "most": 40, "far": 60.0, "long": 6.0, "kick": 1.0, "hits": true, "slaps": null, "clacks": null, "bleeds": true, "blood": Color(0.17, 0.018, 0.03)}
const POTLUCK := "res://scenes/enemies/potluck.tscn"
const LINEUP := "res://resources/lineups/potluck.tres"
const FORWARD := Vector3.FORWARD
const HALL := 34
const THINGS := 6
const ARM := 6     # (PotluckThings.ARM, SCRAP)
const SCRAP := 7


func sections() -> Array:
	return [
		section("potluck", "Potluck: six of them lurch after you, never straight; running past costs little, standing still a lot", func() -> void: await _crowd_of_them(_p())).on_main(),
		section("potluckstab", "Potluck: the knife comes out on whichever side you are, where you'll be; your parry and your dodge", func() -> void: await _stabs(_p())).on_main(),
		section("potluckbeating", "Potluck: about six cuts; a thing falls out for every sixth of it and it gets thinner; dead by anything, the arm comes last, the sack stays", func() -> void: await _beaten(_p())).on_main(),
		section("potluckhall", "Potluck: all six in the hall while you run your rounds: none gets stuck or falls out", func() -> void: await _hall()).on_main(),
	]


func _things() -> Array:
	return load(THINGS_ARE).lying().filter(func(k: int) -> bool: return k != SCRAP)


func _bodies() -> Script:
	return load("res://scripts/fx/dead/dead_bodies.gd")


## You run that way by yourself, at your own speed: only the key is held, so whatever stops you stops you. Your slowest tick, m/s.
func _by_yourself(player, seconds: float, each := Callable()) -> float:
	var least := 99.0
	Input.action_press("move_forward")
	for i in int(seconds * 60.0):
		player.rotation.y = 0.0
		if each.is_valid():
			each.call(i)
		await physics_frame
		if i > 30:
			least = minf(least, Vector2(player.velocity.x, player.velocity.z).length())
	Input.action_release("move_forward")
	return snappedf(least, 0.1)


func _living(them: Array) -> Array:
	return them.filter(func(f) -> bool: return is_instance_valid(f) and not f.health.is_dead)


func _gone(them: Array) -> void:
	for f in them:
		if is_instance_valid(f):
			f.queue_free()
	await _frames(2)


func _some(player, n: int, middle: Vector3, wide: float) -> Array:
	var out := []
	for i in n:
		var f = _spawn_fighter(middle + Vector3(cos(TAU * i / n), 0, sin(TAU * i / n)) * wide, {}, POTLUCK)
		f.rng.seed = 7 + i
		f.target = player
		out.append(f)
	await _frames(2)
	for f in out:
		f.brain_on = true
		f.notice()
	return out


func _crowd_of_them(player) -> void:
	seed(5)
	await _start(player, HERE + Vector3(0, 0, 90))
	var most_health: float = player.max_health
	var lost := [0.0]
	var hurts := func(amount: float) -> void: lost[0] += amount
	player.hurt.connect(hurts)
	player.max_health = 100000.0
	player.health = 100000.0

	# On their way to you, far off.
	var them := await _some(player, 6, player.global_position + FORWARD * 50.0, 6.0)
	await _frames(40)
	var from := them.map(func(f) -> Vector3: return f.global_position)
	var fastest := 0.0
	var stands := 0
	var ways := {}
	for i in 240:
		await physics_frame
		for f in them:
			var v := Vector2(f.velocity.x, f.velocity.z)
			fastest = maxf(fastest, v.length())
			stands += int(v.length() < 1.0)
			if f.mover.way != Vector3.ZERO:
				var to: Vector3 = player.global_position - f.global_position
				ways[f.mover.way] = rad_to_deg(Vector2(f.mover.way.x, f.mover.way.z).angle_to(Vector2(to.x, to.z)))
	var on := 0.0
	var closest := 99.0
	for i in them.size():
		on += (from[i].distance_to(player.global_position) - them[i].global_position.distance_to(player.global_position)) / 4.0 / them.size()
		for j in i:
			closest = minf(closest, them[i].global_position.distance_to(them[j].global_position))
	var off: Array = ways.values()
	_check_all("potluck: they come at you, thrown to one side and to the other, stopping in between",
		{"about 5 m/s nearer": on > 3.2 and on < 6.0, "single lurches up to 9": fastest > 7.0 and fastest < 11.5, "they stop": stands > 100, "to both sides": off.max() > 30.0 and off.min() < -30.0, "no heap": closest > 0.9},
		{"nearer, m/s": snappedf(on, 0.1), "fastest": snappedf(fastest, 0.1), "ticks standing": stands, "lurches": off.size(), "degrees off": [roundf(off.min()), roundf(off.max())], "closest": snappedf(closest, 0.1)})

	# You run at them and through them, no sword.
	lost[0] = 0.0
	var met := {}
	var fast := await _run(player, FORWARD, 4.0, RUN, func(_i: int) -> void:
		for f in _living(them):
			if _seen(player, f, FORWARD).length() < 4.0:
				met[f] = true)
	_check("potluck: right through them at 15 m/s: it costs you less than half your health", fast > 14.0 and met.size() >= 2 and lost[0] < 50.0, {"fast": snappedf(fast, 0.1), "met": met.size(), "lost": lost[0]})
	await _gone(them)

	# Standing still among six.
	them = await _some(player, 6, player.global_position, 7.0)
	lost[0] = 0.0
	var after := [-1.0]
	var at_it := [0]
	var fighters: Script = load("res://scripts/enemies/fighter/fighters.gd")
	fighters.fight_on(player, load(LINEUP).at_once)
	await _run(player, FORWARD, 10.0, 0.0, func(i: int) -> void:
		at_it[0] = maxi(at_it[0], them.filter(func(f) -> bool: return f.stage == 1 or f.stage == 2).size())   # (Fighter.Stage: TELL, STRIKE)
		if after[0] < 0.0 and lost[0] >= 100.0:
			after[0] = i / 60.0)
	fighters.fight_over(player)
	_check("potluck: stand still among six of them, and they have all your health in 4 to 9 seconds", after[0] >= 4.0 and after[0] <= 9.0, {"100 lost after": after[0], "lost in 10 s": lost[0]})
	_check("potluck: three or four of them stab at once, never more", at_it[0] >= 3 and at_it[0] <= load(LINEUP).at_once, at_it)
	await _gone(them)

	# You run into one by yourself, no speed given: it doesn't stop you.
	_put(player, HERE)
	var one = await _meet(player, POTLUCK, 12.0)
	one.brain_on = false
	var gap := [99.0]
	var least := await _by_yourself(player, 2.4, func(_i: int) -> void: gap[0] = minf(gap[0], player.global_position.distance_to(one.global_position)))
	_check("potluck: run right into one by yourself: it doesn't slow you down", gap[0] < 0.6 and least > player.run_speed - 0.5, {"nearest": gap[0], "slowest": least, "your speed": player.run_speed})
	await _gone([one])

	# You're down there, it's up on a block: it throws itself down.
	var downs := {}
	for high: float in [2.0, 5.0, 9.0]:
		var block := _test_box(HERE + Vector3(0, high * 0.5, -20.0), Vector3(8, high, 8))
		_put(player, HERE)
		await _frames(4)
		var up = await _meet(player, POTLUCK, 20.0, true)
		up.place_at(HERE + Vector3(0, high + 0.05, -20.0))
		downs[high] = await _until(func() -> bool: return up.global_position.y < HERE.y + 0.5, 480)
		await _gone([up])
		block.queue_free()
		await _frames(2)
	_check("potluck: you stand below it, and it throws itself down from 2, 5 and 9 metres", downs.values().all(func(d: bool) -> bool: return d), downs)
	player.hurt.disconnect(hurts)
	player.max_health = most_health
	player.health = most_health
	await _over(player)


## One of them, standing as if it had just stopped, does its stab with you `gap` m off, on that side of it (radians). [lost, after, seconds the cloth was pulled, the arm]
func _stabbed(player, gap: float, side: float, each := Callable()) -> Dictionary:
	await _hitstop_over()
	player.respawn()
	_put(player, HERE)
	var f = await _meet(player, POTLUCK, gap)
	f.place_at(HERE + Vector3(sin(side), 0, cos(side)) * gap)
	f.brain_on = false
	await _frames(20)
	var rig = f.get_node("Body/Rig")
	var turned: float = f.rotation.y
	f.brain_on = true
	var out := {"did": _does(f, &"stab"), "hit after": -1.0, "cloth from": -1.0, "arm from": -1.0, "arm until": -1.0, "furthest": 0.0}
	await _run(player, FORWARD, 1.4, 0.0, func(i: int) -> void:
		if rig.stretch > 0.4 and out["cloth from"] < 0.0:
			out["cloth from"] = i / 60.0
		if rig.arm.visible:
			if out["arm from"] < 0.0:
				out["arm from"] = i / 60.0
			out["arm until"] = i / 60.0
			out["furthest"] = maxf(out["furthest"], Vector2(rig.tip.global_position.x - f.global_position.x, rig.tip.global_position.z - f.global_position.z).length())
		if player.health < player.max_health and out["hit after"] < 0.0:
			out["hit after"] = i / 60.0
		if each.is_valid():
			each.call(f))
	out["lost"] = player.max_health - player.health
	out["turned"] = absf(angle_difference(f.rotation.y, turned))
	out["down"] = f.is_down()
	out["f"] = f
	return out


func _stabs(player) -> void:
	await _start(player)
	var told := {}
	for side: float in [0.0, PI * 0.5, PI, -PI * 0.5]:
		var s := await _stabbed(player, 2.4, side)
		told["%d degrees" % rad_to_deg(side)] = s
		await _gone([s["f"]])
		s.erase("f")
	_check_all("potluck: it stabs you on all four sides of it without turning: the cloth goes to a point for about 0.4 s, then the blade is out 2.5 to 3 m, 14 of your health, and it goes in again",
		{"it did": told.values().all(func(s: Dictionary) -> bool: return s["did"]), "it never turned": told.values().all(func(s: Dictionary) -> bool: return s["turned"] < 0.05),
		"0.35 to 0.6 s to see it": told.values().all(func(s: Dictionary) -> bool: return s["arm from"] - s["cloth from"] >= 0.3 and s["arm from"] - s["cloth from"] <= 0.6),
		"as far": told.values().all(func(s: Dictionary) -> bool: return s["furthest"] > 2.5 and s["furthest"] < 3.05), "14": told.values().all(func(s: Dictionary) -> bool: return absf(s["lost"] - 14.0) < 0.5),
		"with the blade": told.values().all(func(s: Dictionary) -> bool: return s["hit after"] >= s["arm from"] - 0.02), "in again": told.values().all(func(s: Dictionary) -> bool: return s["arm until"] < 1.2)}, told)
	# What tells you: it gets much narrower and a good deal taller, and leans away from you.
	var shape := {}
	for fat: bool in [true, false]:
		_put(player, HERE)
		var f = await _meet(player, POTLUCK, 2.4)
		f.brain_on = false
		if not fat:
			_hit(f, "shot", 38.0)
		await _frames(60)
		var rig = f.get_node("Body/Rig")
		f.brain_on = true
		_does(f, &"stab")
		var most := [0.0, 0.0, 0.0]
		for i in 34:
			await physics_frame
			var lean: Vector3 = rig.sack.global_basis.y
			most = [maxf(most[0], rig.coil), maxf(most[1], rig._said[&"cloth"].z), maxf(most[2], lean.dot((f.global_position - player.global_position).normalized()))]
		shape["fat" if fat else "thin"] = most.map(func(v: float) -> float: return snappedf(v, 0.01))
		await _gone([f])
	_check("potluck: before the knife comes it sucks itself in and leans back from you, full and nearly empty", shape.values().all(func(m: Array) -> bool: return m[0] > 0.9 and m[1] > 0.5 and m[2] > 0.15), shape)

	# Shocked in the middle of it: no knife, and it goes on fighting.
	var cut := [false, false]
	var shocked := await _stabbed(player, 2.4, 0.0, func(f) -> void:
		if not cut[0] and f.get_node("Body/Rig").stretch > 0.6:
			cut[0] = true
			f.conditions.apply(load("res://resources/conditions/rattled.tres"))
		cut[1] = cut[1] or (cut[0] and f.get_node("Body/Rig").stagger > 0.3))
	_check("potluck: rattled while it winds up: it staggers, no knife comes out and nothing is lost", cut[0] and cut[1] and shocked["arm from"] < 0.0 and shocked["lost"] == 0.0, [cut, shocked])
	await _gone([shocked["f"]])

	var far := await _stabbed(player, 4.2, 0.0)
	_check("potluck: 4 metres off it doesn't reach you", far["did"] and far["arm from"] > 0.0 and far["lost"] == 0.0, far)
	await _gone([far["f"]])

	# Straight through your middle from any distance.
	var gaps := {}
	for gap: float in [1.4, 1.7, 2.0, 2.1, 2.2, 2.3, 2.5, 2.7]:
		var s := await _stabbed(player, gap, PI)
		gaps[gap] = s["lost"]
		await _gone([s["f"]])
	_check("potluck: from 1.4 to 2.7 metres it hits you every time", gaps.values().all(func(l: float) -> bool: return absf(l - 14.0) < 0.5), gaps)

	# Parried as it glints: nothing lost, and it's down for a while.
	var fighters: Script = load("res://scripts/enemies/fighter/fighters.gd")
	var glinted := [-1]
	var glints := func(_who, _at, _left: float) -> void: glinted[0] = 0
	fighters.events.glint.connect(glints)
	var was_down := [false, 0.0]
	var parried := await _stabbed(player, 2.3, PI, func(f) -> void:
		if glinted[0] >= 0:
			glinted[0] += 1
		player.sword.force_guard = glinted[0] >= 5
		was_down[0] = was_down[0] or f.is_down()
		was_down[1] = maxf(was_down[1], rad_to_deg(f.get_node("Body/Rig").sack.global_basis.y.angle_to(Vector3.UP))))
	player.sword.force_guard = false
	fighters.events.glint.disconnect(glints)
	_check("potluck: it glints white, you parry it: nothing lost, and it falls over and lies there", glinted[0] >= 5 and parried["lost"] == 0.0 and was_down[0] and was_down[1] > 55.0, [glinted[0], parried, was_down])
	await _gone([parried["f"]])

	# At your full speed past it, close by: it stabs where you'll be. A dash through, or a turn away, and it misses.
	var past := {}
	for does: String in ["straight on", "turning off", "dashing"]:
		await _hitstop_over()
		player.respawn()
		_put(player, HERE + Vector3(0, 0, 40))
		await _run(player, FORWARD, 0.8)
		var f = await _meet(player, POTLUCK, 6.0)
		f.place_at(player.global_position + Vector3(1.7, 0, -26.0))
		f.brain_on = false
		var began := [-1]
		var pace := await _run(player, FORWARD, 2.2, RUN, func(i: int) -> void:
			if began[0] < 0 and _seen(player, f, FORWARD).z < 9.6:
				f.brain_on = true
				began[0] = i if _does(f, &"stab") else -1
			if began[0] >= 0 and does == "turning off" and i > began[0] + 12:
				player.velocity = FORWARD.rotated(Vector3.UP, 1.1) * RUN
			if began[0] >= 0 and does == "dashing" and i == began[0] + 27:
				player.dash.start(player.velocity, FORWARD))
		past[does] = [began[0], player.max_health - player.health, snappedf(pace, 0.1)]
		await _gone([f])
	_check_all("potluck: past it at 15 m/s, 1.7 m off: straight on the knife gets you and slows you down by nothing; turn off or dash, and it doesn't",
		{"straight on": past["straight on"][0] >= 0 and past["straight on"][1] >= 13.0 and past["straight on"][2] > 14.0, "turning off": past["turning off"][0] >= 0 and past["turning off"][1] == 0.0, "dashing": past["dashing"][0] >= 0 and past["dashing"][1] == 0.0}, past)

	# Left alone with you: it comes and gets you.
	player.respawn()
	_put(player, HERE)
	var alone = await _meet(player, POTLUCK, 14.0, true)
	var got := await _comes_and_hits(player, alone, 9.0)
	_check("potluck: stand there, and it comes and stabs you by itself", got[0] >= 13.0, got)
	await _gone([alone])
	await _over(player)


## Hit the way you do it. (As the fight itself does it: the kinds of hit your weapons land.)
func _hit(f, how: String, damage: float) -> void:
	var at: Vector3 = f.global_position + Vector3(0, 1.0, 0.7)
	var now = load("res://scripts/combat/strike.gd").new()
	var kind := &"hit"
	match how:
		"cut":
			now.cut = load("res://scripts/combat/blade_cut.gd").make(at, Vector3(0.2, 1, 0).normalized(), Vector3.RIGHT, Color.WHITE)
			kind = &"punch"
		"punch":
			now.throws = FORWARD
			kind = &"punch"
		"blast":
			now.tags = PackedStringArray(["explosive"])
	_combat().strike(f, kind, damage, at, now)


func _beaten(player) -> void:
	await _start(player)
	player.invulnerable = true

	# Your own sword, each time as you run up to it.
	var f = await _meet(player, POTLUCK, 6.0)
	var rig = f.get_node("Body/Rig")
	f.brain_on = false
	var hits := [0]
	f.hit_taken.connect(func(_h, _r) -> void: hits[0] += 1)
	var fat := [rig._fat]
	var wide := [rig.ball.shape.radius]
	var out := []
	var dented := [0.0]
	while not f.health.is_dead and hits[0] < 14:
		var had: int = hits[0]
		_put(player, HERE)
		f.place_at(HERE + FORWARD * 8.0)
		await _run(player, FORWARD, 0.5, RUN, func(i: int) -> void:
			if i == 14:
				player.sword.slash()
			if not f.health.is_dead:
				dented[0] = maxf(dented[0], rig._dent))
		if hits[0] == had:
			break
		await _hitstop_over()
		await _frames(20)
		out.append(_things().size())
		if not f.health.is_dead:
			fat.append(snappedf(rig._fat, 0.01))
			wide.append(snappedf(rig.ball.shape.radius, 0.01))
	var kinds := {}
	for k in _things():
		kinds[k] = true
	_check_all("potluck: 5 to 8 cuts of your sword, a dent with each, and it gets thinner and thinner",
		{"it died": f.health.is_dead, "5 to 8 cuts": hits[0] >= 5 and hits[0] <= 8, "dents": dented[0] > 0.2, "thinner each time": range(1, fat.size()).all(func(i: int) -> bool: return fat[i] <= fat[i - 1] + 0.05) and fat.back() < 0.25, "easier to miss": wide.back() < wide[0] * 0.65},
		{"cuts": hits[0], "how fat": fat, "how wide": wide, "dent": snappedf(dented[0], 0.01)})
	_check("potluck: six different things fell out of it on the way, and its arm with the knife last", out.size() == hits[0] and out[0] >= 1 and out[-2] >= 4 and kinds.size() == THINGS + 1 and kinds.has(ARM), [out, kinds.keys()])

	# A nearly empty one next to a full one: each as wide as it is, for walls and for your hits.
	var two := [await _meet(player, POTLUCK, 7.0), await _meet(player, POTLUCK, 12.0)]
	for t in two:
		t.brain_on = false
	_hit(two[0], "shot", 45.0)
	await _frames(60)
	var stands: Array = two.map(func(t) -> float: return snappedf(t.body.shape.shape.radius, 0.01))
	var hit_at: Array = two.map(func(t) -> float: return snappedf(t.get_node("Body/Rig").ball.shape.radius, 0.01))
	_check("potluck: a nearly empty one next to a full one: each is as wide as it is", stands[0] < 0.6 and stands[1] > 0.75 and hit_at[0] < 0.62 and hit_at[1] > 0.9, {"for walls": stands, "for your hits": hit_at})
	await _gone(two)

	# A thing for every sixth, whatever hits it; the last hit empties it, by any means; the body stays.
	var kills := {}
	for how: String in ["cut", "shot", "punch", "blast"]:
		_bodies().clear()
		root.get_node("Fx").clear()
		await _until(func() -> bool: return _things().is_empty(), 10)
		await _hitstop_over()
		f = await _meet(player, POTLUCK, 7.0)
		f.brain_on = false
		await _frames(5)
		var before := _things().size()
		var sixths := []
		for i in 5:
			_hit(f, how, f.health.max_health / THINGS)
			await _frames(4)
			sixths.append(_things().size() - before)
		var alive: bool = not f.health.is_dead
		_hit(f, how, f.health.max_health)
		await _until(func() -> bool: return not _bodies().all.is_empty(), 60)
		await _frames(120)
		var all := _things()
		var b = _bodies().all.back() if not _bodies().all.is_empty() else null
		kills[how] = {"alive after five": alive, "out, one after the other": sixths, "in the end": all.size() - before, "arms": all.count(ARM), "body": b != null and b.pieces.size() == 1,
			"flat": b != null and float(b.first.skins[0].get("blend_shapes/thin")) + float(b.first.skins[0].get("blend_shapes/fat")) < 0.1, "level": b != null and b.first.global_basis.y.y > 0.99, "the living one is gone": not is_instance_valid(f)}
	_check("potluck: cut, shot, punched or blown up: one thing for every sixth of its health, at the end the arm, and a flat empty sack stays", kills.values().all(func(k: Dictionary) -> bool:
		return k["alive after five"] and k["out, one after the other"] == [1, 2, 3, 4, 5] and k["in the end"] == THINGS + 1 and k["arms"] == 1 and k["body"] and k["flat"] and k["level"] and k["the living one is gone"]), kills)

	# The empty sack: three more hits and it's rags.
	var b = _bodies().all.back()
	var bits := await _shot_to_bits(player, b)
	await _frames(3)
	var rags: int = load(THINGS_ARE).lying().count(SCRAP)
	_check("potluck: three hits on the empty sack, and only scraps of cloth are left", bits == 3 and rags >= 5, [bits, rags])

	# One big hit: all of it at once.
	root.get_node("Fx").clear()
	await _frames(3)
	f = await _meet(player, POTLUCK, 7.0)
	_hit(f, "cut", 500.0)
	await _frames(4)
	_check("potluck: one hit that takes all its health, and everything flies out of it at once", _things().size() == THINGS + 1, _things())

	# What lies about: kicked as you run through it, struck by your blade, gone by itself.
	await _frames(90)
	var its: Node = root.find_children("PotluckThings", "Node3D", true, false)[0]
	var lies = its._all.filter(func(t) -> bool: return not t.flies and t.kind != ARM)
	_check("potluck: they come to lie on the floor", lies.size() >= 4 and lies.all(func(t) -> bool: return absf(t.at.y - HERE.y) < 0.4), its._all.map(func(t) -> Array: return [t.kind, t.flies, snappedf(t.at.y - HERE.y, 0.01)]))
	var one = lies[0]
	await _hitstop_over()
	_put(player, Vector3(one.at.x, HERE.y, one.at.z + 6.0))
	var flew := [false, 0.0]
	var was: Vector3 = one.at
	var fast := await _run(player, FORWARD, 0.8, RUN, func(_i: int) -> void:
		flew[0] = flew[0] or one.flies
		flew[1] = maxf(flew[1], one.at.distance_to(was)))
	_check("potluck: run through one and you kick it away, and are no slower", flew[0] and flew[1] > 1.0 and fast > 14.0, [flew, fast])
	await _until(func() -> bool: return not one.flies, 300)
	_put(player, one.at + Vector3(0, 0, 2.2))
	_aim_at(player, one.at)
	await _frames(3)
	was = one.at
	player.sword.slash()
	flew[1] = 0.0
	for i in 50:
		await physics_frame
		flew[1] = maxf(flew[1], one.at.distance_to(was))
	_check("potluck: a cut at one that lies there sends it flying again", flew[1] > 1.0, flew[1])
	# An explosion and a slam throw what lies there.
	for by: String in ["explosion", "slam"]:
		await _until(func() -> bool: return its._all.all(func(t) -> bool: return not t.flies), 400)
		one = its._all.filter(func(t) -> bool: return t.kind != ARM and not t.sinks)[0]
		was = one.at
		_put(player, one.at + Vector3(1.0, 0, 0))
		await _frames(3)
		if by == "slam":
			player.slammed.emit(20.0)
		else:
			_bodies().blasted(one.at + Vector3(0.8, 0.2, 0), 5.0)
		flew[1] = 0.0
		for i in 50:
			await physics_frame
			flew[1] = maxf(flew[1], one.at.distance_to(was))
		_check("potluck: %s next to what lies there: it flies" % ("an explosion" if by == "explosion" else "your slam"), flew[1] > 1.0, flew[1])
	for t in its._all:
		t.rig = t.rig.merged({"lies": 0.2, "long": 2.0}, true)
	var empty := await _until(func() -> bool: return root.find_children("PotluckThings", "Node3D", true, false).is_empty(), 600)
	_check("potluck: in the end all of it is gone, and what kept it", empty and _things().is_empty(), _things())

	# Thrown off the map: gone, by time and by distance.
	var rules := RULES.merged({"far": 30.0}, true)
	var things: Script = load(THINGS_ARE)
	things.throw(0, HERE + Vector3(600, 0, 0), Vector3(2, 0, 0), rules)
	var by_far := 0
	while not _things().is_empty() and by_far < 600:
		await physics_frame
		by_far += 1
	things.throw(0, HERE + Vector3(600, 0, 0), Vector3(2, 0, 0), rules.merged({"far": 9999.0, "long": 1.0}, true))
	var by_time := 0
	while not _things().is_empty() and by_time < 600:
		await physics_frame
		by_time += 1
	_check("potluck: what flies off the map is gone after a distance and after a time", by_far > 60 and by_far < 130 and by_time >= 58 and by_time < 70, [by_far, by_time])
	# More than may lie about: the oldest goes, and only of that kind.
	_put(player, HERE + Vector3(0, 0, 30))
	things.throw(1, HERE + Vector3.UP, Vector3.ZERO, RULES)
	for i in 40:
		things.throw(0, HERE + Vector3(i - 20, 1, 0), Vector3.ZERO, RULES.merged({"most": 24}, true))
	its = root.find_children("PotluckThings", "Node3D", true, false)[0]
	var first = its._of[0][0]
	await _frames(120)
	_check("potluck: 40 of a kind where 24 may lie: the oldest are gone, the others stay", _things().count(0) == 24 and _things().count(1) == 1 and not its._all.has(first)
		and its._of[0].all(func(t) -> bool: return its._of[0][t.place] == t) and its._many[0].visible_instance_count == 24, [_things().count(0), _things().count(1)])
	_bodies().clear()
	await _frames(2)
	_check("potluck: the dead bodies are cleared away, and what fell out of them goes with them", _things().is_empty(), _things())
	player.invulnerable = false
	await _over(player)


## The way to you goes over the low end of the hall's ramp, and it stands at the side of that: up onto it and on, not against it for seconds. (The Scapegoat keeps with the others: it never comes.)
func _low_edges(player, arena: Node) -> void:
	await _crowd_free(arena.find_children("*", "Fighter", true, false))
	var took := {}
	var held := {}
	for who: String in ["potluck", "headless_chicken", "milk_teeth", "tenpin"]:
		var f = _spawn_fighter(Vector3(-8.8, 0.02, -11.0), {}, "res://scenes/enemies/%s.tscn" % who)
		_put(player, Vector3(19.0, 0.1, -9.0))
		f.target = player
		f.notice()
		for m in f.def.moves:
			f.blocked[m.id] = true
		f.brain_on = true
		held[who] = false
		var ticks := 0
		while f.global_position.x < -5.0 and ticks < 300:
			player.velocity = Vector3.ZERO
			await physics_frame
			ticks += 1
			held[who] = held[who] or (f.is_on_wall() and f.global_position.y < 0.1)
		took[who] = ticks
		await _crowd_free([f])
	_check("the hall: whoever comes to the side of a ramp's low end steps up onto it and goes on", took.values().all(func(t: int) -> bool: return t > 10 and t < 150), [took, held])


## Something stands in their way that their paths know nothing of. In the open: round it. All across the ramp up to you: up by the other one, and what stood there is
## forgotten after a while. No way round at all: they go on trying the one they have.
func _other_ways(player) -> void:
	var took := {}
	var crate := _in_the_way(Vector3(0, 0.75, -44.0), Vector3(1.0, 1.5, 7.0))
	for who: String in ["potluck", "headless_chicken", "milk_teeth", "tenpin", "sidekick"]:
		var f = await _comes(player, who, Vector3(-8.0, 0.02, -44.0), Vector3(14.0, 0.1, -44.0))
		took[who] = await _gets(player, f, Vector3(14.0, 0.1, -44.0), func() -> bool: return f.global_position.x > 3.0, 720)
		await _crowd_free([f])
	crate.queue_free()
	_check("the hall: a crate stands in their way that isn't on their map: they go round it", took.values().all(func(t: int) -> bool: return t > 20 and t < 720), took)
	var stand := Vector3(40.0, 5.1, 14.0)   # (a metre off where they can walk: up there something stands beside you)
	var on_foot := {"jumps_floors": 0.0, "walk_speed": 12.5}   # (else some leap over it; and as fast as the quickest: it's a long way)
	var below := Vector3(39.0, 0.02, 44.0)
	took.clear()
	for who: String in ["headless_chicken", "tenpin"]:
		var f = await _comes(player, who, below, stand, on_foot)
		took[who] = await _gets(player, f, stand, func() -> bool: return f.global_position.z < 20.0, 400)
		await _crowd_free([f])
	_check("the hall: up a ramp to you in one go, also when you stand a little off where they can walk", took.values().all(func(t: int) -> bool: return t > 60 and t < 200), took)
	var wall := _in_the_way(Vector3(39.0, 4.0, 30.0), Vector3(26.0, 9.0, 1.0))
	took.clear()
	var known := {}
	var last
	for who: String in ["headless_chicken", "tenpin"]:
		last = await _comes(player, who, below, stand, on_foot)
		took[who] = await _gets(player, last, stand, func() -> bool: return last.global_position.y > 4.5 and last.global_position.z < 26.0, 1500)
		await _gets(player, last, stand, func() -> bool: return not last.mover.nav.knows_better(), 420)
		known[who] = last.mover.nav.knows_better()
		await _crowd_free([last])
	_check("the hall: the ramp up to you is blocked: they come up the other one, 80 m away, and forget what blocked it", took.values().all(func(t: int) -> bool: return t > 300 and t < 1500)
		and not known.values().has(true), [took, known])
	var other := _in_the_way(Vector3(39.0, 4.0, -30.0), Vector3(26.0, 9.0, 1.0))
	last = await _comes(player, "headless_chicken", below, stand, on_foot)
	var there: int = await _gets(player, last, stand, func() -> bool: return last.global_position.z < -29.0 and last.global_position.y > 1.5, 1500)
	await _gets(player, last, stand, func() -> bool: return false, 60)
	var tries: Vector3 = last.global_position
	other.queue_free()
	var free: int = await _gets(player, last, stand, func() -> bool: return last.global_position.y > 4.5, 600)
	_check("the hall: both ramps are blocked: they try the other one too, go on trying, and come up as soon as one is free", there < 1500 and tries.z < -25.0 and tries.y < 4.0 and free < 600, [there, tries, free])
	wall.queue_free()
	await _crowd_free([last])


func _in_the_way(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.SOLID
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	b.add_child(c)
	root.add_child(b)
	b.global_position = at
	return b


# One of them, without its attacks, on its way to you.
func _comes(player, who: String, from: Vector3, you: Vector3, def_values := {}):
	var f = _spawn_fighter(from, def_values, "res://scenes/enemies/%s.tscn" % who)
	_put(player, you)
	f.target = player
	f.notice()
	for m in f.def.moves:
		f.blocked[m.id] = true
	f.brain_on = true
	await _frames(1)
	return f


# Ticks until it's there; you stay where you are.
func _gets(player, f, you: Vector3, there: Callable, most: int) -> int:
	for i in most:
		if there.call():
			return i
		player.global_position = you
		player.velocity = Vector3.ZERO
		await physics_frame
	return most


func _hall() -> void:
	var player = await _switch_mode(HALL, 20)
	var arena: Node = root.find_children("*", "PickArena", true, false)[0]
	arena.lineups.assign([load(LINEUP)])
	player.invulnerable = true
	seed(3)
	arena.bring(0)
	await _frames(60)
	var them: Array = arena.find_children("*", "Fighter", true, false)
	var was := {}
	var worst := {"in one place, seconds": 0.0, "lowest": 0.0, "highest": 0.0, "furthest": 0.0}
	var stays := {}
	var near := []
	var a := 0.0
	player.global_position = Vector3(0, 0.1, 22.0)
	for i in 720:
		var at := Vector3(sin(a), 0, cos(a)) * 22.0
		var way := Vector3(cos(a), 0, -sin(a))
		player.velocity = way * RUN + Vector3(at.x - player.global_position.x, 0, at.z - player.global_position.z) * 4.0
		player.rotation.y = atan2(-way.x, -way.z)
		a += RUN / 60.0 / 22.0
		await physics_frame
		near.append(_living(them).filter(func(f) -> bool: return f.global_position.distance_to(player.global_position) < 30.0).size())
		for f in _living(them):
			var p: Vector3 = f.global_position
			worst["lowest"] = minf(worst["lowest"], p.y)
			worst["highest"] = maxf(worst["highest"], p.y)
			worst["furthest"] = maxf(worst["furthest"], Vector2(p.x, p.z).length())
			if not was.has(f) or p.distance_to(was[f]) > 1.5:
				was[f] = p
				stays[f] = 0
			stays[f] += 1
			worst["in one place, seconds"] = maxf(worst["in one place, seconds"], snappedf(stays[f] / 60.0, 0.1))
	var all_near: float = near.reduce(func(sum: float, n: int) -> float: return sum + n, 0.0) / near.size()
	_check("potluck: six in the hall for twelve seconds: all still there, none stuck, none out of it, and they keep after you", them.size() == 6 and _living(them).size() == 6 and worst["in one place, seconds"] < 3.5 and worst["lowest"] > -1.0 and worst["furthest"] < 60.0 and all_near > 2.5, [worst, "near you: %.1f of 6" % all_near])
	# Dead, all six; again (Home): not one thing of theirs is left. And after Retry.
	var left := {}
	for by: String in ["Home", "Retry"]:
		them = arena.find_children("*", "Fighter", true, false)
		for f in them:
			_hit(f, "shot", 500.0)
		await _frames(90)
		var had := _things().size()
		if by == "Home":
			arena.bring(0)
		else:
			arena = arena.retry()
		await _frames(4)
		left[by] = [had, _things().size()]
		if by == "Home":
			await _frames(30)
	_check("potluck: all six dead, then Home or Retry: nothing that fell out of them is left", left.values().all(func(n: Array) -> bool: return n[0] >= 6 * (THINGS + 1) - 6 and n[1] == 0), left)
	await _low_edges(player, arena)
	await _other_ways(player)
	player.invulnerable = false
	await _mode_back()
