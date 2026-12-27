extends "res://tests/helpers/fight_suite.gd"
## The five after Rawhide (docs/design/enemies_and_bosses_talk.md), each with its one thing, and the Pit:
## the test room they all share, where no floor is safe.

const HEADSMAN := "res://scenes/enemies/headsman.tscn"
const REUNION := "res://scenes/enemies/reunion.tscn"
const UNDERTAKER := "res://scenes/enemies/undertaker.tscn"
const HIDE := "res://scenes/enemies/hide.tscn"
const CHOIR := "res://scenes/enemies/choir.tscn"
const WITNESS := "res://scenes/enemies/witness.tscn"
const DEEPMOUTH := "res://scenes/enemies/deepmouth.tscn"
const KNOCKDOOR := "res://scenes/enemies/knock.tscn"


func sections() -> Array:
	return [
		section("headsman", "The Headsman: jump the low swing, slide under the high one", func() -> void: await _headsman_checks(_p())),
		section("reunion", "The Family Reunion: its charge, and the wall it crashes into", func() -> void: await _reunion_checks(_p())).on_main(),
		section("undertaker", "The Undertaker: under the floor, up under you, and pulled out by a slam", func() -> void: await _undertaker_checks(_p())).on_main(),
		section("hide", "The Hide: never attacks while you look at it, goes behind you", func() -> void: await _hide_checks(_p())).on_main(),
		section("choir", "The Choir: the note that flies where you'll be, and bursting it", func() -> void: await _choir_checks(_p())),
		section("witness", "The Witness: the light it finds you with, its beam, and its death", func() -> void: await _witness_checks(_p())).on_main(),
		section("deepmouth", "The Deepmouth: egg sacks that hatch, and your three answers to them", func() -> void: await _deepmouth_checks(_p())).on_main(),
		section("knockdoor", "The Knock: a door that is only ever in a wall, its breath, its arm, shutting it", func() -> void: await _knockdoor_checks(_p())).on_main(),
		section("skinlessmode", "The skinless enemies' own fights, one after another", func() -> void: await _skinless_mode_checks()).on_main(),
		section("pit", "The Pit: all eleven enemies in one room, and every floor of it", func() -> void: await _pit_checks()),
		section("ways", "The way out of the Pit's ceiling into the Throat, and falling back down", func() -> void: await _ways_checks()).on_main(),
		section("pitwalls", "The Pit's walls at your own speeds, and its torches", func() -> void: await _pit_walls_checks()).on_main(),
		section("partsettings", "A weak spot's numbers are its own in the Lab", func() -> void: await _part_settings_checks()),
		section("enemystats", "Every kind of enemy has its stats in the Lab, even with none of it here", func() -> void: await _enemy_stats_checks()),
	]


## It does this move at you, standing still with your sword out. You raise your guard as it glints for the `guards`th time (0: never):
## [when it glinted, when its blows were on you (seconds), did that open it, what you lost, when the light on its edge was nearly full].
func _glint_and_blow(player, f, id: StringName, guards := 0) -> Array:
	var glints := []
	var blows := []
	var full := -1.0
	var tick := [0]
	var on_glint := func(who, _at, _left: float) -> void:
		if who == f:
			glints.append(tick[0] / 60.0)
	var on_blow := func(_hit) -> void: blows.append(tick[0] / 60.0)
	var events = load("res://scripts/enemies/fighter/fighters.gd").events
	events.glint.connect(on_glint)
	f.struck.connect(on_blow)
	player.health = player.max_health
	player.sword.guard._lowered = 9.0
	f.force_move(id)
	for i in 260:
		if f.move == null or f.stage >= 3 or f.is_down():
			break
		_aim_at(player, f.global_position + Vector3.UP * 1.5 if id != &"reach" else f.get_node("Mover").middle(f.size))
		player.sword.force_guard = guards > 0 and glints.size() >= guards
		if full < 0.0 and f.parry_window.edge_light().x > 0.9:
			full = tick[0] / 60.0
		await physics_frame
		tick[0] += 1
	player.sword.force_guard = false
	await _frames(3)
	events.glint.disconnect(on_glint)
	f.struck.disconnect(on_blow)
	await _hitstop_over()
	return [glints, blows, f.is_down(), snappedf(player.max_health - player.health, 0.1), full]


## Does every blow of _glint_and_blow come Parry Time after a glint of its own, `give` ticks more or less?
func _in_time(got: Array, blows: int, give := 2) -> bool:
	var lead: float = load("res://scripts/enemies/fighter/fighter.gd").parry_lead
	return got[0].size() == blows and got[1].size() == blows and range(blows).all(func(i: int) -> bool: return absf(got[1][i] - got[0][i] - lead) < (give + 0.5) / 60.0)


## From each of these distances: its one blow comes Parry Time after its glint (the light on its edge
## is only just full then), and a guard raised as it glints opens it and costs nothing.
func _glints_in_time(player, scene: String, id: StringName, at: Vector3, gaps: Array) -> Array:
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	var ok := true
	var all := []
	for gap: float in gaps:
		for guards: int in [0, 1]:
			var f = await _beast_at(player, scene, at, gap)
			var got: Array = await _glint_and_blow(player, f, id, guards)
			ok = ok and _in_time(got, 1) and got[4] >= 0.0 and got[0][0] - got[4] < 0.2 and (guards == 0 or (got[2] and got[3] == 0.0))
			all.append([gap, guards, got])
			player.velocity = Vector3.ZERO
			await _crowd_free([f])
	return [ok, all]


func _headsman_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	player.invulnerable = false
	var lost := {}
	var here := at + Vector3(0, 0.1, 5)
	for id: StringName in [&"low", &"high"]:
		for how: String in ["stand", "jump", "slide"]:
			var f = await _beast_at(player, HEADSMAN, at, 5.0)
			lost["%s %s" % [id, how]] = await _through(player, f, id, func(who) -> void:
				if how == "jump" and who.stage == 2:   # (at the top of a jump)
					player.global_position = here + Vector3.UP * 1.7
					player.velocity = Vector3.ZERO
				if how == "slide":
					if who.stage == 1 and not player.sliding and who.waited() >= 0.0:
						player.global_position = here + Vector3(-3, 0, 0)
						player.velocity = Vector3(15, 0, 0)
					Input.action_press("slide")
					if who.stage == 2:
						player.global_position.x = here.x
						player.global_position.z = here.z)
			Input.action_release("slide")
			player.velocity = Vector3.ZERO
			await _crowd_free([f])
			await _frames(20)
	_check("headsman: a low swing is jumped and not slid under, a high one is slid under and not jumped; standing, both cost 45",
		lost["low stand"] > 44.0 and lost["high stand"] > 44.0 and lost["low jump"] == 0.0 and lost["high slide"] == 0.0 and lost["low slide"] > 44.0 and lost["high jump"] > 44.0, lost)
	floor_box.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


func _reunion_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(40, 1, 60))
	var wall = _test_box(at + Vector3(0, 4, 12), Vector3(40, 8, 1))
	player.invulnerable = false
	var f = await _beast_at(player, REUNION, at + Vector3(0, 0, -14), 14.0)
	var stood: float = await _through(player, f, &"charge")
	await _crowd_free([f])
	f = await _beast_at(player, REUNION, at + Vector3(0, 0, -6), 14.0)
	var hit_wall := [0]
	f.crashed.connect(func() -> void: hit_wall[0] += 1)
	var aside: float = await _through(player, f, &"charge", func(who) -> void:
		if who.stage == 2: player.global_position.x = at.x + 7.0)
	await _frames(5)
	var flat: bool = f.is_down() and f.is_open()
	_check("family reunion: it runs you over for 40; step aside with a wall behind you and it crashes into it and lies flat",
		absf(stood - 40.0) < 0.6 and aside == 0.0 and hit_wall[0] == 1 and flat, [stood, aside, hit_wall, flat])
	await _crowd_free([f])
	wall.queue_free()
	floor_box.queue_free()
	floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(40, 1, 100))
	var glints: Array = await _glints_in_time(player, REUNION, &"charge", at + Vector3(0, 0, -14), [5.0, 14.0, 22.0, 30.0])
	_check("family reunion: it glints Parry Time before it's on you, from near and from far; a guard raised then opens it", glints[0], glints[1])
	# It looks where it charges: not over a hole.
	f = await _beast_at(player, REUNION, at + Vector3(0, 0, -12), 24.0)
	var plain: bool = f.blocked_now().has(&"charge")
	floor_box.queue_free()
	var sides := [_test_box(at + Vector3(0, -0.5, -15), Vector3(40, 1, 30)), _test_box(at + Vector3(0, -0.5, 18), Vector3(40, 1, 24))]
	await _frames(3)
	var hole: bool = f.blocked_now().has(&"charge")
	_check("family reunion: with a hole in the floor between you it doesn't charge", not plain and hole, [plain, hole])
	await _crowd_free([f])
	for b in sides:
		b.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


func _undertaker_checks(player) -> void:
	var Combat2 = _combat()
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	var deck = _test_box(at + Vector3(0, 9.5, 0), Vector3(40, 1, 40))
	player.invulnerable = false
	var f = await _beast_at(player, UNDERTAKER, at, 6.0)
	await _frames(3)
	var under = f.receive_hit(Combat2.hit_info(&"hit", 3.0, f.global_position + Vector3.UP))
	var full: bool = is_equal_approx(f.health.health, f.health.max_health)
	var thrown := [0.0]
	var stood: float = await _through(player, f, &"swallow", func(_who) -> void: thrown[0] = maxf(thrown[0], player.velocity.y))
	thrown[0] = maxf(thrown[0], player.velocity.y)
	var out = f.receive_hit(Combat2.hit_info(&"hit", 1.2, f.global_position + Vector3.UP))
	_check("undertaker: under the floor a shot does nothing; it bursts up under you for 35 and throws you; then it can be hit",
		(under == null or under.damage == 0.0) and full and absf(stood - 35.0) < 0.6 and thrown[0] > 5.0 and out.damage >= 1.2, [full, stood, thrown, out.damage])
	await _crowd_free([f])
	var glints: Array = await _glints_in_time(player, UNDERTAKER, &"swallow", at, [2.0, 6.0, 9.0])
	_check("undertaker: it glints Parry Time before it bursts up under you, not as it digs; a guard raised then opens it", glints[0], glints[1])
	f = await _beast_at(player, UNDERTAKER, at, 8.0)
	await _frames(3)
	var slam = Combat2.hit_info(&"hit", 0.06, f.global_position)
	slam.tags = PackedStringArray(["slam"])
	f.receive_hit(slam)
	await _frames(3)
	var pulled: bool = f.is_down() and f.collision_layer == 1
	await _crowd_free([f])
	f = await _beast_at(player, UNDERTAKER, at, 8.0)
	_put(player, at + Vector3(0, 10.1, 0))
	f.notice()
	f.brain_on = true
	for m in f.def.moves:
		f.blocked[m.id] = true
	var came: bool = await _until(func() -> bool: return absf(f.global_position.y - at.y - 10.0) < 0.5, 240)
	_check("undertaker: a slam by it pulls it out of the floor, open; stand on a deck 10 m up and it comes up there", pulled and came, [pulled, came, f.global_position - at])
	await _crowd_free([f])
	for b in [floor_box, deck]:
		b.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


func _hide_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	player.invulnerable = false
	# In front of you, you looking at it: it can't attack, and it goes round behind you.
	var f = await _beast_at(player, HIDE, at + Vector3(0, 2, 0), 8.0)
	_put(player, at + Vector3(0, 0.1, 8))
	var looked_at: bool = f.blocked_now().has(&"shroud")
	f.notice()
	f.brain_on = true
	for m in f.def.moves:
		f.blocked[m.id] = true
	await _frames(150)
	var behind: bool = f.global_position.z > player.global_position.z + 3.0
	f.brain_on = false
	f.blocked.clear()
	var free: bool = not f.blocked_now().has(&"shroud")
	# You don't turn round: 24. You do: it drops, open.
	var blind: float = await _through(player, f, &"shroud")
	await _crowd_free([f])
	f = await _beast_at(player, HIDE, at + Vector3(0, 2, 0), 8.0)
	_put(player, at + Vector3(0, 0.1, -8))
	await _frames(3)
	var t := [0]
	var turned: float = await _through(player, f, &"shroud", func(who) -> void:
		t[0] += 1
		if t[0] > 15: _aim_at(player, who.global_position + Vector3.UP * 0.5))
	await _frames(3)
	_check("hide: while you look at it it won't attack, it goes behind you; from there it costs you 24, unless you turn round in time: then it drops, open",
		looked_at and behind and free and absf(blind - 24.0) < 0.6 and turned == 0.0 and f.is_down() and t[0] > 15, [looked_at, behind, free, blind, turned, f.is_down(), t])
	await _crowd_free([f])
	floor_box.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


func _choir_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	player.invulnerable = false
	var up := at + Vector3(0, 7, 0)
	var notes := func() -> Array: return get_nodes_in_group("shots").filter(func(k) -> bool: return k.def.label == "note")
	# Its note goes where you'll be: standing, running across, and going up as you run. (You move on by hand, so nothing but the lead decides.)
	var f = await _beast_at(player, CHOIR, up, 18.0)
	_put(player, at + Vector3(0, 0.1, 18))
	var cost := {}
	for how: String in ["standing", "running", "climbing"]:
		var v: Vector3 = {"standing": Vector3.ZERO, "running": Vector3(16, 0, 0), "climbing": Vector3(10, 11, 0)}[how]
		var from: Vector3 = at + Vector3(-14.0 if v.x > 0.0 else 0.0, 0.1, 18)
		player.health = player.max_health
		f.force_move(&"sing")
		for i in 130:
			var moving := maxf(0.0, (i - 30) / 60.0)
			player.global_position = from + v * moving
			player.velocity = v
			await physics_frame
		cost[how] = snappedf(player.max_health - player.health, 0.1)
		await _frames(40)
	_check("choir: its note flies where you'll be (14): standing, running, and climbing as you run", cost.values().all(func(c: float) -> bool: return c == 14.0), cost)
	await _crowd_free([f])

	# Five of them. Hit while it's dark, one is only hurt. Hit while the note is in it, it bursts: it dies, the ones near it are cut, the far one and you aren't.
	player.invulnerable = true
	_put(player, at + Vector3(0, 0.1, 18))
	var five := []
	for x: float in [0.0, 5.0, -5.0, 8.0, 25.0]:
		five.append(_spawn_fighter(up + Vector3(x, 0, 0), {}, CHOIR))
	for b in five:
		b.target = player
	await _frames(4)
	var lit = five[0]
	lit.health.take_damage(0.5, lit.global_position, false)
	_combat().strike(lit, &"hit", 0.5, lit.global_position + Vector3.UP)
	await _frames(3)
	var dark: Array = five.map(func(b) -> float: return snappedf(b.health.health, 0.001))
	lit.force_move(&"sing")
	await _frames(30)
	var growing: float = lit.get_node("Body/Rig").sing
	player.invulnerable = false
	player.health = player.max_health
	_combat().strike(lit, &"hit", 0.5, lit.global_position + Vector3.UP)
	await _frames(3)
	var after: Array = five.map(func(b) -> float: return snappedf(maxf(b.health.health, 0.0), 0.001) if is_instance_valid(b) else 0.0)
	var shards: bool = lit.health.is_dead and lit.get_node("Body/Rig/Tip/Bell/Shards").visible and not lit.get_node("Body/Rig/Tip/Bell/Glass").visible if is_instance_valid(lit) else true
	_check("choir: hit while it's dark it's only hurt; hit while the note grows in it, the note bursts: it dies in shards, the three near it lose 2.5, the far one and you nothing",
		dark == [3.0, 4.0, 4.0, 4.0, 4.0] and growing > 0.2 and after == [0.0, 1.5, 1.5, 1.5, 4.0] and shards and player.health == player.max_health and notes.call().is_empty(), [dark, growing, after, shards, player.health])

	# A note sent back into one bursts in it too.
	var next = five[4]
	next.force_move(&"sing")
	var sung: bool = await _until(func() -> bool: return not notes.call().is_empty(), 90)
	if sung:
		var n = notes.call()[0]
		n.parry((next.global_position + Vector3.UP * 1.4 - n.global_position).normalized(), 1.5, 1.0, player)
	var back: bool = await _until(func() -> bool: return not is_instance_valid(next) or next.health.is_dead, 60)
	_check("choir: its note sent back into it bursts in it", sung and back, [sung, back])
	# The burst is a switch.
	var kept = five[1]
	kept.get_node("Note").enabled = false
	kept.force_move(&"sing")
	await _frames(30)
	_combat().strike(kept, &"hit", 0.5, kept.global_position + Vector3.UP)
	await _frames(3)
	_check("choir: with the burst switched off, hitting the lit one only hurts it", not kept.health.is_dead and is_equal_approx(kept.health.health, 1.0), kept.health.health)
	await _crowd_free(five.filter(func(b) -> bool: return is_instance_valid(b)))

	# They take turns, each with a voice of its own; with turns off they don't.
	player.invulnerable = true
	var most := []
	for turns: int in [1, 0]:
		var def = load("res://resources/enemies/choir/choir.tres").duplicate()
		def.take_turns = turns
		def.attack_cost = 0
		var all := []
		for i in 5:
			var b = load(CHOIR).instantiate()
			b.def = def
			root.add_child(b)
			b.global_position = up + Vector3(i * 6.0 - 12.0, 0, 0)
			b.target = player
			b.notice()
			all.append(b)
		var top := 0
		var sang := {}
		for i in 480:
			await physics_frame
			var now := 0
			for b in all:
				if b.move != null and b.stage < 3:
					now += 1
					sang[b] = true
			top = maxi(top, now)
		var voices := {}
		for b in all:
			voices[b.voice] = true
		most.append([top, sang.size(), voices.size()])
		await _crowd_free(all)
	_check("choir: they sing one at a time, all five get their turn, each with a voice of its own; with turns off they sing over each other", most[0] == [1, 5, 5] and most[1][0] > 1, most)
	floor_box.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


func _witness_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	player.invulnerable = true
	# It looks for you with its light: you stand in front of it in the open, and only the light finds you. Whoever is near you then knows too.
	var f = await _beast_at(player, WITNESS, at + Vector3(0, 9, 0), 14.0)
	var near = _spawn_fighter(at + Vector3(30, 0.1, 16), {"sight_range": 1.0, "hear_range": 0.0})
	var far = _spawn_fighter(at + Vector3(-85, 0.1, 16), {"sight_range": 1.0, "hear_range": 0.0})
	_put(player, at + Vector3(0, 0.1, 70))
	for x in [near, far]:
		x.target = player
	for x in [f, near, far]:
		x.brain_on = true
	await _frames(5)   # (the Lab gives them their numbers as they come in: after that, ours)
	f.gaze.sweep = 0.0
	f.gaze.down_least = 30.0
	f.gaze.down_most = 30.0
	await _frames(170)   # (its light swings round to where it looks, and rests there)
	var spot: Vector3 = f.gaze.ends   # (which way it happens to look: beside that, and the others 20 and 80 m from it)
	var side := Vector3(spot.x - at.x, 0, spot.z - at.z).normalized().cross(Vector3.UP)
	near.place_at(Vector3(spot.x, at.y + 0.1, spot.z) + side * 20.0)
	far.place_at(Vector3(spot.x, at.y + 0.1, spot.z) - side * 80.0)
	_put(player, spot + side * 8.0)
	await _frames(60)
	var dark := [f.situation, near.situation, f.gaze.mode, snappedf(f.gaze.ends.distance_to(player.global_position), 0.1)]
	_put(player, f.gaze.ends)
	await _frames(12)
	_check("witness: it looks for you with a light. Beside it nothing sees you; in it, the witness does, and so does who's near you (not who's far off)",
		dark[0] == &"idle" and dark[1] == &"idle" and dark[2] == 1 and dark[3] > 4.0 and f.fighting() and near.fighting() and far.situation == &"idle", [dark, f.situation, near.situation, far.situation])
	f.brain_on = false
	await _crowd_free([near, far])
	# With the light off it sees you like anyone.
	await _crowd_free([f])
	f = await _beast_at(player, WITNESS, at + Vector3(0, 9, 0), 14.0)
	f.gaze.searches = false
	_put(player, at + Vector3(9, 0.1, 15))
	f.brain_on = true
	await _frames(60)
	_check("witness: with its light switched off it finds you like any enemy", f.fighting(), f.situation)
	f.brain_on = false

	# Its beam: it burns you for as long as you stand there; run and it starts ahead of you, crosses you, and stays behind.
	player.invulnerable = false
	var cost := {}
	var lead := {}
	var full: float = player.max_health
	player.max_health = 1000.0   # (so it can be measured, not died of)
	for speed: float in [0.0, 18.0]:
		_put(player, at + Vector3(0, 0.1, 17))
		player.health = player.max_health
		f.cancel_move()
		f.place_at(at + Vector3(0, 9, 0))
		await _frames(2)
		f.force_move(&"stare")
		var turn := 0.0
		var was_burning := false
		for i in 420:
			if f.move == null or f.stage >= 3:
				break
			turn += speed / 17.0 / 60.0
			player.global_position = at + Vector3(sin(turn) * 17.0, 0.1, cos(turn) * 17.0)
			player.velocity = Vector3(cos(turn), 0, -sin(turn)) * speed
			await physics_frame
			if f.gaze.mode == 3 and not was_burning:
				was_burning = true
				lead[speed] = snappedf((f.gaze.meets - player.global_position).dot(player.velocity.normalized()), 0.1)
		cost[speed] = snappedf(player.max_health - player.health, 0.1)
	_check("witness: its beam burns you on and on if you stand, starts ahead of you when you run, and can't keep up when you're fast",
		cost[0.0] >= 60.0 and cost[0.0] < 100.0 and cost[18.0] > 0.0 and cost[18.0] <= 35.0 and lead[18.0] > 3.0, [cost, lead])
	player.max_health = full
	player.health = full
	player.invulnerable = true
	f.cancel_move()

	# Its rings stop a real shot (and get knocked round); through a gap the black eye takes double.
	await _hold_weapon(player, 0)
	var seen := {}
	f.health.health = 1.4
	_combat().strike(f, &"hit", 0.25, f.get_node("Body/Rig/Middle").global_position)
	var twice: float = 1.4 - f.health.health
	_put(player, at + Vector3(0, 0.1, 16))
	for i in 900:
		await physics_frame
		f.global_position = at + Vector3(0, 9, 0)
		var mid: Vector3 = f.get_node("Body/Rig/Middle").global_position
		_aim_at(player, mid)
		var eye: Vector3 = player.head.global_position
		var hit: Dictionary = root.world_3d.direct_space_state.intersect_ray(_ray_at_parts(eye, mid, player))
		var part = f.part_at(hit.position) if not hit.is_empty() else null
		if part == null:
			continue
		var what := "ring" if part.kind == 2 else "eye"
		if seen.has(what) and (seen[what][1] if what == "ring" else seen[what][0] > 0.0):   # (its shots spread: one at the edge can still go past a ring, or find one)
			continue
		f.health.health = 100.0   # (more than any shot of yours costs it: it has to live through all of them)
		var spun: Array = f.get_node("Body/Rig")._kick.duplicate()
		player.gun.shoot()
		await _frames(4)
		seen[what] = [100.0 - f.health.health, f.get_node("Body/Rig")._kick != spun]
		await _frames(40)
		if seen.size() == 2 and seen["eye"][0] > 0.0 and seen["ring"][1]:
			break
	_check("witness: a ring in the way stops your shot and is knocked round; through a gap the black eye takes your shot, and double",
		seen.get("ring", []) == [0.0, true] and seen.get("eye", [0.0])[0] > 0.0 and is_equal_approx(twice, 0.5), [seen, twice])

	# It dies: no burst, its four rings and its eye fall and land, eyes shut, and are gone a while later. A switch.
	var fx = root.get_node("Fx")
	await _frames(60)
	var before: Array = fx.world().get_children()
	f.get_node("Body/Rig").lies_for = 1.6
	f.health.take_damage(9999.0, f.global_position, false)
	await _frames(5)
	var loose: Array = fx.world().get_children().filter(func(n: Node) -> bool: return n is RigidBody3D and not before.has(n))
	var bursts: int = fx.world().get_children().filter(func(n: Node) -> bool: return n is GPUParticles3D and not before.has(n)).reduce(func(sum: int, n) -> int: return sum + n.amount, 0)
	await _frames(80)
	var low: Array = loose.map(func(n) -> bool: return is_instance_valid(n) and n.global_position.y - at.y > 0.0 and n.global_position.y - at.y < 5.5)
	var gone: bool = await _until(func() -> bool: return loose.all(func(n) -> bool: return not is_instance_valid(n)), 300)
	var kept = _spawn_fighter(at + Vector3(0, 9, 0), {}, WITNESS)
	kept.get_node("Body/Rig").falls = false
	before = fx.world().get_children()
	kept.health.take_damage(9999.0, kept.global_position, false)
	await _frames(5)
	var none: int = fx.world().get_children().filter(func(n: Node) -> bool: return n is RigidBody3D and not before.has(n)).size()
	_check("witness: dead, its four rings and its eye fall to the floor with a few gold chips and no burst, and are gone later; switched off, nothing falls",
		loose.size() == 5 and bursts <= 22 and low.all(func(b: bool) -> bool: return b) and gone and none == 0, [loose.size(), bursts, low, gone, none])
	await _crowd_free([f, kept].filter(func(b) -> bool: return is_instance_valid(b)))
	floor_box.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


func _ray_at_parts(from: Vector3, to: Vector3, player) -> PhysicsRayQueryParameters3D:
	var q := PhysicsRayQueryParameters3D.create(from, from + (to - from) * 1.5, 1 | 64, [player.get_rid()])
	q.collide_with_areas = true
	return q


## Runs past the Knock's door in the hall at `at`, `speed` m/s along -Z: [how often it got you, how far you were drawn
## to its wall, the slowest you went, knocks heard, was it in a wall]. `how`: "run", "jump", "slide".
func _past_knock(player, f, at: Vector3, speed: float, how: String) -> Array:
	var d = f.get_node("Doorway")
	var m = f.get_node("Mover")
	await _until(func() -> bool: return f.move == null and m.out <= 0.0, 400)
	player.run_speed = speed
	_put(player, at + Vector3(-4.0, 0.1, 100.0))
	player.rotation.y = 0.0
	player.velocity = Vector3(0, 0, -speed)
	Input.action_press("move_forward")
	await _frames(30)
	var got := {"hits": 0, "knocks": 0, "drawn": 0.0, "slowest": 99.0, "wall": false}
	var on_hit := func(_h) -> void: got.hits += 1
	var on_knock := func(_n) -> void: got.knocks += 1
	f.struck.connect(on_hit)
	d.knocked.connect(on_knock)
	f.force_move(&"reach")
	await _frames(2)
	got.wall = m.here and absf(m.frame.basis.z.x) > 0.9
	var side: float = signf(m.frame.origin.x - player.global_position.x)
	var x: float = player.global_position.x
	var done := false
	for i in 240:
		await physics_frame
		if f.move == null:
			break
		if d._opened > 0.05 and not done and how != "run":
			done = true
			Input.action_press(how)
		got.slowest = minf(got.slowest, Vector2(player.velocity.x, player.velocity.z).length())
		got.drawn = maxf(got.drawn, (player.global_position.x - x) * side)
	for a: String in ["move_forward", "jump", "slide"]:
		Input.action_release(a)
	f.struck.disconnect(on_hit)
	d.knocked.disconnect(on_knock)
	return [got.hits, snappedf(got.drawn, 0.1), snappedf(got.slowest, 0.1), got.knocks, got.wall]


## The Knock: a door that's only ever in a surface, its breath, its arm, the way through it, and shutting it.
func _knockdoor_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var run_was: float = player.run_speed
	var at := Vector3(0, 300, 1900)
	var boxes := [_test_box(at + Vector3(0, -0.5, 0), Vector3(20, 1, 260)), _test_box(at + Vector3(-9.5, 5, 0), Vector3(1, 12, 260)),
		_test_box(at + Vector3(9.5, 5, 0), Vector3(1, 12, 260)), _test_box(at + Vector3(0, 10.5, 0), Vector3(20, 1, 260))]
	player.invulnerable = true
	var f = await _beast_at(player, KNOCKDOOR, at + Vector3(5, 0.2, 0), 20.0, {"max_health": 5000.0})
	var m = f.get_node("Mover")
	var d = f.get_node("Doorway")
	var rig = f.find_child("Rig", true, false)
	await _until(func() -> bool: return m.here, 40)
	await _frames(2)

	# Before the fight: shut, in the wall nearest to where it was put. In a fight, between its attacks, there's nothing there.
	var home := [m.here, snappedf(absf(m.frame.origin.x), 0.1), snappedf(m.frame.origin.y - at.y, 0.1), rig.visible, f.health.health]
	_combat().strike(f, &"hit", 100.0, m.middle(f.size) - m.frame.basis.z * 0.15)
	home.append(f.health.health)
	f.notice()
	await _until(func() -> bool: return m.out <= 0.0, 120)
	var before: float = f.health.health
	_combat().strike(f, &"hit", 100.0, m.middle(f.size))
	await _frames(2)
	_check("knock: before the fight it's a shut door in the nearest wall, its wood takes a tenth; in the fight, between its attacks, it's gone and nothing reaches it",
		home[0] and home[1] > 8.5 and absf(home[2]) < 0.3 and home[3] and home[4] - home[5] == 10.0 and not rig.visible and f.health.health == before, [home, rig.visible, before - f.health.health])

	# Three knocks, out of a wall you're about to pass. Its breath bends your way and never slows you; its arm gets who just runs on.
	var run: Array = await _past_knock(player, f, at, 15.0, "run")
	var fast: Array = await _past_knock(player, f, at, 30.0, "run")
	var jump: Array = await _past_knock(player, f, at, 15.0, "jump")
	var slide: Array = await _past_knock(player, f, at, 15.0, "slide")
	_check("knock: three knocks from a wall beside your way, then it draws you toward it without slowing you, and its arm gets you at 15 and at 30 m/s; jump it or slide under it",
		run[0] >= 1 and fast[0] >= 1 and jump[0] == 0 and slide[0] == 0 and run[3] == 3 and run[4] and fast[4]
		and run[1] > 0.8 and run[1] < 4.0 and run[2] >= 14.9 and fast[2] >= 29.8, [run, fast, jump, slide])
	d.draws = 0.0
	var calm: Array = await _past_knock(player, f, at, 15.0, "run")
	d.draws = 5.0
	_check("knock: with its Pull Strength at 0 it doesn't draw you at all", calm[1] == 0.0 and calm[3] == 3, calm)

	# Its arm glints before each of its swings: guard either one. (It bends as it comes: a little sooner or later on you each time.)
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	player.invulnerable = false
	var swings := []
	for guards: int in [0, 1, 2]:
		var got := []
		for go in 5:   # (it may open where its arm only just doesn't get to you)
			await _until(func() -> bool: return f.move == null and not f.is_down() and m.out <= 0.0, 700)
			player.velocity = Vector3.ZERO
			_put(player, at + Vector3(-4.0, 0.1, 40.0))
			await _frames(30)
			got = await _glint_and_blow(player, f, &"reach", guards)
			if got[1].size() == (1 if guards == 1 else 2):
				break
		swings.append(got)
	player.invulnerable = true
	_check("knock: each swing of its arm glints about Parry Time before it goes through you; a guard raised at the first glint or at the second opens it",
		_in_time(swings[0], 2, 5) and not swings[0][2] and _in_time(swings[1], 1, 5) and swings[1][2] and swings[1][3] == 0.0
		and _in_time(swings[2], 2, 5) and swings[2][2] and swings[2][3] < swings[0][3] * 0.5, swings)

	# Open: its stars take all of it, its arm half. Your fist shuts it on its own arm: stuck, and that takes double.
	var ready := func() -> bool:
		await _until(func() -> bool: return f.move == null and not f.is_down() and m.out <= 0.0, 500)
		player.velocity = Vector3.ZERO
		_put(player, at + Vector3(-2, 0.1, 0))
		player.rotation.y = PI * 0.5
		await _frames(12)
		f.force_move(&"reach")
		await _until(func() -> bool: return d.is_open() and rig.reach >= 1.0, 150)
		await _frames(3)
		return d.is_open()
	var took := func(kind: StringName, where: Vector3) -> float:
		var hp: float = f.health.health
		_combat().strike(f, kind, 20.0, where)
		return hp - f.health.health
	var opened: bool = await ready.call()
	var stars: float = took.call(&"hit", m.middle(f.size) + m.frame.basis.z * 0.1)
	var arm: float = took.call(&"hit", (rig.joints[4] + rig.joints[5]) * 0.5)
	took.call(&"punch", m.middle(f.size))
	await _frames(12)
	var stuck: bool = f.is_down() and rig.open < 0.1 and rig.reach > 0.9 and not d.is_open()
	var pinned: float = took.call(&"hit", (rig.joints[4] + rig.joints[5]) * 0.5)
	await _until(func() -> bool: return not f.is_down(), 400)
	await _frames(40)
	_check("knock: open, its stars take all of a hit and its arm half; punched, it shuts on its own arm, and that takes double until it's loose and gone",
		opened and stars == 20.0 and arm == 10.0 and stuck and pinned == 40.0 and not rig.visible, [opened, stars, arm, stuck, pinned, rig.visible])
	await ready.call()
	d.shut_for = 0.0
	took.call(&"punch", m.middle(f.size))
	await _frames(4)
	var off: bool = not f.is_down()
	d.shut_for = 3.2

	# Into it: a bite, and out of another door, as fast as you went in.
	player.invulnerable = false
	var came := []
	var on_through := func(_w, out: Transform3D) -> void: came.append(out)
	d.swallowed.connect(on_through)
	var dives := []
	var FT = load("res://scripts/enemies/fighter/fighter.gd")
	var scale_was: float = FT.damage_scale
	for row: Array in [[true, 1.0], [false, 1.0], [true, 0.5]]:
		d.swallows = row[0]
		FT.damage_scale = row[1]
		await ready.call()
		came.clear()
		player.health = player.max_health
		var door: Vector3 = m.middle(f.size)
		var n: Vector3 = -m.frame.basis.z
		_put(player, door + n * 4.0 - Vector3.UP * 0.9)
		player.velocity = -n * 24.0
		var v := 0.0
		for i in 40:
			if not came.is_empty():
				break
			v = player.velocity.length()
			await physics_frame
		dives.append([came.size(), absf(player.velocity.length() - v) < 1.5, snappedf(player.max_health - player.health, 0.1),
			came[0].origin.distance_to(door) > 9.0 if came else false, (-player.global_basis.z).dot(-came[0].basis.z) > 0.9 if came else false, snappedf(v, 0.1), snappedf(player.velocity.length(), 0.1)])
	FT.damage_scale = scale_was
	d.swallows = true
	d.swallowed.disconnect(on_through)
	player.invulnerable = true
	_check("knock: run into the open door and you come out of another one, as fast and looking out of it, for a bite of 10 (half of that with Enemy Damage at half); switched off, you don't",
		dives[0][0] == 1 and dives[0][1] and dives[0][2] == 10.0 and dives[0][3] and dives[0][4] and dives[1][0] == 0 and dives[2][0] == 1 and dives[2][2] == 5.0 and off, [dives, off])

	# Dead: it slams, its arm is cut off, the door falls out of the wall. Each a switch.
	await ready.call()
	f.health.take_damage(99999.0, m.middle(f.size))
	await _frames(6)
	var lies: int = root.find_children("*", "LoosePiece", true, false).size()
	await _until(func() -> bool: return root.find_children("*", "LoosePiece", true, false).is_empty(), 700)
	var g = await _beast_at(player, KNOCKDOOR, at + Vector3(5, 0.2, 0), 20.0)
	var rig2 = g.find_child("Rig", true, false)
	rig2.loses_arm = false
	rig2.falls_out = false
	await _frames(5)
	g.health.take_damage(99999.0, g.global_position)
	await _frames(6)
	var none: int = root.find_children("*", "LoosePiece", true, false).size()
	_check("knock: dead, its arm lies there in three lengths beside its door and its frame, then they're gone; switched off, nothing is", lies == 5 and none == 0, [lies, none])
	player.run_speed = run_was
	player.invulnerable = inv
	player.velocity = Vector3.ZERO
	for b in boxes:
		b.queue_free()
	_put(player, was_at)
	await _frames(5)


## The Deepmouth: egg sacks that hatch where they land, and your three answers to them.
func _deepmouth_checks(player) -> void:
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	var full: float = player.max_health
	var Brood = load("res://scripts/projectiles/brood.gd")
	var at := Vector3(0, 300, 1700)
	var box := _test_box(at + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	player.invulnerable = true
	var f = await _beast_at(player, DEEPMOUTH, at, 22.0, {"max_health": 3000.0})
	var sacks := func() -> Array: return get_nodes_in_group("shots").filter(func(s) -> bool: return s.shooter == f and not s.ended)
	var last := {"n": 0}
	f.shot_fired.connect(func(_v) -> void: last.n += 1)

	# Two sacks a throw, the second aimed anew; three young out of one, and never more than its limit.
	f.force_move(&"throw")
	await _until(func() -> bool: return last.n >= 1, 200)
	await _until(func() -> bool: return not Brood.alive_of(f).is_empty(), 200)
	var first: int = Brood.alive_of(f).size()
	await _until(func() -> bool: return f.move == null and sacks.call().is_empty(), 300)
	var thrown: int = last.n
	f.force_move(&"throw")
	await _until(func() -> bool: return last.n >= thrown + 2, 300)
	await _until(func() -> bool: return f.move == null and sacks.call().is_empty(), 300)
	var most: int = Brood.alive_of(f).size()
	_check("deepmouth: it throws two egg sacks, three young come out of one where it lands, and never more than five are alive",
		thrown == 2 and first == 3 and most == 5, [thrown, first, most])

	# What hatches has its settings in the Lab with none alive, and a new one takes them without the menu being built anew.
	for y in Brood.alive_of(f):
		y.health.take_damage(999.0, y.global_position)
	await _frames(40)
	var lab = root.get_node("Lab")
	var there: bool = lab.has_section("Hatchling: stats") and lab.has_section("Hatchling: legs")
	var leaps: bool = there and lab.has_section("Hatchling: move jump") and lab.find_section("Hatchling: move jump").props.any(func(p) -> bool: return p["name"] == "leap_far")   # (known from its animation: the one of it the Lab keeps has its parts too)
	var built: int = lab.enemy_tabs.rebuilds
	lab.set_value("Hatchling", "size", 2.0)
	last.n = 0
	f.force_move(&"throw")
	await _until(func() -> bool: return last.n >= 2 and f.move == null and sacks.call().is_empty(), 500)
	var sized: Array = Brood.alive_of(f).map(func(y) -> float: return y.size)
	lab.set_value("Hatchling", "size", null)
	_check("deepmouth: its young have all their settings in the Lab with none alive (their leap's too), and those that hatch take them without rebuilding the menu",
		there and leaps and sized.size() == 5 and sized.all(func(x: float) -> bool: return x == 2.0) and lab.enemy_tabs.rebuilds == built, [there, leaps, sized, built, lab.enemy_tabs.rebuilds])

	# An effect with its flash at 0 has none at all (it used to be a white ball).
	var Fx2 = root.get_node("Fx")
	var flash = load("res://resources/enemies/deepmouth/bite_burst.tres").duplicate(true)
	var balls := func() -> int: return Fx2.world().get_children().filter(func(n) -> bool: return n is MeshInstance3D and n.mesh == Fx2.stage.ball and n.global_position.distance_to(at + Vector3.UP * 60) < 1.0).size()
	Fx2.kill_burst(at + Vector3.UP * 60, Color.WHITE, flash)
	var none: int = balls.call()
	flash.flash_size = 1.0
	Fx2.kill_burst(at + Vector3.UP * 60, Color.WHITE, flash)
	_check("effects: a flash of size 0 is no flash", none == 0 and balls.call() == 1, [none, balls.call()])

	# You run through the small ones at full speed; through anything else, or with that switched off, you don't.
	var far := []
	for solid: bool in [false, true]:
		var small = await _beast_at(player, "res://scenes/enemies/hatchling.tscn", at + Vector3(30, 0, 30), 6.0)
		small.def = small.def.duplicate()
		small.def.blocks_you = solid
		await _frames(3)
		small.def.moves.clear()
		small.moves.clear()
		player.global_position = small.global_position + Vector3(0, 0.1, 4.0)
		var way: Vector3 = small.global_position - player.global_position
		way.y = 0.0
		var body: KinematicCollision3D = KinematicCollision3D.new()
		var hit: bool = player.test_move(player.global_transform, way * 2.0, body) and body.get_collider() == small
		far.append(hit)
		small.queue_free()
		await _frames(3)
	_check("deepmouth: you run right through its young without losing speed; with Solid To You on, they're in your way", far == [false, true], far)

	# The young come for you and jump; they die with the well.
	player.invulnerable = false
	player.max_health = 1000.0
	player.health = 1000.0
	f.brain_on = false
	await _until(func() -> bool: return player.health < 1000.0, 400)
	var bitten: float = 1000.0 - player.health
	player.invulnerable = true
	var parts := [0.0, 0.0]
	for i in 2:   # (its water, its stones)
		var p = f.get_node("Body/Rig/Ring/" + ["Throat", "Stones"][i])
		parts[i] = p.damage_mult
	_check("deepmouth: its young run at you and jump, a small bite each; its stones take less and its water double",
		bitten > 0.0 and bitten <= 35.0 and parts == [2.0, 0.6], [bitten, parts])
	for y in Brood.alive_of(f):
		y.health.take_damage(999.0, y.global_position)
	await _frames(3)

	# Shot in the air: it bursts there, nothing comes out.
	await _hold_weapon(player, 0)
	last.n = 0
	_put(player, at + Vector3(0, 0.1, 22))
	f.force_move(&"throw")
	await _until(func() -> bool: return last.n >= 1, 200)
	await _frames(8)
	var s = sacks.call()[0] if not sacks.call().is_empty() else null
	var burst := false
	for i in 40:
		if s == null or not is_instance_valid(s) or s.ended:
			break
		_aim_at(player, s.global_position + s.velocity / 60.0)
		await physics_frame
		player.gun.try_fire()
		burst = is_instance_valid(s) and s.shot_down
		if burst:
			break
	for o in sacks.call():
		o.set_off()
	f.cancel_move()
	await _frames(20)
	_check("deepmouth: a sack you shoot in the air bursts with nothing coming out of it", burst and Brood.alive_of(f).is_empty(), [burst, Brood.alive_of(f).size()])

	# Sent back into it: it hatches in there, it lies open and they eat it.
	last.n = 0
	f.force_move(&"throw")
	await _until(func() -> bool: return last.n >= 1, 200)
	await _frames(6)
	var before: float = f.health.health
	if not sacks.call().is_empty():
		s = sacks.call()[0]
		s.parry((f.get_node("Body/Rig/Ring/Mouth").global_position - s.global_position).normalized(), 2.0, 1.5, player)
	var inside = f.get_node("HatchedInside")
	var went_in: bool = await _until(func() -> bool: return inside.busy(), 120)
	await _frames(2)
	var open: bool = f.is_down()
	var seen: bool = f.get_node("Body/Rig/Ring/Young").visible
	await _until(func() -> bool: return not inside.busy(), 300)
	var eaten: float = before - f.health.health
	for o in sacks.call():
		o.set_off()
	_check("deepmouth: a sack you send back into it hatches in there: it lies open, you see them in it, and they eat it",
		went_in and open and seen and eaten > inside.damage and Brood.alive_of(f).is_empty(), [went_in, open, seen, eaten])

	# Dead: its young die with it; five pieces of stone, its eels and its water are left, and then gone. Its switches.
	await _frames(240)
	last.n = 0
	f.force_move(&"throw")
	await _until(func() -> bool: return Brood.alive_of(f).size() >= 3, 400)
	var alive: int = Brood.alive_of(f).size()
	f.health.take_damage(99999.0, f.global_position)
	await _frames(5)
	var left := [Brood.alive_of(f).size() if is_instance_valid(f) else 0, root.find_children("*", "LoosePiece", true, false).size(), root.find_children("*", "DeepmouthRemains", true, false).size()]
	await _until(func() -> bool: return root.find_children("*", "LoosePiece", true, false).is_empty() and root.find_children("*", "DeepmouthRemains", true, false).is_empty(), 700)
	var gone := [root.find_children("*", "LoosePiece", true, false).size(), root.find_children("*", "DeepmouthRemains", true, false).size()]
	var g = await _beast_at(player, DEEPMOUTH, at, 22.0)
	var rig = g.get_node("Body/Rig")
	rig.falls_apart = false
	rig.spills = false
	rig.eels_leave = false
	g.health.take_damage(99999.0, g.global_position)
	await _frames(5)
	var off := [root.find_children("*", "LoosePiece", true, false).size(), root.find_children("*", "DeepmouthRemains", true, false).size()]
	_check("deepmouth: dead, its young die with it; its stones, its eels and its water are left, then gone; switched off, nothing is",
		alive >= 3 and left == [0, 5, 1] and gone == [0, 0] and off == [0, 0], [alive, left, gone, off])
	player.invulnerable = inv
	player.max_health = full
	player.health = full
	_put(player, was_at)
	box.queue_free()
	await _frames(5)


func _skinless_mode_checks() -> void:
	await _pack_mode_checks(18, "headsman", 1, 1)
	await _pack_mode_checks(20, "family reunion", 1, 1)
	await _pack_mode_checks(21, "undertaker", 2, 2)
	await _pack_mode_checks(22, "hide", 3, 3)
	await _pack_mode_checks(24, "choir", 5, 2)   # (one letting go as the next fills)
	await _pack_mode_checks(25, "witness", 2, 2)
	await _pack_mode_checks(27, "deepmouth", 2, 2)
	await _pack_mode_checks(28, "knock", 2, 2)


# ---------------------------------------------------------------- the Pit

const PIT_FLOORS := {"pit": Vector3(0, 0.1, 20), "basin": Vector3(4, -2.9, 4), "gallery": Vector3(-15, 6.1, 27), "bridge": Vector3(0, 6.1, -6),
	"killing floor": Vector3(5, 13.6, 3), "north arm": Vector3(28, 13.6, -28), "catwalk": Vector3(20, 22.1, 29), "nest": Vector3(-28, 22.1, -8),
	"south-west perch": Vector3(-18, 30.1, 14), "north-east perch": Vector3(13, 28.1, -18)}


## A weak spot's numbers are its own in the Lab, and each kind of limb has its own.
func _part_settings_checks() -> void:
	await _switch_mode(18, 30)
	var lab = root.get_node("Lab")
	var f = get_first_node_in_group("run").fight.main_fighter()
	var parts: Array = lab.section_titles().filter(func(s: String) -> bool: return s.begins_with("Headsman: part ")).map(func(s: String) -> String: return s.get_slice("part ", 1))
	var of := func(on: String) -> float: return f.find_child(on, true, false).get_node("Part").damage_mult
	var was := [of.call("Head"), of.call("ThighL")]
	lab.set_value("Headsman: part Head", "damage_mult", 7.5)
	var now := [of.call("Head"), of.call("ThighL")]
	lab.set_value("Headsman: part Head", "damage_mult", null)
	_check("lab: the Headsman's head, chest, arms and legs each have their own settings, named after what they are; the head's change nothing else",
		not parts.has("Part") and ["Head", "Chest", "Arm", "Thigh", "Shin"].all(func(p: String) -> bool: return parts.has(p)) and now == [7.5, was[1]] and of.call("Head") == was[0], [parts, was, now])
	# Its sounds are built ahead, not as they first play (that was a hitch of up to 25 ms).
	var sfx = root.get_node("Sfx")
	var late := []
	for m in f.def.moves:
		for d in [m.tell, m.swing]:
			if d != null and d.file == null and not d.layers.is_empty() and not sfx._making.has(sfx._spec_of(d)) and not sfx._built.has(sfx._spec_of(d)):
				late.append(m.id)
	var one = f.def.moves[0].tell
	sfx.play_def(one, f.global_position)
	_check("enemy sounds: being built as it appears; played, it is there", late.is_empty() and sfx._def_streams[one.get_instance_id()] is AudioStreamWAV and sfx._def_streams[one.get_instance_id()].data.size() > 1000, late)
	# Loaded again (a fight tried again: every copy is a new one), it's the same sound, not built again: that stopped the game at every kill.
	var again = one.duplicate(true)
	var makes: int = sfx._built.size()
	sfx.play_def(again, f.global_position)
	_check("enemy sounds: the same sound loaded again isn't built again", again != one and sfx._def_streams[again.get_instance_id()] == sfx._def_streams[one.get_instance_id()] and sfx._built.size() == makes, [makes, sfx._built.size()])
	# One that comes in later (an EnemyGroup's): the sounds of its parts too, not only its moves' (its gaze, what it walks under...).
	var warmup = load("res://scripts/enemies/fighter/fighter_warmup.gd")
	var missing := []
	var looked := 0
	for from: Array in [["witness", "Gaze", ["found_sound", "burning_sound"]], ["undertaker", "Mover", ["dug_sound"]], ["witness", "Feel", ["death_sound"]]]:
		var scene: PackedScene = load("res://scenes/enemies/%s.tscn" % from[0])
		var one_more = scene.instantiate()
		var specs: Array = from[2].map(func(s: String) -> Array: return sfx._spec_of(one_more.get_node(from[1]).get(s)))
		for spec: Array in specs:
			sfx._built.erase(spec)
		warmup._made.erase(one_more.def)   # (as if none had been here yet)
		one_more.free()
		warmup.get_ready(scene)
		for spec: Array in specs:
			looked += 1
			if spec.size() < 3 or not (sfx._making.has(spec) or sfx._built.has(spec)):
				missing.append(from)
	_check("enemy sounds: made ready before the first of a kind comes, its parts' sounds are begun too (a gaze's, a digger's, how it dies)", looked == 4 and missing.is_empty(), missing)
	# And every other sound of every enemy, however deep in its files (its moves' shots, what those leave). Shorter than a quarter of a second in all
	# its layers it takes about 1 ms: that may be made as it plays.
	var on_the_spot := []
	var in_all := 0
	var in_shots := 0
	for called: String in load("res://scripts/lab/fight_commands.gd").fighter_names():
		var scene: PackedScene = load("res://scenes/enemies/%s.tscn" % called)
		var like_it = scene.instantiate()
		var its := {}
		var seen := {}
		_sounds_in(like_it.def, called, its, seen)
		for n: Node in [like_it] + like_it.find_children("*", "", true, false):
			_sounds_in(n, called, its, seen)
		for spec: Array in its:
			sfx._built.erase(spec)
		warmup._made.erase(like_it.def)
		like_it.free()
		warmup.get_ready(scene)
		for spec: Array in its:
			in_all += 1
			in_shots += int((its[spec] as String).contains(".shot"))
			if not (sfx._making.has(spec) or sfx._built.has(spec)):
				on_the_spot.append(its[spec])
	_check("enemy sounds: made ready before the first of a kind comes, every one of every enemy, its shots' too", in_all > 100 and in_shots >= 10 and on_the_spot.is_empty(), [in_all, in_shots, on_the_spot])
	await _mode_back(10)


# Every sound made from layers that `o` holds, in its files and the files in those: its recipe -> where it is.
func _sounds_in(o: Object, at: String, out: Dictionary, seen: Dictionary) -> void:
	if o == null or seen.has(o):
		return
	seen[o] = true
	if o is SoundDef:
		var secs := 0.0
		for l: SoundLayer in o.layers:
			secs += l.duration
		if o.file == null and secs >= 0.25:
			out[root.get_node("Sfx")._spec_of(o)] = at
		return
	for info: Dictionary in o.get_property_list():
		if info["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var v: Variant = o.get(info["name"])
			for x: Variant in (v if v is Array else [v]):
				if x is Resource and x.get_script() != null:
					_sounds_in(x, "%s.%s" % [at, info["name"]], out, seen)


func _pit_checks() -> void:
	var sfx = root.get_node("Sfx")
	var tears: Array = sfx._spec_of(load("res://resources/sounds/torn_skin_sound.tres"))
	if sfx._making.has(tears):
		sfx._built_from(tears)
	sfx._built.erase(tears)   # (as if there had been no such ceiling yet)
	var made_before: bool = sfx._making.has(tears)
	await _switch_mode(17, 20)
	_check("the pit's ceiling: its tearing sound is made as the Pit loads, not as it tears", not made_before and tears.size() > 5 and sfx._making.has(tears), [made_before, tears.size()])
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var a = get_first_node_in_group("run").fight
	var o: Vector3 = a.global_position
	var lv = a.find_child("Level", true, false)
	await _until(func() -> bool: return lv.nav_ready, 600)
	var map: RID = lv.get_world_3d().navigation_map
	await _frames(5)
	# All the fights are in the same room.
	var rooms := {}
	for key: String in ["hasp", "winch", "beast", "headsman", "reunion", "undertaker", "hide", "choir", "witness", "deepmouth", "knock"]:
		var s = load("res://scenes/enemies/arenas/%s_arena.tscn" % key).instantiate()
		rooms[key] = [s.get_node("Pit").scene_file_path, s.hunts_after]
		s.free()
	_check("the pit: all eleven enemies fight in the one room, and know where you are from the start",
		rooms.values().all(func(v: Array) -> bool: return v[0] == "res://scenes/enemies/rooms/pit.tscn" and v[1] > 0.0), rooms)
	# Every floor can be walked to; closed all round; something to hook from nearly anywhere.
	var off := {}
	for id: String in PIT_FLOORS:
		var to: Vector3 = o + PIT_FLOORS[id]
		var path := NavigationServer3D.map_get_path(map, o + Vector3(0, 0, 20), to, true)
		off[id] = snappedf(path[-1].distance_to(to), 0.1) if path.size() > 1 else 99.0
	var space: PhysicsDirectSpaceState3D = lv.get_world_3d().direct_space_state
	var holes := 0
	var no_hook := 0
	var spots := 0
	for x in range(-30, 31, 10):
		for z in range(-30, 31, 10):
			for y: float in [1.7, 8.0, 15.5, 24.0]:
				var from: Vector3 = o + Vector3(x + 0.8, y, z + 0.8)
				if not _in_the_open(space, from):   # (that one is inside the rock)
					continue
				spots += 1
				for way: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3(1, 1, 0), Vector3(0, 1, -1), Vector3(-1, 1, 1)]:
					var ray := PhysicsRayQueryParameters3D.create(from, from + way * 120.0, 1)
					ray.hit_from_inside = true
					holes += 1 if space.intersect_ray(ray).is_empty() else 0
				var seen := false
				for top: Vector3 in lv.hook_points:
					var to: Vector3 = lv.global_transform * top + Vector3.DOWN * 1.0
					var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
					seen = seen or (from.distance_to(to) <= player.grapple.grapple_range and not r.is_empty() and (r["position"] as Vector3).distance_to(to) < 1.3)
				no_hook += 0 if seen else 1
	_check("the pit: every floor up to the perches 30 m up can be walked to, it's closed all round, and there's a hook in sight from at least 4 in 5 places",
		off.values().all(func(d: float) -> bool: return d < 2.5) and spots >= 120 and holes == 0 and lv.hook_points.size() >= 12 and no_hook <= spots / 5, [off, holes, no_hook, spots])
	# The pads and the updraft lift you a floor or more.
	var lifts := {}
	for pad: Node3D in [a.find_child("PadNorthWest", true, false), a.find_child("PadEast", true, false), a.find_child("PadBasin", true, false), a.find_child("Updraft", true, false)]:
		_put(player, pad.global_position + Vector3.UP * 0.3)
		player.velocity = Vector3.ZERO
		var top := -99.0
		for i in 240:
			await physics_frame
			top = maxf(top, player.global_position.y - pad.global_position.y)
		lifts[String(pad.name)] = snappedf(top, 0.1)
	_check("the pit: its three jump pads and the updraft lift you two floors", lifts.values().all(func(h: float) -> bool: return h > 14.0), lifts)
	# High up is no safe place: from the pit, Rawhide comes to you (leaping up floors) and bites.
	player.invulnerable = false
	var f = a.main_fighter()
	var leaps := [0]
	f.jumped_floors.connect(func(_to: Vector3) -> void: leaps[0] += 1)
	var stand_on := func(id: String) -> bool:
		await _until(func() -> bool: return f.move == null and not f.is_down(), 300)
		f.place_at(o + Vector3(0, 0.1, -20))
		player.health = player.max_health
		_put(player, o + PIT_FLOORS[id])
		return await _until(func() -> bool: return player.health < player.max_health, 5400)   # (20 s as a rule; 1 time in 20 it falls off a walkway on the way and has to come up again)
	var bit := {}
	for id: String in ["killing floor", "south-west perch"]:
		bit[id] = await stand_on.call(id)
	for again in 6:   # (now and then it finds a way up the ramps and never has to leap, about 1 time in 7: another go then)
		if leaps[0] > 0:
			break
		await stand_on.call("killing floor")
	_check("the pit: stand on the killing floor or 30 m up, and Rawhide comes up from the bottom and bites you, leaping a floor at least once", bit.values() == [true, true] and leaps[0] >= 1, [bit, leaps])
	# It doesn't dodge off a narrow walkway: to the side with a floor, or back.
	await _until(func() -> bool: return f.move == null and not f.is_down(), 300)
	f.brain_on = false
	_put(player, o + PIT_FLOORS["killing floor"])
	player.invulnerable = true
	var low := 99.0
	var went := 0.0
	for i in 6:
		f.place_at(o + Vector3(4, 13.6, -15))
		f.rotation.y = PI   # (along the walkway, to you)
		await _frames(3)
		f.force_move(&"dodge")
		for k in 90:
			await physics_frame
			low = minf(low, f.global_position.y - o.y)
			went = maxf(went, Vector2(f.global_position.x - o.x - 4.0, f.global_position.z - o.z + 15.0).length())
			if f.move == null:
				break
	_check("the pit: Rawhide's dodge on a 4 m walkway goes back along it, not over the side", low > 13.0 and went > 3.0, [low, went])
	# What flies finds its way round the floors: a Hide under the gallery, you on the killing floor.
	player.invulnerable = true
	f.health.take_damage(99999.0, f.global_position, false)
	var h = _spawn_fighter(o + Vector3(-27, 1.5, 0), {}, HIDE)
	h.target = player
	_put(player, o + PIT_FLOORS["killing floor"])
	for m in h.def.moves:
		h.blocked[m.id] = true
	h.notice()
	h.brain_on = true
	var made := Time.get_ticks_usec()
	var there: bool = await _until(func() -> bool: return h.global_position.distance_to(player.global_position) < 10.0 and h.sees(player), 600)
	_check("the pit: a Hide under the gallery flies round the floors to you on the killing floor", there, [there, h.global_position - o, (Time.get_ticks_usec() - made) / 1000.0])
	await _crowd_free([h])
	# The low side of a ramp's foot doesn't hold a walker.
	var out := []
	for at: Vector3 in [Vector3(-5.2, -2.97, -6.7), Vector3(-5.2, -2.97, 1.8)]:
		var w = _spawn_fighter(o + at, {}, "res://scenes/enemies/hasp.tscn")
		w.target = player
		_put(player, o + PIT_FLOORS["killing floor"])
		w.notice()
		w.brain_on = true
		await _until(func() -> bool: return w.floors.coming, 120)
		out.append(await _until(func() -> bool: return w.global_position.distance_to(o + at) > 4.0, 150))
		await _crowd_free([w])
	_check("the pit: a walker at the side of a ramp's foot steps up onto it and goes on", out == [true, true], out)
	await _mode_back(10)


## The Pit's walls at the user's own speeds, nobody in the way; and every torch hangs on a wall, the right way round.
func _pit_walls_checks() -> void:
	await _switch_mode(17, 20)
	var a = get_first_node_in_group("run").fight
	var p = get_first_node_in_group("player")
	p.invulnerable = true
	p.run_speed = 15.0
	p.jump_velocity = 12.0
	p.instant_air = TuningFiles.main_preset(root.get_node("Lab").preset_folder).get("Player", {}).get("instant_air", false)   # (as MAIN has it: the bot holds a key. Off, with the Air Steering of 0 that goes with it on, whoever stops in the air never gets going again)
	for f in a.all_fighters():
		f.queue_free()
	var space: PhysicsDirectSpaceState3D = a.get_world_3d().direct_space_state
	var loose := []
	var torches := 0
	for t in a.find_child("Light", true, false).get_children():
		if not String(t.name).begins_with("Torch"):
			continue
		torches += 1
		var back: Vector3 = t.global_basis.z.normalized()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(t.global_position - back, t.global_position + back * 0.4, 1))
		if hit.is_empty() or (hit["position"] as Vector3).distance_to(t.global_position) > 0.2:
			loose.append(t.name)
	_check("the pit: every torch hangs on a wall", torches >= 12 and loose.is_empty(), [torches, loose])
	var r: Array = await _pit_wall_runs(space, a.global_position)
	_check("the pit: along its walls at 15 and 30 m/s you keep going (at most 1 in 14 ends standing still: the bot holds W into a pillar it hit)",
		r[0] >= 60 and r[1] * 2 >= r[0] and r[2].size() * 14 <= r[0], r)


## Along the Pit's walls at 15 and 30 m/s, forward held, looking where you go: how many of the runs end standing still.
## (Its walls bend, so they must bend gently: with square alcoves in them 27 of 286 did, with flat walls 11.)
func _pit_wall_runs(space: PhysicsDirectSpaceState3D, o: Vector3) -> Array:
	var p = get_first_node_in_group("player")
	var runs := 0
	var on_wall := 0
	var stopped := []
	for y: float in [8.5, 16.5, 25.0]:
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			for way: float in [1.0, -1.0]:
				for c: Vector2 in [Vector2(15, 14), Vector2(30, 14), Vector2(30, 22)]:   # speed, how far back it starts
					var along := side.cross(Vector3.UP) * way
					var from := o + Vector3.UP * y - along * c.y + side * 12.0
					if not _in_the_open(space, from):
						continue
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + side * 40.0, 1))
					_put(p, (hit["position"] as Vector3) - side * 0.75 - Vector3.UP * 0.9)
					p.rotation.y = atan2(-along.x, -along.z)
					p.velocity = along * c.x + side * 2.0
					Input.action_press("move_forward")
					var ran := false
					for i in 50:
						await physics_frame
						ran = ran or p.wallrun.active()
						if Vector2(p.velocity.x, p.velocity.z).length() > 3.0:
							p.rotation.y = rotate_toward(p.rotation.y, atan2(-p.velocity.x, -p.velocity.z), 0.1)
					Input.action_release("move_forward")
					runs += 1
					on_wall += 1 if ran else 0
					if Vector2(p.velocity.x, p.velocity.z).length() < 4.0:
						stopped.append([from - o, along, c.x])
	return [runs, on_wall, stopped]

## Win in the Pit and its ceiling tears open: up into the Throat; down the hole there, or the Crown's, and you fall
## back into the fight you came from.
func _ways_checks() -> void:
	await _switch_mode(18, 20)
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var a = get_first_node_in_group("run").fight
	var o: Vector3 = a.global_position
	var perch: Vector3 = o + PIT_FLOORS["south-west perch"]
	var skin = a.find_child("Ceiling", true, false)
	var draught = a.find_child("Draught", true, false)
	_put(player, perch)
	await _frames(60)
	var stays: bool = player.is_on_floor() and player.global_position.distance_to(perch) < 1.0
	# (solid: shot up into it at 40 m/s, you don't get through)
	_put(player, o + Vector3(-18, 33, 14))
	player.velocity = Vector3.UP * 40.0
	var highest := -99.0
	for i in 60:
		await physics_frame
		highest = maxf(highest, player.global_position.y - o.y)
	_check("the pit's ceiling: whole during the fight, nothing lifts you and you can't get through it", stays and not skin.open and not draught.blowing and highest < 38.5, [stays, highest])
	for f in a.all_fighters():
		f.health.take_damage(99999.0, f.global_position, false)
	await _until(func() -> bool: return a._came == a.fighters.size(), 400)
	for f in a.all_fighters():
		if not f.health.is_dead:
			f.health.take_damage(99999.0, f.global_position, false)
	await _until(func() -> bool: return a.won, 60)
	_put(player, o + Vector3(0, 0.1, 20))
	await _frames(100)
	var ui = root.find_children("*", "FightUi", true, false)[0]
	var loud: float = ui.end_screen.get_node("%Title").modulate.a
	await _until(func() -> bool: return a.since_end() > ui.won_stays + 1.2, 600)
	_check("the pit's ceiling: won, it's torn open and the draught blows; the win's words go after a while, the keys stay",
		a.won and skin.torn >= 1.0 and draught.blowing and loud > 0.9 and ui.end_screen.get_node("%Title").modulate.a < 0.05 and ui.end_screen.get_node("%Hint").modulate.a > 0.9 and ui.end_screen.get_node("%Hint").text.begins_with("the ceiling is open"),
		[a.won, skin.torn, draught.blowing, loud, ui.end_screen.get_node("%Hint").text])
	_put(player, perch)
	var in_mode := func(m: int) -> bool:
		var r = get_first_node_in_group("run")
		return r != null and r.mode == m and get_first_node_in_group("player") != null and (get_first_node_in_group("level") != null or r.fight != null)
	var up: bool = await _until(in_mode.bind(23), 400)
	player = get_first_node_in_group("player")
	player.invulnerable = true
	await _frames(5)
	var rising: bool = player.velocity.y > 10.0 and player.global_position.y < 0.0
	await _until(func() -> bool: return player.is_on_floor(), 240)
	_check("up through it: you come flying up out of the hole in the bone hall and land beside it", up and rising and player.is_on_floor() and player.global_position.distance_to(Vector3(0, 0, 27)) < 6.0 and Trip.out_of == "", [up, rising, player.global_position])
	await _frames(60)
	var there: bool = in_mode.call(23)
	_put(player, Vector3(0, 1.0, 32.2))
	var down: bool = await _until(in_mode.bind(18), 400)
	player = get_first_node_in_group("player")
	player.invulnerable = true
	a = get_first_node_in_group("run").fight
	skin = a.find_child("Ceiling", true, false)
	await _until(func() -> bool: return player.is_on_floor(), 400)
	var landed: Vector3 = player.global_position - o
	await _until(func() -> bool: return skin.torn <= 0.0, 300)
	_check("down the hole again: out of the ceiling into the same fight, fresh, onto the perch, and it grows shut behind you",
		there and down and landed.distance_to(PIT_FLOORS["south-west perch"]) < 4.0 and skin.torn <= 0.0 and not a.won and not a.main_fighter().health.is_dead, [there, down, landed, skin.torn])
	# The Crown's: a patch of skin in the road you can walk on, until the place is won.
	await _switch_mode(23, 20)
	player = get_first_node_in_group("player")
	player.invulnerable = true
	var lv = get_first_node_in_group("level")
	var patch = lv.find_child("CrownSkin", true, false)
	_put(player, patch.global_position + Vector3.UP)
	await _frames(60)
	var firm: bool = player.is_on_floor() and absf(player.global_position.y - patch.global_position.y) < 0.3
	load("res://scripts/levels/level_events.gd").fire(tree, "crown_won")
	var back: bool = await _until(in_mode.bind(18), 500)
	_check("the Crown: the skin in its road holds you until the last fight is won, then it tears and you're back in the Pit", firm and back, [firm, back])
	Trip.fight_left = -1
	Trip.out_of = ""
	await _mode_back(10)


## Every kind of enemy has its stats in the Lab (its health first among them) even where there's none
## of it; a new health counts at once on the living ones, the share they have left kept.
func _enemy_stats_checks() -> void:
	var lab = root.get_node("Lab")
	var here := {}
	for f in load("res://scripts/enemies/fighter/fighters.gd").all():   # (by path: naming it would need the autoloads before they exist)
		if f.def != null:
			here[f.def.title] = true
	var absent: Array = ["Headsman", "Knock", "Undertaker", "Choir", "Deepmouth", "Witness"].filter(func(t: String) -> bool: return not here.has(t))
	var listed: bool = not absent.is_empty() and absent.all(func(t: String) -> bool: return lab.has_section(t + ": stats"))
	var named: bool = lab.knob_doc("Headsman: stats", "max_health") != ""
	var floor_box = _test_box(Vector3(300, -0.5, 300), Vector3(10, 1, 10))
	var f = _spawn_fighter(Vector3(300, 0.1, 300), {}, "res://scenes/enemies/undertaker.tscn")
	await _frames(3)
	f.health.health = f.health.max_health * 0.5
	lab.set_value("Undertaker: stats", "max_health", 20.0)
	await _frames(2)
	var grown: Array = [f.health.max_health, f.health.health]
	lab.set_value("Undertaker: stats", "max_health", null)
	await _frames(2)
	var back: Array = [f.health.max_health, f.health.health]
	f.queue_free()
	floor_box.queue_free()
	await _frames(2)
	_check("enemy stats: every kind is in the Lab even with none here (Headsman, Knock...: its Health); a new Health counts at once on the living, half stays half",
		listed and named and is_equal_approx(grown[0], 20.0) and is_equal_approx(grown[1], 10.0) and is_equal_approx(back[0], 10.0) and is_equal_approx(back[1], 5.0),
		[absent, listed, named, grown, back])
