extends "res://tests/helpers/suite.gd"
## FightSuite: a suite about fighting. The same as every suite, with ways to set up an enemy, a crowd or a whole fight.

const HASP := "res://scenes/enemies/hasp.tscn"
const TWITCH := 7.5   ## its turn changes by this much from one tick to the next (degrees), the other way round: you see it jerk


## Test dummies as normal enemies (one shared copy of the dummy's file: tier normal, its moves),
## `n` of them round `at`, brain off until asked. `mover`: a Mover to put in its walker's place
## ("none": no mover node at all).
func _crowd(n: int, at: Vector3, r: float, def, mover: Variant = null) -> Array:
	var out := []
	for i in n:
		var f = load("res://scenes/enemies/test_dummy.tscn").instantiate()
		f.def = def
		f.brain_on = false
		if mover != null:
			var old: Node = f.get_node("Mover")
			f.remove_child(old)
			old.free()
			if mover is Node:
				mover.name = "Mover"
				f.add_child(mover)
		root.add_child(f)
		var a := TAU * float(i) / float(n)
		f.global_position = at + Vector3(cos(a), 0.0, sin(a)) * r
		out.append(f)
	await _frames(3)
	return out


func _crowd_free(fs: Array) -> void:
	for f in fs:
		if is_instance_valid(f):
			f.queue_free()
	await _frames(2)


## An enemy group part (scenes/level_kit/enemies/enemy_group.tscn) at `at`, not yet in the tree's physics.
func _group(at: Vector3, def, setup: Callable):
	var g = load("res://scenes/level_kit/enemies/enemy_group.tscn").instantiate()
	var e = load("res://scripts/levels/enemies/pack_entry.gd").new()
	e.fighter = load("res://scenes/enemies/test_dummy.tscn")
	e.def = def
	e.count = 3
	g.pack.append(e)
	setup.call(g)
	root.add_child(g)
	g.global_position = at
	return g


func _group_kill(g) -> void:
	for f in g.fighters:
		if is_instance_valid(f) and not f.health.is_dead:
			f.health.take_damage(99999.0, f.global_position, false)


## One on its own (its dice fixed) on the floor at `at`, you `gap` metres in front of it, looking at it.
func _beast_at(player, scene: String, at: Vector3, gap: float, def_values := {}):
	_put(player, at + Vector3(0, 0.1, gap))
	player.velocity = Vector3.ZERO
	var f = _spawn_fighter(at, def_values, scene)
	f.rng.seed = 7
	f.target = player
	f.rotation.y = PI
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _frames(3)
	return f


## A fight on the enemies' test ground: no countdown, one first, then its pack; only one of them
## attacks at a time; won when the last one is down.
func _pack_mode_checks(mode: int, who: String, pack_size: int, at_once := 1) -> void:
	await _switch_mode(mode, 20)
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var a = run.fight
	var first: int = a.all_fighters().size()
	var on: bool = run.state == run.State.FIGHT and not player.controls_locked and not a.has_boss() and a.main_fighter().def == Modes.get_mode(mode).fighter
	a.main_fighter().health.take_damage(99999.0, player.global_position, false)
	var living := func() -> Array: return a.all_fighters().filter(func(x) -> bool: return not x.health.is_dead)
	var came: bool = await _until(func() -> bool: return living.call().size() == pack_size, 500)
	var most := 0
	var attacks := 0
	var busy := {}
	for i in 900:
		await physics_frame
		var hitting: Array = []
		for x in living.call():
			var hits: bool = x.situation == &"move" and x.move != null and x.move.is_attack()
			if hits:
				hitting.append(x)
			attacks += 1 if hits and not busy.get(x, false) else 0
			busy[x] = hits
		for x in hitting:   # (ones that take turns do it with those near them, FighterDef.turns_within: two far apart may each go)
			var near: int = hitting.filter(func(o) -> bool: return x.def.take_turns <= 0 or o.global_position.distance_to(x.global_position) <= x.def.turns_within).size()
			most = maxi(most, near)
	for x in living.call():
		x.health.take_damage(99999.0, x.global_position, false)
	await _frames(5)
	_check("%s mode: on at once, one first, then %d; at most %d attack at a time (several attacks in 15 s); won when the last is down" % [who, pack_size, at_once],
		first == 1 and on and came and most >= 1 and most <= at_once and attacks >= mini(3, pack_size + 1) and a.won, [first, on, came, most, attacks, a.won])
	await _until(func() -> bool: return a.all_fighters().is_empty(), 300)
	Progress.beaten.erase(Modes.get_mode(mode).boss)
	await _mode_back(10)


## One far from everything on a floor of its own, its dice fixed, you `gap` metres in front of it.
func _hasp_at(player, at: Vector3, gap: float, def_values := {}):
	_put(player, at + Vector3(0, 0.1, gap))
	var f = _spawn_fighter(at, def_values, HASP)
	f.rng.seed = 7
	f.target = player
	f.rotation.y = PI   # (facing you)
	await _frames(3)
	return f


## Waits for its move to reach `stage` (at most `cap` frames).
func _hasp_stage(f, stage: int, cap := 120) -> bool:
	return await _until(func() -> bool: return f.stage == stage, cap)


## It does this move now and you do `doing` (called every tick, with it) until it's over: what you lost.
func _through(player, f, id: StringName, doing := Callable()) -> float:
	player.health = player.max_health
	f.force_move(id)
	for i in 240:
		if f.move == null or f.stage >= 3 or f.is_down():
			break
		if doing.is_valid():
			doing.call(f)
		await physics_frame
	return player.max_health - player.health


# One tick of running along `way` at `pace` m/s from its point `i`: the point it's going to now.
func _run_on(player, way: PackedVector3Array, i: int, pace: float) -> int:
	var to: Vector3 = way[i] - player.global_position
	to.y = 0.0
	while to.length() < 2.0:
		i = (i + 1) % way.size()
		to = way[i] - player.global_position
		to.y = 0.0
	var v := to.normalized() * pace
	player.velocity = Vector3(v.x, player.velocity.y, v.z)
	player.rotation.y = atan2(-v.x, -v.z)
	return i


## At 30 m/s, never dodging: every one of them has to get you sooner or later; and nothing slows you down.
# How often it turned one way and back again within a tenth of a second, each time fast enough to see (150 degrees a second): `turns` = degrees a tick.
func _shivers(turns: PackedFloat32Array) -> int:
	var n := 0
	var last := -100   # (when it last went over to the other side)
	var side := 0.0
	for i in turns.size():
		if absf(turns[i]) < 2.5:
			continue
		if side != 0.0 and signf(turns[i]) != side:
			if i - last <= 6:
				n += 1
			last = i
		side = signf(turns[i])
	return n


## An enemy thrown up into the air (the Launched condition, as the hammer's uppercut gives it).
func _throw_up(f, _player) -> void:
	var s = load("res://scripts/combat/strike.gd").new()
	s.builds[load("res://resources/conditions/launched.tres")] = 100.0
	_combat().strike(f, &"hit", 0.05, _combat().center(f), s)   # (a light hit: it mustn't kill a Hasp)
	if f.conditions.has_id(&"launched"):
		f.push.lift(12.0)


## You at `pos`, still, aiming `pitch` degrees up, the gun in hand full and rested.
func _second_ready(player, gun, pos: Vector3, pitch: float) -> void:
	player.velocity = Vector3.ZERO
	_put(player, pos)
	player.rotation.y = 0.0
	player.head.rotation.x = deg_to_rad(pitch)
	await _frames(3 if pos.y > 305.0 else 40)
	gun.reloading = false
	gun.ammo = gun.stats.magazine_size
	gun._cooldown = 0.0
	player.arsenal.instance(player.arsenal.weapon).second_cooldown = 0.0
