extends "res://tests/helpers/fight_suite.gd"
## The ten drawn as a comic, in the endless mode (docs/comic_enemies.md): each of them comes in in each of the hall's layouts while you run about at your own speed:
## it finds you, attacks, stays inside, and is gone when you kill it.

const ENDLESS := 33
const RUN := 15.0
const SECONDS := 9.0
const AT_MOST := 22.0   # (you never stop running, so a slow one may take a while: so long it has to attack for the first time, seconds)
const FAR := 22.0       # further than this from you (metres)...
const STANDS := 4.0     # ...none of them stays in one spot for this long (seconds)...
const SITS := ["crybaby", "scapegoat"]   # ...but the one that sits there and shoots, and the one that stays away from you


var _hall := AABB()   # (its inside, and a metre more: whoever is out of it got through a wall)


func sections() -> Array:
	return [
		section("tenendless1", "The ten in the endless hall, its first layout: each comes in, finds you, attacks, stays inside", func() -> void: await _in_layout(0)).on_main(),
		section("tenendless2", "The ten in the endless hall, its second layout: the same", func() -> void: await _in_layout(1)).on_main(),
		section("tenendless3", "The ten in the endless hall, its third layout: the same", func() -> void: await _in_layout(2)).on_main(),
	]


# Those of them that are in the endless mode's list: its entries whose body is a drawn one.
func _ten(plan) -> Array:
	return plan.enemies.filter(func(e) -> bool: return ResourceLoader.exists("res://resources/lineups/%s.tres" % e.scene.resource_path.get_file().get_basename()))


func _in_layout(which: int) -> void:
	var player = await _switch_mode(ENDLESS, 20)
	var a = get_first_node_in_group("run").fight
	a.set_physics_process(false)   # (no waves: we say who comes)
	a.layouts.change_to(which, 0.1, 0.1)
	await _until(func() -> bool: return a.layouts.is_ready(), 1200)
	var stands = a.layouts.layouts[which].instantiate()
	_hall = stands.hall.grow(1.0)
	stands.free()
	player.invulnerable = true
	var yours: float = player.run_speed
	player.run_speed = RUN
	var who := _ten(a.rules.plan)
	_check("ten in the endless mode: they are in its list", who.size() == 10, who.map(func(e) -> String: return e.scene.resource_path.get_file()))
	var all := {}
	for e in who:
		all[e.scene.resource_path.get_file().get_basename()] = await _one(player, a, e)
	var wrong := {}
	for k: String in all:
		if not all[k].wrong.is_empty():
			wrong[k] = all[k]
	_check("ten in the endless mode, %s: each comes in, finds you, attacks, stays inside, and dies" % a.layouts.title(which), wrong.is_empty(), wrong if not wrong.is_empty() else all)
	a.set_physics_process(true)
	player.run_speed = yours


func _one(player, a, e) -> Dictionary:
	var on_floor: PackedVector3Array = a.layouts.spots("ground")
	player.global_position = on_floor[0] + Vector3.UP * 0.1
	player.velocity = Vector3.ZERO
	await _frames(3)
	for i in e.how_many:   # (a pack: all of it)
		var arrival = load("res://scripts/enemies/endless/enemy_arrival.gd").start(a.SIGN, a, e.scene, a._spot_for(e, a._up()), 0.1)
		arrival.came.connect(a._on_came.bind(arrival))
		a._arrivals.append(arrival)
	await _until(func() -> bool: return a._up().size() == e.how_many, 90)
	var them: Array = a._up()
	for f in them:
		f.health.max_health = 100000.0
		f.health.health = 100000.0
	var said := {"attacks": 0, "first": -1.0, "hits": 0, "ran": 0.0, "stood": 0.0, "wrong": []}
	var now := [0.0]
	for f in them:
		f.move_started.connect(func(_id: StringName) -> void:
			said.attacks += 1
			if said.first < 0.0:
				said.first = snappedf(now[0], 0.1))
		f.struck.connect(func(_h) -> void: said.hits += 1)
	var goal := 1
	var stuck := 0
	var out := 0
	var stood := 0
	var spots: Array = them.map(func(f) -> Vector3: return f.global_position)   # (where each was last seen going)
	Input.action_press("move_forward")   # (a speed that is only set is eaten by the floor)
	for i in int(AT_MOST * 60.0):
		if i > (SECONDS + (8.0 if e.scene.resource_path.ends_with("tapeworm.tscn") else 0.0)) * 60.0 and (said.attacks > 0 or them[0].moves.is_empty()):   # (the worm creeps up on you: that takes a while)
			break
		now[0] = i / 60.0
		var way: Vector3 = on_floor[goal] - player.global_position
		way.y = 0.0
		if way.length() < 2.5 or stuck > 40:
			goal = (goal + 3) % on_floor.size()
			stuck = 0
			continue
		player.rotation.y = atan2(-way.x, -way.z)
		var before: Vector3 = player.global_position
		if i % 90 == 50 and player.is_on_floor():
			player.velocity.y = 12.0
		await physics_frame
		said.ran += player.global_position.distance_to(before)
		stuck = stuck + 1 if player.global_position.distance_to(before) < 0.08 else maxi(stuck - 1, 0)
		if not them.all(func(f) -> bool: return is_instance_valid(f)):
			break
		var ps: Array = them.map(func(f) -> Vector3: return f.global_position)
		var strays: Array = ps.filter(func(p: Vector3) -> bool: return not _hall.has_point(p - a.layouts.global_position))
		out = out + 1 if not strays.is_empty() else 0
		if out == 30:   # (half a second in one go: going through a wall and back is some's way)
			said.wrong.append("outside: %s" % strays[0])
		var goes := false
		for k in ps.size():
			if ps[k].distance_to(spots[k]) > 2.0 or ps[k].distance_to(player.global_position) < FAR or them[k].move != null:   # (a pack: the nearest of them)
				goes = true
				spots[k] = ps[k]
		stood = 0 if goes else stood + 1
		said.stood = maxf(said.stood, snappedf(stood / 60.0, 0.1))
	Input.action_release("move_forward")
	said.ran = snappedf(said.ran / (now[0] + 0.02), 0.1)
	if not them.all(func(f) -> bool: return is_instance_valid(f)):
		said.wrong.append("gone by itself")
		return said
	if said.attacks == 0 and not them[0].moves.is_empty():   # (the Scapegoat has none)
		said.wrong.append("never attacked")
	if said.stood > STANDS and not e.scene.resource_path.get_file().get_basename() in SITS:
		said.wrong.append("stands about far from you")
	for f in them:
		f.health.take_damage(9999999.0, f.global_position)
	await _frames(10)
	if not a._up().is_empty():
		said.wrong.append("still counts as alive")
	Volley.clear_all(tree, [a])
	root.get_node("Fx").clear_dead()
	await _frames(3)
	return said
