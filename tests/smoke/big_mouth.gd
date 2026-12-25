extends "res://tests/helpers/comic_suite.gd"
## Big Mouth: a pair of lips on two legs. It goes to its place, stands there and spits one slow lump at a time; sent back, it chokes on it.

const MOUTH := "res://scenes/enemies/big_mouth.tscn"
const LINEUP := "res://resources/lineups/big_mouth.tres"
const FORWARD := Vector3.FORWARD
const HALL := 34


func sections() -> Array:
	return [
		section("bigmouth", "Big Mouth: eight go to their places, plant their feet and stay there; what they cost you standing still and running past", func() -> void: await _eight(_p())).on_main(),
		section("bigmouthspit", "Big Mouth: one lump, the one who stands or runs straight on gets it, a turn or a guard is enough", func() -> void: await _spits(_p())).on_main(),
		section("bigmouthback", "Big Mouth: its lump sent back flies home from every side, and it chokes on it, on its back, kicking", func() -> void: await _chokes(_p())).on_main(),
		section("bigmouthdead", "Big Mouth: any one blow kills it, its body stays, bleeds teeth and bursts", func() -> void: await _dies(_p())).on_main(),
		section("bigmouthhall", "Big Mouth: all eight in the hall while you run your rounds: none gets stuck or falls out", func() -> void: await _hall()).on_main(),
	]


func _living(them: Array) -> Array:
	return them.filter(func(f) -> bool: return is_instance_valid(f) and not f.health.is_dead)


func _gone(them: Array) -> void:
	for f in them:
		if is_instance_valid(f):
			f.queue_free()
	Volley.clear_all(tree)
	await _frames(2)


func _lumps() -> Array:
	return root.find_children("*", "Shot", true, false).filter(func(s) -> bool: return not s.ended)


## The lump it spits now (it only does what you tell it). Null: none came.
func _lump_of(f):
	if not _does(f, &"spit"):
		return null
	var out := [null]
	await _until(func() -> bool:
		for s in _lumps():
			if s.shooter == f:
				out[0] = s
		return out[0] != null, 90)
	return out[0]


## One of them in its place `gap` metres ahead of you.
func _one(player, gap: float):
	player.rotation.y = 0.0
	var f = await _meet(player, MOUTH, gap)
	f.mover.planted = true
	return f


func _eight(player) -> void:
	seed(5)
	await _start(player)
	var most_health: float = player.max_health
	var lost := [0.0]
	var hurts := func(amount: float) -> void: lost[0] += amount
	player.hurt.connect(hurts)
	player.max_health = 100000.0
	player.health = 100000.0
	var them := []
	for i in 8:
		var f = _spawn_fighter(player.global_position + FORWARD.rotated(Vector3.UP, deg_to_rad(-70.0 + 20.0 * i)) * (44.0 + 3.0 * (i % 3)), {}, MOUTH)
		f.rng.seed = 7 + i
		f.target = player
		them.append(f)
	await _frames(2)
	for f in them:
		f.brain_on = true
		f.notice()

	# You stand there: they come, each to its place, and stay in it.
	var fastest := [0.0]
	await _run(player, FORWARD, 6.0, 0.0, func(_i: int) -> void:
		for f in them:
			fastest[0] = maxf(fastest[0], Vector2(f.velocity.x, f.velocity.z).length()))
	var off := them.map(func(f) -> float: return snappedf(f.global_position.distance_to(player.global_position), 0.1))
	var stand := them.map(func(f) -> Vector3: return f.global_position)
	lost[0] = 0.0
	var at_once := [0]
	var died_in := [-1.0]
	await _run(player, FORWARD, 14.0, 0.0, func(i: int) -> void:
		at_once[0] = maxi(at_once[0], them.filter(func(f) -> bool: return f.move != null and f.stage != Fighter.Stage.RECOVER).size())
		if died_in[0] < 0.0 and lost[0] >= 100.0:
			died_in[0] = i / 60.0)
	var stirred: Array = range(8).map(func(i: int) -> float: return snappedf(them[i].global_position.distance_to(stand[i]), 0.01))
	var gaps: Array = them.map(func(f) -> float: return them.filter(func(o) -> bool: return o != f).map(func(o) -> float: return snappedf(o.global_position.distance_to(f.global_position), 0.1)).min())
	var said := {"off": off, "fastest": snappedf(fastest[0], 0.1), "stirred": stirred, "from each other": gaps, "100 lost after": died_in[0], "lost in 14 s": lost[0], "spitting at once": at_once[0]}
	_check("big mouth: they waddle to a place 14 to 24 metres from you, plant their feet and stay there", off.all(func(d: float) -> bool: return d > 10.0 and d < 25.0) and fastest[0] > 7.0 and fastest[0] < 9.0 and stirred.max() < 0.05, said)
	_check("big mouth: each has room of its own", gaps.min() > 1.9, said)
	_check("big mouth: stand still among the eight and you're dead in 6 to 13 seconds, a few of them spitting at once", died_in[0] > 6.0 and died_in[0] < 13.0 and at_once[0] >= 2 and at_once[0] <= them[0].def.take_turns, said)

	# You come right up to them: they don't mind.
	_put(player, them[3].global_position + Vector3(0, 0.1, 2.5))
	await _run(player, FORWARD, 1.5, 0.0)
	_check("big mouth: right in front of one, it still stands there", them[3].global_position.distance_to(stand[3]) < 0.05 and them[3].mover.planted, them[3].global_position.distance_to(stand[3]))

	# Eight of them, you run about among them at your speed, turning as one does.
	lost[0] = 0.0
	var way := [FORWARD]
	_put(player, HERE)
	for part in 60:
		way[0] = way[0].rotated(Vector3.UP, 0.32 * (1.0 if part / 8 % 2 == 0 else -1.0))
		if player.global_position.distance_to(HERE) > 26.0:
			way[0] = way[0].lerp(player.global_position.direction_to(HERE + Vector3(0, 0, -8)), 0.5).normalized()
		await _run(player, way[0], 0.25, RUN)
	_check("big mouth: running about among them for 15 seconds costs you a few lumps at most", lost[0] <= 40.0, lost[0])

	# You go a long way off: they come after you. Behind a wall: they look for another place.
	_put(player, HERE + Vector3(0, 0, 60))
	await _run(player, FORWARD, 9.0, 0.0)
	var now := them.map(func(f) -> float: return snappedf(f.global_position.distance_to(player.global_position), 0.1))
	_check("big mouth: you're far off: they come after you to a new place", now.max() < 27.0, now)
	await _gone(them.slice(1))
	var f = them[0]
	await _until(func() -> bool: return f.mover.planted, 300)
	stand[0] = f.global_position
	var wall := _test_box(player.global_position.lerp(f.global_position, 0.3) + Vector3(0, 2, 0), Vector3(5, 5, 5))
	var left := await _until(func() -> bool: return f.global_position.distance_to(stand[0]) > 3.0 and not f.mover.planted, 300)
	wall.queue_free()
	await _until(func() -> bool: return f.mover.planted and f.sees(player), 180)
	_check("big mouth: something between you and it: it leaves its place, and stands again where it sees you", left and f.mover.planted and f.sees(player), [left, f.mover.planted, f.sees(player)])
	await _gone([f])

	# A fence it can't get over, but sees you across: it spits from there.
	_put(player, HERE)
	var fence := _test_box(HERE + FORWARD * 27.0 + Vector3(0, 0.5, 0), Vector3(60, 1.2, 1))
	f = _spawn_fighter(HERE + FORWARD * 33.0, {}, MOUTH)
	f.target = player
	await _frames(2)
	f.mover._mine = 0.0
	f.brain_on = true
	f.notice()
	var spat := await _until(func() -> bool: return not _lumps().is_empty(), 600)
	_check("big mouth: a fence it can't get over: it stands there and spits across it", spat and f.mover.planted and f.global_position.distance_to(player.global_position) > 25.0, [spat, f.mover.planted, f.global_position - player.global_position])
	fence.queue_free()
	await _gone([f])

	# Set to stand far off, it does, and spits from there.
	f = _spawn_fighter(HERE + FORWARD * 70.0, {}, MOUTH)
	f.target = player
	await _frames(2)
	f.mover.stands_from = 50.0
	f.mover.stands_to = 55.0
	f.brain_on = true
	f.notice()
	var from_there := await _until(func() -> bool: return not _lumps().is_empty(), 900)
	var far_off: float = f.global_position.distance_to(player.global_position)
	await _frames(120)
	_check("big mouth: set to stand 50 metres off, it stays there and spits from there", from_there and f.mover.planted and far_off > 45.0 and f.global_position.distance_to(player.global_position) > 45.0, [from_there, f.mover.planted, far_off])
	await _gone([f])
	player.hurt.disconnect(hurts)
	player.max_health = most_health
	player.health = most_health
	await _over(player)


func _spits(player) -> void:
	await _start(player)
	var got := {}
	for does: String in ["stands", "runs past it", "runs away", "turns left", "turns right", "guards"]:
		_put(player, HERE)
		await _hitstop_over()
		var f = await _one(player, 18.0)
		var way: Vector3 = {"runs away": Vector3.BACK, "stands": FORWARD, "guards": FORWARD}.get(does, Vector3.RIGHT)
		var pace := 0.0 if way == FORWARD else RUN
		if pace > 0.0:
			_put(player, HERE - way * RUN * (2.3 if does == "runs past it" else 0.5))
			await _run(player, way, 0.5, pace)
		player.health = player.max_health
		_does(f, &"spit")
		var seen := {"open": 0.0, "lumps": 0, "speed": 0.0, "guarded": false}
		var got_on := await _run(player, way, 2.9, pace, func(i: int) -> void:
			seen["open"] = maxf(seen["open"], f.get_node("Body/Rig/Middle/UpperJaw").rotation.x + absf(f.get_node("Body/Rig/Middle/LowerJaw").rotation.x))
			var all := _lumps()
			seen["lumps"] = maxi(seen["lumps"], all.size())
			for s in all:
				seen["speed"] = maxf(seen["speed"], s.velocity.length())
				if does == "guards" and not s.is_parried and s.global_position.distance_to(player.global_position + Vector3.UP) < 3.6:
					player.sword.force_guard = true
					seen["guarded"] = true
			if i > 60 and does.begins_with("turns"):
				player.velocity = way.rotated(Vector3.UP, 0.9 if does == "turns left" else -0.9) * RUN)
		player.sword.force_guard = false
		got[does] = {"lost": player.max_health - player.health, "pace": snappedf(got_on, 0.1), "dead": f.health.is_dead}.merged(seen)
		await _gone([f])
		await _frames(5)
	_check("big mouth: it opens over ninety degrees and spits one slow lump", got.values().all(func(g: Dictionary) -> bool: return g["open"] > PI * 0.5 and g["lumps"] == 1) and got["stands"]["speed"] > 12.0 and got["stands"]["speed"] < 18.0, got)
	_check_all("big mouth: stand there, or run straight past it, and you have it in your face; turn or guard, and you haven't", {"stands": got["stands"]["lost"] == 10.0, "runs past it": got["runs past it"]["lost"] == 10.0,
		"turns left": got["turns left"]["lost"] == 0.0, "turns right": got["turns right"]["lost"] == 0.0, "guards": got["guards"]["lost"] == 0.0 and got["guards"]["guarded"]}, got)
	_check("big mouth: it takes no speed from you", got["runs past it"]["pace"] > 14.0 and got["runs past it"]["lost"] > 0.0, got["runs past it"])
	_check("big mouth: guarded, its lump goes back and it's dead", got["guards"]["dead"], got["guards"])

	# Through its friends, and into a wall.
	_put(player, HERE)
	player.health = player.max_health
	var f = await _one(player, 18.0)
	var friend = await _one(player, 9.0)
	var full: float = friend.health.health
	var spat: bool = await _lump_of(f) != null
	await _run(player, FORWARD, 1.6, 0.0)
	_check("big mouth: its lump goes through the others and does them nothing", spat and friend.health.health == full and player.health < player.max_health, [friend.health.health, player.max_health - player.health])
	friend.queue_free()
	player.health = player.max_health
	var wall := _test_box(HERE + Vector3(0, 2, -8), Vector3(8, 5, 0.5))
	await _frames(3)
	var marks: int = root.get_node("Fx").blood.pools.size()
	f.def = f.def.duplicate()
	for m in f.moves:
		m.needs_sight = false
	spat = await _lump_of(f) != null
	await _until(func() -> bool: return _lumps().is_empty(), 120)
	await _frames(3)
	_check("big mouth: on a wall it splats, and leaves a stain", spat and player.health == player.max_health and root.get_node("Fx").blood.pools.size() > marks, [spat, player.max_health - player.health, root.get_node("Fx").blood.pools.size() - marks, f.global_position, player.global_position])

	# Popped by your shotgun: its slime comes out right there.
	var popped = await _lump_of(await _one(player, 20.0))
	await _frames(15)
	var there: Vector3 = popped.global_position
	popped.pop()
	_check("big mouth: a lump your shotgun pops ends where it was", popped.ended and popped.ended_at.is_equal_approx(there), [popped.ended_at, there])
	wall.queue_free()
	await _gone([f])
	await _over(player)


func _chokes(player) -> void:
	await _start(player)
	player.invulnerable = true
	# From where you like, looking where you like: it flies home.
	var home := {}
	for c: Array in [[2.5, 0.0], [6.0, 0.6], [6.0, -0.6], [12.0, 0.9], [12.0, 0.0], [18.0, -0.9], [18.0, 1.2], [25.0, 0.5], [25.0, -1.2]]:
		_put(player, HERE)
		await _hitstop_over()
		var f = await _one(player, c[0])
		var s = await _lump_of(f)
		if s == null:
			home[c] = "no lump"
			continue
		await _until(func() -> bool: return _lumps().is_empty() or s.global_position.distance_to(player.global_position + Vector3.UP * 1.2) < 2.2, 150)
		if not is_instance_valid(s) or s.ended:   # (right in front of its lips it's at you at once)
			home[c] = "it was gone"
			continue
		s.parry((f.global_position + Vector3.UP - s.global_position).normalized().rotated(Vector3.UP, c[1]), 1.5, 1.0, player)
		var t := 0
		while t < 90 and not f.health.is_dead:
			await physics_frame
			t += 1
		home[c] = snappedf(t / 60.0, 0.01) if f.health.is_dead else INF
		await _frames(2)
		var after = f.get_node("AfterDeath")
		if not after.on:
			home[c] = "it didn't choke"
		await _gone([f])
		root.get_node("Fx").clear()
	_check("big mouth: its lump sent back flies home from 2.5 to 25 metres off, however crooked you send it, in under a second", home.values().all(func(t) -> bool: return t is float and t < 0.8), home)

	# With your own fist, looking past it.
	var hit := {}
	for off: float in [-0.35, 0.0, 0.35]:
		_put(player, HERE)
		await _hitstop_over()
		var f = await _one(player, 16.0)
		_aim_at(player, HERE + Vector3(0, 1.4, -10).rotated(Vector3.UP, off))
		var s = await _lump_of(f)
		await _until(func() -> bool: return _lumps().is_empty() or s.global_position.distance_to(player.camera.global_position) < 2.8, 150)
		player.fist.punch()
		await _until(func() -> bool: return f.health.is_dead, 60)
		hit[off] = f.health.is_dead
		await _gone([f])
		root.get_node("Fx").clear()
	_check("big mouth: punched back with your fist, looking twenty degrees past it, it still gets its lump", hit.values().all(func(yes: bool) -> bool: return yes), hit)

	# The way it goes.
	_put(player, HERE)
	var f = await _one(player, 10.0)
	var s = await _lump_of(f)
	s.parry(FORWARD, 1.5, 1.0, player)
	var rig = f.get_node("Body/Rig")
	var opened := [0.0]
	await _until(func() -> bool:
		opened[0] = maxf(opened[0], rig.upper.rotation.x)
		return f.health.is_dead, 60)
	await _until(func() -> bool: return f.get_node("AfterDeath").on, 5)
	var for_s: float = f.get_node("AfterDeath").left()
	var b = load("res://scripts/fx/dead/dead_bodies.gd").all.back()
	var up := []
	const ON_ITS_BACK := 95   # (ticks: from here on its kicks count)
	var kicks := [0, 0]
	var was := {}
	var lump_seen := [0]
	var lowest := [9.0]
	var t := 0
	while is_instance_valid(f) and t < 400:
		await physics_frame
		t += 1
		if not is_instance_valid(f) or not is_instance_valid(b):
			break
		var trunk = b.first
		up.append(trunk.middle().y - HERE.y)
		for sk in trunk.skins:
			if is_instance_valid(sk) and sk.mesh == rig.lump_mesh.mesh and sk.global_position.distance_to(trunk.middle()) < 1.0:
				lump_seen[0] += 1
		if t > ON_ITS_BACK:   # (on its back: each foot, up and down)
			for i in 2:
				var foot: float = rig._legs[i][1].global_position.y
				var rises: bool = foot > was.get(i, foot)
				if was.has("up%d" % i) and was["up%d" % i] != rises:
					kicks[i] += 1
				was["up%d" % i] = rises
				was[i] = foot
			lowest[0] = minf(lowest[0], rig.lower.global_position.y - HERE.y)
	var lies := up.slice(100)
	var said := {"for": snappedf(for_s, 0.01), "really": snappedf(t / 60.0, 0.01), "it opened for it": snappedf(opened[0], 0.01), "ticks with the lump in it": lump_seen[0], "middle, standing": up[20] if up.size() > 20 else -1.0,
		"middle, lying": [lies.min(), lies.max()] if not lies.is_empty() else [], "kicks turned": kicks, "axle at the lowest": lowest[0]}
	_check("big mouth: it opens up for its lump, keeps it in its mouth, and takes about three seconds to die of it", opened[0] > 0.6 and lump_seen[0] > 100 and t / 60.0 > 2.2 and t / 60.0 < 4.6, said)
	_check("big mouth: it falls flat on its back and kicks both legs there, again and again", up.size() > 100 and up[20] > 0.8 and lies.max() < 0.95 and lies.min() > 0.2 and kicks.min() >= 4 and kicks.min() >= 4.5 * (t - ON_ITS_BACK) / 60.0, said)   # (it has 2.5 to 3.8 s to die: the longer, the more kicks)
	await _frames(40)
	_check("big mouth: then it lies there, and hitting it goes on", is_instance_valid(b) and b.pieces.size() >= 4 and not is_instance_valid(f) and await _shot_to_bits(player, b) >= 1, "")

	# You don't wait for the end of it.
	f = await _one(player, 6.0)
	s = await _lump_of(f)
	s.parry(FORWARD, 1.5, 1.0, player)
	await _until(func() -> bool: return f.health.is_dead, 60)
	await _frames(100)
	b = load("res://scripts/fx/dead/dead_bodies.gd").all.back()
	var on: bool = f.get_node("AfterDeath").on
	_fire_bullet(player, b.first.middle() + Vector3(0, 2, 0), Vector3.DOWN, 10.0)
	await _frames(12)
	_check("big mouth: hit while it kicks, it's over at once", on and not is_instance_valid(f) and is_instance_valid(b), [on, is_instance_valid(f)])

	# Another one stands in the way: that one gets it. The one it came from is gone: on it flies, and that's the end of it.
	root.get_node("Fx").clear()
	f = await _one(player, 18.0)
	var other = await _one(player, 9.0)
	s = await _lump_of(f)
	await _until(func() -> bool: return _lumps().is_empty() or s.global_position.distance_to(player.global_position) < 4.0, 120)
	s.parry(FORWARD, 1.5, 1.0, player)
	await _until(func() -> bool: return other.health.is_dead, 60)
	_check("big mouth: another of them in the way swallows it instead", other.health.is_dead and not f.health.is_dead and other.get_node("AfterDeath").on, [other.health.is_dead, f.health.is_dead])
	other.queue_free()
	s = await _lump_of(f)
	f.free()
	s.parry(FORWARD, 1.5, 1.0, player)
	var there := _lumps().size()
	await _until(func() -> bool: return _lumps().is_empty(), 300)
	_check("big mouth: nobody left to go back to: it flies on, and ends", there == 1 and _lumps().is_empty(), there)
	await _gone([])
	player.invulnerable = false
	await _over(player)


func _dies(player) -> void:
	await _start(player)
	player.invulnerable = true
	var bodies: Script = load("res://scripts/fx/dead/dead_bodies.gd")
	var said := {}
	var good := {}
	for kind: StringName in [&"sword", &"shot", &"punch", &"slam", &"explosion"]:
		root.get_node("Fx").clear()
		await _frames(3)
		var had := _teeth()
		var f = await _one(player, 6.0)
		_combat().strike(f, kind, 4.0, _combat().center(f))
		var died: bool = f.health.is_dead
		await _until(func() -> bool: return not bodies.all.is_empty(), 60)
		var b = bodies.all.back() if not bodies.all.is_empty() else null
		var teeth := _teeth() - had
		var pieces: int = b.pieces.size() if b != null else 0
		await _frames(50)
		var low: float = b.first.middle().y - HERE.y if is_instance_valid(b) and is_instance_valid(b.first) else -1.0
		var stayed := is_instance_valid(b)
		had = _teeth()
		var bits := await _shot_to_bits(player, b) if stayed else 0
		var more := _teeth() - had
		await _frames(30)
		said[kind] = {"dead": died, "pieces": pieces, "teeth": teeth, "lies at": snappedf(low, 0.01), "shots till it bursts": bits, "teeth out of the dead one": more, "still here": is_instance_valid(f)}
		good[kind] = died and pieces >= 4 and teeth >= 3 and stayed and bits >= 2 and bits <= 8 and more >= 3 and not is_instance_valid(f) and low > 0.0 and low < 1.6
	_check_all("big mouth: a cut, a shot, a punch, a slam, an explosion: any one of them kills it; its body stays, and teeth fly out of it till it bursts", good, said)
	await _frames(60 * 4)
	_check("big mouth: its teeth are gone after a while", _teeth() == 0, _teeth())

	# Cut in the slow motion of a dash slash it stands there a good while before it comes apart: it still has its teeth.
	root.get_node("Fx").clear()
	var slow = await _one(player, 6.0)
	var now = load("res://scripts/combat/strike.gd").new()
	now.cut = load("res://scripts/combat/blade_cut.gd").make(_combat().center(slow), Vector3.UP, Vector3.RIGHT, Color.WHITE)
	now.cut.together = load("res://scripts/combat/blade_cut.gd").Together.new()
	_combat().strike(slow, &"punch", 9.0, _combat().center(slow), now)
	var stood := 0
	while bodies.all.is_empty() and stood < 400:
		Engine.time_scale = 0.2   # (each frame: the hit's own freeze puts it back)
		await process_frame
		stood += 1
	Engine.time_scale = 1.0
	await _frames(60)
	var out := _teeth()
	var bits_of_it := await _shot_to_bits(player, bodies.all.back()) if not bodies.all.is_empty() else 0
	_check("big mouth: cut in slow motion, it stands there for long, and there are still teeth in it after that", stood > 60 and bits_of_it >= 2 and _teeth() - out >= 3, [stood, bits_of_it, _teeth() - out])

	# With what you hold: one swing, one shot of the pistol.
	var one := {}
	bodies.clear()
	var f = await _one(player, 2.0)
	_aim_at(player, f.global_position + Vector3(0, 1.2, 0))
	player.sword.slash()
	await _until(func() -> bool: return f.health.is_dead, 60)
	one["sword"] = f.health.is_dead
	await _hitstop_over()
	await _frames(20)
	one["cut in two"] = not bodies.all.is_empty() and bodies.all.back().pieces.size() >= 5
	f = await _one(player, 12.0)
	await _hold_weapon(player, Weapons.slot_of(&"pistol"))
	_aim_at(player, f.global_position + Vector3(0, 1.2, 0))
	await _frames(20)
	player.gun.try_fire()
	await _until(func() -> bool: return f.health.is_dead, 60)
	one["pistol"] = f.health.is_dead
	await _gone([f])
	f = await _one(player, 8.0)
	f.get_node("Body/Rig").gape = 1.0
	await _frames(3)
	_fire_bullet(player, HERE + Vector3(0, 1.25, 0), FORWARD, 10.0)
	await _until(func() -> bool: return f.health.is_dead, 30)
	one["a shot into its open mouth"] = f.health.is_dead
	_check_all("big mouth: one swing of your sword, one shot of your pistol, a shot right into its open mouth", one, one)
	await _gone([f])
	bodies.clear()
	player.invulnerable = false
	await _over(player)


func _teeth() -> int:
	var tooth: Mesh = load("res://assets/models/big_mouth/tooth.res")
	return root.find_children("*", "MeshInstance3D", true, false).filter(func(m) -> bool: return m.mesh == tooth).size()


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
	var still := {}
	var spat := {}
	var worst := {"walking on the spot": 0, "lowest": 0.0, "furthest": 0.0}
	var a := [0.0]
	player.global_position = Vector3(0, 0.1, 22.0)
	for i in 720:
		var at := Vector3(sin(a[0]), 0, cos(a[0])) * 22.0
		var way := Vector3(cos(a[0]), 0, -sin(a[0]))
		player.velocity = way * RUN + Vector3(at.x - player.global_position.x, 0, at.z - player.global_position.z) * 4.0
		player.rotation.y = atan2(-way.x, -way.z)
		a[0] += RUN / 60.0 / 22.0
		await physics_frame
		for f in _living(them):
			if f.move != null:
				spat[f] = true
			var d: float = f.global_position.distance_to(was.get(f, Vector3.INF))
			still[f] = still.get(f, 0) + 1 if d < 0.01 and not f.mover.planted and f.move == null and f.situation == &"fight" else 0
			was[f] = f.global_position
			worst["walking on the spot"] = maxi(worst["walking on the spot"], still[f])
			worst["lowest"] = minf(worst["lowest"], f.global_position.y)
			worst["furthest"] = maxf(worst["furthest"], f.global_position.distance_to(player.global_position))
	_check("big mouth: eight of them in the hall, and most of them have spat at you", them.size() == 8 and _living(them).size() == 8 and spat.size() >= 5, [them.size(), spat.size()])
	_check("big mouth: none of them gets stuck there or falls out", worst["walking on the spot"] < 90 and worst["lowest"] > -1.0 and worst["furthest"] < 90.0, worst)
	player.invulnerable = false
	await _mode_back()
