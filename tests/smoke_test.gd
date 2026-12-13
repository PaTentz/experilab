extends "res://tests/smoke/surfaces.gd"
## Fast headless smoke test. Run via:  bash tests/run_smoke.sh
## Runs with --fixed-fps 60 and no frame cap, so simulated time is realistic
## (10 shots/s, 2 s casing life, respawn timers) but finishes in a few real seconds.
## Untyped on purpose: naming a game class here compiles it before the autoloads exist (-s mode),
## and any class that uses an autoload by name (Fx, Lab...) then fails. Load those by path at runtime.

func _initialize() -> void:
	Engine.max_fps = 0
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main.get_node("Run").enabled = false   # sandbox; the run loop gets its own checks at the end
	await _frames(20)

	var player = main.get_node("Player")
	# Turrets would shoot the player during movement checks; they get their own test.
	for t in get_nodes_in_group("turrets"):
		t.active = false
	var hud = main.get_node("UI/Hud")
	_check("setup: player on the floor, wired up", player.is_on_floor() and player.gun.player == player and player.gun.stats != null and player.camera.player == player)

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

	# A long frame (loading hitch) right after a landing mustn't fling the camera.
	player.camera.land_dip = 0.0
	player.camera.set("_dip_vel", 6.0)
	player.camera._process(0.4)
	var dip_after: float = player.camera.land_dip
	_check("camera: long frame keeps the landing dip sane", absf(dip_after) < 0.5, dip_after)
	player.camera.land_dip = 0.0
	player.camera.set("_dip_vel", 0.0)

	# Dev Lab: tabs built from exports, set/reset applies live, no file I/O in tests
	var lab = root.get_node("Lab")
	_check("lab: a scene load with the Lab closed builds no panel (fast loads)", lab._tabs_dirty, lab._rows.size())
	lab._ensure_tabs(true)   # build every tab, as opening each one would
	_check("lab has rows", lab._rows.has("Player/run_speed") and lab._rows.has("Assault rifle/damage"), lab._rows.size())
	# Groups start folded; one you open stays open when the tabs are rebuilt (scene reload).
	var gbox = lab._fold_boxes.get("Grapple/Swing")
	var folded_default: bool = gbox != null and not gbox.visible and lab._fold_headers["Grapple/Swing"].text.begins_with("▸")
	lab.set_folded("Grapple", "Swing", false)
	var shown: bool = gbox.visible
	lab._tabs_dirty = true
	lab._ensure_tabs(true)
	var kept: bool = lab._fold_boxes["Grapple/Swing"].visible and lab._rows.has("Grapple/swing_mode")
	lab.set_folded("Grapple", "Swing", true)
	_check("lab: groups start folded, open on click, stay open on rebuild", folded_default and shown and kept \
		and not lab._fold_boxes["Grapple/Swing"].visible, [folded_default, shown, kept])
	lab.set_value("Assault rifle", "damage", 50.0)
	_check("lab set applies", player.gun.stats.damage == 50.0 and lab._overrides["Assault rifle"]["damage"] == 50.0)
	lab.reset_all()
	_check("lab reset", player.gun.stats.damage == 10.0 and lab._overrides.is_empty(), lab._overrides)
	lab._set_open(true)
	_check("lab pauses", paused)
	lab._set_open(false)
	_check("lab unpauses", not paused)

	# Console commands route through the Lab; debug overlays draw without errors
	var con = root.get_node_or_null("LimboConsole")
	con.execute_command("set assault_rifle damage 40", true)
	_check("console set", player.gun.stats.damage == 40.0, player.gun.stats.damage)
	con.execute_command("set weapon damage 30", true)   # (the old section name still finds it)
	_check("console set: an old section name finds the renamed one", player.gun.stats.damage == 30.0, player.gun.stats.damage)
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
	_check("console reset", player.gun.stats.damage == 10.0 and not player.sprint_mode and lab._overrides.is_empty(), lab._overrides)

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
	Input.action_press("jump")   # held, like a player reaching for a ledge
	var did_mantle := false
	var nod := 0.0
	var lift := 0.0
	var tuck := 0.0
	var mantle_sounds := [0]
	var count_mantle := func() -> void: mantle_sounds[0] += 1
	player.mantled.connect(count_mantle)
	for i in 70:
		await physics_frame
		if i == 25:
			Input.action_release("jump")
		did_mantle = did_mantle or player.mantle.active()
		nod = minf(nod, player.camera.mantle_pitch)
		lift = maxf(lift, player.camera.mantle_pitch)
		tuck = maxf(tuck, player.gun.view.mantle_pose)
		if did_mantle and not player.mantle.active():
			break
	player.mantled.disconnect(count_mantle)
	Input.action_release("move_forward")
	player.velocity = Vector3.ZERO
	await _frames(5)
	_check("mantle onto ledge", did_mantle and player.global_position.y > 2.15 and player.is_on_floor(), player.global_position)
	await _frames(15)
	_check("mantle feel: view nods down then up, gun tucks away, all settle back after",
		nod < -0.03 and lift > 0.005 and tuck > 0.5 and mantle_sounds[0] == 1 and absf(player.camera.mantle_pitch) < 0.005 and player.gun.view.mantle_pose < 0.05,
		[nod, lift, tuck, mantle_sounds[0], player.camera.mantle_pitch, player.gun.view.mantle_pose])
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
	_check("slam starts", player.slam.active())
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
	var proj = load("res://scripts/enemies/projectile.gd").new()   # loaded, not named (see top)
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
	_check("parry", parries[0] == 1 and proj.is_parried and proj.parried_by == player, [parries[0], proj.parried_by])
	var players = load("res://scripts/player/players.gd")   # loaded, not named (see top)
	_check("players: the one player is the local one, the nearest from anywhere, and the only one in all()", players.local() == player \
		and players.nearest(Vector3(999, 0, -999)) == player and players.all() == [player])
	await _hitstop_over()
	var marked := [0]
	var on_mark := func(_r) -> void: marked[0] += 1
	player.hit_confirmed.connect(on_mark)
	for i in 60:
		await physics_frame
		if far.health.health < far.health.max_health:
			break
	player.hit_confirmed.disconnect(on_mark)
	_check("parried shot hits target, and the hit marker is the parrier's", far.health.health < far.health.max_health and marked[0] >= 1, [far.health.health, marked[0]])
	# An enemy shot flying at you hits you (every player is checked now, not just "the" player).
	player.respawn()
	await _frames(3)
	var hp_shot: float = player.health
	var incoming = load("res://scripts/enemies/projectile.gd").new()
	incoming.velocity = Vector3(0, 0, 20)
	incoming.damage = 7.0
	incoming.label = "test shot"
	root.add_child(incoming)
	incoming.global_position = player.global_position + Vector3(0, 1.0, -6)
	await _frames(30)
	await _hitstop_over()
	_check("an enemy shot that reaches you hurts you (and says what it was)", player.health < hp_shot and player.last_hurt_source == "test shot", [hp_shot, player.health, player.last_hurt_source])
	# SHRIKE's flare bursting next to you hurts you.
	player.respawn()
	await _frames(3)
	var hp_flare: float = player.health
	var flare = load("res://scripts/enemies/shrike_flare.gd").new()
	root.add_child(flare)
	flare.global_position = player.global_position + Vector3(1.0, 0, 0)
	flare._burst()
	await _frames(2)
	_check("a flare bursting beside you hurts you", player.health < hp_flare and player.last_hurt_source == "shrike flare", [hp_flare, player.health, player.last_hurt_source])
	flare.queue_free()
	near.queue_free()
	far.queue_free()
	pad.queue_free()
	player.respawn()
	await _frames(5)

	# ADS (on by default, the Lab can turn it off): aiming zooms, steadies and slows you
	_check("ads on by default", player.gun.stats.ads_enabled)
	lab.set_value("Assault rifle", "ads_enabled", false)
	Input.action_press("aim")
	await _frames(15)
	_check("no ads when disabled", player.gun.aim_amount == 0.0)
	lab.set_value("Assault rifle", "ads_enabled", null)
	Input.action_press("move_forward")
	await _frames(40)
	_check("ads raises", player.gun.aim_amount == 1.0 and player.camera.fov < player.camera.base_fov * 0.8, player.camera.fov)
	_check("ads slows", absf(player.get_horizontal_speed() - player.run_speed * player.gun.stats.ads_move_mult) < 0.5, player.get_horizontal_speed())
	# Aimed mouse: zoom-matched, so the picture moves at hip speed x the Settings slider (0.85 = a bit slower).
	var aimed_half := deg_to_rad(player.camera.fov) * 0.5
	var hip_half: float = aimed_half / player.gun.stats.ads_zoom
	var screen_speed: float = player.look_scale() * tan(hip_half) / tan(aimed_half)
	_check("ads mouse: on-screen speed = hip speed x aim sensitivity", is_equal_approx(screen_speed, 0.85) and player.ads_sensitivity == 0.85, [screen_speed, player.look_scale()])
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
	# Reload ring round the crosshair (default: ring + bar); ring only draws without the bar.
	lab.set_value("HUD", "reload_style", 1)
	gun.shoot()
	gun.start_reload()
	for i in 4:
		get_first_node_in_group("hud").queue_redraw()
		await process_frame
	_check("hud: reload ring style (ring only)", get_first_node_in_group("hud").reload_style == 1 and gun.reloading)
	lab.set_value("HUD", "reload_style", null)
	while gun.reloading:
		await physics_frame
	lab.set_value("Assault rifle", "magazine_enabled", false)
	gun.shoot()
	await physics_frame
	_check("magazine off = infinite", gun.ammo == gun.stats.magazine_size and not gun.reloading)
	lab.reset_all()
	gun.perfect_buff = 0.0

	# Stance spread: still = base, running opens it, crouching tightens it, jumping opens it;
	# the crosshair is drawn from the same number.
	await _frames(40)
	var s_still: float = gun.current_spread()
	Input.action_press("move_forward")
	await _frames(40)
	var s_run: float = gun.current_spread()
	Input.action_release("move_forward")
	await _frames(60)
	var s_back: float = gun.current_spread()
	Input.action_press("slide")
	await _frames(40)
	var s_crouch: float = gun.current_spread()
	var r_crouch: float = get_first_node_in_group("hud").spread_radius()   # rifle crouched still: under a pixel, cross fully closed
	var crouched: bool = player.crouching
	Input.action_release("slide")
	await _frames(30)
	player.velocity.y = 9.0
	await _frames(12)
	var s_air: float = gun.current_spread()
	var hud_s = get_first_node_in_group("hud")
	var px_match: bool = is_equal_approx(hud_s.spread_radius(), gun.current_spread() / tan(deg_to_rad(player.camera.fov) * 0.5) * hud_s.size.y * 0.5)
	_check("stance spread: run opens, stop settles back, crouch tightens, air opens; crosshair = spread",
		s_run > s_still * 3.0 and absf(s_back - s_still) < s_still * 0.2 and crouched and s_crouch < s_still * 0.8 and r_crouch < 2.0 and s_air > s_still * 2.0 and px_match,
		[s_still, s_run, s_back, s_crouch, r_crouch, crouched, s_air])
	await _frames(40)

	# Shotgun: on by default, start with the rifle; 1/2 swap with its own magazine, a cone of
	# pellets, damage falling off with distance; the Lab can turn it off (rifle only).
	var on_default: bool = gun.stats_of(1).in_loadout and gun.player.arsenal.weapon == 0
	lab.set_value("Shotgun", "in_loadout", false)
	gun.player.arsenal.switch_to(1)
	var stays_rifle: bool = on_default and gun.player.arsenal.weapon == 0 and not gun.player.arsenal.swapping
	lab.set_value("Shotgun", "in_loadout", null)
	gun.ammo = 7
	gun.player.arsenal.switch_to(1)
	var no_fire_mid_swap: bool = not gun.try_fire()
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	var on_shotgun: bool = gun.player.arsenal.weapon == 1 and gun.stats == gun.stats_of(1) and gun.ammo == gun.stats.magazine_size and not gun.player.arsenal.swapping
	var rays := [0]
	var ends: Array[Vector3] = []
	var count_ray := func(_a: Vector3, b: Vector3, _t: bool, _w: bool) -> void:
		rays[0] += 1
		ends.append(b)
	gun.shot.connect(count_ray)
	var hud_x = get_first_node_in_group("hud")
	var ring: float = hud_x.spread_radius()
	gun.shoot()
	gun.shot.disconnect(count_ray)
	# The shotgun crosshair is honest: every pellet lands on screen inside the drawn circle.
	var centre: Vector2 = hud_x.size * 0.5
	var worst := 0.0
	for e in ends:
		worst = maxf(worst, player.camera.unproject_position(e).distance_to(centre))
	var honest: bool = ring > 5.0 and worst <= ring + 1.0 and worst > ring * 0.4
	var cone: bool = rays[0] == gun.stats.pellets and gun.stats.pellets > 1
	var falls: bool = gun.falloff(3.0) == 1.0 and is_equal_approx(gun.falloff(40.0), gun.stats.falloff_min_mult)
	# Shotgun ADS (on by default, unlike the rifle): tighter cone, the circle follows.
	var hip_spread: float = gun.current_spread()
	var hip_ring: float = hud_x.spread_radius()
	Input.action_press("aim")
	await _frames(20)
	var ads_ok: bool = gun.stats.ads_enabled and gun.aim_amount == 1.0 and gun.current_spread() < hip_spread * 0.7 \
		and hud_x.spread_radius() < hip_ring and is_equal_approx(hud_x.spread_radius(), gun.current_spread() / tan(deg_to_rad(player.camera.fov) * 0.5) * hud_x.size.y * 0.5)
	Input.action_release("aim")
	await _frames(20)
	# Blast jump: a level shot doesn't move you; aimed down it launches you, twice per airtime.
	var level_still: bool = absf(player.velocity.y) < 0.5
	gun.shoot()
	await _frames(2)
	level_still = level_still and absf(player.velocity.y) < 0.5 and player.is_on_floor()
	var y0: float = player.global_position.y
	player.head.rotation.x = deg_to_rad(-85)
	await _frames(2)   # the camera follows the head next frame
	gun.shoot()
	await _frames(20)
	var rise: float = player.global_position.y - y0
	var lifted: bool = rise > 1.0 and gun.blast_jumps_left == gun.stats.blast_jumps_in_air - 1
	gun.shoot()
	await _frames(2)
	var vy2: float = player.velocity.y
	gun.shoot()   # out of air blasts: this one must not lift you
	await _frames(2)
	var capped: bool = gun.blast_jumps_left == 0 and player.velocity.y < vy2
	player.head.rotation.x = 0.0
	_check("shotgun blast jump: level shot stays put, aimed down lifts you, limited per airtime",
		level_still and lifted and capped, [level_still, rise, lifted, gun.blast_jumps_left, vy2, player.velocity.y])
	player.respawn()
	await _frames(5)
	gun.player.arsenal.switch_to(0)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	var rifle_kept: bool = gun.player.arsenal.weapon == 0 and gun.ammo == 7 and gun.stats.pellets == 1 and gun.falloff(200.0) == 1.0 and hud_x.crosshair_style() == 0
	# A quick tap fires exactly one bullet: the click (kept a moment in case the gun isn't ready)
	# is used up by the shot it fired, so letting go before the next is ready fires no second one.
	gun.reload_jammed = false
	gun.ammo = gun.stats.magazine_size
	await _frames(int(60.0 / gun.stats.fire_rate) + 2)
	var tap_ammo: int = gun.ammo
	gun._fire_buffer_t = gun.fire_buffer   # (what a click does)
	gun.try_fire()                         # (held that frame: it fires)
	for i in int(gun.fire_buffer * 60.0) + 6:   # (let go: the gun gets ready again while the click would still be kept)
		await physics_frame
		gun.tick_fire_buffer()
	_check("rifle: a quick tap fires exactly one bullet (holding fires full auto)", tap_ammo - gun.ammo == 1, tap_ammo - gun.ammo)
	gun.ammo = 7
	gun.player.arsenal.switch_to(1)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	# Each gun has its own cooldown: a shotgun blast doesn't lock the rifle you swap to, and
	# swapping back doesn't skip the shotgun's; a click just before it's ready still fires.
	gun.reload_jammed = false
	gun.ammo = gun.stats.magazine_size
	var blasted: bool = gun.try_fire()
	gun.player.arsenal.switch_to(0)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	var rifle_free: bool = gun.player.arsenal.weapon == 0 and gun.try_fire()
	gun.player.arsenal.switch_to(1)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	var still_cooling: bool = gun.player.arsenal.weapon == 1 and not gun.try_fire()
	var shells: int = gun.ammo
	gun._fire_buffer_t = gun.fire_buffer   # an early click
	var buffered := false
	for i in 30:
		await _frames(1)
		gun.tick_fire_buffer()
		if gun.ammo < shells:
			buffered = true
			break
	_check("guns: own cooldowns (swap doesn't lock or skip one), an early click still fires",
		blasted and rifle_free and still_cooling and buffered, [blasted, rifle_free, still_cooling, buffered, gun._cooldown])
	# Point blank: pellets landing close hit much harder than the same blast a step back.
	var per_pellet := []
	for dist in [3.0, 10.0]:
		var dm = load("res://scenes/enemies/target.tscn").instantiate()
		root.add_child(dm)
		var fwd: Vector3 = -player.global_basis.z
		dm.global_position = player.camera.global_position + fwd * dist + Vector3.DOWN * 1.0   # its body centred on the crosshair
		await _frames(2)
		var got := [0.0, 0]
		var on_hit := func(r) -> void:
			if r.damage > 0.0:   # not after it died; head hits counted as body hits
				got[0] += r.damage / (gun.stats.head_mult if r.crit else 1.0)   # (the gun's head bonus)
				got[1] += 1
		gun.hit_confirmed.connect(on_hit)
		for attempt in 8:   # the spread is random: a far blast can (rarely) miss with every pellet
			if got[1] == 0:
				gun._cooldown = 0.0   # (a real retry: not swallowed by the last shot's cooldown)
				gun.shoot()
		gun.hit_confirmed.disconnect(on_hit)
		per_pellet.append(got[0] / maxf(got[1], 1.0))
		dm.queue_free()
		await _hitstop_over()
	_check("shotgun point blank: close pellets hit far harder than a step back", per_pellet[1] > 0.0 and per_pellet[0] > per_pellet[1] * 1.5, per_pellet)
	# Air kick: a blast in the air shoves you back (never up).
	player.global_position += Vector3.UP * 6.0
	await _frames(2)
	var v_before: Vector3 = player.velocity
	gun.shoot()
	var kick: Vector3 = player.velocity - v_before
	var kick_back: float = kick.dot(player.global_basis.z)
	_check("shotgun air kick: a blast in the air shoves you back, never up", kick_back > gun.stats.air_kick - 0.5 and kick.y <= 0.01, kick)
	await _hitstop_over()
	player.respawn()
	await _frames(5)
	# Hot swap: put the shotgun away empty, it reloads while holstered; put the rifle away empty
	# and come straight back, its reload carries on in your hands.
	gun.ammo = 0
	gun.player.arsenal.switch_to(0)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	var bg_started: bool = gun.player.arsenal.instance(1).bg_reload > 0.0
	await _frames(int(gun.stats_of(1).reload_time * 60.0) + 10)
	var refilled: bool = gun.player.arsenal.instance(1).ammo == gun.stats_of(1).magazine_size and gun.player.arsenal.weapon == 0
	gun.ammo = 0
	gun.player.arsenal.switch_to(1)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	gun.player.arsenal.switch_to(0)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	var carried: bool = gun.player.arsenal.weapon == 0 and gun.reloading and gun.reload_progress > 0.1
	_check("hot swap: an empty gun reloads while holstered; back early, its reload carries on", bg_started and refilled and carried, [bg_started, refilled, carried, gun.reload_progress])
	gun.reloading = false
	gun.ammo = gun.stats.magazine_size
	lab.set_value("Shotgun", "in_loadout", false)
	_check("shotgun: on by default (Lab can turn it off), swaps with its own mag, pellet cone inside its crosshair circle, falloff, off = rifle back",
		stays_rifle and no_fire_mid_swap and on_shotgun and cone and falls and ads_ok and rifle_kept and honest and gun.player.arsenal.weapon == 0,
		[stays_rifle, no_fire_mid_swap, on_shotgun, rays[0], falls, ads_ok, rifle_kept, ring, worst, gun.player.arsenal.weapon])
	lab.reset_all()

	# Rail: hold to charge (the spread and the crosshair close with it), let go to fire.
	# A full charge goes through targets in a line; a weak one stops at the first.
	# (The rail is in the freezer: off by default; its Lab section brings it back for this.)
	lab.set_value("Rail", "in_loadout", true)
	player.respawn()
	var rp := _test_box(Vector3(200, -0.5, 0), Vector3(20, 1, 40))
	var r1 = load("res://scenes/enemies/target.tscn").instantiate()
	var r2 = load("res://scenes/enemies/target.tscn").instantiate()
	root.add_child(r1)
	root.add_child(r2)
	for t in [r1, r2]:
		t.health.max_health = 100000.0
		t.health.health = 100000.0
	r1.global_position = Vector3(200, 0, -6)
	r2.global_position = Vector3(200, 0, -12)
	player.global_position = Vector3(200, 0.05, 0)
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _frames(5)
	gun.player.arsenal.switch_to(2)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	var on_rail: bool = gun.player.arsenal.weapon == 2 and gun.stats == gun.stats_of(2) and hud_x.crosshair_style() == 2
	var sfx_r = root.get_node("Sfx")
	var sfx_was: bool = sfx_r.enabled
	sfx_r.enabled = true
	sfx_r._last_play.clear()
	var s0: float = gun.current_spread()
	gun.tick_charge(0.0, true)
	gun.tick_charge(gun.stats.charge_time * 0.5, true)
	var half_ok: bool = gun.charging and is_equal_approx(gun.charge, 0.5) and gun.current_spread() < s0
	gun.tick_charge(gun.stats.charge_time, true)
	var s_full: float = gun.current_spread()
	var full_ok: bool = gun.charge == 1.0 and is_equal_approx(s_full, s0 * gun.stats.charge_spread_mult) \
		and is_equal_approx(hud_x.spread_radius(), s_full / tan(deg_to_rad(player.camera.fov) * 0.5) * hud_x.size.y * 0.5)
	var h1: float = r1.health.health
	var h2: float = r2.health.health
	gun.tick_charge(0.016, false)   # let go: fires the full charge
	var d1: float = h1 - r1.health.health
	var pierced: bool = d1 > 0.0 and r2.health.health < h2 and not gun.charging and gun.charge == 0.0 and gun.ammo == gun.stats.magazine_size - 1
	# Its own sounds: hum while charging, ping when full, crack on release, and the hum cut off.
	var hum_cut := true
	for p in sfx_r._pool2d:
		hum_cut = hum_cut and not (p.playing and p.stream == sfx_r._streams.get("rail_charge"))
	var rail_sounds: bool = hum_cut and sfx_r._last_play.has("rail_charge") and sfx_r._last_play.has("rail_ready") \
		and sfx_r._last_play.has("rail") and not sfx_r._last_play.has("shot")
	gun.player.arsenal.set_weapon(1)
	sfx_r._on_fired(gun)
	gun.player.arsenal.set_weapon(2)
	rail_sounds = rail_sounds and sfx_r._last_play.has("shotgun") and sfx_r._last_play.has("pump") and not sfx_r._last_play.has("shot")
	sfx_r.enabled = sfx_was
	for i in 240:   # (ready again: a heavy head hit freezes a beat, so frames alone don't say)
		if gun._cooldown <= 0.0 and Engine.time_scale >= 1.0:
			break
		await _frames(1)
	h1 = r1.health.health
	h2 = r2.health.health
	gun.tick_charge(0.0, true)
	gun.tick_charge(gun.stats.charge_time * 0.25, true)
	gun.tick_charge(0.016, false)   # early release: weaker, stops at the first target
	var weak: bool = is_equal_approx((h1 - r1.health.health) / d1, lerpf(gun.stats.charge_min, 1.0, 0.25)) and r2.health.health == h2
	await _frames(int(60.0 / gun.stats.fire_rate) + 3)
	gun.tick_charge(0.0, true)
	gun.player.arsenal.switch_to(0)   # swapping drops the charge
	var dropped: bool = not gun.charging and gun.charge == 0.0
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	_check("rail: hold to charge (spread + crosshair close), full charge pierces, own sounds (shotgun too), early release weaker, swap drops it",
		on_rail and half_ok and full_ok and pierced and rail_sounds and weak and dropped,
		[on_rail, half_ok, full_ok, pierced, rail_sounds, d1, weak, dropped, h1 - r1.health.health, h2 - r2.health.health, lerpf(gun.stats.charge_min, 1.0, 0.25)])
	lab.set_value("Rail", "in_loadout", false)
	r1.queue_free()
	r2.queue_free()
	rp.queue_free()
	player.respawn()
	await _frames(5)
	await _sniper_checks(gun, hud_x)
	await _sniper_drop_checks(gun, hud_x)

	# Perfect dodge: a hit in the first moments of a dash misses, slows time and gives the
	# dash back (once per dash); a late hit, lava, or the switch off still hurt.
	var pd_seen := [0]
	var pd_count := func() -> void: pd_seen[0] += 1
	player.perfect_dodged.connect(pd_count)
	player.dash.charges = 2.0
	player.dash.start(Vector3.ZERO, Vector3.ZERO)
	var hp0: float = player.health
	var ch0: float = player.dash.charges
	player.take_hit(20.0, Vector3.FORWARD, "test")
	var slowed: bool = Engine.time_scale < 0.5
	player.take_hit(20.0, Vector3.FORWARD, "test")   # a second hit in the same window: no second refund
	var pd_ok: bool = player.health == hp0 and pd_seen[0] == 2 and is_equal_approx(player.dash.charges, minf(ch0 + 1.0, 2.0)) and slowed
	player.take_hit(5.0, Vector3.ZERO, "lava")
	var lava_hurts: bool = player.health < hp0
	await create_timer(1.0, true, false, true).timeout   # real seconds: the slow-mo eases out
	var back: bool = is_equal_approx(Engine.time_scale, 1.0)
	var hp1: float = player.health
	player.take_hit(5.0, Vector3.FORWARD, "test")   # long after the dash: lands
	var late_hurts: bool = player.health < hp1
	lab.set_value("Dash", "perfect_dodge", false)
	player.dash.start(Vector3.ZERO, Vector3.ZERO)
	var hp2: float = player.health
	player.take_hit(5.0, Vector3.FORWARD, "test")
	var off_hurts: bool = player.health < hp2 and pd_seen[0] == 2
	lab.reset_all()
	player.perfect_dodged.disconnect(pd_count)
	_check("perfect dodge: dash into a hit = miss + slow-mo + dash back (once); late, lava or off = hurt",
		pd_ok and lava_hurts and back and late_hurts and off_hurts, [pd_ok, pd_seen[0], player.dash.charges, slowed, lava_hurts, back, late_hurts, off_hurts])
	player.respawn()
	await _frames(5)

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
	var hidden_at_zero: bool = kills_before > 0 or not hud.kills_label.visible
	var targets := get_nodes_in_group("targets")
	for i in 300:
		if i % 6 == 0:
			player.gun.shoot()
		if i % 30 == 0:
			var t = targets[(i / 30) % targets.size()]
			var r = t.take_hit(500.0, t.global_position + Vector3(0, 1.8, 0))
			if r.killed:
				player.hit_confirmed.emit(r)   # (every hit of yours comes through here, a gun's too)
		await physics_frame
	_check("hud counted kills, counter hidden until the first (top-left: no run clock here)", hud._kills - kills_before == 10 and hidden_at_zero and hud.kills_label.visible and hud.kills_label.position.y == 18.0, [hud._kills - kills_before, hidden_at_zero, hud.kills_label.position.y])
	var hkey := InputEventKey.new()
	hkey.physical_keycode = KEY_H
	hkey.pressed = true
	var hint_start: String = hud.help_label.text
	hud._unhandled_input(hkey)
	var hint_open: String = hud.help_label.text
	hud._unhandled_input(hkey)
	_check("hud: key hints start folded, H opens and folds them", hint_start == "H  show keys" and hint_open.contains("H hide this") and hud.help_label.text == "H  show keys", [hint_start, hint_open.right(20), hud.help_label.text])
	var fx = root.get_node("Fx")
	# Damage markers: an arc toward what hit you; same side again refreshes, no direction (lava) = none.
	var inv: bool = player.invulnerable
	player.invulnerable = false
	player.rotation.y = 0.0   # facing -Z: +X is to the right
	hud._dmg_marks.clear()
	player.take_hit(5.0, Vector3(-1, 0, 0), "test right")   # pushed left = it came from the right
	player.take_hit(5.0, Vector3(-1, 0, 0.1), "test right")
	player.take_hit(5.0, Vector3.ZERO, "lava")
	var marks: Array = hud._dmg_marks.duplicate()
	_check("hud: damage marker points at the hit (right = +90°), no stacking", marks.size() == 1 \
		and absf(rad_to_deg(hud.marker_angle(marks[0]["dir"])) - 90.0) < 10.0, [marks.size(), rad_to_deg(hud.marker_angle(marks[0]["dir"])) if marks.size() > 0 else null])
	player.health = player.max_health
	player.velocity = Vector3.ZERO
	player.invulnerable = inv
	hud._dmg_marks.clear()
	_check("casings capped", fx._casings.size() <= fx.max_casings, fx._casings.size())

	# Cleanup: wait on the same (process) clock effects use. Longest-lived effect
	# is a bullet hole (5.4 s), so 6 s after the last shot everything must be gone.
	await create_timer(6.0).timeout
	var after: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	_check("no node leaks", after <= base_nodes, "%d -> %d (fx children: %d)" % [base_nodes, after, fx.world().get_child_count()])
	_check("time scale restored", Engine.time_scale == 1.0)

	if _want("ramp_walk"):
		await _ramp_walk_checks(player)
		_lap("ramp_walk")
	if _want("crawl"):
		await _crawl_checks(player)
		_lap("crawl")
	if _want("crouch"):
		await _crouch_checks(player)
		_lap("crouch")
	if _want("jump"):
		await _jump_checks(player)
		_lap("jump")
	if _want("tick"):
		await _tick_checks(player)
		_lap("tick")
	if _want("number"):
		await _number_checks()
		_lap("number")
	if _want("souls"):
		await _souls_checks(player)
		_lap("souls")
	if _want("items"):
		await _items_checks(player)
		_lap("items")
	if _want("weaponlist"):
		await _weapon_list_checks(player)
		_lap("weaponlist")
	if _want("abilities"):
		await _ability_checks(player)
		_lap("abilities")
	if _want("movetrace"):
		await _move_trace_checks(player)
		_lap("movetrace")
	if _want("kit"):
		await _kit_checks(player)
		_lap("kit")
	if _want("hits"):
		await _hit_move_checks(player)
		_lap("hits")
	if _want("conditions"):
		await _condition_checks(player)
		_lap("conditions")
	if _want("state"):
		await _state_checks(player)
		_lap("state")
	if _want("framework"):
		await _framework_checks(player)
		_lap("framework")
	if _want("jobs"):
		await _jobs_checks(player)
		_lap("jobs")
	if _want("carrying"):
		await _carrying_checks(player)
		_lap("carrying")
	if _want("holder"):
		await _holder_checks(player)
		await _own_numbers_checks(player)
		await _weapon_event_checks(player)
		await _aim_answer_checks(player)
		await _action_checks(player)
		await _range_checks(player)
		await _launcher_checks(player)
		await _swung_checks(player)
		await _step8_checks(player)
		_lap("holder")
	if _want("ammo"):
		await _ammo_checks(player)
		_lap("ammo")
	if _want("foes"):
		await _foe_list_checks(player)
		_lap("foes")
	if _want("names"):
		_name_lookup_checks()
		_lap("names")
	if _want("grapple"):
		await _grapple_checks(player)
		_lap("grapple")
	if _want("hookaim"):
		await _hook_aim_checks(player)
		_lap("hookaim")
	if _want("pad"):
		await _pad_checks(player)
		_lap("pad")
	if _want("sword"):
		await _sword_checks(player)
		_lap("sword")
	if _want("modes"):
		_modes_checks(main)
		_lap("modes")
	if _want("boss"):
		await _boss_checks(main, player)
		_lap("boss")
	var tel = root.get_node("Telemetry")
	tel.dir = "user://test_runs"
	tel.enabled = true
	if _want("run") or _want("telemetry"):   # (the telemetry checks read what this run recorded)
		await _run_checks(main, player)
		_lap("run")
	if _want("telemetry"):
		await _telemetry_checks(tel)
		_lap("telemetry")
	if _want("spindl"):
		await _spindl_checks()
		_lap("spindl")
	if _want("molto"):
		await _molto_checks()
		_lap("molto")
	if _want("gloop"):
		await _gloop_checks()
		_lap("gloop")
	if _want("duelist"):
		await _duelist_checks()
		_lap("duelist")
	if _want("dromo"):
		await _dromo_checks()
		_lap("dromo")
	if _want("murmur"):
		await _murmur_checks()
		_lap("murmur")
	if _want("argosy"):
		await _argosy_checks()
		_lap("argosy")
	if _want("shrike"):
		await _shrike_checks()
		_lap("shrike")
	if _want("foetrials"):
		await _foe_trial_checks()
		_lap("foetrials")
	if _want("vertigo"):
		await _vertigo_checks()
		_lap("vertigo")
	if _want("sky"):
		await _sky_checks()
		_lap("sky")
	if _want("consultant"):
		await _consultant_checks()
		_lap("consultant")
	if _want("park"):
		await _park_checks()
		_lap("park")
	if _want("bosslook"):
		await _boss_look_checks()
		_lap("bosslook")
	if _want("bossfriend"):
		await _boss_friend_checks()
		_lap("bossfriend")
	if _want("down"):
		await _net_down_checks()
		_lap("down")
	if _want("gaps"):
		await _friend_gap_checks()
		_lap("gaps")
	if _want("fightnet"):
		await _net_fight_checks()
		_lap("fightnet")
	if _want("npcnet"):
		await _net_npc_checks()
		_lap("npcnet")
	if _want("compile"):
		_compile_checks()
		_lap("compile")
	if _want("saves"):
		_save_file_checks()
		_lap("saves")
	if _want("net"):
		await _net_checks()
		_lap("net")
	if _want("party"):
		await _net_party_checks()
		_lap("party")
	if _want("score"):
		await _net_score_checks()
		_lap("score")
	if _want("death"):
		await _net_death_checks()
		_lap("death")
	if _want("pvpdamage"):
		await _pvp_damage_checks()
		_lap("pvpdamage")
	if _want("friendrope"):
		await _friend_rope_checks()
		_lap("friendrope")
	if _want("samelooks"):
		await _same_looks_checks()
		_lap("samelooks")
	if _want("killmoment"):
		await _kill_moment_checks()
		_lap("killmoment")
	if _want("leap"):
		await _leap_checks()
		await _stagger_checks()
		_lap("leap")
	if _want("threat"):
		await _threat_checks()
		_lap("threat")
	if _want("arena"):
		await _arena_checks()
		_lap("arena")
	if _want("parts"):
		await _level_part_checks()
		_lap("parts")
	if _want("pieces"):
		await _piece_checks()
		_lap("pieces")
	if _want("hazards"):
		await _hazard_checks()
		_lap("hazards")
	if _want("zones"):
		await _zone_checks()
		await _indoor_zone_checks()
		_lap("zones")
	if _want("liquids"):
		await _liquid_checks()
		_lap("liquids")
	if _want("surfaces"):
		await _surface_checks()
		_lap("surfaces")
	if _want("flicker"):
		await _flicker_checks()
		_lap("flicker")
	if _want("sound_lab"):
		await _sound_lab_checks()
		_lap("sound_lab")
	if _want("music"):
		_music_checks()
		_lap("music")
	if _want("look"):
		await _look_checks()
		_lap("look")
	if _want("pause"):
		await _pause_checks()
		_lap("pause")
	if _want("codex"):
		await _codex_checks()
		_lap("codex")
	if _want("stale"):
		_stale_checks()
		_lap("stale")
	if _want("perf"):
		await _perf_checks()
		_lap("perf")
	if _want("kitmode"):   # (last: it switches the scene to the kit mode)
		await _kit_mode_checks()
		_lap("kitmode")

	if _print_times:
		var names := _times.keys()
		names.sort_custom(func(a, b): return _times[a] > _times[b])
		for n in names:
			print("TIME  %6d ms  %s" % [_times[n], n])
	print("SMOKE PASS" if _fails == 0 else "SMOKE FAIL (%d)" % _fails)
	quit(0 if _fails == 0 else 1)


