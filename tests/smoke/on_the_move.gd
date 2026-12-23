extends "res://tests/helpers/fight_suite.gd"
## An enemy that attacks without stopping (MoveDef.legs, FighterLegs) and one that walks and flies (WalkFlyMover), on the moving dummy.

const DUMMY := "res://scenes/enemies/moving_dummy.tscn"
const FILES := "res://resources/enemies/moving_dummy/"
const HERE := Vector3(0, 1900, 0)
const FLOOR := HERE + Vector3(0, -0.5, 0)

var _built: Array[Node] = []


func sections() -> Array:
	return [
		section("onthemove", "An enemy attacks without stopping: it goes on, circles you, or hits you as it runs past", func() -> void: await _move_checks(_p())),
		section("walkfly", "One enemy walks and flies: it takes off, fights up there, lands; what throws it out of the air", func() -> void: await _fly_checks(_p())),
	]


func _start(player, feet: Vector3) -> void:
	Volley.clear_all(tree)
	_built.append(_test_box(HERE + Vector3(0, -1, 0), Vector3(200, 1, 200)))   # (its top: 0.5 under HERE)
	player.respawn()
	player.invulnerable = false
	_put(player, feet)
	await _frames(5)


func _over(player) -> void:
	Volley.clear_all(tree)
	for n in _built:
		if is_instance_valid(n):
			n.queue_free()
	_built.clear()
	player.respawn()
	await _frames(3)


## The moving dummy at `at`, looking at you, doing nothing by itself.
func _dummy(player, at: Vector3, def_values := {}):
	Volley.clear_all(tree)   # (the last one's shots, still on their way)
	player.health = player.max_health
	var f = _spawn_fighter(at, {"max_health": 5000.0}.merged(def_values, true), DUMMY)
	f.rng.seed = 7
	f.target = player
	f.look_at(Vector3(player.global_position.x, at.y, player.global_position.z))
	f.brain_on = false
	_built.append(f)
	await _frames(3)
	return f


## It does `id` with these settings of the move changed (a copy: the file stays as it is). False: it can't.
func _does(f, id: StringName, with := {}) -> bool:
	var m = f.move_by_id(id).duplicate()
	for setting: String in with:
		m.set(setting, with[setting])
	return f.start_move(m)


## Tick by tick until its move is over (or `cap`): what it did.
func _watch(f, player, cap := 400) -> Dictionary:
	var out := {"slowest": INF, "in_blow": INF, "shots": 0, "near": INF, "hurt_at": -1, "stops": INF, "round": 0.0, "ticks": 0, "blow_from": -1, "winds": 0, "waits": 0,
		"glint": -1, "recovers": -1, "stood": 0, "running": INF, "far_after": 0.0, "lowest": INF, "highest": -INF}
	player.health = player.max_health
	var count := func(_v) -> void: out.shots += 1
	f.shot_fired.connect(count)
	var full: float = player.health
	var was: float = atan2(f.global_position.x - player.global_position.x, f.global_position.z - player.global_position.z)
	var id: StringName = f.move.id
	while f.move != null and f.move.id == id and out.ticks < cap:
		await physics_frame
		if f.move == null:
			break
		out.ticks += 1
		var pace := Vector2(f.get_real_velocity().x, f.get_real_velocity().z).length()
		var gap := Vector2(f.global_position.x - player.global_position.x, f.global_position.z - player.global_position.z).length()
		out.near = minf(out.near, gap)
		var now: float = atan2(f.global_position.x - player.global_position.x, f.global_position.z - player.global_position.z)
		if out.ticks > 25 and f.stage != f.Stage.RECOVER:   # (it has got up to speed)
			out.slowest = minf(out.slowest, pace)
			out.round += angle_difference(was, now)
		was = now
		if f.legs.waits:
			out.waits += 1
		elif f.stage == f.Stage.TELL:
			out.winds += 1
		if f.parry_window.open and out.glint < 0:
			out.glint = out.ticks
		if f.stage == f.Stage.STRIKE:
			if out.blow_from < 0:
				out.blow_from = out.ticks
			out.in_blow = minf(out.in_blow, pace)
			out.lowest = minf(out.lowest, f.global_position.y)
		if f.stage == f.Stage.RECOVER:
			if out.recovers < 0:
				out.recovers = out.ticks
			out.stops = pace
			out.stood += 1 if pace < 1.0 else 0
			if f.legs.runs_on():
				out.running = minf(out.running, pace)
			out.far_after = gap
			out.highest = maxf(out.highest, f.global_position.y)
		if player.health < full and out.hurt_at < 0:
			out.hurt_at = out.ticks
	f.shot_fired.disconnect(count)
	return out


# ---------------------------------------------------------------- attacking on the move

func _move_checks(player) -> void:
	await _start(player, FLOOR)

	# Standing: what every attack did up to now, and still does.
	var f = await _dummy(player, FLOOR + Vector3(0, 0, -9))
	_does(f, &"shoot_round", {"legs": MoveDef.Legs.STAND})
	var still: Dictionary = await _watch(f, player)
	_check("legs: with it off it stands and shoots, as ever", still.shots == 1 and still.slowest < 0.1 and still.near > 8.5, still)

	# Round you, shooting.
	await _frames(20)
	_does(f, &"shoot_round")
	var ring: Dictionary = await _watch(f, player)
	_check("legs round you: it circles you as it winds up and shoots, at its distance, never standing; it stops to get back from it",
		ring.shots == 1 and ring.slowest > 3.0 and absf(ring.round) > 0.15 and ring.near > 6.5 and ring.stops < 1.0, ring)
	await _frames(20)
	_put(player, FLOOR)
	await _frames(2)
	_does(f, &"shoot_round", {"stops_after": false, "legs_speed": 2.0})
	var on: Dictionary = await _watch(f, player)
	_check("legs: twice the speed is twice as fast; with Stops After off it goes on through its recovery too", on.slowest > ring.slowest * 1.6 and on.stops > 6.0, [ring.slowest, on.slowest, on.stops])
	f.queue_free()

	# It goes on as between its attacks: from far it comes, and shoots on the way.
	_put(player, FLOOR)
	f = await _dummy(player, FLOOR + Vector3(0, 0, -34))
	_does(f, &"shoot_coming")
	var comes: Dictionary = await _watch(f, player)
	_check("legs goes on: from far it comes at you and shoots on the way", comes.shots == 1 and comes.slowest > 6.0 and comes.near < 28.0, comes)
	f.queue_free()

	# Past you: at you standing, from near and from far. It hits you on its way by, never slows down, ends up behind you.
	var winds := []
	for from: float in [10.0, 26.0]:
		player.health = player.max_health
		_put(player, FLOOR)
		f = await _dummy(player, FLOOR + Vector3(0, 0, -from))
		_does(f, &"run_past")
		var past: Dictionary = await _watch(f, player)
		await _frames(2)
		winds.append(past.winds)
		_check("legs past you, from %d m: it hits you as it comes by, at full speed, and ends up on your other side" % int(from),
			past.hurt_at > 0 and past.in_blow > 10.0 and past.near > 0.8 and past.near < 2.6 and f.global_position.z > player.global_position.z + 3.0 and past.ticks < 400, past)
		_check("legs past you, from %d m: the blade glints before it hits, never after" % int(from), past.glint > 0 and past.glint < past.hurt_at and past.hurt_at - past.glint <= 18, past)
		_check("legs past you, from %d m: it runs on as far as it says, and then it stands there, open" % int(from), past.stood >= 10 and past.far_after > 6.5 and past.far_after < 9.5, past)
		f.queue_free()
	_check("legs past you: from further off it runs up first, its wind-up takes as long as ever", absi(winds[0] - winds[1]) <= 6 and winds[1] > 15, winds)

	# Stops After off: it never stands.
	_put(player, FLOOR)
	f = await _dummy(player, FLOOR + Vector3(0, 0, -10))
	_does(f, &"run_past", {"stops_after": false})
	var runs: Dictionary = await _watch(f, player)
	_check("legs past you: with Stops After off it doesn't stand there, or slow down before", runs.blow_from > 0 and runs.stood == 0 and runs.running > 14.0 and runs.running < 100.0, runs)
	f.queue_free()

	await _odd_runs(player)
	await _lab_checks(player)
	_put(player, FLOOR)

	# You run across its way: it meets you where you'll be. You turn round as it winds up: it goes by where you would have been.
	for turns: bool in [false, true]:
		player.health = player.max_health
		_put(player, FLOOR + Vector3(-22, 0, 0))
		f = await _dummy(player, FLOOR + Vector3(0, 0, -20))
		var got := {"hurt": false, "turned": false}
		var way := 1.0
		_does(f, &"run_past")
		var t := 0
		while f.move != null and t < 300:
			if turns and not got.turned and not f.legs.waits and f.time_to_blow() < 0.3:
				way = -1.0
				got.turned = true
			player.velocity = Vector3(15.0 * way, player.velocity.y, 0)
			await physics_frame
			t += 1
			got.hurt = got.hurt or player.health < player.max_health
		if turns:
			_check("legs past you: turning back as it winds up makes it miss", got.turned and not got.hurt, got)
		else:
			_check("legs past you: running across its way doesn't, it aims where you'll be", got.hurt, got)
		f.queue_free()

	# Your parry stops it like any other blow.
	player.health = player.max_health
	_put(player, FLOOR)
	f = await _dummy(player, FLOOR + Vector3(0, 0, -12))
	_does(f, &"run_past")
	f.struck.connect(func(h) -> void: h.parried = true)   # (as your guard says it)
	await _until(func() -> bool: return f.was_parried, 200)
	await _frames(3)
	_check("legs past you: your parry throws it down out of its run", f.is_down() and f.move == null, [f.situation, f.is_down()])
	await _frames(45)
	_check("...and there it lies, not running on", Vector2(f.velocity.x, f.velocity.z).length() < 0.5, f.velocity)
	f.queue_free()

	# Close by it circles you as it cuts, at the distance its move says.
	player.health = player.max_health
	_put(player, FLOOR)
	f = await _dummy(player, FLOOR + Vector3(0, 0, -4))
	_does(f, &"cut_round", {"legs_speed": 1.5})
	var close: Dictionary = await _watch(f, player)
	_check("legs round you, close by: it cuts you as it goes round you", close.hurt_at > 0 and absf(close.round) > 0.3 and close.near > 1.2 and close.slowest > 2.0, close)
	f.queue_free()

	# It can't get to you: it lets go of it, and isn't picked from too far.
	_put(player, FLOOR)
	f = await _dummy(player, FLOOR + Vector3(0, 0, -25), {"walk_speed": 2.0})
	f.brain_on = true
	f.notice()
	_check("legs past you: from where it takes too long it isn't picked", f.blocked_now().has(&"run_past"), f.legs.arrives_in(f.move_by_id(&"run_past")))
	f.brain_on = false
	_does(f, &"run_past")
	var gave: Dictionary = await _watch(f, player, 500)
	_check("legs past you: it gives up when it doesn't get to you", f.move == null and gave.ticks > 200 and gave.ticks < 300 and gave.blow_from < 0, gave)
	f.queue_free()

	# A wall behind you: its run ends there.
	_put(player, FLOOR)
	_built.append(_test_box(FLOOR + Vector3(0, 2, 5), Vector3(30, 4, 1)))
	f = await _dummy(player, FLOOR + Vector3(0, 0, -12))
	_does(f, &"run_past", {"runs_on": 30.0})
	await _until(func() -> bool: return f.legs.line != Vector3.INF, 200)
	var line: Vector3 = f.legs.line
	var last := -INF
	var bumped := 0.0
	while f.move != null:
		if f.is_on_wall():
			bumped = maxf(bumped, Vector2(f.get_real_velocity().x, f.get_real_velocity().z).length())
		last = maxf(last, f.global_position.z)
		await physics_frame
	_check("legs past you: its run ends before a wall, it doesn't run into it", line != Vector3.INF and line.z < player.global_position.z + 4.5 and line.z > player.global_position.z + 1.0 and last < FLOOR.z + 4.2 and last > FLOOR.z + 2.0 and bumped == 0.0, [line, last, bumped])
	f.queue_free()
	await _over(player)


# Past you with a shot instead of a blade, and what the Lab or a condition does to it on its way.
func _odd_runs(player) -> void:
	# A shot, with you high over it: once it's fired it runs on, it doesn't stay under you.
	var weight: float = player.gravity
	player.gravity = 0.0
	_put(player, FLOOR + Vector3(0, 4, 0))
	var f = await _dummy(player, FLOOR + Vector3(0, 0, -14))
	_does(f, &"shoot_round", {"legs": MoveDef.Legs.PAST_YOU, "legs_speed": 1.6})
	var fired := {"at": 0.0, "hurry": 0.0}
	f.shot_fired.connect(func(_v) -> void: fired.at = f.global_position.z)
	while f.move != null:
		player.velocity = Vector3.ZERO
		fired.hurry = f.legs.hurry
		await physics_frame
	_check("legs past you, with a shot and you up in the air: it runs on once it has fired", fired.at < player.global_position.z + 1.0 and f.global_position.z > player.global_position.z + 5.0 and fired.hurry == 1.0, [fired, f.global_position.z - player.global_position.z])
	player.gravity = weight
	f.queue_free()

	# The Lab changes it to something else while it runs at you, and while it runs on: the move ends all the same.
	for when: String in ["at you", "on past you"]:
		_put(player, FLOOR)
		f = await _dummy(player, FLOOR + Vector3(0, 0, -20))
		_does(f, &"run_past")
		await _until(func() -> bool: return f.legs.waits if when == "at you" else f.legs.runs_on(), 200)
		var was_on: bool = f.legs.waits if when == "at you" else f.legs.runs_on()
		f.move.legs = MoveDef.Legs.STAND
		var ended: bool = await _until(func() -> bool: return f.move == null, 260)
		_check("legs past you: changed in the Lab as it runs %s, its attack still ends" % when, was_on and ended, [was_on, ended])
		f.queue_free()

	# From close by its wind-up is as long as from anywhere: its run is slower.
	_put(player, FLOOR)
	f = await _dummy(player, FLOOR + Vector3(0, 0, -5))
	_does(f, &"run_past")
	var near: Dictionary = await _watch(f, player)
	_check("legs past you, from 5 m: its wind-up isn't any shorter, and it still hits you", near.winds >= 29 and near.hurt_at > 0, near)
	f.queue_free()

	# Its animation says it strikes one spot from here on (plant): its attack ends like any other.
	_put(player, FLOOR)
	f = await _dummy(player, FLOOR + Vector3(0, 0, -14))
	_does(f, &"run_past")
	await _until(func() -> bool: return f.legs.runs_on(), 200)
	var ran: bool = f.legs.runs_on()
	f.plant()
	var done: bool = await _until(func() -> bool: return f.move == null, 120)
	_check("legs past you, then plant(): its attack still ends", ran and done, [ran, done, f.stage])
	f.queue_free()

	# What cuts a wind-up short waits until there is one.
	_put(player, FLOOR)
	f = await _dummy(player, FLOOR + Vector3(0, 0, -24))
	_does(f, &"run_past")
	await _frames(5)
	var early: bool = f.condition_interrupt()
	var still_runs: bool = f.move != null and f.legs.waits
	await _until(func() -> bool: return f.stage == f.Stage.TELL, 200)
	_check("legs past you: what cuts a wind-up doesn't as it only runs at you, and does as it winds up", not early and still_runs and f.condition_interrupt() and f.move == null, [early, still_runs])
	f.queue_free()

	# What follows an attack is only what it can do from where it is.
	f = await _dummy(player, FLOOR + Vector3(0, 0, -8))
	var after := {}
	var follows: Array[StringName] = [&"run_past", &"swoop"]
	for i in 10:
		_does(f, &"shoot_round", {"followups": follows, "followup_chance": 1.0})
		await _frames(2)
		f.chain()
		await _frames(2)
		var next: StringName = f.move.id if f.move != null else &""
		after[next] = int(after.get(next, 0)) + 1
		f.break_off()
		await _frames(1)
	_check("only from: on the ground the attack from the air never follows, the other one does each time", after == {&"run_past": 10}, after)
	f.queue_free()


# In the Lab every attack of every enemy has it, with its choices by name; where it is while it does them only one that walks and flies.
func _lab_checks(player) -> void:
	var lab = root.get_node("Lab")
	var has := {}
	for file: String in ["headsman", "moving_dummy"]:
		var f = _spawn_fighter(FLOOR + Vector3(0, 0, -12), {}, "res://scenes/enemies/%s.tscn" % file)
		_built.append(f)
		await _frames(3)
		lab._bind_scene()
		var n := {"legs": 0, "only_from": 0, "attacks": 0, "choices": ""}
		for m in f.def.moves:
			n.attacks += 1 if m.is_attack() else 0
		for sec: String in lab.section_titles():
			if not sec.begins_with(f.title):
				continue
			for info: Dictionary in lab.find_section(sec).props:
				if info["name"] == "legs":
					n.legs += 1
					n.choices = String(info["hint_string"])
				n.only_from += 1 if info["name"] == "only_from" else 0
		has[file] = n
		f.queue_free()
		await _frames(2)
	lab._bind_scene()
	_check("legs in the Lab: on every attack of an enemy, with its choices", has.headsman.attacks > 0 and has.headsman.legs == has.headsman.attacks and has.moving_dummy.legs == has.moving_dummy.attacks and has.headsman.choices.contains("Past you"), has)
	_check("only from in the Lab: on one that walks and flies, on no other", has.headsman.only_from == 0 and has.moving_dummy.only_from > has.moving_dummy.attacks, has)
	player.respawn()


# ---------------------------------------------------------------- walking and flying

func _fly_checks(player) -> void:
	await _start(player, FLOOR)
	var ground := FLOOR.y
	var f = await _dummy(player, FLOOR + Vector3(0, 0, -12))
	await _frames(10)
	_check("walkfly: it starts on the ground, a walker", f.mover.walks() and f.flies_at() == 0.0 and f.is_on_floor() and not f.mover.flying(), f.global_position.y - ground)
	_check("walkfly: what it does from the air it can't do from here", not _does(f, &"shoot_air") and not _does(f, &"land") and f.move == null)

	# It takes off.
	var heard := {"up": 0, "down": 0}
	f.took_off.connect(func() -> void: heard.up += 1)
	f.landed.connect(func() -> void: heard.down += 1)
	var began: bool = _does(f, &"take_off")
	var rose: bool = await _until(func() -> bool: return f.mover.now == WalkFlyMover.Way.RISING, 60)
	_check("walkfly: rising it picks nothing", rose and not f.mover.settled(f))
	await _until(func() -> bool: return f.mover.now == WalkFlyMover.Way.AIR and f.move == null, 200)
	var high: float = f.global_position.y - ground
	_check("walkfly: take_off() lifts it to its height, and there it stays, a flyer", began and heard.up == 1 and absf(high - f.mover.air.height) < 1.0 and f.flies_at() > 0.0 and not f.mover.walks() and not f.in_air(), [high, heard])
	await _frames(60)
	_check("walkfly: ...without coming down", absf(f.global_position.y - ground - high) < 1.0, f.global_position.y - ground)
	_check("walkfly: what it does on the ground it can't do up here", not _does(f, &"run_past") and not _does(f, &"take_off"))

	# It attacks up there without stopping, and stays up.
	_does(f, &"shoot_air")
	var shoots: Dictionary = await _watch(f, player)
	_check("walkfly: it circles you in the air as it shoots, at its height", shoots.shots == 1 and shoots.slowest > 3.0 and absf(shoots.round) > 0.1 and absf(f.global_position.y - ground - f.mover.air.height) < 2.0,
		[shoots, f.global_position.y - ground])
	player.health = player.max_health
	await _frames(40)
	_does(f, &"swoop")
	var swoop: Dictionary = await _watch(f, player)
	_check("walkfly: it swoops down past you, hits you as it does, and goes up again", swoop.hurt_at > 0 and swoop.lowest < ground + 1.5 and swoop.in_blow > 8.0 and swoop.highest > ground + 2.0, swoop)
	await _frames(60)

	# It lands.
	var lands: bool = _does(f, &"land")
	await _until(func() -> bool: return f.mover.now == WalkFlyMover.Way.GROUND and f.move == null, 200)
	await _frames(5)
	_check("walkfly: land() brings it down on its feet, a walker again", lands and heard.down == 1 and f.is_on_floor() and f.mover.walks() and absf(f.global_position.y - ground) < 0.1, [heard, f.global_position.y - ground])
	_does(f, &"run_past")
	var again: Dictionary = await _watch(f, player)
	_check("walkfly: ...and it runs past you as before", again.blow_from > 0 and absf(f.global_position.y - ground) < 0.1, again)

	# Knocked down in the air: it falls, and is on the ground from then on.
	for how: String in ["parried in the air", "knocked down as it rises"]:
		f.queue_free()
		f = await _dummy(player, FLOOR + Vector3(0, 0, -12))
		_does(f, &"take_off")
		await _until(func() -> bool: return f.mover.now == (WalkFlyMover.Way.AIR if how == "parried in the air" else WalkFlyMover.Way.RISING), 200)
		await _frames(10)
		var from: float = f.global_position.y - ground
		f.knock_down(1.3)
		await _frames(1)
		var falls: bool = f.in_air()
		await _frames(55)
		var lies: bool = f.is_down() and f.is_on_floor()
		await _frames(45)
		_check("walkfly, %s: it falls and lies there, and gets up on its feet" % how, from > 0.4 and falls and lies and f.mover.walks() and not f.is_down(), [from, falls, lies, f.mover.now])

	# Not fighting any more: it comes down by itself.
	_does(f, &"take_off")
	await _until(func() -> bool: return f.mover.now == WalkFlyMover.Way.AIR and f.move == null, 200)
	f.brain_on = true
	f.target = null
	f._go(&"idle")
	await _until(func() -> bool: return f.mover.now == WalkFlyMover.Way.GROUND, 200)
	_check("walkfly: with nobody to fight it lands", f.mover.walks() and absf(f.global_position.y - ground) < 0.2, [f.mover.now, f.global_position.y - ground])
	f.queue_free()

	await _odd_flights(player)

	# A roof right over it, nothing under it.
	f = await _dummy(player, FLOOR + Vector3(0, 0, -12))
	var roof := _test_box(f.global_position + Vector3(0, 3.4, 0), Vector3(6, 0.4, 6))
	_built.append(roof)
	await _frames(2)
	_check("walkfly: with a roof right over it, it doesn't take off", not _does(f, &"take_off"))
	roof.queue_free()
	await _frames(2)
	_does(f, &"take_off")
	await _until(func() -> bool: return f.mover.now == WalkFlyMover.Way.AIR and f.move == null, 200)
	f.global_position = HERE + Vector3(0, 6, -130)   # (past the edge of the floor)
	f.velocity = Vector3.ZERO
	await _frames(3)
	_check("walkfly: with no floor under it, it doesn't land", not _does(f, &"land") and f.mover.now == WalkFlyMover.Way.AIR)
	f.knock_down(0.6)
	await _until(func() -> bool: return not f.is_down(), 100)
	var fell: float = f.global_position.y
	await _until(func() -> bool: return f.mover.now == WalkFlyMover.Way.AIR, 60)
	await _frames(60)
	_check("walkfly: thrown down over a hole it catches itself as it comes to", f.mover.now == WalkFlyMover.Way.AIR and f.global_position.y > fell - 12.0, [fell, f.global_position.y])
	f.queue_free()

	# By itself, with you standing there: it does all of it, up and down again.
	f = await _dummy(player, FLOOR + Vector3(0, 0, -14), {"attack_speed": 1.5})
	player.invulnerable = true
	var did := {}
	f.move_started.connect(func(id: StringName) -> void: did[id] = int(did.get(id, 0)) + 1)
	f.brain_on = true
	f.notice()
	var ups := 0
	var was: bool = f.mover.flying()
	for i in 3600:
		await physics_frame
		if f.mover.flying() and not was:
			ups += 1
		was = f.mover.flying()
		if ups >= 2 and did.size() >= 7 and not was:
			break
	did.erase(&"cut_round")   # (only with you right next to it)
	_check("walkfly: left to itself it uses all it has, on the ground and in the air, and goes up and down again and again", did.size() == f.def.moves.size() - 1 and ups >= 2, [did, ups])
	player.invulnerable = false
	f.queue_free()
	await _over(player)


# Lava, a long way down, no way home on foot, pushed over a hole in the middle of an attack.
func _odd_flights(player) -> void:
	_put(player, FLOOR)
	var ground := FLOOR.y
	var f = await _dummy(player, FLOOR + Vector3(0, 0, -12))
	_does(f, &"take_off")
	await _until(func() -> bool: return f.mover.now == WalkFlyMover.Way.AIR and f.move == null, 200)

	# Lava under it (its floor is its surface).
	var lava := Liquid.new()
	lava.kind = Liquid.LAVA
	var all_of_it: Array[Rect2] = [Rect2(-15, -15, 30, 30)]
	lava.rects = all_of_it
	root.add_child(lava)
	lava.global_position = Vector3(f.global_position.x, ground + 0.2, f.global_position.z)
	_built.append(lava)
	await _frames(3)
	var over_lava: bool = Liquid.under(Vector3(f.global_position.x, ground + 0.1, f.global_position.z)) == lava
	_check("walkfly: over lava it doesn't land", over_lava and not _does(f, &"land") and f.mover.now == WalkFlyMover.Way.AIR, over_lava)
	lava.kind = Liquid.WATER
	lava.depth = 0.8
	lava.floor_body.queue_free()   # (a pond instead, that walkers wade through)
	await _frames(3)
	_check("walkfly: over a shallow pond it can land", Liquid.under(Vector3(f.global_position.x, ground + 0.1, f.global_position.z)) == lava and f.mover.can_land(f))
	lava.depth = 3.0
	_check("walkfly: over deep water it can't", not f.mover.can_land(f))
	lava.queue_free()
	await _frames(3)

	# From high up: straight down to where it looked, with its wings out all the way.
	f.global_position.y = ground + 34.0
	f.velocity = Vector3.ZERO
	await _frames(1)
	var goes: bool = _does(f, &"land")
	await _until(func() -> bool: return f.mover.now == WalkFlyMover.Way.LANDING, 60)
	var from: Vector3 = f.global_position
	f.brain_on = true
	f.notice()
	var folded := 0
	var falls := 0
	while f.mover.now == WalkFlyMover.Way.LANDING and falls < 300:
		await physics_frame
		falls += 1
		if f.move == null and f.mover.now == WalkFlyMover.Way.LANDING and f._anim.assigned_animation != &"fly":
			folded += 1
	f.brain_on = false
	var aside := Vector2(f.global_position.x - from.x, f.global_position.z - from.z).length()
	_check("walkfly: from high up it comes straight down, wings out", goes and falls > 60 and aside < 2.5 and folded <= 1 and f.mover.walks(), [falls, aside, folded])
	f.queue_free()

	# Its home is up on a roof, and it stands in the street with nobody to fight.
	_put(player, FLOOR + Vector3(0, 0, 60))
	f = await _dummy(player, FLOOR + Vector3(0, 0, -20))
	var tower := _test_box(FLOOR + Vector3(20, 4, -20), Vector3(8, 8, 8))
	_built.append(tower)
	f.home = FLOOR + Vector3(20, 8, -20)
	f.brain_on = true
	f.target = null
	f._go(&"home")
	var there: bool = await _until(func() -> bool: return f.situation == &"idle" and f.mover.walks() and f.is_on_floor(), 900)
	_check("walkfly: no way home on foot: it flies there, and lands", there and absf(f.global_position.y - f.home.y) < 0.3 and Vector2(f.global_position.x - 20.0, f.global_position.z + 20.0).length() < 3.0, [there, f.global_position - FLOOR, f.situation])
	f.queue_free()

	# Its home is in the middle of that tower, no way in at all: it tries on foot and by air, and then stays where it is.
	f = await _dummy(player, FLOOR + Vector3(0, 0, -20))
	f.home = FLOOR + Vector3(20, 0, -20)
	tower.get_child(0).shape.size = Vector3(8, 60, 8)
	f.brain_on = true
	f.target = null
	var tries := {"up": 0}
	f.took_off.connect(func() -> void: tries.up += 1)
	f._go(&"home")
	var settles: bool = await _until(func() -> bool: return f.situation == &"idle" and f.mover.walks() and f.is_on_floor(), 1500)
	await _frames(60)
	_check("walkfly: no way home at all: it tries once by air and then stays where it is", settles and tries.up == 1 and f.situation == &"idle" and f.global_position.x < 17.0, [settles, tries, f.global_position - FLOOR, f.situation])
	tower.queue_free()
	f.queue_free()

	# Over a hole in the middle of an attack from the ground: it flies, and once that attack is over it looks like it.
	_put(player, FLOOR)
	f = await _dummy(player, FLOOR + Vector3(0, 0, -12))
	_does(f, &"shoot_round")
	await _frames(5)
	f.global_position = HERE + Vector3(0, 0, -112)
	await _until(func() -> bool: return f.mover.now == WalkFlyMover.Way.AIR, 60)
	var in_it: bool = f.move != null
	await _until(func() -> bool: return f.move == null, 200)
	await _frames(3)
	_check("walkfly: thrown over a hole as it attacks, it flies, wings out", in_it and f.mover.now == WalkFlyMover.Way.AIR and f._anim.assigned_animation == &"fly", [in_it, f.mover.now, f._anim.assigned_animation])
	f.queue_free()

	# You're higher than its attacks on the ground reach: it doesn't go and hide, it has others up there.
	_put(player, FLOOR)
	f = await _dummy(player, FLOOR + Vector3(0, 0, -12))
	var own: Array[MoveDef] = []
	var only_ground: Array[MoveDef] = []
	for m: MoveDef in f.moves:
		var its: MoveDef = m.duplicate()
		its.max_rise = 0.0 if m.only_from == MoveDef.From.AIR else 1.0
		own.append(its)
		if m.only_from == MoveDef.From.GROUND:
			only_ground.append(its)
	_put(player, FLOOR + Vector3(0, 6, 0))
	f.moves = own
	var hides: bool = FighterGround.out_of_reach(f, 5.0)
	f.moves = only_ground
	var would: bool = FighterGround.out_of_reach(f, 5.0)
	_check("walkfly: you're too high for its attacks on the ground: it doesn't hide, it can fly to you", would and not hides, [would, hides])
	f.queue_free()
	_put(player, FLOOR)
