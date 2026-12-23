extends "res://tests/helpers/suite.gd"
## The enemies' plain shots flying by the hundreds (ShotField, the Lab's New Enemy Shots): the same scene is played with it off and on, and what
## happened is compared tick by tick, to the millimetre. (What the shots do is checked in kit.gd; here only: is it the same?)

const FILES := "res://resources/enemies/shots/"
const VOLLEYS := "res://resources/enemies/volleys/"
const HERE := Vector3(0, 1500, 0)
const FLYING: PackedStringArray = ["blade_back", "bolt", "bouncer", "burst", "circler", "crawler", "curver", "drop", "fire_bolt", "fire_flask", "frost_orb", "growing_orb", "heavy", "ledge_seed", "mine",
	"oil_glob", "orb", "pellet", "pillar_seed", "pod", "rock", "rocket_orb", "rot_flask", "shock_orb", "sticking_orb", "stop_go", "wall_seed", "water_orb", "weaver", "wisp"]   ## these fly together, the others are nodes always

var _place: Node3D          # what they fly in, this time
var _enemy: Node3D
var _enemy_at := Vector3.INF   # (a new one stands here each time)
var _log: Array = []        # one entry a tick
var _most_rows := 0         # how many flew together at once, at most
var _made_real := 0         # how many real Shots there were at once, at most


func sections() -> Array:
	return [
		section("shotrows", "Hundreds of enemy shots at once: every kind flies, hits, bounces, blasts and splits exactly as before", func() -> void: await _flight_checks(_p())),
		section("shotpatterns", "Hundreds of enemy shots at once: whole patterns fly exactly as before", func() -> void: await _pattern_checks(_p())),
		section("shotmeets", "Hundreds of enemy shots at once: your fist, guard, sword, dash and shotgun do to them exactly what they did", func() -> void: await _meets_checks(_p())),
		section("shotways", "Hundreds of enemy shots at once: those that circle, crawl, stick, hang, spin, grow or come back do it exactly as a shot of its own, and so does what you do to them", func() -> void: await _ways_checks(_p())),
		section("shotothers", "Hundreds of enemy shots at once: the cap, their lights, whose they are, the ring's marks, the Lab, the end of a place", func() -> void: await _others_checks(_p())),
	]


# ---------------------------------------------------------------- playing one scene both ways

func _shot(n: String) -> ShotDef:
	return load(FILES + n + ".tres")


func _fire(def: ShotDef, from: Vector3, velocity: Vector3, target: Node3D = null, shooter: Node3D = null, aside := false) -> void:
	if ShotField.fire(_place, def, shooter, target, from, velocity, 0, aside):
		return
	var k := Shot.new()
	k.def = def
	k.spawn_at = from
	k.velocity = velocity
	k.target = target
	k.shooter = shooter
	k.source = shooter
	k.aside = aside
	_place.add_child(k)


# `scene` (called with the tick, before it runs) for `ticks`, with them off and then on (`first`: before each): what happened, [off, on].
# (One that comes out different is played once more: what it left behind, a burn just had, can change the next. A real difference stays.)
func _both(player, feet: Vector3, ticks: int, scene: Callable, first := Callable()) -> Array:
	var two := await _play_both(player, feet, ticks, scene, first)
	return two if _differs(two) == "" else await _play_both(player, feet, ticks, scene, first)


func _play_both(player, feet: Vector3, ticks: int, scene: Callable, first: Callable) -> Array:
	var was: bool = ShotField.on
	var fx := root.get_node("Fx")
	var freezes: bool = fx.hitstop_enabled
	fx.hitstop_enabled = false   # (it lasts so many drawn frames, not ticks)
	var shakes: float = player.camera.shake_multiplier
	player.camera.shake_multiplier = 0.0   # (you aim a little beside it)
	var out := []
	for together: bool in [false, true]:
		await _hitstop_over()
		Volley.clear_all(tree)
		await _frames(2)
		ShotField.on = together
		_place = Node3D.new()
		root.add_child(_place)
		_log = []
		_most_rows = 0
		_made_real = 0
		player.respawn()   # (whole, with nothing left on it of the time before)
		player.state.clear()
		player.healing.clear()
		player.style.reset()
		player.conditions.control = ControlLimit.new()   # (what it just had makes the next one take longer)
		player.conditions._reactions = ConditionReactions.new(player.conditions)
		player.conditions._dot_t = 0.0
		player.dash._felt = false
		player.dash._refunded = false
		_put(player, feet)
		if _enemy_at != Vector3.INF:
			_enemy = _spawn_fighter(_enemy_at, {"max_health": 5000.0}, "res://scenes/enemies/test_dummy.tscn", _place)
		player.rotation = Vector3.ZERO
		player.head.rotation = Vector3.ZERO
		player.velocity = Vector3.ZERO
		if first.is_valid():
			first.call()
		await _frames(45)
		player.velocity = Vector3.ZERO
		seed(11)
		for t in ticks:
			await physics_frame
			_note(player)
			scene.call(t)
		out.append({"log": _log, "rows": _most_rows, "real": _made_real})
		Volley.clear_all(tree)
		_place.queue_free()
		await _frames(2)
	ShotField.on = was
	fx.hitstop_enabled = freezes
	player.camera.shake_multiplier = shakes
	return out


func _note(player) -> void:
	var shots := []
	for n: Node in get_nodes_in_group("shots"):
		var k := n as Shot
		if not k.ended and not k.is_queued_for_deletion():
			shots.append([k.def.label, k.global_position, k.velocity, k.age, k.depth, k.is_parried])
	_made_real = maxi(_made_real, shots.size())
	var rows := ShotField.list()
	_most_rows = maxi(_most_rows, rows.size())
	for r: Dictionary in rows:
		shots.append([r["def"].label, r["at"], r["velocity"], r["age"], r["depth"], false])
	shots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or a[0] == b[0] and (a[3] < b[3] or a[3] == b[3] and a[1] < b[1]))
	var left := get_nodes_in_group("projectiles_left").map(func(n: Node3D) -> Vector3: return n.global_position)
	_log.append([shots, player.health, player.velocity, _enemy.health.health if is_instance_valid(_enemy) else -1.0, left, Shot.alive, player.global_position])


# The same, but for what your hands' shaking changes in the seventh digit?
func _alike(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	if a is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _alike(a[i], b[i]):
				return false
		return true
	return absf(a - b) < 0.001 if a is float else a.distance_to(b) < 0.001 if a is Vector3 else a == b


# The first tick they differ in, and how ("" : never).
func _differs(two: Array) -> String:
	var a: Array = two[0]["log"]
	var b: Array = two[1]["log"]
	for t in a.size():
		if _alike(a[t], b[t]):
			continue
		for i in a[t].size():
			if _alike(a[t][i], b[t][i]):
				continue
			if i > 0:
				return "tick %d, %s: %s -> %s" % [t, ["", "your health", "your speed", "the enemy's health", "what they left", "how many", "where you are"][i], a[t][i], b[t][i]]
			for j in maxi(a[t][0].size(), b[t][0].size()):
				var one: Variant = a[t][0][j] if j < a[t][0].size() else "none"
				var two_: Variant = b[t][0][j] if j < b[t][0].size() else "none"
				if not _alike(one, two_):
					return "tick %d, a shot: %s -> %s" % [t, one, two_]
	return ""


func _ended_early(log: Array, label: String) -> bool:   # (was one there, and gone before the end)
	var there := func(entry: Array) -> bool: return entry[0].any(func(s: Array) -> bool: return s[0] == label)
	return log.any(there) and not there.call(log[-1])


# ---------------------------------------------------------------- they fly and meet things the same

func _flight_checks(player) -> void:
	var nodes := PackedStringArray()
	var plain := PackedStringArray()
	for path in _files_in(FILES, ".tres", 28):
		(plain if ShotField.plain(load(path)) else nodes).append(path.get_file().get_basename())
	_check("shots together: which kinds can fly together (balls, bolts, rocks), and which never (the Blade's cuts, the Choir's note, the Deepmouth's sack)",
		plain == FLYING and ShotField.plain(load("res://resources/enemies/shots/orb.tres")) and not ShotField.plain(load("res://resources/enemies/choir/note.tres"))
		and not ShotField.plain(load("res://resources/enemies/deepmouth/egg_sack.tres")), [plain, nodes])
	_yard()
	var feet := HERE + Vector3(0, -0.5, 6)
	var wrong := {}
	var fine := 0
	for n in FLYING:
		var def := _shot(n)
		var two := await _both(player, feet, 170, func(t: int) -> void:
			if t % 30 != 0 or t > 90:
				return
			var mid := HERE + Vector3(0, 0.6, 0)
			_fire(def, mid + Vector3(0.2, 0, -4), (feet + Vector3.UP * 0.9 - mid - Vector3(0.2, 0, -4)).normalized() * def.speed, player)
			_fire(def, mid + Vector3(3, 0, 2), Vector3(-0.3, 0.05, -1).normalized() * def.speed, player)   # (at the wall)
			_fire(def, mid + Vector3(-2, 1, 0), Vector3(-1, -0.2, 0.1).normalized() * def.speed, player)   # (at the block, or the floor)
			_fire(def, mid + Vector3(5, 0.3, -1), Vector3(0, 0, -1) * def.speed, player)   # (through the enemy, at the wall)
			_fire(def, mid + Vector3(0, 6, 3), Vector3(0.4, 1, 0.8).normalized() * def.speed)   # (off into the air, at nobody)
			_fire(def, mid + Vector3(2, 0.5, 5.5), Vector3(-1, 0, 0) * def.speed * 1.5, player))
		var how := _differs(two)
		if how != "":
			wrong[n] = how
		if two[0]["rows"] == 0 and two[0]["real"] >= 6 and two[1]["rows"] >= 6 and two[1]["real"] == 0:
			fine += 1
		else:
			wrong[n + " (flew)"] = [two[0]["rows"], two[0]["real"], two[1]["rows"], two[1]["real"]]
	_check("shots together: each of the 30 kinds flies, homes, waits, weaves, falls, bounces, grows, crawls, sticks, circles, hits you, blasts, splits and leaves what it leaves exactly as a shot of its own",
		wrong.is_empty() and fine == FLYING.size(), wrong)
	_enemy_at = Vector3.INF


# A floor, a wall, a block, and a body in their way (they fly through it).
func _yard() -> void:
	_test_box(HERE + Vector3(0, -1, 0), Vector3(60, 1, 60))
	_test_box(HERE + Vector3(0, 3, -12), Vector3(60, 8, 0.5))
	_test_box(HERE + Vector3(-8, 0.75, 0), Vector3(2, 2.5, 2))
	_enemy_at = HERE + Vector3(5, -0.5, -4)


# Real patterns, fired in the middle of a tick, from somebody and from nobody.
func _pattern_checks(player) -> void:
	_yard()
	var feet := HERE + Vector3(0, -0.5, 6)
	var wrong := {}
	for pattern: String in ["ring", "spiral", "wisps", "rain_on_you", "stop_go_ring", "burst", "rocks", "weave_fan", "bounce_fan", "ring_and_aimed", "wall", "sphere"]:
		var v: VolleyDef = load(VOLLEYS + pattern + ".tres")
		var two := await _both(player, feet, 150, func(t: int) -> void:
			if t == 0 or t == 60 and pattern != "ring_and_aimed":   # (one of its own hits you in the tick it fires again: which of the two comes first isn't the same)
				var vo := Volley.start(v, _enemy if t == 0 else null, null, player, null, HERE + Vector3(3, 1.2, -6), Vector3.BACK, _place, 0, {}, Vector3.INF, 0.03)
				vo._rng.seed = 5)
		var how := _differs(two)
		if how != "" or two[1]["rows"] < 3 or two[0]["real"] < 3:
			wrong[pattern] = [how, two[0]["real"], two[1]["rows"]]
	# As many as there may be: one that ends makes room for the next when it did.
	var cap: int = Shot.max_alive
	Shot.max_alive = 10
	for pattern: String in ["spiral", "burst"]:
		var v: VolleyDef = load(VOLLEYS + pattern + ".tres")
		var two := await _both(player, feet, 200, func(t: int) -> void:
			if t == 0 or t == 5:
				Volley.start(v, _enemy, null, player, null, HERE + Vector3(-5 + t * 0.2, 1.2, -6), Vector3.BACK, _place, 0, {}, Vector3.INF, 0.03)._rng.seed = 5)
		var how := _differs(two)
		var most: int = two[1]["log"].map(func(e: Array) -> int: return e[5]).max()
		if how != "" or most < 9:   # (a burst that ends still held its own place)
			wrong[pattern + ", at the cap"] = [how, most]
	Shot.max_alive = cap
	_check("shots together: whole patterns too (rings, spirals that go on, rain with its marks, bursts that split, walls), fired by an enemy and by nobody, and with as many in the air as there may be", wrong.is_empty(), wrong)
	_enemy_at = Vector3.INF


# ---------------------------------------------------------------- what you do to them

func _meets_checks(player) -> void:
	const SWORD := 3
	await _hold_weapon(player, SWORD)
	var sw = player.sword
	_test_box(HERE + Vector3(0, -1, 0), Vector3(60, 1, 60))
	_test_box(HERE + Vector3(0, 3, -14), Vector3(60, 8, 0.5))
	_enemy_at = HERE + Vector3(0, -0.5, -9)
	var feet := HERE + Vector3(0, -0.5, 6)
	var eye := feet + Vector3.UP * 1.6
	var orb := _shot("orb")
	var brief: ShotDef = _shot("rock").duplicate()   # (it goes off by itself, right by you)
	brief.life = 0.3
	brief.gravity = 0.0
	brief.blast_radius = 4.0
	# A few of many kinds, one behind the other, all on their way to you; `gap`: metres between them.
	var wave := func(kinds: Array, gap: float) -> void:
		for i in kinds.size():
			var from := eye + Vector3(0.15 * (i % 3 - 1), -0.2, -5.0 - gap * i)
			_fire(_shot(kinds[i]), from, Vector3(0, 0, 1) * _shot(kinds[i]).speed, player, _enemy)
	var mixed := ["orb", "heavy", "bolt", "rock", "weaver", "bouncer", "wisp", "frost_orb"]
	var ready_again := func() -> void:
		sw.force_guard = false
		sw.guard.reset()
		player.fist._cd = 0.0
		player.dash._since = 99.0
	var scenes := {
		"a punch": func(t: int) -> void:
			if t == 0:
				wave.call(["orb", "orb", "bolt", "orb", "weaver", "bouncer"], 0.35)
			if t % 25 == 10:
				player.fist._cd = 0.0
				player.fist.punch(),
		"the guard, held": func(t: int) -> void:
			if t == 0:
				sw.force_guard = true
			if t == 40:
				wave.call(mixed, 0.8),
		"a perfect guard": func(t: int) -> void:
			if t == 0:
				wave.call(mixed, 0.3)
			sw.force_guard = t >= 14,
		"the guard, broken by one of them": func(t: int) -> void:
			if t == 0:
				sw.force_guard = true
			if t == 38:
				sw.guard.meter = 14.0
				wave.call(["orb", "orb", "orb", "orb", "orb"], 0.2),
		"a slash": func(t: int) -> void:
			if t % 40 == 0:
				wave.call(["orb", "bolt", "orb", "weaver", "orb", "heavy"], 0.25)
			if t % 20 == 12:
				sw.slash(),
		"a dash through them": func(t: int) -> void:
			if t == 0:
				wave.call(["orb", "bolt", "heavy", "weaver", "orb"], 0.5)
			if t < 50:
				player.dash._since = 0.0,
		"a punch, a wall right before you": func(t: int) -> void:
			if t == 0:
				var w := _test_box(eye + Vector3(0, 0, -1.2), Vector3(3, 4, 0.2))
				_place.set_meta(&"wall", w)
			if t == 3:
				wave.call(["orb", "bouncer", "rock"], 0.3)
			if t % 12 == 6:
				player.fist._cd = 0.0
				player.fist.punch()
			if t == 99:
				(_place.get_meta(&"wall") as Node).free(),
		"a punch, its shooter gone": func(t: int) -> void:
			if t == 0:
				var gone := Node3D.new()
				_place.add_child(gone)
				for i in 4:
					_fire(orb if i < 3 else _shot("fire_flask"), eye + Vector3(0.1 * i, 0, -5 - 0.3 * i), Vector3(0, 0, 12 if i < 3 else 4), player, gone)
				gone.queue_free()
			if t % 25 == 14:
				player.fist._cd = 0.0
				player.fist.punch(),
		"the guard, two at once: the slow one was fired first, the quick one came near first": func(t: int) -> void:
			if t == 0:
				sw.force_guard = true
				player.rotation.y = PI
			if t == 38:
				_fire(_shot("heavy"), eye + Vector3(0.1, -0.2, -5.3), Vector3(0, 0, 7), player, _enemy)
				_fire(orb, eye + Vector3(-0.1, -0.2, -5.6), Vector3(0, 0, 12), player, _enemy)
			if t == 59:
				sw.guard.meter = 15.0
				player.rotation.y = 0.0,
		"the guard, a cut of a Blade right behind an orb": func(t: int) -> void:
			if t == 0:
				sw.force_guard = true
				player.rotation.y = PI
			if t == 38:
				_fire(orb, eye + Vector3(0.0, -0.2, -5.0), Vector3(0, 0, 12), player, _enemy)
				_fire(_shot("blade_cut"), eye + Vector3(0, -0.2, -5.0), Vector3(0, 0, 12), player, _enemy)
			if t == 52:
				sw.guard.meter = 20.0
				player.rotation.y = 0.0,
		"the fight over as one gets to you": func(t: int) -> void:
			if t % 24 == 0:
				_fire(orb, eye + Vector3(0, -0.4, -4.0), Vector3(0, 0, 12), player, _enemy)
				_fire(_shot("fire_flask"), HERE + Vector3(3, 0.75, 0), Vector3(0, -4, 0), player, _enemy)
			if t % 24 == 14 + int(t / 24.0):   # (each time a tick later: before it's there, as it's there, after)
				Volley.clear_all(tree),
		"a blast at the end of its time that ends the fight": func(t: int) -> void:
			if t == 0:
				player.hurt.connect(func(_much: float) -> void: Volley.clear_all(tree), CONNECT_ONE_SHOT)
			if t == 0 or t == 40:
				_fire(brief, eye + Vector3(0, 0, -1.5), Vector3(0, 0, 0.1), player, _enemy),
	}
	var few := scenes.keys().slice(-4)
	var wrong := {}
	var did := {}
	for what: String in scenes:
		var two := await _both(player, feet, 100, scenes[what], ready_again)
		var how := _differs(two)
		if how != "":
			wrong[what] = how
		var sent_back: bool = two[1]["log"].any(func(e: Array) -> bool: return e[0].any(func(s: Array) -> bool: return s[5]))
		did[what] = [two[1]["rows"], two[1]["real"], sent_back]
	_check("shots together: what your fist, guard (held, perfect, broken by one of them), slash and dash do to them is exactly the same, whoever fired them, in the order they were fired; a fight's end takes them when it did", wrong.is_empty(), wrong)
	_check("shots together: (it was them: they flew together, and became shots of their own only for your fist, guard and blade)",
		did.keys().all(func(s: String) -> bool: return did[s][0] >= (3 if not s in few else 1)) and ["a punch", "the guard, held", "a perfect guard", "a slash", "a punch, its shooter gone"].all(func(s: String) -> bool: return did[s][1] > 0 and did[s][2])
		and did["a dash through them"][1] == 0, did)

	# The shotgun's blast.
	var W = load("res://scripts/weapons/weapons.gd")
	var shotgun := -1
	for i in W.count():
		if W.def(i).stats != null and W.def(i).stats.clear_shots_range > 0.0:
			shotgun = i
			break
	await _hold_weapon(player, shotgun)
	var popped := []
	var two := await _both(player, feet, 30, func(t: int) -> void:
		if t == 0:
			for i in 12:
				_fire(_shot(["orb", "drop", "rock"][i % 3]), eye + Vector3(-6 + i, 0, -4), Vector3(0, 0, 3), player, _enemy)
		if t == 5:
			popped.append(_gun_bullets().clear_shots(player.gun, eye, Vector3.FORWARD)))
	_check("shots together: the shotgun pops the same ones", _differs(two) == "" and popped.size() == 2 and popped[0] == popped[1] and popped[0] > 1 and popped[0] < 12, [popped, _differs(two)])
	_enemy_at = Vector3.INF


# ---------------------------------------------------------------- the ways of their own (ShotDef: circles, crawls, stays, grows, spin, returns_after)

func _changed(n: String, with: Dictionary) -> ShotDef:
	var d: ShotDef = _shot(n).duplicate()
	for setting: String in with:
		d.set(setting, with[setting])
	return d


func _ways_checks(player) -> void:
	const SWORD := 3
	await _hold_weapon(player, SWORD)
	_yard()
	_test_box(HERE + Vector3(3, -0.2, 2), Vector3(3, 0.6, 1.5))   # (a low step in their way)
	_enemy_at = HERE + Vector3(-1, -0.5, -4)
	var feet := HERE + Vector3(0, -0.5, 6)
	var eye := feet + Vector3.UP * 1.6
	var chest := func() -> Vector3: return _enemy.global_position + Vector3.UP
	var ring := func(d: ShotDef, n: int) -> void:
		for i in n:
			_fire(d, chest.call(), Vector3.FORWARD.rotated(Vector3.UP, TAU * i / n) * d.speed, player, _enemy)
	var circler := _changed("circler", {"circle_time": 1.0})
	var wide := _changed("circler", {"circle_time": 3.0, "circles": 6.5})   # (the wall and the block are in its way)
	var bang := _changed("orb", {"returns_after": 0.5, "out_slow": 0.6, "spin": 720.0, "body": load("res://resources/enemies/shot_bodies/disc.tres")})
	var mine := _changed("mine", {"hangs_after": 0.3, "wakes_near": 5.0})
	var creeper := _changed("crawler", {"stays": 2, "hangs_after": 0.6, "stays_for": 0.7, "blast_radius": 2.0})
	var climber := _changed("crawler", {"homing": 0.0})
	var stuck := _changed("sticking_orb", {"stays_for": 1.6, "wakes_near": 0.0})
	var beside := _changed("sticking_orb", {"stays_for": 9.0, "wakes_near": 0.0, "blast_radius": 0.0})
	var round_and_down := _changed("circler", {"circle_time": 0.5, "crawls": true})
	var home_first := _changed("stop_go", {"pause_after": 0.45, "pause_for": 0.6, "returns_after": 0.3})
	var home_from_it := _changed("stop_go", {"pause_after": 0.3, "pause_for": 1.0, "returns_after": 0.7})
	var home_slow := _changed("stop_go", {"pause_after": 0.3, "pause_for": 0.5, "returns_after": 0.7, "out_slow": 0.5})
	var walker := GDScript.new()
	walker.source_code = "extends Node3D\nfunc _physics_process(delta: float) -> void:\n\tposition.x += 5.0 * delta\n"
	walker.reload()
	var late := {}   # (somebody who came after the place's first shot, and walks)
	var comes_late := func() -> void:
		_fire(_shot("orb"), HERE + Vector3(0, 40, 0), Vector3.UP)
		var who := Node3D.new()
		who.set_script(walker)
		_place.add_child(who)
		who.global_position = HERE + Vector3(-6, 0, -4)
		late["who"] = who
	var fists := func(t: int) -> void:
		if t % 25 == 14:
			player.fist._cd = 0.0
			player.fist.punch()
	var scenes := {
		"a ring round an enemy, then at you": func(t: int) -> void:
			if t == 0:
				ring.call(circler, 8)
			if t < 40:
				_enemy.global_position.x += 0.03,
		"a ring round an enemy that dies": func(t: int) -> void:
			if t == 0:
				ring.call(circler, 5)
			if t == 30:
				_enemy.health.is_dead = true
			if t == 90:
				_enemy.health.is_dead = false,
		"a ring round somebody that's taken out": func(t: int) -> void:
			if t == 0:
				late["who"] = Node3D.new()
				_place.add_child(late["who"])
				late["who"].global_position = HERE + Vector3(0, 0, -3)
				for i in 5:
					_fire(wide, late["who"].global_position + Vector3.UP, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 5) * 18.0, player, late["who"])
			if t == 50:
				late["who"].free(),
		"a ring whose file is changed on the way": func(t: int) -> void:
			if t == 0:
				ring.call(circler, 5)
			circler.circles = 3.0 if t < 30 or t == 119 else 0.0,
		"it stops, and it comes back": func(t: int) -> void:
			if t == 0:
				ring.call(home_first, 3)
				ring.call(home_from_it, 4)
				ring.call(home_slow, 5),
		"round somebody who came later and walks, and back to them": func(t: int) -> void:
			if t == 0:
				comes_late.call()
			if t == 5:
				for i in 6:
					_fire(circler if i % 2 == 0 else bang, late["who"].global_position + Vector3.UP, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 6) * 14.0, player, late["who"]),
		"a wide ring, a wall and a block in its way": func(t: int) -> void:
			if t == 0:
				ring.call(wide, 6),
		"round it, down to the floor and at you": func(t: int) -> void:
			if t == 0:
				ring.call(round_and_down, 4),
		"out and back to who threw it": func(t: int) -> void:
			if t == 0:
				ring.call(bang, 5),
		"mines, and you walk into them": func(t: int) -> void:
			if t == 0:
				for i in 6:
					_fire(mine, HERE + Vector3(-3 + i, 0.8, -4), Vector3(0, 0, 9), player, _enemy)
			if t == 40:
				player.global_position.z -= 2.0,
		"along the floor, then it stays and goes off": func(t: int) -> void:
			if t == 0:
				for i in 5:
					_fire(creeper, HERE + Vector3(-4 + 2 * i, 1.0, -3), Vector3(0, 0, 9), player, _enemy),
		"over a step, a block, up a wall": func(t: int) -> void:
			if t == 0:
				for way: Vector3 in [Vector3(1, 0, 0), Vector3(1, 0, 0.6), Vector3(-1, 0, 0), Vector3(-1, 0, 0.15), Vector3(0, 0, -1), Vector3(0.4, 0, -1)]:
					_fire(climber, HERE + Vector3(0, 0.6, 1.6), way.normalized() * 13.0, player, _enemy),
		"stuck in a wall, a floor and something that goes": func(t: int) -> void:
			if t == 0:
				_place.set_meta(&"moves", _test_box(HERE + Vector3(0, 1, 0), Vector3(2, 2, 0.4)))
				for at: Vector3 in [Vector3(-4, 1, -12), Vector3(0.3, 1.2, 0), Vector3(-0.4, 0.6, 0), Vector3(5, -0.6, 1)]:
					_fire(stuck, HERE + Vector3(at.x, 1.4, 3.5), (HERE + at - HERE - Vector3(at.x, 1.4, 3.5)).normalized() * 22.0, player, _enemy)
			var it: Node3D = _place.get_meta(&"moves") if is_instance_valid(_place.get_meta(&"moves")) else null
			if t > 20 and t < 60 and it != null:
				it.global_position.y += 0.02
			if t == 70 and it != null:
				it.free(),
		"stuck right by you, and you punch": func(t: int) -> void:
			if t == 0:
				_place.set_meta(&"wall", _test_box(eye + Vector3(1.1, 0, -2), Vector3(0.2, 4, 5)))   # (beside you: sent back they fly along it)
				for i in 3:
					_fire(beside, eye + Vector3(0.2, -0.1, -1.4 - 0.5 * i), Vector3(22, 0, 0), player, _enemy)
			fists.call(t)
			if t == 119:
				(_place.get_meta(&"wall") as Node).free(),
		"growing ones, and you punch": func(t: int) -> void:
			if t % 30 == 0:
				for i in 3:
					_fire(_shot("growing_orb"), eye + Vector3(-1 + i, -0.2, -5), Vector3(0, 0, 9), player, _enemy)
			fists.call(t),
		"crawlers, and you punch": func(t: int) -> void:
			if t % 40 == 0:
				for i in 3:
					_fire(_shot("crawler"), feet + Vector3(-1 + i, 0.4, -5), Vector3(0, 0, 9), player, _enemy)
			fists.call(t),
	}
	var wrong := {}
	var did := {}
	for what: String in scenes:
		var two := await _both(player, feet, 120, scenes[what])
		var how := _differs(two)
		if how != "":
			wrong[what] = how
		did[what] = [two[1]["rows"], two[1]["log"].any(func(e: Array) -> bool: return e[0].any(func(s: Array) -> bool: return s[5]))]
	_check("shots together: circling, crawling, sticking, hanging, growing and coming back, with walls in the way, an enemy that dies and your fist among them, is exactly the same", wrong.is_empty(), wrong)
	_check("shots together: (it was them: they flew together, and your fist sent some back)", did.values().all(func(d: Array) -> bool: return d[0] >= 3)
		and ["stuck right by you, and you punch", "growing ones, and you punch", "crawlers, and you punch"].all(func(s: String) -> bool: return did[s][1]), did)
	_enemy_at = Vector3.INF


# ---------------------------------------------------------------- everything else that has to do with them

func _others_checks(player) -> void:
	var feet := HERE + Vector3(0, -0.5, 6)
	_test_box(HERE + Vector3(0, -1, 0), Vector3(60, 1, 60))
	var was: bool = ShotField.on
	ShotField.on = true
	Volley.clear_all(tree)
	_put(player, feet)
	await _frames(3)
	_place = Node3D.new()
	root.add_child(_place)
	var orb := _shot("orb")
	var lit_was: int = Projectile._lit

	# The cap, the lights, and both given back.
	var cap: int = Shot.max_alive
	Shot.max_alive = 20
	Volley.start(load(VOLLEYS + "sphere.tres"), null, null, player, null, HERE + Vector3(0, 40, 0), Vector3.FORWARD, _place)
	var capped := [ShotField.list().size(), Shot.alive]
	Shot.max_alive = cap
	Volley.clear_all(tree)
	var none := [ShotField.list().size()]
	await _frames(2)   # (its places are free when the tick is over, as with nodes)
	none.append(Shot.alive)
	for i in 20:
		_fire(_shot("heavy"), HERE + Vector3(i, 40, 0), Vector3.UP)
	var lit: int = Projectile._lit
	ShotField.make_real(HERE + Vector3(0, 40, 0), 5.5)   # (six of them; each keeps its light)
	var lit_real := [Projectile._lit, get_nodes_in_group("shots").size(), get_nodes_in_group("shots").filter(func(s) -> bool: return s._light != null).size(), Shot.alive]
	Volley.clear_all(tree)
	await _frames(2)
	_check("shots together: they count in Max Enemy Shots, only %d light things at once, one that becomes a shot of its own keeps its light, and all of it is given back" % Projectile.MAX_LIGHTS,
		capped == [20, 20] and none == [0, 0] and lit == Projectile.MAX_LIGHTS and lit_real == [Projectile.MAX_LIGHTS, 6, 6, 20] and Projectile._lit == lit_was and Shot.alive == 0,
		[capped, none, lit, lit_real, Projectile._lit, Shot.alive])

	# Whose they are.
	var a = _spawn_fighter(HERE + Vector3(-6, -0.5, -8))
	var b = _spawn_fighter(HERE + Vector3(6, -0.5, -8))
	var gone := Node3D.new()
	root.add_child(gone)
	a.target = player
	for i in 3:
		_fire(orb, HERE + Vector3(-6, 1, -6 - i), Vector3(0.4, 0, 1) * 6.0, player, a)
	_fire(orb, HERE + Vector3(-6, 1, -9), Vector3(0, 0, -6), player, a)              # (away from you)
	_fire(orb, HERE + Vector3(-6, 1, -9), Vector3(0, 0, 6), player, a, true)          # (beside you on purpose)
	for i in 2:
		_fire(orb, HERE + Vector3(6, 1, -6 - i), Vector3(0, 0, 6), player, b)
	_fire(orb, HERE + Vector3(0, 1, -6), Vector3(0, 0, 6), player, gone)
	gone.free()
	var coming: int = a.shots_coming()
	Volley.clear_all(tree, [b])
	var left_a := [ShotField.list().size(), ShotField.list().all(func(s: Dictionary) -> bool: return s["shooter"] == a)]
	a.guard.opened() if a.get("guard") != null else ShotField.absorb_from(a)
	_check("shots together: an enemy knows how many of its own are on their way to you; a fight's end takes its own and those of one that's gone; opened, an enemy's are gone",
		coming == 3 and left_a == [5, true] and ShotField.list().is_empty(), [coming, left_a, ShotField.list().size()])
	a.queue_free()
	b.queue_free()

	# The ring's mark of one you don't see: the same place and colour, and the same mark once it's a shot of its own.
	var ring = get_first_node_in_group("hud").threat_ring
	var seen := []
	for together: bool in [false, true]:
		ShotField.on = together
		Volley.clear_all(tree)
		ring.marks.clear()
		await _frames(2)
		_put(player, feet)
		player.rotation = Vector3.ZERO
		await _frames(2)
		_fire(orb, feet + Vector3(1.0, 1.0, 6), Vector3(-1.0, 0, -6).normalized() * 6.0, player)
		_fire(_shot("heavy"), feet + Vector3(-5, 1.0, 1), Vector3(5, 0, -1).normalized() * 6.0, player)
		await _frames(6)
		seen.append(ring.marks.values().filter(func(m) -> bool: return m.kind == ring.Kind.SHOT).map(func(m) -> Array: return [m.dir, m.col, m.danger]))
	var keys: Array = ring.marks.keys()
	ShotField.make_real(feet, 20.0)
	await _frames(2)
	_check("shots together: one you don't see has the same mark on the ring, and keeps it when it becomes a shot of its own",
		seen[0].size() == 2 and seen[0] == seen[1] and ring.marks.keys() == keys and get_nodes_in_group("shots").size() == 2, [seen, keys, ring.marks.keys()])
	# More than it has room for, from two places, a node among them: the same ones.
	var place_2 := Node3D.new()
	root.add_child(place_2)
	var first_place := _place
	var marked := []
	for together: bool in [false, true]:
		ShotField.on = together
		Volley.clear_all(tree)
		ring.marks.clear()
		await _frames(2)
		for i in 9:
			_place = place_2 if i < 4 else first_place
			var from := feet + Vector3(-4 + i, 1.0, 6)
			_fire(_shot("blade_cut") if i == 6 else orb, from, (feet + Vector3.UP - from).normalized() * 6.0, player)
		await _frames(4)
		var dirs: Array = ring.marks.values().filter(func(m) -> bool: return m.kind == ring.Kind.SHOT and m.want).map(func(m) -> Array: return [snappedf(m.dir.x, 0.001), m.danger])
		dirs.sort()
		marked.append(dirs)
	_place = first_place
	place_2.queue_free()
	_check("shots together: more on their way than the ring marks: it marks the same ones", marked[0].size() == ring.MOST_SHOTS and marked[0] == marked[1], marked)
	Volley.clear_all(tree)
	await _frames(2)

	# The Lab, while they fly: a new colour goes for the next ones; something only a shot of its own can do makes them that, where they are.
	var mine: ShotDef = orb.duplicate()
	_fire(mine, HERE + Vector3(0, 40, 0), Vector3(0, 0, -6))
	mine.color = Color.GREEN
	_fire(mine, HERE + Vector3(2, 40, 0), Vector3(0, 0, -6))
	var colours: Array = (_place.get_meta(ShotField.HERE) as ShotField).kinds.filter(func(k) -> bool: return k.def == mine).map(func(k) -> Color: return k.color)
	await _frames(10)
	var before: Array = ShotField.list().map(func(s: Dictionary) -> Vector3: return s["at"])
	mine.trail_time = 0.3
	await _frames(1)
	var after: Array = get_nodes_in_group("shots").map(func(s) -> Vector3: return s.global_position)
	var goes_on: bool = before.size() == 2 and after.size() == 2 and ShotField.list().is_empty() and absf((after[0] - before[0]).z + 0.1) < 0.02
	Volley.clear_all(tree)
	await _frames(2)
	_check("shots together: a colour changed in the Lab goes for the next ones; a trail given to them there makes them shots of their own, right where they were",
		colours == [orb.color, Color.GREEN] and goes_on, [colours, before, after])

	# The game paused; the place they're in gone; one fired as it goes.
	_fire(orb, HERE + Vector3(0, 40, 0), Vector3(0, 0, -6))
	await _frames(2)
	var at_: Vector3 = ShotField.list()[0]["at"]
	paused = true
	await _frames(5)
	var stood: bool = ShotField.list()[0]["at"] == at_
	paused = false
	_place.queue_free()
	_fire(orb, HERE + Vector3(0, 42, 0), Vector3(0, 0, -6))
	await _frames(2)
	_check("shots together: they stand still while the game is paused and are gone with their place, none left counted", stood and ShotField.list().is_empty() and Shot.alive == 0
		and Projectile._lit == lit_was, [stood, ShotField.list().size(), Shot.alive, Projectile._lit])

	# A bolt is long and thin: its mesh is, not each one of them (the light would fall on it wrong).
	var body := _shot("bolt").body_now()
	var box := ShotRows._mesh_of(body).get_aabb().size
	_check("shots together: they are drawn in their true proportions", box.is_equal_approx(body.mesh.get_aabb().size * body.size) and not body.size.is_equal_approx(Vector3.ONE), [box, body.size])
	ShotField.on = was
