extends "res://tests/helpers/comic_suite.gd"
## Jack: half a man on a spring. He only gets around in hops, jumps at you, and dead he goes on bouncing: both halves of him.

const JACK := "res://scenes/enemies/jack.tscn"
const LINEUP := "res://resources/lineups/jack.tres"
const FORWARD := Vector3.FORWARD
const HALL := 34


func sections() -> Array:
	return [
		section("jack", "Jack: a crowd of them hops after you, running through it costs little, standing still costs you everything", func() -> void: await _boil(_p())).on_main(),
		section("jackjump", "Jack: his jump at you, your parry, your dodge, and that he never takes a step", func() -> void: await _jumps(_p())).on_main(),
		section("jackdead", "Jack: anything kills one, and what's left of him bounces, each time a bit lower, until it lies there", func() -> void: await _dies(_p())).on_main(),
		section("jackhall", "Jack: all twelve in the hall while you run your rounds and go upstairs: none gets stuck or falls out", func() -> void: await _hall()).on_main(),
	]


func _stands(f) -> void:
	await _until(func() -> bool: return f.is_on_floor() and not f.mover.hopping, 60)


## `n` of them round `middle`, that have seen you.
func _some(player, n: int, middle: Vector3, wide: float) -> Array:
	var out := []
	for i in n:
		var a := TAU * i / n
		var f = _spawn_fighter(middle + Vector3(cos(a), 0, sin(a)) * wide * (0.6 + 0.4 * (i % 2)), {}, JACK)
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


func _at_it(them: Array) -> int:
	return _living(them).filter(func(f) -> bool: return f.move != null and f.move.is_attack() and f.stage != Fighter.Stage.RECOVER).size()


func _gone(them: Array) -> void:
	for f in them:
		if is_instance_valid(f):
			f.queue_free()
	await _frames(2)


func _boil(player) -> void:
	seed(5)
	await _start(player, HERE + Vector3(0, 0, 120))
	var most_health: float = player.max_health
	var lost := [0.0]
	var hurts := func(amount: float) -> void: lost[0] += amount
	player.hurt.connect(hurts)
	player.max_health = 100000.0
	player.health = 100000.0

	# On their way to you, far off: in the air most of the time, as fast as their number says, never in step.
	var them := await _some(player, 12, player.global_position + FORWARD * 70.0, 10.0)
	await _frames(40)
	var from := them.map(func(f) -> Vector3: return f.global_position)
	var air := [0, 0, 0.0]
	var together := []
	for i in 90:
		await physics_frame
		var up := them.filter(func(f) -> bool: return not f.is_on_floor()).size()
		air[0] += up
		air[1] += them.size()
		together.append(up)
		for f in them:
			air[2] = maxf(air[2], f.global_position.y - HERE.y)
	var on := 0.0
	for i in them.size():
		on += Vector2(them[i].global_position.x - from[i].x, them[i].global_position.z - from[i].z).length() / 1.5 / them.size()
	var said := {"in the air": snappedf(float(air[0]) / air[1], 0.01), "m/s": snappedf(on, 0.1), "highest": snappedf(air[2], 0.1), "at once, least and most": [together.min(), together.max()]}
	_check("jack: they come in hops, in the air most of the time, about as fast as their speed says", air[0] > air[1] * 0.6 and on > them[0].def.walk_speed * 0.75 and on < them[0].def.walk_speed * 1.15 and air[2] > 1.2 and air[2] < 3.5, said)
	_check("jack: never all of them at once", together.max() < 12 or together.min() > 0, said)

	# You run at them and through them, no sword.
	lost[0] = 0.0
	var met := {}
	var fast := await _run(player, FORWARD, 5.0, RUN, func(_i: int) -> void:
		for f in _living(them):
			if _seen(player, f, FORWARD).length() < 4.0:
				met[f] = true)
	said = {"fast": snappedf(fast, 0.1), "met": met.size(), "lost": lost[0]}
	_check("jack: right through them at 15 m/s: they slow you down by nothing, and it costs you less than half your health", fast > 14.0 and met.size() >= 4 and lost[0] < 50.0, said)

	# Round and round, for twenty seconds: they stay after you.
	lost[0] = 0.0
	var way := [FORWARD]
	var dist: Array[float] = []
	for part in 170:
		way[0] = way[0].rotated(Vector3.UP, deg_to_rad(-6.0))
		await _run(player, way[0], 0.117, RUN)
		var ds := _living(them).map(func(f) -> float: return _seen(player, f, way[0]).length())
		ds.sort()
		dist.append(snappedf(ds[ds.size() / 2], 0.1))
	_check("jack: you run in a circle: they stay round you and now and then one gets you", dist.max() < 40.0 and lost[0] > 0.0 and lost[0] <= 120.0, {"half of them within": [dist.min(), dist.max()], "lost": lost[0]})
	await _gone(them)

	# Standing still among fifteen.
	them = await _some(player, 15, player.global_position, 9.0)
	lost[0] = 0.0
	var most := [0]
	var after := [-1.0]
	await _run(player, FORWARD, 11.0, 0.0, func(i: int) -> void:
		most[0] = maxi(most[0], _at_it(them))
		if after[0] < 0.0 and lost[0] >= 100.0:
			after[0] = i / 60.0)
	said = {"100 lost after": after[0], "lost in 11 s": lost[0], "at it at once": most[0]}
	_check("jack: stand still among fifteen of them, and they have all your health in 6 to 10 seconds", after[0] >= 5.0 and after[0] <= 10.5, said)
	_check("jack: only a few jump at once", most[0] >= 2 and most[0] <= them[0].def.take_turns, said)
	await _gone(them)

	# Through a dozen with your sword out.
	_put(player, HERE + Vector3(0, 0, 90))
	await _run(player, FORWARD, 0.5)
	them = await _some(player, 12, player.global_position + FORWARD * 22.0, 7.0)
	lost[0] = 0.0
	await _run(player, FORWARD, 3.0, RUN, func(_i: int) -> void:
		if not player.sword.swinging():
			player.sword.slash())
	await _hitstop_over()
	said = {"killed": 12 - _living(them).size(), "lost": lost[0]}
	_check("jack: running through them with your sword out, some are cut and it costs next to nothing", 12 - _living(them).size() >= 2 and lost[0] <= 24.0, said)
	await _gone(them)
	player.hurt.disconnect(hurts)
	player.max_health = most_health
	player.health = most_health
	await _over(player)


func _jumps(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 90))
	# You stand there: he presses himself down, shoots off, hits you once.
	var f = await _meet(player, JACK, 10.0)
	var rig = f.get_node("Body/Rig")
	var took := {"low": 9.0, "flew": -1.0, "hit": -1.0, "arms": 0.0}
	var stood: Vector3 = player.global_position
	await _stands(f)
	var did := _does(f, &"jump")
	await _run(player, FORWARD, 1.3, 0.0, func(i: int) -> void:
		if f.flight != null and took["flew"] < 0.0:
			took["flew"] = i / 60.0
		if took["flew"] < 0.0:
			took["low"] = minf(took["low"], rig.chest.position.y)
		if player.health < player.max_health and took["hit"] < 0.0:
			took["hit"] = i / 60.0
			took["arms"] = rig.shoot)
	_check_all("jack: he presses his spring down, then shoots at you, arms first: 8 to 12 of your health, once, and you stay where you are",
		{"he did it": did, "pressed": took["low"] < 0.5, "after about half a second": took["flew"] > 0.35 and took["flew"] < 0.65, "it hit you": took["hit"] > took["flew"], "in flight": took["arms"] > 0.5,
		"8 to 12": player.max_health - player.health >= 8.0 and player.max_health - player.health <= 12.0, "you stay": player.global_position.distance_to(stood) < 1.0}, took.merged({"lost": player.max_health - player.health}))
	await _gone([f])

	# At your full speed: straight on he gets you and you're no slower; a dash, a turn or your sword, and he doesn't.
	var got_you := {}
	for does: String in ["straight on", "turning off", "cutting"]:
		for side: float in [-1.0, 1.0]:
			_put(player, HERE + Vector3(0, 0, 90))
			await _run(player, FORWARD, 0.8)
			await _hitstop_over()
			player.health = player.max_health
			f = await _meet(player, JACK, 6.0)
			f.place_at(player.global_position + Vector3(side * 3.0, 0, -30.0))
			f.brain_on = false   # (he waits there: he jumps when you're 19 m off)
			var seen := [-1]
			var pace := await _run(player, FORWARD, 2.2, RUN, func(i: int) -> void:
				if f.health.is_dead:
					return
				if not f.brain_on and _seen(player, f, FORWARD).z < 19.0:
					f.brain_on = true
					_does(f, &"jump")
				if f.flight != null and seen[0] < 0:
					seen[0] = i
				if seen[0] >= 0 and does == "turning off":
					player.velocity = FORWARD.rotated(Vector3.UP, side * 1.2) * RUN
				if does == "cutting" and f.move != null and _seen(player, f, FORWARD).z < 6.0 and not player.sword.swinging():
					player.sword.slash())
			got_you["%s, he on your %s" % [does, "left" if side < 0.0 else "right"]] = [player.max_health - player.health, seen[0] >= 0 or f.health.is_dead, snappedf(pace, 0.1)]
			await _gone([f])
			await _hitstop_over()
	_check_all("jack: at your full speed he jumps at where you'll be: straight on he gets you and slows you down by nothing; turn off or cut him, and he doesn't",
		got_you.keys().reduce(func(all: Dictionary, k: String) -> Dictionary:
			var got: Array = got_you[k]
			all[k] = got[1] and (got[0] >= 8.0 and got[0] <= 12.0 and got[2] > 14.0 if k.begins_with("straight") else got[0] == 0.0)
			return all, {}), got_you)

	# Guarded as it glints: nothing lost, and he's cut in two.
	var fighters: Script = load("res://scripts/enemies/fighter/fighters.gd")
	for with: String in ["guard", "nothing"]:
		await _frames(20)
		await _hitstop_over()
		player.health = player.max_health
		_put(player, HERE + Vector3(0, 0, 90))
		f = await _meet(player, JACK, 9.0)
		await _stands(f)
		var glinted := [-1]
		var glints := func(who, _at, _left: float) -> void:
			if who == f:
				glinted[0] = 0
		fighters.events.glint.connect(glints)
		_does(f, &"jump")
		await _run(player, FORWARD, 1.2, 0.0, func(_i: int) -> void:
			if glinted[0] >= 0:
				glinted[0] += 1
			player.sword.force_guard = with == "guard" and glinted[0] >= 5)
		player.sword.force_guard = false
		fighters.events.glint.disconnect(glints)
		var lost: float = player.max_health - player.health
		var dead: bool = not is_instance_valid(f) or f.health.is_dead
		if with == "guard":
			_check("jack: he glints white, you parry him: nothing lost, and he's the one who is cut", glinted[0] >= 5 and lost == 0.0 and dead, [glinted[0], lost, dead])
		else:
			_check("jack: he glints white, you do nothing: he hits you", glinted[0] >= 5 and lost >= 8.0 and not dead, [glinted[0], lost, dead])
		await _gone([f])

	# Thrown back: he turns over in the air, lies there, and gets up again.
	f = await _meet(player, JACK, 6.0)
	rig = f.get_node("Body/Rig")
	f.knock_down(f.moves[0].parry_down)
	var turned := [0.0, 9.0]
	await _run(player, FORWARD, 1.2, 0.0, func(_i: int) -> void:
		turned[0] = maxf(turned[0], absf(rig.roll))
		turned[1] = minf(turned[1], rig.chest.position.y))
	var lay: bool = f.is_down()
	var up := await _until(func() -> bool: return not f.is_down() and not f.is_on_floor(), 120)
	_check("jack: knocked back he turns over, lies there on his back and hops on again", turned[0] > 0.9 and turned[1] < 0.45 and lay and up, [turned, lay, up])
	await _gone([f])

	# He missed: a moment he only wobbles there, then he hops on.
	f = await _meet(player, JACK, 9.0)
	rig = f.get_node("Body/Rig")
	await _stands(f)
	_does(f, &"jump")
	await _until(func() -> bool: return f.flight != null, 60)
	_put(player, HERE + Vector3(25, 0, 90))
	await _until(func() -> bool: return f.flight == null, 60)
	var sways := [0, 0, 0.0]
	var last := [0.0]
	while f.move != null and sways[0] < 120:
		await physics_frame
		sways[0] += 1
		sways[2] = maxf(sways[2], absf(rig._sway.y))
		if signf(rig._sway.y) != signf(last[0]):
			sways[1] += 1
		last[0] = rig._sway.y
	var on := await _until(func() -> bool: return f.mover.hopping, 60)
	_check("jack: he missed: he stands there like a doorstop for more than half a second, then he hops on", sways[0] >= 30 and sways[0] <= 75 and sways[1] >= 4 and sways[2] > 0.15 and on and player.health >= player.max_health, [sways, on])
	await _gone([f])

	# Never a step: whenever he's on the floor he stands.
	player.invulnerable = true
	f = await _meet(player, JACK, 40.0)
	var steps := [0.0, 0, Vector3.INF, 0]
	await _run(player, FORWARD.rotated(Vector3.UP, 1.2), 3.0, 5.0, func(_i: int) -> void:
		if f.is_on_floor() and steps[1] > 3 and steps[2] != Vector3.INF:
			steps[0] = maxf(steps[0], f.global_position.distance_to(steps[2]))
		steps[1] = steps[1] + 1 if f.is_on_floor() else 0
		steps[3] += int(steps[1] == 1)
		steps[2] = f.global_position)
	_check("jack: he hops and never takes a step: on the floor he stands still", steps[3] >= 4 and steps[0] < 0.08, {"landed": steps[3], "moved on the floor in one tick": steps[0]})

	# A wall in the way of a hop: he never ends up in it or behind it.
	await _gone([f])
	_put(player, HERE + Vector3(0, 0, 90))
	var wall := _test_box(HERE + Vector3(0, 3.0, 82), Vector3(30, 6, 1))
	f = await _meet(player, JACK, 14.0)
	var through := [0, 99.0]
	await _run(player, FORWARD, 3.5, 0.0, func(_i: int) -> void:
		var at: Vector3 = f.global_position - HERE
		through[1] = minf(through[1], absf(at.z - 82.0))
		if absf(at.z - 82.0) < 0.6 and absf(at.x) < 15.0 and at.y < 6.0:
			through[0] += 1)
	_check("jack: a wall between you: he hops up to it and round it, never through it", through[0] == 0 and through[1] < 6.0, [through, f.global_position - HERE])
	wall.queue_free()
	await _gone([f])
	player.invulnerable = false
	await _over(player)


## Killed the way you do it: a cut right through him, a shot, your fist, a blast. Back: his body.
func _killed(f, how: String, high := 1.1):
	var bodies: Script = load("res://scripts/fx/dead/dead_bodies.gd")
	var before: int = bodies.all.size()
	var at: Vector3 = f.global_position + Vector3.UP * high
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
	_combat().strike(f, kind, 5.0, at, now)
	await _until(func() -> bool: return bodies.all.size() > before, 60)
	return bodies.all.back() if bodies.all.size() > before else null


## How high each loose piece of a body gets between two landings, one after the other (its middle, off the ground; what goes up less than 10 cm is no bounce).
func _bounces_of(b, seconds: float) -> Array:
	var low := {}
	var top := {}
	var tops := {}
	for i in int(seconds * 60.0):
		await physics_frame
		if not is_instance_valid(b):
			break
		for p in b.pieces.filter(func(x) -> bool: return x.on == null):
			var together: Array = p.group()
			var heavy: float = together.reduce(func(sum: float, x) -> float: return sum + x.mass, 0.0)
			var y: float = together.reduce(func(sum: float, x) -> float: return sum + x.middle().y * x.mass / heavy, 0.0) - HERE.y
			if not low.has(p):   # (it falls for the first time)
				if y > top.get(p, -INF):
					top[p] = y
				elif y < top[p] - 0.1:
					low[p] = y
					top[p] = INF
			elif top[p] == INF:   # (going down: until it goes up by 10 cm)
				low[p] = minf(low[p], y)
				if y > low[p] + 0.1:
					top[p] = y
			else:
				top[p] = maxf(top[p], y)
				if y < top[p] - 0.1:
					tops.get_or_add(p, []).append(snappedf(top[p], 0.01))
					low[p] = y
					top[p] = INF
	return tops.values()


# How long its three sides are: pressed flat they change, and nothing else does that.
static func _size_of(b: Basis) -> Vector3:
	return b.get_scale().abs().snappedf(0.01)


func _dies(player) -> void:
	await _start(player)
	player.invulnerable = true
	var bodies: Script = load("res://scripts/fx/dead/dead_bodies.gd")
	var kills := {}
	var bounces := {}
	var rests := {}
	var bits := {}
	var left := {}
	var took := {}   # (seconds more until all of him lies)
	for how: String in ["cut", "shot", "punch", "blast"]:
		bodies.clear()
		var f = await _meet(player, JACK, 8.0)
		await _until(func() -> bool: return not f.is_on_floor(), 60)
		var b = await _killed(f, how)
		if b == null:
			kills[how] = [f.health.is_dead, 0]
			continue
		await _until(func() -> bool: return not b.pieces[0].freeze, 60)
		kills[how] = [f.health.is_dead, b.pieces.size(), b.pieces.filter(func(p) -> bool: return p.on == null).size()]
		bounces[how] = await _bounces_of(b, 8.0 if how == "blast" else 5.0)   # (a blast throws some of it high: that takes longer)
		var lay_after := 0
		while is_instance_valid(b) and lay_after < 900 and not b.pieces.all(func(p) -> bool: return p.linear_velocity.length() < 0.4):
			await physics_frame
			lay_after += 1
		took[how] = snappedf(lay_after / 60.0, 0.1)
		if not is_instance_valid(b):   # (it went too far: it burst)
			continue
		rests[how] = b.pieces.map(func(p) -> float: return snappedf(p.linear_velocity.length(), 0.1))
		left[how] = is_instance_valid(f)
		bits[how] = await _shot_to_bits(player, b)
	_check("jack: a cut, a shot, a punch, a blast: any one of them kills him at once", kills.size() == 4 and kills.values().all(func(k: Array) -> bool: return k[0] and k[1] > 0), kills)
	_check("jack: cut, he's two that are loose from each other; blown up, all his parts; shot or punched, he stays whole", kills["cut"][2] == 2 and kills["cut"][1] == 2 and kills["blast"][2] >= 5 and kills["shot"][2] == 1 and kills["punch"][2] == 1, kills)
	_check("jack: whichever way, every piece of him bounces three times or more", bounces.size() == 4 and bounces.keys().all(func(how: String) -> bool:
		return bounces[how].size() == kills[how][2] and bounces[how].filter(func(b: Array) -> bool: return b.size() >= 3).size() >= kills[how][2] - int(how == "blast")), bounces)   # (one a blast threw high may still be up there)
	_check("jack: lower each time (up to half a metre more when he comes down on his end), and in the end much lower", bounces.size() == 4 and bounces.values().all(func(all: Array) -> bool: return all.all(func(b: Array) -> bool: return b.back() <= b[0] * 0.6 and range(1, b.size()).all(func(i: int) -> bool: return b[i] <= b[i - 1] + 0.5))), bounces)
	_check("jack: it ends by itself: they lie still", rests.size() == 4 and rests.values().all(func(r: Array) -> bool: return r.all(func(v: float) -> bool: return v < 0.5)) and took.values().max() < 6.0, [rests, took])
	_check("jack: shoot what's left and it bursts in the end; nothing of the living one stays", bits.values().all(func(n: int) -> bool: return n >= 2 and n <= 8) and not left.values().has(true), [bits, left])

	# Your own sword, as he hops at you.
	bodies.clear()
	await _hitstop_over()
	player.invulnerable = true
	var f = await _meet(player, JACK, 2.2)
	await _stands(f)
	_aim_at(player, f.global_position + Vector3.UP * 1.1)
	player.sword.slash()
	await _until(func() -> bool: return f.health.is_dead, 90)
	await _hitstop_over()
	await _until(func() -> bool: return not bodies.all.is_empty(), 60)
	await _frames(20)
	_check("jack: one swing of your sword, and there are two of him", f.health.is_dead and not bodies.all.is_empty() and bodies.all.back().pieces.filter(func(p) -> bool: return p.on == null).size() >= 2, [f.health.is_dead, bodies.all.size(), bodies.all.back().pieces.size() if not bodies.all.is_empty() else 0])

	# Cut anywhere, slanting or straight: no arm is cut through, so no hand hangs in the air beside the wrong half.
	var held := []
	for high: float in [0.1, 0.45, 0.6, 0.9, 1.2, 1.5, 1.8, 2.3]:
		f = await _meet(player, JACK, 8.0)
		f.hit_taken.connect(func(hit, _result) -> void:
			var rig = f.find_child("Rig", true, false)
			var skins: Array[MeshInstance3D] = []
			skins.assign(rig.find_children("*", "MeshInstance3D", true, false))
			var where: Plane = load("res://scripts/fx/body_cutter.gd").through(skins, hit.cut.plane)   # (where the blade goes through him: never past his end)
			for i in 2:
				var over: Array = [rig.arms[i].global_position, rig.forearms[i].global_position, rig.forearms[i].global_transform * Vector3(0, -0.45, 0)].map(func(p: Vector3) -> bool: return where.is_point_over(p))
				held.append(over[0] == over[1] and over[1] == over[2]))
		await _killed(f, "cut", high)
		await _gone([f])
	_check("jack: wherever you cut him, his arms stay whole: no hand hangs in the air", held.size() == 16 and not held.has(false), held)

	# Killed on his way up in a hop: he goes no higher than the hop would have.
	bodies.clear()
	f = await _meet(player, JACK, 9.0)
	await _until(func() -> bool: return f.mover.hopping and f.velocity.y > 9.0, 200)
	var going: float = f.velocity.y
	var hop: float = f.global_position.y + going * going / (2.0 * f.mover.pull())
	var up_there = await _killed(f, "shot")
	var middle: float = up_there.first.middle().y - f.global_position.y
	var highest := -INF
	for i in 40:
		await physics_frame
		highest = maxf(highest, up_there.first.middle().y - middle)
	_check("jack: shot on his way up in a hop, he flies about as high as that hop goes", going > 9.0 and highest < hop + 0.5 and highest > hop - 0.7, [snappedf(going, 0.1), snappedf(highest - HERE.y, 0.01), snappedf(hop - HERE.y, 0.01)])

	# He comes to rest upright on the end of his spring, as if he lived: he falls over.
	var stood := []
	var fell := []
	for i in 4:
		bodies.clear()
		seed(40 + i)
		f = await _meet(player, JACK, 6.0)
		await _stands(f)
		var up_right = await _killed(f, "shot")
		await _until(func() -> bool: return up_right.get_children().any(func(c: Node) -> bool: return c is JackBounces and c._pieces.size() == up_right.pieces.size()), 30)
		var its: Node = up_right.get_children().filter(func(c: Node) -> bool: return c is JackBounces)[0]
		for p in up_right.pieces:
			p.linear_velocity = Vector3.ZERO
			p.angular_velocity = Vector3.ZERO
			its._pieces[p].fresh = false
			its._springy(p, false)
		var tall := func() -> float:
			var ys: Array = up_right.pieces.map(func(p) -> float: return p.middle().y)
			return snappedf(ys.max() - ys.min(), 0.01)
		await _frames(15)
		stood.append(tall.call())
		await _frames(150)
		fell.append(tall.call())
	_check("jack: dead, he never stays standing on his spring: he falls over", stood.min() > 0.45 and fell.max() < 0.45, [stood, fell])

	# Cut again just as he hits the floor, pressed flat: both halves have their own shape again.
	bodies.clear()
	f = await _meet(player, JACK, 6.0)
	var whole = await _killed(f, "shot")
	await _until(func() -> bool: return not whole.first.rest.is_empty() and whole.first.skins.any(func(s) -> bool: return s.transform.basis.determinant() > 0.0 and not s.transform.is_equal_approx(whole.first.rest.get(s, s.transform))), 300)
	var pressed: bool = not whole.first.rest.is_empty()
	var sizes := {}
	for s in whole.first.rest:
		sizes[_size_of(whole.first.rest[s].basis)] = true
	var again = load("res://scripts/combat/hit_info.gd").make(10.0, FORWARD, "sword", 0, PackedStringArray(["melee"]))
	again.at = whole.first.middle()
	again.cut = load("res://scripts/combat/blade_cut.gd").make(again.at, whole.first.global_basis.y.normalized(), whole.first.global_basis.x.normalized(), Color.WHITE)
	var had: int = whole.pieces.size()
	bodies.land(whole.first, again, player)
	await _until(func() -> bool: return whole.pieces.size() > had, 60)
	await _until(func() -> bool: return whole.pieces.all(func(p) -> bool: return p.rest.is_empty()) or whole.pieces.all(func(p) -> bool: return p.linear_velocity.length() < 0.4), 900)
	var bent := []
	for p in whole.pieces.filter(func(x) -> bool: return x.called == whole.first.called):   # (his spring is long or short as he is)
		p.unbent()
		for s in p.skins:
			if not s.has_meta(&"inside") and not sizes.has(_size_of(s.transform.basis)):
				bent.append([p.called, _size_of(s.transform.basis)])
	_check("jack: cut just as the floor presses him flat, his halves aren't flat for good", pressed and whole.pieces.size() > had and bent.is_empty(), [pressed, had, whole.pieces.size(), sizes, bent])

	# A rifle: a few bullets.
	f = await _meet(player, JACK, 12.0)
	var bullets := 0
	while not f.health.is_dead and bullets < 9:
		_combat().strike(f, &"shot", 2.0, _combat().center(f))
		bullets += 1
		await physics_frame
	_check("jack: two or three bullets of a rifle", f.health.is_dead and bullets >= 2 and bullets <= 3, bullets)
	await _gone([f])

	# Punched at a wall: he comes back off it.
	bodies.clear()
	var wall := _test_box(HERE + Vector3(0, 10, -22), Vector3(60, 20, 1))
	f = await _meet(player, JACK, 5.0)
	var b = await _killed(f, "punch")
	var far := [0.0, 0.0]
	var back := [-99.0]
	for i in 260:
		await physics_frame
		if not is_instance_valid(b) or b.pieces.is_empty():
			break
		var z: float = b.first.middle().z - HERE.z
		far[0] = minf(far[0], z)
		if far[0] < -18.0:
			back[0] = maxf(back[0], z)
	_check("jack: your fist sends him against a wall 17 m off, and he comes back off it, past where he stood", far[0] < -19.0 and far[0] > -22.0 and back[0] > -5.0, [far[0], back[0]])
	wall.queue_free()

	# Lying there, he is hit again: up he goes.
	if is_instance_valid(b):
		await _until(func() -> bool: return b.pieces.all(func(p) -> bool: return p.linear_velocity.length() < 0.5), 480)
		var low: float = b.first.middle().y
		var from: Vector3 = b.first.middle() + Vector3(0.2, 2.0, 0.2)
		_fire_bullet(player, from, from.direction_to(b.first.middle()), 10.0)
		var top := [0.0]
		for i in 90:
			await physics_frame
			if is_instance_valid(b) and is_instance_valid(b.first):
				top[0] = maxf(top[0], b.first.middle().y - low)
		_check("jack: shoot the one that lies there, and he bounces again", top[0] > 0.8, top)

	# A dozen and more dead: only so many bodies stay.
	bodies.clear()
	var them := []
	for i in 14:
		them.append(_spawn_fighter(player.global_position + Vector3((i % 7 - 3) * 2.0, 0, -7.0 - 2.0 * (i / 7)), {}, JACK))
	await _frames(3)
	for x in them:
		_combat().strike(x, &"shot", 10.0, _combat().center(x))
		await physics_frame
	await _frames(20)
	var most: int = root.get_node("Fx").max_dead_bodies
	_check("jack: only as many bodies stay as your settings say", bodies.all.size() == mini(most, 14) and _living(them).is_empty(), [bodies.all.size(), most])
	bodies.clear()
	await _until(func() -> bool: return root.find_children("*", "JackBounces", true, false).is_empty(), 900)
	_check("jack: nothing goes on bouncing once the bodies are gone", root.find_children("*", "JackBounces", true, false).is_empty(), root.find_children("*", "JackBounces", true, false).size())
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
	var worst := {"stood still": 0, "lowest": 0.0, "highest": 0.0, "furthest": 0.0}
	var near := []
	var a := [0.0]
	player.global_position = Vector3(0, 0.1, 22.0)
	for i in 720:
		var at := Vector3(sin(a[0]), 0, cos(a[0])) * 22.0
		var way := Vector3(cos(a[0]), 0, -sin(a[0]))
		player.velocity = way * RUN + Vector3(at.x - player.global_position.x, 0, at.z - player.global_position.z) * 4.0
		player.rotation.y = atan2(-way.x, -way.z)
		a[0] += RUN / 60.0 / 22.0
		await physics_frame
		near.append(_living(them).filter(func(f) -> bool: return f.global_position.distance_to(player.global_position) < 30.0).size())
		for f in _living(them):
			var d: float = f.global_position.distance_to(was.get(f, Vector3.INF))
			still[f] = still.get(f, 0) + 1 if d < 0.01 else 0
			was[f] = f.global_position
			worst["stood still"] = maxi(worst["stood still"], still[f])
			worst["lowest"] = minf(worst["lowest"], f.global_position.y)
			worst["highest"] = maxf(worst["highest"], f.global_position.y)
			worst["furthest"] = maxf(worst["furthest"], f.global_position.distance_to(player.global_position))
	near.sort()
	_check("jack: twelve of them in the hall, you on your rounds: most of them stay near you", them.size() == 12 and _living(them).size() == 12 and near[near.size() / 2] >= 6, [them.size(), near[near.size() / 2]])
	_check("jack: none of them gets stuck there or falls out", worst["stood still"] < 150 and worst["lowest"] > -1.0 and worst["furthest"] < 90.0, worst)

	# You stand upstairs, 5 m up.
	var stand := Vector3(40.0, 5.1, -20.0)
	var up_there := func() -> int: return _living(them).filter(func(f) -> bool: return f.global_position.y > stand.y - 1.0 and f.global_position.distance_to(stand) < 14.0).size()
	var t := 0
	while t < 720 and up_there.call() < 5:
		player.global_position = stand
		player.velocity = Vector3.ZERO
		await physics_frame
		t += 1
	_check("jack: you go upstairs, and they come up there after you", up_there.call() >= 5, [up_there.call(), snappedf(t / 60.0, 0.1)])
	player.invulnerable = false
	await _mode_back()
