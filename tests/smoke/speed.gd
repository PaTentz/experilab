extends "res://tests/helpers/fight_suite.gd"
## Enemies against a fast player: knowing where you'll be (Foresight), keeping up, heading you off,
## aiming ahead; and the rounds they walk while they haven't noticed you.

const PIT_LAP := [Vector3(0, 0.1, 20), Vector3(22, 0.1, 18), Vector3(24, 0.1, -8), Vector3(14, 0.1, -24), Vector3(-12, 0.1, -25), Vector3(-26, 0.1, -16), Vector3(-24, 0.1, 12)]


func sections() -> Array:
	return [
		section("foresight", "Enemies know where you'll be: the lap you keep running, the curve you're on", func() -> void: await _foresight_checks()),
		section("yourspeed", "At 30 m/s every enemy still gets you", func() -> void: await _your_speed_checks()),
		section("turninground", "Dash round any enemy and its body turns with weight, without jerking", func() -> void: await _turning_round_checks(_p())).on_main(),
		section("ahead", "A leap lands where you were going; turn back as it takes off and it misses", func() -> void: await _ahead_checks()),
		section("lob", "A thrown rock comes down on you, near and far", func() -> void: await _lob_checks()),
		section("landingaim", "A cut at you as you land counts the floor", func() -> void: await _landing_aim_checks()),
		section("round", "The round a group walks before it notices you", func() -> void: await _round_checks()).on_main(),
	]


## The Pit with a pack of `count` of this enemy in it (none: 0), all of them after you; you can't die.
func _pit_with(mode: int, key: String, count: int) -> Array:
	await _switch_mode(mode, 20)
	var ar = get_first_node_in_group("fight_arenas")
	ar.waves = PackedInt32Array()
	for f in ar.all_fighters():
		f.queue_free()
	var lv = ar.find_child("Level", true, false)
	await _until(func() -> bool: return lv.nav_ready, 6000)
	await _frames(3)
	var out := []
	var spots: Array = ar.spots(1)
	for i in count:
		var f = load("res://scenes/enemies/%s.tscn" % key).instantiate()
		ar.add_child(f)
		f.global_position = spots[i % spots.size()].global_position
		f.health.max_health = 100000.0
		f.health.health = 100000.0
		out.append(f)
	return out


## The way round the Pit's floor, through all its corners.
func _pit_lap(ar) -> PackedVector3Array:
	var map: RID = ar.get_world_3d().navigation_map
	var out := PackedVector3Array()
	for k in PIT_LAP.size():
		out.append_array(NavigationServer3D.map_get_path(map, ar.global_position + PIT_LAP[k], ar.global_position + PIT_LAP[(k + 1) % PIT_LAP.size()], true).slice(1))
	return out


func _foresight_checks() -> void:
	await _pit_with(17, "beast", 0)
	var Sight = load("res://scripts/enemies/reactions/foresight.gd")
	var ar = get_first_node_in_group("fight_arenas")
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var way := _pit_lap(ar)
	_put(player, ar.global_position + Vector3(0, 0.2, 20))
	await _frames(4)
	# Two laps: it knows how long one takes, and where you'll be three seconds on (round two corners).
	var i := 0
	var tps := Engine.physics_ticks_per_second
	var said := {}
	var off := []
	var lap := 0.0
	for t in 14 * tps:
		i = _run_on(player, way, i, 25.0)
		await physics_frame
		Sight.of(player)   # (the enemies ask every tick)
		if said.has(t):
			off.append(player.global_position.distance_to(said[t]))
		if t > 9 * tps and t % (tps / 4) == 0:
			lap = maxf(lap, Sight.of(player).lap)
			said[t + 3 * tps] = Sight.at(player, 3.0)
	off.sort()
	var lap_off: float = off[off.size() / 2] if not off.is_empty() else 99.0
	# A curve, and a jump on it.
	_put(player, ar.global_position + Vector3(0, 0.2, 20))
	await _frames(4)
	var a := 0.0
	var arc := Vector3.ZERO
	var up := Vector3.ZERO
	for t in int(1.1 * tps):
		a += 1.5 / tps
		player.velocity = Vector3(cos(a) * 12.0, player.velocity.y, sin(a) * 12.0)
		if t == int(0.5 * tps):
			arc = Sight.at(player, 0.4)
		if t == int(0.9 * tps):
			off.append(arc.distance_to(player.global_position))
		await physics_frame
		Sight.of(player)
	var arc_off: float = off[-1]
	player.velocity = Vector3(6, 12, 0)
	for t in 12:
		await physics_frame
		Sight.of(player)
	up = Sight.at(player, 0.3)
	for t in int(0.3 * tps):
		player.velocity.x = 6.0
		player.velocity.z = 0.0
		await physics_frame
	var up_off: float = absf(up.y - player.global_position.y)
	_check("foresight: it knows the lap you keep running (3 s ahead, round corners), the curve you're on, and where your jump takes you",
		lap > 4.0 and lap < 9.0 and off.size() > 5 and lap_off < 5.0 and arc_off < 1.2 and up_off < 0.8, [lap, lap_off, arc_off, up_off])


## Every enemy, as you dash and strafe round it: its body comes round with weight, it doesn't jerk one way and back
## (the user, 2026-12-18: "the body of the boss looks jittery", "the other enemies had that problem too").
func _turning_round_checks(player) -> void:
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	player.invulnerable = true
	var bad := {}
	var turned := {}
	for n: String in DirAccess.get_files_at("res://scenes/enemies"):
		var f = load("res://scenes/enemies/" + n).instantiate() if n.ends_with(".tscn") else null
		if f == null or not f.has_method("force_move") or f.def == null or f.def.turn_speed <= 0.0:
			if f != null:
				f.free()
			continue
		f.free()
		for go in 2:   # (a shiver or three can be bad luck, once; a twitch never is)
			f = await _beast_at(player, "res://scenes/enemies/" + n, at, 6.0)
			var company: Node3D = null
			if f.tether != null:   # (nobody to tie its cord to: it lies down)
				company = load("res://scenes/enemies/hasp.tscn").instantiate()
				current_scene.add_child(company)
				company.place_at(at + Vector3(12, 0.1, 0))
				company.brain_on = false
			f.brain_on = true
			f.notice_if_idle()
			var was: float = f.rotation.y
			var rate := 0.0
			var all := 0.0
			var turns := PackedFloat32Array()
			for i in 60 * 5:
				if not is_instance_valid(f) or f.health.is_dead:
					break
				player.velocity = Vector3(sin(i * 0.11), 0, cos(i * 0.11)) * (1.0 if (i / 70) % 2 == 0 else -1.0) * (60.0 if i % 45 < 8 else 16.0)
				if player.global_position.distance_to(f.global_position) > 22.0:
					_put(player, f.global_position * Vector3(1, 0, 1) + Vector3(0, at.y + 0.1, 6))
				await physics_frame
				var r := rad_to_deg(angle_difference(was, f.rotation.y))
				if Engine.time_scale > 0.99 and r * rate < 0.0 and absf(r - rate) > TWITCH:
					bad[n.get_basename()] = int(bad.get(n.get_basename(), 0)) + 1
				all += absf(r)
				turns.append(r if Engine.time_scale > 0.99 else 0.0)
				rate = r
				was = f.rotation.y
			turned[n.get_basename()] = int(all)
			bad.erase(n.get_basename() + " shivers")
			if _shivers(turns) > 2:
				bad[n.get_basename() + " shivers"] = _shivers(turns)
			player.velocity = Vector3.ZERO
			_clear("shots")
			if is_instance_valid(f):
				await _crowd_free([f])
			if company != null:
				await _crowd_free([company])
			if not bad.has(n.get_basename() + " shivers"):
				break
	_check("your speed: dash round any enemy and its body comes round to you without twitching", bad.is_empty() and turned.size() >= 12 and turned.values().all(func(d: int) -> bool: return d > 60), {"twitches": bad, "turned in all": turned})
	player.invulnerable = inv
	_put(player, was_at)
	floor_box.queue_free()


## At 30 m/s, never dodging: every one of them has to get you sooner or later; and nothing slows you down.
func _your_speed_checks() -> void:
	var out := {}
	for row: Array in [[17, "beast", 2], [22, "hide", 3], [21, "undertaker", 2], [18, "headsman", 1], [20, "reunion", 1], [24, "choir", 5], [25, "witness", 2], [27, "deepmouth", 2], [28, "knock", 2], [15, "hasp", 3]]:
		for go in 2:   # (one that fights alone can miss its luck once)
			var fs := await _pit_with(row[0], row[1], row[2])
			var ar = get_first_node_in_group("fight_arenas")
			var player = get_first_node_in_group("player")
			var way := _pit_lap(ar)
			player.max_health = 1.0e6
			player.health = 1.0e6
			_put(player, ar.global_position + Vector3(0, 0.2, 20))
			await _frames(4)
			for f in fs:
				f.notice_if_idle()
			var i := 0
			var tps := Engine.physics_ticks_per_second
			var hit_at := -1.0
			var went := 0.0
			var was: Vector3 = player.global_position
			var n := 0
			for t in 75 * tps:
				i = _run_on(player, way, i, 30.0)
				await physics_frame
				went += player.global_position.distance_to(was)
				was = player.global_position
				n += 1
				if player.health < 1.0e6 - 0.5:
					hit_at = float(t) / tps
					break
			out[row[1]] = [snappedf(hit_at, 0.1), snappedf(went * tps / n, 0.1)]
			if hit_at >= 0.0 and went * tps / n > 24.0:
				break
	_check("your speed: running laps at 30 m/s without dodging, every enemy gets you within 75 s, and none of them slows you",
		out.values().all(func(v: Array) -> bool: return v[0] >= 0.0 and v[1] > 24.0), out)


## A leap is aimed where you'll be; turn as it takes off and it lands where you aren't. And its own numbers in between.
func _ahead_checks() -> void:
	var fs := await _pit_with(17, "beast", 1)
	var f = fs[0]
	f.brain_on = false
	var ar = get_first_node_in_group("fight_arenas")
	var o: Vector3 = ar.global_position
	var player = get_first_node_in_group("player")
	var hits := []
	for turns: bool in [false, true]:
		player.max_health = 1.0e6
		player.health = 1.0e6
		f.cancel_move()
		f.global_position = o + Vector3(3, 0.1, 27)
		_put(player, o + Vector3(-14, 0.1, 20))
		player.velocity = Vector3.ZERO
		await _frames(8)
		var way := 1.0
		var started := false
		for t in int(1.5 * Engine.physics_ticks_per_second):
			player.velocity = Vector3(18.0 * way, player.velocity.y, 0.0)
			if t == 6:
				started = f.force_move(&"leap")
			if turns and f.flight != null:
				way = -1.0
			await physics_frame
			if player.global_position.x - o.x > 20.0:
				break
		hits.append([started, player.health < 1.0e6 - 0.5])
	_check("your speed: a leap lands where you were going; turning back as it takes off saves you", hits == [[true, true], [true, false]], hits)
	var base: float = f.def.walk_speed
	for t in 60:
		player.velocity = Vector3(30.0 if t % 60 < 30 else -30.0, 0.0, 0.0)
		await physics_frame
	var fast: float = f.top_speed(base)
	player.velocity = Vector3.ZERO
	for t in 120:
		player.velocity = Vector3.ZERO
		await physics_frame
	_check("your speed: it keeps up by its own share, never all of it, and walks as before when you don't run",
		fast > base + 4.0 and fast < 29.0 and is_equal_approx(snappedf(f.top_speed(base), 0.01), base), [base, fast, f.top_speed(base)])


## A lobbed shot lands on you, near and far, standing and running.
func _lob_checks() -> void:
	await _pit_with(17, "beast", 0)
	var ar = get_first_node_in_group("fight_arenas")
	var o: Vector3 = ar.global_position
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var off := {}
	var v = load("res://resources/enemies/volleys/rocks.tres").duplicate()
	v.shape = 0
	v.count = 1
	for far: float in [7.0, 10.0]:
		for pace: float in [0.0, 6.0]:
			_put(player, o + Vector3(-far * 0.5, 0.2, 20))
			player.velocity = Vector3.ZERO
			await _frames(30)
			var vo = null
			var near := INF
			var shot = null
			for t in 260:
				player.velocity.x = 0.0
				player.velocity.z = -pace
				if t == 40:
					vo = load("res://scripts/projectiles/volley.gd").start(v, null, null, player, ar, o + Vector3(far * 0.5, 1.8, 20), Vector3.LEFT, ar)
					shot = _shots().back() if vo != null else null
				await physics_frame
				if shot != null and is_instance_valid(shot):
					near = minf(near, shot.global_position.distance_to(player.global_position + Vector3.UP * 0.9))
			off["%d m, %d m/s" % [far, pace]] = snappedf(near, 0.01)
	_check("your speed: a thrown rock counts its own fall: it comes down on you, near or far, standing or running", off.values().all(func(d: float) -> bool: return d < 1.2), off)


## About to land, you stop at the floor: what's aimed at where you'll be doesn't go under it. High up it still goes lower than you are.
func _landing_aim_checks() -> void:
	await _pit_with(17, "beast", 0)
	var ar = get_first_node_in_group("fight_arenas")
	var o: Vector3 = ar.global_position
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var Vol = load("res://scripts/projectiles/volley.gd")
	var v = load("res://resources/enemies/volleys/blade_flat.tres")
	var from := o + Vector3(6, 1.25, 20)
	_put(player, o + Vector3(-6, 9, 20))
	player.velocity = Vector3.DOWN * 8.0
	var lowest := INF      # (the lowest it aimed, over the floor)
	var ahead := 0.0       # (how far under where you were then, at most)
	var fell := 0
	var shot = null
	var near := INF        # (how close it was to you at the end, and how far its line goes by your middle)
	var by := INF
	for t in 240:
		player.velocity.x = 0.0
		player.velocity.z = 0.0
		await physics_frame
		var high: float = player.global_position.y - o.y
		if not player.is_on_floor():
			fell += 1
			var at: float = from.y + Vol.lead(v, from, player).y - o.y
			lowest = minf(lowest, at)
			ahead = maxf(ahead, high + v.aim_up - at)
			if shot == null and high < 1.5:
				Vol.start(v, null, null, player, ar, from, Vector3.LEFT, ar)
				shot = _shots().back()
		if shot != null and is_instance_valid(shot):
			var to: Vector3 = player.global_position + Vector3.UP * v.aim_up - shot.global_position
			if to.length() < near:
				near = to.length()
				by = to.cross(shot.velocity.normalized()).length()
	_check("your speed: a cut at you as you land counts the floor: it's never aimed under it and gets to you; higher up it still goes where you're falling to",
		fell > 20 and lowest > v.aim_up - 0.1 and ahead > 1.0 and near < 2.0 and by < 0.3, {"ticks in the air": fell, "lowest aim": lowest, "ahead of you": ahead, "nearest": near, "its line off your middle": by})


## The round a group walks: along its path, seeing only ahead; it comes for you, gives up, and goes on with it.
func _round_checks() -> void:
	await _pit_with(17, "beast", 0)
	var ar = get_first_node_in_group("fight_arenas")
	var o: Vector3 = ar.global_position
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	_put(player, o + Vector3(24, 0.2, 18))
	var g = load("res://scenes/level_kit/enemies/enemy_group.tscn").instantiate()
	var e = load("res://scripts/levels/enemies/pack_entry.gd").new()
	e.fighter = load("res://scenes/enemies/beast.tscn")
	e.count = 2
	var pack: Array = g.pack.duplicate()
	pack.append(e)
	g.pack = pack
	g.trigger = 2
	g.round_gap = 4.0
	var path := Path3D.new()
	path.curve = Curve3D.new()
	path.curve.add_point(Vector3(8, 0, 0))
	path.curve.add_point(Vector3(-16, 0, 0))
	g.add_child(path)
	ar.add_child(g)
	g.global_position = o + Vector3(0, 0.1, 20)
	var fs: Array = g.bring_in()
	var all: Array = fs.duplicate()
	for f in all:
		f.def = f.def.duplicate()
		f.def.joins_pack = false
	await _frames(2)
	_put(player, o + Vector3(20, 0.2, 20))   # (behind them: 12 m off, in plain sight)
	var start: Array = all.map(func(f) -> Vector3: return f.global_position)
	await _frames(100)
	var walked: Array = all.map(func(f) -> float: return snappedf(f.global_position.distance_to(start[all.find(f)]), 0.1))
	var quiet: bool = all.all(func(f) -> bool: return f.situation == &"idle")
	var faces: bool = all.all(func(f) -> bool: return (-f.global_basis.z).dot(Vector3.LEFT) > 0.9)
	_check("a round: a group with a path under it walks it, looking where it goes, and doesn't see you behind it",
		all.size() == 2 and walked.all(func(d: float) -> bool: return d > 5.0) and quiet and faces, [walked, quiet, faces, all.map(func(f): return f.situation)])
	# It turns at the end and comes back: now it sees you.
	var saw := await _until(func() -> bool: return all.any(func(f) -> bool: return f.situation != &"idle"), 900)
	var who = null
	for f in all:
		if f.situation != &"idle":
			who = f
	_check("a round: on the way back it sees you in front of it", saw and who != null, [saw])
	if who == null:
		return
	who.give_up()
	_put(player, o + Vector3(24, 0.2, -8))
	who.def.sight_range = 3.0
	who.def.hear_range = 0.0
	var back := await _until(func() -> bool: return who.situation == &"idle", 600)
	var at: Vector3 = who.global_position
	await _frames(150)
	_check("a round: it gives up on you and goes on with its round", back and who.situation == &"idle" and who.global_position.distance_to(at) > 2.0 \
		and absf(who.global_position.z - o.z - 20.0) < 2.0, [back, who.situation, who.global_position.distance_to(at), who.global_position - o])
	g.queue_free()
