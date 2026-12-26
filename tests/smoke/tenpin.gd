extends "res://tests/helpers/comic_suite.gd"
## Tenpin: bowling pins that march in a triangle, on one beat. You slide into the point of it and all of them fly.

const TENPIN := "res://scenes/enemies/tenpin.tscn"
const LINEUP := "res://resources/lineups/tenpin.tres"
const FORWARD := Vector3.FORWARD
const HALL := 34


func sections() -> Array:
	return [
		section("tenpin", "Tenpin: ten of them make a triangle with its point at you, march in step, and close up when one falls", func() -> void: await _marches(_p())).on_main(),
		section("tenpinstrike", "Tenpin: you slide into the point and all ten fly; a corner, a dash, a fist, an explosion, a cut, a shot", func() -> void: await _strikes(_p())).on_main(),
		section("tenpinblow", "Tenpin: their headbutts fall on one beat as one blow, and one parry answers all of them", func() -> void: await _blows(_p())).on_main(),
		section("tenpindead", "Tenpin: a dead one lies there, flies again when you hit it, and is in shards after a few", func() -> void: await _dead(_p())).on_main(),
		section("tenpinhits", "Tenpin: one cut, one pistol shot, one punch, one slam kills it, the rifle takes three bullets", func() -> void: await _killed(_p())).on_main(),
		section("tenpinwave", "Tenpin: twenty of them fly at once, and every one of them flies out: none bursts in the air", func() -> void: await _twenty(_p())).on_main(),
		section("tenpinspots", "Tenpin: you stand in the open, in a corner, on a block: they get at you everywhere, and none stands in you or in another one", func() -> void: await _spots()).on_main(),
		section("tenpinhall", "Tenpin: both triangles in the hall while you run your rounds and go upstairs: none gets stuck or falls out", func() -> void: await _hall()).on_main(),
	]


# Their beat stands still while there are none of them, so it's where the last ones left it: each section begins at the start of it, as it does by itself.
func _start(player, feet := HERE) -> void:
	MarchMover._now = 0.0
	await super(player, feet)


## A triangle of `n` in its places, its point `gap` metres in front of you, coming at you.
func _triangle(player, gap: float, n := 10) -> Array:
	var out := []
	for i in n:
		var row := MarchMover.Troop.row_of(i)
		var at: Vector3 = player.global_position + Vector3((i - row * (row + 1) / 2 - row * 0.5) * 1.45, 0, -gap - row * 0.866 * 1.45)
		var f = _spawn_fighter(at, {}, TENPIN)
		f.rng.seed = 7 + i
		f.target = player
		f.look_at(Vector3(at.x, at.y, player.global_position.z))
		out.append(f)
	await _frames(2)
	for f in out:
		f.brain_on = true
		f.notice()
	return out


func _living(them: Array) -> Array:
	return them.filter(func(f) -> bool: return is_instance_valid(f) and not f.health.is_dead)


func _gone(them: Array) -> void:
	for f in them:
		if is_instance_valid(f):
			f.queue_free()
	load("res://scripts/fx/dead/dead_bodies.gd").clear()
	await _frames(3)


## How far they are from their places, on average, and the mean angle between their point and you.
func _shape(them: Array) -> Array:
	var living := _living(them)
	var t = living[0].mover.troop
	var off := 0.0
	for i in t.them.size():
		var d: Vector3 = t.them[i].global_position - t.spot(i, living[0].mover.gap)
		off += Vector2(d.x, d.z).length() / t.them.size()
	return [t.them.size(), snappedf(off, 0.01)]


## You slide for real: the keys held, at your own speed (`fast`: at this one). Back: [how many died, how fast you came, your least speed while you were among them, ...].
func _slides(player, them: Array, aside := 0.0, seconds := 1.6, fast := 0.0, each := Callable()) -> Array:
	player.rotation.y = 0.0
	Input.action_press("move_forward")
	await _frames(25)
	Input.action_press("slide")
	var least := [999.0, 0.0]
	var gone_by := [-1, -1]
	var moved := aside == 0.0
	for i in int(seconds * 60):
		if fast > 0.0 and player.sliding:
			player.velocity = Vector3(0, player.velocity.y, -fast)
		await physics_frame
		if each.is_valid():
			each.call()
		if not moved and player.global_position.z - them[0].global_position.z < 9.0:   # (past the point, at one of the corners behind it)
			moved = true
			player.global_position.x = them[0].global_position.x + aside
		var v: float = Vector2(player.velocity.x, player.velocity.z).length()
		var dead: int = them.size() - _living(them).size()
		if dead > 0 and gone_by[0] < 0:
			gone_by[0] = i
			least[1] = v
		if dead == them.size() and gone_by[1] < 0:
			gone_by[1] = i
		if gone_by[0] >= 0 and i < gone_by[0] + 20:
			least[0] = minf(least[0], v)
	Input.action_release("slide")
	Input.action_release("move_forward")
	return [them.size() - _living(them).size(), snappedf(least[1], 0.1), snappedf(least[0], 0.1), gone_by]


func _marches(player) -> void:
	seed(5)
	await _start(player)
	player.invulnerable = true
	# Spawned all over the place, they make the triangle on their way.
	var them := []
	for i in 10:
		var f = _spawn_fighter(HERE + Vector3(randf_range(-9, 9), 0, randf_range(-44, -34)), {}, TENPIN)
		f.target = player
		them.append(f)
	await _frames(2)
	for f in them:
		f.brain_on = true
		f.notice()
	var ticks := 0
	var shape := [0, 9.0]
	while ticks < 300 and shape[1] > 0.45:
		await physics_frame
		ticks += 1
		if ticks > 5:
			shape = _shape(them)
	_check("tenpin: ten of them scattered about make a triangle on their way to you", shape[0] == 10 and shape[1] <= 0.45, [shape, snappedf(ticks / 60.0, 0.1)])
	var from: Vector3 = them[0].mover.troop.middle
	var beats := {}
	for i in 60:
		await physics_frame
		for f in them:
			beats[floori(f.mover.steps())] = true
	var v: float = (them[0].mover.troop.middle - from).length()
	var t = them[0].mover.troop
	var to: Vector3 = player.global_position - t.middle
	var aim := rad_to_deg(absf(t.way.signed_angle_to(Vector3(to.x, 0, to.z).normalized(), Vector3.UP)))
	_check("tenpin: they come at about 7 m/s, with the point at you", v > 5.5 and v < 8.5 and aim < 8.0, [snappedf(v, 0.1), snappedf(aim, 0.1)])
	# The point falls: another one takes its place, and there's no hole.
	_put(player, HERE + Vector3(0, 0, 60))
	await _frames(60)
	for f in [t.them[0], t.them[4]]:
		f.health.take_damage(99.0, f.global_position + Vector3.UP)
	await _frames(90)
	shape = _shape(them)
	_check("tenpin: two of them fall, and the others close up", shape[0] == 8 and shape[1] < 0.6 and _living(them).size() == 8, shape)
	await _gone(them)

	await _over(player)


func _strikes(player) -> void:
	seed(5)
	await _start(player)
	var got := {}
	for how: String in ["the point", "a corner"]:
		_put(player, HERE)
		player.health = 50.0
		var them := await _triangle(player, 34.0)
		got[how] = await _slides(player, them, 0.0 if how == "the point" else 1.8)
		got[how].append(snappedf(player.health, 0.1))
		await _gone(them)
	_check("tenpin: you slide into the point of the triangle and all ten fly", got["the point"][0] == 10, got)
	var each_time := {}
	for fast: float in [15.0, 25.0]:
		each_time[fast] = []
		for k in 5 if fast < 20.0 else 3:
			await _hitstop_over()
			seed(40 + k)
			_put(player, HERE)
			var them := await _triangle(player, 24.0 + k * 0.7)
			each_time[fast].append((await _slides(player, them, 0.0, 1.6, fast))[0])
			await _gone(them)
	_check("tenpin: ...every time, at 15 m/s and at 25", each_time.values().all(func(n: Array) -> bool: return n.min() == 10), each_time)
	seed(5)
	_check("tenpin: it costs you no speed", got["the point"][2] > got["the point"][1] - 1.5, got)
	_check("tenpin: they're your kills: they heal you", got["the point"][4] > 50.0, got)
	_check("tenpin: you clip a corner, and only some of them go", got["a corner"][0] >= 2 and got["a corner"][0] <= 9, got)

	# A dash into the point; a fist, an explosion on the one in front; a cut and a shot: only that one.
	var fell := {}
	for how: String in ["dash", "fist", "explosion", "cut", "shot"]:
		await _hitstop_over()
		_put(player, HERE)
		var them := await _triangle(player, 9.0)
		var first = them[0]
		var at: Vector3 = _combat().center(first)
		var s: RefCounted = load("res://scripts/combat/strike.gd").new()
		match how:
			"dash":
				Input.action_press("move_forward")
				Input.action_press("dash")
				await _frames(3)
				Input.action_release("dash")
			"fist":
				s.throws = FORWARD
				_combat().strike_bare(first, &"punch", 10.0, at, s)
			"explosion":
				s.tags = PackedStringArray(["explosive"])
				_combat().strike_bare(first, &"hit", 10.0, at + Vector3(0, 0, 0.8), s)
			"cut":
				s.cut = load("res://scripts/combat/blade_cut.gd").make(at, Vector3.UP, Vector3.RIGHT, Color.WHITE)
				_combat().strike_bare(first, &"punch", 10.0, at, s)
			"shot":
				_combat().strike_bare(first, &"hit", 10.0, at, s)
		await _frames(60)
		Input.action_release("move_forward")
		fell[how] = 10 - _living(them).size()
		await _gone(them)
	_check("tenpin: a dash into the point, a fist or an explosion on the first one knock over a good part of them", fell["dash"] >= 5 and fell["fist"] >= 4 and fell["explosion"] >= 3, fell)
	_check("tenpin: a cut or a shot kills only the one it hits", fell["cut"] == 1 and fell["shot"] == 1, fell)
	await _over(player)


func _twenty(player) -> void:
	seed(5)
	await _start(player)
	player.invulnerable = true
	_put(player, HERE)
	var all: Array = load("res://scripts/fx/dead/dead_bodies.gd").all
	var them := await _triangle(player, 24.0, 20)
	var fast := {}   # (a body -> how fast it went the last time it was there)
	var got := {"most": 0, "burst flying": 0, "gone": 0}
	var looks := func() -> void:
		got["most"] = maxi(got["most"], all.size())
		for b in fast.keys():
			if not all.has(b):
				got["gone"] += 1
				got["burst flying"] += int(fast[b] > 1.0)
				fast.erase(b)
		for b in all:
			fast[b] = b.first.linear_velocity.length()
	var fell: Array = await _slides(player, them, 0.0, 6.5, 25.0, looks)
	var most: int = root.get_node("Fx").max_dead_bodies
	_check("tenpin: one slide through all twenty, and each of them flies out: more bodies than Max Dead Bodies till the first ones have come to rest", fell[0] >= 18 and got["most"] > most and got["burst flying"] == 0, [fell[0], got, most])
	_check("tenpin: ...then the oldest sink away, down to that many", all.size() <= most and got["gone"] >= fell[0] - most, [all.size(), got])
	await _gone(them)
	await _over(player)


func _blows(player) -> void:
	seed(5)
	await _start(player)
	var got := {}
	# (where in their beat they come: at 48 the first of them is at you just in time for one of its own, at 0 most of them are)
	for with: String in ["nothing", "guard 0", "guard 24", "guard 48"]:
		await _hitstop_over()
		MarchMover._now = with.to_int() / 60.0
		_put(player, HERE)
		player.health = player.max_health
		player.invulnerable = false
		var them := await _triangle(player, 3.0)
		var hits := []
		var on_hurt := func(amount: float, _x = null, _y = null) -> void: hits.append([Engine.get_physics_frames(), amount])
		player.hurt.connect(on_hurt)
		var inside := 0
		var down := 0
		var struck := 0   # (how many blow in the beat you parry)
		for i in 420:
			var strike := them.filter(func(f) -> bool: return f.move != null and f.stage == Fighter.Stage.TELL)
			var soon: bool = strike.any(func(f) -> bool: return f.falls_in() < 0.10) or them.any(func(f) -> bool: return f.stage == Fighter.Stage.STRIKE)
			player.sword.force_guard = with != "nothing" and soon
			struck = maxi(struck, strike.size())
			await physics_frame
			player.velocity = Vector3.ZERO
			inside = maxi(inside, them.filter(func(f) -> bool: return f.move != null and f.hit_shape(&"Knob").players_inside().has(player)).size())
			down = maxi(down, them.filter(func(f) -> bool: return f.is_down()).size())
			if with != "nothing" and down > 0:
				break
		player.sword.force_guard = false
		player.hurt.disconnect(on_hurt)
		got[with] = {"hits": hits.map(func(h: Array) -> Array: return [h[0] - (hits[0][0] if not hits.is_empty() else 0), h[1]]), "lost": player.max_health - player.health, "reached at once": inside, "struck": struck, "down": down, "alive": _living(them).size()}
		await _gone(them)
	_check("tenpin: standing in the middle of ten you lose a third of your health a beat at the most, in one blow", not got["nothing"]["hits"].is_empty() and got["nothing"]["hits"].all(func(h: Array) -> bool: return h[1] <= 33.4 and h[1] > 0.0), got["nothing"])
	var parried := got.values().slice(1)
	_check("tenpin: one perfect parry answers all of them: nothing lost, and all that struck lie there, be it one of them or most",
		parried.all(func(g: Dictionary) -> bool: return g["lost"] == 0.0 and g["down"] == g["struck"] and g["down"] > 0) and parried[0]["down"] >= 5 and parried[2]["down"] < 5, parried)
	# Told to, at any moment: it does it, and on the beat.
	_put(player, HERE)
	player.invulnerable = true
	var three := await _triangle(player, 2.0, 3)
	var fell := []
	for i in 5:
		await _frames(17)
		three[0].cancel_move()
		var did: bool = three[0].force_move(&"headbutt")
		await _until(func() -> bool: return three[0].move == null or three[0].stage == Fighter.Stage.STRIKE, 200)
		fell.append([did and three[0].stage == Fighter.Stage.STRIKE, snappedf(fposmod(three[0].mover.steps() + 2.0, 4.0) - 2.0, 0.05)])
	_check("tenpin: told to headbutt at any moment it does, and it falls on the beat", fell.all(func(r: Array) -> bool: return r[0] and absf(r[1]) < 0.5), fell)
	await _gone(three)
	await _over(player)


func _dead(player) -> void:
	seed(5)
	await _start(player)
	var bodies: Script = load("res://scripts/fx/dead/dead_bodies.gd")
	var f = await _meet(player, TENPIN, 8.0)
	var s: RefCounted = load("res://scripts/combat/strike.gd").new()
	s.throws = FORWARD
	_combat().strike_bare(f, &"punch", 10.0, _combat().center(f), s)
	await _frames(4)
	var b = bodies.all.back()
	var top := 0.0
	var spin := 0.0
	var from: Vector3 = b.first.middle()
	var ticks := 0
	while ticks < 420 and not (ticks > 30 and b.first.linear_velocity.length() < 0.4):
		await physics_frame
		ticks += 1
		top = maxf(top, b.first.linear_velocity.length())
		if ticks == 10:
			spin = b.first.angular_velocity.length()
	var far: float = Vector2(b.first.middle().x - from.x, b.first.middle().z - from.z).length()
	_check("tenpin: a fist sends one flying, turning over and over, and it rolls out and lies there", top > 15.0 and spin > 5.0 and far > 12.0 and far < 80.0 and ticks < 420, [snappedf(top, 0.1), snappedf(spin, 0.1), snappedf(far, 0.1), snappedf(ticks / 60.0, 0.1), b.pieces.size()])
	var again := 0.0
	var took := 0
	while is_instance_valid(b) and not b.is_queued_for_deletion() and took < 8:
		took += 1
		s.kind = &"punch"
		_combat().now = s
		b.take(_combat().hit_info(&"punch", 10.0, b.first.middle()), b.first)
		await _frames(3)
		if is_instance_valid(b) and not b.is_queued_for_deletion():
			again = maxf(again, b.first.linear_velocity.length())
		await _frames(25)
	_check("tenpin: hit again it flies again, and after about three it's in shards", again > 6.0 and took >= 2 and took <= 4, [snappedf(again, 0.1), took])
	await _gone([f])
	# Cut in two, or shot: nothing of it stands there like one that's alive.
	var stands := {}
	for how: String in ["cut", "cut low", "shot"]:
		await _hitstop_over()
		_put(player, HERE)
		var them := []
		for i in 4:
			them.append(_spawn_fighter(HERE + Vector3(-4.5 + 3.0 * i, 0, -6), {}, TENPIN))
		await _frames(5)
		for o in them:
			var at: Vector3 = o.global_position + Vector3.UP * (0.6 if how == "cut low" else 1.0)
			var with: RefCounted = load("res://scripts/combat/strike.gd").new()
			if how != "shot":
				with.cut = load("res://scripts/combat/blade_cut.gd").make(at, Vector3(0.15, 1, 0).normalized(), Vector3(1, -0.15, 0).normalized(), Color.WHITE)
			_combat().strike_bare(o, &"hit" if how == "shot" else &"punch", 10.0, at, with)
		await _frames(120)
		var upright := {}
		for i in 15:   # (a head that still rolls is upright for a moment each time round: that's not standing)
			for d in bodies.all:
				for p in d.pieces:
					upright[p] = upright.get(p, 0) + int(p.global_basis.y.y > 0.8 and p.box.size.y > 0.5)
			await _frames(1)
		stands[how] = [upright.values().count(15), upright.size()]
		await _gone(them)
	_check("tenpin: cut in two or shot, two seconds later no piece of it stands upright", stands.values().all(func(r: Array) -> bool: return r[0] == 0 and r[1] >= 4) and stands["cut"][1] >= 8, stands)
	await _over(player)


func _killed(player) -> void:
	seed(5)
	await _start(player)
	var got := {}
	for how: Array in [["sword", 2.2], ["fist", 1.8], ["pistol", 9.0]]:
		await _hitstop_over()
		_put(player, HERE)
		await _hold_weapon(player, Weapons.slot_of(&"pistol" if how[0] == "pistol" else &"sword"))
		var f = await _meet(player, TENPIN, how[1])
		_aim_at(player, _combat().center(f))
		await _frames(2)
		match how[0]:
			"sword": player.sword.slash()
			"fist": player.fist.punch()
			"pistol": player.gun.shoot()
		await _frames(30)
		got[how[0]] = f.health.is_dead
		await _gone([f])
	_put(player, HERE)
	var under = await _meet(player, TENPIN, 6.0)
	_put(player, under.global_position + Vector3(0, 6, 1.5))
	player.velocity = Vector3.ZERO
	await _frames(2)
	player.slam.start()
	await _until(func() -> bool: return under.health.is_dead, 90)
	got["slam"] = under.health.is_dead
	await _gone([under])
	_put(player, HERE)
	_check("tenpin: one cut of your sword, one punch, one pistol shot, one slam next to it kills it", not got.values().has(false), got)
	var f = await _meet(player, TENPIN, 8.0)
	var bullets := 0
	while not f.health.is_dead and bullets < 8:
		bullets += 1
		var from: Vector3 = _combat().center(f) + Vector3(0, 0, 4)
		_fire_bullet(player, from, FORWARD, 2.0)
		await _frames(8)
	_check("tenpin: the rifle takes two or three bullets", bullets == 2 or bullets == 3, bullets)
	await _gone([f])
	await _over(player)


# Twenty of them round you, you stand still: how near they are, to you and to each other, and what they do to you.
func _spots() -> void:
	var player = await _switch_mode(HALL, 20)
	var arena: Node = root.find_children("*", "PickArena", true, false)[0]
	arena.lineups.assign([load(LINEUP)])
	player.invulnerable = true
	var each: float = load("res://resources/enemies/tenpin/headbutt.tres").hits[0].damage * Fighter.damage_scale
	var got := {}
	for spot: Array in [["in the open", Vector3(0, 0.1, 20), Vector3(0, 0, -1)], ["in a corner", Vector3(51.4, 0.1, -51.4), Vector3(-1, 0, 1)], ["on a block", Vector3(-10, 2.6, -36), Vector3(0, 0, 1)]]:
		seed(3)
		arena.bring(0)
		await _frames(3)
		var them: Array = arena.find_children("*", "Fighter", true, false)
		var into: Vector3 = spot[2].normalized()
		for i in them.size():   # (not far to walk)
			@warning_ignore("integer_division")
			them[i].global_position = Vector3(spot[1].x, 0.05, spot[1].z) + into * (9.0 + 1.5 * (i / 5)) + into.cross(Vector3.UP) * 1.5 * (i % 5 - 2)
			them[i].target = player
			them[i].notice()
		player.health = player.max_health
		var hits := []   # ([when, how many of them that was, how many struck])
		var strike := {}   # (who strikes on this beat)
		var on_hurt := func(amount: float, _x = null, _y = null) -> void: hits.append([Engine.get_physics_frames(), amount / each, strike.size()])
		player.hurt.connect(on_hurt)
		var near := 99.0
		var in_it := {}   # (two of them -> for how many ticks on end they've been in each other)
		var longest := 0
		var up := 0
		for i in 540:
			player.global_position = spot[1]
			player.velocity = Vector3.ZERO
			player.invulnerable = i < 60
			player.health = player.max_health
			var blow := them.filter(func(f) -> bool: return f.move != null and f.stage in [Fighter.Stage.TELL, Fighter.Stage.STRIKE])
			if blow.is_empty():
				strike.clear()
			for f in blow:
				strike[f] = true
			await physics_frame
			if i < 300:
				continue
			var stand := them.filter(func(f) -> bool: return f.flight == null and f.is_on_floor())
			up = maxi(up, stand.filter(func(f) -> bool: return absf(f.global_position.y - spot[1].y) < 0.5).size())
			for f in stand:
				if absf(f.global_position.y - spot[1].y) < 1.5:
					near = minf(near, Vector2(f.global_position.x - spot[1].x, f.global_position.z - spot[1].z).length())
			var now := {}
			for x in stand.size():
				for y in range(x + 1, stand.size()):
					if stand[x].global_position.distance_to(stand[y].global_position) < 0.55:
						var two := [stand[x].get_instance_id(), stand[y].get_instance_id()]
						now[two] = in_it.get(two, 0) + 1
						longest = maxi(longest, now[two])
			in_it = now
		player.hurt.disconnect(on_hurt)
		player.invulnerable = true
		got[spot[0]] = {"nearest to you": snappedf(near, 0.01), "ticks two were in each other": longest, "on your floor": up, "hits": hits.map(func(h: Array) -> Array: return [h[0] - hits[0][0], h[1], h[2]])}
		await _gone(them)
	_check("tenpin: none of them stands in you, in the open, in a corner or on a block", got.values().all(func(g: Dictionary) -> bool: return g["nearest to you"] > 1.05 and g["on your floor"] >= 5), got)
	_check("tenpin: ...nor in another one: where one lands on another's spot they're apart again at once", got.values().all(func(g: Dictionary) -> bool: return g["ticks two were in each other"] <= 6), got)
	# (How many reach you at once is luck: on the block, where both triangles get at you, mostly 7 to 12 of the twenty, 17 the most seen. So the check only says that no more hit you than struck.)
	_check("tenpin: ...and you aren't safe anywhere: they hit you, all that reach you as one blow a beat, and no more of them than struck", got.values().all(func(g: Dictionary) -> bool:
		var h: Array = g["hits"]
		return h.size() >= 2 and h.all(func(x: Array) -> bool: return is_equal_approx(x[1], roundf(x[1])) and x[1] <= x[2] + 0.01) \
			and range(1, h.size()).all(func(i: int) -> bool: return h[i][0] - h[i - 1][0] > 60)), got)
	player.invulnerable = false
	await _mode_back()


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
	var a := [0.0]
	player.global_position = Vector3(0, 0.1, 22.0)
	for i in 600:
		var at := Vector3(sin(a[0]), 0, cos(a[0])) * 22.0
		var way := Vector3(cos(a[0]), 0, -sin(a[0]))
		player.velocity = way * RUN + Vector3(at.x - player.global_position.x, 0, at.z - player.global_position.z) * 4.0
		player.rotation.y = atan2(-way.x, -way.z)
		a[0] += RUN / 60.0 / 22.0
		await physics_frame
		for f in _living(them):
			var d: float = f.global_position.distance_to(was.get(f, Vector3.INF))
			still[f] = still.get(f, 0) + 1 if d < 0.01 else 0
			was[f] = f.global_position
			worst["stood still"] = maxi(worst["stood still"], still[f])
			worst["lowest"] = minf(worst["lowest"], f.global_position.y)
			worst["furthest"] = maxf(worst["furthest"], f.global_position.distance_to(player.global_position))
	_check("tenpin: twenty of them in the hall, you on your rounds: none gets stuck or falls out", _living(them).size() == 20 and worst["stood still"] < 150 and worst["lowest"] > -1.0 and worst["furthest"] < 90.0, [_living(them).size(), worst])
	var stand := Vector3(40.0, 5.1, -20.0)
	var up_there := func() -> int: return _living(them).filter(func(f) -> bool: return f.global_position.y > stand.y - 1.0 and f.global_position.distance_to(stand) < 14.0).size()
	var t := 0
	while t < 900 and up_there.call() < 8:
		player.global_position = stand
		player.velocity = Vector3.ZERO
		await physics_frame
		t += 1
	_check("tenpin: you go upstairs, and they come up there after you", up_there.call() >= 8, [up_there.call(), snappedf(t / 60.0, 0.1)])
	player.invulnerable = false
	await _mode_back()
