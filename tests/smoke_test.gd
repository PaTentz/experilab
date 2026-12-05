extends SceneTree
## Fast headless smoke test. Run via:  bash tests/run_smoke.sh
## Runs with --fixed-fps 60 and no frame cap, so simulated time is realistic
## (10 shots/s, 2 s casing life, respawn timers) but finishes in a few real seconds.
## Untyped on purpose: typed refs to game classes would compile before autoloads exist in -s mode.

var _fails := 0


func _check(label: String, ok: bool, detail: Variant = "") -> void:
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", label, str(detail)])
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _initialize() -> void:
	Engine.max_fps = 0
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(20)

	var player = main.get_node("Player")
	# Turrets would shoot the player during movement checks; they get their own test.
	for t in get_nodes_in_group("turrets"):
		t.active = false
	var hud = main.get_node("UI/Hud")
	_check("input map", InputMap.has_action("fire") and InputMap.has_action("dash"))
	_check("fx autoload", root.get_node_or_null("Fx") != null)
	_check("player on floor", player.is_on_floor())
	_check("wiring", player.gun.player == player and player.gun.stats != null and player.camera.player == player)

	# Run + dash: FOV must stay smooth and capped
	Input.action_press("move_forward")
	await _frames(30)
	_check("run speed", absf(player.get_horizontal_speed() - player.run_speed) < 0.5, player.get_horizontal_speed())
	Input.action_press("dash")
	var max_fov := 0.0
	for i in 30:
		await process_frame
		if i == 1:
			Input.action_release("dash")
		max_fov = maxf(max_fov, player.camera.fov)
	Input.action_release("move_forward")
	_check("dash fov capped", max_fov <= player.camera.max_fov and max_fov > player.camera.base_fov, max_fov)

	# Dev Lab: tabs built from exports, set/reset applies live, no file I/O in tests
	var lab = root.get_node("Lab")
	_check("lab bound", lab._sections.has("Player") and lab._sections.has("FX") and lab._sections.has("Targets"), lab._section_order)
	_check("lab has rows", lab._rows.has("Player/run_speed") and lab._rows.has("Weapon/damage"), lab._rows.size())
	lab.set_value("Weapon", "damage", 50.0)
	_check("lab set applies", player.gun.stats.damage == 50.0 and lab._overrides["Weapon"]["damage"] == 50.0)
	lab.reset_all()
	_check("lab reset", player.gun.stats.damage == 22.0 and lab._overrides.is_empty(), lab._overrides)
	lab._set_open(true)
	_check("lab pauses", paused)
	lab._set_open(false)
	_check("lab unpauses", not paused)

	# Console commands route through the Lab; debug overlays draw without errors
	var con = root.get_node_or_null("LimboConsole")
	_check("console loaded", con != null and con.has_command("set") and con.has_command("viz"))
	con.execute_command("set weapon damage 40", true)
	_check("console set", player.gun.stats.damage == 40.0, player.gun.stats.damage)
	con.execute_command("sprint on", true)
	_check("console sprint", player.sprint_mode)
	con.execute_command("viz all on", true)
	_check("console viz", lab.viz.show_shots and lab.viz.show_hitboxes)
	for i in 5:
		player.gun.shoot()
		await physics_frame
	await _frames(10)
	con.execute_command("viz all off", true)
	con.execute_command("reset", true)
	_check("console reset", player.gun.stats.damage == 22.0 and not player.sprint_mode and lab._overrides.is_empty(), lab._overrides)

	# Mantle: jump at a 2.2 m block (too high to jump onto) on a private test pad, end up standing on it
	var pad := _test_box(Vector3(200, -0.5, 0), Vector3(20, 1, 20))
	var block := _test_box(Vector3(200, 1.1, -4), Vector3(4, 2.2, 4))
	await physics_frame
	player.global_position = Vector3(200, 0.05, 0)
	player.rotation.y = 0.0
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _frames(5)
	Input.action_press("move_forward")
	Input.action_press("jump")
	await _frames(3)
	Input.action_release("jump")
	var did_mantle := false
	for i in 70:
		await physics_frame
		did_mantle = did_mantle or player.mantling
		if did_mantle and not player.mantling:
			break
	Input.action_release("move_forward")
	player.velocity = Vector3.ZERO
	await _frames(5)
	_check("mantle onto ledge", did_mantle and player.global_position.y > 2.15 and player.is_on_floor(), player.global_position)
	# Slam: dive from 6 m next to a target, hold slide -> damage + fast slide out
	var dummy = load("res://scenes/enemies/target.tscn").instantiate()
	root.add_child(dummy)
	dummy.global_position = Vector3(202, 0, 6)
	player.global_position = Vector3(200, 6, 6)
	player.velocity = Vector3(0, 0, -6)
	player.reset_physics_interpolation()
	await _frames(2)
	Input.action_press("slide")
	await _frames(2)
	_check("slam starts", player.slamming)
	var slam_fall := [0.0]
	player.slammed.connect(func(f): slam_fall[0] = f, CONNECT_ONE_SHOT)
	for i in 40:
		await physics_frame
		if player.is_on_floor():
			break
	await _frames(2)
	_check("slam lands hard", slam_fall[0] > 30.0, slam_fall[0])
	_check("slam damages nearby", dummy.health.health < dummy.health.max_health, dummy.health.health)
	_check("slam -> slide", player.sliding and player.get_horizontal_speed() > 12.0, player.get_horizontal_speed())
	Input.action_release("slide")
	dummy.queue_free()

	pad.queue_free()
	block.queue_free()
	player.respawn()
	await _frames(10)

	# Turret: winds up, fires a projectile that hurts and knocks back the player
	var turret = get_nodes_in_group("turrets")[0]
	turret.fire_interval = 0.3
	turret.windup = 0.1
	turret._timer = 0.2
	turret.active = true
	player.global_position = turret.global_position + Vector3(0, 0, 8)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	var hp_before: float = player.health
	var saw_projectile := false
	for i in 60:
		await physics_frame
		saw_projectile = saw_projectile or get_nodes_in_group("projectiles").size() > 0
		if player.health < hp_before:
			break
	turret.active = false
	_check("turret fires", saw_projectile)
	_check("projectile hurts player", player.health < hp_before, player.health)
	await _frames(30)
	for p in get_nodes_in_group("projectiles"):
		p.queue_free()
	player.respawn()
	await _frames(5)

	# Melee: punch a target in reach; parry a projectile into a target down range
	var near = load("res://scenes/enemies/target.tscn").instantiate()
	var far = load("res://scenes/enemies/target.tscn").instantiate()
	pad = _test_box(Vector3(200, -0.5, 0), Vector3(20, 1, 40))
	root.add_child(near)
	root.add_child(far)
	near.global_position = Vector3(200, 0, -1.6)
	far.global_position = Vector3(200, 0, -14)
	player.global_position = Vector3(200, 0.05, 0)
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _frames(5)
	player.melee.punch()
	await _frames(2)
	await _hitstop_over()
	_check("punch hits", near.health.health < near.health.max_health, near.health.health)
	near.global_position = Vector3(230, 0, 0)   # out of the way
	await _frames(30)
	var proj = Projectile.new()
	proj.velocity = Vector3(0, 0, 14)
	proj.damage = 12.0
	root.add_child(proj)
	proj.global_position = Vector3(200, 1.6, -7)
	var parries := [0]
	player.melee.parried.connect(func(c): parries[0] += c, CONNECT_ONE_SHOT)
	for i in 60:
		await physics_frame
		if proj.global_position.distance_to(player.camera.global_position) < 2.5:
			player.melee.punch()
			break
	_check("parry", parries[0] == 1 and proj.is_parried, parries[0])
	await _hitstop_over()
	for i in 60:
		await physics_frame
		if far.health.health < far.health.max_health:
			break
	_check("parried shot hits target", far.health.health < far.health.max_health, far.health.health)
	near.queue_free()
	far.queue_free()
	pad.queue_free()
	player.respawn()
	await _frames(5)

	# ADS (off by default): aiming zooms, steadies and slows you
	_check("ads off by default", not player.gun.stats.ads_enabled)
	Input.action_press("aim")
	await _frames(15)
	_check("no ads when disabled", player.gun.aim_amount == 0.0)
	lab.set_value("Weapon", "ads_enabled", true)
	Input.action_press("move_forward")
	await _frames(40)
	_check("ads raises", player.gun.aim_amount == 1.0 and player.camera.fov < player.camera.base_fov * 0.8, player.camera.fov)
	_check("ads slows", absf(player.get_horizontal_speed() - player.run_speed * player.gun.stats.ads_move_mult) < 0.5, player.get_horizontal_speed())
	Input.action_release("aim")
	Input.action_release("move_forward")
	await _frames(20)
	_check("ads lowers", player.gun.aim_amount == 0.0)
	lab.reset_all()
	player.respawn()
	await _frames(5)

	# Magazine + active reload
	var gun = player.gun
	gun.ammo = gun.stats.magazine_size
	var fired_shots := 0
	for i in 400:
		if gun.try_fire():
			fired_shots += 1
		if gun.reloading:
			break
		await physics_frame
	_check("magazine empties then auto-reloads", fired_shots == gun.stats.magazine_size and gun.reloading, fired_shots)
	while gun.reload_progress < gun.stats.perfect_start + gun.stats.perfect_width * 0.5:
		await physics_frame
	gun.press_reload()
	_check("perfect reload", not gun.reloading and gun.ammo == gun.stats.magazine_size and gun.perfect_buff > 0.0)
	gun.shoot()
	gun.start_reload()
	await physics_frame
	gun.press_reload()
	_check("missed timing jams", gun.reload_jammed)
	var frames := 0
	while gun.reloading and frames < 600:
		await physics_frame
		frames += 1
	_check("jammed reload is slower", gun.ammo == gun.stats.magazine_size and frames / 60.0 > gun.stats.reload_time * 1.3, frames / 60.0)
	lab.set_value("Weapon", "magazine_enabled", false)
	gun.shoot()
	await physics_frame
	_check("magazine off = infinite", gun.ammo == gun.stats.magazine_size and not gun.reloading)
	lab.reset_all()
	gun.perfect_buff = 0.0

	# Sprint mode: walk by default, sprint to run_speed, no shooting while sprinting
	player.respawn()
	await _frames(10)
	lab.set_value("Player", "sprint_mode", true)
	Input.action_press("move_forward")
	await _frames(25)
	_check("sprint mode walks", absf(player.get_horizontal_speed() - player.walk_speed) < 0.5, player.get_horizontal_speed())
	Input.action_press("sprint")
	await _frames(25)
	_check("sprint runs", player.sprinting and absf(player.get_horizontal_speed() - player.run_speed) < 0.5, player.get_horizontal_speed())
	_check("no fire while sprinting", not player.can_fire())
	Input.action_release("sprint")
	await _frames(20)
	_check("fire after sprint", player.can_fire())
	Input.action_release("move_forward")
	lab.reset_all()
	await _frames(30)

	# Realistic combat: 10 shots/s for 5 s (casings expire mid-run), a kill every 0.5 s
	var base_nodes: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	var kills_before: int = hud._kills
	var targets := get_nodes_in_group("targets")
	for i in 300:
		if i % 6 == 0:
			player.gun.shoot()
		if i % 30 == 0:
			var t = targets[(i / 30) % targets.size()]
			var r = t.take_hit(500.0, t.global_position + Vector3(0, 1.8, 0))
			if r.killed:
				player.gun.hit_confirmed.emit(r)
		await physics_frame
	_check("hud counted kills", hud._kills - kills_before == 10, hud._kills - kills_before)
	var fx = root.get_node("Fx")
	_check("casings capped", fx._casings.size() <= fx.MAX_CASINGS, fx._casings.size())

	# Cleanup: wait on the same (process) clock effects use. Longest-lived effect
	# is a bullet hole (5.4 s), so 6 s after the last shot everything must be gone.
	await create_timer(6.0).timeout
	var after: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	_check("no node leaks", after <= base_nodes, "%d -> %d (fx children: %d)" % [base_nodes, after, fx.world().get_child_count()])
	_check("time scale restored", Engine.time_scale == 1.0)

	print("SMOKE PASS" if _fails == 0 else "SMOKE FAIL (%d)" % _fails)
	quit(0 if _fails == 0 else 1)


## Static box on the world layer, for mechanic tests away from the arena.
func _test_box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	root.add_child(body)
	body.global_position = pos
	return body


## Hit-stop runs on real time; uncapped headless frames would all land inside it.
func _hitstop_over() -> void:
	while Engine.time_scale < 1.0:
		await process_frame
