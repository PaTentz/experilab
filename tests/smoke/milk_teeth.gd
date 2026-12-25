extends "res://tests/helpers/comic_suite.gd"
## Milk Teeth: thirty molars on their roots. A wave you run through; stand still and they have you.

const TOOTH := "res://scenes/enemies/milk_teeth.tscn"
const LINEUP := "res://resources/lineups/milk_teeth.tres"
const FORWARD := Vector3.FORWARD
const HALL := 34


func sections() -> Array:
	return [
		section("milkteeth", "Milk Teeth: the wave gets in front of you, running through it costs little, standing still costs you everything", func() -> void: await _wave(_p())).on_main(),
		section("milkteethbite", "Milk Teeth: one bite, your parry, what they hop over, and the ones you bowl over", func() -> void: await _bites(_p())).on_main(),
		section("milkteethdead", "Milk Teeth: anything kills one, a cut kills all it touches, a punched one bowls the others over, their bodies", func() -> void: await _dies(_p())).on_main(),
		section("milkteethhall", "Milk Teeth: all thirty in the hall while you run your rounds and go upstairs: none gets stuck or falls out", func() -> void: await _hall()).on_main(),
	]


## `n` of them, spread over a few places ahead of you and to your sides, that have seen you.
func _crowd_of(player, n: int, far: float) -> Array:
	var out := []
	for i in n:
		var a := deg_to_rad(-80.0 + 40.0 * (i % 5))
		var at: Vector3 = player.global_position + FORWARD.rotated(Vector3.UP, a) * far + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		var f = _spawn_fighter(at, {}, TOOTH)
		f.rng.seed = 7 + i
		f.target = player
		out.append(f)
	await _frames(2)
	for f in out:
		f.brain_on = true
		f.notice()
	return out


func _living(them: Array) -> Array:
	return them.filter(func(f) -> bool: return is_instance_valid(f) and not f.health.is_dead)


func _biting(them: Array) -> int:
	return _living(them).filter(func(f) -> bool: return f.move != null and f.move.is_attack() and f.stage != Fighter.Stage.RECOVER).size()


## How many are ahead of you (not only beside you), up to `far` metres off.
func _ahead(player, them: Array, way: Vector3, far: float) -> int:
	return _living(them).filter(func(f) -> bool: var p := _seen(player, f, way); return p.length() < far and p.z > 0.6 * p.length()).size()


func _gone(them: Array) -> void:
	for f in them:
		if is_instance_valid(f):
			f.queue_free()
	await _frames(2)


## One of them that trips over nothing and only does what you tell it.
func _one(player, gap: float):
	var f = await _meet(player, TOOTH, gap)
	f.mover.trips_every = 0.0
	return f


func _wave(player) -> void:
	seed(5)
	await _start(player, HERE + Vector3(0, 0, 120))
	var most_health: float = player.max_health
	var them := await _crowd_of(player, 30, 45.0)
	var lost := [0.0]
	var hurts := func(amount: float) -> void: lost[0] += amount
	player.hurt.connect(hurts)
	player.max_health = 100000.0
	player.health = 100000.0

	# You run through them, no sword.
	var most := [0, 0]
	var met := {}
	var bowled := {}
	for f in them:
		f.knocked_down.connect(func(_t: float) -> void: bowled[f] = true)
	var fast := await _run(player, FORWARD, 5.0, RUN, func(_i: int) -> void:
		most[0] = maxi(most[0], _biting(them))
		most[1] = maxi(most[1], _ahead(player, them, FORWARD, 25.0))
		for f in _living(them):
			if _seen(player, f, FORWARD).length() < 3.0:
				met[f] = true)
	var said := {"fast": snappedf(fast, 0.1), "in front at once": most[1], "met": met.size(), "bowled over": bowled.size(), "lost": lost[0], "biting at once": most[0]}
	_check("milk teeth: you run at 15 m/s and they come at you from the front, a dozen at once", fast > 14.0 and most[1] >= 12, said)
	_check("milk teeth: right through them, you bowl over what you run into, it slows you down by nothing, and it costs you a few bites", met.size() >= 12 and bowled.size() >= 6 and lost[0] >= 8.0 and lost[0] <= 45.0, said)

	# Round and round: they stay near, and get in front of you again and again.
	lost[0] = 0.0
	var dist: Array[float] = []
	var waves := [0, false, 0]
	var way := [FORWARD]
	for part in 90:
		way[0] = way[0].rotated(Vector3.UP, deg_to_rad(-5.0))
		await _run(player, way[0], 0.117, RUN)
		var n := _ahead(player, them, way[0], 30.0)
		waves[2] = maxi(waves[2], n)
		if n >= 5 and not waves[1]:
			waves[0] += 1
		waves[1] = n >= 3 if waves[1] else n >= 5
		var ds := _living(them).map(func(f) -> float: return _seen(player, f, way[0]).length())
		ds.sort()
		dist.append(snappedf(ds[ds.size() / 2], 0.1))
	said = {"waves in front of you": waves[0], "most at once": waves[2], "half of them within, at most": dist.max(), "lost": lost[0]}
	_check("milk teeth: you run in a circle: they stay near you and cut across to be in front of you again", waves[0] >= 2 and waves[2] >= 6 and dist.max() < 30.0, said)
	_check("milk teeth: running on without doing anything about them they bite you now and then", lost[0] >= 16.0 and lost[0] <= 90.0, said)

	# You stand still.
	lost[0] = 0.0
	most[0] = 0
	var after := [-1.0]
	await _run(player, FORWARD, 9.0, 0.0, func(i: int) -> void:
		most[0] = maxi(most[0], _biting(them))
		if after[0] < 0.0 and lost[0] >= 100.0:
			after[0] = i / 60.0)
	var gaps: Array[float] = []
	for f in _living(them):
		var g := 99.0
		for o in _living(them):
			if o != f:
				g = minf(g, f.global_position.distance_to(o.global_position))
		gaps.append(snappedf(g, 0.01))
	gaps.sort()
	said = {"100 lost after": after[0], "lost in 9 s": lost[0], "biting at once": most[0], "from each other": gaps}
	_check("milk teeth: you stand still, and they have all your health in several seconds", after[0] > 2.5 and after[0] < 8.0, said)
	_check("milk teeth: only a handful bite at once", most[0] >= 2 and most[0] <= them[0].def.take_turns, said)
	_check("milk teeth: they stand round you as a crowd, not inside each other", gaps[gaps.size() / 2] > 0.7, said)
	await _gone(them)
	player.hurt.disconnect(hurts)
	player.max_health = most_health
	player.health = most_health
	await _over(player)


func _bites(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 90))
	# You stand there: it jumps and bites, once.
	var f = await _one(player, 4.0)
	player.health = player.max_health
	var stood: Vector3 = player.global_position
	var widest := [0.0, 0.0]
	var rig = f.get_node("Body/Rig")
	var did := _does(f, &"bite")
	await _run(player, FORWARD, 1.1, 0.0, func(_i: int) -> void:
		widest[0] = maxf(widest[0], rig.right.rotation.z * -1.0)
		widest[1] = maxf(widest[1], f.global_position.y - HERE.y))
	_check_all("milk teeth: one bite takes a little, once, and hardly moves you", {"it bit": did, "4 to 5": player.max_health - player.health >= 4.0 and player.max_health - player.health <= 5.0, "you stand where you stood": player.global_position.distance_to(stood) < 1.0,
		"its mouth was wide open": widest[0] > 0.7, "it jumped": widest[1] > 0.25}, {"lost": player.max_health - player.health, "moved": player.global_position.distance_to(stood), "open": widest[0], "up": widest[1]})
	f.queue_free()

	# You run at your full speed, it's before you, to your side: straight on it gets you, and you're no slower for it. Off to the side as it jumps, or your sword: it doesn't.
	var got_you := {}
	for does: String in ["straight on", "turning off", "cutting"]:
		for side: float in [-1.0, 1.0]:
			_put(player, HERE + Vector3(0, 0, 90))
			await _run(player, FORWARD, 0.8)
			await _hitstop_over()
			player.health = player.max_health
			f = await _one(player, 6.0)
			f.mover.trips_every = 0.0   # (now and then one falls over its own roots: not here)
			f.place_at(player.global_position + Vector3(side * 3.0, 0, -24.0))
			f.blocked.clear()
			var seen := [-1, 0]
			var pace := await _run(player, FORWARD, 1.8, RUN, func(i: int) -> void:
				if f.health.is_dead:
					return
				seen[1] = maxi(seen[1], int(f.stage == Fighter.Stage.STRIKE))
				if f.flight != null and seen[0] < 0:
					seen[0] = i
				if seen[0] >= 0 and does == "turning off":
					player.velocity = FORWARD.rotated(Vector3.UP, side * 1.1) * RUN
				if does == "cutting" and f.move != null and _seen(player, f, FORWARD).z < 5.5 and not player.sword.swinging():
					player.sword.slash())
			got_you["%s, it on your %s" % [does, "left" if side < 0.0 else "right"]] = [player.max_health - player.health, seen[0] >= 0 or f.health.is_dead, snappedf(pace, 0.1)]
			await _gone([f])
			await _hitstop_over()
	_check_all("milk teeth: at your full speed it jumps at where you're heading: straight on it bites you and slows you down by nothing; turn off or cut it, and it doesn't",
		got_you.keys().reduce(func(all: Dictionary, k: String) -> Dictionary:
			var got: Array = got_you[k]
			all[k] = got[1] and (got[0] >= 4.0 and got[0] <= 5.0 and got[2] > 14.0 if k.begins_with("straight") else got[0] == 0.0)
			return all, {}), got_you)

	# Guarded as it glints.
	await _frames(20)
	await _hitstop_over()
	player.health = player.max_health
	f = await _one(player, 3.5)
	var glinted := [-1]
	var glints := func(who, _at, _left: float) -> void:
		if who == f:
			glinted[0] = 0
	load("res://scripts/enemies/fighter/fighters.gd").events.glint.connect(glints)
	_does(f, &"bite")
	var dead := [false]
	await _run(player, FORWARD, 0.75, 0.0, func(_i: int) -> void:
		dead[0] = dead[0] or (is_instance_valid(f) and f.health.is_dead)
		if glinted[0] >= 0:
			glinted[0] += 1
		player.sword.force_guard = glinted[0] >= 5)   # (you need a moment)
	player.sword.force_guard = false
	load("res://scripts/enemies/fighter/fighters.gd").events.glint.disconnect(glints)
	_check("milk teeth: it glints, you parry it: nothing lost, and it's dead", glinted[0] >= 5 and player.health >= player.max_health and dead[0], [glinted[0], player.max_health - player.health, dead[0]])
	await _gone([f])

	# One in your way as you run: bowled over. As you walk: not.
	for pace: float in [RUN, 5.0]:
		player.health = player.max_health
		await _run(player, FORWARD, 0.4, pace)
		f = await _one(player, 14.0)
		f.mover.ring = 0.3   # (it comes right up to you)
		f.mover._row = 0.0
		f.mover._lane = 0.0
		var fell := [-1.0, 99.0]
		var got := await _run(player, FORWARD, 16.0 / pace, pace, func(i: int) -> void:
			fell[1] = minf(fell[1], _seen(player, f, FORWARD).length())
			if fell[0] < 0.0 and f.is_down():
				fell[0] = i / 60.0)
		if pace == RUN:
			_check("milk teeth: run into one at full speed and it's bowled over, and you're no slower", fell[0] > 0.0 and got > 14.0 and player.health >= player.max_health, [fell, got])
		else:
			_check("milk teeth: walk into one and it stands", fell[0] < 0.0 and fell[1] < 1.1, [fell, got])
		f.queue_free()

	# One trips as it runs, slides on, and gets up again.
	player.invulnerable = true
	f = await _one(player, 45.0)
	await _until(func() -> bool: return f.velocity.length() > 12.0, 90)
	f.mover.trips_every = 0.02
	var tripped := await _until(func() -> bool: return f.is_down(), 60)
	f.mover.trips_every = 0.0
	var from: Vector3 = f.global_position
	var up := await _until(func() -> bool: return not f.is_down(), 120)
	_check("milk teeth: running, one trips, slides on and gets up", tripped and up and f.global_position.distance_to(from) > 2.0, [tripped, up, f.global_position.distance_to(from)])
	f.queue_free()

	# One lies in the way of the next: it hops over.
	var lies = await _one(player, 14.0)
	lies.brain_on = false
	lies.knock_down(9.0)
	f = await _one(player, 30.0)
	var over := [0.0, 9.0]
	await _run(player, FORWARD, 2.6, 0.0, func(_i: int) -> void:
		var off: Vector3 = f.global_position - lies.global_position
		if Vector2(off.x, off.z).length() < 0.8:
			over[0] = maxf(over[0], off.y)
		over[1] = minf(over[1], Vector2(off.x, off.z).length()))
	_check("milk teeth: one that lies in its way it hops over", lies.is_down() and over[1] < 0.8 and over[0] > 0.35, over)
	lies.queue_free()
	f.queue_free()
	player.invulnerable = false
	await _over(player)


func _dies(player) -> void:
	await _start(player)
	player.invulnerable = true
	var bodies: Script = load("res://scripts/fx/dead/dead_bodies.gd")
	# Whatever you do to one, once.
	var halves := {}
	var bits := {}
	var left := {}
	for kind: StringName in [&"sword", &"shot", &"punch", &"explosion"]:
		bodies.clear()
		var f = await _one(player, 6.0)
		_combat().strike(f, kind, 1.0, _combat().center(f))
		await _until(func() -> bool: return not bodies.all.is_empty(), 60)
		var b = bodies.all.back() if not bodies.all.is_empty() else null
		halves[kind] = [f.health.is_dead, b.pieces.size() if b != null else 0]
		await _frames(50)
		bits[kind] = await _shot_to_bits(player, b) if is_instance_valid(b) else 0
		await _frames(60)
		left[kind] = is_instance_valid(f)
	_check("milk teeth: a cut, a shot, a punch, an explosion: any one of them kills it at once, and its two halves stay", halves.values().all(func(h: Array) -> bool: return h[0] and h[1] >= 2), halves)
	_check("milk teeth: shoot what's left and it bursts in the end; nothing of the living one stays", bits.values().all(func(n: int) -> bool: return n >= 2 and n <= 12) and not left.values().has(true), [bits, left])

	# Cracked in half: the two halves fall open. Punched it stays shut.
	for kind: StringName in [&"shot", &"punch"]:
		var f = await _one(player, 6.0)
		var rig = f.get_node("Body/Rig")
		_combat().now.throws = Vector3(0, 6, -20) if kind == &"punch" else Vector3.ZERO
		_combat().strike(f, kind, 1.0, _combat().center(f))
		_combat().now.throws = Vector3.ZERO
		var open: float = rig.left.rotation.z - rig.right.rotation.z
		_check("milk teeth: %s" % ("your fist sends it off in one piece" if kind == &"punch" else "shot, it cracks open down the middle"), f.health.is_dead and (open < 0.05 if kind == &"punch" else open > 0.6), open)
		await _frames(5)

	# The Lab puts its settings on all of them again as others come and go, dead ones that are still there too: each stays the tooth it is.
	bodies.clear()
	await _hitstop_over()
	var lab: Node = root.get_node("Lab")
	var teeth := {}
	for i in 3:
		var f = _spawn_fighter(player.global_position + Vector3((i - 1) * 3.0, 0, -8.0), {}, TOOTH)
		teeth[["alive", "a friend's", "dead"][i]] = f
	await _frames(3)
	var there: Node = teeth["a friend's"].get_node("Body/Rig")
	there.look_like(1 + there.is_kind % 3, 1.07, -1.0)
	_combat().strike(teeth["dead"], &"shot", 1.0, _combat().center(teeth["dead"]))
	await _until(func() -> bool: return not bodies.all.is_empty(), 60)
	var looked := {}
	var has_it := {}
	for who: String in teeth:
		var rig: Node = teeth[who].get_node("Body/Rig")
		looked[who] = rig.looks_like()
		has_it[who] = lab.section_titles().any(func(s: String) -> bool: return s.begins_with("Milk Teeth") and lab.find_section(s).owners("kind").has(rig))
	lab._apply_all()   # (as F2, a preset or a friend's game does)
	for who: String in teeth:
		looked[who] = [looked[who], teeth[who].get_node("Body/Rig").looks_like()]
	var cracked: Node = teeth["dead"].get_node("Body/Rig")
	var on_halves := cracked.find_children("Root*", "MeshInstance3D", true, false).filter(func(r: Node) -> bool: return r.get_parent() == cracked.left or r.get_parent() == cracked.right).size()
	_check("milk teeth: the Lab's settings put on all of them again: a living one, a friend's and a dead one that's still there stay the teeth they are",
		teeth["dead"].health.is_dead and on_halves >= 2 and not has_it.values().has(false) and looked.values().all(func(l: Array) -> bool: return l[0] == l[1]), [looked, has_it, on_halves])
	await _gone(teeth.values())

	# One swing, and all it touches.
	bodies.clear()
	var them := []
	for i in 5:
		var f = _spawn_fighter(player.global_position + FORWARD.rotated(Vector3.UP, deg_to_rad(-44.0 + 22.0 * i)) * 1.9, {}, TOOTH)
		them.append(f)
	await _frames(4)
	_aim_at(player, player.global_position + Vector3(0, 0.9, -2.0))
	player.sword.slash()
	await _until(func() -> bool: return not player.sword.swinging(), 90)
	await _hitstop_over()
	await _frames(10)
	_check("milk teeth: one swing of your sword kills all it touches", _living(them).size() <= 1, "%d of 5 left" % _living(them).size())
	await _gone(them)

	# Your fist: the one it hits flies off and bowls over the ones behind.
	bodies.clear()
	await _frames(20)
	var first = _spawn_fighter(player.global_position + FORWARD * 1.5, {}, TOOTH)
	them = []
	for i in 5:
		them.append(_spawn_fighter(player.global_position + Vector3((i - 2) * 0.7, 0, -6.5), {}, TOOTH))
	await _frames(4)
	var fell := {}
	for f in them:
		f.brain_on = true
		f.knocked_down.connect(func(_t: float) -> void: fell[f] = true)
	_aim_at(player, player.global_position + Vector3(0, 0.9, -1.5))
	player.fist.punch()
	await _until(func() -> bool: return first.health.is_dead, 60)
	var killed: bool = first.health.is_dead
	var far := [0.0]
	for i in 60:
		await physics_frame
		for b in bodies.all:
			if is_instance_valid(b.first):
				far[0] = maxf(far[0], b.first.middle().distance_to(player.global_position))
	_check("milk teeth: one you punch flies like a football and bowls the others over", killed and far[0] > 4.5 and fell.size() >= 1, [killed, snappedf(far[0], 0.1), fell.size()])
	await _gone(them)

	# A dozen and more dead: only so many bodies stay.
	bodies.clear()
	them = []
	for i in 14:
		them.append(_spawn_fighter(player.global_position + Vector3((i % 7 - 3) * 1.6, 0, -7.0 - 1.6 * (i / 7)), {}, TOOTH))
	await _frames(3)
	for f in them:
		_combat().strike(f, &"shot", 1.0, _combat().center(f))
		await physics_frame
	await _frames(20)
	var most: int = root.get_node("Fx").max_dead_bodies
	_check("milk teeth: only as many bodies stay as your settings say", bodies.all.size() == mini(most, 14) and _living(them).is_empty(), [bodies.all.size(), most])
	bodies.clear()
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
	var worst := {"stood still": 0, "lowest": 0.0, "furthest": 0.0}
	var fronts := [0]
	var a := [0.0]
	player.global_position = Vector3(0, 0.1, 22.0)
	for i in 720:
		var at := Vector3(sin(a[0]), 0, cos(a[0])) * 22.0
		var way := Vector3(cos(a[0]), 0, -sin(a[0]))
		player.velocity = way * RUN + Vector3(at.x - player.global_position.x, 0, at.z - player.global_position.z) * 4.0
		player.rotation.y = atan2(-way.x, -way.z)
		a[0] += RUN / 60.0 / 22.0
		await physics_frame
		fronts[0] = maxi(fronts[0], _ahead(player, them, way, 30.0))
		for f in _living(them):
			var d: float = f.global_position.distance_to(was.get(f, Vector3.INF))
			still[f] = still.get(f, 0) + 1 if d < 0.01 else 0
			was[f] = f.global_position
			worst["stood still"] = maxi(worst["stood still"], still[f])
			worst["lowest"] = minf(worst["lowest"], f.global_position.y)
			worst["furthest"] = maxf(worst["furthest"], f.global_position.distance_to(player.global_position))
	_check("milk teeth: thirty of them in the hall, you on your rounds: they get in front of you there too", them.size() == 30 and _living(them).size() == 30 and fronts[0] >= 6, [them.size(), fronts[0]])
	_check("milk teeth: none of them gets stuck there or falls out", worst["stood still"] < 150 and worst["lowest"] > -1.0 and worst["furthest"] < 90.0, worst)

	# You stand upstairs, 5 m up.
	var stand := Vector3(40.0, 5.1, -20.0)
	var up_there := func() -> int: return _living(them).filter(func(f) -> bool: return absf(f.global_position.y - stand.y) < 1.0 and f.global_position.distance_to(stand) < 6.0).size()
	var t := 0
	while t < 600 and up_there.call() < 10:
		player.global_position = stand
		player.velocity = Vector3.ZERO
		await physics_frame
		t += 1
	_check("milk teeth: you go upstairs, and they're up there round you", up_there.call() >= 10, [up_there.call(), snappedf(t / 60.0, 0.1)])
	player.invulnerable = false
	await _mode_back()
