extends "res://tests/helpers/comic_suite.gd"
## Show of Hands: a giant hand of hundreds. It hangs by you, swats you out of the air, slaps down on you on the floor. Every hit takes hands off it.

const IT := "res://scenes/enemies/show_of_hands.tscn"
const HALL := 34   ## the hall you pick an enemy in (its place in the play menu)
const SURE := {"max_health": 5000.0, "rest_min": 0.0, "rest_max": 0.1}


func sections() -> Array:
	return [
		section("show_of_hands", "Show of Hands hangs by you however fast you go, and what it does when", func() -> void: await _hangs_by_you(_p())).on_main(),
		section("show_of_handsblows", "Show of Hands' swat and slap: what gets you out of them", func() -> void: await _blows(_p())).on_main(),
		section("show_of_handscut", "Show of Hands gets smaller with every hit, bursts apart, and its end", func() -> void: await _gets_fewer(_p())).on_main(),
		section("show_of_handssinks", "Show of Hands' hands lie on a block, and it sinks away under them", func() -> void: await _block_sinks(_p())).on_main(),
		section("show_of_handswalls", "Show of Hands under a low roof, behind a pillar, over an edge", func() -> void: await _walls(_p())).on_main(),
	]


func _hangs_by_you(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 120))
	player.invulnerable = true
	var way := Vector3.FORWARD
	var f = await _meet(player, IT, 14.0)
	var at: Array[Vector3] = []
	var costs := PackedFloat32Array()
	await _run(player, way, 6.0, RUN, func(i: int) -> void:
		if i > 230:   # (you ran through under it first: it was before you)
			at.append(_seen(player, f, way)))
	var good := at.filter(func(p: Vector3) -> bool: return Vector2(p.x, p.z).length() > 5.0 and Vector2(p.x, p.z).length() < 12.0 and p.y > 0.6 and p.y < 7.0).size() / float(at.size())
	_check("show of hands: running, it hangs by you, where you see it", good > 0.9 and at.back().z > 1.0, [snappedf(good, 0.01), at.back()])
	var furthest := [0.0]
	await _run(player, way, 0.4, 60.0, func(_i: int) -> void: furthest[0] = maxf(furthest[0], _seen(player, f, way).length()))
	var back := [-1.0]
	await _run(player, way, 3.0, RUN, func(i: int) -> void:
		if back[0] < 0.0 and _seen(player, f, way).length() < 12.0:
			back[0] = i / 60.0)
	_check("show of hands: four tenths of a second at dash speed leave it behind no more than that long", furthest[0] < 24.0 and back[0] >= 0.0 and back[0] < 0.8, [snappedf(furthest[0], 0.1), back[0]])
	# At it, just as it points at you (it hangs higher for that): it comes down, you get there, and your sword cuts it.
	var points = f.get_node("Body/Rig")
	points._points_in = -0.01
	await _run(player, way, 0.6)
	var pointed: float = points._points
	var nearest := 99.0
	var hp: float = f.health.health
	var cuts := 0
	for i in 150:
		var to: Vector3 = f.global_position + Vector3.UP * 0.2 - player.head.global_position
		_aim_at(player, f.global_position + Vector3.UP * 0.2)
		player.velocity = Vector3(to.x, 0, to.z).normalized() * (RUN if Vector2(to.x, to.z).length() > 1.0 else 0.0)
		if not player.sword.swinging() and to.length() < 4.0:
			player.sword.slash()
			cuts += 1
		nearest = minf(nearest, Vector2(to.x, to.z).length())
		await physics_frame
	_check("show of hands: it points at you, you run up to it and your sword cuts it, again and again", pointed > 0.9 and nearest < 3.0 and cuts >= 2 and hp - f.health.health > 15.0, [pointed, snappedf(nearest, 0.1), cuts, snappedf(hp - f.health.health, 0.1)])
	f.queue_free()
	await _frames(2)

	# You run on in a curve and look where you go: it doesn't get under your feet, you see it nearly all the time.
	var ring: ThreatRing = get_first_node_in_group("hud").threat_ring
	for side: float in [-1.0, 1.0]:
		_put(player, HERE + Vector3(0, 0, 60))
		f = await _meet(player, IT, 8.0)
		var seen := [0, 0]
		var close := [99.0]
		way = Vector3.FORWARD
		_aim_at(player, player.head.global_position + way * 10.0)
		for i in 480:
			way = way.rotated(Vector3.UP, side * 0.5 / 60.0)
			await _run(player, way, 0.017)
			if i > 90:
				seen[0] += int(not ring._unseen(ThreatRing.spot(f)))
				seen[1] += 1
				close[0] = minf(close[0], Vector2(_seen(player, f, way).x, _seen(player, f, way).z).length())
		_check("show of hands: running in a curve to the %s, you see it and don't run through it" % ("right" if side < 0.0 else "left"), seen[0] > seen[1] * 0.85 and close[0] > 4.0, [seen, snappedf(close[0], 0.1)])
		f.queue_free()
		await _frames(2)
	way = Vector3.FORWARD

	# By itself: on the floor only the slap, now and then; in the air only the swat.
	_put(player, HERE + Vector3(0, 0, 150))
	f = await _meet(player, IT, 8.0, true, {"max_health": 5000.0})
	var did: Array = []
	f.move_started.connect(func(id: StringName) -> void: did.append([id, f.global_position]))
	await _run(player, way, 9.0)
	var floor_did := did.map(func(d: Array) -> StringName: return d[0])
	_check("show of hands: while you stay on the floor it only slaps, and not often", floor_did.count(&"slap") in [1, 2] and not floor_did.has(&"swat"), floor_did)
	await _until(func() -> bool: return f.move == null, 200)
	did.clear()
	_put(player, HERE)
	f.place_at(HERE + Vector3(0, 4, -7))
	for i in 240:
		player.global_position.y = HERE.y + 8.0
		player.velocity = way * RUN
		await physics_frame
	var air_did := did.map(func(d: Array) -> StringName: return d[0])
	_check("show of hands: in the air you get the swat, again and again", air_did.count(&"swat") >= 2 and not air_did.has(&"slap"), air_did)
	# What it costs.
	var rig = f.get_node("Body/Rig")
	for i in 60:
		var from := Time.get_ticks_usec()
		rig._step(1.0 / 60.0)
		costs.append((Time.get_ticks_usec() - from) / 1000.0)
	costs.sort()
	_check("show of hands: its hundreds of hands cost under 0.6 ms a step (0.9 while the picture is drawn on a core of its own: a Swarm notes from where to where, and that core is spared more)",
		rig._n > 200 and costs[30] < (0.9 if Swarm.apart else 0.6), [rig._n, snappedf(costs[30], 0.001)])
	f.queue_free()
	player.invulnerable = false
	await _over(player)


# You jump, it swats, you do `then`; what it cost you, and how you flew after.
func _swatted(player, f, then: String) -> Dictionary:
	await _until(func() -> bool: return f.move == null, 200)
	await _hitstop_over()
	_put(player, HERE + Vector3(0, 0, 60))
	f.place_at(player.global_position + Vector3(0, 4, -7))
	await _run(player, Vector3.FORWARD, 0.6)
	player.health = player.max_health
	player.dash.charges = 3.0
	var out := {"lost": 0.0, "dashed": false, "strikes": 0, "down": 0.0, "gap": 99.0}
	_does(f, &"swat")
	var struck := [false]
	for i in 100:
		var to_go: float = f.time_to_blow() if f.move != null else -9.0
		if i == 8:
			Input.action_press("jump")
		if i == 10:
			Input.action_release("jump")
		player.sword.force_guard = then == "guard" and i > 4
		if not struck[0] and player.health < player.max_health:   # (before you run on: that would be your own speed)
			struck[0] = true
			out["in the air"] = not player.is_on_floor()
			out["down"] = player.velocity.y
			out["pushed"] = snappedf(Vector3(player.velocity.x, 0, player.velocity.z + RUN).length(), 0.1)   # (what it gave you, over your own run)
		if then == "dash" and not out["dashed"] and to_go < 0.02:
			out["dashed"] = true
			player.dash.start(player.velocity, Vector3.RIGHT)
		elif not out["dashed"] and not struck[0]:
			player.velocity = Vector3(0, player.velocity.y, -RUN)
		if f.stage == 2 and f.move != null:   # (Fighter.Stage.STRIKE)
			out["strikes"] += 1
			out["gap"] = minf(out["gap"], f.global_position.distance_to(player.global_position))
		await physics_frame
	player.sword.force_guard = false
	out["lost"] = snappedf(player.max_health - player.health, 0.1)
	return out


# It slaps down on you, running or standing, and you do `then`.
func _slapped(player, f, pace: float, then := "") -> Dictionary:
	await _until(func() -> bool: return f.move == null, 200)
	await _hitstop_over()
	_put(player, HERE + Vector3(0, 0, 60))
	f.place_at(player.global_position + Vector3(0, 4, -7))
	await _run(player, Vector3.FORWARD, 0.6, pace)
	player.health = player.max_health
	player.dash.charges = 3.0
	var out := {"dashed": false, "lay": 0, "low": 99.0, "highest": 0.0}
	_does(f, &"slap")
	for i in 150:
		var to_go: float = f.time_to_blow() if f.move != null else -9.0
		player.sword.force_guard = then == "guard" and i > 4
		if then == "dash" and not out["dashed"] and to_go < 0.05:
			out["dashed"] = true
			player.dash.start(player.velocity, Vector3.RIGHT)
		elif not out["dashed"] and player.health >= player.max_health:
			player.velocity = Vector3(0, player.velocity.y, -pace)
		out["highest"] = maxf(out["highest"], f.global_position.y - HERE.y)
		if f.move != null and f.stage == 3:   # (Fighter.Stage.RECOVER)
			out["low"] = minf(out["low"], f.global_position.y - HERE.y)
			out["lay"] += int(f.global_position.y - HERE.y < 0.3)
		await physics_frame
	player.sword.force_guard = false
	out["lost"] = snappedf(player.max_health - player.health, 0.1)
	return out


# It does `id` while you run on and look ahead: how long at most (ticks) nothing told you, neither its red body in your view nor a red mark on the ring.
func _told(player, f, id: StringName) -> Dictionary:
	await _until(func() -> bool: return f.move == null, 200)
	await _hitstop_over()
	_put(player, HERE + Vector3(0, 0, 60))
	f.place_at(player.global_position + Vector3(0, 4, -7))
	await _run(player, Vector3.FORWARD, 0.6)
	var ring: ThreatRing = get_first_node_in_group("hud").threat_ring
	var out := {"ticks": 0, "over you or behind": 0, "untold": 0, "untold in a row": 0}
	var row := [0]
	_does(f, id)
	await _run(player, Vector3.FORWARD, 2.0, RUN, func(_i: int) -> void:
		if f.move == null or f.stage > 2:   # (Fighter.Stage.STRIKE)
			return
		out["ticks"] += 1
		var hidden: bool = ring._unseen(ThreatRing.spot(f))
		var mark: ThreatRing.Mark = ring.marks.get(f.get_instance_id())
		out["over you or behind"] += int(hidden)
		if (f.feel.burning() and not hidden) or (mark != null and mark.want and mark.danger):
			row[0] = 0
			return
		row[0] += 1
		out["untold"] += 1
		out["untold in a row"] = maxi(out["untold in a row"], row[0]))
	return out


func _blows(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 60))
	var f = await _meet(player, IT, 8.0, false, SURE)
	var rig = f.get_node("Body/Rig")
	var got := await _swatted(player, f, "")
	_check("show of hands: its swat gets you in the air at full speed, and throws you down and away", got["lost"] > 15.0 and got.get("in the air", false) and got["down"] < -5.0 and got["pushed"] > 12.0, got)
	got = await _swatted(player, f, "guard")
	_check("show of hands: your guard doesn't help against the swat", got["lost"] > 15.0, got)
	got = await _swatted(player, f, "dash")
	_check("show of hands: a dash does", got["dashed"] and got["strikes"] > 5 and got["lost"] == 0.0 and got["gap"] < 14.0, got)
	got = await _slapped(player, f, RUN)
	_check("show of hands: its slap comes down from above on you, running", got["lost"] > 15.0 and got["highest"] > 5.0, got)
	_check("show of hands: after it, it lies flat on the floor for half a second and more", got["lay"] > 30 and got["low"] < 0.1, got)
	got = await _slapped(player, f, 0.0, "guard")
	_check("show of hands: standing under it, your guard doesn't help", got["lost"] > 15.0, got)
	got = await _slapped(player, f, RUN, "dash")
	_check("show of hands: a dash gets you out from under it", got["dashed"] and got["lost"] == 0.0 and got["low"] < 0.1, got)

	# Both from their first moment: you see it burn, or the ring tells you where it is.
	player.invulnerable = true
	for id: StringName in [&"swat", &"slap"]:
		got = await _told(player, f, id)
		_check("show of hands: its %s, wherever you look, is told all the time" % id, got["over you or behind"] > 5 and got["untold in a row"] <= 9, got)
	player.invulnerable = false

	# With few hands left it hurts less.
	f.health.health = 100.0
	_combat().strike(f, &"shot", 1.0, _combat().center(f))
	await _frames(80)
	got = await _swatted(player, f, "")
	_check("show of hands: small, its swat does about half", got["lost"] > 5.0 and got["lost"] < 16.0 and rig.big < 0.5, [got, snappedf(rig.big, 0.01)])
	f.queue_free()
	await _over(player)


func _gets_fewer(player) -> void:
	await _start(player)
	player.invulnerable = true
	var f = await _meet(player, IT, 8.0)
	var rig = f.get_node("Body/Rig")
	await _frames(30)
	var left: Array = [rig._n]
	var sizes: Array = [snappedf(rig.big, 0.01)]
	for i in 5:
		var tip: Node3D = rig.get_node("Tip%d" % (i % 4 + 1))
		var at := tip.to_global(Vector3(0, 0, -0.5))
		_fire_bullet(player, at + Vector3(0.0, 0.0, 12.0), Vector3.FORWARD, 10.0)   # (a shot at a fingertip: it's where you see it)
		await _frames(12)
		left.append(rig._n)
		await _hitstop_over()
		await _frames(30)
		sizes.append(snappedf(rig.big, 0.01))
	var fewer := range(1, 6).all(func(i: int) -> bool: return left[i - 1] - left[i] >= 15 and left[i - 1] - left[i] <= 60)
	_check("show of hands: every shot into a finger takes a bunch of hands off it, and it gets smaller", fewer and range(1, 6).all(func(i: int) -> bool: return sizes[i] < sizes[i - 1]), [left, sizes])
	var litter = rig._fallen
	_check("show of hands: those hands fall and lie there", litter != null and litter._here > 80, litter._here if litter != null else 0)
	f.queue_free()
	await _frames(2)

	# Hit hard while it draws back: it bursts apart, low enough for your sword, and comes together again.
	f = await _meet(player, IT, 8.0, false, {"max_health": 400.0})
	rig = f.get_node("Body/Rig")
	await _frames(20)
	_does(f, &"slap")
	await _frames(20)
	var mid: Vector3 = rig.get_node("Hand").global_position
	_combat().strike(f, &"cut", 20.0, mid)
	await _frames(45)
	var wide := 0.0
	for i in rig._n:
		wide = maxf(wide, rig._at[i].length())
	var low: float = f.global_position.y - HERE.y
	_check("show of hands: hit enough while it draws back, it loses hold of itself, low over the floor", f.is_down() and rig._apart > 0.9 and low < 3.5 and wide > 4.0, [f.is_down(), rig._apart, snappedf(low, 0.1), snappedf(wide, 0.1)])
	await _until(func() -> bool: return not f.is_down(), 200)
	await _frames(70)
	_check("show of hands: then it's one hand again", rig._apart == 0.0 and f.fighting(), rig._apart)
	f.queue_free()
	await _frames(2)

	# Its end, each way.
	var ends := {}
	for kind: StringName in [&"cut", &"shot", &"punch", &"explosion"]:
		f = await _meet(player, IT, 8.0)
		await _frames(10)
		var it: Node = f.get_node("Body/Rig")
		it.lies_for = 1.0
		var b = await _body_of(player, f, kind)
		var fallen: Node = it._fallen
		var fell: int = fallen._here if fallen != null else 0
		var bits: int = b.pieces.size() if b != null else 0
		var down := func() -> bool: return b.pieces.all(func(p) -> bool: return p.middle().y - HERE.y < 0.6)
		if b != null:
			await _until(down, 200)
		var free: bool = b != null and b.pieces.all(func(p) -> bool: return p.joint == null and p.on == null)
		var highest := 0.0
		if b != null:
			for p in b.pieces:
				highest = maxf(highest, p.middle().y - HERE.y)
		ends[kind] = [bits, free, snappedf(highest, 0.1), fallen, fell]
		if kind != &"explosion" and b != null:
			b.queue_free()
			await _frames(2)
		elif b != null:
			ends["bursts"] = await _shot_to_bits(player, b, 30)
	_check("show of hands: dead by a cut, a shot, a punch or a blast, its hands lose hold and lie there, each for itself", [&"cut", &"shot", &"punch", &"explosion"].all(func(k: StringName) -> bool: return ends[k][0] >= 20 and ends[k][4] > 100 and ends[k][1] and ends[k][2] < 0.8), ends)
	# By something that isn't a blow (it burns), in the middle of its slap: they only fall.
	f = await _meet(player, IT, 8.0)
	_does(f, &"slap")
	await _until(func() -> bool: return f.stage == 2, 120)
	var was: int = DeadBodies.all.size()
	f.health.take_damage(999.0, f.global_position)
	await _until(func() -> bool: return DeadBodies.all.size() > was, 60)
	var top := 0.0
	for i in 30:
		await physics_frame
		for p in DeadBodies.all.back().pieces:
			top = maxf(top, p.middle().y - HERE.y)
	_check("show of hands: burned to death in the middle of its slap, its hands fall, none flies up", DeadBodies.all.size() > was and top < 13.0, [DeadBodies.all.size(), snappedf(top, 0.1)])
	_check("show of hands: shot at long enough, its body bursts", ends.get("bursts", 0) >= 3, ends.get("bursts", 0))
	await _frames(60 * 4)
	_check("show of hands: in the end nothing of it is left", [&"cut", &"shot", &"punch", &"explosion"].all(func(k: StringName) -> bool: return not is_instance_valid(ends[k][3])) and tree.root.find_children("*", "ShowOfHandsRig", true, false).is_empty(), ends)
	player.invulnerable = false
	await _over(player)


# As the blocks of the endless mode do between two waves: the hands on it fall to the floor under it.
func _block_sinks(player) -> void:
	await _start(player)
	player.invulnerable = true
	var block := _test_box(HERE + Vector3(0, 5, 0), Vector3(60, 10, 60))
	await _frames(3)
	_put(player, HERE + Vector3(0, 10.1, 4))
	var f = await _meet(player, IT, 9.0)
	await _frames(30)
	for i in 4:
		_combat().strike(f, &"shot", 10.0, f.get_node("Body/Rig/Tip%d" % (i + 1)).global_position)
		await _hitstop_over()
		await _frames(10)
	var litter = f.get_node("Body/Rig")._fallen
	var lying := func() -> Array:   # (how high over the floor each one lies that lies somewhere)
		return range(litter._is.size()).filter(func(i: int) -> bool: return litter._is[i] == FallenHands.LIES).map(func(i: int) -> float: return litter._at[i].y - HERE.y)
	await _until(func() -> bool: return lying.call().size() == litter._here, 300)
	var before: Array = lying.call()
	f.queue_free()
	_put(player, HERE + Vector3(0, 0, 45))
	for i in 60:
		block.global_position.y -= 0.2
		await physics_frame
	await _frames(90)
	var after: Array = lying.call()
	_check("show of hands: the block its hands lie on sinks away, and they fall to the floor under it", before.size() > 60 and before.min() > 9.5 and after.size() > before.size() * 0.9 and after.max() < 0.3, [before.size(), before.min(), after.size(), after.max()])
	block.queue_free()
	player.invulnerable = false
	await _over(player)


func _walls(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 60))
	player.invulnerable = true
	# A passage, ten metres wide, seven high.
	var boxes := [_test_box(HERE + Vector3(-5.5, 4, 0), Vector3(1, 8, 120)), _test_box(HERE + Vector3(5.5, 4, 0), Vector3(1, 8, 120)), _test_box(HERE + Vector3(0, 7.5, 0), Vector3(12, 1, 120))]
	await _frames(3)
	_put(player, HERE + Vector3(0, 0, 50))
	var f = await _meet(player, IT, 8.0, true, SURE)
	var out := [0]
	var far := [0.0, 0]   # (after its slap it lies there for a second, and you run on: far for a moment, never for long)
	await _run(player, Vector3.FORWARD, 6.0, RUN, func(i: int) -> void:
		var p: Vector3 = f.global_position - HERE
		if i > 60 and player.global_position.z - HERE.z > -55.0:
			far[0] = maxf(far[0], f.global_position.distance_to(player.global_position))
			far[1] += 1 if f.global_position.distance_to(player.global_position) > 12.0 else 0
			if absf(p.x) > 5.0 or p.y > 7.0 or p.y < -0.5:
				out[0] += 1)
	_check("show of hands: down a low passage it stays inside, by you", out[0] == 0 and far[0] < 20.0 and far[1] < 90, [out[0], snappedf(far[0], 0.1), far[1]])
	for b: Node in boxes:
		b.queue_free()
	# A pillar between: it comes round.
	var pillar := _test_box(HERE + Vector3(0, 10, 0), Vector3(8, 20, 8))
	await _frames(3)
	_put(player, HERE + Vector3(0, 0, 9))
	f.cancel_move()
	f.place_at(HERE + Vector3(0, 3, -12))
	await _until(func() -> bool: return f.global_position.distance_to(player.global_position) < 9.0, 300)
	_check("show of hands: it finds its way round a pillar to you", f.global_position.distance_to(player.global_position) < 9.0, f.global_position - HERE)
	pillar.queue_free()
	# You stand by the edge of the floor: it slaps down past it, and is by you again.
	_put(player, HERE + Vector3(198.5, 0, 0))
	f.cancel_move()
	f.place_at(HERE + Vector3(204, 3, 0))
	var lowest := [99.0]
	for i in 420:
		player.velocity = Vector3.ZERO
		lowest[0] = minf(lowest[0], f.global_position.y - HERE.y)
		await physics_frame
	await _until(func() -> bool: return f.global_position.distance_to(player.global_position) < 10.0, 200)
	_check("show of hands: over an edge it doesn't fall", f.global_position.distance_to(player.global_position) < 10.0 and lowest[0] > -30.0, [snappedf(lowest[0], 0.1), f.global_position - HERE])
	f.queue_free()
	player.invulnerable = false
	await _over(player)

	# In the hall itself: you run round it, up and down, with everything it does; it's never outside, and never far for long.
	player = await _switch_mode(HALL, 20)
	var hall: Node = tree.root.find_children("*", "PickArena", true, false)[0]
	for other in hall.find_children("*", "Fighter", true, false):
		other.queue_free()
	await _frames(3)
	player.invulnerable = true
	player.global_position = Vector3(0, 0.1, 34)
	f = load(IT).instantiate()
	f.def = f.def.duplicate()
	f.def.rest_min = 0.0
	f.def.rest_max = 0.2
	f.def.max_health = 5000.0
	hall.add_child(f)
	f.global_position = Vector3(0, 2, 24)
	f.target = player
	f.notice()
	var did := {}
	f.move_started.connect(func(id: StringName) -> void: did[id] = did.get(id, 0) + 1)
	var lost := 0
	var longest := 0
	var outside := []
	for i in 900:
		var a := i / 60.0 * 0.42
		var on_way: Vector3 = Vector3(sin(a * 1.0) * 36.0, 0, cos(a * 1.7) * 36.0) - player.global_position
		player.velocity = Vector3(on_way.x, 0, on_way.z).limit_length(RUN / 3.0) * 3.0 + Vector3.UP * player.velocity.y
		if i % 100 == 50:
			Input.action_press("jump")
		elif i % 100 == 54:
			Input.action_release("jump")
		var p: Vector3 = f.global_position
		if absf(p.x) > 52.5 or absf(p.z) > 52.5 or p.y < -0.5 or p.y > 30.0:
			outside.append(p)
		lost = lost + 1 if p.distance_to(player.global_position) > 14.0 else 0
		longest = maxi(longest, lost)
		await physics_frame
	_check("show of hands: in the hall it's never outside, and by you all the time", outside.is_empty() and longest < 150 and did.get(&"swat", 0) >= 2, [outside.size(), longest, did, player.global_position])
	f.queue_free()
	player.invulnerable = false
	await _mode_back()
