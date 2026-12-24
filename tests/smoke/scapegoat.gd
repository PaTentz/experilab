extends "res://tests/helpers/comic_suite.gd"
## Scapegoat: as long as it lives, what you do to the enemies near it happens to it instead. It never attacks; come for it and it gallops off.

const IT := "res://scenes/enemies/scapegoat.tscn"
const DUMMY := "res://scenes/enemies/test_dummy.tscn"
const SIDEKICK := "res://scenes/enemies/sidekick.tscn"
const BACKBREAKER := "res://scenes/enemies/backbreaker.tscn"

var _walls: Array[Node] = []


func sections() -> Array:
	return [
		section("scapegoat", "What you do to the others happens to the Scapegoat, and you see it", func() -> void: await _takes_it(_p())).on_main(),
		section("scapegoatruns", "The Scapegoat stands behind the others, runs when you come and has to get its breath back", func() -> void: await _runs(_p())).on_main(),
		section("scapegoatdies", "The Scapegoat dead, through the others and by itself: they fall, its body stays, nothing is left", func() -> void: await _dies(_p())).on_main(),
		section("scapegoatfriend", "The Scapegoat fought with a friend online: it takes it for the others in both games; and a Tapeworm it covers", func() -> void:
			await _with_a_friend(_p())
			await _takes_a_cut(_p())).on_main(),
		section("scapegoathunt", "You hunt the Scapegoat through a room and over a ledge: it gets stuck nowhere", func() -> void: await _hunted(_p())).on_main(),
		section("scapegoatmix", "The Scapegoat with several things at once: a hit that sets off another one, others that lie there already, knocked down as it gallops", func() -> void: await _mixed(_p())).on_main(),
		section("scapegoathigh", "The Scapegoat, you and the others on different floors: it stays on theirs, and gallops up and down a ramp", func() -> void: await _up_and_down(_p())).on_main(),
		section("scapegoathall", "The Scapegoat in the endless hall: down from a high block after the others, and the last one alive you catch it wherever it is", func() -> void: await _in_the_hall()).on_main(),
	]


## One of them there, looking at you. `thinks`: it goes where it likes (none of its moves).
func _one(player, scene: String, at: Vector3, thinks := false, def_values := {}):
	if scene == DUMMY and not def_values.has("tier"):   # (it's a mini-boss by itself)
		def_values["tier"] = FighterDef.Tier.NORMAL
	var f = _spawn_fighter(at, def_values, scene)
	f.rng.seed = 7
	f.target = player
	f.look_at(Vector3(player.global_position.x, f.global_position.y, player.global_position.z))
	await _frames(2)
	f.notice()
	f.brain_on = thinks
	for m in f.moves:
		f.blocked[m.id] = true
	return f


func _rig(f) -> Node3D:
	return f.get_node("Body/Rig")


func _bears(f) -> Node:
	return f.get_node("Bears")


## What each of the two loses while `doing` (and `frames` after it).
func _lose(a, b, doing: Callable, frames := 1) -> Array:
	var was := [a.health.health, b.health.health]
	await doing.call()
	await _frames(frames)
	return [snappedf(was[0] - a.health.health, 0.01), snappedf(was[1] - b.health.health, 0.01)]


# Two that a friend's game runs, and the same two there, far off: what goes over the line goes from the one to the other here.
func _with_a_friend(player) -> void:
	await _start(player)
	player.invulnerable = true
	var hits = _combat()
	var strings: GDScript = load("res://scripts/enemies/fighter/fighter_strings.gd")
	var away := Vector3(0, 0, 90)
	var there: Array = [await _one(player, SIDEKICK, HERE + away, false, {"max_health": 5000.0}), await _one(player, IT, HERE + away + Vector3(5, 0, -9), false, {"max_health": 100.0})]
	var here: Array = [await _one(player, SIDEKICK, HERE + Vector3(0, 0, -4), false, {"max_health": 5000.0}), await _one(player, IT, HERE + Vector3(5, 0, -13), false, {"max_health": 100.0})]
	var told: Array = []   # [which of the two, the hit, what came of it]
	for i in 2:
		strings.put_on(here[i], func() -> Array: return [], func() -> Node3D: return player, func(h, r) -> void: told.append([i, h, r]))
	await _frames(3)
	var over := func(t: Array) -> void: strings.lands(there[t[0]], strings.unpack(there[t[0]], bytes_to_var(var_to_bytes(strings.pack(here[t[0]], t[1]))), player), t[2].damage, t[2].killed)
	hits.strike(here[0], &"sword", 10.0, hits.center(here[0]))
	await _hitstop_over()
	var one: Array = told.map(func(t: Array) -> int: return t[0])
	for t in told:
		over.call(t)
	var soaked: Array = [_rig(here[1]).wounds(), _rig(there[1]).wounds()]
	_check("scapegoat with a friend: you hit one of theirs, and in their game too only the goat pays for it, and bleeds", one == [1] and there[0].health.health == 5000.0 and here[0].health.health == 5000.0
		and is_equal_approx(there[1].health.health, 90.0) and is_equal_approx(here[1].health.health, 90.0) and soaked[0][0] > 0.05 and is_equal_approx(soaked[0][0], soaked[1][0]), [one, there[1].health.health, here[1].health.health, soaked])
	# They hit it there: here it shows. And it gallops as it does there.
	hits.strike(there[0], &"shot", 20.0, hits.center(there[0]))
	_rig(here[1]).bleats = 0.0
	var line := func() -> void:
		for part in ["Bears", "Mover"]:
			here[1].get_node(part).shows(bytes_to_var(var_to_bytes(there[1].get_node(part).tells())))
	line.call()
	var more: Array = [_rig(here[1]).wounds()[0], _rig(there[1]).wounds()[0], _rig(here[1]).bleats]
	there[1].mover._run_to(there[1], there[1].global_position + Vector3(0, 0, -20))
	line.call()
	await _frames(25)
	_check("scapegoat with a friend: what they do to it you see on yours, its wounds and its gallop", more[0] > soaked[0][0] + 0.1 and absf(more[0] - more[1]) < 0.02 and more[2] == 1.0 and _rig(here[1]).fours > 0.9, [more, _rig(here[1]).fours])
	# You kill it: dead in their game, and there the others fall, not in yours (their game says so).
	told.clear()
	hits.strike(here[1], &"sword", 500.0, hits.center(here[1]))
	await _hitstop_over()
	var mine: bool = here[0].is_down()
	over.call(told[0])
	await _frames(2)
	_check("scapegoat with a friend: you kill it, it's dead in their game, and the one it covered falls there", here[1].health.is_dead and there[1].health.is_dead and there[0].is_down() and not mine and not Fighter.bears.is_valid(), [there[1].health.is_dead, there[0].is_down(), mine])
	here[0].queue_free()
	there[0].queue_free()
	await _over(player)


# Through a Tapeworm, too: your cut goes to the goat, so the worm stays whole.
func _takes_a_cut(player) -> void:
	await _start(player, HERE + Vector3(0, 0, 70))
	player.invulnerable = true
	var worm = await _meet(player, "res://scenes/enemies/tapeworm.tscn", 8.0, false, {"max_health": 5000.0})
	await _run(player, Vector3.FORWARD, 4.0)
	var rig = _rig(worm)
	var goat = await _one(player, IT, player.global_position + Vector3(8, 0, 4), false, {"max_health": 5000.0})
	var cut := func(at: Vector3) -> void:
		var blow = load("res://scripts/combat/strike.gd").new()
		blow.cut = load("res://scripts/combat/blade_cut.gd").make(at, Vector3.UP, Vector3.RIGHT, Color.WHITE)
		_combat().strike(worm, &"sword", 10.0, at, blow)
	var whole: int = rig.segments()
	var lost: Array = await _lose(worm, goat, func() -> void: cut.call(rig._p[25]))
	var after: int = rig.segments()
	goat.queue_free()
	await _hitstop_over()
	await _frames(2)
	cut.call(rig._p[25])
	_check("scapegoat: a Tapeworm it covers can't be cut in two either, and the goat pays for a plain cut; without it, it can", after == whole and lost == [0.0, 10.0] and rig.segments() < whole, [whole, after, lost, rig.segments()])
	worm.queue_free()
	await _over(player)


func _takes_it(player) -> void:
	await _start(player)
	player.invulnerable = true
	var hits = _combat()
	var other = await _one(player, DUMMY, HERE + Vector3(0, 0, -4), false, {"max_health": 5000.0})
	var without: Array = await _lose(other, other, func() -> void: hits.strike(other, &"sword", 10.0, hits.center(other)))
	var asked_before: bool = Fighter.bears.is_valid()
	var goat = await _one(player, IT, HERE + Vector3(5, 0, -16), false, {"max_health": 5000.0})
	_check("scapegoat: without it a hit is the other's own, and nobody is asked", without[0] == 10.0 and not asked_before and Fighter.bears.is_valid(), [without, asked_before])

	# Every kind of hit, each once.
	var got := {}
	for kind: StringName in [&"sword", &"shot", &"punch", &"hook", &"slam", &"explosion"]:
		got[kind] = await _lose(other, goat, func() -> void: hits.strike(other, kind, 10.0, hits.center(other)))
	got["a real bullet"] = await _lose(other, goat, func() -> void: _fire_bullet(player, other.global_position + Vector3(0, 1.4, 6), Vector3.FORWARD, 10.0), 20)
	await _hitstop_over()
	var burning = load(BOOK).find(&"burning")
	other.conditions.apply(burning)
	var burns: Array = await _lose(other, goat, func() -> void: await _frames(60))
	got["it burns"] = burns
	other.conditions.clear()
	await _frames(20)
	_check("scapegoat: whatever you hit the other with, the other takes nothing and the goat takes it all",
		got.values().all(func(g: Array) -> bool: return g[0] == 0.0 and g[1] > 1.5) and got[&"sword"][1] == 10.0 and got[&"shot"][1] == 10.0, got)
	var s = load("res://scripts/combat/strike.gd").new()
	s.builds[burning] = 30.0
	hits.strike(other, &"shot", 1.0, hits.center(other), s)
	_check("scapegoat: what a hit sets on fire is the goat", goat.conditions.filled(burning) > 0.5 and other.conditions.filled(burning) == 0.0, [goat.conditions.filled(burning), other.conditions.filled(burning)])
	goat.conditions.clear()

	# A slash of your own sword, running past the other at your full speed.
	_put(player, HERE + Vector3(1.6, 0, 9))
	player.rotation.y = 0.0
	var fast := [0.0]
	var cut: Array = await _lose(other, goat, func() -> void:
		fast[0] = await _run(player, Vector3.FORWARD, 1.0, RUN, func(i: int) -> void:
			if i == 40:
				player.sword.slash()), 30)
	_check("scapegoat: your own slash at your full speed, too", fast[0] > RUN - 1.0 and cut[0] == 0.0 and cut[1] >= 8.0, [fast[0], cut])
	await _hitstop_over()

	# What you see of it: the wound where it was hit, a thread from the one to the other that ends, its mouth, its bell; the other only jerks.
	var rig := _rig(goat)
	var threads = _bears(goat).get_child(0)
	await _until(func() -> bool: return threads.flying() == 0 and rig.bleats == 0.0, 200)
	other.feel.twitch = 0.2
	var body: Node3D = other.get_node("Body")
	var stood: Vector3 = body.rotation
	var at: Vector3 = other.global_position + Vector3(0, 1.3, 0.3)
	var was_open: float = rig.head.get_instance_shader_parameter(&"cuts") if rig.head.get_instance_shader_parameter(&"cuts") != null else 0.0
	hits.strike(other, &"shot", 10.0, other.global_position + Vector3(0, other.top_y() - other.global_position.y - 0.05, 0.1))
	var head_open: float = rig.head.get_instance_shader_parameter(&"cuts")
	var flies: int = threads.flying()
	var t = threads._threads.filter(func(x) -> bool: return x.age >= 0.0)[0]
	var ends := [t.a.distance_to(other.global_position + Vector3(0, 1.8, 0)), t.b.distance_to(rig.head.global_position)]
	var jaw := 0.0
	var bell := 0.0
	var jerk := 0.0
	var ticks := 0
	while threads.flying() > 0 and ticks < 200:
		await physics_frame
		ticks += 1
		jaw = maxf(jaw, -rig.jaw.rotation.x)
		bell = maxf(bell, rig.bell.global_basis.y.angle_to(Vector3.UP))
		jerk = maxf(jerk, body.rotation.distance_to(stood))
	_check_all("scapegoat: you see what happens", {"a wound opens on its head": head_open > was_open + 0.3, "one thread": flies == 1, "from the one to the goat's head": ends[0] < 1.0 and ends[1] < 0.9, "it ends": ticks >= 20 and ticks <= _bears(goat).thread_time * 60.0 + 4,
		"it bleats": jaw > 0.25, "its bell swings": bell > 0.3, "the other jerks": jerk > 0.05, "and doesn't fall": not other.is_down()}, {"open": [was_open, head_open], "ends": ends, "ticks": ticks, "jaw": jaw, "bell": bell, "jerk": jerk})
	hits.strike(other, &"shot", 10.0, at)
	hits.strike(other, &"shot", 10.0, at)
	hits.strike(other, &"shot", 10.0, at)
	_check("scapegoat: a blast of pellets is one thread", threads.flying() == 1, threads.flying())
	var dark := func() -> int: return rig._wool.filter(func(w) -> bool: return w.node.material_override == rig.soaked).size()
	var clean: int = dark.call()
	hits.strike(other, &"shot", 2500.0, at)
	var half: int = dark.call()
	_check("scapegoat: half its health gone, about half of its wool is dark with blood", clean <= 2 and half >= 6 and half <= 11, [clean, half])

	# Too far off, the place itself, a mini-boss: not covered.
	await _hitstop_over()
	var strike := func() -> void: hits.strike(other, &"sword", 10.0, hits.center(other))
	var lava: Array = await _lose(other, goat, func() -> void: hits.strike(other, &"hazard", 10.0, hits.center(other)))
	goat.place_at(other.global_position + Vector3(0, 0, -38))
	var near: Array = await _lose(other, goat, strike)
	goat.place_at(other.global_position + Vector3(0, 0, -43))
	var far: Array = await _lose(other, goat, strike)
	goat.place_at(HERE + Vector3(5, 0, -16))
	var big = await _one(player, DUMMY, HERE + Vector3(-6, 0, -6), false, {"max_health": 5000.0, "tier": FighterDef.Tier.MINI_BOSS})
	var boss: Array = await _lose(big, goat, func() -> void: hits.strike(big, &"sword", 10.0, hits.center(big)))
	_check("scapegoat: not what the lava does, not further than 40 metres from it, not for a mini-boss", lava[0] > 0.0 and lava[1] == 0.0 and near == [0.0, 10.0] and far == [10.0, 0.0] and boss == [10.0, 0.0], [lava, near, far, boss])

	# Two of them: the nearest one takes it. Yourself at it: twice as much.
	var second = await _one(player, IT, HERE + Vector3(-3, 0, -9), false, {"max_health": 5000.0})
	var two: Array = await _lose(goat, second, strike)
	var own: Array = await _lose(other, goat, func() -> void: hits.strike(goat, &"sword", 10.0, _rig(goat).chest.global_position + Vector3(0, 0, 0.3)))
	_check("scapegoat: of two goats the nearest one takes it; hit yourself, it loses twice as much", two == [0.0, 10.0] and own == [0.0, 20.0], [two, own])
	for f in [other, goat, big, second]:
		f.queue_free()
	await _frames(3)
	_check("scapegoat: all goats gone, nobody is asked any more", not Fighter.bears.is_valid(), Fighter.bears.is_valid())
	player.invulnerable = false
	await _over(player)


func _runs(player) -> void:
	await _start(player)
	var others := []
	for x: float in [-4.0, 0.0, 4.0]:
		others.append(await _one(player, DUMMY, HERE + Vector3(x, 0, -14), false, {"max_health": 5000.0}))
	var goat = await _one(player, IT, HERE + Vector3(13, 0, -20), true, {"max_health": 5000.0})
	var rig := _rig(goat)
	# Left alone it walks upright, slowly, to where the others are between you and it, and looks at you.
	var fast := 0.0
	var low := 0.0
	var turned := 0.0
	for i in 480:
		await physics_frame
		fast = maxf(fast, Vector2(goat.velocity.x, goat.velocity.z).length())
		low = maxf(low, rig.fours)
		if i > 60:
			var to_you: Vector3 = (player.global_position + Vector3.UP * 1.3 - rig.head.global_position).normalized()
			turned = maxf(turned, rad_to_deg((-rig.head.global_basis.z).angle_to(to_you)))
	var to: Vector3 = goat.global_position - player.global_position
	var aside := rad_to_deg(absf(atan2(to.x, -to.z)))
	_check_all("scapegoat: left alone it goes behind the others", {"behind them": -to.z > 18.0 and aside < 20.0, "walking": fast > 1.5 and fast < 3.5, "upright": low == 0.0, "looking at you": turned < 25.0}, {"at": to, "aside": aside, "fast": fast, "low": low, "turned": turned})

	# You run at it: on all fours and off, looking back at you; then it's up again and can't for a while.
	player.invulnerable = false
	player.health = player.max_health
	for o in others:
		o.queue_free()
	var way := func() -> Vector3: return (goat.global_position - player.global_position) * Vector3(1, 0, 1)
	var from := [Vector3.ZERO, -1, 0.0, 0.0, 0.0]   # (where and when it set off, its top speed, how much on all fours, when it was up again)
	var caught := -1
	var yours: float = player.run_speed
	player.run_speed = RUN
	Input.action_press("move_forward")
	for i in 420:
		var w: Vector3 = way.call()
		player.rotation.y = atan2(-w.x, -w.z)
		player.velocity = Vector3(w.normalized().x * RUN, player.velocity.y, w.normalized().z * RUN)
		await physics_frame
		if goat.mover.on_all_fours and from[1] < 0:
			from[0] = goat.global_position
			from[1] = i
		if from[1] >= 0:
			from[2] = maxf(from[2], Vector2(goat.velocity.x, goat.velocity.z).length())
			from[3] = maxf(from[3], rig.fours)
			if w.length() < 2.2:
				caught = i
				break
	Input.action_release("move_forward")
	player.run_speed = yours
	var ran: float = (goat.global_position - from[0]).length()
	var upright: bool = not goat.mover.on_all_fours
	_check_all("scapegoat: you run at it", {"it's on all fours and off": from[1] >= 0 and from[3] > 0.95 and from[2] > 12.0, "a good way": ran > 18.0, "you catch it as it stands up again": caught > 0 and upright, "not at once": caught - from[1] > 80 and caught - from[1] < 260},
		{"set off": from[1], "caught": caught, "ran": ran, "fast": from[2], "fours": from[3]})
	var hp: float = goat.health.health
	var stays := 0
	while not goat.mover.on_all_fours and stays < 400:
		await physics_frame
		stays += 1
		if stays == 50:
			_combat().strike(goat, &"sword", 10.0, _rig(goat).chest.global_position)
	_check("scapegoat: then it has to get its breath back: two seconds and more you can hit it, twice as hard", stays > 100 and stays < 260 and hp - goat.health.health == 20.0, [stays, hp - goat.health.health])
	await _until(func() -> bool: return not goat.mover.on_all_fours, 200)
	await _frames(80)
	_check("scapegoat: it's up on two legs again", rig.fours < 0.05 and rig.head.global_position.y - goat.global_position.y > 2.3, [rig.fours, rig.head.global_position.y - goat.global_position.y])

	# It never did a thing to you.
	_check("scapegoat: it has no attacks and never hurt you", goat.moves.is_empty() and player.health >= player.max_health, [goat.moves.size(), player.health])

	# The others left it behind: it gallops after them.
	var gone = await _one(player, DUMMY, goat.global_position + Vector3(0, 0, -39), false, {"max_health": 5000.0})
	_put(player, gone.global_position + Vector3(0, 0, -14))
	var before: float = goat.global_position.distance_to(gone.global_position)
	var gallops := false
	for i in int((goat.mover.breather + 2.0) * 60.0):
		await physics_frame
		gallops = gallops or goat.mover.on_all_fours
	var after: float = goat.global_position.distance_to(gone.global_position)
	_check("scapegoat: the others too far off, it gallops after them", before > 35.0 and gallops and after < goat.mover.follows_from + 1.0, [before, gallops, after])
	gone.queue_free()
	goat.queue_free()
	await _over(player)


func _dies(player) -> void:
	await _start(player)
	player.invulnerable = true
	var hits = _combat()
	var got := {}
	var ok := {}
	for kind: StringName in [&"shot", &"sword", &"punch", &"explosion"]:
		_put(player, HERE + Vector3(0, 0, 5.0))
		var other = await _one(player, SIDEKICK, HERE, false, {"max_health": 5000.0})
		var plain = await _one(player, DUMMY, HERE + Vector3(-5, 0, -3), false, {"max_health": 5000.0})
		var goat = await _one(player, IT, HERE + Vector3(4, 0, -11), false)
		var bodies: Script = load("res://scripts/fx/dead/dead_bodies.gd")
		goat.health.health = 5.0
		var id: int = goat.get_instance_id()
		var r = hits.strike(other, kind, 10.0, hits.center(other))
		await _frames(2)
		var fell: bool = other.is_down() and other.health.health == 5000.0
		await _until(func() -> bool: return bodies.all.any(func(x) -> bool: return x.was_alive == id), 60)
		var mine: Array = bodies.all.filter(func(x) -> bool: return x.was_alive == id)
		var b = mine[0] if not mine.is_empty() else null
		var down := 0
		while other.is_down() and down < 300:
			await physics_frame
			down += 1
		var after: Array = await _lose(other, plain, func() -> void: hits.strike(other, &"shot", 10.0, hits.center(other)))
		await _frames(60)
		var lies := INF
		var back := 0.0
		var dark := false
		if b != null:
			await _until(func() -> bool: return b.pieces[0].linear_velocity.length() < 0.5 and b.pieces[0].middle().y - HERE.y < 1.0, 300)
			lies = b.pieces[0].middle().y - HERE.y
			back = -b.first.global_basis.z.y if is_instance_valid(b.first) else 0.0
			dark = b.find_children("*", "MeshInstance3D", true, false).any(func(m) -> bool: return m.material_override != null and m.material_override.resource_path.ends_with("scapegoat_soaked.tres"))
		got[kind] = [r.killed, fell, down, after[0], snappedf(lies, 0.01), snappedf(back, 0.01), dark]
		ok["killed by a %s at another one" % kind] = r.killed and b != null
		ok["the others fall for a moment (%s)" % kind] = fell and down > 50 and down < 110
		ok["and take their own hits again (%s)" % kind] = after[0] >= 10.0
		ok["its body lies there, dark with blood (%s)" % kind] = lies < 1.0 and dark
		if kind == &"shot":
			ok["on its back"] = back > 0.5
			var bits: int = await _shot_to_bits(player, b)
			got["bits"] = bits
			ok["it bursts in the end"] = bits >= 3
		other.queue_free()
		plain.queue_free()
		await _frames(3)
	_check_all("scapegoat: dead", ok, got)

	# With another goat there the others stay on their feet, and that one takes it from then on.
	_put(player, HERE + Vector3(0, 0, 5.0))
	var other = await _one(player, SIDEKICK, HERE, false, {"max_health": 5000.0})
	var first = await _one(player, IT, HERE + Vector3(4, 0, -8), false)
	var second = await _one(player, IT, HERE + Vector3(-6, 0, -14), false)
	first.health.health = 5.0
	var r = hits.strike(other, &"shot", 10.0, hits.center(other))
	var died: bool = r.killed and first.health.is_dead
	await _frames(2)
	var next: Array = await _lose(other, second, func() -> void: hits.strike(other, &"shot", 10.0, hits.center(other)))
	_check("scapegoat: one of two dead, nobody falls and the other goat takes it", died and not other.is_down() and next == [0.0, 10.0], [died, other.is_down(), next])
	# Taken away with its threads in the air: nothing is left of it.
	hits.strike(other, &"shot", 10.0, hits.center(other))
	second.queue_free()
	await _frames(5)
	_check("scapegoat: taken away, nothing of it is left", not Fighter.bears.is_valid() and ScapegoatBears._all.is_empty() and root.find_children("*", "ScapegoatThreads", true, false).filter(func(n) -> bool: return not n.is_queued_for_deletion()).size() <= 1, ScapegoatBears._all.size())
	var again: Array = await _lose(other, other, func() -> void: hits.strike(other, &"shot", 10.0, hits.center(other)))
	_check("scapegoat: and the hits are their own again", again[0] == 10.0, again)
	other.queue_free()
	player.invulnerable = false
	await _over(player)


## You run after it for `seconds`, at your full speed, whatever it does. `each`: every tick.
func _after_it(player, goat, seconds: float, each: Callable) -> void:
	var yours: float = player.run_speed
	player.run_speed = RUN
	Input.action_press("move_forward")
	for i in int(seconds * 60.0):
		var w: Vector3 = (goat.global_position - player.global_position) * Vector3(1, 0, 1)
		if w.length() > 1.5:
			player.rotation.y = atan2(-w.x, -w.z)
			player.velocity = Vector3(w.normalized().x * RUN, player.velocity.y, w.normalized().z * RUN)
		each.call()
		await physics_frame
	Input.action_release("move_forward")
	player.run_speed = yours


func _hunted(player) -> void:
	await _start(player)
	player.invulnerable = true
	# A room with two pillars in it, and it in a corner.
	for s: float in [-1.0, 1.0]:
		_walls.append(_test_box(HERE + Vector3(s * 23.0, 5.0, 0), Vector3(2, 10, 48)))
		_walls.append(_test_box(HERE + Vector3(0, 5.0, s * 23.0), Vector3(48, 10, 2)))
		_walls.append(_test_box(HERE + Vector3(s * 9.0, 5.0, s * 4.0), Vector3(3, 10, 3)))
	await _frames(3)
	_put(player, HERE + Vector3(-10, 0, -10))
	var goat = await _one(player, IT, HERE + Vector3(-20.5, 0, -20.5), true, {"max_health": 5000.0})
	var out := [-INF, INF]
	var ran: Array[float] = []
	var from := [Vector3.ZERO, false]
	var watch := func() -> void:
		var d: Vector3 = goat.global_position - HERE
		out[0] = maxf(out[0], maxf(absf(d.x), absf(d.z)))
		out[1] = minf(out[1], d.y)
		if goat.mover.on_all_fours and not from[1]:
			from[0] = goat.global_position
		elif from[1] and not goat.mover.on_all_fours:
			ran.append((goat.global_position - from[0]).length())
		from[1] = goat.mover.on_all_fours
	await _after_it(player, goat, 14.0, watch)
	_check_all("scapegoat: hunted through a room, out of its corner", {"it ran again and again": ran.size() >= 3, "a good way each time": ran.min() > 7.0 if not ran.is_empty() else false, "never in a wall": out[0] < 21.95, "never under the floor": out[1] > -0.3}, {"ran": ran, "out": out})
	goat.queue_free()
	for w in _walls:
		w.queue_free()
	_walls.clear()

	# An island in the air: it never runs off it.
	var up := Vector3(0, 60, 0)
	var island = _test_box(HERE + up + Vector3(0, -0.5, 0), Vector3(34, 1, 34))
	await _frames(3)
	_put(player, HERE + up + Vector3(0, 0, 8))
	goat = await _one(player, IT, HERE + up + Vector3(0, 0, -6), true, {"max_health": 5000.0})
	var lowest := [INF, 0]
	from[1] = false
	await _after_it(player, goat, 9.0, func() -> void:
		lowest[0] = minf(lowest[0], goat.global_position.y - HERE.y - up.y)
		lowest[1] += int(goat.mover.on_all_fours and not from[1])
		from[1] = goat.mover.on_all_fours)
	_check("scapegoat: hunted on an island in the air it runs and never falls off", lowest[1] >= 2 and lowest[0] > -0.3, lowest)
	# The one it would follow is out over the hole: it goes to the edge, not after it.
	goat.place_at(HERE + up)
	var out_there = await _one(player, DUMMY, HERE + up + Vector3(38, 0, 0), false, {"max_health": 5000.0})
	_put(player, HERE + up + Vector3(-12, 0, 0))
	out_there.place_at(HERE + up + Vector3(38, 0, 0))
	goat.mover._place = Vector3.INF
	await physics_frame
	var stands: Vector3 = goat.mover._place - HERE - up
	_check("scapegoat: the others out over a hole, it goes no further than the edge", goat.mover._others().size() == 1 and stands.x > 10.0 and stands.x < 17.0 and absf(stands.z) < 2.0, stands)
	out_there.queue_free()
	goat.queue_free()
	island.queue_free()
	player.invulnerable = false
	await _over(player)


func _mixed(player) -> void:
	await _start(player)
	player.invulnerable = true
	var hits = _combat()
	# Oil on the goat, and you set another one on fire: that flares up on the goat, and costs it that as well.
	var oiled = load(BOOK).find(&"oiled")
	var burning = load(BOOK).find(&"burning")
	var other = await _one(player, DUMMY, HERE + Vector3(0, 0, -4), false, {"max_health": 5000.0})
	var goat = await _one(player, IT, HERE + Vector3(5, 0, -16), false, {"max_health": 5000.0})
	goat.conditions.apply(oiled)
	var had: float = goat.health.health
	goat.conditions.apply(burning)
	var flare: float = had - goat.health.health
	goat.conditions.clear()
	await _frames(80)
	goat.conditions.clear()
	goat.conditions.apply(oiled)
	var fire = load("res://scripts/combat/strike.gd").new()
	fire.builds[burning] = 5000.0
	had = goat.health.health
	var r = hits.strike(other, &"shot", 10.0, hits.center(other), fire)
	var lost: float = had - goat.health.health
	_check("scapegoat: a hit it takes sets off the oil on it: it pays for the hit and for the flare", flare > 15.0 and r.damage == 10.0 and is_equal_approx(lost, 10.0 + flare) and other.health.health == 5000.0, [flare, r.damage, lost])
	goat.conditions.clear()

	# One lies there already, for longer than the dead goat would have it: it stays there as long as that. The other one falls.
	var lying = await _one(player, SIDEKICK, HERE + Vector3(-5, 0, -6), false, {"max_health": 5000.0})
	lying.knock_down(4.0)
	other.queue_free()
	other = await _one(player, SIDEKICK, HERE + Vector3(4, 0, -4), false, {"max_health": 5000.0})
	await _frames(20)
	goat.health.health = 5.0
	hits.strike(other, &"shot", 10.0, hits.center(other))
	await _frames(2)
	var fell: bool = goat.health.is_dead and other.is_down()
	var down := {other: 0, lying: 0}
	for i in 300:
		await physics_frame
		for o in down:
			down[o] += int(o.is_down())
	_check("scapegoat dead: one you had on the floor already stays there as long as it would have", fell and down[lying] > 190 and down[lying] < 230 and down[other] > 50 and down[other] < 110, [fell, down.values()])
	lying.queue_free()
	other.queue_free()

	# A Backbreaker's own bone, sent back on time, opens it for 4.3 seconds: also when the goat dies of that very hit.
	goat = await _one(player, IT, HERE + Vector3(5, 0, -16), false)
	other = await _one(player, BACKBREAKER, HERE + Vector3(-4, 0, -8), false, {"max_health": 5000.0})
	goat.health.health = 5.0
	var well = load("res://scripts/combat/strike.gd").new()
	well.tag("sent well")
	hits.strike_bare(other, &"parry", 10.0, hits.center(other), well)
	fell = goat.health.is_dead and other.health.health == 5000.0
	var open := 0
	for i in 320:
		await physics_frame
		open += int(other.is_down())
	_check("scapegoat dead of a shot you sent back on time: who shot it lies there as long as your parry earned", fell and open > other.def.opens_for * 60.0 - 10.0 and open < other.def.opens_for * 60.0 + 10.0, [fell, open, other.def.opens_for])
	other.queue_free()

	# Knocked down as it gallops: up again, it has to get its breath back like any other time.
	goat = await _one(player, IT, HERE + Vector3(0, 0, -8), true, {"max_health": 5000.0})
	var near := func() -> void: _put(player, goat.global_position + Vector3(0, 0, 6))
	near.call()
	var ran: bool = await _until(func() -> bool: return goat.mover.on_all_fours and goat.velocity.length() > 10.0, 120)
	goat.knock_down(0.6)
	await _frames(2)
	var fast: float = Vector2(goat.velocity.x, goat.velocity.z).length()
	await _until(func() -> bool: return not goat.is_down(), 120)
	near.call()
	var waits := 0
	while not goat.mover.on_all_fours and waits < 400:
		if waits % 10 == 0:
			near.call()
		await physics_frame
		waits += 1
	_check("scapegoat: knocked down as it gallops, it needs its breath too before it runs again", ran and fast > 5.0 and waits > goat.mover.breather * 60.0 and waits < 300, [ran, fast, waits])
	goat.queue_free()
	player.invulnerable = false
	await _over(player)


## How it goes in its next gallop: [metres over the floor, how high it was at the end, over the ground].
func _one_gallop(goat) -> Array:
	await _until(func() -> bool: return goat.mover.on_all_fours, 120)
	var from: Vector3 = goat.global_position
	await _until(func() -> bool: return not goat.mover.on_all_fours, 300)
	var went: Vector3 = goat.global_position - from
	return [snappedf(Vector2(went.x, went.z).length(), 0.1), snappedf(goat.global_position.y - HERE.y, 0.1)]


func _up_and_down(player) -> void:
	await _start(player)
	player.invulnerable = true
	# A floor 8 m up on nothing, and a ramp to it, as steep as they come in the endless hall.
	var up := Vector3(0, 8, 0)
	var ramp = load("res://scenes/level_kit/pieces/ramp.tscn").instantiate()
	ramp.width = 12.0
	ramp.rise = 8.0
	ramp.run = 16.0
	root.add_child(ramp)
	ramp.global_position = HERE + Vector3(0, 0, -10)
	var high = _test_box(HERE + up + Vector3(0, -0.25, -51), Vector3(12, 0.5, 50))
	await _frames(3)

	# The others right under you, or right over you: it goes to their floor, not to yours.
	var others := [await _one(player, DUMMY, HERE + Vector3(2, 0, -50), false, {"max_health": 5000.0}), await _one(player, DUMMY, HERE + Vector3(-2, 0, -50), false, {"max_health": 5000.0})]
	var goat = await _one(player, IT, HERE + Vector3(0, 0, -62), true, {"max_health": 5000.0})
	var place := {}
	for below: bool in [true, false]:
		_put(player, HERE + Vector3(0, 0, -50) + (up if below else Vector3.ZERO))
		for i in 2:
			others[i].place_at(HERE + Vector3(2 - i * 4, 0, -50) + (Vector3.ZERO if below else up))
		goat.place_at(HERE + Vector3(0, 0, -62) + (Vector3.ZERO if below else up))
		await _frames(3)
		place["they're under you" if below else "they're over you"] = [goat.mover._others().size(), snappedf(goat.mover._place.y - HERE.y, 0.1)]
	_check("scapegoat: the others right under you or right over you, it stays on their floor", place == {"they're under you": [2, 0.0], "they're over you": [2, 8.0]}, place)

	# They stand near an edge, you on their other side: its place is still on that floor, a step from the edge.
	for i in 2:
		others[i].place_at(HERE + up + Vector3(2 - i * 4, 0, -72))
	goat.place_at(HERE + up + Vector3(0, 0, -66))
	_put(player, HERE + up + Vector3(0, 0, -52))
	await _frames(3)
	var by_edge: Vector3 = goat.mover._behind_them(goat, player.global_position) - HERE
	_check("scapegoat: the others near an edge: its place behind them isn't over it", by_edge.z < -72.5 and by_edge.z > -76.0 and absf(by_edge.y - 8.0) < 0.3, by_edge)

	# Left behind, it gallops all the way: up the ramp, and down it, at its own speed and at a much higher one.
	var ways := {}
	var ok := {}
	var its_own: float = goat.mover.gallops
	for fast: float in [its_own, 24.0]:
		goat.mover.gallops = fast
		for goes_up: bool in [true, false]:
			var to := HERE + (up + Vector3(0, 0, -65) if goes_up else Vector3(0, 0, 25))
			for i in 2:
				others[i].place_at(to + Vector3(2 - i * 4, 0, 0))
			_put(player, HERE + (Vector3(0, 0, 25) if goes_up else up + Vector3(0, 0, -60)))
			goat.place_at(HERE + (Vector3(0, 0, -7) if goes_up else up + Vector3(0, 0, -29)))
			goat.mover._breath = 0.0
			var how := "%s at %d m/s" % ["up" if goes_up else "down", fast]
			ways[how] = await _one_gallop(goat)
			ok[how] = ways[how][0] > goat.mover.gallops * goat.mover.bolts_for * 0.7 and absf(ways[how][1] - (8.0 if goes_up else 0.0)) < 0.5
	_check_all("scapegoat: left behind, it gallops the whole ramp without standing up on it", ok, ways)

	# You come for it while it's halfway up the ramp: from below it runs on up, from above down.
	goat.mover.gallops = its_own
	ok.clear()
	ways.clear()
	for i in 2:
		others[i].place_at(HERE + Vector3(2 - i * 4, 0, 5))
	for from: float in [8.5, -7.5]:
		goat.place_at(HERE + Vector3(0, 5, -20))
		goat.mover._breath = 0.0
		_put(player, HERE + Vector3(0, minf(5.0 - from * 0.5, 8.0) + 0.1, -20.0 + from))
		var how := "from below" if from > 0.0 else "from above"
		ways[how] = await _one_gallop(goat)
		ok[how] = ways[how][0] > 6.0 and (ways[how][1] > 7.0 if from > 0.0 else ways[how][1] < 2.5)
	_check_all("scapegoat: you come for it on a ramp, and it runs off that, up or down", ok, ways)
	for n in others + [goat, ramp, high]:
		n.queue_free()
	player.invulnerable = false
	await _over(player)


## In the endless hall, on its floor at `at`, with a mind of its own.
func _comes_in(a, scene: String, at: Vector3):
	var arrival = load("res://scripts/enemies/endless/enemy_arrival.gd").start(a.SIGN, a, load(scene), at, 0.05)
	var got := []
	arrival.came.connect(a._on_came.bind(arrival))
	arrival.came.connect(func(f) -> void: got.append(f))
	a._arrivals.append(arrival)
	await _until(func() -> bool: return not got.is_empty(), 60)
	got[0].health.max_health = 100000.0
	got[0].health.health = 100000.0
	return got[0]


## You run to it over the floor, up and down the ramps, at your full speed: the seconds till you have it (below 0: you never do).
func _catches(player, f, most: float) -> float:
	var map: RID = player.get_world_3d().navigation_map
	var way := PackedVector3Array()
	var yours: float = player.run_speed
	player.run_speed = RUN
	Input.action_press("move_forward")
	var t := 0
	var at := -1.0
	var stuck := 0
	while t < most * 60.0:
		if player.global_position.distance_to(f.global_position) < 2.5:
			at = t / 60.0
			break
		if t % 6 == 0:
			way = NavigationServer3D.map_get_path(map, player.global_position, f.global_position, true)
		var to: Vector3 = f.global_position
		for p in way:
			to = p
			if Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length() > 1.2:
				break
		var w: Vector3 = (to - player.global_position) * Vector3(1, 0, 1)
		if w.length() > 0.2:
			player.rotation.y = atan2(-w.x, -w.z)
			player.velocity = Vector3(w.normalized().x * RUN, 9.0 if stuck > 10 and player.is_on_floor() else player.velocity.y, w.normalized().z * RUN)
		var before: Vector3 = player.global_position
		await physics_frame
		stuck = stuck + 1 if player.global_position.distance_to(before) < 0.05 else 0   # (the foot of a ramp: you jump)
		t += 1
	Input.action_release("move_forward")
	player.run_speed = yours
	return at


func _in_the_hall() -> void:
	var player = await _switch_mode(33, 20)
	var a = get_first_node_in_group("run").fight
	a.set_physics_process(false)   # (no waves: we say who comes)
	a.layouts.change_to(0, 0.1, 0.1)
	await _until(func() -> bool: return a.layouts.is_ready(), 1200)
	player.invulnerable = true
	var spots: Array = Array(a.layouts.spots("ground"))
	var high: Array = spots.filter(func(p: Vector3) -> bool: return p.y > 9.0)
	var got := {}
	var ok := {}
	for from: Vector3 in high:
		# The others down there with you, on the far side of the hall.
		var side := -signf(from.x)
		_put(player, Vector3(side * 30.0, 0.1, 30.0))
		var others := [await _comes_in(a, SIDEKICK, Vector3(side * 21.0, 0.1, 23.0)), await _comes_in(a, SIDEKICK, Vector3(side * 28.0, 0.1, 18.0))]
		for o in others:
			o.brain_on = false
		var goat = await _comes_in(a, IT, from)
		var began: float = goat.global_position.y
		var t := 0
		while goat.global_position.y > 1.0 and t < 1500:
			await physics_frame
			t += 1
		var down := t / 60.0
		for o in others:
			o.queue_free()
		await _frames(3)
		var caught := await _catches(player, goat, 20.0)
		# Up there by itself, the last one alive.
		goat.place_at(from)
		_put(player, Vector3(side * 30.0, 0.1, 30.0))
		var up := await _catches(player, goat, 20.0)
		got[from] = [began, down, caught, up]
		ok["from %s down to the others" % from] = began > 9.0 and t < 1500
		ok["the last one alive, you catch it (%s)" % from] = caught > 0.0 and up > 0.0
		goat.queue_free()
		await _frames(3)
	_check_all("scapegoat in the endless hall", ok, got)
	_check("scapegoat in the endless hall: there are high blocks it can stand on", high.size() >= 2, high)

	# Nearly at the top of each ramp as you come up after it: it gallops on, over the top.
	var ran := {}
	for which in a.layouts.layouts.size():
		a.layouts.change_to(which, 0.1, 0.1)
		await _until(func() -> bool: return a.layouts.now == which and a.layouts.is_ready(), 1200)
		await _frames(30)
		var plan: Node = a.layouts.layouts[which].instantiate()   # (its file: in the hall they're all one block)
		for ramp in plan.find_children("*", "RampPiece", true, false):
			var stands: Transform3D = ramp.transform
			var on: Node = ramp.get_parent()
			while on is Node3D:
				stands = on.transform * stands
				on = on.get_parent()
			var foot: Vector3 = a.layouts.global_transform * stands.origin
			var along: Vector3 = -stands.basis.z
			var up: Vector3 = along * ramp.run + Vector3.UP * ramp.rise
			var goat = await _comes_in(a, IT, foot + up * 0.5)
			for under: float in [1.4, 1.8, 2.2]:   # (so many metres below the top)
				goat.place_at(foot + up * (1.0 - under / ramp.rise) + Vector3.UP * 0.1)
				goat.mover._breath = 0.0
				_put(player, goat.global_position - up.normalized() * 6.0 + Vector3.UP * 0.2)
				ran["%s, %s, %.1f m under the top" % [a.layouts.title(which), ramp.get_parent().name, under]] = (await _one_gallop(goat))[0]
			goat.queue_free()
			await _frames(3)
		plan.free()
	_check("scapegoat in the endless hall: chased up a ramp it gallops on over the top of it", ran.size() >= 24 and ran.values().min() > 4.0, ran)
	a.layouts.change_to(0, 0.1, 0.1)
	await _until(func() -> bool: return a.layouts.now == 0 and a.layouts.is_ready(), 1200)

	# You leave in the middle of it, with a thread in the air.
	var other = await _comes_in(a, SIDEKICK, spots[0])
	var goat = await _comes_in(a, IT, spots[0] + Vector3(5, 0, 0))
	_combat().strike(other, &"shot", 10.0, _combat().center(other))
	var flying: int = _bears(goat).get_child(0).flying()
	var asked: bool = Fighter.bears.is_valid()
	a.set_physics_process(true)
	player.invulnerable = false
	await _mode_back(10)
	_check("scapegoat in the endless hall: you leave in the middle of it, nothing of it stays", flying == 1 and asked and not Fighter.bears.is_valid() and ScapegoatBears._all.is_empty() and not is_instance_valid(goat), [flying, asked, Fighter.bears.is_valid(), ScapegoatBears._all.size()])
