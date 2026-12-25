extends "res://tests/helpers/comic_suite.gd"
## Heartthrob: a ribcage that runs circles round you and throws its heart. That beats faster and faster and blows up; sent back, it blows them up.

const THROB := "res://scenes/enemies/heartthrob.tscn"
const LINEUP := "res://resources/lineups/heartthrob.tres"
const HEART := "res://resources/enemies/heartthrob/heart.tres"
const FORWARD := Vector3.FORWARD
const HALL := 34


func sections() -> Array:
	return [
		section("heartthrob", "Heartthrob: eight run circles round you, keep up with you, and you catch one; what they cost you", func() -> void: await _eight(_p())).on_main(),
		section("heartthrobcrowd", "Heartthrob: twenty of them throw more than eight, never more hearts out than their number says; you see each of them", func() -> void: await _twenty(_p())).on_main(),
		section("heartthrobheart", "Heartthrob: it opens up and throws its heart: that bounces, rolls, beats and blows up in time; shot in the air it does nothing", func() -> void: await _throws(_p())).on_main(),
		section("heartthrobback", "Heartthrob: its heart sent back, in the air and off the floor, blows up a pack of them and not you", func() -> void: await _back(_p())).on_main(),
		section("heartthrobpack", "Heartthrob: sent back into them as they run round you it gets them too, and the ones you sent back don't count", func() -> void: await _back_into_a_running_pack(_p())).on_main(),
		section("heartthrobdead", "Heartthrob: any one blow kills it, it comes apart, its heart beats on and stops, you kick it, it bursts", func() -> void: await _dies(_p())).on_main(),
		section("heartthrobhall", "Heartthrob: all eight in the hall while you run your rounds: none gets stuck or falls out", func() -> void: await _hall()).on_main(),
		section("heartthrobledge", "Heartthrob: you up on the gallery, beside its ramp, by a wall: they come, and none of them stands about", func() -> void: await _ledge()).on_main(),
	]


func _living(them: Array) -> Array:
	return them.filter(func(f) -> bool: return is_instance_valid(f) and not f.health.is_dead)


func _gone(them: Array) -> void:
	for f in them:
		if is_instance_valid(f):
			f.queue_free()
	Volley.clear_all(tree)
	await _frames(2)


func _hearts() -> Array:
	return root.find_children("*", "Shot", true, false).filter(func(s) -> bool: return not s.ended)


## From now on this share of their hearts comes down in your way (HeartthrobBomb, In Your Way). Below 0: as it's made.
func _in_your_way(share: float) -> void:
	var scene: PackedScene = load("res://scenes/enemies/bodies/heartthrob_bomb.tscn")
	if share >= 0.0:
		var bomb := scene.instantiate()
		bomb.set("in_your_way", share)
		scene = PackedScene.new()
		scene.pack(bomb)
		bomb.free()
	load(HEART).set("look", scene)


## How often one of them is nearer than 0.7 metres to another: [such moments, all of them].
func _inside_each_other(them: Array, so_far: Array) -> void:
	for f in them:
		so_far[1] += 1
		if them.any(func(o) -> bool: return o != f and o.global_position.distance_to(f.global_position) < 0.7):
			so_far[0] += 1


## One of them `gap` metres ahead of you that stands where it is and only does what you tell it.
func _one(player, gap: float):
	player.rotation.y = 0.0
	var f = await _meet(player, THROB, gap)
	f.def = f.def.duplicate()
	f.def.circle_speed = 0.0
	f.def.walk_speed = 0.0
	f.get_node("Body/Rig").heart_grown = 1.0
	await _until(func() -> bool: return f.mover.allows(f, f.moves.filter(func(m) -> bool: return m.id == &"throw")[0]), 120)   # (they throw a while apart, whoever threw last)
	return f


## The heart it throws now. Null: none came.
func _heart_of(f):
	if not _does(f, &"throw"):
		return null
	var out := [null]
	await _until(func() -> bool:
		for s in _hearts():
			if s.shooter == f:
				out[0] = s
		return out[0] != null, 60)
	return out[0]


## Waits till that heart is gone, or `sooner` says so. Is it gone?
func _ends(s, most: int, sooner := Callable()) -> bool:
	for i in most:
		if not is_instance_valid(s) or s.ended:
			return true
		if sooner.is_valid() and sooner.call():
			return false
		await physics_frame
	return false


func _off(player, f) -> float:
	return Vector2(f.global_position.x - player.global_position.x, f.global_position.z - player.global_position.z).length()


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
		var f = _spawn_fighter(player.global_position + FORWARD.rotated(Vector3.UP, deg_to_rad(-70.0 + 20.0 * i)) * (20.0 + 3.0 * (i % 3)), {}, THROB)
		f.rng.seed = 7 + i
		f.target = player
		them.append(f)
	await _frames(2)
	for f in them:
		f.brain_on = true
		f.notice()

	# You stand there: round you they go, in their circle.
	await _run(player, FORWARD, 3.0, 0.0)
	lost[0] = 0.0
	var off := []
	var pace := []
	var round_ := {}
	var most := [0]
	var died_in := [-1.0]
	var in_you := [0, 0]
	var lay := {}
	var limit: int = them[0].mover.hearts_out
	await _run(player, FORWARD, 12.0, 0.0, func(i: int) -> void:
		most[0] = maxi(most[0], _hearts().size())
		if died_in[0] < 0.0 and lost[0] >= 100.0:
			died_in[0] = i / 60.0
		for h in _hearts():
			if h.stayed and h.global_position.distance_to(player.global_position) < 6.0:
				lay[h] = true
		if i % 10 == 0:
			_inside_each_other(them, in_you)
			for f in them:
				off.append(_off(player, f))
				pace.append(Vector2(f.velocity.x, f.velocity.z).length())
				var to: Vector3 = f.global_position - player.global_position
				var before: Vector3 = round_.get(f, [to, 0.0])[0]
				round_[f] = [to, round_.get(f, [to, 0.0])[1] + absf(Vector3(before.x, 0, before.z).signed_angle_to(Vector3(to.x, 0, to.z), Vector3.UP))])
	off.sort()
	pace.sort()
	var turned: Array = round_.values().map(func(x: Array) -> float: return snappedf(x[1], 0.1))
	var said := {"off: 1 in 20, half, 19 in 20": [off[off.size() / 20], off[off.size() / 2], off[off.size() * 19 / 20]], "pace": pace[pace.size() / 2], "went round (radians)": turned, "hearts at once": most[0], "100 lost after": died_in[0], "lost in 12 s": lost[0], "lay in front of you": lay.size()}
	_check("heartthrob: they run circles round you, 9 to 12 metres off, and don't come close", off[off.size() / 20] > 7.0 and off[off.size() / 2] > 9.0 and off[off.size() / 2] < 12.5 and off[off.size() * 19 / 20] < 15.0 and pace[pace.size() / 2] > 6.0 and turned.min() > 4.0, said)
	_check("heartthrob: some of their hearts come down in front of you and beat there", lay.size() >= 2, said)
	_check("heartthrob: stand still among the eight and you're dead in 4 to 10 seconds (give or take one)", died_in[0] > 3.0 and died_in[0] < 11.0, said)

	# They go in packs: one heart gets several.
	var near: Array = them.map(func(f) -> int: return them.filter(func(o) -> bool: return o != f and o.global_position.distance_to(f.global_position) < 4.5).size())
	_check("heartthrob: they run in packs, so that a heart sent back gets several of them", near.max() >= 2, near)

	# You run off, straight on: they run along.
	lost[0] = 0.0
	var got_on := await _run(player, Vector3.RIGHT, 5.0, RUN)
	var now: Array = them.map(func(f) -> float: return snappedf(_off(player, f), 0.1))
	now.sort()
	_check("heartthrob: you run off at 15 metres a second for 5 seconds: most of them are still with you", got_on > 14.0 and now[4] < 20.0, [got_on, now])

	# You run about among them, turning as one does.
	lost[0] = 0.0
	lay.clear()
	var way := [FORWARD]
	_put(player, HERE)
	for part in 160:   # (40 seconds: in 15 it's anything from 40 to 190)
		way[0] = way[0].rotated(Vector3.UP, 0.32 * (1.0 if part / 8 % 2 == 0 else -1.0))
		if player.global_position.distance_to(HERE) > 40.0:
			way[0] = way[0].lerp(player.global_position.direction_to(HERE), 0.5).normalized()
		await _run(player, way[0], 0.25, RUN, func(i: int) -> void:
			most[0] = maxi(most[0], _hearts().size())
			for h in _hearts():
				if h.stayed and h.global_position.distance_to(player.global_position) < 12.0:
					lay[h] = true
			if i % 5 == 0:
				_inside_each_other(them, in_you))
	var each_second := {"standing": said["lost in 12 s"] / 12.0, "running": lost[0] / 40.0}
	_check("heartthrob: running about among them costs you something, but far less than standing there", lost[0] > 0.0 and each_second["running"] < each_second["standing"] * 0.75, each_second)
	_check("heartthrob: running too, some of their hearts lie in your way", lay.size() >= 1, lay.size())
	_check("heartthrob: as many of their hearts are out as they may have, and never more", most[0] == limit, [most[0], limit])
	_check("heartthrob: they don't run inside each other", in_you[0] < in_you[1] * 0.05, in_you)

	# You turn on one: you have it.
	var took := []
	for n in 4:
		_put(player, HERE)
		await _run(player, FORWARD, 2.0, 0.0)
		var prey = them.reduce(func(a, b): return a if _off(player, a) < _off(player, b) else b)
		var ticks := 0
		while _off(player, prey) > 2.4 and ticks < 300:
			ticks += 1
			var to: Vector3 = prey.global_position - player.global_position
			await _run(player, Vector3(to.x, 0, to.z), 0.02, RUN)
		took.append(snappedf(ticks / 60.0, 0.01))
	_check("heartthrob: turn on one and you have it within two seconds", took.max() < 2.2 and took.min() > 0.2, took)
	await _gone(them)
	player.hurt.disconnect(hurts)
	player.max_health = most_health
	player.health = most_health
	await _over(player)


func _twenty(player) -> void:
	seed(5)
	await _start(player)
	player.invulnerable = true
	var said := {}
	for n: int in [8, 20]:
		_put(player, HERE)
		var them := []
		for i in n:
			var f = _spawn_fighter(player.global_position + FORWARD.rotated(Vector3.UP, TAU * i / n) * (14.0 + 3.0 * (i % 3)), {}, THROB)
			f.rng.seed = 7 + i
			f.target = player
			them.append(f)
		await _frames(2)
		for f in them:
			f.brain_on = true
			f.notice()
		var thrown := {}
		var most := [0]
		var near := [0, 0]
		var way := [FORWARD]
		for part in 48:   # (you run about: their hearts last longest then)
			way[0] = way[0].rotated(Vector3.UP, 0.5)
			await _run(player, way[0], 0.25, RUN, func(i: int) -> void:
				for h in _hearts():
					thrown[h.get_instance_id()] = true
				most[0] = maxi(most[0], _hearts().size() + them.filter(func(f) -> bool: return f.move != null and f.mover.has_heart()).size())   # (and those about to be)
				if i % 5 == 0:
					_inside_each_other(them, near))
		said[n] = {"thrown in 12 s": thrown.size(), "most out": most[0], "inside each other, %": 100.0 * near[0] / near[1]}
		await _gone(them)
	var it = load("res://scripts/enemies/movers/heartthrob_mover.gd").new()
	var for_20 := roundi(it.hearts_out * (1.0 + it.crowd * 12.0 / 8.0))
	_check("heartthrob: twenty of them throw more often than eight", said[20]["thrown in 12 s"] >= said[8]["thrown in 12 s"] * 1.4, said)
	_check("heartthrob: eight or twenty, as many hearts are out as they may have, and never more", said[8]["most out"] == it.hearts_out and said[20]["most out"] == for_20, [said, it.hearts_out, for_20])
	_check("heartthrob: twenty don't run inside each other either", said[20]["inside each other, %"] < 6.0, said)
	it.free()
	# One near, one far off, and that one come near: only far off are its bones drawn thicker.
	_put(player, HERE)
	var thick := []
	for far: float in [6.0, 34.0]:
		var f = _spawn_fighter(player.global_position + FORWARD * far, {}, THROB)
		var rig = f.find_children("*", "HeartthrobRig", true, false)[0]
		for there: float in [far, 6.0]:
			f.global_position = player.global_position + FORWARD * there
			await _frames(3)
			thick.append([there, [rig.spine, rig.ribs_l, rig.leg_r].map(func(m: MeshInstance3D) -> float: return snappedf(float(m.get_instance_shader_parameter(&"swell") if m.get_instance_shader_parameter(&"swell") != null else 0.0), 0.001))])
		await _gone([f])
	_check("heartthrob: far off its bones are drawn thicker, near to you never", thick.all(func(x: Array) -> bool: return x[1].all(func(t: float) -> bool: return t > 0.04 if x[0] > 30.0 else t < 0.003)), thick)
	player.invulnerable = false
	await _over(player)


func _throws(player) -> void:
	await _start(player)
	_in_your_way(0.0)   # (all of them at you)
	var f = await _one(player, 10.0)
	var rig = f.get_node("Body/Rig")
	_check("heartthrob: seven pieces at most, under 6000 triangles", rig.find_children("*", "MeshInstance3D", true, false).size() <= 7 and _triangles(rig) < 6000, [rig.find_children("*", "MeshInstance3D", true, false).size(), _triangles(rig)])

	# It opens up, and out it flies; you step out of the way, and it lies there till it blows.
	_does(f, &"throw")
	var open := [0.0, -1.0]
	var s = null
	for t in 60:
		await physics_frame
		open[0] = maxf(open[0], absf(rig.ribs_r.rotation.y) + absf(rig.ribs_l.rotation.y))
		if open[1] < 0.0 and absf(rig.ribs_r.rotation.y) > 0.8:
			open[1] = t / 60.0
		if not _hearts().is_empty():
			s = _hearts()[0]
			open.append(t / 60.0)
			break
	_check("heartthrob: its ribs swing open like two doors, wide, a good moment before its heart flies", s != null and open[0] > 2.2 and open[1] < 0.3 and open[2] > 0.45 and open[2] < 0.6, open)
	_check("heartthrob: its heart is out: nothing between its ribs, and no second one yet", rig.heart_grown < 0.1 and not rig.is_full(), rig.heart_grown)
	_put(player, HERE + Vector3(9, 0, 0))
	var look = s.find_children("*", "HeartthrobBomb", true, false)[0]
	var seen := {"up": 0.0, "bounced": 0, "slowest": 99.0, "beats": [], "pale": 0.0, "under the floor": 0.0}
	var was := 1.0
	var t := 0
	var blew := Vector3.INF
	while is_instance_valid(s) and not s.ended and t < 200:
		blew = s.global_position
		seen["up"] = maxf(seen["up"], s.global_position.y - HERE.y)
		seen["bounced"] = s._bounced
		seen["slowest"] = minf(seen["slowest"], s.velocity.length())
		seen["pale"] = maxf(seen["pale"], (look.get_instance_shader_parameter(&"over") as Color).a if look.get_instance_shader_parameter(&"over") != null else 0.0)
		if t > 30:
			seen["under the floor"] = minf(seen["under the floor"], look.global_position.y - HERE.y - 0.15)
		if look._pulse < was - 0.5:
			seen["beats"].append(t / 60.0)
		was = look._pulse
		t += 1
		await physics_frame
	var beats: Array = seen["beats"]
	_check("heartthrob: its heart flies in an arc, bounces, rolls to rest, and never sinks into the floor", seen["up"] > 1.8 and seen["bounced"] >= 2 and seen["slowest"] < 1.0 and seen["under the floor"] >= -0.01, seen)
	_check("heartthrob: it blows up 1.7 seconds after the throw", t / 60.0 > 1.6 and t / 60.0 < 1.8, t / 60.0)
	_check("heartthrob: it beats faster and faster and goes pale", beats.size() >= 6 and beats[1] - beats[0] > (beats[-1] - beats[-2]) * 2.0 and seen["pale"] > 0.6, seen)
	_check("heartthrob: far enough off it does nothing to you", player.health == player.max_health and blew.distance_to(player.global_position) > 4.8 and blew.distance_to(player.global_position) < 20.0, [player.health, blew - player.global_position])
	var full := await _until(func() -> bool: return rig.is_full(), 360)
	_check("heartthrob: a new heart grows, and it can throw again", full, rig.grows_in)

	# How much it hurts: in the middle of it, and near its edge.
	var hurt := {}
	for far: float in [0.0, 3.5, 6.0]:
		_put(player, HERE)
		player.health = player.max_health
		await _hitstop_over()
		rig.heart_grown = 1.0
		s = await _heart_of(f)
		if s == null:
			break
		_put(player, HERE + Vector3(30, 0, 0))
		if await _ends(s, 100, func() -> bool: return s.stayed):
			break
		_put(player, s.global_position * Vector3(1, 0, 1) + Vector3(far if far > 0.0 else 0.65, HERE.y, 0))
		await _ends(s, 100)
		await _frames(2)
		hurt[far] = snappedf(player.max_health - player.health, 0.1)
	_check("heartthrob: it costs you about 20 in the middle, less at its edge, nothing past that", hurt.size() == 3 and hurt[0.0] > 18.0 and hurt[0.0] <= 20.0 and hurt[3.5] > 8.0 and hurt[3.5] < 15.0 and hurt[6.0] == 0.0, hurt)

	# So near to you its fire and its smoke would be all you see: there's none then. Further off there is.
	var fires := {}
	for far: float in [2.0, 9.0]:
		_put(player, HERE)
		await _hitstop_over()
		rig.heart_grown = 1.0
		s = await _heart_of(f)
		_put(player, HERE + Vector3(30, 0, 0))
		await _ends(s, 100, func() -> bool: return s.stayed)
		_put(player, s.global_position * Vector3(1, 0, 1) + Vector3(far, HERE.y, 0))
		await _ends(s, 100, func() -> bool:
			fires[far] = s.def.explosion.explosion_opacity
			return false)
		await _frames(2)
	_check("heartthrob: it blows at your feet and its fire doesn't fill your view; further off you see it", fires[2.0] <= 0.06 and fires[9.0] > 0.2 and fires[9.0] == load(HEART).explosion.explosion_opacity, fires)

	# You stand there: it blows as it touches you. Run straight on: it leads you.
	_put(player, HERE)
	player.health = player.max_health
	await _hitstop_over()
	rig.heart_grown = 1.0
	s = await _heart_of(f)
	t = 0
	while is_instance_valid(s) and not s.ended and t < 120:
		t += 1
		await physics_frame
	await _frames(2)
	_check("heartthrob: it blows at once as it touches you", t < 60 and player.health < player.max_health - 15.0, [t / 60.0, player.max_health - player.health])
	_put(player, HERE + Vector3(-15, 0, 0))
	player.health = player.max_health
	await _hitstop_over()
	rig.heart_grown = 1.0
	await _run(player, Vector3.RIGHT, 0.4, RUN)
	_does(f, &"throw")
	await _run(player, Vector3.RIGHT, 1.6, RUN)
	_check("heartthrob: run straight on and it comes to where you'll be", player.health < player.max_health, player.max_health - player.health)

	# One that comes down in your way: you stand there, it lies before your feet; you run, it lies where you're going.
	_in_your_way(1.0)
	var lies := {}
	for how: String in ["you stand", "you run"]:
		_put(player, HERE + (Vector3.ZERO if how == "you stand" else Vector3(-15, 0, 0)))
		player.health = player.max_health
		await _hitstop_over()
		rig.heart_grown = 1.0
		if how == "you run":
			await _run(player, Vector3.RIGHT, 0.4, RUN)
		_does(f, &"throw")
		var saw := [-1.0, 99.0]
		await _run(player, Vector3.RIGHT if how == "you run" else FORWARD, 1.8, RUN if how == "you run" else 0.0, func(_i: int) -> void:
			for h in _hearts():
				var to: Vector3 = h.global_position - player.global_position
				saw[1] = minf(saw[1], to.length())
				if h.stayed and saw[0] < 0.0:
					saw[0] = to.length()
					saw.append(to.normalized().dot(Vector3.RIGHT if how == "you run" else FORWARD)))
		lies[how] = saw
	_check("heartthrob: one that comes down in your way lies two or three metres before your feet", lies["you stand"][0] > 1.2 and lies["you stand"][0] < 3.5, lies)
	_check("heartthrob: you run: it lies there ahead of you, and you come right past it", lies["you run"][0] > 1.2 and lies["you run"][2] > 0.5 and lies["you run"][1] < 3.0, lies)
	_in_your_way(-1.0)

	# Shot in the air: gone, and it does nothing.
	_put(player, HERE)
	player.health = player.max_health
	await _hitstop_over()
	rig.heart_grown = 1.0
	s = await _heart_of(f)
	await _frames(8)
	var at: Vector3 = s.global_position
	var eye: Vector3 = player.camera.global_position
	_fire_bullet(player, eye, eye.direction_to(at), 10.0)
	await _ends(s, 20)
	_check("heartthrob: you can shoot its heart out of the air, and it does nothing to anybody", (not is_instance_valid(s) or s.shot_down) and player.health == player.max_health and not f.health.is_dead, [is_instance_valid(s), player.health, f.health.is_dead])
	await _gone([f])
	await _over(player)


func _triangles(of: Node) -> int:
	var n := 0
	for m: MeshInstance3D in of.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var a: Array = m.mesh.surface_get_arrays(i)
			@warning_ignore("integer_division")
			n += ((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n


func _back(player) -> void:
	await _start(player)
	_in_your_way(0.0)
	var bodies: Script = load("res://scripts/fx/dead/dead_bodies.gd")
	# With your fist, with your sword, in the air; and off the floor where it lies.
	var sent := {}
	for how: String in ["fist", "sword", "fist, off the floor", "fist, as it rolls"]:
		root.get_node("Fx").clear()
		_put(player, HERE)
		player.health = player.max_health
		await _hitstop_over()
		var pack := [await _one(player, 11.0)]
		for i in 3:
			var o = await _one(player, 11.0 + 0.8 * (i % 2))
			o.global_position += Vector3(1.8 * (i + 1) - 3.0, 0, 0)
			pack.append(o)
		_aim_at(player, HERE + Vector3(0, 1.2, -11))
		var s = await _heart_of(pack[0])
		var in_the_air := how == "fist" or how == "sword"
		var fast := 0.0
		if not in_the_air:
			_put(player, HERE + Vector3(30, 0, 0))
			var lies := how == "fist, off the floor"
			if not await _ends(s, 100, func() -> bool: return s.stayed if lies else s.velocity.length() < 7.0 and s.global_position.y < HERE.y + 0.6):
				fast = s.velocity.length()
				_put(player, s.global_position * Vector3(1, 0, 1) + Vector3(0, HERE.y, 1.5))
				_aim_at(player, s.global_position + Vector3(0, 0.1, 0))
				await _frames(2)
				player.fist.punch()
				await _ends(s, 20, func() -> bool: return s.is_parried)
		else:
			await _ends(s, 60, func() -> bool: return s.global_position.distance_to(player.camera.global_position) < (2.8 if how == "fist" else 3.4))
			if how == "fist":
				player.fist.punch()
			else:
				player.sword.force_guard = true
			await _ends(s, 40, func() -> bool: return s.is_parried)
			player.sword.force_guard = false
		var yours: bool = is_instance_valid(s) and s.is_parried
		var back: float = s.velocity.length() if yours else 0.0
		await _ends(s, 200)
		await _frames(4)
		var fell := pack.filter(func(f) -> bool: return not is_instance_valid(f) or f.health.is_dead).size()
		var flew := [0.0, 0]
		if in_the_air:
			for i in 12:
				await physics_frame
				for b in bodies.all:
					for p in b.pieces:
						flew[0] = maxf(flew[0], p.linear_velocity.length())
						flew[1] = maxi(flew[1], bodies.all.map(func(x) -> int: return x.pieces.filter(func(q) -> bool: return q.on == null).size()).max())
		sent[how] = {"yours": yours, "its speed": [snappedf(fast, 0.1), snappedf(back, 0.1)], "dead": fell, "lost": player.max_health - player.health, "pieces fly at": snappedf(flew[0], 0.1), "loose pieces of one": flew[1]}
		await _gone(pack)
	_check("heartthrob: its heart sent back with your fist or your sword blows up the whole pack, and not you", [sent["fist"], sent["sword"]].all(func(x: Dictionary) -> bool: return x["yours"] and x["dead"] == 4 and x["lost"] == 0.0), sent)
	_check("heartthrob: it blows them to pieces: their bones fly", [sent["fist"], sent["sword"]].all(func(x: Dictionary) -> bool: return x["pieces fly at"] > 11.0 and x["loose pieces of one"] >= 5), sent)
	_check("heartthrob: one that lies or rolls in front of you, looked at and punched, goes back into them too, and doesn't hurt you", [sent["fist, off the floor"], sent["fist, as it rolls"]].all(func(x: Dictionary) -> bool: return x["yours"] and x["dead"] >= 3 and x["lost"] == 0.0), sent)
	_check("heartthrob: one that only rolls by then goes back as fast as the others", sent["fist, as it rolls"]["its speed"][0] > 1.0 and sent.values().all(func(x: Dictionary) -> bool: return x["its speed"][1] > 35.0), sent)
	_in_your_way(-1.0)
	await _over(player)


## Eight of them run round you; you look at the one that throws, or at its heart, and send that back, eight times.
func _back_into_a_running_pack(player) -> void:
	seed(9)
	await _start(player)
	var sent := {}
	var counts := []
	for how: String in ["fist, at them", "sword, at them", "fist, at the heart", "fist, off the floor, at the heart"]:
		var off_the_floor := how.contains("floor")
		_in_your_way(1.0 if off_the_floor else -1.0)
		var got := []
		for round_ in 8:
			_put(player, HERE)
			player.health = player.max_health
			await _hitstop_over()
			var them := []
			for i in 8:
				var f = _spawn_fighter(player.global_position + FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * 11.0, {}, THROB)
				f.rng.seed = 70 * round_ + i
				f.target = player
				them.append(f)
			await _frames(2)
			for f in them:
				f.brain_on = true
				f.notice()
			await _run(player, FORWARD, 0.7, 0.0)
			var s = null
			for i in 60 * 8:
				await physics_frame
				if s == null or not is_instance_valid(s) or s.ended:
					var there := _hearts()
					s = there[0] if not there.is_empty() else null
					continue
				if s.is_parried:
					break
				_aim_at(player, s.global_position if how.ends_with("heart") or not is_instance_valid(s.shooter) else s.shooter.global_position + Vector3.UP * 1.2)
				var near: float = s.global_position.distance_to(player.camera.global_position)
				if how.begins_with("fist") and near < 2.9 and (not off_the_floor or (s.global_position.y < HERE.y + 0.6 and s.age > 0.6)):
					player.fist.punch()
				elif how.begins_with("sword"):
					player.sword.force_guard = near < 3.5
			player.sword.force_guard = false
			if s != null and is_instance_valid(s) and s.is_parried and not s.ended:
				counts.append([HeartthrobBomb.out, _hearts().filter(func(h) -> bool: return not h.is_parried).size()])
				await _ends(s, 200)
				await _frames(2)
				got.append(8 - _living(them).size())
			await _gone(them)
		sent[how] = got
	_in_your_way(-1.0)
	for how: String in sent:
		var got: Array = sent[how]
		var hit := got.filter(func(n: int) -> bool: return n > 0).size()
		_check("heartthrob: (%s) sent back into them as they run it nearly always gets some, mostly several" % how, got.size() >= 6 and hit >= got.size() - 1 and got.reduce(func(a, b): return a + b, 0) >= got.size() * 2, sent)
	_check("heartthrob: one you sent back, still flying, doesn't count: the others go on throwing", counts.size() >= 18 and counts.all(func(c: Array) -> bool: return c[0] == c[1]), counts)
	await _over(player)


func _dies(player) -> void:
	await _start(player)
	player.invulnerable = true
	var bodies: Script = load("res://scripts/fx/dead/dead_bodies.gd")
	var said := {}
	var good := {}
	for kind: StringName in [&"sword", &"shot", &"punch", &"slam", &"explosion"]:
		root.get_node("Fx").clear()
		player.health = player.max_health
		await _frames(3)
		var f = await _one(player, 6.0)
		var with = null
		if kind == &"sword":
			with = load("res://scripts/combat/strike.gd").new()
			with.cut = load("res://scripts/combat/blade_cut.gd").make(_combat().center(f), Vector3(0.2, 1, 0).normalized(), Vector3.RIGHT, Color.WHITE)
		_combat().strike(f, kind, 4.0, _combat().center(f), with)
		var died: bool = f.health.is_dead
		await _until(func() -> bool: return not bodies.all.is_empty(), 60)
		var b = bodies.all.back() if not bodies.all.is_empty() else null
		await _frames(110)
		var stayed := is_instance_valid(b)
		var loose: int = b.pieces.filter(func(p) -> bool: return p.on == null).size() if stayed else 0
		var heart: int = b.pieces.filter(func(p) -> bool: return p.called == "Heart").size() if stayed else 0
		var low: float = b.pieces.map(func(p) -> float: return p.middle().y - HERE.y).min() if stayed else -9.0
		var blasts := _hearts().size()
		var bits := await _shot_to_bits(player, b) if stayed else 0
		await _frames(20)
		said[kind] = {"dead": died, "loose pieces": loose, "hearts": heart, "lowest": snappedf(low, 0.01), "shots till it bursts": bits, "still here": is_instance_valid(f)}
		good[kind] = died and stayed and loose >= 5 and heart >= 1 and low > -0.1 and blasts == 0 and bits >= 2 and bits <= 6 and not is_instance_valid(f)
	_check_all("heartthrob: a cut, a shot, a punch, a slam, an explosion: any one of them kills it, it comes apart, its heart drops out, and hitting it goes on till it bursts", good, said)
	_check("heartthrob: dead ones don't explode: you lose nothing by it", player.health == player.max_health, player.health)

	# Its heart: it beats on, slower and slower, and then it's still. You run through it: off it goes.
	root.get_node("Fx").clear()
	await _frames(3)
	var f = await _one(player, 4.0)
	_combat().strike(f, &"shot", 4.0, _combat().center(f))
	await _until(func() -> bool: return not bodies.all.is_empty() and bodies.all.back().has_node("Bones"), 90)
	var b = bodies.all.back()
	var bones = b.get_node("Bones")
	b.look = b.look.duplicate()
	b.look.stay_time = 60.0
	await _until(func() -> bool: return bones._loose, 60)
	_put(player, HERE + Vector3(0, 0, 40))
	var beats := []
	var swell := [0.0, 9.0]
	var had: int = bones.beats
	for t in 60 * 12:
		await physics_frame
		if not is_instance_valid(b):
			break
		if bones.beats > had:
			had = bones.beats
			beats.append(t / 60.0)
		for p in b.pieces:
			if p.called == "Heart" and t > 60 * 10:
				var big: float = p.skins[0].scale.x
				swell = [maxf(swell[0], big), minf(swell[1], big)]
	var gaps := range(1, beats.size()).map(func(i: int) -> float: return snappedf(beats[i] - beats[i - 1], 0.01))
	_check("heartthrob: dead, its heart beats on for a while, slower and slower, and then it's still", gaps.size() >= 5 and gaps[-1] > gaps[0] * 1.8 and beats[-1] > 5.0 and beats[-1] < 10.0 and swell[0] - swell[1] < 0.01, {"beats": beats, "between": gaps, "at the end": swell})
	var heart = b.pieces.filter(func(p) -> bool: return p.called == "Heart")[0]
	var skin: MeshInstance3D = heart.skins[0]
	var made := skin.transform
	skin.transform = made.translated(Vector3.UP * 0.01)
	await _frames(5)
	_check("heartthrob: and from then on nothing works on it any more", not skin.transform.is_equal_approx(made), skin.transform)
	skin.transform = made
	var lay: Vector3 = heart.middle()
	_put(player, Vector3(lay.x, HERE.y, lay.z + 3.0))
	await _run(player, FORWARD, 0.6, RUN)
	var kicked: float = heart.middle().distance_to(lay) if is_instance_valid(heart) else -1.0
	_check("heartthrob: you run through its heart and kick it away", kicked > 3.0, kicked)
	await _until(func() -> bool: return heart.sleeping or heart.linear_velocity.length() < 0.3, 240)
	lay = heart.middle()
	player.global_position = Vector3(lay.x, HERE.y + 4.0, lay.z)
	player.velocity = Vector3(0, -12, 0)
	var flat := [0.0]
	await _until(func() -> bool:
		flat[0] = maxf(flat[0], bones._flat)
		return flat[0] > 0.0, 60)
	_check("heartthrob: you come down on it and it's flat for a moment", flat[0] > 0.5, flat[0])
	var bone = b.pieces.filter(func(p) -> bool: return p.called == "RibsR")[0]
	lay = bone.middle()
	_put(player, Vector3(lay.x, HERE.y, lay.z + 3.0))
	var heard := [bones._clattered, false, false]   # (at the first kick, not as they fall down again)
	await _run(player, FORWARD, 0.6, RUN, func(_i: int) -> void:
		if not heard[1] and b.pieces.any(func(p) -> bool: return p.called != "Heart" and bones._wait.get(p, 0.0) > 0.3):
			heard[1] = true
			heard[2] = bones._clattered != heard[0])
	_check("heartthrob: you kick one of its bones, and it clatters", heard[1] and heard[2], heard)

	# With what you hold: one swing, one shot of the pistol. A small heart: nothing falls out.
	var one := {}
	bodies.clear()
	_put(player, HERE)
	f = await _one(player, 2.0)
	_aim_at(player, f.global_position + Vector3(0, 1.3, 0))
	player.sword.slash()
	await _until(func() -> bool: return f.health.is_dead, 60)
	one["sword"] = f.health.is_dead
	await _hitstop_over()
	await _frames(20)
	f = await _one(player, 12.0)
	await _hold_weapon(player, Weapons.slot_of(&"pistol"))
	_aim_at(player, f.global_position + Vector3(0, 1.3, 0))
	await _frames(20)
	player.gun.try_fire()
	await _until(func() -> bool: return f.health.is_dead, 60)
	one["pistol"] = f.health.is_dead
	await _frames(20)
	bodies.clear()
	f = await _one(player, 5.0)
	f.get_node("Body/Rig").heart_grown = 0.0
	await _frames(2)
	_combat().strike(f, &"shot", 4.0, _combat().center(f))
	await _until(func() -> bool: return not bodies.all.is_empty(), 60)
	one["thrown its heart: none falls out"] = not bodies.all.is_empty() and bodies.all.back().pieces.all(func(p) -> bool: return p.called != "Heart")
	_check_all("heartthrob: one swing of your sword, one shot of your pistol", one, one)
	await _gone([f])
	bodies.clear()
	await _frames(170)
	_check("heartthrob: its body gone, nothing of it is left behind", root.find_children("*", "HeartthrobBones", true, false).is_empty() and _hearts().is_empty(), root.find_children("*", "HeartthrobBones", true, false).size())
	player.invulnerable = false
	await _over(player)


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
	var threw := {}
	var off := []
	var worst := {"on the spot": 0, "lowest": 0.0, "furthest": 0.0, "hearts": 0}
	var a := [0.0]
	player.global_position = Vector3(0, 0.1, 22.0)
	for i in 900:
		var at := Vector3(sin(a[0]), 0, cos(a[0])) * 22.0
		var way := Vector3(cos(a[0]), 0, -sin(a[0]))
		var on := i < 600   # (you run your rounds, and then you stand there)
		player.velocity = way * RUN + Vector3(at.x - player.global_position.x, 0, at.z - player.global_position.z) * 4.0 if on else Vector3.ZERO
		player.rotation.y = atan2(-way.x, -way.z)
		a[0] += RUN / 60.0 / 22.0 if on else 0.0
		await physics_frame
		worst["hearts"] = maxi(worst["hearts"], _hearts().size())
		for f in _living(them):
			if f.move != null:
				threw[f] = true
			var d: float = f.global_position.distance_to(was.get(f, Vector3.INF))
			still[f] = still.get(f, 0) + 1 if d < 0.01 and f.situation == &"fight" else 0
			was[f] = f.global_position
			worst["on the spot"] = maxi(worst["on the spot"], still[f])
			worst["lowest"] = minf(worst["lowest"], f.global_position.y)
			worst["furthest"] = maxf(worst["furthest"], f.global_position.distance_to(player.global_position))
			if i > 780:
				off.append(_off(player, f))
	off.sort()
	_check("heartthrob: eight of them in the hall, and most of them have thrown", them.size() == 8 and _living(them).size() == 8 and threw.size() >= 5, [them.size(), threw.size()])
	_check("heartthrob: none of them gets stuck there or falls out", worst["on the spot"] < 60 and worst["lowest"] > -1.0 and worst["furthest"] < 60.0 and worst["hearts"] <= them[0].mover.hearts_out, worst)
	_check("heartthrob: in the hall too they get to their circle round you", off[off.size() / 2] > 7.5 and off[off.size() / 2] < 14.0, [off[0], off[off.size() / 2], off[-1]])
	player.invulnerable = false
	await _mode_back()
	await _frames(3)
	_check("heartthrob: you leave in the middle of it: none of their hearts still counts as out", HeartthrobBomb.out == 0, HeartthrobBomb.out)


## Places where their circle doesn't go all the way round you. There too they come, run about and throw.
func _ledge() -> void:
	var player = await _switch_mode(HALL, 20)
	var arena: Node = root.find_children("*", "PickArena", true, false)[0]
	arena.lineups.assign([load(LINEUP)])
	player.invulnerable = true
	seed(3)
	arena.bring(0)
	await _frames(30)
	var them: Array = arena.find_children("*", "Fighter", true, false).filter(func(f: Node) -> bool: return not f.is_queued_for_deletion())
	for f in them:
		f.notice()
	var good := {}
	var said := {}
	var spots := {"up on the gallery": Vector3(46, 5.1, 0), "at the end of it": Vector3(46, 5.1, 15), "beside its ramp": Vector3(34, 0.1, 34), "at its foot": Vector3(37, 0.1, 0), "by the wall": Vector3(0, 0.1, 49), "on the other gallery": Vector3(-46, 5.1, -10)}
	for where: String in spots:
		player.global_position = Vector3(0, 0.1, 24)   # (each time they come from the middle of the hall)
		await _frames(60 * 3)
		player.global_position = spots[where]
		var was := {}
		var since := {}
		var worst := 0
		var up := 0
		var threw := {}
		for i in 60 * 10:
			player.velocity = Vector3.ZERO
			await physics_frame
			for f in them:
				if f.global_position.distance_to(was.get(f, Vector3.INF)) > 1.0:
					was[f] = f.global_position
					since[f] = i
				worst = maxi(worst, i - since[f])
			for h in _hearts():
				threw[h.get_instance_id()] = true
		for f in them:
			up += 1 if absf(f.global_position.y - player.global_position.y) < 2.5 and _off(player, f) < 16.0 else 0
		said[where] = {"longest within a metre": snappedf(worst / 60.0, 0.01), "with you": up, "hearts": threw.size()}
		good[where] = player.global_position.distance_to(spots[where]) < 0.5 and worst < 60 * 3 and up >= 6 and threw.size() >= 5
	_check_all("heartthrob: up on the gallery, beside its ramp, by a wall: they come to you, nobody stands about, and they throw", good, said)
	player.invulnerable = false
	await _mode_back()
	await _frames(3)
