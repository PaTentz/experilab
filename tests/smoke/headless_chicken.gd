extends "res://tests/helpers/comic_suite.gd"
## Headless Chicken: skinny men with big heads. They run at you, past you and back. One cut and the head is off, and the rest of him runs on.

const CHICKEN := "res://scenes/enemies/headless_chicken.tscn"
const LINEUP := "res://resources/lineups/headless_chicken.tres"
const FORWARD := Vector3.FORWARD
const HALL := 34


func sections() -> Array:
	return [
		section("headless_chicken", "Headless Chicken: a crowd of them runs at you, past you and back; running through costs little, standing still costs you everything", func() -> void: await _run_with_you(_p())).on_main(),
		section("headless_chickenswipe", "Headless Chicken: his swipe: it hits you standing and at your full speed; your parry, your dash, your sword stop it, and you can outrun him", func() -> void: await _swipes(_p())).on_main(),
		section("headless_chickendead", "Headless Chicken: a cut or a shot anywhere and his head is off and he runs on, bumps into the others and falls; your fist and a blast do what they always do", func() -> void: await _dies(_p())).on_main(),
		section("headless_chickenhall", "Headless Chicken: sixteen of them in the hall while you run your rounds and go upstairs: none gets stuck or falls out", func() -> void: await _hall()).on_main(),
	]


## `n` of them, spread over a few places round you, that have seen you.
func _crowd_of(player, n: int, far: float) -> Array:
	var out := []
	for i in n:
		var at: Vector3 = player.global_position + FORWARD.rotated(Vector3.UP, deg_to_rad(-80.0 + 40.0 * (i % 5))) * far + Vector3(randf_range(-4, 4), 0, randf_range(-4, 4))
		var f = _spawn_fighter(at, {}, CHICKEN)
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


func _swiping(them: Array) -> int:
	return _living(them).filter(func(f) -> bool: return f.move != null and not f.legs.waits and f.stage != Fighter.Stage.RECOVER).size()


## How far each living one is from the next, the middle one of them (metres).
func _room_between(them: Array) -> float:
	var gaps: Array[float] = []
	for f in _living(them):
		var g := 99.0
		for o in _living(them):
			if o != f:
				g = minf(g, f.global_position.distance_to(o.global_position))
		gaps.append(g)
	gaps.sort()
	return gaps[gaps.size() / 2]


func _gone(them: Array) -> void:
	for f in them:
		if is_instance_valid(f):
			f.queue_free()
	await _frames(2)


func _bodies() -> Array:
	return load("res://scripts/fx/dead/dead_bodies.gd").all


func _clear_bodies() -> void:
	load("res://scripts/fx/dead/dead_bodies.gd").clear()
	await _frames(2)


func _run_with_you(player) -> void:
	seed(5)
	await _start(player, HERE + Vector3(0, 0, 120))
	var most_health: float = player.max_health
	var them := await _crowd_of(player, 16, 40.0)
	var lost := [0.0]
	var hurts := func(amount: float) -> void: lost[0] += amount
	player.hurt.connect(hurts)
	player.max_health = 100000.0
	player.health = 100000.0

	# You run through them, your sword stays where it is.
	var most := [0]
	var met := {}
	var fast := await _run(player, FORWARD, 4.0, RUN, func(_i: int) -> void:
		most[0] = maxi(most[0], _swiping(them))
		for f in _living(them):
			if _seen(player, f, FORWARD).length() < 4.0:
				met[f] = true)
	var said := {"fast": snappedf(fast, 0.1), "met": met.size(), "lost": lost[0], "swiping at once": most[0]}
	_check("headless chicken: you run right through them at 15 m/s: it slows you down by nothing and costs a swipe or two", fast > 14.0 and met.size() >= 7 and lost[0] <= 40.0, said)

	# You run on straight: they come after you, slower than you. Round and round: they're there again and again.
	lost[0] = 0.0
	var way := [FORWARD]
	var near := {}
	for part in 70:
		way[0] = way[0].rotated(Vector3.UP, deg_to_rad(-6.0))
		await _run(player, way[0], 0.117, RUN)
		for f in _living(them):
			if _seen(player, f, way[0]).length() < 6.0:
				near[f] = near.get(f, 0) + 1
	said = {"came near you": near.size(), "lost": lost[0]}
	_check("headless chicken: you run in a circle: they cut you off and come by, most of them", near.size() >= 9, said)

	# You stand still: they run at you, past you and back, and have all your health in several seconds (counted once they're round you, over a while).
	await _run(player, FORWARD, 3.0, 0.0)
	lost[0] = 0.0
	most[0] = 0
	var stood := 16.0
	var by := {}
	var was := {}
	var rooms: Array[float] = []
	await _run(player, FORWARD, stood, 0.0, func(i: int) -> void:
		most[0] = maxi(most[0], _swiping(them))
		if i % 10 == 0:
			rooms.append(_room_between(them))
		for f in _living(them):
			var d := _seen(player, f, FORWARD).length()
			if d < 4.0:
				was[f] = true
			elif d > 6.0 and was.get(f, false):   # (one time by you)
				was[f] = false
				by[f] = by.get(f, 0) + 1)
	rooms.sort()
	var again: int = by.values().filter(func(n: int) -> bool: return n >= 2).size()
	var lasts: float = stood * 100.0 / maxf(lost[0], 1.0)
	said = {"100 health lasts": snappedf(lasts, 0.1), "lost": lost[0], "swiping at once": most[0], "from the next one": snappedf(rooms[rooms.size() / 2], 0.01), "came by twice or more": again}
	_check("headless chicken: you stand still among sixteen: all your health is gone in 6 to 10 seconds", lasts >= 6.0 and lasts <= 10.0, said)
	_check("headless chicken: he can't stop: he runs past you, turns round and comes again, half of them at least twice", again >= 8, said)
	_check("headless chicken: only as many swipe at once as the settings say", most[0] >= 2 and most[0] <= them[0].def.take_turns, said)
	_check("headless chicken: a crowd, not a heap", rooms[rooms.size() / 2] > 0.9, said)
	await _gone(them)
	player.hurt.disconnect(hurts)
	player.max_health = most_health
	player.health = most_health
	await _over(player)


func _swipes(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 90))
	# You stand there: his arms go up and wide, he swipes going past you, once.
	var f = await _meet(player, CHICKEN, 16.0)
	var rig = f.get_node("Body/Rig")
	var widest := [0.0, 9.0]
	var behind := [0.0]
	var did := _does(f, &"swipe")
	await _run(player, FORWARD, 2.0, 0.0, func(_i: int) -> void:
		var hands: Vector3 = rig.get_node("ForearmR").global_position - rig.get_node("ForearmL").global_position
		if f.stage == Fighter.Stage.TELL:
			widest[0] = maxf(widest[0], hands.length())
		widest[1] = minf(widest[1], hands.length())
		behind[0] = minf(behind[0], _seen(player, f, FORWARD).z))
	var lost: float = player.max_health - player.health
	_check_all("headless chicken: his arms go wide, he swipes once as he reaches you and runs on past you", {"he did": did, "8 to 12": lost >= 8.0 and lost <= 12.0, "wide": widest[0] > 0.9, "and across": widest[1] < 0.45,
		"past you": behind[0] < -5.0}, {"lost": lost, "elbows": widest, "behind you": behind[0]})
	await _gone([f])

	# You run at your full speed and he comes from the front: straight on he gets you. You turn and run (you're faster), a dash through him, or your sword: he doesn't.
	var got_you := {}
	var hits := [0, 0]   # (straight on: how often he swiped, how often it got you)
	for does: String in ["straight on", "straight on", "straight on", "straight on", "straight on", "straight on", "running off", "dashing", "cutting"]:
		_put(player, HERE + Vector3(0, 0, 90))
		await _run(player, FORWARD, 0.8)
		await _hitstop_over()
		player.health = player.max_health
		f = await _meet(player, CHICKEN, 6.0)
		f.place_at(player.global_position + Vector3(0.5, 0, -36.0))
		f.blocked.clear()
		var seen := [-1, 0, 0]
		var pace := await _run(player, FORWARD, 1.8, RUN, func(i: int) -> void:
			if f.health.is_dead:
				return
			if f.move != null and seen[0] < 0:
				seen[0] = i
			seen[1] = maxi(seen[1], int(f.stage == Fighter.Stage.STRIKE))
			var gap := _seen(player, f, FORWARD).z
			if seen[0] >= 0 and does == "running off" and gap < 16.0:
				player.velocity = FORWARD.rotated(Vector3.UP, 2.4) * RUN
			if does == "dashing" and seen[2] == 0 and gap > 0.0 and gap < 5.5:
				seen[2] = 1
				Input.action_press("dash")
			elif seen[2] == 1:
				seen[2] = 2
				Input.action_release("dash")
			if does == "cutting" and gap < 6.0 and not player.sword.swinging():
				player.sword.slash())
		Input.action_release("dash")
		var took: float = player.max_health - player.health
		got_you[does] = [took, seen[0] >= 0 or f.health.is_dead, snappedf(pace, 0.1), seen[2]]
		if does == "straight on":
			hits[0] += seen[1]
			hits[1] += int(took >= 8.0 and took <= 12.0 and pace > 14.0)
		await _gone([f])
		await _hitstop_over()
		await _frames(20)
	_check_all("headless chicken: at your full speed he swipes where you're heading: straight on he gets you most times and you're no slower for it; run off, dash or cut, and he doesn't", {
		"straight on": hits[0] >= 5 and hits[1] >= 4,
		"running off": got_you["running off"][1] and got_you["running off"][0] == 0.0,
		"dashing": got_you["dashing"][1] and got_you["dashing"][3] == 2 and got_you["dashing"][0] == 0.0,
		"cutting": got_you["cutting"][1] and got_you["cutting"][0] == 0.0}, {"swiped, hit": hits, "each": got_you})

	# Guarded as he glints: nothing lost, and he's down. Guarded far too early: that's no parry.
	_put(player, HERE + Vector3(0, 0, 90))
	var events: Object = load("res://scripts/enemies/fighter/fighters.gd").events
	f = await _meet(player, CHICKEN, 16.0)
	var glinted := [-1]
	var glints := func(who, _at, _left: float) -> void:
		if who == f:
			glinted[0] = 0
	events.glint.connect(glints)
	_does(f, &"swipe")
	var down := [false]
	await _run(player, FORWARD, 1.6, 0.0, func(_i: int) -> void:
		down[0] = down[0] or f.is_down() or f.health.is_dead
		if glinted[0] >= 0:
			glinted[0] += 1
		player.sword.force_guard = glinted[0] >= 5)   # (you need a moment)
	player.sword.force_guard = false
	events.glint.disconnect(glints)
	_check("headless chicken: he glints, you parry it: nothing lost, and he's on his back", glinted[0] >= 5 and player.health >= player.max_health and down[0], [glinted[0], player.max_health - player.health, down[0]])
	var up := await _until(func() -> bool: return f.health.is_dead or not f.is_down(), 180)
	_check("headless chicken: he gets up again, if you let him", up, f.is_down())
	await _gone([f])
	await _steady(player)
	await _over(player)


# You run small rounds, turn back, dash: he can't know where you'll be, and what he thinks changes all the time. His body doesn't whip to and fro after
# that (it did, 5 to 10 times in these twelve goes: FighterLegs.LOOKS_OVER), and as he strikes he looks along the line he runs.
func _steady(player) -> void:
	var jerks: Array[int] = []
	var sideways: Array[float] = []
	var ran := 0
	player.invulnerable = true
	for go in 12:
		var f = await _meet(player, CHICKEN, 14.0, true)
		var turns := PackedFloat32Array()
		var was: float = f.rotation.y
		var strikes := false
		for i in 300:
			ran += 1
			player.velocity = Vector3(sin(ran * 0.11), 0, cos(ran * 0.11)) * (1.0 if (ran / 70) % 2 == 0 else -1.0) * (60.0 if ran % 45 < 8 else 16.0)
			await physics_frame
			turns.append(rad_to_deg(angle_difference(was, f.rotation.y)))
			was = f.rotation.y
			if f.stage == Fighter.Stage.STRIKE and not strikes:
				sideways.append(snappedf(rad_to_deg((-f.global_basis.z).angle_to(f.legs.faces() - f.global_position)), 0.1))
			strikes = f.stage == Fighter.Stage.STRIKE
		jerks.append(_shivers(turns))
		await _gone([f])
	player.velocity = Vector3.ZERO
	sideways.sort()
	var all: int = jerks.reduce(func(a: int, b: int) -> int: return a + b, 0)
	_check("headless chicken: you dash to and fro and his body doesn't jerk, and he looks where he runs as he strikes", sideways.size() >= 6 and all <= 4 and sideways[sideways.size() / 2] < 12.0,
		{"jerks": jerks, "off his way": sideways})


## One of them killed by `kind`, with the blow your weapon makes. [him, his body or null, what he does then]
func _kill(player, gap: float, kind: StringName, high := 1.3) -> Array:
	var f = await _meet(player, CHICKEN, gap)
	f.brain_on = false
	var blow = load("res://scripts/combat/strike.gd").new()
	var at: Vector3 = f.global_position + Vector3.UP * high
	match kind:
		&"cut":
			blow.cut = load("res://scripts/combat/blade_cut.gd").make(at, (Vector3.UP + Vector3.RIGHT * 0.3).normalized(), Vector3.RIGHT, Color.WHITE)
		&"punch":
			blow.throws = FORWARD
		&"blast":
			blow.tags = PackedStringArray(["explosive"])
	var had := _bodies().size()
	_combat().strike(f, {&"cut": &"sword", &"shot": &"shot", &"punch": &"punch", &"blast": &"explosion"}[kind], 10.0, at, blow)
	await _until(func() -> bool: return _bodies().size() > had, 60)
	return [f, _bodies().back() if _bodies().size() > had else null, f.get_node_or_null("AfterDeath") if is_instance_valid(f) else null]


func _head_of(b):
	var them: Array = b.pieces.filter(func(p) -> bool: return p.called == "Head")
	return them[0] if not them.is_empty() else null


func _dies(player) -> void:
	seed(11)
	await _start(player)
	player.invulnerable = true
	# Cut or shot, in the knee, in the belly, in the head: his head flies off, he runs on for a while, and falls.
	var runs := {}
	var fine := {}
	for how: Array in [[&"cut", 0.4], [&"cut", 1.2], [&"cut", 2.0], [&"shot", 0.4], [&"shot", 1.2], [&"shot", 2.0]]:
		await _clear_bodies()
		var got: Array = await _kill(player, 12.0, how[0], how[1])
		var f = got[0]
		var b = got[1]
		var key := "%s at %.1f m" % how
		if b == null or got[2] == null:
			fine[key] = false
			continue
		var head = _head_of(b)
		var off: bool = head != null and head.on == null
		var from: Vector3 = b.first.middle()
		var ran := 0.0
		var ticks := 0
		var highest := 0.0
		var lowest := 9.0
		var whole: bool = b.pieces.size() == 10   # (nothing else came off)
		while is_instance_valid(f) and got[2].on and ticks < 300:
			var before: Vector3 = b.first.middle()
			await physics_frame
			ticks += 1
			ran += before.distance_to(b.first.middle())
			highest = maxf(highest, head.middle().y - HERE.y) if head != null else 0.0
			lowest = minf(lowest, b.first.middle().y - HERE.y)
		await _frames(75)
		var lies: bool = is_instance_valid(b) and b.first.middle().y - HERE.y < 0.7
		runs[key] = {"head off": off, "pieces": b.pieces.size(), "seconds": snappedf(ticks / 60.0, 0.1), "ran": snappedf(ran, 0.1), "head flew up to": snappedf(highest, 0.1), "lowest": snappedf(lowest, 0.01), "lies": lies, "gone": not is_instance_valid(f)}
		fine[key] = off and whole and ticks > 60 and ran > 10.0 and highest > 2.8 and lowest > 0.55 and lies and not is_instance_valid(f)
	_check_all("headless chicken: a cut or a shot, wherever it lands: his head flies off, the rest runs on, then lies there", fine, runs)

	# What's left of him takes your shots and bursts in the end.
	var bits: int = await _shot_to_bits(player, _bodies().back()) if not _bodies().is_empty() else 0
	_check("headless chicken: his body takes a few more shots and bursts", bits >= 2 and bits <= 12, bits)

	# Your fist sends the whole man off, head and all. A blast tears him apart. Neither runs on.
	await _clear_bodies()
	var punched: Array = await _kill(player, 3.0, &"punch")
	var act: bool = punched[2] != null and punched[2].on
	var head_on: bool = punched[1] != null and _head_of(punched[1]) != null and _head_of(punched[1]).on != null
	var stood: Vector3 = punched[1].first.middle()
	await _frames(40)
	var far: float = punched[1].first.middle().distance_to(stood)
	_check("headless chicken: your fist sends all of him flying, his head still on", not act and head_on and far > 8.0, [act, head_on, snappedf(far, 0.1)])
	await _clear_bodies()
	var torn: Array = await _kill(player, 6.0, &"blast")
	await _frames(20)
	var loose: int = torn[1].pieces.filter(func(p) -> bool: return p.on == null).size() if is_instance_valid(torn[1]) else 0
	_check("headless chicken: a blast tears him apart, nothing runs on", loose >= 3 and not (is_instance_valid(torn[2]) and torn[2].on), [loose, is_instance_valid(torn[0])])

	# Your own sword, on one that comes running at you.
	await _clear_bodies()
	var f = await _meet(player, CHICKEN, 14.0)
	_aim_at(player, player.global_position + Vector3(0, 1.5, -5.0))
	await _until(func() -> bool: return f.health.is_dead or _seen(player, f, FORWARD).z < 2.6, 200)
	player.sword.slash()
	await _until(func() -> bool: return f.health.is_dead, 40)
	await _hitstop_over()
	await _until(func() -> bool: return not _bodies().is_empty(), 60)
	var one: bool = is_instance_valid(f) and f.health.is_dead and AfterDeath.of(f).on
	_check("headless chicken: one swing of your sword as he reaches you, and he runs on without his head", one, one)

	# One of your bullets isn't enough for the rifle's; the pistol's is.
	await _clear_bodies()
	f = await _meet(player, CHICKEN, 8.0)
	_combat().strike(f, &"shot", 2.0, _combat().center(f))
	await _frames(2)
	var first: bool = f.health.is_dead
	_combat().strike(f, &"shot", 2.0, _combat().center(f))
	_combat().strike(f, &"shot", 2.0, _combat().center(f))
	await _frames(2)
	_check("headless chicken: three rifle bullets kill him, one doesn't", not first and (not is_instance_valid(f) or f.health.is_dead), first)

	# Several at once, headless through the crowd: they knock the living ones aside, nobody of those is hurt, and all of them lie there in the end.
	await _clear_bodies()
	var them := []
	for i in 12:
		them.append(_spawn_fighter(player.global_position + Vector3((i % 4 - 1.5) * 2.0, 0, -8.0 - 2.0 * (i / 4)), {}, CHICKEN))
	await _frames(3)
	var places := {}
	for i in 12:
		if i % 3 != 0:
			places[them[i]] = them[i].global_position
	for i in range(0, 12, 3):
		_combat().strike(them[i], &"shot", 10.0, _combat().center(them[i]))
	var together := 0
	var shoved := {}
	for i in 200:
		await physics_frame
		together = maxi(together, them.filter(func(o) -> bool: return is_instance_valid(o) and AfterDeath.of(o).on).size())
		for o in places:
			if o.global_position.distance_to(places[o]) > 0.5:
				shoved[o] = true
	var unhurt: bool = places.keys().all(func(o) -> bool: return o.health.health >= o.health.max_health)
	var still_on: int = them.filter(func(o) -> bool: return is_instance_valid(o) and o.health.is_dead).size()
	_check("headless chicken: four run on headless at once, bump the others aside, hurt none of them, and in the end nothing of the four stays but their bodies", together == 4 and shoved.size() >= 2 and unhurt and still_on == 0, {"at once": together, "shoved": shoved.size(), "unhurt": unhurt, "still there": still_on})
	await _gone(them)
	await _clear_bodies()

	# Time stands still (a hit freeze set to 0) while one runs on: his body doesn't fly to pieces of nothing.
	var got: Array = await _kill(player, 10.0, &"shot")
	await _frames(15)
	Engine.time_scale = 0.0
	for i in 6:
		await physics_frame
	Engine.time_scale = 1.0
	await _until(func() -> bool: return not is_instance_valid(got[0]), 300)
	await _frames(30)
	_check("headless chicken: time stands still for a moment while he runs headless: his body is fine after it", is_instance_valid(got[1]) and got[1].pieces.all(func(p) -> bool: return p.global_position.is_finite() and p.global_position.distance_to(HERE) < 80.0), got[1].first.global_position)
	await _clear_bodies()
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
	var near := {}
	var in_front := 0
	var a := [0.0]
	player.global_position = Vector3(0, 0.1, 22.0)
	for i in 720:
		var at := Vector3(sin(a[0]), 0, cos(a[0])) * 22.0
		var way := Vector3(cos(a[0]), 0, -sin(a[0]))
		player.velocity = way * RUN + Vector3(at.x - player.global_position.x, 0, at.z - player.global_position.z) * 4.0
		player.rotation.y = atan2(-way.x, -way.z)
		a[0] += RUN / 60.0 / 22.0
		await physics_frame
		var ahead := false
		for f in _living(them):
			var d: float = f.global_position.distance_to(was.get(f, Vector3.INF))
			still[f] = still.get(f, 0) + 1 if d < 0.01 else 0
			was[f] = f.global_position
			if f.global_position.distance_to(player.global_position) < 8.0:
				near[f] = true
			var off := _seen(player, f, way)
			ahead = ahead or (off.length() < 30.0 and off.z > 0.6 * off.length())
			worst["stood still"] = maxi(worst["stood still"], still[f])
			worst["lowest"] = minf(worst["lowest"], f.global_position.y)
			worst["furthest"] = maxf(worst["furthest"], f.global_position.distance_to(player.global_position))
		in_front += int(ahead)
	_check("headless chicken: sixteen of them in the hall, you on your rounds: nearly all of them get to you", them.size() == 16 and _living(them).size() == 16 and near.size() >= 12, [them.size(), near.size()])
	_check("headless chicken: you run faster than they do, and still there's one in front of you more than half of the time", in_front > 360, snappedf(in_front / 720.0, 0.01))
	_check("headless chicken: none of them gets stuck there or falls out", worst["stood still"] < 120 and worst["lowest"] > -1.0 and worst["furthest"] < 90.0, worst)

	# You stand with your back to a wall: they come and go, no heap in front of it.
	var by := {}
	var close := {}
	var rooms: Array[float] = []
	var ray := PhysicsRayQueryParameters3D.create(Vector3(0, 1, 20), Vector3(0, 1, 90), 1)
	ray.exclude = them.map(func(f) -> RID: return f.get_rid())
	var wall: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	var corner := Vector3(0.0, 0.1, float(wall["position"].z) - 1.2)
	for i in 720:   # (the first seconds they're on their way here, from the far end of the hall)
		player.global_position = corner
		player.velocity = Vector3.ZERO
		await physics_frame
		if i > 360 and i % 10 == 0:
			rooms.append(_room_between(them))
		for f in _living(them):
			var d: float = f.global_position.distance_to(corner)
			if d < 4.0:
				close[f] = true
			elif d > 6.0 and close.get(f, false):
				close[f] = false
				by[f] = by.get(f, 0) + 1
	rooms.sort()
	_check("headless chicken: you stand by a wall: they run by and come again, they don't end up in a heap", not wall.is_empty() and by.size() >= 9 and rooms[rooms.size() / 2] > 0.8, {"came by": by.size(), "you stand at": corner, "from the next one": snappedf(rooms[rooms.size() / 2], 0.01)})

	# You stand upstairs, 5 m up.
	var stand := Vector3(40.0, 5.1, -20.0)
	var up_there := {}
	var stands := {}
	var longest := 0   # (ticks one of them stood on the way: pushing against the side of the ramp, or under the edge it fell from)
	var t := 0
	while t < 1200 and up_there.size() < 15:
		player.global_position = stand
		player.velocity = Vector3.ZERO
		await physics_frame
		t += 1
		for f in _living(them):
			if absf(f.global_position.y - stand.y) < 1.0 and f.global_position.distance_to(stand) < 6.0:
				up_there[f] = true
			var stood: bool = f.flight == null and not up_there.has(f) and t > 30 and Vector2(f.velocity.x, f.velocity.z).length() < 1.0
			stands[f] = stands.get(f, 0) + 1 if stood else 0
			longest = maxi(longest, stands[f])
	_check("headless chicken: you go upstairs, and all but one of them at the most come up there too", up_there.size() >= 15, [up_there.size(), snappedf(t / 60.0, 0.1)])
	_check("headless chicken: on their way up there none of them stands pushing against a ramp or below an edge", up_there.size() > 0 and longest < 50, longest)
	player.invulnerable = false
	await _mode_back()
