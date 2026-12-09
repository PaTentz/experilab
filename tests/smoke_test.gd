extends SceneTree
## Fast headless smoke test. Run via:  bash tests/run_smoke.sh
## Runs with --fixed-fps 60 and no frame cap, so simulated time is realistic
## (10 shots/s, 2 s casing life, respawn timers) but finishes in a few real seconds.
## Untyped on purpose: naming a game class here compiles it before the autoloads exist (-s mode),
## and any class that uses an autoload by name (Fx, Lab...) then fails. Load those by path at runtime.

var _fails := 0
## Pass `-- --only=argosy,shrike` to run just those sections (the setup checks always run), and
## `-- --times` to print how long each section took (wall clock), slowest first, at the end.
var _only: PackedStringArray = []
var _times := {}
var _lap_ms := Time.get_ticks_msec()
var _print_times := false


func _want(section: String) -> bool:
	if _only.is_empty() and not _print_times:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--only="):
				_only = a.trim_prefix("--only=").split(",")
			_print_times = _print_times or a == "--times"
	if _times.is_empty():
		_lap("setup")
	return _only.is_empty() or section in _only


func _lap(section: String) -> void:
	var now := Time.get_ticks_msec()
	_times[section] = now - _lap_ms
	_lap_ms = now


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
	_check("lab has rows", lab._rows.has("Player/run_speed") and lab._rows.has("Weapon/damage"), lab._rows.size())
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
	lab.set_value("Weapon", "ads_enabled", false)
	Input.action_press("aim")
	await _frames(15)
	_check("no ads when disabled", player.gun.aim_amount == 0.0)
	lab.set_value("Weapon", "ads_enabled", null)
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
	lab.set_value("Weapon", "magazine_enabled", false)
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
	var on_default: bool = gun.stats_of(1).in_loadout and gun.weapon == 0
	lab.set_value("Shotgun", "in_loadout", false)
	gun.switch_to(1)
	var stays_rifle: bool = on_default and gun.weapon == 0 and not gun.swapping
	lab.set_value("Shotgun", "in_loadout", null)
	gun.ammo = 7
	gun.switch_to(1)
	var no_fire_mid_swap: bool = not gun.try_fire()
	await _frames(int(gun.swap_time * 60.0) + 3)
	var on_shotgun: bool = gun.weapon == 1 and gun.stats == gun.stats_of(1) and gun.ammo == gun.stats.magazine_size and not gun.swapping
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
	gun.switch_to(0)
	await _frames(int(gun.swap_time * 60.0) + 3)
	var rifle_kept: bool = gun.weapon == 0 and gun.ammo == 7 and gun.stats.pellets == 1 and gun.falloff(200.0) == 1.0 and hud_x.crosshair_style() == 0
	gun.switch_to(1)
	await _frames(int(gun.swap_time * 60.0) + 3)
	# Each gun has its own cooldown: a shotgun blast doesn't lock the rifle you swap to, and
	# swapping back doesn't skip the shotgun's; a click just before it's ready still fires.
	gun.reload_jammed = false
	gun.ammo = gun.stats.magazine_size
	var blasted: bool = gun.try_fire()
	gun.switch_to(0)
	await _frames(int(gun.swap_time * 60.0) + 3)
	var rifle_free: bool = gun.weapon == 0 and gun.try_fire()
	gun.switch_to(1)
	await _frames(int(gun.swap_time * 60.0) + 3)
	var still_cooling: bool = gun.weapon == 1 and not gun.try_fire()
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
				got[0] += r.damage / (dm.crit_multiplier if r.crit else 1.0)
				got[1] += 1
		gun.hit_confirmed.connect(on_hit)
		for attempt in 3:   # the spread is random: a far blast can (rarely) miss with every pellet
			if got[1] == 0:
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
	gun.switch_to(0)
	await _frames(int(gun.swap_time * 60.0) + 3)
	var bg_started: bool = gun._bg_reload[1] > 0.0
	await _frames(int(gun.stats_of(1).reload_time * 60.0) + 10)
	var refilled: bool = gun._ammo_of[1] == gun.stats_of(1).magazine_size and gun.weapon == 0
	gun.ammo = 0
	gun.switch_to(1)
	await _frames(int(gun.swap_time * 60.0) + 3)
	gun.switch_to(0)
	await _frames(int(gun.swap_time * 60.0) + 3)
	var carried: bool = gun.weapon == 0 and gun.reloading and gun.reload_progress > 0.1
	_check("hot swap: an empty gun reloads while holstered; back early, its reload carries on", bg_started and refilled and carried, [bg_started, refilled, carried, gun.reload_progress])
	gun.reloading = false
	gun.ammo = gun.stats.magazine_size
	lab.set_value("Shotgun", "in_loadout", false)
	_check("shotgun: on by default (Lab can turn it off), swaps with its own mag, pellet cone inside its crosshair circle, falloff, off = rifle back",
		stays_rifle and no_fire_mid_swap and on_shotgun and cone and falls and ads_ok and rifle_kept and honest and gun.weapon == 0,
		[stays_rifle, no_fire_mid_swap, on_shotgun, rays[0], falls, ads_ok, rifle_kept, ring, worst, gun.weapon])
	lab.reset_all()

	# Rail: hold to charge (the spread and the crosshair close with it), let go to fire.
	# A full charge goes through targets in a line; a weak one stops at the first.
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
	gun.switch_to(2)
	await _frames(int(gun.swap_time * 60.0) + 3)
	var on_rail: bool = gun.weapon == 2 and gun.stats == gun.stats_of(2) and hud_x.crosshair_style() == 2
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
	gun._set_weapon(1)
	sfx_r._on_fired(gun)
	gun._set_weapon(2)
	rail_sounds = rail_sounds and sfx_r._last_play.has("shotgun") and sfx_r._last_play.has("pump") and not sfx_r._last_play.has("shot")
	sfx_r.enabled = sfx_was
	await _frames(int(60.0 / gun.stats.fire_rate) + 3)
	h1 = r1.health.health
	h2 = r2.health.health
	gun.tick_charge(0.0, true)
	gun.tick_charge(gun.stats.charge_time * 0.25, true)
	gun.tick_charge(0.016, false)   # early release: weaker, stops at the first target
	var weak: bool = is_equal_approx((h1 - r1.health.health) / d1, lerpf(gun.stats.charge_min, 1.0, 0.25)) and r2.health.health == h2
	await _frames(int(60.0 / gun.stats.fire_rate) + 3)
	gun.tick_charge(0.0, true)
	gun.switch_to(0)   # swapping drops the charge
	var dropped: bool = not gun.charging and gun.charge == 0.0
	await _frames(int(gun.swap_time * 60.0) + 3)
	_check("rail: hold to charge (spread + crosshair close), full charge pierces, own sounds (shotgun too), early release weaker, swap drops it",
		on_rail and half_ok and full_ok and pierced and rail_sounds and weak and dropped,
		[on_rail, half_ok, full_ok, pierced, rail_sounds, d1, weak, dropped])
	r1.queue_free()
	r2.queue_free()
	rp.queue_free()
	player.respawn()
	await _frames(5)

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
				player.gun.hit_confirmed.emit(r)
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
	_check("casings capped", fx._casings.size() <= fx.MAX_CASINGS, fx._casings.size())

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
	if _want("foes"):
		await _foe_list_checks(player)
		_lap("foes")
	if _want("names"):
		_name_lookup_checks()
		_lap("names")
	if _want("grapple"):
		await _grapple_checks(player)
		_lap("grapple")
	if _want("explosives"):
		await _explosive_checks(player)
		_lap("explosives")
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
	if _want("run"):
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
	if _want("leap"):
		await _leap_checks()
		_lap("leap")
	if _want("threat"):
		await _threat_checks()
		_lap("threat")
	if _want("arena"):
		await _arena_checks()
		_lap("arena")
	if _want("flicker"):
		await _flicker_checks()
		_lap("flicker")
	if _want("sound_lab"):
		_sound_lab_checks()
		_lap("sound_lab")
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

	if _print_times:
		var names := _times.keys()
		names.sort_custom(func(a, b): return _times[a] > _times[b])
		for n in names:
			print("TIME  %6d ms  %s" % [_times[n], n])
	print("SMOKE PASS" if _fails == 0 else "SMOKE FAIL (%d)" % _fails)
	quit(0 if _fails == 0 else 1)


# Variable jump: holding jump goes higher than a quick tap.
func _jump_checks(player) -> void:
	_check("variable jump off by default", not player.variable_jump)
	player.variable_jump = true
	var peaks := []
	for hold in [30, 3]:
		_put(player, Vector3(0, 1, 34))
		await _frames(35)
		var y0: float = player.global_position.y
		Input.action_press("jump")
		var peak := y0
		for i in 60:
			await physics_frame
			if i == hold:
				Input.action_release("jump")
			peak = maxf(peak, player.global_position.y)
		Input.action_release("jump")
		peaks.append(peak - y0)
	_check("held jump is full height", peaks[0] > 1.2, peaks[0])
	_check("tapped jump is short", peaks[1] < peaks[0] * 0.6 and peaks[1] > 0.3, peaks[1])
	player.variable_jump = false
	# Double jump (on by default): one more jump after a normal one, then no more till you land.
	_check("double jump on by default", player.double_jump.double_jump)
	_put(player, Vector3(0, 1, 34))
	await _frames(35)
	await _tap_jump()
	await _frames(20)
	var dj0: float = player.velocity.y
	await _tap_jump()
	var dj1: float = player.velocity.y
	await _frames(10)
	var dj2: float = player.velocity.y
	await _tap_jump()
	_check("double jump: once after a jump, then none", dj1 > dj0 + 3.0 and dj1 > player.double_jump.double_jump_velocity - 1.0 and player.velocity.y < dj2 + 0.5,
		[dj0, dj1, dj2, player.velocity.y])
	player.double_jump.double_jump = false   # the saved-jump checks below are about the saved jump alone
	# Saved jump: left the ground without jumping (here: fell off) = one jump in the air.
	_put(player, Vector3(0, 1, 34))
	await _frames(20)
	_put(player, Vector3(0, 9, 34))   # off a ledge: no jump used
	await _frames(15)                 # past coyote time
	await _tap_jump()
	var vy1: float = player.velocity.y
	await _frames(10)
	await _tap_jump()
	var vy2: float = player.velocity.y
	_check("saved jump: fell off without jumping, can jump once in the air", vy1 > player.jump_velocity - 1.0 and vy2 < vy1 - 3.0, [vy1, vy2])
	# A normal jump uses it up: no second jump.
	_put(player, Vector3(0, 1, 34))
	await _frames(35)
	await _tap_jump()
	await _frames(20)
	var vy3: float = player.velocity.y
	await _tap_jump()
	_check("saved jump: a normal jump uses it up", player.velocity.y < vy3 + 0.5, [vy3, player.velocity.y])
	player.air_jump.saved_air_jump = false
	_put(player, Vector3(0, 1, 34))
	await _frames(20)
	_put(player, Vector3(0, 9, 34))
	await _frames(15)
	var vy4: float = player.velocity.y
	await _tap_jump()
	_check("saved jump: off in the Lab = no air jump", player.velocity.y < vy4, [vy4, player.velocity.y])
	player.air_jump.saved_air_jump = true
	player.double_jump.double_jump = true
	_put(player, Vector3(0, 1, 34))
	await _frames(20)


func _tap_jump() -> void:
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")


func _put(player, pos: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func _clear(group: String) -> void:
	for n in get_nodes_in_group(group):
		n.queue_free()


# Boss 0: each attack does its job, weak spot crits, phase 2 at half, death.
func _boss_checks(main, player) -> void:
	var boss = main.get_tree().get_first_node_in_group("boss")
	var b: Vector3 = boss.global_position
	var home := b
	player.invulnerable = false

	_put(player, b + Vector3(0, 0, 14))
	boss.force_attack(&"volley")
	await _frames(50)   # 0.6 s wind-up, then the first fan
	_check("boss volley fires a fan", get_nodes_in_group("projectiles").size() >= boss.volley_shots, get_nodes_in_group("projectiles").size())
	_check("recording names the attack: bonk volley", get_nodes_in_group("projectiles").all(func(x): return x._source_label() == "bonk volley"))
	boss.force_attack(&"idle")
	_clear("projectiles")
	await _frames(2)

	# An explosive thrown at a real boss lands through the same door as the slam.
	var bh = boss.get_node("HealthComponent")
	var blast_hp: float = bh.health
	var bg = _new_grenade(player.items.get_item(&"explosive"), load("res://scripts/combat/combat.gd").center(boss) + Vector3(0, 0, 4), Vector3(0, 0, -30))
	for i in 20:
		if not is_instance_valid(bg):
			break
		await physics_frame
	_check("explosives: one thrown at the boss hits it", not is_instance_valid(bg) and bh.health < blast_hp, [blast_hp, bh.health])
	bh.health = blast_hp
	await _hitstop_over()

	# Shockwave ring: hurts on the ground, passes under you if you're above it.
	player.health = player.max_health
	var ring = load("res://scripts/enemies/shock_ring.gd").new()
	root.add_child(ring)
	ring.global_position = player.global_position + Vector3(-3, 0, 0)
	await _frames(20)
	_check("ring hurts grounded player", player.health == player.max_health - ring.damage, player.health)
	player.health = player.max_health
	var ring2 = load("res://scripts/enemies/shock_ring.gd").new()
	root.add_child(ring2)
	ring2.global_position = player.global_position + Vector3(-3, -2, 0)
	await _frames(20)
	_check("ring passes under a jumper", player.health == player.max_health, player.health)
	await _frames(30)
	player.health = player.max_health
	player.velocity.y = player.jump_velocity   # just took off: feet still low, but rising
	var ring3 = load("res://scripts/enemies/shock_ring.gd").new()
	root.add_child(ring3)
	ring3.global_position = player.global_position + Vector3(-1.2, 0, 0)
	await _frames(6)
	_check("ring spares a jump in progress", player.health == player.max_health, player.health)
	await _frames(40)   # land from the jump above: a grounded player is the one rings hit
	player.health = player.max_health
	var ring_hi = load("res://scripts/enemies/shock_ring.gd").new()   # slammed down on a tower: rolls along the tower top
	root.add_child(ring_hi)
	ring_hi.global_position = player.global_position + Vector3(-3, 4.5, 0)
	await _frames(20)
	_check("ring up on a tower spares a player below", player.health == player.max_health, player.health)
	_clear("hazards")

	# Charge: runs you over; into a wall it stuns itself. On a private pad: arena cover
	# between boss and spawn would (correctly) stop the charge.
	var pad = _test_box(Vector3(300, -0.5, 0), Vector3(60, 1, 60))
	b = Vector3(300, 0, -10)
	_put(boss, b)
	_put(player, b + Vector3(0, 0, 9))
	await _frames(2)
	boss.force_attack(&"charge")
	await _frames(90)
	_check("boss charge hits", player.health <= player.max_health - boss.charge_damage, player.health)
	_check("recording names the attack: bonk charge", player.last_hurt_source == "bonk charge", player.last_hurt_source)
	boss.force_attack(&"idle")
	_put(boss, b)
	var wall = _test_box(b + Vector3(0, 2, 8), Vector3(12, 4, 1))
	_put(player, b + Vector3(0, 0, 14))
	player.health = player.max_health
	await _frames(2)
	boss.force_attack(&"charge")
	var stunned := false
	for i in 120:
		await physics_frame
		if boss.state_name() == &"stunned":
			stunned = true
			break
	_check("charge into wall stuns", stunned, boss.state_name())
	_check("stun feedback on", boss._stars != null and boss._stars.visible and boss.stun_left() > 0.0 and boss._eye_mat.albedo_color != boss._eye_albedo)
	wall.queue_free()
	pad.queue_free()
	b = home

	# Weak spot (x4 while stunned), phase 2 at half health, death.
	var hp_before: float = boss.health.health
	var r = boss.take_hit(10.0, boss.eye.global_position)
	_check("eye crit while stunned", r.crit and is_equal_approx(r.damage, 10.0 * boss.stunned_weak_multiplier), r.damage)
	await _hitstop_over()
	boss.force_attack(&"idle")
	_check("stun feedback off after", not boss.stunned and not boss._stars.visible and boss.eye.scale == Vector3.ONE)
	_put(boss, b)
	r = boss.take_hit(10.0, boss.global_position + Vector3(0, 1.0, 1.6))
	_check("body hit no crit", not r.crit and r.damage == 10.0)
	var phased := [false]
	boss.phase_changed.connect(func(_p): phased[0] = true)
	boss.take_hit(boss.health.health - boss.max_health * 0.45, boss.global_position)
	_check("phase 2 at half", boss.phase == 2 and phased[0], boss.phase)
	var dead := [false]
	boss.defeated.connect(func(): dead[0] = true)
	boss.take_hit(99999.0, boss.global_position)
	await _hitstop_over()
	_check("boss defeated", dead[0] and boss.health.is_dead and boss.state_name() == &"dead", boss.state_name())
	var y0: float = boss.global_position.y
	await _frames(10)
	_check("dead boss stays put", is_equal_approx(boss.global_position.y, y0), boss.global_position.y)
	_check("boss took the hits", hp_before > boss.health.health)


# Run loop: countdown -> fight (practice stuff parked) -> lose on death; win on boss kill; restart.
func _run_checks(main, player) -> void:
	var run = main.get_node("Run")
	var boss = main.get_tree().get_first_node_in_group("boss")
	boss.health.revive()
	boss.phase = 1
	boss.force_attack(&"idle")
	_put(player, Vector3(0, 1, 34))
	player.health = player.max_health
	run.enabled = true
	run.countdown = 0.6
	run.start_warmup()
	_check("run warmup", run.state == 1 and not player.respawn_on_death)
	# The 3-2-1 is tension: you can only look around (no moving, jumping, shooting, swapping),
	# and the boss doesn't attack yet. GO lets you go.
	await _frames(1)
	var hold_p: Vector3 = player.global_position
	var hold_yaw: float = player.rotation.y
	var go_lands := []   # a "landing" right at GO without a fall (you were standing all along)
	var on_land := func(f: float) -> void:
		if run.state == 2 and run.time < 0.3 and f < 0.5:
			go_lands.append(f)
	player.landed.connect(on_land)
	player._was_on_floor = false   # (as a player freshly spawned into the fight: not stood anywhere yet, no fall)
	player._air_vy = 0.0
	for a: String in ["move_forward", "jump"]:   # (fire and the number keys need a captured mouse, which a headless run can't have: their parts are checked switched off instead)
		Input.action_press(a)
	await _frames(8)
	player.turn(0.3, 0.0)   # what the mouse and the stick both turn you with
	for a: String in ["move_forward", "jump"]:
		Input.action_release(a)
	var moved_h := Vector2(player.global_position.x - hold_p.x, player.global_position.z - hold_p.z).length()
	var parts_off: bool = [player.gun, player.melee, player.grapple, player.sword, player.interactor, player.items, player.items.get_item(&"explosive")].all(
		func(n: Node) -> bool: return not n.can_process())
	var held_still: bool = run.state == 1 and moved_h < 0.05 and player.global_position.y <= hold_p.y + 0.05 and parts_off \
		and not boss.active and not is_equal_approx(player.rotation.y, hold_yaw)
	_check("run countdown: you can only look around (no moving, jumping, shooting, using); the boss doesn't attack yet", held_still,
		[run.state, moved_h, player.global_position.y - hold_p.y, parts_off, boss.active, player.rotation.y - hold_yaw])
	player.rotation.y = hold_yaw
	# The 3-2-1: your shots and punches don't hurt the boss yet; after GO they do.
	var b_hp0: float = boss.health.health
	var p_was: Vector3 = player.global_position
	var b_was: Vector3 = boss.global_position
	for c in boss.get_children():   # (an earlier death check switched its hitbox off)
		if c is CollisionShape3D:
			c.disabled = false
	boss.global_position = Vector3(0, 0, 24)   # (on the floor near the start: an earlier check may leave it elsewhere)
	boss.velocity = Vector3.ZERO
	_put(player, Vector3(0, 0.05, 33))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _frames(1)
	player.gun.shoot()
	player.melee.punch()
	await _frames(3)
	var cd_safe: bool = run.state == 1 and is_equal_approx(boss.health.health, b_hp0) and not load("res://scripts/combat/combat.gd").can_hurt(boss)
	for i in 60:
		if run.state == 2:
			break
		await physics_frame
	await _frames(12)   # (the gun's fire rate)
	player.gun.shoot()
	await _frames(3)
	_check("run countdown: hits during the 3-2-1 don't hurt the boss; after GO they do", cd_safe and boss.health.health < b_hp0, [cd_safe, b_hp0, boss.health.health])
	boss.health.revive()
	_put(player, p_was)
	boss.global_position = b_was
	run.stats.reset()   # (these test shots aren't the summary's)
	run.stats.counting(true)
	await _frames(20)
	player.landed.disconnect(on_land)
	_check("run fight starts: GO lets you go (no fake landing at GO)", run.state == 2 and boss.active and not player.controls_locked \
		and player.gun.process_mode == Node.PROCESS_MODE_INHERIT and go_lands.is_empty(), [run.state, player.controls_locked, boss.active, go_lands])
	_check("practice parked", get_nodes_in_group("targets").is_empty() and get_nodes_in_group("turrets").is_empty())
	await _frames(30)
	_check("run clock ticks", run.time > 0.3, run.time)
	# The kill counter sits under the run clock (and the best time), never on top of it.
	var hud_c = main.get_node("UI/Hud")
	var ui_c = main.get_node("UI/RunUI")
	var kills_was: int = hud_c._kills
	hud_c._kills = maxi(hud_c._kills, 1)
	hud_c._update_kills()
	var best_was: float = run.best
	run.best = -1.0
	await _frames(3)
	var clock_only: float = hud_c.kills_label.position.y
	var clock_used: float = ui_c.corner_used
	run.best = 12.0
	await _frames(3)
	_check("hud: the kill counter moves under the run clock (and under the best time)", clock_used >= 22.0 and clock_only >= 18.0 + clock_used \
		and ui_c.corner_used > clock_used and hud_c.kills_label.position.y >= 18.0 + ui_c.corner_used and hud_c.kills_label.visible,
		[clock_used, clock_only, ui_c.corner_used, hud_c.kills_label.position.y])
	run.best = best_was
	hud_c._kills = kills_was
	hud_c._update_kills()
	# End-of-run summary numbers: count during the fight only.
	var hr := HitResult.new()
	hr.crit = true
	player.gun.fired.emit()
	player.gun.fired.emit()
	player.gun.hit_confirmed.emit(hr)
	player.take_hit(10.0, Vector3.FORWARD, "test poke")
	player.take_hit(9999.0, Vector3.FORWARD, "test poke")
	await _frames(2)
	player.gun.fired.emit()   # after the end: not counted
	var st = run.stats
	_check("run summary: counts shots, hits, crits, what hurt you", st.shots == 2 and st.hits == 1 and st.crits == 1
		and st.hurt_sorted()[0][0] == "test poke" and st.hurt_sorted()[0][2] == 2, [st.shots, st.hits, st.crits, st.hurt])
	var ui = main.get_node("UI/RunUI")
	for i in 120:   # taller than any screen
		st.hurt["filler %d" % i] = [1.0, 1]
	st.moves["dashes"] = 3
	# Sections start folded: only their titles, with how many rows they hide.
	var start_rows: Array = ui.summary_rows()
	var hurt_title: Array = start_rows.filter(func(r): return r[0] == "#" and r[2] == "what hurt you")
	_check("run summary: sections start folded (titles only)", start_rows.all(func(r): return r[0] == "#") and hurt_title.size() == 1 \
		and String(hurt_title[0][1]).begins_with("▸"), start_rows)
	ui.toggle_section("what hurt you")   # a click on its title
	# Opened, a long section scrolls (wheel), and stops at its end.
	var smax: float = ui.summary_scroll_max(ui._summary_top())
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	ui._input(wheel)
	var after_wheel: float = ui.summary_scroll()
	ui.scroll_summary(99999.0)
	_check("run summary: long lists scroll, and stop at the end", smax > 0.0 and after_wheel > 0.0 \
		and is_equal_approx(ui.summary_scroll(), smax) and ui.summary_rows().size() > 120, [smax, after_wheel, ui.summary_scroll()])
	ui.toggle_section("what hurt you")
	_check("death loses the run", run.state == 4 and not boss.active and player.process_mode == Node.PROCESS_MODE_DISABLED, run.state)
	_check("no stray shots after end", get_nodes_in_group("projectiles").is_empty() and get_nodes_in_group("hazards").is_empty())

	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.respawn()
	run._set_state(2)
	boss.take_hit(99999.0, boss.global_position)
	await _hitstop_over()
	_check("boss kill wins the run", run.state == 3 and run.new_best, run.state)
	var labt = root.get_node("Lab")
	labt.set_value("HUD", "kill_counter", false)
	var cosmetic_ok: bool = labt.tweaked().is_empty()
	labt.set_value("Boss", "recover_time", 9.0)
	var fight_tweak: bool = labt.tweaked() == ["Boss"]
	labt.set_value("Boss", "recover_time", null)
	labt.set_value("HUD", "kill_counter", null)
	_check("best times: looks don't count as a tweak, boss changes do", cosmetic_ok and fight_tweak and labt.tweaked().is_empty(), labt.tweaked())
	labt.set_value("HUD", "crosshair", false)   # dev switch: no crosshair at all (a look, not a fight tweak)
	var hud_x = get_first_node_in_group("hud")
	hud_x.queue_redraw()
	await process_frame
	_check("hud: crosshair switch hides it, doesn't count as a tweak", not hud_x.crosshair and labt.tweaked().is_empty(), labt.tweaked())
	labt.set_value("HUD", "crosshair", null)

	run.restart()
	await _frames(5)
	var run2 = get_first_node_in_group("run")
	_check("restart reloads into countdown", run2 != null and run2 != run and run2.state == 1
		and root.get_node("Fx").world().get_child_count() == 0, run2.state if run2 else null)

	# Scene changes fade: to black, swap, wait for smooth frames, back in.
	var tr = root.get_node("Transition")
	tr.force_fades = true
	tr.fade_out = 0.05   # short, to keep the test fast
	tr.fade_in = 0.05
	tr.max_wait = 0.2
	var swaps := [0]
	var count_swap := func() -> void: swaps[0] += 1
	tr.swapped.connect(count_swap)
	tr.reload()
	await _frames(1)
	var still_old: bool = get_first_node_in_group("run") == run2 and tr.busy()
	tr.reload()   # a second request while fading doesn't start another fade
	var started_ms := Time.get_ticks_msec()
	while tr.busy() and Time.get_ticks_msec() - started_ms < 3000:
		await process_frame
	var run_faded = get_first_node_in_group("run")
	_check("transition: old scene fades out, swaps once, fades back in", still_old and swaps[0] == 1 and not tr.busy()
		and run_faded != null and run_faded != run2 and not tr.visible, [still_old, swaps[0], tr.phase, Time.get_ticks_msec() - started_ms])
	tr.swapped.disconnect(count_swap)
	tr.force_fades = false
	tr.fade_out = 0.15
	tr.fade_in = 0.25
	tr.max_wait = 2.0
	run2 = run_faded

	# Play mode (Lab PLAY menu): arena = no boss, practice stuff stays; back to boss run.
	var lab = root.get_node("Lab")
	lab._set_open(true)   # picked from the Lab's PLAY menu: the Lab closes, the game runs (once stayed paused = frozen)
	lab.set_value("Lab", "play_mode", 1)
	await _frames(5)
	var run3 = get_first_node_in_group("run")
	_check("arena mode: no boss, targets stay", run3 != run2 and run3.mode == 1 and run3.state == 0
		and get_nodes_in_group("boss").is_empty() and not get_nodes_in_group("targets").is_empty() and lab.scene_mode == 1 and not lab.is_open and not paused)
	lab.set_value("Lab", "play_mode", null)
	await _frames(5)
	var run4 = get_first_node_in_group("run")
	_check("back to boss run", run4 != run3 and run4.mode == 0 and run4.state == 1 and get_nodes_in_group("boss").size() == 1
		and lab._overrides.is_empty(), [run4.mode, run4.state])


# SPINDL (PLAY menu): armored shell, parries crack it, open core crits, attacks fire.
func _spindl_checks() -> void:
	var lab = root.get_node("Lab")
	# Attack practice (on BONK): the list is its own attacks, it only picks that one, and the pick
	# doesn't follow you to another boss (the same number would be a different attack there).
	var bonk = get_first_node_in_group("boss")
	var hint := ""
	for info: Dictionary in bonk.get_property_list():
		if info["name"] == "practice_attack":
			hint = info["hint_string"]
	lab.set_value("Boss", "practice_attack", 3)
	var picks := {}
	for i in 12:
		picks[bonk._pick_attack(10.0)] = true
	var drilled: bool = picks.keys() == [&"charge"] and bonk.practice_name() == &"charge"
	lab.set_value("Lab", "boss_arenas", false)   # the boss checks are placed for the classic box; _arena_checks covers the arenas
	lab.set_value("Lab", "play_mode", 2)
	await _frames(5)
	var bosses = get_nodes_in_group("boss")
	_check("attack practice: own list, one attack only, cleared on another boss", hint == "off,volley,shockwave,charge" and drilled
		and not (lab._overrides.get("Boss", {}) as Dictionary).has("practice_attack") and bosses[0].practice_name() == &"", [hint, picks.keys()])
	var boss = bosses[0] if bosses.size() == 1 else null
	_check("spindl mode: only SPINDL", boss != null and boss.boss_name == "SPINDL", bosses.size())
	_check("boss spawns clear (no practice target under it)", boss != null and boss.global_position.y < 0.2 and get_nodes_in_group("targets").is_empty(), boss.global_position if boss != null else null)
	if boss == null:
		return
	get_first_node_in_group("run").enabled = false
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	_put(player, boss.global_position + Vector3(0, 0, 14))
	await _frames(2)
	for a in boss.attack_names():
		if a == &"ricochet":
			continue
		boss.force_attack(a)
		var seen := 0
		for i in 150:
			await physics_frame
			seen = maxi(seen, get_nodes_in_group("projectiles").size())
			if seen >= 1 and a == &"gold":
				break
		_check("spindl %s fires" % a, seen >= (1 if a == &"gold" else 10), seen)
		boss.force_attack(&"idle")
		_clear("projectiles")
		await _frames(2)
	var p0: Vector3 = boss.global_position
	player.invulnerable = false
	player.health = player.max_health
	var zones_off: bool = _combat().live_zones().is_empty() and not _combat().zones_on
	lab.viz.show_attack_zones = true
	lab.viz.attack_timeline = true
	_put(player, p0 + Vector3(0, 0, 6))
	boss.force_attack(&"ricochet")
	var hurt := false
	var zone_seen := false
	for i in 160:
		await physics_frame
		hurt = hurt or player.health < player.max_health
		zone_seen = zone_seen or _combat()._zones.any(func(z: Dictionary) -> bool: return z["k"] == "cyl")
	_check("spindl ricochet moves and hits", hurt and boss.global_position.distance_to(p0) > 3.0, player.health)
	var kinds := {}
	var labels := []
	for s: Array in lab.viz.timeline:
		kinds[s[0]] = true
		if s[3] != "":
			labels.append(s[3])
	var marks: Array = lab.viz.timeline_marks.map(func(m: Array) -> StringName: return m[1])
	_check("attack zones + timeline: off costs nothing, ricochet shows wind-up then can-hit, your hit is marked",
		zones_off and zone_seen and kinds.has(&"windup") and kinds.has(&"hit") and labels.has("ricochet") and marks.has(&"hurt"), [kinds.keys(), labels, marks])
	lab.viz.show_attack_zones = false
	lab.viz.attack_timeline = false
	var zones_now_off: bool = not _combat().zones_on and lab.viz.timeline.is_empty()
	# F3 slow-mo: does nothing until turned on in the Lab, then toggles; turning it off resets the speed.
	var fx = root.get_node("Fx")
	fx.toggle_key_slowmo()
	var inert: bool = not fx.key_slowmo() and is_equal_approx(Engine.time_scale, 1.0)
	fx.slowmo_key = true
	fx.toggle_key_slowmo()
	var slow := is_equal_approx(Engine.time_scale, fx.slowmo_key_speed)
	fx.slowmo_key = false
	_check("slow-mo key: off by default, F3 slows, turning it off resets", inert and slow and zones_now_off and is_equal_approx(Engine.time_scale, 1.0), Engine.time_scale)
	boss.force_attack(&"idle")
	player.invulnerable = true
	var c: Vector3 = boss.global_position
	var r = boss.take_hit(100.0, c + Vector3(0, 2, 2))
	_check("shell armor", is_equal_approx(r.damage, 100.0 * boss.armor_mult) and not r.crit, r.damage)
	r = boss.take_parry_hit(40.0, c + Vector3(0, 2, 2), 1)
	_check("parry cracks shell", r.damage == 40.0 and boss.cracks == 1, boss.cracks)
	boss.take_parry_hit(40.0, c + Vector3(0, 2, 2), 2)
	_check("gold parry opens the core", boss.stunned and boss.state_name() == &"stunned" and boss._core.visible and not boss._shell.visible)
	r = boss.take_hit(100.0, c + Vector3(0, 3, 1))
	_check("core crit", r.crit and is_equal_approx(r.damage, 100.0 * boss.core_multiplier), r.damage)
	await _hitstop_over()
	var t0 := Time.get_ticks_msec()
	while boss.stunned and Time.get_ticks_msec() - t0 < 3000:
		await physics_frame
	_check("shell grows back", not boss.stunned and boss.cracks == 0 and boss._shell.visible and not boss._core.visible)
	var dead := [false]
	boss.defeated.connect(func(): dead[0] = true)
	boss.take_hit(999999.0, c + Vector3(0, 3, 1))
	await _hitstop_over()
	_check("spindl defeated", dead[0] and boss.health.is_dead)
	lab.set_value("Lab", "play_mode", null)
	await _frames(3)


# Run recorder: the run above must be readable from its file afterwards.
func _telemetry_checks(tel) -> void:
	tel.enabled = true   # the scene reloads above re-applied the Lab default (off in tests)
	tel.mark("test")
	await _frames(2)
	tel._file.flush()
	var text: String = FileAccess.get_file_as_string(tel.path)
	var kinds := {}
	var hurt_src := ""
	for line in text.split("
", false):
		var e = JSON.parse_string(line)
		kinds[e["ev"]] = true
		if e["ev"] == "hurt":
			hurt_src = e["src"]
	_check("recorder logs the run", kinds.has("session") and kinds.has("run_start") and kinds.has("run_end") and kinds.has("s") and kinds.has("died") and kinds.has("mark"), kinds.keys())
	_check("recorder knows what hurt you", hurt_src != "", hurt_src)
	# Hitches say what just happened: shots, swaps, spawns, first-time scenes.
	await process_frame
	tel._count("shots")
	tel._count("gun_dmg", 20.0)
	tel._note("swap_shotgun")
	var probe := Node.new()
	root.add_child(probe)
	var ctx: Dictionary = tel._hitch_context(120)
	probe.queue_free()
	var before: Dictionary = ctx.get("before", {})
	_check("hitch report: what happened just before", ctx["ms"] == 120 and before.get("shots") == 1 and before.has("swap_shotgun")
		and not before.has("gun_dmg") and int(ctx["spawned"]) >= 1, ctx)
	# Guns: one "gun" event per burst (a different gun or a pause ends it), damage per weapon.
	tel._burst = {}
	var bu: Dictionary = tel._burst_for(1)
	bu["shots"] += 2
	bu["hits"] += 12
	bu["dmg"] += 300.0
	bu["dist"].append_array([2.0, 3.0, 9.0])
	var sg_dmg := float(tel._run_stats.get("dmg_shotgun", 0.0))
	tel._burst_for(0)
	_check("recorder: one event per gun burst, damage per weapon", float(tel._run_stats.get("dmg_shotgun", 0.0)) - sg_dmg == 300.0 and int(tel._burst["w"]) == 0, tel._run_stats)
	tel._burst = {}
	# Errors on a friend's PC land in the recording: where, what, how often. One error firing
	# every frame is written 3 times, then only counted (totals at the end of the session).
	# (Fed straight to the logger: a real push_error would trip this runner's error check.)
	var el = load("res://scripts/game/error_log.gd").new()
	tel.errors = el
	for i in 5:
		el._log_error("_tick", "res://scripts/x.gd", 12, "", "boom every frame", false, 2, [])
	el._log_error("", "core/thing.cpp", 40, "Condition \"p.d == 0\" is true.", "", false, 0, [])
	tel._write_errors()
	tel._close()
	var etext: String = FileAccess.get_file_as_string(tel.path)
	var boom := 0
	var engine_err := false
	var counted := 0
	for line in etext.split("\n", false):
		var e = JSON.parse_string(line)
		if e["ev"] == "error" and e["msg"] == "boom every frame":
			boom += 1
		elif e["ev"] == "error" and String(e["msg"]).contains("p.d == 0") and e["kind"] == "error" and String(e["where"]).begins_with("core/thing.cpp:40"):
			engine_err = true
		elif e["ev"] == "error_counts":
			counted = int(e["counts"].get("script|res://scripts/x.gd:12 @ _tick|boom every frame", 0))
	tel.errors = null
	_check("recorder: errors go in the recording (script + engine), repeats written 3x then counted", boom == 3 and engine_err and counted == 5, [boom, engine_err, counted])
	tel.enabled = false
	for f in DirAccess.get_files_at("user://test_runs"):
		DirAccess.remove_absolute("user://test_runs/" + f)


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


func _sound_lab_checks() -> void:
	var lab = root.get_node("Lab")
	var sfx = root.get_node("Sfx")
	var names := []
	for info in lab._sections["Sound"]["props"]:
		names.append(String(info["name"]))
	_check("sound tab: per-sound rows", names.has("shot_vol") and names.has("crack_pitch"), names.size())
	_check("sound tab: no engine group header", not names.has("Editor Description"))
	lab.set_value("Sound", "shot_vol", 0.0)
	_check("sound tab: muting one sound", is_equal_approx(float(sfx._sound_vol.get("shot", 1.0)), 0.0))
	lab.set_value("Sound", "shot_vol", null)
	_check("sound tab: reset restores 1.0", is_equal_approx(float(sfx.get("shot_vol")), 1.0))
	_check("lab: tab buttons match tabs", lab._tab_buttons.get_child_count() == lab._tabs.get_tab_count())
	var groups := func(section: String) -> Array:
		return lab._sections[section]["props"].filter(func(i: Dictionary) -> bool: return i["usage"] & PROPERTY_USAGE_GROUP).map(func(i: Dictionary) -> String: return i["name"])
	var bg: Array = groups.call("Boss")
	_check("lab regroup: small tabs shared, practice + boss basics first, hook + per-boss sound groups",
		lab._tab_sections.get("Game", []).has("Run") and lab._tab_sections["Game"].has("Lab")
		and not lab._tab_sections.has("Run") and bg.slice(0, 4) == ["Practice", "Body", "Rhythm", "Stun"]
		and groups.call("Grapple").slice(0, 3) == ["Hook", "Reel", "Swing"] and groups.call("Sound").has("PIQUE sounds")
		and names.has("wall_vol"), [lab._tab_sections.keys(), bg.slice(0, 5), groups.call("Grapple").slice(0, 3)])

	# Search: rows from any tab in one list; they edit and show changes like the tab rows.
	lab.search("air jump")
	var shown: bool = lab._search_view.visible and not lab._tabs.visible and lab._search_rows.has("Air jump/saved_air_jump")
	lab.set_value("Air jump", "saved_air_jump", false)
	var lbl: Label = lab._search_rows["Air jump/saved_air_jump"]["label"] if shown else null
	var marked: bool = lbl != null and lbl.get_theme_color("font_color").g < 0.8   # orange = changed
	lab.set_value("Air jump", "saved_air_jump", null)
	var none: bool = lab.search_matches("zzzq").is_empty() and lab.search_matches("hook range").size() >= 1
	lab.search("")
	_check("lab search: finds across tabs, marks changes, empty = tabs back", shown and marked and none and lab._tabs.visible and not lab._search_view.visible,
		[shown, marked, none])

	# A/B: A keeps the tuning you had, B is a copy you change; F2 flips; the Lab's own settings stay out.
	var hud: Object = lab._sections["HUD"]["objects"][0]
	var mode_before: int = lab.effective_play_mode()
	var f2 := InputEventKey.new()
	f2.keycode = KEY_F2
	f2.pressed = true
	lab._input(f2)   # in-game F2 with no A/B running: nothing happens
	var no_surprise: bool = lab.ab_slot() == ""
	lab.ab_swap()
	var on_b: bool = lab.ab_slot() == "b" and lab._ab_tag.visible
	lab.set_value("HUD", "damage_marker_width", 11.0)
	lab.ab_swap()
	var w_a := float(hud.get("damage_marker_width"))
	lab.ab_swap()
	var w_b := float(hud.get("damage_marker_width"))
	lab.ab_stop()
	var kept := float(hud.get("damage_marker_width"))
	lab.set_value("HUD", "damage_marker_width", null)
	_check("lab A/B: F2 flips between A and B, stop keeps the one you're on, stray F2 starts nothing", no_surprise and on_b and w_a == 5.0 and w_b == 11.0 and kept == 11.0
		and lab.ab_slot() == "" and not lab._ab_tag.visible and lab.effective_play_mode() == mode_before, [on_b, w_a, w_b, kept])
	# Pause menu settings scale the tuning (never replace it); Esc on the settings page goes back.
	var st = root.get_node("Settings")
	var pl = get_first_node_in_group("player")
	st.set_value("mouse_sensitivity", 2.0)
	st.set_value("ads_sensitivity", 0.5)
	st.set_value("field_of_view", 110.0)
	st.set_value("invert_y", true)
	st.set_value("volume", 0.5)
	st.set_value("fullscreen", true)
	var full_flip: bool = st.wants_fullscreen()
	lab.set_value("Engine", "fullscreen", true)   # the Lab twin says fullscreen: the setting flips it back
	full_flip = full_flip and not st.wants_fullscreen()
	lab.set_value("Engine", "fullscreen", null)
	var applied: bool = is_equal_approx(pl.sensitivity_scale, 2.0) and is_equal_approx(pl.ads_sensitivity_scale, 0.5) and is_equal_approx(pl.camera.fov_offset, 15.0) and pl.invert_y_setting \
		and is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.5)) and full_flip
	st.reset()
	lab._ensure_tabs(true)   # the twins show once the panel is built
	var back_to_default: bool = is_equal_approx(pl.sensitivity_scale, 1.0) and is_equal_approx(pl.ads_sensitivity_scale, 1.0) and is_equal_approx(pl.camera.fov_offset, 0.0) and not pl.invert_y_setting \
		and not st.wants_fullscreen() and lab._rows.has("Engine/fullscreen")
	# Every Settings item has its Lab twin (the tuning it scales or flips).
	for k in ["mouse_sensitivity", "ads_sensitivity", "invert_y"]:
		back_to_default = back_to_default and lab._rows.has("Player/" + k)
	back_to_default = back_to_default and lab._rows.has("Camera/base_fov") and lab._rows.has("Sound/enabled") and lab._rows.has("Sound/volume")
	var pause = root.get_node("Pause")
	pause.set_open(true)
	pause.show_settings(true)
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	pause._unhandled_input(esc)
	var esc_back: bool = pause.is_open and pause._main.visible and not pause._settings_box.visible
	pause.set_open(false)
	_check("settings: sensitivity, aim sensitivity, fov, invert, fullscreen, volume apply and reset, each has a Lab twin; esc on the page goes back", applied and back_to_default and esc_back and not paused,
		[applied, back_to_default, esc_back])
	# Defaults a new player gets: sound on at volume 0.2; fullscreen in the exported game only
	# (dev runs from the editor stay windowed).
	var sfx_d = root.get_node("Sfx")
	var defaults_ok: bool = bool(sfx_d.get_script().get_property_default_value("enabled")) and st.default_of("sound") == true \
		and is_equal_approx(float(st.default_of("volume")), 0.2) and st.default_of("fullscreen") == OS.has_feature("template")
	_check("settings defaults: sound on, volume 0.2, fullscreen only in the exported game", defaults_ok,
		[sfx_d.get_script().get_property_default_value("enabled"), st.default_of("sound"), st.default_of("volume"), st.default_of("fullscreen")])
	# The exported game drops the godot_ai editor bridge (nothing to talk to).
	var had_helper: bool = root.get_node_or_null("_mcp_game_helper") != null
	lab._drop_dev_helpers()
	await _frames(1)
	_check("exported game: the editor bridge autoload gets removed", root.get_node_or_null("_mcp_game_helper") == null, had_helper)
	# Main menu: the game opens on it; only VERTIGO (PLAY, focused: Enter plays it), online
	# Join/Host greyed out until built, Settings, Quit: nothing else. Esc does nothing there; its Settings button opens just the settings page, Back returns.
	var game_scene := current_scene
	var lab_mode = lab.get("scene_mode")
	var menu = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	menu.dry_run = true
	await _frames(2)
	var preloads: bool = ResourceLoader.load_threaded_get_status(menu.GAME) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE   # game scene loads behind the menu
	var opens_on_menu: bool = ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/ui/main_menu.tscn" \
		and ProjectSettings.get_setting("application/config/name") == "EXPERILAB"
	var buttons: Array = menu.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	var only_vertigo: bool = buttons == ["PLAY", "Join game", "Host game", "Settings", "Quit"] and pause.in_menu() \
		and menu.play_button.has_focus() and menu.join_button.disabled == (root.get_node("Net").host_address == "") and not menu.host_button.disabled
	lab.set_value("Lab", "play_mode", 3)   # a boss picked in the Lab before
	menu.play_button.pressed.emit()
	var picked: bool = lab.effective_play_mode() == 7
	pause._unhandled_input(esc)
	var esc_ignored: bool = not pause.is_open
	menu._open_settings()
	var menu_settings: bool = pause.is_open and pause._settings_box.visible
	pause._unhandled_input(esc)   # Esc on that page = Back = straight to the menu
	var menu_back: bool = not pause.is_open and not paused
	current_scene = game_scene
	menu.queue_free()
	lab.set_value("Lab", "play_mode", null)
	lab.set("scene_mode", lab_mode)
	_check("main menu: opens first, only PLAY (VERTIGO, focused, wins over a Lab pick) + Join (greyed out without a host address) / Host + Settings + Quit, esc ignored, settings + back, game scene preloads",
		opens_on_menu and only_vertigo and picked and esc_ignored and menu_settings and menu_back and preloads,
		[opens_on_menu, buttons, picked, esc_ignored, menu_settings, menu_back, preloads])
	# F9 note: freezes the game, enter saves the line, esc skips; the pause menu shows the build.
	var tel = root.get_node("Telemetry")
	tel.open_note()
	var froze: bool = paused and tel.note_open()
	tel.submit_note("  grab came out of nowhere ")
	var saved: bool = tel.last_note == "grab came out of nowhere" and not paused and not tel.note_open()
	tel.open_note()
	tel._input(esc)
	var skipped: bool = not tel.note_open() and not paused and tel.last_note == "grab came out of nowhere"
	_check("F9 note: freezes, enter saves, esc skips; build id shown", froze and saved and skipped and String(tel.build_id()).begins_with("dev build"), [froze, saved, skipped, tel.build_id()])
	var ml = lab._mode_list
	var items := []
	for i in ml.item_count:
		items.append("%s=%d" % [ml.get_item_text(i), ml.get_item_id(i)])
	_check("play menu: numbered bosses, saved values kept", items == ["Boss 1 — BONK (tutorial)=0", "Boss 2 — SPINDL (parry boss)=2", "Boss 3 — MOLTO (floor is lava)=3", "Boss 4 — GLOOP (splitter)=4", "Boss 5 — PIQUE (duelist — HARD)=5", "Boss 6 — DROMO (momentum beast)=8", "Boss 7 — MURMUR (the flock — HARDER)=9", "Boss 8 — ARGOSY (the sky ray — HARDER)=10", "Boss 9 — SHRIKE (the hunter — HARDER)=11", "Vertigo (tall city — roam the sky)=7", "Arena (practice — no boss)=1"], items)


func _molto_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "play_mode", 3)
	await _frames(5)
	var bosses = get_nodes_in_group("boss")
	var boss = bosses[0] if bosses.size() == 1 else null
	_check("molto mode: only MOLTO", boss != null and boss.boss_name == "MOLTO", bosses.size())
	if boss == null:
		return
	get_first_node_in_group("run").enabled = false
	var lava = boss.lava
	_check("molto: lava floor + 3 vents", lava != null and boss.vents.size() == 3 and get_nodes_in_group("lava").size() == 1)
	var player = get_first_node_in_group("player")
	var c: Vector3 = boss.global_position
	# Standing on its hot top: burped off.
	player.invulnerable = false
	player.health = player.max_health
	_put(player, c + Vector3(0.5, boss.TOP + 0.3, 0.5))
	await _frames(25)
	var off: float = Vector2(player.global_position.x - c.x, player.global_position.z - c.z).length()
	_check("molto burps you off its top", player.health < player.max_health and off > 2.0, [player.health, off])
	# Lava burns and pops you up.
	player.health = player.max_health
	var spot := Vector3(0, 0.05, 34)
	lava.heat([lava.tile_at(spot)], 0.0, 1.0)
	_put(player, spot)
	var top := 0.0
	for i in 15:
		await physics_frame
		top = maxf(top, player.global_position.y)
	_check("lava burns + hot-foot hop", player.health < player.max_health and top > 0.5, [player.health, top])
	lava.cool_all()
	player.invulnerable = true
	# Lava look: a warning tile tells the shader how far through its warning it is (rising),
	# a molten one says 1; both use the one shared lava material, with a rim. Lab switch off:
	# the old flat materials; a cool tile is hidden either way.
	var look = root.get_node("Look")
	var wt := Vector2i(2, 2)
	var ht := Vector2i(3, 2)
	var wi: int = wt.y * lava.grid + wt.x
	var hi: int = ht.y * lava.grid + ht.x
	lava.heat([wt], 1.0, 5.0)
	lava.heat([ht], 0.0, 5.0)
	await _frames(10)
	var h0: float = lava._tiles[wi].get_instance_shader_parameter("heat")
	await _frames(25)
	var h1: float = lava._tiles[wi].get_instance_shader_parameter("heat")
	var shared_mat: bool = lava._tiles[wi].material_override == look.lava_material() and lava._tiles[hi].material_override == look.lava_material() \
		and look.lava_material() is ShaderMaterial and lava._tiles[hi].get_instance_shader_parameter("heat") == 1.0 \
		and lava._tiles[wi].get_instance_shader_parameter("rim") == 1.0
	root.get_node("Lab").set_value("Look", "lava_shader", false)
	await _frames(2)
	var flat: bool = lava._tiles[wi].material_override == lava._warn_mat and lava._tiles[hi].material_override == lava._hot_mat
	root.get_node("Lab").set_value("Look", "lava_shader", null)
	await _frames(2)
	_check("molto: warning tiles count their heat up (shader), molten = 1, one shared material; Lab switch off = old look",
		h0 > 0.0 and h1 > h0 and h1 < 1.0 and shared_mat and flat and lava._tiles[wi].material_override == look.lava_material(),
		[h0, h1, shared_mat, flat])
	lava.cool_all()
	await _frames(2)
	# Floor attacks place lava (short warnings to keep the test fast).
	boss.rings_warn = 0.15
	boss.sweep_warn = 0.15
	boss.flood_warn = 0.15
	_put(player, Vector3(0, 0.05, 30))
	var total: int = lava.grid * lava.grid
	for a in [&"rings", &"sweep", &"flood"]:
		boss.force_attack(a)
		var hot := 0
		for i in 40:
			await physics_frame
			hot = maxi(hot, lava.count(lava.HOT))
			if hot > 0:
				break
		_check("molto %s makes lava, leaves ground" % a, hot > 0 and hot < total, hot)
		boss.force_attack(&"idle")
		lava.cool_all()
		await physics_frame
	boss.force_attack(&"spit")
	var seen := 0
	for i in 80:
		await physics_frame
		seen = maxi(seen, get_nodes_in_group("projectiles").size())
	_check("molto spit fires", seen >= 3, seen)
	boss.force_attack(&"idle")
	_clear("projectiles")
	# Crust is armored.
	var r = boss.take_hit(100.0, c + Vector3(0, 2, 3))
	_check("molto crust armor", r.armored and is_equal_approx(r.damage, 100.0 * boss.armor_mult), r.damage)
	# Vent -> fly over the crater -> slam into it -> stunned, lava cools.
	lava.heat(lava.all_tiles(), 5.0, 1.0)
	var v: Vector3 = boss.vents[0].global_position
	_put(player, v + Vector3.UP * 0.05)
	var apex := 0.0
	var slammed := false
	var hp0: float = boss.health.health
	for i in 150:
		await physics_frame
		apex = maxf(apex, player.global_position.y)
		var d := Vector2(player.global_position.x - c.x, player.global_position.z - c.z).length()
		if not slammed and d < 1.5 and player.velocity.y < 1.0:
			Input.action_press("slide")
			slammed = true
			await physics_frame
			Input.action_release("slide")
		if boss.stunned:
			break
	await physics_frame   # tiles refresh on their next tick
	_check("vent throws you over the crater", slammed and apex > boss.TOP + 2.0, apex)
	_check("crater slam stuns MOLTO + cools lava", boss.stunned and lava.count(lava.WARN) + lava.count(lava.HOT) == 0 and boss.health.health < hp0 - 300.0, [boss.stunned, hp0 - boss.health.health])
	r = boss.take_hit(100.0, c + Vector3(0, boss.TOP, 0))
	_check("stunned: crater crit", r.crit and is_equal_approx(r.damage, 100.0 * boss.crater_multiplier), r.damage)
	await _hitstop_over()
	var dead := [false]
	boss.defeated.connect(func(): dead[0] = true)
	boss.take_hit(999999.0, c + Vector3(0, 3, 1))
	await _hitstop_over()
	_check("molto defeated", dead[0] and boss.health.is_dead)
	lab.set_value("Lab", "play_mode", null)
	await _frames(3)


func _gloop_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "play_mode", 4)
	await _frames(5)
	var bosses = get_nodes_in_group("boss")
	var boss = bosses[0] if bosses.size() == 1 else null
	_check("gloop mode: only GLOOP", boss != null and boss.boss_name == "GLOOP", bosses.size())
	if boss == null:
		return
	get_first_node_in_group("run").enabled = false
	var run_node = get_first_node_in_group("run")
	run_node.state = run_node.State.SANDBOX   # no countdown turning the AI back on mid-test
	boss.active = false
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	_put(player, Vector3(0, 0.05, 20))
	await _frames(3)
	_check("gloop: one big blob is the target, not the brain", boss.blobs.size() == 1 and boss.blobs[0].tier == 0 \
		and boss.blobs[0].is_in_group("enemies") and not boss.is_in_group("enemies"), boss.blobs.size())
	var full: float = boss.health.max_health
	var b0 = boss.blobs[0]
	var r = b0.take_hit(100.0, b0.global_position + Vector3.UP * b0.radius * 0.5)
	_check("gloop: blob hits come off the shared bar", not r.crit and is_equal_approx(boss.health.health, full - 100.0), boss.health.health)
	r = b0.take_hit(100.0, b0.global_position + Vector3.UP * b0.radius * 1.5)
	_check("gloop: top of a blob is a crit", r.crit and is_equal_approx(r.damage, 100.0 * boss.crit_mult), r.damage)
	b0.take_hit(99999.0, b0.global_position)
	await physics_frame
	_check("gloop: big blob splits in two, bar at 3/4", boss.blobs.size() == 2 and boss.blobs[0].tier == 1 \
		and is_equal_approx(boss.health.health, full * 0.75), [boss.blobs.size(), boss.health.health])
	# Split down to the smallest size.
	for t in 2:
		for b in boss.blobs.duplicate():
			b.take_hit(99999.0, b.global_position)
		await physics_frame
	var tiers := {}
	for b in boss.blobs:
		tiers[b.tier] = true
	_check("gloop: 8 smallest blobs at 1/4 bar", boss.blobs.size() == 8 and tiers.keys() == [3] \
		and is_equal_approx(boss.health.health, full * 0.25), [boss.blobs.size(), boss.health.health])
	for i in 90:   # the halves fly apart, then land
		await physics_frame
		if not boss.blobs.any(func(x): return x.in_air()):
			break
	# Merge: two small blobs that touch become one bigger blob, the bar goes back up.
	var a = boss.blobs[0]
	var c = boss.blobs[1]
	a.age = 99.0
	c.age = 99.0
	c.global_position = a.global_position + Vector3(a.radius, 0, 0)
	var before: float = boss.health.health
	boss._scan_merges()
	boss._check_merges()
	_check("gloop: small blobs merge into a bigger one", boss.blobs.size() == 7 and boss.health.health > before \
		and boss.blobs.any(func(x): return x.tier == 2), [boss.blobs.size(), boss.health.health - before])
	await physics_frame
	# Attacks (short windups).
	boss.spray_windup = 0.1
	boss.stomp_windup = 0.1
	boss.rally_windup = 0.1
	_clear("projectiles")
	boss.force_attack(&"spray")
	var seen := 0
	var labels := {}
	for i in 30:
		await physics_frame
		seen = maxi(seen, get_nodes_in_group("projectiles").size())
		if get_nodes_in_group("projectiles").size() > 0:
			labels[get_nodes_in_group("projectiles")[0]._source_label()] = true
	_check("gloop spray fires goo", seen >= 6, seen)
	_check("recording names the attack: gloop spray", labels.keys() == ["gloop spray"], labels.keys())
	_clear("projectiles")
	boss.force_attack(&"rally")
	var airborne := 0
	for i in 20:
		await physics_frame
		airborne = maxi(airborne, boss.blobs.filter(func(x): return x.in_air()).size())
	_check("gloop rally: all blobs hop at you", airborne >= 5, airborne)
	for i in 90:
		await physics_frame
	boss.force_attack(&"idle")
	_clear("hazards")
	boss.force_attack(&"stomp")
	var ring := false
	for i in 120:
		await physics_frame
		if get_nodes_in_group("hazards").size() > 0:
			ring = true
			break
	_check("gloop stomp lands a shock ring", ring)
	boss.force_attack(&"idle")
	_clear("hazards")
	_clear("projectiles")
	# A blob landing on you hurts.
	player.invulnerable = false
	player.health = player.max_health
	var sq = boss.blobs[0]
	_put(player, sq.global_position + Vector3(6, 0, 0))
	await _frames(2)
	sq.hop_to(player.global_position, 0.5)
	for i in 50:
		await physics_frame
		if player.health < player.max_health:
			break
	_check("gloop: getting landed on hurts", player.health < player.max_health, player.health)
	player.invulnerable = true
	# Pop everything: the bar ends at exactly zero and GLOOP is defeated.
	var dead := [false]
	boss.defeated.connect(func(): dead[0] = true)
	for i in 6:
		for b in boss.blobs.duplicate():
			b.take_hit(99999.0, b.global_position)
		await physics_frame
		if dead[0]:
			break
	await _hitstop_over()
	_check("gloop defeated when the last blob pops", dead[0] and boss.health.is_dead and boss.blobs.is_empty(), [boss.blobs.size(), boss.health.health])
	lab.set_value("Lab", "play_mode", null)
	await _frames(3)


func _look_checks() -> void:
	var look = root.get_node("Look")
	await _frames(2)
	_check("look: off by default", not look.outline_active() and look.toon_count() == 0)
	var lab = root.get_node("Lab")
	_check("look: Lab tab", lab._sections.has("Look"))
	look.outline = true
	look.toon = true
	await _frames(2)
	_check("look: outline pass on the camera", look.outline_active() and look._quad.get_parent() == root.get_viewport().get_camera_3d())
	_check("look: toon shading on lit materials", look.toon_count() > 5, look.toon_count())
	look.outline = false
	look.toon = false
	_check("look: switches back off, materials restored", not look.outline_active() and look.toon_count() == 0)
	_check("look: no fog outside VERTIGO (it left with VERTIGO, the old environment is back)", look.fog_env() == null \
		and root.find_children("*", "WorldEnvironment", true, false)[0].environment == load("res://assets/environment/arena_env.tres"))
	await _speed_lines_checks()


## Speed lines: build from speed_lines_from to speed_lines_full (falls count), a dash bursts
## them, Lab switch; with the sword out they take the blade's colour (orange = double
## damage, gold = top), with a gun they stay white.
func _speed_lines_checks() -> void:
	get_first_node_in_group("run").enabled = false   # sandbox: no 3-2-1 holding the weapon swaps below
	var lab = root.get_node("Lab")
	var hud = get_first_node_in_group("hud")
	var player = get_first_node_in_group("player")
	var gun = player.gun
	var sw = player.sword
	var amt := func(v: Vector3) -> float:
		player.velocity = v
		player.dash.flash = 0.0
		return hud.speed_amount()
	var still: float = amt.call(Vector3.ZERO)
	var run: float = amt.call(Vector3(9.5, 0, 0))
	var dash: float = amt.call(Vector3(0, 0, -26))
	var top: float = amt.call(Vector3(40, 0, 0))
	var fall: float = amt.call(Vector3(0, -30, 0))
	_check("speed lines: none standing or running, some at dash speed, full at top speed, falls count",
		still == 0.0 and run == 0.0 and dash > 0.4 and dash < 0.85 and is_equal_approx(top, 1.0) and fall > dash,
		[still, run, dash, top, fall])
	player.velocity = Vector3.ZERO
	player.dash.flash = 1.0
	var burst: float = hud.speed_amount()
	lab.set_value("HUD", "speed_lines", false)
	var off: float = amt.call(Vector3(40, 0, 0))
	lab.set_value("HUD", "speed_lines", null)
	_check("speed lines: a dash bursts them; Lab switch off = none (described)", is_equal_approx(burst, 1.0) and off == 0.0 \
		and lab.knob_doc("HUD", "speed_lines") != "" and lab.knob_doc("HUD", "speed_lines_sword_colors") != "", [burst, off])
	var was: int = gun.weapon
	gun.switch_to(0)
	await _frames(int(gun.swap_time * 60.0) + 6)
	sw._peak = 0.0
	player.velocity = Vector3(40, 0, 0)
	var gun_col: Color = hud.speed_lines_color()
	gun.switch_to(3)
	await _frames(int(gun.swap_time * 60.0) + 6)
	var cols := {}
	for s: float in [9.5, 24.0, 40.0]:
		sw._peak = 0.0
		player.velocity = Vector3(s, 0, 0)
		cols[s] = hud.speed_lines_color()
	lab.set_value("HUD", "speed_lines_sword_colors", false)
	var plain: Color = hud.speed_lines_color()
	lab.set_value("HUD", "speed_lines_sword_colors", null)
	player.velocity = Vector3.ZERO
	sw._peak = 0.0
	gun.switch_to(was)
	await _frames(int(gun.swap_time * 60.0) + 6)
	_check("speed lines: white with a gun; with the sword white running, orange at double damage, gold at top (switch: white)",
		gun_col == Color.WHITE and cols[9.5] == Color.WHITE and cols[24.0].is_equal_approx(sw.hot_color) \
		and cols[40.0].is_equal_approx(sw.top_color) and plain == Color.WHITE, [gun_col, cols, plain])


# Souls rules (Player > Souls rules): no regen, drinkable heals, one dash with i-frames.
func _souls_checks(player) -> void:
	var inv: bool = player.invulnerable
	var delay: float = player.regen_delay
	player.invulnerable = false
	player.souls_rules = true
	player.regen_delay = 0.05
	var flask = player.items.get_item(&"heal")
	flask.refill()
	_put(player, Vector3(0, 0.05, 34))
	await _frames(3)
	_check("souls: one dash charge", player.dash.max_charges() == 1)
	player.health = 40.0
	await _frames(20)
	_check("souls: no regen", is_equal_approx(player.health, 40.0), player.health)
	var got := [0.0]
	flask.healed.connect(func(a): got[0] = a, CONNECT_ONE_SHOT)
	_check("souls: the heal flask is on the consumables belt (only with Souls rules)", player.items.current(&"use") == flask)
	_check("souls: heal starts, can't shoot while drinking", flask.use() and not player.can_fire() and int(flask.charges) == flask.charges_max - 1)
	for i in int(flask.use_time * 60.0) + 5:
		await physics_frame
	_check("souls: heal lands at the end", is_equal_approx(player.health, 40.0 + flask.amount) and got[0] > 0.0, player.health)
	player.health = 30.0
	var wasted := [false]
	flask.wasted.connect(func(): wasted[0] = true, CONNECT_ONE_SHOT)
	flask.use()
	await _frames(5)
	player.take_hit(5.0, Vector3.FORWARD, "test")
	for i in int(flask.use_time * 60.0) + 5:
		await physics_frame
	_check("souls: getting hit wastes the heal", wasted[0] and is_equal_approx(player.health, 25.0), player.health)
	player.dash.start(Vector3.ZERO, Vector3.FORWARD)
	var hp: float = player.health
	player.take_hit(10.0, Vector3.FORWARD, "test")
	_check("souls: dash i-frames", is_equal_approx(player.health, hp))
	flask.charges = 0.0
	_check("souls: no heals left", not flask.use())
	player.souls_rules = false
	_check("souls: no Souls rules, no heal flask on the belt", player.items.current(&"use") == null)
	flask.refill()
	player.regen_delay = delay
	player.health = player.max_health
	player.invulnerable = inv
	await _frames(15)


# The weapon list (Weapons / WeaponDef): every weapon is one entry, and the rest asks it.
func _weapon_list_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var RP = load("res://scripts/net/remote_player.gd")
	var N2 = load("res://scripts/autoload/net.gd")
	var gun = player.gun
	var lab = root.get_node("Lab")
	# Every entry: its own id; a gun has stats, a Lab section and a model in your hands (with a
	# muzzle); every weapon has a model friends see.
	var ids := {}
	var bad := []
	for i in W.count():
		var d = W.def(i)
		ids[d.id] = true
		if d.is_blade():
			if gun.stats_of(i) != gun.blade_stats:
				bad.append([d.id, "blade stats"])
		elif d.stats == null or gun.stats_of(i) == null or lab.current_value(d.lab_section, "damage") != gun.stats_of(i).damage:
			bad.append([d.id, "gun stats / Lab"])
		var fm = d.friend_model.instantiate() if d.friend_model != null else null
		if not fm is WeaponModel:
			bad.append([d.id, "no model for friends"])
		if fm != null:
			fm.free()
		if not d.is_blade():
			var hm = d.hands_model.instantiate() if d.hands_model != null else null
			if not hm is WeaponModel or hm.muzzle() == hm:
				bad.append([d.id, "no hands model with a muzzle"])
			if hm != null:
				hm.free()
	_check("weapons: every weapon in the list has its own id, its stats, Lab section and hands model (guns), and a model friends see",
		ids.size() == W.count() and bad.is_empty() and W.def(-1) == null and W.def(W.count()) == null and W.slot_of(&"nope") == -1, bad)
	# Number keys follow the list: key N = slot N-1 (each one you carry).
	var keyed := []
	for slot in gun.loadout():
		gun.switch_to(gun.slot_for_key(KEY_1 + slot))
		for f in int(gun.swap_time * 60.0) + 4:
			await physics_frame
		keyed.append(gun.weapon == slot and gun.stats == gun.stats_of(slot) and gun.holding_blade() == W.is_blade(slot)
			and (W.is_blade(slot) or (gun.view._shown == gun.view._models[slot] and gun.view._shown.visible
				and gun.view.muzzle.position.is_equal_approx(gun.view._shown.muzzle().position))))
	gun.switch_to(0)
	for f in int(gun.swap_time * 60.0) + 4:
		await physics_frame
	_check("weapons: number keys pick the list's slots, and each slot puts its own stats in your hands (a blade stands the gun down)",
		keyed.size() == gun.loadout().size() and not keyed.has(false) and gun.slot_for_key(KEY_0) == -1 and gun.slot_for_key(KEY_1 + W.count()) == -1, keyed)
	# Online: a weapon number past the list is refused.
	var past: Array = N2.unpack_state(N2.pack_state(7, Vector3.ZERO, 0.0, 0.0, 0, 0, W.count()))
	var last: Array = N2.unpack_state(N2.pack_state(7, Vector3.ZERO, 0.0, 0.0, 0, 0, W.count() - 1))
	_check("weapons: online, a weapon past the list is refused, the last one isn't", past.is_empty() and last.size() == 10, [past.size(), last.size()])
	# The shotgun's model racks its pump after a shot, and it comes back forward.
	var sg = W.def(W.slot_of(&"shotgun")).hands_model.instantiate()
	root.add_child(sg)
	var pump: Node3D = sg.get_node("Pump")
	var rest_z := pump.position.z
	sg.fired()
	sg.show_state(0.2, 0.0, false)
	var racked := pump.position.z - rest_z
	sg.show_state(1.0, 0.0, false)
	_check("weapons: the shotgun's pump slides back after a shot and returns", racked > 0.05 and is_equal_approx(pump.position.z, rest_z), [racked, pump.position.z, rest_z])
	sg.queue_free()
	# Each gun's own "in loadout" switch: off while holding it, you swap to the first one you
	# still carry; saved tuning from the old Loadout switches lands on it.
	var rifle_off_ok := false
	lab.set_value("Weapon", "in_loadout", false)
	rifle_off_ok = gun.weapon != 0 and not gun.loadout().has(0) and gun.loadout().size() > 0 and gun.weapon == gun.loadout()[0]
	lab.set_value("Weapon", "in_loadout", null)
	var back: bool = gun.loadout().has(0) and gun.stats_of(0).in_loadout
	gun.switch_to(0)
	for f in int(gun.swap_time * 60.0) + 4:
		await physics_frame
	var old_keys: Dictionary = lab._moved({"Loadout": {"shotgun_enabled": false, "rail_enabled": true, "swap_time": 0.2}})
	var migrated: bool = old_keys.get("Shotgun", {}).get("in_loadout") == false and old_keys.get("Rail", {}).get("in_loadout") == true \
		and old_keys.get("Loadout", {}) == {"swap_time": 0.2}
	_check("weapons: a gun's in-loadout switch drops it (holding it: the first one you carry comes up); old saved switches migrate",
		rifle_off_ok and back and gun.weapon == 0 and migrated, [rifle_off_ok, back, gun.weapon, old_keys])


# The shared item system (Item / Items): what every item gets without its own code.
# The shared ability system (Ability / Abilities): what every move gets without its own code.
func _ability_checks(player) -> void:
	var lab = root.get_node("Lab")
	var AB = load("res://scripts/abilities/abilities.gd")
	var ids := {}
	var bad := []
	for a in player.abilities.all():
		ids[a.id] = true
		if a.player != player or a.lab_section == "" or player.abilities.get_ability(a.id) != a:
			bad.append([a.id, "player / Lab section / lookup"])
		var knob := ""
		for info: Dictionary in a.get_property_list():
			if info["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and info["usage"] & PROPERTY_USAGE_EDITOR and info["type"] in [TYPE_FLOAT, TYPE_BOOL]:
				knob = info["name"]
				break
		if knob == "" or lab.current_value(a.lab_section, knob) != a.get(knob):
			bad.append([a.id, "its knobs in its Lab section", knob])
	_check("abilities: every move is on the player with its own id and its knobs in its own Lab section",
		ids.size() == AB.KINDS.size() and bad.is_empty() \
		and player.abilities.all().all(func(a) -> bool: return player.get(String(a.id)) == a), bad)   # (player.<id> is each move)
	# A move's knobs change the fight: a run with them changed sets no best time (items too).
	lab.set_value("Dash", "dash_speed", 30.0)
	lab.set_value("Heal flask", "amount", 60.0)
	var tw: Array = lab.tweaked()
	var live: bool = is_equal_approx(player.dash.dash_speed, 30.0)
	lab.set_value("Dash", "dash_speed", null)
	lab.set_value("Heal flask", "amount", null)
	# Saved tuning from before the moves had their own scripts lands on the new knobs.
	var old: Dictionary = lab._moved({"Player": {"dash_speed": 30.0, "slam_radius": 7.0, "perfect_dodge": false, "mantle_time": 0.3, "wall_kick": 9.0, "double_jump_steer": 0.2, "slide_boost": 6.0, "run_speed": 10.0}})
	var migrated: bool = old.get("Dash", {}) == {"dash_speed": 30.0, "perfect_dodge": false} and old.get("Slam", {}) == {"slam_radius": 7.0} \
		and old.get("Mantle", {}) == {"mantle_time": 0.3} and old.get("Wall-run", {}) == {"wall_kick": 9.0} \
		and old.get("Double jump", {}) == {"double_jump_steer": 0.2} and old.get("Slide", {}) == {"slide_boost": 6.0} \
		and old.get("Player", {}) == {"run_speed": 10.0}
	_check("abilities: a move's Lab knobs work live and count as fight changes (items too); old Player keys migrate",
		live and tw.has("Dash") and tw.has("Heal flask") and not lab.tweaked().has("Dash") and migrated, [live, tw, old])
	# Online: what a move sends is played by that move on a friend's screen.
	var stand_in = load("res://scripts/net/remote_player.gd").new()
	root.add_child(stand_in)
	var sent := []
	var grab := func(kind: String, args: Array) -> void: sent.append([kind, args])
	player.slam.net_event.connect(grab)
	player.dash.net_event.connect(grab)
	player.dash.start(Vector3.ZERO, Vector3.ZERO)
	player.global_position += Vector3.UP * 4.0
	player.velocity = Vector3.ZERO
	player.slam.start()
	for i in 60:
		await physics_frame
		if not player.slam.active():
			break
	player.slam.net_event.disconnect(grab)
	player.dash.net_event.disconnect(grab)
	AB.show_remote(&"slam", sent.back()[0], sent.back()[1], stand_in, player.global_position)
	var played: bool = stand_in._act == "slam"
	AB.show_remote(&"nope", "land", [], stand_in, player.global_position)   # (an unknown move: nothing, no error)
	stand_in.queue_free()
	_check("abilities: a dash and a slam each send their own event (the slam its landing spot and size), and the move plays it on a friend's screen",
		sent.size() == 2 and sent[0][0] == "dash" and sent[1][0] == "land" and (sent[1][1] as Array).size() == 2 and played, [sent, played])


# ---------------------------------------------------------------- before/after move traces
# Scripted dash and slam runs, recorded frame by frame (where you are, how fast, what you're
# doing). The first run saves them (tests/golden/move_traces.json); every later run must match
# them, so moving a move into its own script can't change how it feels. Delete the file to
# re-record after a deliberate change. (Written against both the old and new player code.)

const MT_FILE := "res://tests/golden/move_traces.json"
const MT_ACTIONS := ["move_forward", "move_back", "move_left", "move_right", "jump", "dash", "slide", "sprint", "aim", "fire"]


func _mt_charges(p) -> float:
	return float(p.dash.charges)


func _mt_set_charges(p, v: float) -> void:
	p.dash.charges = v


func _mt_slamming(p) -> bool:
	return bool(p.slam.active())


func _mt_row(p) -> Array:
	var r := []
	for v in [p.global_position, p.velocity]:
		r.append_array([snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)])
	r.append_array([snappedf(_mt_charges(p), 0.0001), 1 if p.is_dashing() else 0, 1 if _mt_slamming(p) else 0,
		1 if p.sliding else 0, snappedf(p.health, 0.01),
		1 if _mt_mantling(p) else 0, snappedf(p.camera.mantle_pitch, 0.0001), snappedf(p.gun.view.mantle_pose, 0.0001),
		1 if _mt_wallrunning(p) else 0, snappedf(_mt_wall_normal(p).x, 0.0001),
		1 if _mt_air_ready(p) else 0, 1 if _mt_double_ready(p) else 0,
		snappedf(p._shape.height, 0.0001), 1 if p.crouching else 0])
	return r


func _mt_air_ready(p) -> bool:
	return bool(p.air_jump.is_ready())


func _mt_double_ready(p) -> bool:
	return bool(p.double_jump.is_ready())


func _mt_set_jumps(p, saved: bool, dbl: bool) -> void:
	p.air_jump.saved_air_jump = saved
	p.double_jump.double_jump = dbl


func _mt_wallrunning(p) -> bool:
	return bool(p.wallrun.active())


func _mt_wall_normal(p) -> Vector3:
	return p.wallrun.wall_normal


func _mt_mantling(p) -> bool:
	return bool(p.mantle.active())


func _mt_set_mantle_on(p, on: bool) -> void:
	p.mantle.mantle_enabled = on


## Same start every time: standing still on the trace floor under `at`, full dashes, all
## timers settled; then lifted to `at` (still) if it's up in the air.
func _mt_reset(p, at: Vector3) -> void:
	if root.get_node_or_null("MoveTraceFloor") == null:   # its own floor, far from everything
		var fl := StaticBody3D.new()
		fl.name = "MoveTraceFloor"
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(80, 1, 80)
		cs.shape = bs
		fl.add_child(cs)
		root.add_child(fl)
		fl.global_position = Vector3(at.x, -0.5, at.z)
	for a in MT_ACTIONS:
		Input.action_release(a)
	await _hitstop_over()
	var fx = root.get_node("Fx")
	if fx.get("_slowmo_tween") != null:
		fx._slowmo_tween.kill()
	fx._set_slowmo(1.0)
	p.launch(Vector3.ZERO)
	p.global_position = Vector3(at.x, 0.05, at.z)
	p.velocity = Vector3.ZERO
	p.rotation = Vector3.ZERO
	p.head.rotation = Vector3.ZERO
	p.health = p.max_health
	p.reset_physics_interpolation()
	await _frames(40)
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	_mt_set_charges(p, float(p.dash.max_charges()))
	p.slide._boost_cd = 0.0


## Run one scenario: `steps` = [[frame, "press"/"release", action], ...], `n` frames, plus a
## callback per frame (frame index) for anything else. Returns the frame rows.
func _mt_run(p, at: Vector3, n: int, steps: Array, each := Callable()) -> Array:
	await _mt_reset(p, at)
	var rows := []
	for f in n:
		for s: Array in steps:
			if s[0] == f:
				if s[1] == "press":
					Input.action_press(s[2])
				else:
					Input.action_release(s[2])
		if each.is_valid():
			each.call(f)
		await physics_frame
		rows.append(_mt_row(p))
	for a in MT_ACTIONS:
		Input.action_release(a)
	return rows


## Each scenario must show what it's for, or the comparison proves nothing.
func _mt_sanity(t: Dictionary) -> Array:
	var bad := []
	var count := func(k: String, col: int) -> int:
		var n := 0
		for r: Array in t[k]:
			if r[col]:
				n += 1
		return n
	var min_col := func(k: String, col: int) -> float:
		var m := 999.0
		for r: Array in t[k]:
			m = minf(m, float(r[col]))
		return m
	if min_col.call("dash_ground_twice", 6) > 0.5 or count.call("dash_ground_twice", 7) < 12:
		bad.append("dash_ground_twice: two dashes")
	if count.call("dash_air", 7) == 0 or count.call("dash_air", 8) > 0:
		bad.append("dash_air: dashes, no slam")
	for k in ["slam_plain", "slam_slide", "slam_slide_strafe", "slam_jump"]:
		var n: int = count.call(k, 8)
		if n == 0 or n > 20:
			bad.append(k + ": slams and lands")
	if count.call("slam_slide", 9) == 0 or count.call("slam_slide_strafe", 9) == 0 or count.call("slam_plain", 9) > 0:
		bad.append("slam -> slide only when held")
	var sd: Array = t["slam_dash_cancel"]
	var cancelled := false
	for i in range(1, sd.size()):
		if sd[i - 1][8] and not sd[i][8] and sd[i][7]:
			cancelled = true
	if not cancelled:
		bad.append("slam_dash_cancel: the dash ends the slam")
	if count.call("dash_launched", 7) > 3:
		bad.append("dash_launched: the launch ends the dash")
	# Mantle (columns 11-13: climbing, camera nod, gun tuck).
	var top_y := func(k: String) -> float:
		var top := -99.0
		for r: Array in t[k]:
			top = maxf(top, float(r[1]))
		return top
	for k in ["mantle_jump", "mantle_run_in", "mantle_dash", "mantle_hit", "mantle_launched"]:
		var n: int = count.call(k, 11)
		if n < 8 or n > 25 or top_y.call(k) < 2.1:
			bad.append([k + ": climbs onto the ledge", n, top_y.call(k)])
	if min_col.call("mantle_jump", 12) > -0.03 or not (t["mantle_jump"] as Array).any(func(r: Array) -> bool: return float(r[13]) > 0.5):
		bad.append("mantle_jump: the view nods and the gun tucks")
	var overlap := false
	var dashed_first := false
	for r: Array in t["mantle_dash"]:
		overlap = overlap or (r[7] and r[11])
		dashed_first = dashed_first or (r[7] and count.call("mantle_dash", 11) > 0)
	if overlap or not dashed_first:
		bad.append("mantle_dash: dash first, then the climb, never both")
	if min_col.call("mantle_hit", 10) < 100.0:
		bad.append("mantle_hit: untouchable while climbing")
	if count.call("mantle_off", 11) > 0 or top_y.call("mantle_off") > 2.0:
		bad.append("mantle_off: switched off, no climb")
	# Air jumps (columns 16-17: saved jump left, double jump left). A jump = upward speed
	# jumping by more than 4 m/s from one frame to the next.
	var jumps := func(k: String, from := 0) -> int:
		var rows: Array = t[k]
		var n := 0
		for i in range(maxi(from, 1), rows.size()):
			if float(rows[i][4]) > 4.0 and float(rows[i][4]) - float(rows[i - 1][4]) > 4.0:
				n += 1
		return n
	var jd: Array = t["jump_double"]
	if jumps.call("jump_double") != 2 or jd[30][16] or jd[30][17] or float(jd[30][3]) < 1.0:
		bad.append(["jump_double: a jump, a steered double jump, then nothing", jumps.call("jump_double"), jd[30]])
	if jumps.call("jump_saved") != 2 or jumps.call("jump_saved_off") != 1 or jumps.call("jump_both_off") != 0:
		bad.append(["falling off: saved + double, saved off = one, both off = none",
			jumps.call("jump_saved"), jumps.call("jump_saved_off"), jumps.call("jump_both_off")])
	var kd: Array = t["wallrun_kick_double"]
	if jumps.call("wallrun_kick_double", 60) != 1 or not kd[64][17] or kd[70][17]:
		bad.append(["wallrun_kick_double: the wall gave the double jump back, used after the kick", kd[64], kd[70]])
	# Slide and crouch (columns 9 sliding, 18 height, 19 crouching).
	var hs := func(r: Array) -> float:
		return Vector2(float(r[3]), float(r[5])).length()
	var top_hs := func(k: String, from := 0, to := 9999) -> float:
		var m := 0.0
		var rows: Array = t[k]
		for i in range(from, mini(to, rows.size())):
			m = maxf(m, hs.call(rows[i]))
		return m
	var low_end := func(k: String) -> bool:
		var r: Array = (t[k] as Array).back()
		return r[19] and not r[9] and float(r[18]) < 1.0
	var stand_end := func(k: String) -> bool:
		var r: Array = (t[k] as Array).back()
		return not r[19] and not r[9] and float(r[18]) > 1.7
	if count.call("slide_hold", 9) < 10 or top_hs.call("slide_hold") < 13.0 or not low_end.call("slide_hold"):
		bad.append(["slide_hold: a boosted slide that ends crouched (key held)", count.call("slide_hold", 9), top_hs.call("slide_hold")])
	var sj: Array = t["slide_jump"]
	if not sj[44][9] or not stand_end.call("slide_jump") or hs.call(sj[47]) < hs.call(sj[44]) + 1.0:
		bad.append(["slide_jump: jumping out of a slide stands you up with a speed bonus", hs.call(sj[44]), hs.call(sj[47])])
	if count.call("slide_release", 9) < 5 or not stand_end.call("slide_release"):
		bad.append("slide_release: let go, you stand up")
	var boosts := 0
	var st: Array = t["slide_twice"]
	for i in range(1, st.size()):
		if hs.call(st[i]) > hs.call(st[i - 1]) + 3.0:
			boosts += 1
	if boosts != 1 or count.call("slide_twice", 9) < 10:
		bad.append(["slide_twice: the second slide (too soon) gets no boost", boosts])
	var ss: Array = t["slide_steer"]
	if not ss[60][9] or float(ss[60][3]) < 0.5:
		bad.append(["slide_steer: a slide steers toward the keys", ss[60]])
	if count.call("crouch_walk", 19) < 20 or count.call("crouch_walk", 9) > 0 or top_hs.call("crouch_walk", 15, 44) > 3.6 or not stand_end.call("crouch_walk"):
		bad.append(["crouch_walk: crouched (no slide), slow, stands up when let go", top_hs.call("crouch_walk", 15, 44)])
	var cj: Array = t["crouch_jump"]
	if not cj[14][19] or not stand_end.call("crouch_jump") or jumps.call("crouch_jump") != 1:
		bad.append("crouch_jump: jumping from a crouch stands you up")
	var dh: Array = t["slide_downhill"]
	if count.call("slide_downhill", 9) < 20 or top_hs.call("slide_downhill", 40) < hs.call(dh[30]) + 2.0:
		bad.append(["slide_downhill: a slide speeds up downhill", hs.call(dh[30]), top_hs.call("slide_downhill", 40)])
	# Wall-run (columns 14-15: wall-running, the wall's normal x; the wall is on your right).
	var wr: int = count.call("wallrun_run", 14)
	if wr < 40 or wr > 90 or not (t["wallrun_run"] as Array).any(func(r: Array) -> bool: return r[14] and float(r[15]) < -0.9):
		bad.append(["wallrun_run: runs along the wall", wr])
	var kicked := func(k: String, from: int) -> bool:
		var rows: Array = t[k]
		for i in range(from, rows.size()):
			if float(rows[i][3]) < -3.0 and float(rows[i][4]) > 4.0:
				return true
		return false
	if count.call("wallrun_kick", 14) == 0 or not kicked.call("wallrun_kick", 50):
		bad.append("wallrun_kick: runs, then jumps off away from the wall")
	if count.call("wallrun_still_kick", 14) > 0 or not kicked.call("wallrun_still_kick", 20):
		bad.append("wallrun_still_kick: no run when not moving along it, still kicks off")
	var wm: Array = t["wallrun_mantle"]
	var ran_then_climbed := false
	for i in range(1, wm.size()):
		ran_then_climbed = ran_then_climbed or (wm[i - 1][14] and wm[i][11])
	if not ran_then_climbed or top_y.call("wallrun_mantle") < 4.5:
		bad.append(["wallrun_mantle: from the wall-run straight into a ledge climb", ran_then_climbed, top_y.call("wallrun_mantle")])
	for pair in [["wallrun_slam", 8], ["wallrun_dash", 7]]:
		var k: String = pair[0]
		var col: int = pair[1]
		var both := (t[k] as Array).any(func(r: Array) -> bool: return r[14] and r[col])
		if count.call(k, 14) == 0 or count.call(k, col) == 0 or both:
			bad.append(k + ": wall-runs, then the move takes over (never both)")
	var o: Dictionary = t["outcomes"][0]
	if float(o["perfect"][0]) != 100.0 or float(o["perfect"][1]) != 1.0 or float(o["late"][0]) >= 100.0 or float(o["souls_iframes"][0]) != 100.0 or float(o["souls_charges"]) != 1.0:
		bad.append(["dodges", o])
	return bad


func _move_trace_checks(player) -> void:
	var p = player
	var spot := Vector3(700, 0.05, 700)
	var high := Vector3(700, 7.0, 700)
	var traces := {}
	# Dash: on the ground forward, twice in a row (both charges), then recharging.
	traces["dash_ground_twice"] = await _mt_run(p, spot, 110, [[0, "press", "move_forward"], [5, "press", "dash"], [7, "release", "dash"], [20, "press", "dash"], [22, "release", "dash"], [26, "press", "dash"], [28, "release", "dash"]])
	# Dash with no keys held: straight ahead. And sideways.
	traces["dash_still"] = await _mt_run(p, spot, 40, [[3, "press", "dash"], [5, "release", "dash"]])
	traces["dash_strafe"] = await _mt_run(p, spot, 40, [[0, "press", "move_left"], [3, "press", "dash"], [5, "release", "dash"]])
	# In the air: jump, dash, fall; and a slam pressed during that air dash (refused).
	traces["dash_air"] = await _mt_run(p, spot, 70, [[0, "press", "move_forward"], [2, "press", "jump"], [4, "release", "jump"], [14, "press", "dash"], [16, "release", "dash"], [16, "press", "slide"], [18, "release", "slide"]])
	# Slam from high up: plain, then holding slide (turns the fall into a slide), then with
	# keys held at landing, then a dash cancelling it half-way, then a jump pressed mid-slam.
	traces["slam_plain"] = await _mt_run(p, high, 50, [[2, "press", "slide"], [4, "release", "slide"]])
	traces["slam_slide"] = await _mt_run(p, high, 60, [[0, "press", "move_forward"], [3, "press", "slide"]])
	traces["slam_slide_strafe"] = await _mt_run(p, high, 60, [[3, "press", "slide"], [8, "press", "move_right"]])
	traces["slam_dash_cancel"] = await _mt_run(p, high + Vector3.UP * 6.0, 60, [[0, "press", "move_forward"], [2, "press", "slide"], [4, "release", "slide"], [8, "press", "dash"], [10, "release", "dash"]])
	traces["slam_jump"] = await _mt_run(p, high, 50, [[2, "press", "slide"], [4, "release", "slide"], [8, "press", "jump"], [10, "release", "jump"]])
	# A launch (jump pad) mid-dash ends the dash.
	traces["dash_launched"] = await _mt_run(p, spot, 40, [[0, "press", "move_forward"], [3, "press", "dash"], [5, "release", "dash"]],
		func(f: int) -> void:
			if f == 6:
				p.launch(Vector3(0, 9, 0)))
	# Air jumps: the double jump (steered), a third press does nothing; falling off: the saved
	# jump then the double; each switched off.
	var twice := [[0, "press", "move_forward"], [2, "press", "jump"], [4, "release", "jump"], [20, "press", "move_right"], [22, "press", "jump"], [24, "release", "jump"], [40, "press", "jump"], [42, "release", "jump"]]
	traces["jump_double"] = await _mt_run(p, spot, 70, twice)
	var fall_presses := [[15, "press", "jump"], [17, "release", "jump"], [30, "press", "jump"], [32, "release", "jump"]]
	traces["jump_saved"] = await _mt_run(p, high, 50, fall_presses)
	_mt_set_jumps(p, false, true)
	traces["jump_saved_off"] = await _mt_run(p, high, 50, fall_presses)
	_mt_set_jumps(p, false, false)
	traces["jump_both_off"] = await _mt_run(p, high, 50, fall_presses)
	_mt_set_jumps(p, true, true)
	# Slide and crouch (one key: fast = slide, slow = crouch).
	var run := [[0, "press", "move_forward"]]
	traces["slide_hold"] = await _mt_run(p, spot, 280, run + [[30, "press", "slide"]])
	traces["slide_jump"] = await _mt_run(p, spot, 80, run + [[30, "press", "slide"], [45, "press", "jump"], [47, "release", "jump"]])
	traces["slide_release"] = await _mt_run(p, spot, 70, run + [[30, "press", "slide"], [45, "release", "slide"]])
	traces["slide_twice"] = await _mt_run(p, spot, 90, run + [[30, "press", "slide"], [38, "release", "slide"], [44, "press", "slide"], [60, "release", "slide"]])
	traces["slide_steer"] = await _mt_run(p, spot, 70, run + [[30, "press", "slide"], [34, "press", "move_right"]])
	traces["crouch_walk"] = await _mt_run(p, spot, 70, [[3, "press", "slide"], [10, "press", "move_forward"], [45, "release", "slide"]])
	traces["crouch_jump"] = await _mt_run(p, spot, 50, [[3, "press", "slide"], [15, "press", "jump"], [17, "release", "jump"]])
	# Downhill: a 10° ramp (high end behind you), a slide speeds up on it.
	var ramp := _test_box(spot + Vector3(20, 2.6, -12), Vector3(6, 0.5, 34))
	ramp.rotation.x = deg_to_rad(-10.0)
	await physics_frame
	traces["slide_downhill"] = await _mt_run(p, spot + Vector3(20, 5.9, 2), 110, run + [[25, "press", "slide"]])
	ramp.queue_free()
	await physics_frame
	# Mantle: a 2.2 m ledge (too high to jump onto) 2 m ahead, there only for these runs.
	var ledge := _test_box(spot + Vector3(0, 1.05, -4), Vector3(4, 2.2, 4))
	await physics_frame
	var climb := [[0, "press", "move_forward"], [0, "press", "jump"], [25, "release", "jump"], [34, "release", "move_forward"]]
	traces["mantle_jump"] = await _mt_run(p, spot, 70, climb)
	traces["mantle_run_in"] = await _mt_run(p, spot + Vector3(0, 0, 8), 90, [[0, "press", "move_forward"], [42, "press", "jump"], [60, "release", "jump"], [66, "release", "move_forward"]])
	traces["mantle_dash"] = await _mt_run(p, spot + Vector3(0, 0, 4), 70, [[0, "press", "move_forward"], [2, "press", "jump"], [4, "release", "jump"], [14, "press", "dash"], [16, "release", "dash"], [50, "release", "move_forward"]])
	var hit_once := [false]
	traces["mantle_hit"] = await _mt_run(p, spot, 70, climb,
		func(_f: int) -> void:
			if _mt_mantling(p) and not hit_once[0]:
				hit_once[0] = true
				p.take_hit(20.0, Vector3.FORWARD, "test"))
	# A jump pad mid-climb doesn't break the climb.
	var launched := [false]
	traces["mantle_launched"] = await _mt_run(p, spot, 70, climb,
		func(_f: int) -> void:
			if _mt_mantling(p) and not launched[0]:
				launched[0] = true
				p.launch(Vector3(0, 9, 0)))
	_mt_set_mantle_on(p, false)
	traces["mantle_off"] = await _mt_run(p, spot, 70, climb)
	_mt_set_mantle_on(p, true)
	ledge.queue_free()
	await physics_frame
	# Wall-run: a long wall on your right (its face 0.6 m away), there only for these runs.
	var wall := _test_box(spot + Vector3(0.8, 4.95, -14), Vector3(0.4, 10, 30))
	await physics_frame
	var along := [[0, "press", "move_forward"], [20, "press", "jump"], [22, "release", "jump"]]
	traces["wallrun_run"] = await _mt_run(p, spot, 110, along)
	traces["wallrun_kick"] = await _mt_run(p, spot, 80, along + [[50, "press", "jump"], [52, "release", "jump"]])
	traces["wallrun_kick_double"] = await _mt_run(p, spot, 90, along + [[50, "press", "jump"], [52, "release", "jump"], [66, "press", "jump"], [68, "release", "jump"]])
	traces["wallrun_still_kick"] = await _mt_run(p, spot, 50, [[0, "press", "move_right"], [2, "press", "jump"], [4, "release", "jump"], [20, "press", "jump"], [22, "release", "jump"]])
	traces["wallrun_slam"] = await _mt_run(p, spot, 80, along + [[50, "press", "slide"], [52, "release", "slide"]])
	traces["wallrun_dash"] = await _mt_run(p, spot, 80, along + [[50, "press", "dash"], [52, "release", "dash"]])
	# A ledge across the wall-run: climb it straight from the wall.
	var cap := _test_box(spot + Vector3(-0.45, 2.25, -9), Vector3(2.1, 4.5, 4))
	await physics_frame
	traces["wallrun_mantle"] = await _mt_run(p, spot, 80, along + [[60, "release", "move_forward"]])
	cap.queue_free()
	await physics_frame
	wall.queue_free()
	await physics_frame
	# Hits: one in the first moments of a dash (a perfect dodge: no damage, the dash back), one
	# later in the dash (hurts), and with Souls rules one inside the dash's untouchable time.
	var outcome := {}
	await _mt_reset(p, spot)
	var dodges := [0, 0]
	var c1: Callable = func() -> void: dodges[0] += 1
	var c2: Callable = func() -> void: dodges[1] += 1
	p.dodged.connect(c1)
	p.perfect_dodged.connect(c2)
	Input.action_press("dash")
	await _frames(2)
	Input.action_release("dash")
	var before_hit: float = _mt_charges(p)
	p.take_hit(20.0, Vector3.FORWARD, "test")
	outcome["perfect"] = [p.health, snappedf(_mt_charges(p) - before_hit, 0.01), dodges.duplicate()]
	await _mt_reset(p, spot)
	Input.action_press("dash")
	await _frames(2)
	Input.action_release("dash")
	await _frames(int(p.dash.perfect_dodge_window * 60.0) + 3)
	p.take_hit(20.0, Vector3.FORWARD, "test")
	outcome["late"] = [p.health, dodges.duplicate()]
	p.souls_rules = true
	await _mt_reset(p, spot)
	outcome["souls_charges"] = _mt_charges(p)
	Input.action_press("dash")
	await _frames(2)
	Input.action_release("dash")
	await _frames(int(p.dash.perfect_dodge_window * 60.0) + 2)
	p.take_hit(20.0, Vector3.FORWARD, "test")
	outcome["souls_iframes"] = [p.health, dodges.duplicate()]
	p.souls_rules = false
	p.dodged.disconnect(c1)
	p.perfect_dodged.disconnect(c2)
	await _mt_reset(p, spot)
	root.get_node("MoveTraceFloor").queue_free()
	traces["outcomes"] = [outcome]
	var sane := _mt_sanity(JSON.parse_string(JSON.stringify(traces)))
	_check("move traces: every scenario does what it's for (two dashes, slams land, slide only when held, a dash ends a slam, a launch ends a dash, dodges, mantles climb and are untouchable, wall-runs and kicks, air jumps, slides and crouches)", sane.is_empty(), sane)
	# Compare with the saved run (or save this one).
	var now_json := JSON.stringify(traces)
	if not FileAccess.file_exists(MT_FILE):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/golden"))
		var f := FileAccess.open(MT_FILE, FileAccess.WRITE)
		f.store_string(now_json)
		f.close()
		_check("move traces: recorded (first run; later runs compare against these)", true, traces.keys())
		return
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MT_FILE))
	var now: Dictionary = JSON.parse_string(now_json)   # (through JSON too, so numbers compare alike)
	var diffs := []
	for k: String in saved:
		var a: Array = saved[k]
		var b: Array = now.get(k, [])
		if a.size() != b.size():
			diffs.append([k, "frames", a.size(), b.size()])
			continue
		for i in a.size():
			if str(a[i]) != str(b[i]):
				var worst := 0.0
				if a[i] is Array and b[i] is Array and (a[i] as Array).size() == (b[i] as Array).size():
					for j in (a[i] as Array).size():
						if a[i][j] is float and b[i][j] is float:
							worst = maxf(worst, absf(a[i][j] - b[i][j]))
						elif str(a[i][j]) != str(b[i][j]):
							worst = 999.0
				else:
					worst = 999.0
				if worst > 0.002:
					diffs.append([k, i, a[i], b[i]])
					break
	_check("move traces: every move (dash, slam, mantle, wall-run, air jumps, slide, crouch) moves exactly as recorded (every frame of %d runs) and dodge the same" % saved.size(), diffs.is_empty(), diffs.slice(0, 4))


# Lookups by name (player.get("x"), gun.call("y"), has_method("z")) fail silently when x moves
# or is renamed: get() just returns null. Every such lookup on a receiver we know the type of
# must name something that script (or its engine class) really has. Grow TYPED_RECEIVERS when
# a new kind of thing is looked up by name.
const TYPED_RECEIVERS := {
	"player": "res://scripts/player/player.gd", "_player": "res://scripts/player/player.gd",
	"gun": "res://scripts/weapons/gun.gd",
}


func _gd_files(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and d != "addons":
			_gd_files(dir.path_join(d), out)


func _script_members(path: String) -> Dictionary:
	var out := {}
	var s: Script = load(path)
	var native := s.get_instance_base_type()
	while s != null:
		for p in s.get_script_property_list():
			out[p.name] = true
		for m in s.get_script_method_list():
			out[m.name] = true
		for sg in s.get_script_signal_list():
			out[sg.name] = true
		for k in s.get_script_constant_map():
			out[k] = true
		s = s.get_base_script()
	for p in ClassDB.class_get_property_list(native):
		out[p.name] = true
	for m in ClassDB.class_get_method_list(native):
		out[m.name] = true
	return out


## Scans every script (not addons) for name lookups on TYPED_RECEIVERS that name nothing real.
func _bad_name_lookups(files: Array, texts: Dictionary) -> Array:
	var mem := {}
	for r in TYPED_RECEIVERS:
		mem[r] = _script_members(TYPED_RECEIVERS[r])
	var use := RegEx.create_from_string(r'(?<![\w.])(\w+)\.(get|set|call|call_deferred|has_method)\("(\w+)"')
	var bad: Array = []
	for f in files:
		var lines: PackedStringArray = texts[f].split("\n")
		for i in lines.size():
			if lines[i].strip_edges().begins_with("#"):
				continue
			for m in use.search_all(lines[i]):
				var r := m.get_string(1)
				if mem.has(r) and not mem[r].has(m.get_string(3)):
					bad.append("%s:%d %s.%s(\"%s\")" % [f.get_file(), i + 1, r, m.get_string(2), m.get_string(3)])
	return bad


func _name_lookup_checks() -> void:
	var files: Array = []
	_gd_files("res://scripts", files)
	_gd_files("res://tests", files)
	var texts := {}
	var looked := 0
	for f in files:
		texts[f] = FileAccess.get_file_as_string(f)
		for r in TYPED_RECEIVERS:
			looked += texts[f].count(r + ".get(\"") + texts[f].count(r + ".call(\"") + texts[f].count(r + ".has_method(\"")
	var bad := _bad_name_lookups(files, texts)
	# The checker itself: today's real bug (the slam field moved off the player) is caught.
	var planted := {"res://planted.gd": "\tvar s := player.get(\"last_slam_frame\")\n\tgun.call(\"view\")\n"}
	var caught := _bad_name_lookups(["res://planted.gd"], planted)
	_check("names: every by-name lookup on the player/gun names something real (checker catches a moved field)",
		bad.is_empty() and caught.size() == 1 and looked > 20, [bad, caught, looked])
	# Everything else in the game code: lookups on things of many kinds (a hit handed to
	# whatever got hit, "interact", the online hooks) must still name something that some
	# script or the engine really has, so a rename on one side can't go quiet.
	var game: Array = files.filter(func(f: String) -> bool: return f.begins_with("res://scripts/"))
	var known := _known_names(game, texts)
	var loose := _unknown_lookups(game, texts, known)
	var planted2 := {"res://planted.gd": "\tt.call(\"take_hitt\", 5.0)\n\tif n.has_method(\"net_spawnn\"):\n\tvar k = d.get(\"nothing_like_it\", 0)\n\tadd.call(\"brute\")\n\tt.call(\"take_hit\", 5.0)\n"}
	var caught2 := _unknown_lookups(["res://planted.gd"], planted2, known)
	_check("names: every other by-name lookup in the game names something real (checker catches a renamed hit/hook)",
		loose.is_empty() and caught2.size() == 2, [loose, caught2])


## Receivers that aren't objects: lambdas (x.call("arg") passes "arg") and Dictionaries read
## without a default (d.get("key")). A new one of those goes here.
const NOT_LOOKUPS := ["add", "both", "bf", "spec", "data", "target", "info", "l", "f", "m", "e2", "_engine_settings", "_overrides", "Engine"]


## Every name the game's scripts declare (func, var, signal, const, enum values aside) plus
## every engine class member.
func _known_names(files: Array, texts: Dictionary) -> Dictionary:
	var out := {}
	var decl := RegEx.create_from_string(r'\b(?:func|var|signal|const)\s+(\w+)')
	for f in files:
		for m in decl.search_all(texts[f]):
			out[m.get_string(1)] = true
	for c in ClassDB.get_class_list():
		for p in ClassDB.class_get_property_list(c, true):
			out[p.name] = true
		for mm in ClassDB.class_get_method_list(c, true):
			out[mm.name] = true
		for s in ClassDB.class_get_signal_list(c, true):
			out[s.name] = true
	return out


func _unknown_lookups(files: Array, texts: Dictionary, known: Dictionary) -> Array:
	var use := RegEx.create_from_string(r'(?<![\w.])(\w+|\))\.(get|set|call|call_deferred|has_method)\("(\w+)"\s*([,)])')
	var bad: Array = []
	for f in files:
		var lines: PackedStringArray = texts[f].split("\n")
		for i in lines.size():
			if lines[i].strip_edges().begins_with("#"):
				continue
			for m in use.search_all(lines[i]):
				var how := m.get_string(2)
				if NOT_LOOKUPS.has(m.get_string(1)) or (how == "get" and m.get_string(4) == ","):
					continue   # a lambda, or a Dictionary read with a default
				if not known.has(m.get_string(3)):
					bad.append("%s:%d %s.%s(\"%s\")" % [f.get_file(), i + 1, m.get_string(1), how, m.get_string(3)])
	return bad


# The shared small-enemy list (Foes / FoeDef): every kind keeps the same contract, so the
# online copies, the encounter director and the Lab need nothing per kind.
func _foe_list_checks(_player) -> void:
	var lab = root.get_node("Lab")
	var net = root.get_node("Net")
	var bad := []
	var ids := {}
	var names := {}
	var sections := {}
	for i in Foes.count():
		var d: FoeDef = Foes.def(i)
		ids[d.id] = true
		sections[d.lab_section] = true
		if d.encounter_name != "":
			names[d.encounter_name] = true
			if Foes.by_encounter_name(d.encounter_name) != d or d.slots.is_empty():
				bad.append([d.id, "encounter name / slots"])
		if d.lab_section == "" or d.lab_tab == "":
			bad.append([d.id, "Lab section / tab"])
		var e: Node3D = d.make()
		if e == null:
			bad.append([d.id, "can't be made"])
			continue
		e.position = Vector3(600 + i * 4, 400, 600)
		root.add_child(e)
		e.set_physics_process(false)
		for m in ["net_status", "net_apply", "net_extra", "net_show"]:
			if not e.has_method(m):
				bad.append([d.id, "no " + m])
		if StringName(str(e.get("kind"))) != d.id or Foes.number_of(e) != i or not e.is_in_group("foes") or not e.is_in_group(String(d.id) + "s") \
				or not ("puppet" in e) or not ("net_id" in e) or not ("encounters_on" in e):
			bad.append([d.id, "kind / groups / online fields"])
		var st: Vector3 = e.call("net_status")
		if st.x != 0.0 or absf(st.y - 1.0) > 0.01:
			bad.append([d.id, "a new one isn't standing at full health", st])
		e.queue_free()
		# A friend's copy, made from the number alone: the same kind, and it doesn't think.
		var p: Node3D = net._make_puppet(i, Vector3(600 + i * 4, 400, 640), 0.0, root)
		if Foes.number_of(p) != i or not bool(p.get("puppet")) or ("respawns" in p and bool(p.get("respawns"))):
			bad.append([d.id, "friend's copy"])
		p.queue_free()
		if d.group_script != null:
			var g: Node3D = d.make_group()
			for k in ["kind", "size", "respawns", "prepare"]:
				if not (k in g):
					bad.append([d.id, "group has no " + k])
			if d.group_lab_section == "":
				bad.append([d.id, "group's Lab section"])
			g.free()
	_check("foes: every enemy kind has its own id, Lab section and encounter name; each is made with the shared online part (kind, groups, status, a friend's copy)",
		ids.size() == Foes.count() and sections.size() == Foes.count() and Foes.def(-1) == null and Foes.def(Foes.count()) == null
		and Foes.number_of(null) == -1 and Foes.number_of(Node3D.new()) == -1 and Foes.by_encounter_name("nope") == null and bad.is_empty(), bad)
	await process_frame
	# The encounter director: a stand-in per kind (and per group), a kind's own switch decides
	# if it's sent, and it makes each kind from the list.
	var enc = load("res://scripts/game/encounters.gd").new()
	enc.enabled = false
	root.add_child(enc)
	var have_all := true
	for d: FoeDef in Foes.all():
		have_all = have_all and enc.templates.has(String(d.id) + "s")
	var charger: FoeDef = Foes.by_encounter_name("charger")
	var on_before: bool = enc._allowed("charger")
	enc.templates[String(charger.id) + "s"].set("encounters_on", false)
	var off_now: bool = not enc._allowed("charger")
	enc.templates[String(charger.id) + "s"].set("encounters_on", true)
	var made: Node3D = enc._make("charger", Vector3(640, 400, 600))
	var made_ok: bool = made != null and Foes.number_of(made) == Foes.all().find(charger) and not bool(made.get("respawns"))
	var pack: Node3D = enc._make("hunters", Vector3(660, 400, 600))
	var pack_ok: bool = pack != null and pack.has_method("alive") and pack.alive().size() == enc.PACK_SIZE
	var turret: Node3D = enc._make("turret", Vector3(680, 400, 600))
	var turret_ok: bool = turret != null and turret.position.is_equal_approx(Vector3(680, 400, 600))
	enc.queue_free()
	# Saved tuning from the old per-kind switches on the encounter director lands on each kind's own.
	var old: Dictionary = lab._moved({"Encounters": {"chargers": false, "turrets": true, "max_active": 4}})
	var migrated: bool = old.get("Chargers", {}).get("encounters_on") == false and old.get("Turrets", {}).get("encounters_on") == true \
		and old.get("Encounters", {}) == {"max_active": 4}
	_check("foes: the encounter director has every kind's stand-in, sends a kind only while its own switch is on, makes kinds and packs from the list; old switches migrate",
		have_all and on_before and off_now and made_ok and pack_ok and turret_ok and migrated,
		[have_all, on_before, off_now, made_ok, pack_ok, turret_ok, old])
	await process_frame


func _items_checks(player) -> void:
	var items = player.items
	var bomb = items.get_item(&"explosive")
	var flask = items.get_item(&"heal")
	var lab = root.get_node("Lab")
	var IT = load("res://scripts/items/items.gd")
	var hz := float(Engine.physics_ticks_per_second)
	# Every kind: its own id, its own Lab section, a number online that reads back.
	var ids := {}
	var sections_ok := true
	var numbers_ok := true
	for it in items.all():
		ids[it.id] = true
		sections_ok = sections_ok and it.lab_section != "" and lab.current_value(it.lab_section, "charges_max") == it.charges_max
		numbers_ok = numbers_ok and IT.id_of_number(IT.number_of(it)) == it.id
	_check("items: every kind is on the player, with its own id, Lab section and online number",
		items.all().size() == IT.KINDS.size() and ids.size() == IT.KINDS.size() and sections_ok and numbers_ok
		and IT.number_of(null) == 0 and IT.id_of_number(0) == &"" and IT.id_of_number(99) == &"",
		[items.all().size(), ids.keys(), sections_ok, numbers_ok])
	# Lab tuning saved before the move still lands on the new knobs.
	var moved: Dictionary = lab._moved({"Player": {"heals": 5, "fov": 90}, "Explosives": {"throw_cooldown": 0.5}})
	_check("items: old saved Lab knobs (heals on the player, the throw cooldown) load onto the items",
		moved.get("Heal flask", {}).get("charges_max") == 5 and moved.get("Explosives", {}).get("cooldown") == 0.5
		and not moved["Player"].has("heals") and moved["Player"].get("fov") == 90 and not moved["Explosives"].has("throw_cooldown"), moved)
	_put(player, Vector3(-30, 0.05, 40))
	player.rotation.y = PI   # (throws go away from everything)
	await _hitstop_over()   # (a slow-motion left over from earlier tests)
	await _frames(3)
	# The cooldown: a second throw right after the first is refused, one later works.
	bomb.refill()
	var sent := []
	var on_net := func(kind: String, _args: Array) -> void: sent.append(kind)
	bomb.net_event.connect(on_net)
	var first: bool = items.use(&"throw")
	var again: bool = items.use(&"throw")
	var waited := 0   # (game time: a slow-motion from earlier tests stretches it)
	while bomb._cd > 0.0 and waited < 300:
		await physics_frame
		waited += 1
	var later: bool = items.use(&"throw")
	_check("items: the cooldown refuses a use right after one, not after it's over", first and not again and later and waited >= int(bomb.cooldown * hz) - 1, [first, again, later, waited])
	# Charges come back on their own (refill_time).
	await _hitstop_over()
	bomb.charges = 0.0
	for i in 20:
		await physics_frame
	var back: float = bomb.charges
	_check("items: charges come back over time", back > 0.0 and back < 1.0 and back <= 20.0 / hz / bomb.refill_time + 0.01, back)
	for i in 120:   # (let both blasts go off)
		await physics_frame
	await _hitstop_over()
	bomb.net_event.disconnect(on_net)
	_check("items: an item tells friends what it did (the explosive: the throws and the blasts)", sent.count("throw") == 2 and sent.count("blast") == 2, sent)
	# Hands busy: while drinking you can't throw, you're slowed, and bosses see it.
	player.souls_rules = true
	flask.refill()
	bomb.refill()
	player.health = 30.0
	var drank: bool = items.use(&"use")
	var threw: bool = items.use(&"throw")
	var slow: float = items.move_mult()
	var seen: bool = player.is_using_item()
	for i in int(flask.use_time * hz) + 4:
		await physics_frame
	_check("items: while drinking you can't throw, you're slowed, and bosses can see it (then it's over)",
		drank and not threw and is_equal_approx(slow, flask.use_move_mult) and seen and not player.is_using_item() and items.move_mult() == 1.0,
		[drank, threw, slow, seen])
	# A respawn fills every belt.
	bomb.charges = 0.0
	flask.charges = 0.0
	player.respawn()
	_check("items: a respawn fills every item", bomb.charges == float(bomb.charges_max) and flask.charges == float(flask.charges_max), [bomb.charges, flask.charges])
	player.souls_rules = false
	player.health = player.max_health
	await _frames(3)


# Grappling hook: hook a block up high, get reeled in, keep speed on release; a miss comes back.
func _grapple_checks(player) -> void:
	var g = player.grapple
	g.hold_to_hang = false   # the test fires from code, not by holding E
	var box := _test_box(Vector3(-30, 3.75, 18), Vector3(4, 7.5, 4))   # a tower: wall down to the floor
	_put(player, Vector3(-30, 0.05, 30))
	player.rotation.y = 0.0
	player.head.rotation.x = atan2(7.2 - 1.6, 10.0)   # the block's front face
	await _frames(3)
	_check("grapple: crosshair sees the block", g.aim_hit)
	# Swing: after the opening yank the rope holds its length (no W = no reeling).
	g.fire()
	var len_at := -1.0
	var len_end := -1.0
	var max_over := 0.0
	var swung := 0.0
	var rope_verts := -1
	for i in 70:
		await physics_frame
		if g.is_pulling() and g._hooked_t > g.zip_time + 0.05:
			if len_at < 0.0:
				len_at = g._rope_len
			len_end = g._rope_len
			max_over = maxf(max_over, (g.anchor - g._body_point()).length() - g._rope_len)
			swung = maxf(swung, player.velocity.length())
			rope_verts = g._rope_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() if g._rope_mesh.get_surface_count() > 0 else 0
	_check("grapple: the living rope is a bending ribbon while hooked", rope_verts == 58, rope_verts)
	_check("grapple swing: without W the rope keeps its length (and holds you)", len_at > 0.0 and is_equal_approx(len_at, len_end) and max_over < 0.5 and swung > 5.0, [len_at, len_end, max_over, swung])
	g.release()
	_put(player, Vector3(-30, 0.05, 30))
	await _frames(int(g.cooldown * 60.0) + 15)
	Input.action_press("move_forward")   # W reels in
	var start: Vector3 = player.global_position
	var fired: bool = g.fire()
	var hooked := false
	var top := 0.0
	var fastest := 0.0
	var pop := -99.0
	for i in 120:
		await physics_frame
		hooked = hooked or g.is_pulling()
		top = maxf(top, player.global_position.y)
		fastest = maxf(fastest, player.velocity.length())
		if hooked and not g.is_pulling():
			pop = player.velocity.y
			break
	Input.action_release("move_forward")
	var moved: float = Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
	_check("grapple: reels you up to the block", fired and hooked and top > 3.0 and moved > 5.0, [hooked, top, moved])
	_check("grapple: releases near the anchor, keeping speed", not g.is_pulling() and fastest > 15.0, fastest)
	_check("grapple: arriving up a wall pops you up (clear the ledge)", pop >= g.ledge_pop - 1.0, pop)
	# Jump off the rope: upward kick.
	_put(player, Vector3(-30, 0.05, 30))
	await _frames(int(g.cooldown * 60.0) + 15)
	g.fire()
	for i in 30:
		await physics_frame
		if g.is_pulling():
			break
	await _frames(3)
	g.jump_release()
	_check("grapple: jump releases with a kick", not g.is_pulling() and player.velocity.y >= g.jump_release_up - 0.5, player.velocity.y)
	# Feel set, judged synchronously (no physics frame in between): the catch yanks you toward
	# the hook; letting go at the bottom of a swing or the end of a zip slingshots you.
	await _frames(int(g.cooldown * 60.0) + 15)
	var body: Vector3 = g._body_point()
	g._target = null
	g._punch_target = null
	g.anchor = body + Vector3(0, 8, 0)
	g.state = g.FLYING
	g._rope_len = 0.0
	player.velocity = Vector3.ZERO
	g._attach()
	_check("grapple feel: the catch yanks you toward the hook", player.velocity.y >= g.yank - 0.01 and g._snap_t == 0.0, player.velocity)
	player.velocity = Vector3(3, 0, 0)
	var slow: bool = g.sweet_spot()
	player.velocity = Vector3(12, 0, 0)
	var bottom: bool = g.sweet_spot()
	g.anchor = body + Vector3(0, 0, -4)
	player.velocity = Vector3(0, 0, -14)
	var zip_end: bool = g.sweet_spot()
	g._target = box
	g._punch_target = box
	var on_enemy: bool = g.sweet_spot()
	g._target = null
	g._punch_target = null
	_check("grapple feel: sweet spot at a swing's bottom and a zip's end, not slow or on an enemy", bottom and zip_end and not slow and not on_enemy, [bottom, zip_end, slow, on_enemy])
	g.anchor = body + Vector3(0, 8, 0)
	player.velocity = Vector3(12, 0, 0)
	var q_full: float = g.sweet_quality()
	player.velocity = Vector3(12, 0, 0).normalized() * 12.0 * 0.95 + Vector3(0, 12.0 * 0.31, 0)
	var q_part: float = g.sweet_quality()
	_check("grapple feel: the sweet spot is a scale (dead on = full, a bit off = less, not none)", q_full > 0.99 and q_part > 0.1 and q_part < 0.8, [q_full, q_part])
	player.velocity = Vector3(12, 0, 0)
	var n0: int = g.slingshots
	g._hooked_t = 1.0
	player.dash.charges = 0.0
	player.air_jump._left = false
	player.double_jump._left = false
	g.release(true)
	_check("grapple feel: a sweet-spot release slingshots you", g.slingshots == n0 + 1 and player.velocity.length() > 12.0 * (1.0 + g.slingshot_boost) - 0.1 and player.velocity.y > 1.0, player.velocity)
	_check("grapple flow: coming off the rope gives back the air jumps and a dash", player.air_jump.is_ready() and player.double_jump.is_ready() and player.dash.charges >= 1.0, player.dash.charges)
	var hr = load("res://scripts/combat/hit_result.gd").new()
	hr.killed = true
	g._cd = 5.0
	player.hit_confirmed.emit(hr)
	_check("grapple flow: a kill makes the hook ready again", g.cooldown_left() == 0.0, g.cooldown_left())
	# Out of a slide, the ground speed carries into the swing.
	g.anchor = body + Vector3(0, 8, 0)
	g.state = g.FLYING
	g._rope_len = 0.0
	player.sliding = true
	player.velocity = Vector3(10, 0, 0)
	g._attach()
	_check("grapple flow: hooking out of a slide keeps (and adds to) the slide speed", absf(player.velocity.x - 10.0 * g.slide_hook) < 0.01 and not player.sliding, player.velocity)
	# Dash on the rope: a burst along the swing, the rope stays on.
	player.velocity = Vector3.ZERO
	g.do_rope_dash()
	var rd: Vector3 = player.velocity
	var radial: float = absf(rd.dot((g.anchor - g._body_point()).normalized()))
	_check("grapple flow: a rope dash bursts across the rope and stays hooked", rd.length() >= g.rope_dash_speed - 0.1 and radial < 0.1 and g.is_pulling(), [rd, radial])
	# Slam off the rope: keeps half the swing, dives harder.
	player.velocity = Vector3(20, 0, 0)
	player.slam.start()
	_check("grapple flow: a slam off the rope keeps half the swing and dives harder", not g.is_pulling() and absf(player.velocity.x - 10.0) < 0.01 and player.velocity.y < -player.slam.slam_speed - 1.0, player.velocity)
	player.slam.cancel()
	player.slam._extra = 0.0
	player.slide.end_slide()
	player.slide.force_stand()
	player.velocity = Vector3.ZERO
	# A miss (sky) flies out and comes back without hooking.
	box.queue_free()
	_put(player, Vector3(-30, 0.05, 30))
	player.head.rotation.x = deg_to_rad(80)
	await _frames(int(g.cooldown * 60.0) + 15)
	g.fire()
	var ever := false
	for i in 60:
		await physics_frame
		ever = ever or g.is_pulling()
	_check("grapple: a miss comes back", not ever and g.state == g.IDLE, g.state)
	player.head.rotation.x = 0.0
	g.hold_to_hang = true
	_put(player, Vector3(0, 0.05, 34))
	await _frames(5)


func _pause_checks() -> void:
	var pause = root.get_node("Pause")
	var lab = root.get_node("Lab")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	pause._unhandled_input(esc)
	_check("pause: Esc pauses + shows the menu", pause.is_open and paused and pause._root.visible)
	pause._unhandled_input(esc)
	_check("pause: Esc again resumes", not pause.is_open and not paused)
	lab._set_open(true)
	pause._unhandled_input(esc)
	_check("pause: Esc leaves the open Lab alone", not pause.is_open)
	lab._set_open(false)
	pause.set_open(true)
	pause._open_lab()
	_check("pause: Lab button opens the Lab", not pause.is_open and lab.is_open)
	lab._set_open(false)
	await _frames(2)


# Small enemies, one at a time on a private pad (in VERTIGO, its own enemies sent away):
# each kind does its thing; the mortar, the hunter pack, the shield brute's shield.
func _foe_trial_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "play_mode", 6)   # an old save still set to CIRCUIT (removed): opens VERTIGO
	await _frames(12)
	var first_scene := current_scene
	await _frames(30)   # it stays: the save now says VERTIGO, so the Lab doesn't restart it again
	_check("modes: an old save set to a removed hub (CIRCUIT, 6) opens VERTIGO once and the save is fixed", get_first_node_in_group("run").mode == 7 \
		and current_scene.get_node_or_null("Vertigo") != null and current_scene == first_scene and lab.effective_play_mode() == 7,
		[get_first_node_in_group("run").mode, current_scene == first_scene, lab.effective_play_mode()])
	lab.set_value("Encounters", "enabled", false)
	await _frames(3)
	var player = get_first_node_in_group("player")
	player.invulnerable = false
	player.max_health = 1000.0
	_test_box(Vector3(300, -0.5, 0), Vector3(60, 1, 60))
	var made := {}
	for d in load("res://scripts/enemies/foes.gd").all():   # (by path: Foes uses autoloads)
		if String(d.id) in ["rusher", "lancer", "wisp", "mortar", "bulwark"]:
			var c: Node3D = d.make()
			c.position = Vector3(300 + made.size() * 4.0, 0.05, -40)
			current_scene.add_child(c)
			made[String(d.id)] = c
	await physics_frame
	for c in made.values():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	_check("foes: one of each kind made from its file, on the pad", made.size() == 5, made.keys())
	# One at a time on the pad: does it hurt you within a few seconds?
	var rusher = made["rusher"]
	var lost: float = await _foe_trial(rusher, player, Vector3(300, 0.05, -10), 120)
	var lost_src: String = player.last_hurt_source
	var lancer = made["lancer"]
	var beam: float = await _foe_trial(lancer, player, Vector3(300, 0.05, -25), 130)
	var beam_src: String = player.last_hurt_source
	_check("foes: charger runs in and lunges, sniper's beam lands", lost > 0.0 and lost_src == "charger" \
		and beam > 0.0 and beam_src == "sniper", [lost, lost_src, beam, beam_src])
	var wisp = made["wisp"]
	wisp._t = 0.6
	await _foe_trial(wisp, player, Vector3(300, 5, -14), 60)
	var shots := get_nodes_in_group("projectiles").filter(func(n): return n.get("label") == "floater")
	_check("foes: floater shoots", shots.size() > 0)
	_clear("projectiles")
	# Mortar: lobs a shell with a landing circle that hurts you in the open; a roof over you
	# takes it; right next to it, it can't fire and shuffles away.
	var mortar = made["mortar"]
	mortar.lead = 0.0
	mortar.spread = 0.0
	mortar._t = 0.3
	var marked := false
	mortar.process_mode = Node.PROCESS_MODE_INHERIT
	mortar.global_position = Vector3(300, 0.05, -20)
	mortar.home = mortar.global_position
	mortar.velocity = Vector3.ZERO
	_put(player, Vector3(300, 0.05, 0))
	player.health = 1000.0
	mortar.aggro = true
	for i in 200:
		await physics_frame
		for s in get_nodes_in_group("mortar_shells"):
			marked = marked or (s._marker != null and is_instance_valid(s._marker))
		if player.health < 1000.0:
			break
	_check("mortar: lobs a shell with a landing circle, it hurts you in the open", mortar.shells >= 1 and marked \
		and player.health < 1000.0 and player.last_hurt_source == "mortar", [mortar.shells, marked, player.health, player.last_hurt_source])
	var roof = _test_box(Vector3(300, 3.2, 0), Vector3(6, 0.4, 6))
	await _frames(40)
	_put(player, Vector3(300, 0.05, 0))
	player.health = 1000.0
	var fired0: int = mortar.shells
	mortar._t = 0.3
	for i in 160:
		await physics_frame
	_check("mortar: a roof over you takes the shell", mortar.shells > fired0 and player.health == 1000.0, [mortar.shells - fired0, player.health])
	roof.queue_free()
	_clear("mortar_shells")
	mortar.global_position = Vector3(300, 0.05, -4)
	mortar.velocity = Vector3.ZERO
	_put(player, Vector3(300, 0.05, 0))
	var fired1: int = mortar.shells
	mortar._t = 0.3
	await _frames(45)
	_check("mortar: too close, it can't fire and shuffles away", mortar.shells == fired1 \
		and mortar.global_position.distance_to(player.global_position) > 4.5, [mortar.shells - fired1, mortar.global_position.distance_to(player.global_position)])
	mortar.process_mode = Node.PROCESS_MODE_DISABLED
	player.health = 1000.0
	# Hunter pack: one notices you = all do; they ring you and only one goes in at a time;
	# its lunge hurts; hit one and it hops aside (dropping its turn); lose one and the rest
	# hang back wider.
	var pk = load("res://scripts/enemies/foes/hunter_pack.gd").new()
	pk.size = 3
	pk.position = Vector3(300, 0, -15)
	current_scene.add_child(pk)
	await physics_frame
	_put(player, Vector3(300, 0.05, 0))
	player.health = 1000.0
	pk.members[0].aggro = true
	await _frames(10)
	var all_on: bool = pk.members.all(func(m): return m.aggro)
	var most := 0
	for i in 420:
		await physics_frame
		var n := 0
		for m in pk.members:
			if m.state in [m.S.RUN_IN, m.S.WINDUP, m.S.LUNGE]:
				n += 1
		most = maxi(most, n)
	_check("hunters: one notices = the pack does; one goes in at a time; its lunge hurts", all_on and most == 1 \
		and pk.strikes >= 2 and player.health < 1000.0 and player.last_hurt_source == "hunter", [all_on, most, pk.strikes, player.health, player.last_hurt_source])
	var h = null
	for i in 120:
		for m in pk.members:
			if m.state == m.S.CIRCLE and m._dodge_cd <= 0.0:
				h = m
		if h != null:
			break
		await physics_frame
	var was: Vector3 = h.global_position
	h.take_hit(5.0, h.global_position + Vector3.UP)
	var dodged: bool = h.state == h.S.DODGE and pk.striker != h
	await _frames(20)
	_check("hunters: hit one and it hops aside", dodged and h.global_position.distance_to(was) > 1.0, [dodged, h.global_position.distance_to(was)])
	var r0: float = pk.slot_for(pk.members[1], Vector3.ZERO).length()
	pk.members[0].take_hit(1000.0, pk.members[0].global_position + Vector3.UP * 0.5)
	await physics_frame
	var r1: float = pk.slot_for(pk.members[1], Vector3.ZERO).length()
	_check("hunters: lose one and the rest circle wider for a while", pk._wary > 0.0 and r1 > r0 * 1.3 and pk.striker == null, [r0, r1])
	pk.queue_free()
	player.health = 1000.0
	# Shield brute: front hits barely land, back hits do, a slam staggers, a parry drops the shield.
	var brute = made["bulwark"]
	brute.global_position = Vector3(300, 0.05, -6)
	brute.rotation.y = 0.0   # faces -z
	_put(player, Vector3(300, 0.05, -12))
	await physics_frame
	var at: Vector3 = brute.global_position + Vector3.UP
	var front = brute.take_hit(20.0, at)
	_put(player, Vector3(300, 0.05, 0))
	var back = brute.take_hit(20.0, at)
	_put(player, Vector3(300, 0.05, -12))
	player.slam.last_slam_frame = Engine.get_physics_frames()
	var slam = brute.take_hit(20.0, at)
	player.slam.last_slam_frame = -1
	var staggered: bool = brute.state == brute.S.STAGGER
	brute.state = brute.S.IDLE
	var up_before: bool = brute.shield_up()
	brute.take_parry_hit(10.0, at)
	_check("foes: shield brute blocks the front, not the back; slam staggers; parry breaks the shield", front.armored \
		and not back.armored and not slam.armored and slam.damage > back.damage and staggered and up_before and not brute.shield_up(),
		[front.armored, back.armored, slam.damage, back.damage, staggered, brute.shield_up()])
	for c in made.values():
		c.queue_free()
	player.max_health = 100.0
	player.health = 100.0
	lab.set_value("Encounters", "enabled", null)
	lab.set_value("Lab", "play_mode", null)
	await _frames(8)


func _hub_door_checks(hub: String) -> void:
	var space: PhysicsDirectSpaceState3D = get_first_node_in_group("player").get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule
	q.collision_mask = 1
	var bad: Array = []
	for d in get_nodes_in_group("portals") + get_nodes_in_group("reserved_doors"):
		var at: Vector3 = d.exit_point()
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 1.0, 1)
		q.transform = Transform3D(Basis(), at + Vector3.UP * 1.0)
		if space.intersect_ray(ray).is_empty() or not space.intersect_shape(q, 1).is_empty():
			bad.append("%s %s" % [d.name, at])
	_check(hub + " doors: floor and headroom where you come out of every door", bad.is_empty(), bad)
	# Console "goto <boss>": in front of that door, looking at it (it's what E would use).
	var cmds = root.get_node("Lab/ConsoleCommands")
	var player = get_first_node_in_group("player")
	var at_all := true
	var why := []
	for t: String in cmds.goto_tokens():
		var went: bool = cmds.cmd_goto(t)
		at_all = at_all and went
		await _frames(3)
		var door = get_nodes_in_group("portals").filter(func(d): return d.title == t)[0]
		at_all = at_all and player.interactor.current == door
		why.append([t, went, player.interactor.current, player.global_position])
	_check(hub + " console: goto <boss> stands you at that door, looking at it; a boss not here says so", at_all \
		and cmds.goto_tokens().size() == get_nodes_in_group("portals").size() and not cmds.cmd_goto("nobody"), why)


## A level's lava field (LavaPool): standing in it burns you and bounces you up, and the HUD
## says LAVA! meanwhile; on an island inside it (`safe`) nothing burns and the HUD is quiet;
## it's drawn with the shared lava shader (Lab > Look > lava_shader off: the old flat
## orange; embers switch off too); the navmesh has no floor over it (walkers go round).
func _lava_field_checks(tag: String, lvl, hot: Vector3, safe: Vector3) -> void:
	var player = get_first_node_in_group("player")
	var lab = root.get_node("Lab")
	var look = root.get_node("Look")
	var pool = null
	for l in lvl.lava_pools:
		if l.contains(hot):
			pool = l
	if pool == null:
		_check(tag + ": a lava field at %s" % hot, false)
		return
	var inv: bool = player.invulnerable
	player.invulnerable = false
	var hp0: float = player.max_health
	player.health = hp0
	_put(player, hot)
	var bounced := false
	var warned := false
	for i in 20:
		await physics_frame
		bounced = bounced or player.velocity.y > 3.0
		warned = warned or pool.danger_under_player() == 2
	var burned: bool = player.health < hp0 and player.last_hurt_source == "lava"
	player.health = hp0
	_put(player, safe)
	var quiet := true
	var landed := false
	for i in 60:   # at least 20 frames on the island; up to 60 to settle (an earlier hit-pause can still slow time)
		await physics_frame
		quiet = quiet and pool.danger_under_player() == 0
		landed = landed or player.is_on_floor()
		if landed and i >= 20:
			break
	var safe_ok: bool = quiet and player.health == hp0 and landed
	_check(tag + ": lava burns and bounces, HUD warns; an island in it is safe", burned and bounced and warned and safe_ok,
		[burned, bounced, warned, quiet, landed, player.health, player.global_position])
	var shader: bool = pool.surfaces.all(func(s): return s.material_override == look.lava_material()) and look.lava_material() is ShaderMaterial
	lab.set_value("Look", "lava_shader", false)
	lab.set_value("Look", "lava_embers", false)
	var flat: bool = pool.surfaces.all(func(s): return s.material_override is StandardMaterial3D) and pool.embers.all(func(e): return not e.emitting)
	lab.set_value("Look", "lava_shader", null)
	lab.set_value("Look", "lava_embers", null)
	var back: bool = pool.surfaces.all(func(s): return s.material_override is ShaderMaterial) and pool.embers.all(func(e): return e.emitting) \
		and lab.knob_doc("Look", "lava_shader") != ""
	for i in 900:
		if lvl.nav_ready:
			break
		await physics_frame
	var near: Vector3 = NavigationServer3D.map_get_closest_point(lvl.nav_region.get_navigation_map(), hot)
	var off_nav: float = Vector2(near.x - hot.x, near.z - hot.z).length()
	_check(tag + ": lava drawn with the shared shader (Lab switch: old look, embers off); no navmesh on it", shader and flat and back \
		and lvl.nav_ready and (off_nav > 1.5 or near.y > hot.y + 0.8), [shader, flat, back, lvl.nav_ready, near])
	player.invulnerable = inv
	player.health = player.max_health


## VERTIGO: the tall hub. Nine boss doors + two sealed ones, spawn on the street, the
## model city, updrafts (lift, top out, give air jumps back, Lab switch), time per height
## band, and a trip out of a door and back.
func _vertigo_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "play_mode", 7)
	await _frames(12)
	var lvl = current_scene.get_node_or_null("Vertigo")
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	_check("vertigo: built, nine boss doors, two sealed, no boss", lvl != null and get_nodes_in_group("portals").size() == 9 \
		and get_nodes_in_group("reserved_doors").size() == 2 and get_nodes_in_group("boss").is_empty(),
		[lvl, get_nodes_in_group("portals").size(), get_nodes_in_group("reserved_doors").size()])
	_check("vertigo: you start on the street, the spire's room holds the model city", player.is_on_floor() and absf(player.global_position.y) < 0.3 \
		and lvl.get_node("ModelCity").get_child_count() > 5, [player.global_position])
	lab.set_value("Encounters", "enabled", false)   # quiet while the movement checks run
	await _hub_door_checks("vertigo")
	# Every boss door is open from the start (the user's call, 2026-12-09).
	Progress.beaten.clear()
	var open_now := get_nodes_in_group("portals").filter(func(d): return not d.locked()).map(func(d): return d.title)
	_check("vertigo doors: every boss door is open from the start", open_now.size() == 9 \
		and Modes.LIST.all(func(m): return not m.door_gate), open_now)
	# Findable doors: the four tutorial doors stand in the plaza corners; each door has a beam
	# in its colour (grey while locked) that you see from the spawn; Lab switch hides them.
	var doors: Array = get_nodes_in_group("portals")
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var eye: Vector3 = lvl.spawn + Vector3.UP * 1.7
	var beams_ok := true
	var unseen := []
	for d in doors:
		var b: MeshInstance3D = d.get_node_or_null("Beam")
		var want: Color = Color(0.55, 0.55, 0.6) if d.locked() else d.color.darkened(0.1)
		beams_ok = beams_ok and b != null and b.visible and b.material_override.albedo_color.to_html(false) == want.to_html(false)
		var seen := false   # some stretch of the beam is in sight
		for h in [10.0, 20.0, 30.0, 45.0, 60.0]:
			var p: Vector3 = d.global_position + Vector3.UP * (d.H + h)
			seen = seen or space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, p, 1)).is_empty()
		if not seen:
			unseen.append(d.title)
	var plaza: bool = ["bonk", "spindl", "molto", "gloop"].all(func(t):
		var d = doors.filter(func(x): return x.title == t)[0]
		return absf(d.global_position.x) < 25.0 and absf(d.global_position.z) < 25.0 and d.global_position.y < 0.5)
	lab.set_value("Lab", "door_beacons", false)
	var hidden: bool = doors.all(func(d): return not d.get_node("Beam").visible)
	lab.set_value("Lab", "door_beacons", null)
	var shown: bool = doors.all(func(d): return d.get_node("Beam").visible)
	var bonk_beam = doors.filter(func(x): return x.title == "bonk")[0].get_node("Beam")
	var faint: float = bonk_beam.material_override.albedo_color.a
	lab.set_value("Lab", "door_beacon_strength", 0.9)
	var bold: float = bonk_beam.material_override.albedo_color.a
	lab.set_value("Lab", "door_beacon_strength", null)
	shown = shown and faint <= 0.15 and is_equal_approx(bold, 0.9) and lab.knob_doc("Lab", "door_beacon_strength") != ""
	var sealed_no_beam: bool = get_nodes_in_group("reserved_doors").all(func(d): return d.get_node_or_null("Beam") == null)
	_check("vertigo doors: tutorial four in the plaza corners; a beam in each door's colour (grey locked), every one seen from the spawn; Lab door_beacons off / on (described)",
		beams_ok and unseen.is_empty() and plaza and hidden and shown and sealed_no_beam and lab.knob_doc("Lab", "door_beacons") != "",
		[beams_ok, unseen, plaza, hidden, shown, sealed_no_beam])
	var enc_q = current_scene.find_child("Encounters", true, false)
	_check("vertigo doors: quiet zones (no enemy sent in by a door's exit)", doors.all(func(d): return enc_q._quiet(d.exit_point())),
		doors.map(func(d): return d.title))
	# Updraft: carries you up, tops out near its top, gives air jumps back; Lab switch off.
	var u = null
	for c in get_nodes_in_group("updrafts"):
		if c.global_position.is_equal_approx(Vector3(0, 0, 12)):
			u = c
	_put(player, u.global_position + Vector3.UP * 0.2)
	player.air_jump._left = false
	player.double_jump._left = false
	await _frames(45)
	var rising: bool = player.global_position.y > 6.0 and player.double_jump.is_ready() and player.air_jump.is_ready()
	await _frames(150)
	var y_top: float = player.global_position.y
	_check("vertigo: an updraft lifts you, gives your air jumps back, lets you float off its top", rising \
		and y_top > u.height - 4.0 and y_top < u.height + 2.5, [rising, y_top, u.height])
	# A slam goes straight through: mid-slam, the updraft leaves your fall speed alone.
	_put(player, u.global_position + Vector3.UP * 12.0)
	await physics_frame
	await physics_frame
	var could: bool = player.slam.can_slam() and u._inside.has(player)
	player.slam.start()
	var vy_before: float = player.velocity.y
	u._physics_process(0.1)
	var vy_after: float = player.velocity.y
	player.slam.cancel()
	_check("vertigo: a slam goes straight through an updraft (the lift leaves its fall speed alone)", could and vy_before < -10.0 \
		and is_equal_approx(vy_after, vy_before), [could, vy_before, vy_after])
	lab.set_value("Updrafts", "enabled", false)
	_put(player, u.global_position + Vector3.UP * 0.2)
	await _frames(30)
	var off_y: float = player.global_position.y
	lab.set_value("Updrafts", "enabled", null)
	_check("vertigo: Lab > Updrafts switch turns them off (and has a description)", off_y < 1.0 and u.enabled \
		and lab.knob_doc("Updrafts", "lift_speed") != "", [off_y])
	var lt: Dictionary = lvl.layer_time
	_check("vertigo: time per height band is counted (street / city / scaffold / sky / air)", lt["city"] > 0.0 and lt["scaffold"] > 0.0 \
		and lt["air"] > 0.0 and lvl.layer_of(0.0) == "street" and lvl.layer_of(40.0) == "sky", lt)
	# Encounters: enemies arrive out of sight, within range, from that part of the map's mix,
	# never more than the cap; the Lab tunes ones already out and ones still to come; the
	# dead are removed (not respawned); off sends them all away.
	var enc = lvl.encounters
	for i in 900:
		if lvl.nav_ready:
			break
		await physics_frame
	_check("vertigo: navmesh bakes, roofs have jump links", lvl.nav_ready and lvl.jump_links.size() >= 15 \
		and lvl.spawn_points.size() > 60, [lvl.nav_ready, lvl.nav_bake_ms, lvl.jump_links.size(), lvl.spawn_points.size()])
	await _vertigo_district_checks(lvl, enc)
	await _vertigo_fog_checks()
	_put(player, Vector3(0, 0.05, 30))
	lab.set_value("Encounters", "spawn_every", 0.1)
	lab.set_value("Encounters", "max_active", 6)
	lab.set_value("Encounters", "enabled", null)
	var most := 0
	for i in 150:
		await physics_frame
		most = maxi(most, enc.active())
	var bad: Array = []
	for h: Dictionary in enc.history:
		var pool: Dictionary = enc.POOLS[h["district"]]
		if h["seen"] or h["distance"] < enc.min_distance or h["distance"] > enc.max_distance or not pool.has(h["kind"]) \
				or not (h["slot"] in Foes.by_encounter_name(h["kind"]).slots):
			bad.append(h)
	_check("vertigo: enemies arrive out of sight, in range, from the district's mix, up to the cap", enc.history.size() >= 2 \
		and most <= 6 and enc.active() >= 4 and bad.is_empty(), [enc.history.size(), most, enc.active(), bad.slice(0, 2)])
	lab.set_value("Chargers", "run_speed", 3.0)
	var c = enc._make("charger", Vector3(60, 0, 30))
	enc.spawned.append(c)
	var tuned: bool = c.run_speed == 3.0 and get_nodes_in_group("rushers").all(func(r): return r.run_speed == 3.0)
	lab.set_value("Chargers", "run_speed", 5.0)
	tuned = tuned and c.run_speed == 5.0
	lab.set_value("Chargers", "run_speed", null)
	_check("vertigo: the Lab tunes enemies sent in (out now and still to come)", tuned and c.run_speed == 7.5, [c.run_speed])
	# Shared shapes: enemies of a kind share their meshes and eye materials (built once),
	# but each has its own body material, so a hit flashes only the one you hit.
	var c2 = enc._make("charger", Vector3(64, 0, 30))
	enc.spawned.append(c2)
	await physics_frame
	var eyes := func(e) -> Array:
		return e.visual.get_children().filter(func(m): return m is MeshInstance3D and m.mesh is SphereMesh)
	var e1: Array = eyes.call(c)
	var e2: Array = eyes.call(c2)
	var same_meshes: bool = c.body_mesh.mesh == c2.body_mesh.mesh and e1.size() == 4 and e2.size() == 4 \
		and e1[0].mesh == e2[0].mesh and e1[0].material_override == e2[0].material_override
	var own_body: bool = c.body_mesh.material_override != c2.body_mesh.material_override
	c2.take_hit(1.0, c2.global_position + Vector3.UP * 0.5)
	var flash_alone: bool = c2._mat.albedo_color == Color.WHITE and c._mat.albedo_color != Color.WHITE
	var S = load("res://scripts/combat/shapes.gd")
	var cache_ok: bool = S.sphere(0.5) == S.sphere(0.5) and S.sphere(0.5) != S.sphere(0.6) and S.sphere(0.5) != S.sphere(0.5, 32) \
		and S.unshaded(Color.RED) == S.unshaded(Color.RED) and S.unshaded(Color.RED) != S.unshaded(Color.BLUE)
	_check("vertigo: enemies share meshes (built once), each flashes on its own; same size = same mesh, other size = other mesh",
		same_meshes and own_body and flash_alone and cache_ok, [same_meshes, own_body, flash_alone, cache_ok])
	var n0: int = enc.active()
	c.take_hit(10000.0, c.global_position + Vector3.UP * 0.5)
	for i in 400:   # (the kill's hit-pause slows game time for a moment)
		await physics_frame
		if not is_instance_valid(c):
			break
	_check("vertigo: a killed enemy is removed, not respawned", not is_instance_valid(c) and enc.active() <= n0 - 1, [enc.active(), n0])
	lab.set_value("Encounters", "enabled", false)
	await _frames(3)
	_check("vertigo: Encounters off sends them all away", enc.spawned.is_empty() \
		and get_nodes_in_group("critters").all(func(x): return x.is_queued_for_deletion()), [enc.spawned.size()])
	# Online the host's game runs the enemies (they stay there); a friend's own ones leave (they see the host's copies).
	lab.set_value("Encounters", "enabled", null)
	for i in 30:
		await physics_frame
		if enc.active() > 0:
			break
	var back_on: int = enc.active()
	var net = root.get_node("Net")
	net.state = net.State.HOSTING   # (as if hosting; no real connection needed for this)
	await _frames(3)
	var host_keeps: bool = enc.active() > 0
	net.state = net.State.JOINED
	await _frames(3)
	var friend_none: bool = enc.spawned.is_empty() and get_nodes_in_group("critters").all(func(x): return x.is_queued_for_deletion() or x.puppet)
	net.state = net.State.OFFLINE
	_check("vertigo: online the host keeps its enemies, a friend's own leave (they see the host's)", back_on > 0 and host_keeps and friend_none, [back_on, host_keeps, enc.spawned.size()])
	lab.set_value("Encounters", "spawn_every", null)
	lab.set_value("Encounters", "max_active", null)
	# A trip: BONK's kiosk door, then the door back lands you at the kiosk in VERTIGO.
	var went: bool = await _door_enter("DoorBonk")
	var run_node = get_first_node_in_group("run")
	var in_bonk: bool = went and run_node.mode == 0 and run_node.trip
	await _frames(40)
	var back_ok: bool = await _use_door(current_scene.find_child("DoorBack", true, false))
	await _frames(10)
	run_node = get_first_node_in_group("run")
	player = get_first_node_in_group("player")
	_check("vertigo: a door trip comes back to VERTIGO, out of the same door", in_bonk and back_ok and run_node.mode == 7 \
		and player.global_position.distance_to(current_scene.find_child("DoorBonk", true, false).exit_point()) < 1.0, [in_bonk, back_ok, run_node.mode, player.global_position])
	# Touching a door does nothing (doors take E). A gated door opens once the four tutorial bosses
	# are beaten (or the Lab knob): no door is gated now, so one is gated for the check.
	var bonk_door = current_scene.find_child("DoorBonk", true, false)
	bonk_door._armed = 0.0
	_put(player, bonk_door.global_position + Vector3.UP * 0.1)
	await _frames(5)
	var touch_stays: bool = get_first_node_in_group("run").mode == 7
	var pique_door = current_scene.find_child("DoorPique", true, false)
	pique_door.gated = true   # (no door is gated now; the gate itself still works if one ever is)
	Progress.beaten.clear()
	for b: String in ["BONK", "SPINDL", "MOLTO"]:
		Progress.beaten[b] = true
	var shut3: bool = pique_door.locked()
	Progress.beaten["GLOOP"] = true
	var open4: bool = not pique_door.locked()
	Progress.beaten.clear()
	lab.set_value("Lab", "doors_unlocked", true)
	var lab_open: bool = not pique_door.locked()
	lab.set_value("Lab", "doors_unlocked", null)
	var shut_again: bool = pique_door.locked()
	pique_door.gated = false
	_check("vertigo doors: touch does nothing; a gated door opens after BONK/SPINDL/MOLTO/GLOOP (not three), or by the Lab knob",
		touch_stays and shut3 and open4 and lab_open and shut_again and not pique_door.locked(), [touch_stays, shut3, open4, lab_open, shut_again])
	# Dying on a trip also takes you back, out of that door.
	await _door_enter("DoorBonk")
	player = get_first_node_in_group("player")
	var died_in_bonk: bool = get_first_node_in_group("run").mode == 0
	player.invulnerable = false
	player.take_hit(10000.0, Vector3.ZERO, "test")
	await _frames(int(get_first_node_in_group("run").back_after_death * 60.0) + 20)
	run_node = get_first_node_in_group("run")
	player = get_first_node_in_group("player")
	_check("vertigo doors: dying on a trip goes back to VERTIGO at that door", died_in_bonk and run_node.mode == 7 \
		and player.global_position.distance_to(current_scene.find_child("DoorBonk", true, false).exit_point()) < 1.5, [died_in_bonk, run_node.mode, player.global_position])
	player.invulnerable = true
	lab.set_value("Encounters", "enabled", null)
	Progress.clear_trip()
	lab.set_value("Lab", "play_mode", null)
	await _frames(8)


## VERTIGO's districts: the foundry's lava (burns, islands safe, never more
## than a few metres from a way out), the dig (floor 6 m down, out by ramp or updraft), the
## offices (every room reachable on foot, vents only by sliding, skylights to drop through),
## the alley (a clear line end to end), low cover, the water tower (blast jump yes, jump +
## grab no), every enemy spot sane, and the set pieces (placed, respawn, Lab switch, a calm
## spawn, turrets that shoot in range only).
## VERTIGO's haze: on its own copy of the environment (the shared one stays clear, so other
## levels have none), thicker low down, driven live by the Lab's Fog knobs.
func _vertigo_fog_checks() -> void:
	var look = root.get_node("Look")
	var lab = root.get_node("Lab")
	var env: Environment = look.fog_env()
	var we: WorldEnvironment = root.find_children("*", "WorldEnvironment", true, false)[0]
	var shared: Environment = load("res://assets/environment/arena_env.tres")
	_check("vertigo fog: on, on VERTIGO's own environment, the sky left clear; the shared one stays clear",
		env != null and we.environment == env and env.fog_enabled and is_equal_approx(env.fog_density, look.fog_density) \
		and is_equal_approx(env.fog_height_density, look.fog_low) and env.fog_sky_affect == 0.0 and env != shared and not shared.fog_enabled,
		[env, shared.fog_enabled])
	lab.set_value("Look", "fog_density", 0.012)
	var thick: float = env.fog_density
	lab.set_value("Look", "fog", false)
	var off: bool = not env.fog_enabled
	lab.set_value("Look", "fog_density", null)
	lab.set_value("Look", "fog", null)
	_check("vertigo fog: Lab knobs change it live; switch off clears it, back on returns (described)",
		is_equal_approx(thick, 0.012) and off and env.fog_enabled and is_equal_approx(env.fog_density, look.fog_density) \
		and lab.knob_doc("Look", "fog") != "" and lab.knob_doc("Look", "fog_low") != "", [thick, off])


func _vertigo_district_checks(lvl, enc) -> void:
	var player = get_first_node_in_group("player")
	var lab = root.get_node("Lab")
	var map: RID = lvl.nav_region.get_navigation_map()
	var space := root.get_world_3d().direct_space_state
	var ray := func(a: Vector3, b: Vector3) -> Dictionary:
		var q := PhysicsRayQueryParameters3D.create(a, b)
		q.collision_mask = 1
		return space.intersect_ray(q)
	var path_to := func(a: Vector3, b: Vector3) -> bool:   # walkable all the way (the path ends where you asked)
		var p: PackedVector3Array = NavigationServer3D.map_get_path(map, a, b, true)
		return p.size() > 1 and p[-1].distance_to(b) < 1.0 and p[0].distance_to(a) < 1.0
	_check("vertigo: districts by place (pit, offices, alley, foundry)", lvl.district_of(Vector3(50, -6, 0)) == "pit" \
		and lvl.district_of(Vector3(-60, 0, 5)) == "offices" and lvl.district_of(Vector3(10, 0, -85)) == "alley" \
		and lvl.district_of(Vector3(60, 0, 60)) == "foundry" and lvl.district_of(Vector3(-60, 0, 60)) == "sw")

	# Foundry: the lava field check, then "never stranded": every spot in the lava is
	# within 8 m of a way out (a ledge you can jump + grab, 0.4-3.2 m up; the street; an
	# updraft; the sewer hole).
	await _lava_field_checks("vertigo foundry", lvl, Vector3(52, 0.05, 41), Vector3(30, 1.6, 85))
	var outs: Array[Vector3] = []
	for part in lvl.parts:
		var top: float = part["xf"].origin.y + part["size"].y * 0.5
		if top >= 0.4 and top <= 3.2 and part["xf"].basis.is_equal_approx(Basis()):
			var c: Vector3 = part["xf"].origin
			var s: Vector3 = part["size"]
			for fx in [-0.5, 0.0, 0.5]:
				for fz in [-0.5, 0.0, 0.5]:
					outs.append(Vector3(c.x + s.x * fx, 0, c.z + s.z * fz))
	for u in lvl.updrafts:
		outs.append(Vector3(u.global_position.x, 0, u.global_position.z))
	var worst := 0.0
	var worst_at := Vector3.ZERO
	var x := 25.0
	while x < 90.0:
		var z := 25.0
		while z < 88.0:
			var p := Vector3(x, 0, z)
			if lvl.in_lava(p):
				var d := minf(minf(p.x, p.z) - 24.0, 99.0)   # to the street at the foundry's edge
				for o: Vector3 in outs:
					d = minf(d, Vector2(o.x - p.x, o.z - p.z).length())
				if d > worst:
					worst = d
					worst_at = p
			z += 3.0
		x += 3.0
	_check("vertigo foundry: never stranded (every lava spot within 8 m of a ledge, the street or an updraft)", worst <= 8.0, [worst, worst_at])

	# PIQUE's crane stands in the lava: from the island by its mast a hop lands on its first
	# step; from the top step, jump then push forward and you're on the cab at the door.
	var hop := func(from: Vector3, yaw: float, forward_after: int) -> Vector3:
		_put(player, from + Vector3.UP * 0.1)
		player.rotation.y = yaw
		await _frames(6)
		if forward_after == 0:
			Input.action_press("move_forward")
			await _frames(2)
		Input.action_press("jump")
		await _frames(3)
		Input.action_release("jump")
		await _frames(maxi(forward_after - 3, 0))
		Input.action_press("move_forward")
		var left := false
		for f in 100:
			await physics_frame
			if not player.is_on_floor():
				left = true
			elif left:
				break
		Input.action_release("move_forward")
		await _frames(6)
		return player.global_position
	var step1: Vector3 = await hop.call(Vector3(63, 2.0, 59.5), atan2(-0.65, -0.76), 0)
	var cab: Vector3 = await hop.call(Vector3(67.5, 27.0, 63), atan2(1.0, 0.0), 10)
	_check("vertigo foundry: PIQUE's crane: the island by its mast hops onto the first step; the top step gets you onto the cab",
		absf(step1.y - 3.0) < 0.2 and absf(cab.y - 30.0) < 0.2 and absf(cab.x - 63.0) <= 4.0 and absf(cab.z - 63.0) <= 4.0, [step1, cab])

	# The dig: floor 6 m down; a walker gets out up the ramp, you get out on the updraft.
	var floor_hit: Dictionary = ray.call(Vector3(45, -2, 0), Vector3(45, -9, 0))
	var walk_out: bool = path_to.call(Vector3(31, -6, -10), Vector3(31, 0, -18.5))
	_put(player, Vector3(40, -5.9, 0))
	var top_y := -6.0
	for i in 120:
		await physics_frame
		top_y = maxf(top_y, player.global_position.y)
	_check("vertigo dig: floor 6 m down, walkers climb out by the ramp, the updraft carries you out", not floor_hit.is_empty() \
		and absf(floor_hit["position"].y + 6.0) < 0.05 and walk_out and top_y > 4.0, [floor_hit.get("position"), walk_out, top_y])

	# Offices: every room on foot from the plaza; a vent lets a slide through, not a walk;
	# a skylight lets you drop in, the roof round it holds you.
	var rooms_ok := true
	for c: Vector2 in lvl.office_rooms():
		rooms_ok = rooms_ok and path_to.call(Vector3(-19, 0, 0), Vector3(c.x + 2.5, 0, c.y))
	var vent_low: bool = ray.call(Vector3(-72, 0.5, 6.5), Vector3(-68, 0.5, 6.5)).is_empty()
	var vent_high: bool = not ray.call(Vector3(-72, 1.5, 6.5), Vector3(-68, 1.5, 6.5)).is_empty()
	player.rotation.y = -PI * 0.5   # facing +x, at the A | B vent from the A side
	player.head.rotation.x = 0.0
	_put(player, Vector3(-73.5, 0.05, 6.5))
	Input.action_press("move_forward")
	for i in 50:
		await physics_frame
	var walked: float = player.global_position.x
	Input.action_press("slide")
	for i in 60:
		await physics_frame
		if player.global_position.x > -68.0:
			break
	var slid: float = player.global_position.x
	Input.action_release("slide")
	Input.action_release("move_forward")
	await _frames(10)
	var sky: Vector2 = lvl.office_rooms()[0]
	_put(player, Vector3(sky.x, lvl.OFFICE_H + 2.0, sky.y))
	await _frames(50)
	var dropped: float = player.global_position.y
	_put(player, Vector3(sky.x + 4.0, lvl.OFFICE_H + 1.0, sky.y))
	await _frames(40)
	var held: float = player.global_position.y
	_check("vertigo offices: every room reachable on foot; a vent: walk no, slide yes; drop through a skylight, the roof holds",
		rooms_ok and vent_low and vent_high and walked < -70.6 and slid > -68.0 and dropped < 0.5 and absf(held - lvl.OFFICE_H - 0.5) < 0.2,
		[rooms_ok, vent_low, vent_high, walked, slid, dropped, held])

	# Alley: nothing on the middle line, end to end (a straight rail shot), and walkable.
	var clear: bool = ray.call(Vector3(-76, 1.0, lvl.ALLEY_Z), Vector3(72, 1.0, lvl.ALLEY_Z)).is_empty()
	_check("vertigo alley: 148 m straight with nothing in the way, walkable end to end, a perch and a balcony at the ends", clear \
		and path_to.call(Vector3(-70, 0, lvl.ALLEY_Z), Vector3(70, 0, lvl.ALLEY_Z)) and lvl.inside_solid(Vector3(-86.5, 8.5, lvl.ALLEY_Z)) \
		and lvl.inside_solid(Vector3(86.5, 4.5, lvl.ALLEY_Z)), [clear])

	# Low cover: 1.2 m blocks (crouch behind, hop over), ground on both sides.
	var covers: Array = lvl.parts.filter(func(p): return is_equal_approx(p["size"].y, 1.2) and absf(p["xf"].origin.y - 0.6) < 0.01)
	var cover_ok: bool = covers.size() >= 10
	for cv in covers:
		var o: Vector3 = cv["xf"].origin
		var s: Vector3 = cv["size"]
		var side := Vector3(0, 0, s.z * 0.5 + 1.0) if s.x > s.z else Vector3(s.x * 0.5 + 1.0, 0, 0)
		for sgn: float in [-1.0, 1.0]:
			var at: Vector3 = o + side * sgn
			cover_ok = cover_ok and not ray.call(at + Vector3.UP * 2.0, at + Vector3.DOWN * 1.0).is_empty() \
				and ray.call(at + Vector3.UP * 2.0, at + Vector3.DOWN * 1.0)["position"].y > -0.05
	_check("vertigo: low cover (1.2 m) round the plaza and streets, ground on both sides", cover_ok, covers.size())

	# Water tower: from the crate beside it, jump + double jump + grab can't reach its top;
	# with a blast jump in between (shotgun, looking down) you climb onto it.
	var gun = player.gun
	var tw: Vector3 = lvl.TOWER
	var reach_top := func(blast: bool) -> float:
		_put(player, Vector3(tw.x + 6.0, 1.25, tw.z))
		player.rotation.y = PI * 0.5   # facing -x, the tower
		player.head.rotation.x = 0.0
		await _frames(15)
		gun.blast_jumps_left = gun.stats.blast_jumps_in_air
		Input.action_press("move_forward")
		Input.action_press("jump")
		for i in 3:   # held a moment: the player reads it in its own physics step
			await physics_frame
		Input.action_release("jump")
		# 0 taking off, 1 rising, 2 blasted (waiting to rise), 3 rising again, 4 double-jumped
		var stage := 0
		for i in 180:
			await physics_frame
			var vy: float = player.velocity.y
			match stage:
				0:
					if vy > 2.0:
						stage = 1
				1:
					if vy < 0.5:   # the top of the jump: blast, or straight to the double jump
						if blast:
							player.head.rotation.x = -1.45
							await physics_frame   # the camera rig copies the head's pitch once a frame; the gun aims with the camera
							gun.ammo = gun.stats.magazine_size
							gun._cooldown = 0.0
							gun.try_fire()
							player.head.rotation.x = 0.0
							stage = 2
						else:
							Input.action_press("jump")   # double jump, held (reaching for the ledge)
							stage = 4
				2:
					if vy > 2.0:
						stage = 3
				3:
					if vy < 0.5:
						Input.action_press("jump")
						stage = 4
				4:
					if player.is_on_floor():
						break
		Input.action_release("jump")
		Input.action_release("move_forward")
		await _frames(30)
		return player.global_position.y
	gun.switch_to(1)
	await _frames(40)
	var no_blast: float = await reach_top.call(false)
	var with_blast: float = await reach_top.call(true)
	gun.switch_to(0)
	_check("vertigo water tower: jump + double jump + grab falls short, a blast jump gets you on top", no_blast < lvl.TOWER_TOP - 1.0 \
		and absf(with_blast - lvl.TOWER_TOP) < 0.3, [no_blast, with_blast, lvl.TOWER_TOP])

	# Every enemy spot: not inside anything, standing on something (ground and roof), not in
	# lava, in a district with a mix.
	var bad := []
	for sp: Dictionary in lvl.spawn_points:
		var p: Vector3 = sp["pos"]
		var under: Dictionary = ray.call(p + Vector3.UP * 0.5, p + Vector3.DOWN * 0.7)
		if lvl.inside_solid(p + Vector3.UP * 1.0, 0.3) or not enc.POOLS.has(sp["district"]) \
				or (sp["slot"] != "air" and (under.is_empty() or (sp["slot"] == "ground" and lvl.in_lava(p)))):
			bad.append(sp)
	_check("vertigo: every enemy spot clear, standing on something, out of the lava, in a district with a mix", bad.is_empty() \
		and lvl.spawn_points.any(func(s): return s["district"] == "pit") and lvl.spawn_points.any(func(s): return s["district"] == "alley")
		and lvl.spawn_points.any(func(s): return s["district"] == "offices"), [bad.size(), bad.slice(0, 3)])

	# Set pieces: all placed, kinds where they belong, away from the spawn's calm; they come
	# back after dying; the Lab switch takes them away and puts them back.
	lab.set_value("Encounters", "max_active", 0)   # nobody wanders in: only the set pieces
	lab.set_value("Encounters", "enabled", null)
	await _frames(5)
	var placed: bool = enc.fixed_out.size() == enc.fixed.size() and enc.fixed.size() >= 25
	var turrets: Array = enc.fixed_out.filter(func(e): return e.is_in_group("turrets"))
	var cons = current_scene.find_child("Consultant", true, false)
	var spawn_at: Vector3 = lvl.spawn
	var calm := true
	for f: Dictionary in enc.fixed:
		var d: float = minf(f["pos"].distance_to(cons.global_position), f["pos"].distance_to(spawn_at))
		calm = calm and d > cons.quiet_radius and (f["kind"] != "turret" or d > f["range"] + 10.0)
	var line: Array = enc.fixed_out.filter(func(e): return e.is_in_group("rushers") and absf(e.global_position.z - lvl.ALLEY_Z) < 1.0 and e.global_position.x > 60.0)
	_check("vertigo set pieces: all placed (chargers lined up in the alley, 3 turrets), none near the spawn or the Consultant",
		placed and turrets.size() == 3 and line.size() == 4 and calm, [enc.fixed_out.size(), enc.fixed.size(), turrets.size(), line.size(), calm])
	# Door exits are calm: no set piece both sees a door's exit and has it in range (you often
	# come out with low health).
	var sp_space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var watched := []
	for e in enc.fixed_out:
		var r = e.max_range if e.is_in_group("turrets") else e.get("aggro_range")
		if r == null:   # not a hunter (it can't notice you from afar)
			continue
		var reach: float = r
		for d in get_nodes_in_group("portals"):
			var ex: Vector3 = d.exit_point() + Vector3.UP * 1.5
			var from: Vector3 = e.global_position + Vector3.UP * 1.0
			if from.distance_to(ex) < reach:
				var hit: Dictionary = sp_space.intersect_ray(PhysicsRayQueryParameters3D.create(from, ex, 1))
				if hit.is_empty():
					watched.append([e.name, d.title, roundf(from.distance_to(ex))])
	_check("vertigo set pieces: none sees a door's exit within its range", watched.is_empty(), watched)
	# At the spawn for a while, set pieces out: nothing reaches you.
	player.invulnerable = false
	player.health = player.max_health
	_put(player, spawn_at)
	await _frames(240)
	var spawn_calm: bool = player.health == player.max_health
	player.invulnerable = true
	# A turret in range shoots (its shots can be parried), out of range it doesn't.
	var tur = turrets.filter(func(t): return t.global_position.is_equal_approx(Vector3(86, 1.5, 30)))[0]
	tur.fire_interval = 0.3
	tur.windup = 0.1
	var count_shots := func() -> int:   # its shots seen over a second (each is gone once it lands)
		var seen := {}
		tur._timer = 0.2
		for i in 60:
			await physics_frame
			for s in get_nodes_in_group("projectiles"):
				if s.get("source") == tur and s.has_method("parry"):
					seen[s] = true
		return seen.size()
	_clear("projectiles")
	_put(player, Vector3(86, 0.05, 18))
	var near_shots: int = await count_shots.call()
	_clear("projectiles")
	_put(player, Vector3(86, 0.05, -16.5))
	var far_shots: int = await count_shots.call()
	_check("vertigo turrets: in range they shoot (parryable), out of range they don't", near_shots > 0 and far_shots == 0,
		[near_shots, far_shots])
	# Respawn: a set-piece charger comes back at its spot.
	lab.set_value("Chargers", "respawn_time", 0.5)
	var ch = line[0]
	var home: Vector3 = ch.home
	ch.take_hit(10000.0, ch.global_position + Vector3.UP * 0.5)
	var died: bool = ch.health.is_dead
	for i in 300:
		await physics_frame
		if is_instance_valid(ch) and not ch.health.is_dead:
			break
	var back: bool = is_instance_valid(ch) and not ch.health.is_dead and ch.global_position.distance_to(home) < 2.0
	lab.set_value("Chargers", "respawn_time", null)
	lab.set_value("Encounters", "set_pieces", false)
	await _frames(3)
	var gone: bool = enc.fixed_out.is_empty() and get_nodes_in_group("turrets").is_empty()
	lab.set_value("Encounters", "set_pieces", null)
	await _frames(3)
	var again: bool = enc.fixed_out.size() == enc.fixed.size()
	_check("vertigo set pieces: the spawn stays calm; a killed one comes back at its spot; Lab switch off / on (and described)",
		spawn_calm and died and back and gone and again and lab.knob_doc("Encounters", "set_pieces") != "",
		[spawn_calm, player.health, died, back, gone, again])
	lab.set_value("Encounters", "enabled", false)
	lab.set_value("Encounters", "max_active", null)
	await _frames(3)


## A small code-built level far off: street, a 6 m roof, a jump link between them (navmesh
## baked). Returns it once the navmesh is ready.
func _leap_level(at: Vector3):
	var s := GDScript.new()
	s.source_code = "extends Greybox\nfunc _build() -> void:\n\twants_nav = true\n\tblock(-15, -1, -15, 15, 0, 15, FLOOR)\n\tblock(0, 0, -6, 12, 6, 6)\n\tjump_link(Vector3(-2, 0, 0), Vector3(3, 6, 0))\n"
	s.reload()
	var lvl = s.new()
	lvl.position = at
	current_scene.add_child(lvl)
	for i in 240:
		await physics_frame
		if lvl.nav_ready:
			break
	# The server builds the map on a thread, in real time, while --fixed-fps frames race
	# ahead: wait (up to 3 s) until the floor is findable.
	var m: RID = lvl.get_world_3d().navigation_map
	var probe: Vector3 = at + Vector3(-10, 0, 0)
	var t0 := Time.get_ticks_msec()
	while (NavigationServer3D.map_get_iteration_id(m) == 0 or NavigationServer3D.map_get_closest_point(m, probe).distance_to(probe) > 1.0) and Time.get_ticks_msec() - t0 < 3000:
		await physics_frame
	await _frames(3)
	return lvl


## Charger: leaps up a jump link to reach you on a roof (crouch + glow first), leaps back
## down when you're below, and with Lab > Chargers > can_leap off it only waits below.
## Floater: hooked, it holds still in the air as a swing point (no shooting), then shakes
## you off; with hold_rope off the rope reels you in as before.
func _leap_checks() -> void:
	var o := Vector3(600, 0, 0)
	var lvl = await _leap_level(o)
	var probe := o + Vector3(-10, 0, 0)
	_check("nav: once baked, the floor is in the navigation map (paths work)", \
		NavigationServer3D.map_get_closest_point(lvl.get_world_3d().navigation_map, probe).distance_to(probe) < 1.0)
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var c = load("res://scripts/enemies/foes/rusher.gd").new()
	c.position = Vector3(-10, 0.05, 0)   # in the level's space
	lvl.add_child(c)
	await physics_frame
	_put(player, o + Vector3(8, 6.05, 0))
	c.aggro = true
	var crouched := false
	var top := 0.0
	for i in 300:
		await physics_frame
		crouched = crouched or (c.leaping and c.leaps == 0)
		top = maxf(top, c.global_position.y)
		if c.global_position.y > 5.5 and c.is_on_floor():
			break
	_check("charger: leaps up a jump link onto your roof (crouches first)", lvl.nav_ready and crouched and c.leaps >= 1 \
		and c.global_position.y > 5.5, [lvl.nav_ready, crouched, c.leaps, c.global_position - o])
	_put(player, o + Vector3(-10, 0.05, 6))
	for i in 300:
		await physics_frame
		if c.global_position.y < 0.6 and c.is_on_floor() and c.leaps >= 2:
			break
	_check("charger: leaps back down when you're below", c.leaps >= 2 and c.global_position.y < 0.6, [c.leaps, c.global_position - o])
	c.can_leap = false
	_put(player, o + Vector3(8, 6.05, 0))
	var before: int = c.leaps
	await _frames(150)
	_check("charger: can_leap off = it only waits below", c.leaps == before and c.global_position.y < 1.0, [c.leaps, c.global_position - o])
	c.queue_free()
	# Floater on the rope.
	var w = load("res://scripts/enemies/foes/wisp.gd").new()
	w.position = Vector3(-8, 8, -12)
	w.orbit_radius = 0.0
	w.flee_distance = 0.0
	lvl.add_child(w)
	_put(player, o + Vector3(-8, 0.05, 0))
	player.rotation.y = 0.0
	player.head.rotation.x = atan2(8.65 - 1.6, 12.0)
	var g = player.grapple
	g.hold_to_hang = false
	await _frames(int(g.cooldown * 60.0) + 5)
	var fired: bool = g.fire()
	Input.action_press("move_forward")
	await _frames(25)
	Input.action_release("move_forward")
	var hooked: bool = g.is_pulling() and g.hooked_enemy() == w
	var at: Vector3 = w.global_position
	var shots: int = w._shots
	var still := true
	for i in 60:
		await physics_frame
		still = still and w.global_position.distance_to(at) < w.hold_sag + 0.5
	_check("floater: hooked, it holds still in the air (a swing point), no shooting", fired and hooked and still \
		and w._shots == shots and g.is_pulling(), [fired, hooked, still, w._shots - shots, g.is_pulling()])
	var freed := false
	for i in int(w.hold_time * 60.0) + 30:
		await physics_frame
		if not g.is_pulling():
			freed = true
			break
	_check("floater: shakes you off the rope after hold_time", freed and w._held < w.hold_time + 0.3, [freed, w._held])
	w.hold_rope = false
	_put(player, o + Vector3(-8, 0.05, 0))
	player.rotation.y = 0.0
	player.head.rotation.x = atan2(w.global_position.y + 0.65 - 1.6, 12.0)
	await _frames(int(g.cooldown * 60.0) + 5)
	g.fire()
	await _frames(12)
	_check("floater: hold_rope off = the rope reels you in for a hook punch", g.is_pulling() and g._pulled_to_enemy(), [g.is_pulling()])
	g.release()
	g.hold_to_hang = true
	lvl.queue_free()
	await _frames(3)


## Use a hub's boss door and wait for the boss scene.
func _door_enter(door_name: String) -> bool:
	for c in get_nodes_in_group("critters"):
		c.process_mode = Node.PROCESS_MODE_DISABLED
	var door = current_scene.find_child(door_name, true, false)
	get_first_node_in_group("player").invulnerable = true
	var used: bool = await _use_door(door)
	await _frames(10)
	get_first_node_in_group("player").invulnerable = true
	return used


## A fight's 3-2-1 still going: skip to GO (you can't do anything but look during it).
func _countdown_over() -> void:
	var r = get_first_node_in_group("run")
	if r != null and r.state == r.State.WARMUP:
		r.warmup_left = 0.0
		await _frames(2)


## Stand in front of a door looking at it and press interact (E). False if it wasn't the
## thing in reach (no prompt).
func _use_door(door) -> bool:
	await _countdown_over()   # (hands are off during a fight's 3-2-1)
	door._armed = 0.0
	var player = get_first_node_in_group("player")
	_put(player, door.global_position + door.global_basis.z * 2.0 + Vector3.UP * 0.1)
	player.rotation.y = door.exit_yaw() + PI
	player.head.rotation.x = 0.0
	await _frames(3)
	var ok: bool = player.interactor.current == door and player.interactor.prompt() != ""
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	player.interactor._unhandled_input(ev)
	return ok


## Wake one critter next to the player on the test pad; returns the damage it did.
func _foe_trial(c, player, at: Vector3, frames: int) -> float:
	c.process_mode = Node.PROCESS_MODE_INHERIT
	c.global_position = at
	c.home = at
	c.velocity = Vector3.ZERO
	_put(player, Vector3(300, 0.05, 0))
	player.health = 1000.0
	c.aggro = true
	await _frames(frames)
	c.process_mode = Node.PROCESS_MODE_DISABLED
	return 1000.0 - player.health


# Boss arenas: each boss mode builds its own arena (classic box gone, no practice props),
# the boss and player stand on its floor, and it has tall hook points. Off = the classic box again.
func _arena_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "boss_arenas", null)
	var want := {2: "Ring", 3: "Caldera", 4: "Yard", 5: "Courtyard", 9: "Roost", 10: "Shoals", 11: "Stacks"}
	var bad := []
	for m: int in want:
		lab.set_value("Lab", "play_mode", m)
		await _frames(8)
		var main = current_scene
		var run_node = get_first_node_in_group("run")
		var level = main.get_node_or_null(want[m])
		var player = get_first_node_in_group("player")
		player.invulnerable = true
		await _frames(40)   # settled: everyone on the floor
		var boss = get_first_node_in_group("boss")
		var tall: int = level.hook_points.filter(func(h: Vector3) -> bool: return h.y >= 10.0).size() if level != null else 0
		var ok: bool = level != null and run_node.arena == want[m] and main.get_node_or_null("Arena") == null \
			and get_nodes_in_group("targets").is_empty() and boss != null and (absf(boss.global_position.y) < 0.6 or m == 10) \
			and player.is_on_floor() and player.global_position.y < 0.3 and tall >= (1 if m == 10 else 2)   # (THE SHOALS: its high hooks are the spire band and ARGOSY's own rings)
		if not ok:
			bad.append([m, run_node.arena, boss.global_position if boss else null, player.global_position, tall])
	_check("arenas: every boss gets its own (boss + player on its floor (ARGOSY flies), tall hook points)", bad.is_empty(), bad)
	lab.set_value("Lab", "boss_arenas", false)   # restarts into the classic box
	await _frames(8)
	_check("arenas: switch off = classic box", current_scene.get_node_or_null("Arena") != null and get_first_node_in_group("run").arena == "Classic")
	lab.set_value("Lab", "boss_arenas", null)
	lab.set_value("Lab", "play_mode", null)
	await _frames(8)


# Boss 5 PIQUE (the Duelist): guard, openings, posture, counters, finisher, every attack.
func _duelist_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "play_mode", 5)
	await _frames(5)
	var bosses = get_nodes_in_group("boss")
	var boss = bosses[0] if bosses.size() == 1 else null
	_check("pique mode: only PIQUE", boss != null and boss.boss_name == "PIQUE", bosses.size())
	if boss == null:
		return
	var run_node = get_first_node_in_group("run")
	run_node.enabled = false
	run_node.state = run_node.State.SANDBOX
	boss.active = false
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	boss.global_position = Vector3(0, 0, -20)
	_put(player, Vector3(0, 0.05, 0))
	await _frames(5)
	# Reading you: between attacks it sidesteps a long aim at its head (once, then cools down).
	boss.read_chance = 1.0
	boss.read_time = 0.05
	boss.recover_time = 99.0
	boss.active = true
	boss.force_attack(&"recover")
	for i in 50:
		_aim_at(player, boss.get_weak_spot()[0])
		await physics_frame
		if boss.sidesteps > 0:
			break
	var stepped: bool = boss.sidesteps == 1 and boss._sidestep_t > 0.0
	for i in 40:
		_aim_at(player, boss.get_weak_spot()[0])
		await physics_frame
	_check("pique reading: sidesteps a long aim at its head, then cools down", stepped and boss.sidesteps == 1 and boss.sense.last_kind == player.threat.WEAK, [boss.sidesteps, boss.sense.last_kind])
	boss.active = false
	boss.force_attack(&"idle")
	for k: String in ["read_chance", "read_time", "recover_time"]:
		lab.set_value("Boss", k, null)
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	boss.global_position = Vector3(0, 0, -20)
	await _frames(3)
	var hp: float = boss.health.health
	var body: Vector3 = boss.global_position + Vector3.UP * 1.0
	var head: Vector3 = boss.get_weak_spot()[0]
	# Shots that reach the visor are head hits, from far and point-blank (the head was
	# once inside the body capsule: only the top of it counted, up close nothing did).
	for d: float in [6.0, 1.6]:
		var eye: Vector3 = boss.global_position + Vector3(0, 1.6, d)
		var q := PhysicsRayQueryParameters3D.create(eye, eye + (head - eye).normalized() * 30.0)
		q.collision_mask = 1
		q.exclude = [player.get_rid()]
		var h := root.get_world_3d().direct_space_state.intersect_ray(q)
		var head_hit: bool = not h.is_empty() and h["collider"] == boss and boss._is_head(h["position"])
		_check("pique visor shot is a head hit from %.1f m" % d, head_hit, h)
		q = PhysicsRayQueryParameters3D.create(eye, eye + (body - eye).normalized() * 30.0)
		q.collision_mask = 1
		h = root.get_world_3d().direct_space_state.intersect_ray(q)
		_check("pique chest shot hits the body from %.1f m" % d, not h.is_empty() and h["collider"] == boss and not boss._is_head(h["position"]), h)
	# Guard: body shots glance off, the head is the weak spot and builds posture.
	var r = boss.take_hit(100.0, body)
	_check("pique guard: body shots are armored and weak", r.armored and not r.crit and is_equal_approx(r.damage, 100.0 * boss.guard_body_mult), r.damage)
	r = boss.take_hit(100.0, head)
	_check("pique guard: head is a crit and builds posture", r.crit and boss.posture > 0.0, [r.damage, boss.posture])
	# Opening: full damage, big head crits.
	boss.force_attack(&"staggered")
	r = boss.take_hit(100.0, body)
	var r2 = boss.take_hit(100.0, head)
	_check("pique open: full body damage, big head crits", not r.armored and is_equal_approx(r.damage, 100.0) \
		and is_equal_approx(r2.damage, 100.0 * boss.open_head_mult), [r.damage, r2.damage])
	# Blade spin: bullets bounce back, a punch breaks the guard.
	boss.force_attack(&"spin")
	await _frames(25)
	_clear("projectiles")
	await physics_frame
	r = boss.take_hit(100.0, body)
	await physics_frame
	_check("pique spin: bullets bounce back at you", r.armored and r.damage == 0.0 and get_nodes_in_group("projectiles").size() >= 1, [r.damage, get_nodes_in_group("projectiles").size()])
	_clear("projectiles")
	var p_before: float = boss.posture
	boss.take_punch(35.0, body)
	_check("pique spin: a punch breaks the guard", boss.state_name() == &"staggered" and boss.posture >= p_before + boss.posture_guard_break - 0.01, [boss.state_name(), boss.posture])
	await _hitstop_over()
	# Lunge: punching at impact counters it (no damage to you).
	boss.lunge_windup = 0.25
	boss.lunge_jitter = 0.0
	boss.posture = 0.0
	player.invulnerable = false
	player.souls_rules = false
	player.health = player.max_health
	_put(player, Vector3(6, 0.05, -8))
	boss.global_position = Vector3(6, 0.05, -20)
	boss.force_attack(&"lunge")
	var punched := false
	for i in 90:
		await physics_frame
		if not punched and boss.state_name() == &"lunge" and boss.global_position.distance_to(player.global_position) < 3.2:
			player.melee.punch()
			punched = true
		if boss.state_name() == &"staggered":
			break
	await _hitstop_over()
	_check("pique lunge: a punch at impact COUNTERS it", boss.state_name() == &"staggered" and boss.counters == 1 \
		and player.health == player.max_health and boss.posture > 30.0, [boss.state_name(), boss.counters, player.health, boss.posture])
	# Lunge without a counter hurts.
	_put(player, Vector3(6, 0.05, -8))
	boss.global_position = Vector3(6, 0.05, -20)
	boss.force_attack(&"lunge")
	for i in 90:
		await physics_frame
		if player.health < player.max_health:
			break
	_check("pique lunge hits for its damage", is_equal_approx(player.health, player.max_health - boss.lunge_damage), player.health)
	# Under a tower ramp it used to wedge itself and stay in the lunge forever.
	await _frames(60)
	player.invulnerable = true
	_put(player, Vector3(-24, 0.05, 0))
	boss.global_position = Vector3(-24.2, 0.0, -10.9)
	boss.force_attack(&"lunge")
	var freed := false
	for i in 150:
		await physics_frame
		if boss.state_name() != &"lunge":
			freed = true
			break
	_check("pique lunge under a ramp ends (no getting stuck)", freed, [boss.state_name(), boss.global_position])
	player.invulnerable = false
	# Grab: punching does nothing, it lands for big damage.
	await _frames(10)
	player.health = player.max_health
	_put(player, Vector3(0, 0.05, 0))
	boss.global_position = Vector3(0, 0, -7)
	boss.grab_windup = 0.2
	boss.force_attack(&"grab")
	for i in 60:
		await physics_frame
		if boss.global_position.distance_to(player.global_position) < 3.0:
			player.melee.punch()
		if player.health < player.max_health:
			break
	await _hitstop_over()
	_check("pique grab: can't be countered, hits hard", is_equal_approx(player.health, player.max_health - boss.grab_damage) \
		and boss.state_name() == &"grab", [player.health, boss.state_name()])
	player.invulnerable = true
	# Daggers fly; a parried one builds posture.
	await _frames(40)
	boss.force_attack(&"idle")
	_clear("projectiles")
	boss.dagger_windup = 0.1
	boss.force_attack(&"daggers")
	var seen := 0
	for i in 20:
		await physics_frame
		seen = maxi(seen, get_nodes_in_group("projectiles").size())
	_check("pique daggers: a fan of knives", seen >= boss.dagger_count, seen)
	_clear("projectiles")
	boss.force_attack(&"idle")
	boss.posture = 0.0
	boss.take_parry_hit(20.0, body, 1)
	_check("pique: parried daggers build posture", is_equal_approx(boss.posture, boss.posture_parry), boss.posture)
	# Leap: lands on you with a shock ring.
	_clear("hazards")
	boss.global_position = Vector3(0, 0, -20)
	boss.leap_windup = 0.1
	boss.force_attack(&"leap")
	var ring := false
	for i in 120:
		await physics_frame
		if get_nodes_in_group("hazards").size() > 0:
			ring = true
			break
	var land_d: float = Vector2(boss.global_position.x - player.global_position.x, boss.global_position.z - player.global_position.z).length()
	_check("pique leap: lands on you + shock ring", ring and land_d < 2.5, [ring, land_d])
	# Leaping from right behind low cover (Cover3, z -12) still lands on you.
	boss.force_attack(&"idle")
	boss.global_position = Vector3(2, 0.05, -14)
	_put(player, Vector3(2, 0.05, 20))
	await _frames(3)
	boss.force_attack(&"leap")
	for i in 150:
		await physics_frame
		if boss._step == 2:
			break
	var off2: float = Vector2(boss.global_position.x - 2.0, boss.global_position.z - 20.0).length()
	_check("pique leap clears low cover in front of it", boss._step == 2 and off2 < 2.5, [boss._step, boss.global_position])
	_clear("hazards")
	# Walled off by something low (the fountain rim, 2026-12-07 recording: it lunged into it
	# for a whole minute): dashes the level stops add up, then it leaps over; step round and
	# the count clears.
	boss.force_attack(&"idle")
	var rim := StaticBody3D.new()
	var rim_shape := CollisionShape3D.new()
	var rim_box := BoxShape3D.new()
	rim_box.size = Vector3(8.0, 0.8, 1.0)
	rim_shape.shape = rim_box
	rim.add_child(rim_shape)
	current_scene.add_child(rim)
	rim.global_position = Vector3(0, 0.4, -17.0)
	boss.global_position = Vector3(0, 0.05, -18.2)
	_put(player, Vector3(0, 0.05, -8.0))
	var wind_was: float = boss.lunge_windup
	boss.lunge_windup = 0.1
	boss._bumps = 0
	await _frames(3)
	var route_shut: bool = boss._route_blocked()
	for n in 3:
		if boss._bumps >= boss.stuck_bumps:
			break
		boss.force_attack(&"lunge")
		for i in 90:
			await physics_frame
	var walled: bool = boss._walled() and boss._attack_weights(10.0).keys() == [&"leap"]
	var stayed: bool = boss.global_position.z < -17.4   # it really was held by the rim
	boss.force_attack(&"leap")
	var over: bool = boss._cover_leap and boss._bumps == 0
	for i in 150:
		await physics_frame
		if boss._step == 2:
			break
	var landed: float = Vector2(boss.global_position.x, boss.global_position.z + 8.0).length()
	var leapt: bool = boss._step == 2
	boss.force_attack(&"idle")
	boss.global_position = Vector3(0, 0.05, -18.2)
	_put(player, Vector3(10, 0.05, -18.2))   # round the end of it: open ground
	boss._bumps = boss.stuck_bumps
	await _frames(2)
	var cleared: bool = not boss._walled() and boss._bumps == 0
	boss.lunge_windup = wind_was
	rim.queue_free()
	_clear("hazards")
	_check("pique walled off by a low rim: blocked lunges add up, then it leaps over (higher) and lands on you; step round = count cleared",
		route_shut and walled and stayed and over and leapt and landed < 2.5 and cleared,
		[route_shut, walled, stayed, over, leapt, landed, cleared])
	_clear("hazards")
	await _pique_pathfinding(boss, player)
	# Posture break -> kneels; punch = finisher.
	boss.force_attack(&"idle")
	await _hitstop_over()
	hp = boss.health.health
	boss.posture = boss.posture_max - 1.0
	boss.take_hit(100.0, boss.get_weak_spot()[0])
	_check("pique: full posture breaks it (kneels)", boss.stunned and boss.state_name() == &"stunned", boss.state_name())
	var hp2: float = boss.health.health
	r = boss.take_punch(35.0, body)
	await _hitstop_over()
	_check("pique: punching a broken posture is a FINISHER", is_equal_approx(hp2 - boss.health.health, boss.finisher_damage) \
		and not boss.stunned and boss.posture == 0.0, [hp2 - boss.health.health, boss.stunned, boss.posture])
	# Hook punch: hook it, arrive (braked, in punch range), punch = a big hit + posture.
	boss.global_position = Vector3(6, 0.0, -20)
	boss.force_attack(&"idle")
	boss.posture = 0.0
	player.invulnerable = true
	_put(player, Vector3(6, 0.05, -8))
	player.rotation.y = 0.0
	player.head.rotation.x = atan2(1.0 - 1.6, 12.0)
	var g = player.grapple
	g.hold_to_hang = false
	await _frames(int(g.cooldown * 60.0) + 5)
	Input.action_press("move_forward")
	var fired: bool = g.fire()
	var was_hooked := false
	for i in 90:
		await physics_frame
		was_hooked = was_hooked or g.is_pulling()
		if was_hooked and not g.is_pulling():
			break
	Input.action_release("move_forward")
	var gap: float = _combat().surface_distance(boss, player.camera.global_position)
	_check("hook to PIQUE: arrive braked, in punch range", fired and was_hooked and gap < player.melee.reach \
		and player.velocity.length() < 12.0, [fired, was_hooked, gap, player.velocity.length()])
	var hp3: float = boss.health.health
	player.melee.punch()
	await _hitstop_over()
	_check("hook punch: x3 damage and a posture slam", is_equal_approx(hp3 - boss.health.health, player.melee.damage * g.hook_punch_mult * boss.guard_body_mult) \
		and boss.posture >= boss.posture_hook_punch - 0.01, [hp3 - boss.health.health, boss.posture])
	_check("hook punch: once per hook", not g.hook_punch_ready(boss))
	g.hold_to_hang = true
	player.head.rotation.x = 0.0
	# Souls rules switch on when the fight starts.
	player.souls_rules = false
	boss.active = true
	boss.force_attack(&"recover")
	_check("pique: Souls rules on for this fight", player.souls_rules)
	boss.active = false
	player.souls_rules = false
	# Death.
	var dead := [false]
	boss.defeated.connect(func(): dead[0] = true)
	boss.force_attack(&"staggered")
	boss.take_hit(999999.0, body)
	await _hitstop_over()
	_check("pique defeated", dead[0] and boss.health.is_dead, boss.health.health)
	lab.set_value("Lab", "play_mode", null)
	await _frames(3)


# Tick-rate independence: the Lab lets physics run at 30-240 Hz, so moves must cover the
# same ground at 120 Hz as at 60 (anything counting frames instead of seconds breaks here).
# Same simulated time at each rate: jump peak, a short run, a dash.
func _tick_checks(player) -> void:
	var res := {}
	for hz: int in [60, 120]:
		Engine.physics_ticks_per_second = hz
		var secs := func(s: float) -> int: return int(round(s * hz))
		_put(player, Vector3(0, 1, 34))
		player.rotation.y = 0.0
		await _frames(secs.call(0.5))
		var y0: float = player.global_position.y
		var peak := y0
		Input.action_press("jump")
		for i in secs.call(0.9):
			await physics_frame
			if i == 1:
				Input.action_release("jump")
			peak = maxf(peak, player.global_position.y)
		await _frames(secs.call(0.6))
		_put(player, Vector3(0, 1, 34))
		await _frames(secs.call(0.3))
		var z0: float = player.global_position.z
		Input.action_press("move_forward")
		await _frames(secs.call(0.6))
		Input.action_release("move_forward")
		var run: float = z0 - player.global_position.z
		_put(player, Vector3(0, 1, 34))
		await _frames(secs.call(0.3))
		z0 = player.global_position.z
		Input.action_press("move_forward")
		await physics_frame
		Input.action_press("dash")
		await physics_frame
		Input.action_release("dash")
		await _frames(secs.call(0.3))
		Input.action_release("move_forward")
		var dash: float = z0 - player.global_position.z
		res[hz] = [peak - y0, run, dash]
		_put(player, Vector3(0, 1, 34))
		await _frames(secs.call(0.8))   # dash cooldown, stand still
	Engine.physics_ticks_per_second = 60
	var off := []
	for i in 3:
		var a: float = res[60][i]
		var b: float = res[120][i]
		if a < 0.5 or absf(b - a) / a > 0.06:
			off.append(["jump", "run", "dash"][i])
	_check("tick rate: jump, run and dash match at 60 and 120 Hz", off.is_empty(), [off, res])


# Modes: the one list of ways to play. Ids are saved, so they must never move; every boss
# entry's scene really is that boss; only the fought boss is in the scene.
# Damage numbers are drawn on the screen over the hit: a hit 80 m away reads as big as one at 5 m.
func _number_checks() -> void:
	var fx = root.get_node("Fx")
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	var fwd: Vector3 = -cam.global_basis.z
	fx.clear()
	fx.damage_number(cam.global_position + fwd * 5.0, 10.0, false)
	await create_timer(0.1).timeout   # past the window where hits merge into one number
	fx.damage_number(cam.global_position + fwd * 80.0, 20.0, false)
	await process_frame
	await process_frame
	var near: Label = fx._numbers[0]["label"]
	var far: Label = fx._numbers[1]["label"]
	var centre: Vector2 = root.get_viewport().get_visible_rect().size * 0.5
	var far_mid: Vector2 = far.position + far.size * 0.5
	var tall: float = fx.number_size * fx._px() * 0.8
	_check("damage numbers: far hit as big as a near one, over the hit", far.visible and near.visible
		and far.size.y >= tall and absf(far.size.y - near.size.y) < 1.0 and far_mid.distance_to(centre) < 90.0 * fx._px(),
		"near %.0f far %.0f px, far %.0f px from aim" % [near.size.y, far.size.y, far_mid.distance_to(centre)])
	fx.damage_numbers = false
	fx.damage_number(cam.global_position + fwd * 10.0, 5.0, true)
	var off_ok: bool = fx._numbers.size() == 2
	fx.damage_numbers = true
	await create_timer(fx.number_time + 0.1).timeout
	_check("damage numbers: off switch, gone after their time", off_ok and fx._numbers.is_empty() and fx._num_layer.get_child_count() == 0)
	fx.clear()


func _modes_checks(main) -> void:
	var ids := {}
	var bad := []
	for m in Modes.LIST:
		if ids.has(m.id):
			bad.append("dup id %d" % m.id)
		ids[m.id] = true
		if Modes.id_for_key(m.key) != m.id:
			bad.append("key " + m.key)
		if m.is_boss():
			var b = (load(m.boss_scene) as PackedScene).instantiate()
			if b.get("boss_name") != m.boss:
				bad.append("%s scene is %s" % [m.boss, b.get("boss_name")])
			b.free()
		if m.arena_name != "" and not ResourceLoader.exists(m.arena_script):
			bad.append("%s arena script missing" % m.key)
		elif m.arena_name != "":   # the run reads it as a Greybox (spawn, shadows): it must be one
			var s: Script = load(m.arena_script)
			while s != null and s.resource_path != "res://scripts/levels/greybox.gd":
				s = s.get_base_script()
			if s == null:
				bad.append("%s arena isn't a Greybox" % m.key)
	var listed := Modes.LIST.map(func(m: ModeInfo) -> String: return m.resource_path.get_file())
	for f in DirAccess.get_files_at("res://resources/modes"):
		f = f.trim_suffix(".remap")   # exported builds list remapped resources
		if f.ends_with(".tres") and not listed.has(f):
			bad.append(f + " not in Modes.LIST")
	_check("modes: ids unique, keys find them, boss scenes and arenas real, every mode file listed", bad.is_empty(), bad)
	var consts: Dictionary = (Modes as Script).get_script_constant_map()
	var run_mode: Dictionary = load("res://scripts/game/run.gd").Mode   # loaded, not named: Run uses autoloads (see top)
	var frozen := {"BONK": 0, "ARENA": 1, "SPINDL": 2, "MOLTO": 3, "GLOOP": 4, "PIQUE": 5, "VERTIGO": 7}
	var moved := frozen.keys().filter(func(k: String) -> bool:
		return run_mode[k] != frozen[k] or consts.get(k) != frozen[k] or Modes.key_of(frozen[k]) != k.to_lower())
	var reused: Array = Modes.RETIRED.filter(func(i: int) -> bool: return Modes.has(i) or run_mode.values().has(i))
	_check("modes: saved ids never move or come back (Run.Mode = Modes = the mode files; retired ids stay unused)", moved.is_empty() and reused.is_empty() and run_mode.size() == Modes.LIST.size(), [moved, reused])
	var bosses: Array = main.get_tree().get_nodes_in_group("boss").map(func(n: Node) -> String: return n.get("boss_name"))
	_check("modes: only the fought boss is loaded", bosses == ["BONK"], bosses)
	_check("modes: gated doors wait for the four tutorial bosses", Progress.GATE_NEEDS == ["BONK", "SPINDL", "MOLTO", "GLOOP"], Progress.GATE_NEEDS)


# Codex (Tab): every boss has a page, opens on the current boss, Esc goes back.
func _codex_checks() -> void:
	var codex = root.get_node("Codex")
	var pause = root.get_node("Pause")
	var titles: Array = codex.entry_titles()
	var missing := []
	for b in Modes.boss_names():
		if not titles.has(b):
			missing.append(b)
	_check("codex: a page for every boss", missing.is_empty(), missing)
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	codex._input(tab)
	var boss = get_first_node_in_group("boss")
	_check("codex: Tab opens it (paused) on the boss you're fighting", codex.is_open and paused \
		and codex.current_text().begins_with(boss.boss_name), codex.current_text().left(20))
	_check("codex: pages have text", codex.show_entry("Dash") and codex.current_text().contains("i-frames"))
	_check("codex: guns, controller, hubs and reading pages", titles.has("Guns") and titles.has("Controller") and titles.has("Hubs & doors") and titles.has("Enemies that read you"))
	var no_title := []
	var RunUI = load("res://scripts/ui/run_ui.gd")
	for b in Modes.boss_names():
		if RunUI.death_title(b) == "YOU DIED":
			no_title.append(b)
	_check("death screen: every boss has its own line", no_title.is_empty() and RunUI.death_title("") == "YOU DIED", no_title)
	var lab = root.get_node("Lab")
	_check("stats overlay hides under the codex", not lab.stats_wanted())
	_check("lab: knobs explain themselves (from the code's ## comment)",
		lab.knob_doc("Grapple", "yank").contains("toward it") and lab.knob_doc("Grapple", "no_such_knob") == "")
	var undocumented := []
	for section: String in lab._section_order:
		for info: Dictionary in lab._sections[section]["props"]:
			if not (int(info["usage"]) & PROPERTY_USAGE_GROUP) and lab.knob_doc(section, info["name"]) == "":
				undocumented.append("%s/%s" % [section, info["name"]])
	_check("lab: every knob has a description", undocumented.is_empty(), undocumented)
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	codex._input(esc)
	_check("codex: Esc closes it and resumes", not codex.is_open and not paused and not pause.is_open)
	pause.set_open(true)
	pause._open_codex()
	codex._input(esc)
	_check("codex: from the pause menu, Esc goes back to it", not codex.is_open and pause.is_open and paused)
	pause.set_open(false)
	await _frames(2)


# Walking (just W) onto the pink launch ramp from the floor goes up it: no lip at the bottom.
func _ramp_walk_checks(player) -> void:
	_put(player, Vector3(0, 0.05, 17))
	player.rotation.y = 0.0   # facing -Z, toward the ramp's low end (z ~ 13)
	await _frames(3)
	Input.action_press("move_forward")
	var top := 0.0
	for i in 90:
		await physics_frame
		top = maxf(top, player.global_position.y)
	Input.action_release("move_forward")
	_check("ramp: holding W walks up the launch ramp (no lip)", top > 1.0, top)
	await _frames(2)


# Slid under something low and stopped (can't stand up there): WASD still moves you (crawl).
func _crawl_checks(player) -> void:
	var ceiling := _test_box(Vector3(30, 1.2, 30), Vector3(6, 0.4, 6))   # underside at 1.0 m
	_put(player, Vector3(38, 0.05, 30))
	player.rotation.y = 0.0
	await _frames(3)   # the box has to reach the physics world first
	player.slide.start_slide(Vector3.ZERO)   # low (0.9 m) ...
	_put(player, Vector3(30, 0.05, 30))   # ... and under it, at a standstill
	await _frames(3)
	var from: Vector3 = player.global_position
	Input.action_press("move_forward")
	await _frames(40)
	Input.action_release("move_forward")
	var moved: float = player.global_position.distance_to(from)
	_check("crawl: stuck low under something, W still moves you (crouched)", player.crouching and moved > 0.5, [player.crouching, moved])
	ceiling.free()
	await _frames(3)
	_check("crawl: out from under it you stand up again", not player.is_low() and is_equal_approx(player._shape.height, player.stand_height))
	player.velocity = Vector3.ZERO


# Ctrl/C: slow = crouch, running = slide (ends crouched if held), air = slam. Never stuck short.
func _crouch_checks(player) -> void:
	_put(player, Vector3(30, 0.05, 30))
	player.rotation.y = 0.0
	await _frames(3)
	Input.action_press("slide")
	await _frames(3)
	_check("crouch: Ctrl standing still crouches (not a slide)", player.crouching and not player.sliding \
		and is_equal_approx(player._shape.height, player.slide_height), [player.crouching, player.sliding])
	Input.action_press("move_forward")
	await _frames(30)
	var spd: float = Vector2(player.velocity.x, player.velocity.z).length()
	_check("crouch: walking crouched is slow", player.crouching and spd <= player.slide.crouch_speed + 0.01, spd)
	Input.action_release("move_forward")
	Input.action_release("slide")
	await _frames(3)
	_check("crouch: let go, you stand up", not player.is_low() and is_equal_approx(player._shape.height, player.stand_height))
	# Running + Ctrl = slide; holding it until it slows = crouched.
	_put(player, Vector3(30, 0.05, 30))
	player.velocity = Vector3(0, 0, -9.0)
	Input.action_press("slide")
	await _frames(2)
	_check("crouch: Ctrl while running slides", player.sliding, player.sliding)
	for i in 240:
		await physics_frame
		if not player.sliding:
			break
	_check("crouch: a held slide ends crouched", player.crouching and not player.sliding, [player.crouching, player.sliding])
	Input.action_release("slide")
	await _frames(3)
	# Launched (vent, PIQUE knockback) or hooked mid-slide used to leave you 0.9 m tall.
	_put(player, Vector3(30, 0.05, 30))
	player.velocity = Vector3(0, 0, -9.0)
	Input.action_press("slide")
	await _frames(2)
	player.launch(Vector3(0, 6, 0))
	Input.action_release("slide")
	for i in 90:
		await physics_frame
		if player.is_on_floor() and i > 10:
			break
	await _frames(3)
	_check("crouch: launched mid-slide, you end up standing (not stuck short)", not player.is_low() \
		and is_equal_approx(player._shape.height, player.stand_height), [player.sliding, player.crouching, player._shape.height])
	player.velocity = Vector3.ZERO


## No flickering surfaces: in every code-built level, two boxes of different colours must
## never put a face on the same plane facing the same way (z-fighting).
func _flicker_checks() -> void:
	for path: String in ["res://scripts/levels/vertigo.gd", "res://scripts/levels/arenas/ring.gd",
			"res://scripts/levels/arenas/caldera.gd", "res://scripts/levels/arenas/yard.gd",
			"res://scripts/levels/arenas/courtyard.gd"]:
		var lvl: Node3D = load(path).new()
		get_root().add_child(lvl)
		await process_frame
		var boxes: Array = []
		for p: Dictionary in lvl.parts:   # the level's boxes (drawn merged, so read the list)
			var xf: Transform3D = p["xf"]
			if xf.basis.is_equal_approx(Basis()):
				var s: Vector3 = p["size"]
				boxes.append([AABB(lvl.global_transform * xf.origin - s * 0.5, s), p["mat"]])
		var bad: Array = []
		for i in boxes.size():
			for j in range(i + 1, boxes.size()):
				if boxes[i][1] == boxes[j][1]:
					continue
				var a: AABB = boxes[i][0]
				var b: AABB = boxes[j][0]
				for ax in 3:
					for side in 2:
						var pa: float = a.position[ax] + (a.size[ax] if side == 1 else 0.0)
						var pb: float = b.position[ax] + (b.size[ax] if side == 1 else 0.0)
						if absf(pa - pb) > 0.002:
							continue
						var area := 1.0
						for o in 3:
							if o != ax:
								area *= maxf(minf(a.end[o], b.end[o]) - maxf(a.position[o], b.position[o]), 0.0)
						if area > 0.01:
							bad.append("%s %s" % [a, b])
		_check("no flickering faces in " + path.get_file().get_basename(), bad.is_empty(), bad.slice(0, 3))
		lvl.queue_free()
		await process_frame


## The sword: weapon 4. Swap, speed = damage, front only, combo, lunge, guard (shots, body
## hits, perfect, from behind, lava), riposte, sword only, turning it off.
func _sword_checks(player) -> void:
	# Untyped on purpose: naming Gun / Sword here would compile them before the autoloads exist.
	var g = player.gun
	var sw = player.sword
	const SWORD := 3
	const RIFLE := 0
	_check("sword exists, in loadout as 4 (a blade in the weapon list)", sw != null and g.loadout().has(SWORD) and load("res://scripts/weapons/weapons.gd").def(SWORD).id == &"sword" and load("res://scripts/weapons/weapons.gd").is_blade(SWORD))
	player.respawn()
	var pad = _test_box(Vector3(300, -0.5, 0), Vector3(30, 1, 60))
	var tgt = load("res://scenes/enemies/target.tscn").instantiate()
	root.add_child(tgt)
	tgt.health.max_health = 100000.0
	tgt.health.health = 100000.0
	tgt.global_position = Vector3(300, 0, -2.0)
	var place := func(yaw: float) -> void:
		player.global_position = Vector3(300, 0.05, 0)
		player.rotation.y = yaw
		player.head.rotation.x = 0.0
		player.velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	place.call(0.0)
	g.switch_to(SWORD)
	await _frames(int(g.swap_time * 60.0) + 6)
	await process_frame
	_check("swap to sword: gun hides, blade shows", g.weapon == SWORD and not g.view.visible and sw._pivot.visible and g.stats == g.blade_stats)
	var hud = get_first_node_in_group("hud")
	_check("sword crosshair", hud == null or hud.crosshair_style() == 3, hud.crosshair_style() if hud else -1)
	var mid: float = sw.power_at((sw.max_mult_speed + sw.top_mult_speed) * 0.5)
	_check("momentum: still / run / dash speed / climbing slower to top speed / no further", is_equal_approx(sw.power_at(0.0), sw.still_mult) \
		and is_equal_approx(sw.power_at(player.run_speed), 1.0) and is_equal_approx(sw.power_at(sw.max_mult_speed), sw.max_mult) \
		and mid > sw.max_mult and mid < sw.top_mult and is_equal_approx(sw.power_at(sw.top_mult_speed), sw.top_mult) \
		and is_equal_approx(sw.power_at(200.0), sw.top_mult), mid)
	# Count speed once: moves that are speed get no bonus on top; skill moves keep theirs; one cap on the total.
	var once: bool = sw.move_bonus("dash") == 1.0 and sw.move_bonus("sweep") == 1.0 and sw.move_bonus("plunge") == 1.0 \
		and sw.move_bonus("grapple", false, true) == sw.grapple_strike_mult and sw.move_bonus("", true) == sw.finisher_mult
	sw.count_speed_once = false
	var stacked: bool = sw.move_bonus("dash") == sw.dash_slash_mult and sw.move_bonus("plunge") == sw.plunge_mult
	sw.count_speed_once = true
	var capped: bool = is_equal_approx(sw.cut_damage(sw.top_mult, sw.grapple_strike_mult, true), sw.damage * sw.max_total) \
		and is_equal_approx(sw.cut_damage(1.0, 1.0), sw.damage)
	var mt: float = sw.max_total
	sw.max_total = 0.0
	capped = capped and sw.cut_damage(sw.top_mult, sw.grapple_strike_mult, true) > sw.damage * mt
	sw.max_total = mt
	_check("sword damage: speed counts once (off = the old stacking), one cap on the total", once and stacked and capped, [once, stacked, capped])
	_check("sword glow: cyan, orange at dash speed, gold at top speed", sw.top_heat(sw.max_mult) == 0.0 and sw.top_heat(sw.top_mult) == 1.0 \
		and sw.glow_color(1.0) == sw.edge_color and sw.glow_color(sw.max_mult) == sw.hot_color and sw.glow_color(sw.top_mult) == sw.top_color)
	var slash_dmg := func() -> float:
		var h0: float = tgt.health.health
		sw.slash()
		await _frames(int(sw._swing_len * 60.0) + 4)
		await _hitstop_over()
		await _frames(int(sw.combo_window * 60.0) + 4)   # let the combo lapse
		return h0 - tgt.health.health
	sw._peak = 0.0
	var still: float = await slash_dmg.call()
	_check("standing slash hits what's in front", still > 0.0, still)
	place.call(0.0)
	sw._peak = sw.max_mult_speed   # as if you'd just dashed
	var fast: float = await slash_dmg.call()
	_check("a fast slash hits much harder", fast > still * 2.5, "%.1f vs %.1f" % [fast, still])
	place.call(PI)
	sw._peak = 0.0
	var behind: float = await slash_dmg.call()
	_check("nothing behind you gets cut", behind == 0.0, behind)
	# Combo: right, back across, overhead finisher; a pause starts it over.
	place.call(0.0)
	var steps: Array = []
	for i in 3:
		sw.slash()
		steps.append(sw.step)
		await _frames(int(sw._swing_len * 60.0) + 2)
		await _hitstop_over()
	_check("combo: 0, 1, finisher", steps == [0, 1, 2] and sw.is_finisher(), steps)
	await _frames(int(sw.combo_window * 60.0) + 6)
	sw.slash()
	_check("combo starts over after a pause", sw.step == 0, sw.step)
	await _frames(int(sw.hit_end * 60.0))
	await _hitstop_over()
	var view: Vector3 = player.camera.melee_view
	_check("the view rolls with the cut", absf(view.z) > 0.01, view)
	await _frames(int(sw._swing_len * 60.0) + int(sw.combo_window * 60.0) + 6)
	await _hitstop_over()
	view = player.camera.melee_view
	_check("...and settles back after it", view.length() < 0.002, view)
	# A slash that meets only a wall bounces off it: the cut ends early, the blade rebounds.
	place.call(0.0)
	tgt.global_position = Vector3(330, 0, 0)
	var wall = _test_box(Vector3(300, 1.5, -1.6), Vector3(4, 3, 0.3))
	await _frames(3)
	var clang := [false]
	sw.clanged.connect(func() -> void: clang[0] = true, CONNECT_ONE_SHOT)
	sw.slash()
	for i in int(sw._swing_len * 60.0):
		await physics_frame
		if clang[0]:
			break
	_check("a wall bounces the blade back (cut ends early)", clang[0] and not sw.swinging() and sw.since_swing < sw._swing_len and sw._act_t >= 0.0, [clang[0], sw.since_swing])
	wall.queue_free()
	await _frames(int(sw.combo_window * 60.0) + 6)
	tgt.global_position = Vector3(300, 0, -2.0)
	# Lunge: out of reach but in lunge range, straight ahead -> carried in, and it connects.
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -5.4)
	await _frames(3)
	var z0: float = player.global_position.z
	var lunge_hit: float = await slash_dmg.call()
	_check("lunge carries you in and connects", player.global_position.z < z0 - 1.0 and lunge_hit > 0.0, "moved %.2f, dmg %.1f" % [z0 - player.global_position.z, lunge_hit])
	tgt.global_position = Vector3(300, 0, -2.0)
	# Guard vs a shot from the front, raised just in time: a PERFECT deflect.
	place.call(0.0)
	tgt.global_position = Vector3(330, 0, 0)   # out of the way
	await _frames(int(sw.guard_rearm * 60.0) + 4)
	var proj = load("res://scripts/enemies/projectile.gd").new()   # loaded, not named (see top)
	proj.velocity = Vector3(0, 0, 14)
	proj.damage = 12.0
	root.add_child(proj)
	proj.global_position = Vector3(300, 1.6, -9)
	var got := [0, false]
	sw.deflected.connect(func(n: int, perfect: bool) -> void:
		got[0] += n
		got[1] = perfect, CONNECT_ONE_SHOT)
	for i in 80:
		await physics_frame
		if not sw.guarding and proj.global_position.distance_to(player.camera.global_position) < 5.0:
			sw.force_guard = true
		if got[0] > 0:
			break
	_check("guard deflects a shot in front, perfect when just raised", got[0] == 1 and got[1] and proj.is_parried and sw.riposte_ready, got)
	_check("...and the blade flicks (a parry motion)", sw._act_t >= 0.0, sw._act_t)
	await _hitstop_over()
	# Held guard (past the perfect window): body hits from the front are mostly blocked.
	await _frames(int(sw.guard_perfect_window * 60.0) + 4)
	player.health = player.max_health
	player.take_hit(20.0, Vector3(0, 0, 1), "test")   # pushed toward +z: it came from in front
	_check("held guard blocks most of a hit from the front", is_equal_approx(player.health, player.max_health - 20.0 * (1.0 - sw.guard_block)), player.health)
	player.health = player.max_health
	player.take_hit(20.0, Vector3(0, 0, -1), "test")
	_check("...but not from behind", is_equal_approx(player.health, player.max_health - 20.0), player.health)
	player.health = player.max_health
	player.take_hit(20.0, Vector3(0, 0, 1), "lava")
	player.take_hit(20.0, Vector3(0, 0, 1), "duelist grab")
	_check("...and not lava or grabs", is_equal_approx(player.health, player.max_health - 40.0), player.health)
	# Lower, wait, raise and get hit at once: perfect body block.
	sw.force_guard = false
	await _frames(int(sw.guard_rearm * 60.0) + 4)
	sw.force_guard = true
	await _frames(2)
	player.health = player.max_health
	player.take_hit(30.0, Vector3(0, 0, 1), "test")
	_check("perfect guard takes nothing and readies a riposte", player.health == player.max_health and sw.riposte_ready, player.health)
	await _hitstop_over()
	sw.force_guard = false
	await _frames(2)
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -2.0)
	sw._peak = 0.0
	sw.riposte_ready = true
	sw._riposte_t = 1.0
	var rip: float = await slash_dmg.call()
	_check("riposte hits twice as hard", rip > still * 1.8 and not sw.riposte_ready, "%.1f vs %.1f" % [rip, still])
	_check("hits leave cut marks", sw.marks_made > 0, sw.marks_made)
	# The overhead finisher cuts a strip down the middle: a target off to the side is skipped.
	place.call(0.0)
	tgt.global_position = Vector3(302.3, 0, -1.8)
	await _frames(int(sw.combo_window * 60.0) + 6)
	var side_dmg: Array = []
	for i in 3:
		var h0: float = tgt.health.health
		sw.slash()
		await _frames(int(sw._swing_len * 60.0) + 2)
		await _hitstop_over()
		side_dmg.append(h0 - tgt.health.health)
	_check("combo cuts reach the side, the finisher's strip doesn't", side_dmg[0] > 0.0 and side_dmg[2] == 0.0, side_dmg)
	await _frames(int(sw.combo_window * 60.0) + 6)
	# Dash-slash: slash as the dash starts; the cut runs along the path.
	place.call(0.0)
	tgt.global_position = Vector3(301.5, 0, -6.0)
	await _frames(2)
	var h_dash: float = tgt.health.health
	player.dash.start(Vector3.ZERO, Vector3(0, 0, -1))
	sw.slash()
	var dash_move: String = sw.move
	var held: bool = sw._hold_draw
	await _frames(3)
	var held_dmg: float = h_dash - tgt.health.health
	_check("dash cut: blade held back while dashing, nothing cut yet", held and sw._hold_draw and held_dmg == 0.0, [held, held_dmg])
	await _frames(int(sw._swing_len * 60.0) + 4)
	await _hitstop_over()
	_check("dash-slash: cuts along the dash path, at dash speed", dash_move == "dash" and h_dash - tgt.health.health > sw.damage * sw.dash_slash_mult * 1.5, "%s %.1f" % [dash_move, h_dash - tgt.health.health])
	await _frames(int(sw.combo_window * 60.0) + 6)
	# Slide sweep: wide and low; it reaches beside / a little behind you, where a normal cut can't.
	place.call(0.0)
	sw._peak = 0.0
	tgt.global_position = Vector3(301.8, 0, 0.4)
	await _frames(2)
	var plain: float = await slash_dmg.call()
	place.call(0.0)
	sw._peak = 0.0
	player.sliding = true
	var sweep: float = await slash_dmg.call()
	var sweep_move: String = sw.move
	player.sliding = false
	_check("slide sweep reaches beside you (a plain cut doesn't)", plain == 0.0 and sweep > 0.0 and sweep_move == "sweep", "%.1f / %.1f %s" % [plain, sweep, sweep_move])
	# Grapple strike: on the rope to it, it's a huge hit; flying in from afar, it waits till you're there.
	place.call(0.0)
	sw._peak = 0.0
	tgt.global_position = Vector3(300, 0, -2.0)
	player.grapple._punch_target = tgt
	player.grapple._punch_t = 0.5
	var strike: float = await slash_dmg.call()
	_check("grapple strike hits harder (its bonus on top of the rope speed)", sw.move == "grapple" and strike > still * (sw.grapple_strike_mult - 0.1) and player.grapple.hooked_enemy() == null, "%.1f vs %.1f" % [strike, still])
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -8.0)
	player.grapple._punch_target = tgt
	player.grapple._punch_t = 2.0
	await _frames(2)
	sw.slash()
	var waiting: bool = sw._strike_wait > 0.0 and not sw.swinging()
	tgt.global_position = Vector3(300, 0, -2.0)
	await _frames(3)
	_check("...flying in, it waits and strikes on arrival", waiting and sw.swinging() and sw.move == "grapple", waiting)
	await _frames(int(sw._swing_len * 60.0) + 4)
	await _hitstop_over()
	player.grapple.consume_hook_punch()
	await _frames(int(sw.combo_window * 60.0) + 6)
	# Plunge: in the air looking down, a slash dives blade-first; landing hits round you.
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -1.6)
	player.global_position = Vector3(300, 6.0, 0)
	player.reset_physics_interpolation()
	player.head.rotation.x = -1.0
	await _frames(2)
	var h_pl: float = tgt.health.health
	sw.slash()
	var dove: bool = sw._plunging and player.slam.active()
	for i in 90:
		await physics_frame
		if not sw._plunging:
			break
	await _hitstop_over()
	_check("plunge: dives and hits hard on landing", dove and not sw._plunging and h_pl - tgt.health.health > sw.damage * sw.plunge_mult * 0.5, "%s %.1f" % [dove, h_pl - tgt.health.health])
	player.head.rotation.x = 0.0
	await _frames(int(sw.combo_window * 60.0) + 6)
	await _sword_feel_checks(player, sw, tgt, place, slash_dmg)
	# Sword only: no guns at all; off again gives the guns back. Turning the sword off drops it.
	sw.sword_only = true
	_check("sword only: just the sword", g.loadout() == [SWORD] and g.weapon == SWORD, g.loadout())
	sw.sword_only = false
	_check("sword only off: guns back", g.loadout().has(RIFLE) and g.loadout().has(SWORD))
	sw.enabled = false
	_check("sword off while held: back to the rifle", g.weapon == RIFLE and not g.loadout().has(SWORD), g.weapon)
	sw.enabled = true
	await process_frame
	await process_frame   # process_frame fires before the nodes' _process: wait one more
	_check("rifle back: gun model shows, blade hides", g.view.visible and not sw._pivot.visible)
	tgt.queue_free()
	pad.queue_free()
	if is_instance_valid(proj):
		proj.queue_free()
	player.respawn()
	await _frames(5)


# How a cut feels (Sword > Feel): the snap swing, one-cut kills, flick-steered cuts, the reach glint,
# a dash that cuts each body as you pass it.
func _sword_feel_checks(player, sw, tgt, place: Callable, slash_dmg: Callable) -> void:
	# Snap: the blade is fastest in the middle of the cut (where it crosses the crosshair), not at the start.
	sw.quick_cut = false
	sw.slash()
	var s: float = sw.hit_start * sw._swing_len / sw.swing_time
	var e: float = sw.hit_end * sw._swing_len / sw.swing_time
	var speeds: Array = []
	var prev := 0.0
	for i in 11:
		sw._swing_t = lerpf(s, e, i / 10.0)
		var k: float = sw._cut_k()
		if i > 0:
			speeds.append(k - prev)
		prev = k
	var fastest: int = speeds.find(speeds.max())
	_check("snap cut: coils back first, fastest mid-cut", sw.swing_style == 1 and sw._coil_k() < 0.0 and fastest >= 3 and fastest <= 6, [fastest, speeds.size()])
	# Quick cut: no coil, the blade crosses the crosshair within ~3 frames of the click.
	sw.quick_cut = true
	var cross_t := -1.0
	for i in 30:
		sw._swing_t = i * 0.004
		if sw._cut_k() >= sw._arc_start(0):
			cross_t = sw._swing_t
			break
	_check("quick cut: no coil, crosses the crosshair within 0.05 s", sw._coil_k() == 0.0 and cross_t > 0.0 and cross_t <= 0.05, cross_t)
	# Sway: the blade trails a turn (turning left, it drifts right, tip yawed right), drops behind a
	# jump, is pulled back by running; standing still with a still view it sits at rest.
	var turn: Array = sw.sway_target(Vector2(3.0, 0.0), Vector3.ZERO)
	var jump: Array = sw.sway_target(Vector2.ZERO, Vector3(0, 8.0, 0))
	var run: Array = sw.sway_target(Vector2.ZERO, Vector3(0, 0, -20.0))
	var still: Array = sw.sway_target(Vector2.ZERO, Vector3.ZERO)
	_check("sway: trails the look, drops on a jump, pulled back by speed, still at rest", turn[0].x > 0.01 and turn[1].y < -0.05 and jump[0].y < -0.02 and run[0].z > 0.03 and still[0] == Vector3.ZERO and still[1] == Vector3.ZERO, [turn, jump, run])
	# Trailing hold: the fist leads; the blade starts streaming back behind you and has whipped
	# round to point ahead by the time it crosses the crosshair. Raised: no lag.
	var t_start: Vector3 = sw._arc_pose(0, sw._coil_k())[1]
	var t_hit: Vector3 = sw._arc_pose(0, sw._arc_start(0))[1]
	sw.hold = 0
	var r_start: Vector3 = sw._arc_pose(0, sw._coil_k())[1]
	sw.hold = 1
	_check("trailing hold: blade trails back, whips ahead by the hit (raised: no lag)", t_start.z > 0.2 and t_hit.z < -0.5 and r_start.z < 0.0, [t_start, t_hit, r_start])
	# Through: the hands carry the handle across, right to left, passing the middle (out in front)
	# as the blade crosses the crosshair.
	var h0: Vector3 = sw._arc_pose(0, 0.0)[0]
	var hm: Vector3 = sw._arc_pose(0, sw._arc_start(0))[0]
	var h1: Vector3 = sw._arc_pose(0, 1.0)[0]
	_check("through cut: the handle crosses the screen at arm's length", h0.x > 0.25 and absf(hm.x) < 0.12 and hm.z < -0.4 and h1.x < -0.2, [h0, hm, h1])
	# Near grip: at rest the hilt sits low and close, in the corner, like a gun's grip (far: out in front).
	sw.grip = 0
	var far_at: Vector3 = sw.rest_pose(0.0)[0]
	sw.grip = 1
	var near_at: Vector3 = sw.rest_pose(0.0)[0]
	_check("near grip: the hilt rests low and close in the corner (far: out in front)", near_at.y < far_at.y - 0.06 and near_at.z > far_at.z + 0.08, [near_at, far_at])
	# ...the same up and down: the overhead brings the handle down, the second cut and an upward
	# flick carry it up; the slide sweep and grapple strike travel too.
	sw._steer_u = Vector3(0, -1, 0)
	var ys := []
	for c in [2, 1, 6, 3, 5]:
		ys.append([sw._arc_pose(c, 0.0)[0], sw._arc_pose(c, 1.0)[0]])
	_check("through cut: down (overhead), up (second cut, flick up), the sweep and grapple strike travel", ys[0][0].y - ys[0][1].y > 0.4 and ys[1][1].y - ys[1][0].y > 0.25 and ys[2][1].y - ys[2][0].y > 0.4 and ys[3][0].x - ys[3][1].x > 0.4 and ys[4][0].distance_to(ys[4][1]) > 0.5, ys)
	# Far wind-up: a cut starting by the cocked rest is instant; one starting on the far side gets time.
	sw._swing_t = -1.0
	await _frames(int(sw.combo_window * 60.0) + 6)
	var rp: Array = sw.rest_pose(0.0)
	sw._pose_xf = Transform3D(sw._blade_basis(rp[1], rp[2]), rp[0])
	sw.step = 2   # -> cut 0 (starts on the right, by the rest)
	sw._since_end = 0.0
	sw.slash()
	var near_wind: float = sw._windup
	sw._pose_xf = Transform3D(sw._blade_basis(rp[1], rp[2]), rp[0])
	sw.slash()   # -> cut 1 (rises from low on the left)
	var far_wind: float = sw._windup
	# Body dip: the view sinks into the cut, then comes back up.
	var dip_max := 0.0
	for i in 12:
		await process_frame
		dip_max = maxf(dip_max, player.camera.melee_dip)
	_check("far wind-up: instant from the cocked rest, a moment from the far side", near_wind < 0.01 and far_wind > 0.015 and far_wind <= sw.far_windup, [near_wind, far_wind])
	sw._swing_t = -1.0
	await _frames(int(sw.combo_window * 60.0) + 6)
	await _hitstop_over()
	await _frames(30)
	_check("body dip: the view sinks into a cut and comes back up", dip_max > 0.02 and player.camera.melee_dip < 0.005, [dip_max, player.camera.melee_dip])
	# Recovery under: on the way back to rest the blade passes below the view (no sweep across it).
	var ep: Array = sw._arc_pose(0, 1.1)
	sw._end_hand = ep[0]
	sw._end_dir = ep[1]
	sw._recover_ok = true
	sw._since_end = sw.recover_time * 0.5
	sw._pose_xf = Transform3D()
	await _frames(2)
	var mid_y: float = sw._pose_xf.origin.y
	sw._since_end = 99.0
	_check("recovery: the blade drops out of view on the way back to rest", mid_y < -0.6, mid_y)
	# One cut, one kill: a running slash drops a regular enemy; standing still it doesn't.
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -2.0)
	tgt.health.max_health = 60.0
	tgt.health.health = 60.0
	sw._peak = 0.0
	var weak: float = await slash_dmg.call()
	var alive_after_still: bool = tgt.health.health > 0.0
	tgt.health.health = 60.0
	place.call(0.0)
	sw._peak = player.run_speed
	await slash_dmg.call()
	_check("one cut kills a regular enemy on the move (not standing)", alive_after_still and weak < 60.0 and tgt.health.is_dead, [weak, tgt.health.health])
	tgt.health.revive()
	tgt.health.max_health = 100000.0
	tgt.health.health = 100000.0
	await _frames(int(sw.combo_window * 60.0) + 6)
	# Steering: a flick to the right as you click: the cut starts on the left and runs right.
	place.call(0.0)
	await _frames(3)
	sw._flick = Vector2(20.0, 0.0)
	sw.slash()
	var steered: bool = sw._cut() == 6 and sw._cut_axis(6).x < -0.9
	sw._swing_t = -1.0
	await _frames(int(sw.combo_window * 60.0) + 6)
	sw._flick = Vector2.ZERO
	sw.slash()
	var plain_cut: int = sw._cut()
	_check("a mouse flick steers the cut its way; no flick, the combo cut", steered and plain_cut != 6, [steered, plain_cut])
	await _frames(int(sw._swing_len * 60.0) + 4)
	await _hitstop_over()
	await _frames(int(sw.combo_window * 60.0) + 6)
	# Reach glint: something in cutting reach in front lights the edge; nothing there, it doesn't.
	place.call(0.0)
	tgt.global_position = Vector3(300, 0, -2.0)
	await _frames(10)
	var lit: bool = sw._in_reach
	tgt.global_position = Vector3(330, 0, 0)
	await _frames(10)
	_check("the edge glints when something is in reach", lit and not sw._in_reach, [lit, sw._in_reach])
	# Dash: each body is cut as you pass it (blade still drawn), before the release.
	place.call(0.0)
	tgt.global_position = Vector3(301.2, 0, -3.0)
	await _frames(2)
	var during := [false]
	sw.slashed.connect(func(_r) -> void: during[0] = sw._hold_draw, CONNECT_ONE_SHOT)
	player.dash.start(Vector3.ZERO, Vector3(0, 0, -1))
	sw.slash()
	for i in 40:
		await physics_frame
		if not sw.swinging():
			break
	await _hitstop_over()
	_check("dash cut: each body is cut as you pass it", during[0], during)
	tgt.global_position = Vector3(300, 0, -2.0)
	await _frames(int(sw.combo_window * 60.0) + 6)


# Pathfinding (Lab > Game > pathfinding): the courtyard bakes a navmesh; PIQUE, kept on the
# far side of the fountain, walks round it instead of attacking into it, then leaps if you
# keep it there; off = straight at you like before. Walking only: attacks stay straight.
func _pique_pathfinding(boss, player) -> void:
	# The real courtyard, built off to the side (the tests run in the classic arena).
	var o := Vector3(400, 0, 0)
	var lvl = load("res://scripts/levels/arenas/courtyard.gd").new()
	lvl.position = o
	current_scene.add_child(lvl)
	for i in 90:
		if lvl.nav_ready:
			break
		await physics_frame
	var baked: bool = lvl.nav_ready and lvl.nav_region.navigation_mesh.get_polygon_count() > 20
	var souls_was: bool = player.souls_rules
	boss.force_attack(&"idle")
	boss.global_position = o + Vector3(0, 0.05, 4.5)
	_put(player, o + Vector3(0, 0.05, -10.0))
	boss._bumps = 0
	boss._detour_t = 0.0
	boss.nav.reset()
	await _frames(3)
	# The way to you bends round the basin (x -4..4, z -6..2): its next corner is off to a side.
	var way: Vector3 = boss.nav.next(boss, player.global_position, 0.016)
	var bends: bool = boss.nav.detour and absf(way.x - o.x) > 3.5
	# Off: straight at you, no detour.
	root.get_node("Lab").set_value("Lab", "pathfinding", false)
	boss.nav.reset()
	var straight: Vector3 = boss.nav.next(boss, player.global_position, 0.016)
	var off_ok: bool = not boss.nav.detour and straight == player.global_position
	root.get_node("Lab").set_value("Lab", "pathfinding", null)
	# Live: it walks round (no ground attack into the rim), then leaps once its patience is out.
	var patience: float = boss.detour_patience
	boss.detour_patience = 2.0
	boss.active = true
	boss.force_attack(&"recover")
	var ground_attack := ""
	var went_round := false
	var leapt := false
	for i in 240:   # 4 s
		await physics_frame
		player.global_position = o + Vector3(0, 0.05, -10.0)   # you stay put on the far side
		var a := String(boss.current_attack)
		if a == "leap":
			leapt = true
			break
		if a in ["lunge", "grab", "combo", "spin", "daggers"]:
			ground_attack = a
			break
		if absf(boss.global_position.x - o.x) > 3.0:
			went_round = true
	var cover: bool = boss._cover_leap
	boss.active = false
	boss.force_attack(&"idle")
	boss.detour_patience = patience
	player.souls_rules = souls_was
	# A charger chasing you across the fountain goes round the basin, then winds up.
	boss.global_position = Vector3(0, 0, -20)
	var ch = load("res://scripts/enemies/foes/rusher.gd").new()
	ch.position = o + Vector3(0, 0.05, 4.5)   # north of the basin, you south of it
	current_scene.add_child(ch)
	_put(player, o + Vector3(0, 0.05, -9.5))
	ch.aggro = true
	ch.state = ch.S.CHASE
	var ch_detour := false
	var ch_reached := false
	var ch_round := false
	for i in 240:
		await physics_frame
		player.global_position = o + Vector3(0, 0.05, -9.5)
		ch_round = ch_round or absf(ch.global_position.x - o.x) > 4.0
		ch.aggro = true
		ch_detour = ch_detour or ch.nav.detour
		if ch.state == ch.S.WINDUP:
			ch_reached = true
			break
	ch.queue_free()
	_check("pathfinding: a charger chasing you across the fountain goes round the basin and reaches you", ch_detour and ch_round and ch_reached, [ch_detour, ch_round, ch_reached, ch.global_position - o])
	_put(player, Vector3(0, 0.05, 0))
	lvl.queue_free()
	_clear("hazards")
	await _frames(2)
	_check("pathfinding: courtyard navmesh bakes; PIQUE walks round the fountain (no attack into it), leaps over when kept there; off = straight",
		baked and bends and off_ok and ground_attack == "" and went_round and leapt and cover,
		[baked, bends, way, off_ok, ground_attack, went_round, leapt, cover])


# Performance budgets: costs that once crept in unnoticed (the Lab rebuilding ~630 rows on
# every load cost 1-2 s a load). Headless timings, limits ~4-6x today's (2026-12-07: load
# frame ~70 ms, bind ~8, open ~85, bake ~170): they catch a new stall, not a 10 % drift.
# The load frame is never seen: Transition keeps the screen black ("loading…") until frames
# run smoothly. Its budget only catches a load getting much slower (a longer loading screen).
const BUDGET_LOAD_FRAME_MS := 600.0   ## worst single frame while VERTIGO (the biggest level) loads (2026-12-09: ~280 ms; CIRCUIT was ~70)
const BUDGET_LAB_BIND_MS := 40.0      ## the Lab re-binding to a new scene, panel closed
const BUDGET_LAB_OPEN_MS := 300.0     ## first Lab open after a load (shown tab only)
const BUDGET_NAV_BAKE_MS := 1000.0    ## VERTIGO navmesh bake (on a thread, start to ready)


func _perf_checks() -> void:
	var lab = root.get_node("Lab")
	lab._set_open(false)
	var worst := 0.0
	lab.set_value("Lab", "play_mode", 7)
	var lvl = null
	for i in 300:
		var f0 := Time.get_ticks_usec()
		await process_frame
		worst = maxf(worst, (Time.get_ticks_usec() - f0) / 1000.0)
		lvl = current_scene.get_node_or_null("Vertigo") if current_scene != null else null
		if lvl != null and lvl.nav_ready and get_first_node_in_group("player") != null and i > 10:
			break
	var bake: float = lvl.nav_bake_ms if lvl != null and lvl.nav_ready else 99999.0
	var t0 := Time.get_ticks_usec()
	lab._bind_scene()
	var bind_ms := (Time.get_ticks_usec() - t0) / 1000.0
	lab._tabs_dirty = true
	t0 = Time.get_ticks_usec()
	lab._set_open(true)
	var open_ms := (Time.get_ticks_usec() - t0) / 1000.0
	lab._set_open(false)
	lab.set_value("Lab", "play_mode", null)
	await _frames(5)
	_check("perf budgets: load frame < %d ms, Lab bind < %d ms, Lab open < %d ms, VERTIGO navmesh < %d ms" % [BUDGET_LOAD_FRAME_MS, BUDGET_LAB_BIND_MS, BUDGET_LAB_OPEN_MS, BUDGET_NAV_BAKE_MS],
		worst < BUDGET_LOAD_FRAME_MS and bind_ms < BUDGET_LAB_BIND_MS and open_ms < BUDGET_LAB_OPEN_MS and bake < BUDGET_NAV_BAKE_MS,
		[snappedf(worst, 0.1), snappedf(bind_ms, 0.1), snappedf(open_ms, 0.1), snappedf(bake, 0.1)])


# Saved tuning that points at nothing (a knob renamed or removed) is flagged, not silently
# ignored; another boss's knob isn't stale; stale_drop forgets only the dead ones. Every
# shared preset must only use knobs that exist.
func _stale_checks() -> void:
	var lab = root.get_node("Lab")
	var saved: Dictionary = lab._overrides.duplicate(true)
	lab._overrides = {"Player": {"zz_renamed_knob": 1.0, "run_speed": 9.0}, "Boss": {"detour_patience": 2.0}, "Gone section": {"zz_other": 1}}
	var st: Array = lab.stale_keys()
	st.sort()
	var flagged: bool = st == ["Gone section/zz_other", "Player/zz_renamed_knob"]
	var dropped: int = lab.drop_stale()
	var kept: bool = lab._overrides == {"Player": {"run_speed": 9.0}, "Boss": {"detour_patience": 2.0}}
	lab._overrides = saved
	var bad_presets := []
	for f in DirAccess.get_files_at(lab.PRESET_DIR):
		if f.ends_with(".json"):
			var dead: Array = lab.stale_keys(lab._read_json(lab.PRESET_DIR + "/" + f))
			if not dead.is_empty():
				bad_presets.append([f, dead])
	_check("lab: stale saved values flagged (another boss's knob is fine), stale_drop forgets only those; presets clean",
		flagged and dropped == 2 and kept and bad_presets.is_empty(), [st, dropped, kept, bad_presets])


## Controller: bindings for both layouts, stick look (dead zone, curve, turn boost), aim assist,
## Square = reload, Triangle tap = last weapon / hold = wheel, Options pauses and Circle doesn't.
func _pad_checks(player) -> void:
	var pad = root.get_node("Pad")
	var gun = player.gun
	var has := func(action: String, button: int) -> bool:
		for e in InputMap.action_get_events(action):
			if e is InputEventJoypadButton and e.button_index == button:
				return true
		return false
	var keys_kept := false
	for e in InputMap.action_get_events("jump"):
		keys_kept = keys_kept or e is InputEventKey
	# The three layouts put every action where the table in pad.gd says.
	var std: bool = has.call("jump", JOY_BUTTON_A) and has.call("dash", JOY_BUTTON_RIGHT_SHOULDER) and has.call("throw", JOY_BUTTON_B) \
		and has.call("slide", JOY_BUTTON_LEFT_STICK) and has.call("melee", JOY_BUTTON_RIGHT_STICK) and has.call("grapple", JOY_BUTTON_LEFT_SHOULDER) \
		and has.call("pad_swap", JOY_BUTTON_Y) and has.call("pad_use", JOY_BUTTON_X) and has.call("throwable_next", JOY_BUTTON_DPAD_RIGHT) \
		and has.call("item_next", JOY_BUTTON_DPAD_DOWN) and InputMap.action_get_events("sprint").filter(func(e): return e is InputEventJoypadButton).is_empty()
	pad.layout = 1
	var classic: bool = has.call("throw", JOY_BUTTON_RIGHT_SHOULDER) and has.call("slide", JOY_BUTTON_B) and has.call("dash", JOY_BUTTON_LEFT_STICK) \
		and not has.call("dash", JOY_BUTTON_RIGHT_SHOULDER) and has.call("grapple", JOY_BUTTON_LEFT_SHOULDER)
	pad.layout = 2
	var wheel_l1: bool = has.call("pad_swap", JOY_BUTTON_LEFT_SHOULDER) and has.call("grapple", JOY_BUTTON_Y) and not has.call("grapple", JOY_BUTTON_LEFT_SHOULDER) \
		and has.call("dash", JOY_BUTTON_RIGHT_SHOULDER) and has.call("throw", JOY_BUTTON_B)
	var names_l1: Array = [pad.button_for("pad_swap", -1, 1), pad.button_for("grapple", -1, 0), pad.page_buttons()]
	pad.layout = 0
	var names: Array = [pad.button_for("throw", -1, 1), pad.button_for("throw", -1, 0), pad.button_for("fire", -1, 1), pad.button_for("slide", -1, 1)]
	_check("pad: three layouts bind (standard / shooter classic / wheel on L1), keyboard kept, names follow", keys_kept and std and classic and wheel_l1 \
		and names == ["Circle", "B", "R2", "L3"] and names_l1[0] == "L1" and names_l1[1] == "Y", [keys_kept, std, classic, wheel_l1, names, names_l1])
	# New keyboard keys: G throws, T / Z cycle the belts.
	var key_has := func(action: String, key: int) -> bool:
		for e in InputMap.action_get_events(action):
			if e is InputEventKey and e.physical_keycode == key:
				return true
		return false
	_check("keys: G throw, T cycles throwables, Z cycles consumables", key_has.call("throw", KEY_G) and key_has.call("throwable_next", KEY_T) and key_has.call("item_next", KEY_Z))
	# Stick: nothing inside the dead zone, finer than linear at half tilt, full speed at full tilt.
	var dz: Vector2 = pad.shape(Vector2(0.08, 0.0))
	var half: Vector2 = pad.shape(Vector2(0.5, 0.0))
	var full: Vector2 = pad.shape(Vector2(1.0, 0.0))
	_check("pad stick: dead zone, response curve, full tilt = full speed", dz == Vector2.ZERO and half.x > 0.0 and half.x < 0.4 and is_equal_approx(full.x, 1.0), [dz, half, full])
	pad.aim_assist = false
	pad.using_pad = true
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	var first: Vector2 = pad.look(Vector2(1, 0), 0.1)
	var turned: float = -player.rotation.y
	var last := Vector2.ZERO
	for i in 6:
		last = pad.look(Vector2(1, 0), 0.1)
	_check("pad look: full tilt turns at turn_speed, holding it boosts", absf(turned - deg_to_rad(pad.turn_speed * 0.1)) < 0.02 and last.x > first.x * 1.6, [rad_to_deg(turned), first.x, last.x])
	pad._boost_t = 0.0
	# Aim assist: an enemy just right of the crosshair slows a turn away from it and pulls toward it.
	player.rotation.y = 0.0
	await _frames(2)
	var cam_xf: Transform3D = player.camera.global_transform
	var dummy = load("res://scenes/enemies/target.tscn").instantiate()
	root.add_child(dummy)
	dummy.add_to_group("enemies")
	var aim_at: Vector3 = cam_xf.origin + (-cam_xf.basis.z).rotated(Vector3.UP, deg_to_rad(-3.0)) * 20.0
	dummy.global_position = aim_at - (Combat_center(dummy) - dummy.global_position)
	await _frames(2)
	var off: Vector2 = pad.look(Vector2(-0.6, 0), 0.05)
	player.rotation.y = 0.0
	pad.aim_assist = true
	var on: Vector2 = pad.look(Vector2(-0.6, 0), 0.05)
	var found: bool = pad.assist_target == dummy
	player.rotation.y = 0.0
	gun._set_weapon(1)
	var no_shotgun: bool = pad._assist_target().is_empty()
	gun._set_weapon(0)
	_check("pad aim assist: finds the enemy near the crosshair, slows and pulls toward it; none on the shotgun", found and on.x > off.x * 0.85 and no_shotgun, [found, off.x, on.x, no_shotgun])
	dummy.queue_free()
	player.rotation.y = 0.0
	# Square / X: reload when there's nothing to use.
	gun.ammo = 1
	pad.use()
	var reloads: bool = gun.reloading
	gun.reloading = false
	gun.ammo = gun.stats.magazine_size
	# Triangle / Y: a tap goes back to the last weapon.
	gun._set_weapon(1)
	gun._set_weapon(0)
	Input.action_press("pad_swap")
	await _frames(3)
	Input.action_release("pad_swap")
	await _frames(2)
	var tapped: bool = gun.swapping and gun._swap_to == 1
	await _frames(int(gun.swap_time * 60.0) + 3)
	# Held: the wheel opens (no slow-down: it isn't free slow motion), L1 / R1 become its page
	# buttons (no grapple, no dash while it's up), the right stick picks, letting go swaps.
	Input.action_press("pad_swap")
	await _frames(int(pad.hold_time * 60.0) + 5)
	var opened: bool = pad.wheel_open and Engine.time_scale > 0.99
	var paged_keys: bool = has.call("wheel_page_next", JOY_BUTTON_RIGHT_SHOULDER) and has.call("wheel_page_prev", JOY_BUTTON_LEFT_SHOULDER) \
		and not has.call("grapple", JOY_BUTTON_LEFT_SHOULDER) and not has.call("dash", JOY_BUTTON_RIGHT_SHOULDER)
	Input.action_press("look_down", 1.0)
	await _frames(3)
	var picked: int = pad.wheel_pick
	Input.action_release("look_down")
	Input.action_release("pad_swap")
	await _frames(2)
	var swapped_to: bool = not pad.wheel_open and gun._swap_to == 3
	var restored: bool = has.call("grapple", JOY_BUTTON_LEFT_SHOULDER) and has.call("dash", JOY_BUTTON_RIGHT_SHOULDER) \
		and InputMap.action_get_events("wheel_page_next").filter(func(e): return e is InputEventJoypadButton).is_empty()
	_check("pad: Square reloads, Triangle tap = last weapon, hold = wheel (full speed, L1/R1 page it, stick picks, buttons come back)",
		reloads and tapped and opened and paged_keys and picked == 3 and swapped_to and restored, [reloads, tapped, opened, paged_keys, picked, swapped_to, restored])
	await _frames(int(gun.swap_time * 60.0) + 3)
	gun.switch_to(0)
	await _frames(int(gun.swap_time * 60.0) + 3)
	# 8 slots (up, then clockwise); a weapon on slot 9 makes a second page that R1 flips to.
	var dirs: Array = [pad.wheel_slot(Vector2(0, -1)), pad.wheel_slot(Vector2(1, 0)), pad.wheel_slot(Vector2(0, 1)), pad.wheel_slot(Vector2(-1, 0)), pad.wheel_slot(Vector2(0.7, -0.7))]
	var settings = root.get_node("Settings")
	settings.set_wheel([0, -1, 1, -1, -1, -1, 2, -1, -1, 3, -1, -1, -1, -1, -1, -1])
	var two_pages: bool = pad.wheel_pages() == 2
	pad._open_wheel()
	pad.wheel_page = 0
	Input.action_press("wheel_page_next")
	await _frames(3)
	var flipped: bool = pad.wheel_page == 1 and pad.wheel_weapon(1) == 3
	Input.action_release("wheel_page_next")
	pad._close_wheel(false)
	settings.set_wheel([])
	_check("pad wheel: 8 slots clockwise from up, a second page appears and flips", dirs == [0, 2, 4, 6, 1] and two_pages and flipped and pad.wheel_pages() == 1, [dirs, two_pages, flipped])
	# Slow-downs stack instead of replacing each other: the wheel (if the Lab slows it) can't cut a finisher slow-mo short.
	var fx = root.get_node("Fx")
	pad.wheel_time_scale = 0.5
	fx.slowmo(0.2, 3.0)
	pad._open_wheel()
	var both_slow: float = Engine.time_scale
	pad._close_wheel(false)
	var still_slow: float = Engine.time_scale
	pad.wheel_time_scale = 1.0
	fx.clear()
	_check("time: the wheel's slow-down multiplies with a slow-mo, and closing it keeps the slow-mo", absf(both_slow - 0.1) < 0.02 and absf(still_slow - 0.2) < 0.02 and Engine.time_scale == 1.0, [both_slow, still_slow, Engine.time_scale])
	await _frames(int(gun.swap_time * 60.0) + 3)
	# Options pauses; Circle / B (a game button) doesn't.
	var pause = root.get_node("Pause")
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	b.pressed = true
	Input.parse_input_event(b)
	await _frames(2)
	var b_ignored: bool = not pause.is_open
	b.pressed = false
	Input.parse_input_event(b)
	var st := InputEventJoypadButton.new()
	st.button_index = JOY_BUTTON_START
	st.pressed = true
	Input.parse_input_event(st)
	await _frames(2)
	var opts: bool = pause.is_open
	st.pressed = false
	Input.parse_input_event(st)
	await _frames(1)
	pause.set_open(false)
	await _frames(2)
	_check("pad: Options pauses, Circle / B doesn't", b_ignored and opts, [b_ignored, opts])
	# Circle closes the pause menu (back); that same press must not throw once the game resumes.
	pause.set_open(true)
	await _frames(2)
	b.pressed = true
	Input.parse_input_event(b)   # held down, not let go
	await physics_frame
	await physics_frame
	var closed_by_b: bool = not pause.is_open
	var no_throw: bool = not Input.is_action_pressed("throw")
	b.pressed = false
	Input.parse_input_event(b)
	await _frames(1)
	_check("pad: Circle backing out of the pause menu doesn't throw as the game resumes", closed_by_b and no_throw, [closed_by_b, no_throw])
	# Pause menu tabs: R1 flips game -> loadout -> settings, L1 back (wraps).
	pause.set_open(true)
	await _frames(1)
	var r1 := InputEventJoypadButton.new()
	r1.button_index = JOY_BUTTON_RIGHT_SHOULDER
	r1.pressed = true
	var l1 := InputEventJoypadButton.new()
	l1.button_index = JOY_BUTTON_LEFT_SHOULDER
	l1.pressed = true
	pause._tab_input(r1)
	var on_loadout: bool = pause._page == 1 and pause._loadout_box.visible and not pause._main.visible
	# Loadout: pressing the up slot puts the next weapon there; the one it replaced takes its place.
	pause._cycle_slot(0)
	var arranged: Array = settings.get_wheel()
	var label_ok: bool = pause._slot_buttons[0].text == "shotgun" and pause._slot_buttons[2].text == "rifle"
	settings.set_wheel([])
	pause._tab_input(r1)
	var on_settings: bool = pause._page == 2 and pause._settings_box.visible
	pause._tab_input(r1)
	pause._tab_input(l1)
	var wrapped: bool = pause._page == 2
	pause.set_open(false)
	await _frames(1)
	_check("pause: L1 / R1 flip tabs (game, loadout, settings, wrapping); Loadout arranges the wheel (swap)", on_loadout and arranged.slice(0, 3) == [1, -1, 0] \
		and label_ok and on_settings and wrapped, [on_loadout, arranged.slice(0, 3), label_ok, on_settings, wrapped])
	# Settings > layout picks the controller layout; Defaults hands it back to the Lab.
	settings.set_value("controller_layout", 2)
	var picked_l1: bool = pad.layout == 2 and has.call("pad_swap", JOY_BUTTON_LEFT_SHOULDER)
	settings.reset()
	_check("settings: controller layout picks Pad.layout, Defaults returns to the Lab's", picked_l1 and pad.layout == 0 and has.call("grapple", JOY_BUTTON_LEFT_SHOULDER), [picked_l1, pad.layout])
	# The drawn controller and the Codex page read the layout (nothing hand-written to drift).
	var map = load("res://scripts/ui/controller_map.gd").new()
	map.which = 2
	var l1_word: String = map._labels().get("L1", "")
	map.which = 0
	var circle_word: String = map._labels().get(JOY_BUTTON_B, "")
	map.free()
	pad.layout = 2
	var codex_l1: String = load("res://scripts/ui/codex_data.gd")._controller_page()
	pad.layout = 0
	_check("controller picture + Codex page follow the layout", l1_word.contains("wheel") and circle_word == "throw" and codex_l1.contains("wheel on L1") \
		and codex_l1.contains("L1 (LB)"), [l1_word, circle_word])
	# Sprint mode on a controller: the stick pushed all the way forward sprints, half way doesn't.
	var sm: bool = player.sprint_mode
	player.sprint_mode = true
	pad.using_pad = true
	_put(player, Vector3(0, 0.05, 30))
	Input.action_press("move_forward", 1.0)
	await _frames(6)
	var full_sprint: bool = player.sprinting
	Input.action_press("move_forward", 0.6)
	await _frames(6)
	var half_sprint: bool = player.sprinting
	Input.action_release("move_forward")
	player.sprint_mode = sm
	await _frames(2)
	_check("pad sprint mode: stick all the way forward sprints, half way walks", full_sprint and not half_sprint, [full_sprint, half_sprint])
	pad.using_pad = false
	pad._boost_t = 0.0
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0


func Combat_center(n) -> Vector3:
	return load("res://scripts/combat/combat.gd").center(n)


## Point the player's view at a world point.
func _aim_at(player, at: Vector3) -> void:
	var d: Vector3 = at - player.head.global_position   # the camera rig trails a frame behind a teleport
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


## Reading your attacks (ThreatReader + ThreatSense): a held aim counts, a quick one
## doesn't; a rail charge and a shot are seen at once; a hunter hops out of a held aim
## (then cools down) but never mid-lunge; a floater swerves from a rail charge; the
## master switch off = nobody reads you.
func _threat_checks() -> void:
	var o := Vector3(700, 0, 0)
	var lvl = await _leap_level(o)
	var player = get_first_node_in_group("player")
	var lab = root.get_node("Lab")
	player.invulnerable = true
	var reader = player.threat
	var gun = player.gun
	gun.switch_to(0)
	await _frames(int(gun.swap_time * 60.0) + 3)
	var r = load("res://scripts/enemies/foes/rusher.gd").new()
	r.position = Vector3(-8, 0.05, -4)
	lvl.add_child(r)
	await physics_frame
	r.set_physics_process(false)   # a still target
	r.health.health = 100000.0
	_put(player, o + Vector3(-8, 0.05, 8))
	_aim_at(player, _combat().center(r))
	await _frames(8)
	var early: int = reader.read(r)
	await _frames(20)
	var held: int = reader.read(r)
	player.rotation.y += 1.2
	await _frames(2)
	var away: int = reader.read(r)
	_check("reading: a held aim counts, a quick one doesn't, looking away ends it", (early & player.threat.AIM) == 0 \
		and (held & player.threat.AIM) != 0 and away == 0, [early, held, away])
	_aim_at(player, _combat().center(r))
	gun.set_physics_process(false)   # hold a charge without the mouse
	gun.charging = true
	await _frames(2)
	var charged: int = reader.read(r)
	gun.charging = false
	gun.set_physics_process(true)
	gun.shoot()
	await physics_frame
	var shot: int = reader.read(r)
	await _frames(int(reader.flash_time * 60.0) + 3)
	_check("reading: a rail charge at it is seen at once, a shot flashes briefly", (charged & player.threat.CHARGE) != 0 \
		and (shot & player.threat.SHOT) != 0 and (reader.read(r) & player.threat.SHOT) == 0, [charged, shot, reader.read(r)])
	r.queue_free()
	# Hunter: hops out of a held aim, once (cooldown), never mid-lunge.
	var h = load("res://scripts/enemies/foes/hunter.gd").new()
	h.position = Vector3(-8, 0.05, -6)
	lvl.add_child(h)
	await physics_frame
	h.read_chance = 1.0
	h.read_time = 0.1
	h.aggro = true
	h.state = h.S.CIRCLE
	h._t = 99.0   # no turn to go in
	var hopped := false
	var was: Vector3 = h.global_position
	for i in 60:
		_aim_at(player, _combat().center(h))
		await physics_frame
		if h.sense.reacts > 0:
			hopped = h.state == h.S.DODGE
			break
	await _frames(15)
	var moved: float = h.global_position.distance_to(was)
	h._t = 99.0
	for i in 90:
		if h.state == h.S.CIRCLE:
			h._t = 99.0
		_aim_at(player, _combat().center(h))
		await physics_frame
	_check("reading: a hunter hops out of a held aim, then cools down", hopped and moved > 1.0 and h.sense.reacts == 1 \
		and h.sense.last_kind == player.threat.AIM, [hopped, moved, h.sense.reacts])
	h.sense._cd = 0.0
	h.state = h.S.LUNGE
	h._on_attack_seen(player.threat.AIM, Vector3.FORWARD)
	_check("reading: a hunter mid-lunge doesn't hop (that stays your window)", h.state == h.S.LUNGE and h.sense.reacts == 1, h.state)
	h.state = h.S.CIRCLE
	lab.set_value("Reading you", "enabled", false)
	for i in 30:
		_aim_at(player, _combat().center(h))
		await physics_frame
	_check("reading: off = no enemy reads you", reader.read(h) == 0 and h.sense.reacts == 1, [reader.read(h), h.sense.reacts])
	lab.set_value("Reading you", "enabled", null)
	h.queue_free()
	# Floater: swerves from a rail charge.
	var w = load("res://scripts/enemies/foes/wisp.gd").new()
	w.position = Vector3(-8, 6, -6)
	w.orbit_radius = 0.0
	w.flee_distance = 0.0
	lvl.add_child(w)
	await physics_frame
	w.health.health = 100000.0
	w.read_chance = 1.0
	w.read_time = 0.05
	w.aggro = true
	gun.set_physics_process(false)
	gun.charging = true
	var swerved := false
	for i in 30:
		_aim_at(player, _combat().center(w))
		await physics_frame
		if w.sense.reacts > 0:
			swerved = Vector2(w.velocity.x, w.velocity.z).length() > 5.0
			break
	gun.charging = false
	gun.set_physics_process(true)
	_check("reading: a floater swerves from a rail charge", swerved and w.sense.last_kind == player.threat.CHARGE, [swerved, w.sense.reacts])
	w.queue_free()
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	lvl.queue_free()
	await _frames(3)


## DROMO: laps and builds speed, its hide shrugs off guns while it runs, a sword cut while it
## runs is a clash (faster by the margin wins, slower loses, close = both bounce), hooking it
## while it runs = a tow (it drags you, no reel-in), and it reads you closing in.
func _dromo_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "play_mode", 8)
	await _frames(5)
	var bosses = get_nodes_in_group("boss")
	var boss = bosses[0] if bosses.size() == 1 else null
	_check("dromo mode: only DROMO", boss != null and boss.boss_name == "DROMO", bosses.size())
	if boss == null:
		return
	var cap = boss.get_node("CollisionShape3D").shape
	_check("dromo size: body, collision and hitbox grow together", is_equal_approx(cap.radius, boss.BODY_R * boss.size) and is_equal_approx(boss.get_hit_capsule()[2], cap.radius) and is_equal_approx(boss.visual.scale.x, boss.size), [cap.radius, boss.size, boss.visual.scale])
	var run_node = get_first_node_in_group("run")
	run_node.enabled = false
	run_node.state = run_node.State.SANDBOX
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	_put(player, Vector3(0, 0.05, 0))
	boss.reads_attacks = false
	boss.recover_time = 99.0
	boss.global_position = Vector3(0, 0.1, 28)
	boss.active = true
	boss.force_attack(&"recover")
	await _frames(150)
	var r: float = Vector2(boss.global_position.x, boss.global_position.z).length()
	_check("dromo: laps the track and builds speed", boss.running() and boss.spd > boss.cruise_speed and r > 20.0 and r < 36.0, [boss.spd, r])
	# Its turn rate drops with speed: a full turn-around takes longer at top speed.
	var turn_slow: float = boss.turn_slow
	var turn_fast: float = boss.turn_fast
	_check("dromo: turns slower the faster it runs", turn_fast < turn_slow, [turn_slow, turn_fast])
	# Its hide: a gun hit while it runs does gun_mult; the same hit while it's stunned does full.
	var hp0: float = boss.health.health
	boss.take_hit(100.0, boss.global_position + Vector3.UP)
	var hide_dmg: float = hp0 - boss.health.health
	_check("dromo hide: guns barely scratch it while it runs", is_equal_approx(hide_dmg, 100.0 * boss.gun_mult), hide_dmg)
	# Clashes: the sword is out and a cut just started.
	var g = player.gun
	var sw = player.sword
	g.switch_to(3)
	await _frames(40)
	var clash := func(you: float, it: float) -> String:
		boss.force_attack(&"recover")
		boss.spd = it
		sw._peak = you
		sw.since_swing = 0.0
		player.velocity = Vector3.ZERO
		var before: Dictionary = boss.clashes.duplicate()
		boss.take_punch(50.0, boss.global_position + Vector3.UP)
		for k: String in before:
			if boss.clashes[k] > before[k]:
				return k
		return "none"
	var hp1: float = boss.health.health
	var won: String = clash.call(boss.spd + boss.clash_margin + 8.0, 14.0)
	var won_dmg: float = hp1 - boss.health.health
	var stunned: bool = boss.stunned
	_check("dromo clash: faster by the margin wins (thrown OPEN, the cut lands x2 and more)", won == "won" and stunned and won_dmg >= 50.0 * boss.clash_win_mult - 0.01, [won, stunned, won_dmg])
	await _frames(int(boss.stun_time * 60.0) + 10)
	var lost: String = clash.call(5.0, 20.0)
	var thrown: float = Vector2(player.velocity.x, player.velocity.z).length()
	_check("dromo clash: slower loses (you're thrown, it takes nothing)", lost == "lost" and thrown > 8.0 and not boss.stunned, [lost, thrown])
	var even: String = clash.call(15.0, 15.0)
	_check("dromo clash: close = both bounce, it loses most of its speed", even == "even" and boss.spd <= 15.0 * 0.4 + 0.01, [even, boss.spd])
	sw._peak = 0.0
	sw.since_swing = 99.0
	root.get_node("Fx").clear()   # the clash hitstop runs on real time: end it here
	# The tow: on the rope to it while it runs, it drags you along (no reel-in, no slack release).
	_put(player, boss.global_position + Vector3(0, 0, 6))
	boss.force_attack(&"recover")
	boss.spd = 16.0
	var gr = player.grapple
	gr.hold_to_hang = false   # the test hooks from code, not by holding E
	gr._target = boss
	gr._punch_target = boss
	gr.anchor = boss.global_position + Vector3.UP
	gr.state = gr.FLYING
	gr._rope_len = 6.0
	gr._attach()
	await _frames(30)
	var along: float = Vector3(player.velocity.x, 0, player.velocity.z).dot(boss.heading)
	_check("dromo tow: hooked while it runs, it drags you along", gr.towing() and gr.is_pulling() and boss.tow_count >= 1 and along > 6.0 and gr.sweet_quality() > 0.3, [gr.towing(), along, gr.sweet_quality()])
	await _frames(int(boss.shake_off * 60.0))
	_check("dromo tow: it shakes you off after a while", not gr.is_pulling(), gr.state)
	gr.hold_to_hang = true
	# Reading you: you close in while slower than it = it turns into the clash.
	boss.reads_attacks = true
	boss.read_chance = 1.0
	boss.read_time = 0.05
	boss.force_attack(&"recover")
	boss.spd = 18.0
	var seeks0: int = boss.reacts["seek"]
	for i in 40:
		var to: Vector3 = boss.global_position - player.global_position
		to.y = 0.0
		player.global_position = boss.global_position - to.normalized() * 5.0
		player.velocity = to.normalized() * 8.0
		_aim_at(player, boss.global_position + Vector3.UP)
		await physics_frame
		if boss.reacts["seek"] > seeks0:
			break
	_check("dromo reading: you close in slower than it = it turns into the clash", boss.reacts["seek"] > seeks0, boss.reacts)
	boss.active = false
	boss.force_attack(&"idle")
	for k: String in ["read_chance", "read_time", "recover_time", "reads_attacks"]:
		lab.set_value("Boss", k, null)
	g.switch_to(0)
	await _frames(30)


# ---------------------------------------------------------------- Boss 7 MURMUR (the flock)

## Switch the gun in hand and wait out the swap.
func _hold_weapon(player, w: int, pin: Node3D = null) -> void:
	await _hitstop_over()
	player.gun.switch_to(w)
	for i in 120:
		if player.gun.weapon == w and not player.gun.swapping:
			break
		await physics_frame
	await _frames(5)
	if pin != null:   # (it turns to face you while it waits: put it back)
		pin.rotation.y = 0.0
		pin.velocity = Vector3.ZERO


## MURMUR changes into a shape (and settles there, waiting).
func _murmur_shape(boss, shape: StringName) -> void:
	boss.force_attack(&"reform")
	boss._next = shape
	for i in 120:
		await physics_frame
		if boss.stance == shape and boss.state_name() != &"reform":
			break
	boss.force_attack(&"idle")


## MURMUR: shapes (shell plates: rail cracks, parry breaks, others glance; swarm: pellets
## shred shards, shards cost it health, thinning the flock drops the core OPEN; blade: guns
## glance off the front not the back, a cut on the flash counters it), it adapts to a
## favourite weapon and picks shapes away from it, every attack runs, phases drop the floor,
## camping brings shards up, size grows everything, souls rules for the fight.
func _murmur_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "boss_arenas", null)
	lab.set_value("Lab", "play_mode", 9)
	await _frames(5)
	var bosses = get_nodes_in_group("boss")
	var boss = bosses[0] if bosses.size() == 1 else null
	_check("murmur mode: only MURMUR, in THE ROOST", boss != null and boss.boss_name == "MURMUR" and current_scene.get_node_or_null("Roost") != null, bosses.size())
	if boss == null:
		return
	var arena = current_scene.get_node("Roost")
	var cap = boss.get_node("CollisionShape3D").shape
	_check("murmur size: shapes, collision and hitbox grow together", is_equal_approx(cap.radius, 2.1 * boss.size) \
		and is_equal_approx(boss.get_hit_capsule()[2], cap.radius) and is_equal_approx(boss.visual.scale.x, boss.size), [cap.radius, boss.size, boss.visual.scale])
	var run_node = get_first_node_in_group("run")
	run_node.enabled = false
	run_node.state = run_node.State.SANDBOX
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	_put(player, Vector3(0, 0.05, 6))
	boss.global_position = Vector3(0, 0, -4)
	boss.rotation.y = 0.0
	var adapt_min0: float = boss.adapt_min
	boss.adapt_min = 1e9   # no adapting until its own check
	await _frames(3)
	var core: Vector3 = boss.global_position + Vector3.UP * boss.core_y()
	var front: Vector3 = core + Vector3(0, 0.6, 1).normalized() * 2.5 * boss.size   # on the upper front plate
	var hp := func() -> float: return boss.health.health

	# SHELL: a rifle bullet glances off a plate, a full rail shot breaks it, then the core is open there.
	await _hold_weapon(player, 0, boss)
	var i: int = boss._plate_at(front)
	var h0: float = hp.call()
	var glance = boss.take_hit(22.0, front)
	var plate_after: float = boss._plate_hp[i]
	_check("murmur shell: a bullet glances off a plate (a tenth on the plate, nothing on the core)", glance.armored and is_equal_approx(plate_after, boss.plate_hp - 2.2) \
		and hp.call() == h0, [glance.armored, plate_after, hp.call() - h0])
	await _hold_weapon(player, 2, boss)
	var left0: int = boss.plates_left()
	boss.take_hit(200.0, front)
	var broke: bool = boss._plate_hp[i] <= 0.0 and boss.plates_left() == left0 - 1
	var cost: float = h0 - hp.call()
	await _hold_weapon(player, 0, boss)
	var h1: float = hp.call()
	var through = boss.take_hit(22.0, front)
	_check("murmur shell: a full rail shot breaks a plate (it costs MURMUR plate_break_damage); there, bullets reach the core",
		broke and is_equal_approx(cost, boss.plate_break_damage) and not through.armored and is_equal_approx(h1 - hp.call(), 22.0), [broke, cost, through.armored, h1 - hp.call()])
	# A parried shard breaks the plate it hits outright.
	var back: Vector3 = core + Vector3(0, -0.4, -1).normalized() * 2.5 * boss.size
	var j: int = boss._plate_at(back)
	boss.take_parry_hit(20.0, back)
	_check("murmur shell: a parried shard breaks a plate outright", j != i and boss._plate_hp[j] <= 0.0, [i, j, boss._plate_hp[j]])
	# Last plate gone: OPEN, then it changes shape.
	boss.active = true
	await _hold_weapon(player, 2, boss)
	for k in boss._plate_hp.size():
		if boss._plate_hp[k] > 0.0:
			boss.take_hit(200.0, core + boss.global_basis * boss._plate_dirs[k] * 2.5 * boss.size)
	var opened: bool = boss.stunned and boss.plates_left() == 0
	var h2: float = hp.call()
	boss.take_hit(100.0, core)
	var open_dmg: float = h2 - hp.call()
	var reformed := false
	for f in int(boss.stun_time * 60.0) + 90:
		await physics_frame
		if boss.state_name() == &"reform" or boss.stance != &"shell":
			reformed = true
			break
	_check("murmur shell: no plates left = OPEN (everything x open_mult), then it changes shape", opened and is_equal_approx(open_dmg, 100.0 * boss.open_mult) and reformed,
		[opened, open_dmg, reformed, boss.state_name()])
	boss.active = false

	# SWARM: shards fly free; the core hides; pellets shred shards; thin the flock = core OPEN.
	boss.health.health = boss.health.max_health   # (each part starts at full health: no phase change)
	await _murmur_shape(boss, &"swarm")
	var flock: int = boss.swarm_drones().size()
	var h3: float = hp.call()
	await _hold_weapon(player, 0)
	var hid = boss.take_hit(100.0, boss.global_position + Vector3.UP * boss.core_y())
	_check("murmur swarm: the flock flies free; the core hides (hits do shroud_mult)", flock == boss.swarm_shards and hid.armored \
		and is_equal_approx(h3 - hp.call(), 100.0 * boss.shroud_mult), [flock, hid.armored, h3 - hp.call()])
	var d0 = boss.swarm_drones()[0]
	var rifle_kill: bool = d0.take_hit(22.0, d0.global_position).killed
	await _hold_weapon(player, 1)
	var d1 = boss.swarm_drones()[0]
	var h4: float = hp.call()
	var pellet_kill: bool = d1.take_hit(16.0, d1.global_position).killed
	_check("murmur swarm: one rifle bullet doesn't kill a shard, one pellet (x pellet_mult) does; a shard costs it shard_share",
		not rifle_kill and pellet_kill and is_equal_approx(h4 - hp.call(), boss.shard_share), [rifle_kill, pellet_kill, h4 - hp.call()])
	var need: int = int(ceil(boss._swarm_total * boss.expose_at))
	for d in boss.swarm_drones():
		if boss.swarm_drones().size() <= need or boss.stunned:
			break
		d.take_hit(100.0, d.global_position)
	_check("murmur swarm: thin the flock to expose_at and the core drops OPEN", boss.stunned and boss._exposed, [boss.swarm_drones().size(), need, boss.stunned])
	await _frames(int(boss.stun_time * 60.0) + 10)

	# BLADE: guns glance off its front, not its back; a cut on the flash counters it.
	boss.health.health = boss.health.max_health
	await _murmur_shape(boss, &"blade")
	boss.global_position = Vector3(0, 0, -4)
	boss.rotation.y = 0.0
	await _hold_weapon(player, 0)
	var fwd: Vector3 = -boss.global_basis.z
	var h5: float = hp.call()
	var f_hit = boss.take_hit(100.0, boss.global_position + Vector3.UP * 3.0 + fwd * 0.8)
	var f_dmg: float = h5 - hp.call()
	var h6: float = hp.call()
	var b_hit = boss.take_hit(100.0, boss.global_position + Vector3.UP * 3.0 - fwd * 0.8)
	_check("murmur blade: guns glance off its front (guard_mult), land full from behind", f_hit.armored and is_equal_approx(f_dmg, 100.0 * boss.guard_mult) \
		and not b_hit.armored and is_equal_approx(h6 - hp.call(), 100.0), [f_dmg, h6 - hp.call()])
	_put(player, boss.global_position + fwd * 3.0)
	boss.active = true
	boss.force_attack(&"cleave")
	var flashed := false
	for f in 90:
		await physics_frame
		if boss._counter_open:
			flashed = true
			break
	await _hold_weapon(player, 3)
	boss.force_attack(&"cleave")
	for f in 90:
		await physics_frame
		if boss._counter_open:
			break
	var c0: int = boss.counters
	boss.take_punch(40.0, boss.global_position + Vector3.UP * 3.0)
	_check("murmur blade: its strike flashes before it lands; a cut then COUNTERS it (OPEN, and it keeps its shape)", flashed and boss.counters == c0 + 1 \
		and boss.stunned and not boss._force_reform, [flashed, boss.counters, boss.stunned, boss._force_reform])
	boss.active = false
	boss.force_attack(&"idle")
	await _hold_weapon(player, 0)

	# Reading you: one weapon doing most of the damage = it adapts (that weapon does half);
	# its next shape leans away from your favourite weapon's answer.
	boss.health.health = boss.health.max_health   # (no phase change from these hits)
	boss.adapt_min = adapt_min0
	for t: String in boss.habit:
		boss.habit[t] = 0.0
	boss.adapted = ""
	for n in 6:
		boss.take_hit(200.0, boss.global_position + Vector3.UP * 3.0 - fwd * 0.8)
	var h7: float = hp.call()
	boss.take_hit(100.0, boss.global_position + Vector3.UP * 3.0 - fwd * 0.8)
	_check("murmur reading: rifle doing most of the damage = ADAPTED to the rifle (it does adapt_mult)", boss.adapted == "rifle" \
		and is_equal_approx(h7 - hp.call(), 100.0 * boss.adapt_mult), [boss.adapted, h7 - hp.call(), player.gun.weapon, player.gun.swapping, boss.melee_incoming, boss.habit])
	boss.adapted = ""
	for t: String in boss.habit:
		boss.habit[t] = 0.0
	boss.habit["shotgun"] = 5000.0
	boss.stance = &"shell"
	var picks := {&"swarm": 0, &"blade": 0}
	for n in 300:
		picks[boss._choose_next()] += 1
	_check("murmur reading: you lean on the shotgun = it mostly avoids SWARM (the shotgun's shape)", picks[&"blade"] > picks[&"swarm"] * 3, picks)
	for t: String in boss.habit:
		boss.habit[t] = 0.0

	# Every attack runs and ends (player standing in front, invulnerable).
	await _murmur_shape(boss, &"shell")
	var stuck := []
	var recover0: float = boss.recover_time
	for a: StringName in [&"quake", &"barrage", &"dive", &"engulf", &"cleave", &"flurry", &"rush"]:
		var shape: StringName = boss._stance_of(a)
		if boss.stance != shape:
			await _murmur_shape(boss, shape)
		boss.global_position = Vector3(0, 0, -4)
		_put(player, Vector3(0, 0.05, 2))
		boss.active = true
		boss.recover_time = 99.0
		boss.force_attack(a)
		var done := false
		for f in 360:
			await physics_frame
			if boss.state_name() == &"recover":
				done = true
				break
		if not done:
			stuck.append([a, boss.state_name()])
		boss.active = false
		boss.force_attack(&"idle")
	boss.recover_time = recover0
	_check("murmur: every attack runs and ends", stuck.is_empty(), stuck)
	_clear("projectiles")

	# Phases: 2/3 health = phase 2 (the outer floor falls), 1/3 = phase 3 (half the middle ring falls, escort shards).
	await _murmur_shape(boss, &"blade")
	var outer_pt := Vector3(sin(PI / 3.0), 0, cos(PI / 3.0)) * 22.0   # between two lift wells
	var mid0: Vector3 = Vector3(sin(TAU / 16.0), 0, cos(TAU / 16.0)) * 14.0   # in "mid0"
	var mid1: Vector3 = Vector3(sin(TAU * 3.0 / 16.0), 0, cos(TAU * 3.0 / 16.0)) * 14.0   # in "mid1"
	var floor_before: bool = arena.floor_at(outer_pt) and arena.floor_at(mid0)
	boss.health.health = boss.health.max_health * 0.67
	boss.take_hit(200.0, boss.global_position + Vector3.UP * 3.0 - fwd * 0.8)
	var p2: bool = boss.phase == 2
	await _frames(150)
	var outer_gone: bool = not arena.floor_at(outer_pt) and arena.floor_at(mid0) and arena.floor_at(Vector3.ZERO)
	boss.health.health = boss.health.max_health * 0.34
	boss.take_hit(200.0, boss.global_position + Vector3.UP * 3.0 - fwd * 0.8)
	var p3: bool = boss.phase == 3
	var guards: int = boss.drones.filter(func(d): return is_instance_valid(d) and d.get_meta("escort", false)).size()
	await _frames(150)
	var half_mid: bool = not arena.floor_at(mid0) and arena.floor_at(mid1) and arena.floor_at(Vector3.ZERO)
	_check("murmur phases: 2/3 = phase 2, the outer floor falls; 1/3 = phase 3, half the middle ring falls, escort shards; the middle stays",
		floor_before and p2 and outer_gone and p3 and half_mid and guards == boss.escorts, [floor_before, p2, outer_gone, p3, half_mid, guards])
	# Lift wells: three updrafts out of the lava, up past the lip.
	var wells: Array = get_nodes_in_group("updrafts").filter(func(c): return arena.is_ancestor_of(c))
	_check("murmur arena: three lift wells from the lava to over the lip, holes in the floor there", wells.size() == 3 \
		and wells.all(func(u): return u.global_position.y + u.height > arena.LIP_Y and not arena.floor_at(u.global_position)), wells.size())

	# Camping on the lip brings shards up; souls rules for the fight.
	player.souls_rules = false
	_put(player, Vector3(0, arena.LIP_Y + 0.05, -(arena.R - 1.5)))
	boss.active = true
	var camp0: float = boss.camp_time
	boss.camp_time = 0.5
	await _frames(20)   # land on the lip
	boss.force_attack(&"recover")
	var campers := false
	for f in 120:
		await physics_frame
		if boss.drones.any(func(d): return is_instance_valid(d) and d.has_meta("life")):
			campers = true
			break
	_check("murmur: camping up on the lip sends shards after you; souls rules on for the fight (same heals)", campers and player.souls_rules \
		and int(player.items.get_item(&"heal").charges) == player.items.get_item(&"heal").charges_max, [campers, player.global_position, player.souls_rules, player.items.get_item(&"heal").charges])
	boss.active = false
	boss.force_attack(&"idle")
	boss.camp_time = camp0
	player.souls_rules = false
	_clear("murmur_drones")
	lab.set_value("Lab", "play_mode", null)
	await _frames(8)


# ---------------------------------------------------------------- Boss 8 ARGOSY (the sky ray)

## Drop the player onto ARGOSY's back (body space at size 1) moving with it; once it lands,
## the deck carries it. True when ARGOSY knows you're riding.
func _argosy_board(boss, player, at := Vector3(2.0, 0.0, 1.8)) -> bool:
	_put(player, boss.global_transform * (Vector3(at.x, boss.DECK_Y + 0.4, at.z) * boss.size))
	player.velocity = boss.vel
	for i in 60:
		await physics_frame
		if player.is_on_floor():
			player.velocity = Vector3.ZERO   # standing on it: the deck carries you now
			break
	await _frames(3)
	return boss.riding


## A spot in ARGOSY's body space (size 1) in the world.
func _argosy_at(boss, local: Vector3) -> Vector3:
	return boss.global_transform * (local * boss.size)


## Stand on rock i of THE SHOALS.
func _argosy_rock(arena, player, i: int) -> void:
	_put(player, (arena.perches[i]["top"] as Vector3) + Vector3(0, 0.05, 0))


## ARGOSY: flies over THE SHOALS, size grows the deck, you ride it (the deck carries you),
## vents (slam x10 seals, cuts x2, shots x0.5, shut/hide/belly almost nothing, fins lure a
## swoop), three sealed = it falters, shake-off throws you unless a rope holds you, a rope
## held too long = plunge, bank slides you, spines hit, swoops learn, camping = gust then
## smash (never below min_rocks), clouds burn and bounce you to a rock, storm sinks the low
## rocks and lightning strikes yours, remoras, breach, every attack ends, souls rules.
func _argosy_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "boss_arenas", null)
	lab.set_value("Lab", "play_mode", 10)
	await _frames(5)
	var bosses = get_nodes_in_group("boss")
	var boss = bosses[0] if bosses.size() == 1 else null
	var arena = current_scene.get_node_or_null("Shoals")
	_check("argosy mode: only ARGOSY, in THE SHOALS, flying high over the clouds", boss != null and boss.boss_name == "ARGOSY" and arena != null \
		and boss.global_position.y > arena.sea_y + 20.0 and arena.alive_count() == 12, [bosses.size(), arena])
	if boss == null or arena == null:
		return
	var run_node = get_first_node_in_group("run")
	run_node.enabled = false
	run_node.state = run_node.State.SANDBOX
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var g = player.grapple
	var hp := func() -> float: return boss.health.health
	var top_up := func() -> void: boss.health.health = boss.health.max_health
	boss.active = false
	boss.force_attack(&"idle")
	# Size: the deck's collision and the body grow together.
	var deck_box: BoxShape3D = boss._deck.get_child(0).shape
	var w1: float = deck_box.size.x
	boss.size = 1.5
	var deck_box2: BoxShape3D = boss._deck.get_child(0).shape
	var grew: bool = is_equal_approx(deck_box2.size.x, w1 * 1.5) and is_equal_approx(boss.visual.scale.x / boss._rest_scale.x, 1.5)
	boss.size = 1.0
	_check("argosy size: the deck you stand on and the body grow together", grew, [w1, deck_box2.size.x])

	# Riding: land on its back, it carries you (you stay put on the deck while it flies).
	var on: bool = await _argosy_board(boss, player)
	boss.force_attack(&"ride")
	var lp0: Vector3 = boss.global_transform.affine_inverse() * player.global_position
	var w0: Vector3 = player.global_position
	await _frames(40)
	var lp1: Vector3 = boss.global_transform.affine_inverse() * player.global_position
	_check("argosy riding: land on its back = riding; the deck carries you (it moved, you stayed put on it)", on and boss.riding and boss.boards >= 1 \
		and lp0.distance_to(lp1) < 0.25 and w0.distance_to(player.global_position) > 4.0, [on, lp0, lp1, w0.distance_to(player.global_position)])

	# Vents: hits on an open vent by kind; shut vents, its hide, its belly; fins lure a swoop.
	boss._vent_t = -99.0   # (vents stay as the test sets them)
	for k in 3:
		boss._set_vent(k, false)
	var vent := func(k: int) -> Vector3: return _argosy_at(boss, Vector3(0, boss.DECK_Y, boss.VENT_Z[k]))
	boss._set_vent(0, true)
	var h0: float = hp.call()
	boss.take_hit(10.0, vent.call(0))
	var gun_d: float = h0 - hp.call()
	h0 = hp.call()
	player.slam.last_slam_frame = Engine.get_physics_frames()
	boss.take_hit(10.0, vent.call(0))
	player.slam.last_slam_frame = -1
	var slam_d: float = h0 - hp.call()
	var sealed0: bool = boss.vents_sealed[0] and not boss.vents_open[0]
	h0 = hp.call()
	var shut = boss.take_hit(10.0, vent.call(1))
	var shut_d: float = h0 - hp.call()
	boss._set_vent(1, true)
	h0 = hp.call()
	boss.take_punch(10.0, vent.call(1))
	var cut_d: float = h0 - hp.call()
	h0 = hp.call()
	var hide = boss.take_hit(10.0, _argosy_at(boss, Vector3(4.5, 1.0, -1.0)))
	var hide_d: float = h0 - hp.call()
	h0 = hp.call()
	boss.take_hit(10.0, _argosy_at(boss, Vector3(0, -1.5, 1.0)))
	var belly_d: float = h0 - hp.call()
	_check("argosy vents: open vent = slam x vent_slam_mult (and it seals), cut x vent_melee_mult, shot x vent_gun_mult; shut vent and hide x hide_mult, belly x belly_mult",
		is_equal_approx(gun_d, 10.0 * boss.vent_gun_mult) and is_equal_approx(slam_d, 10.0 * boss.vent_slam_mult) and sealed0 \
		and is_equal_approx(shut_d, 10.0 * boss.hide_mult) and shut.armored and is_equal_approx(cut_d, 10.0 * boss.vent_melee_mult) \
		and is_equal_approx(hide_d, 10.0 * boss.hide_mult) and hide.armored and is_equal_approx(belly_d, 10.0 * boss.belly_mult),
		[gun_d, slam_d, sealed0, shut_d, cut_d, hide_d, belly_d])
	# Seal the other two: it falters (stunned); then a shot on its back does vent_gun_mult x open_mult.
	for k in [1, 2]:
		boss._set_vent(k, true)
		player.slam.last_slam_frame = Engine.get_physics_frames()
		boss.take_hit(10.0, vent.call(k))
	player.slam.last_slam_frame = -1
	var faltered: bool = boss.faltered and boss.stunned and boss.state_name() == &"stunned"
	h0 = hp.call()
	boss.take_hit(10.0, _argosy_at(boss, Vector3(1.5, boss.DECK_Y, -1.2)))
	var open_d: float = h0 - hp.call()
	_check("argosy: seal all three vents in one ride = it FALTERS (stunned); its back is open then", faltered and is_equal_approx(open_d, 10.0 * boss.vent_gun_mult * boss.open_mult),
		[faltered, open_d])
	await _hitstop_over()
	boss.faltered = false
	for k in 3:
		boss.vents_sealed[k] = false
	boss.force_attack(&"ride")
	top_up.call()

	# Its picks while you ride: a rope held past hold_limit = plunge; long on its back = shake-off.
	boss._ride_t = 1.0
	boss._hold_t = boss.hold_limit
	var pick_plunge: StringName = boss._pick_attack(0.0)
	boss._hold_t = 0.0
	boss._ride_t = boss.shake_after
	var pick_shake: StringName = boss._pick_attack(0.0)
	boss._ride_t = 0.0
	_check("argosy picks: a rope held past hold_limit = plunge; on its back past shake_after = shake-off", pick_plunge == &"plunge" and pick_shake == &"shake", [pick_plunge, pick_shake])

	# Bank: you slide toward the low wing (no rope).
	lp0 = boss.global_transform.affine_inverse() * player.global_position
	boss.force_attack(&"bank")
	var bank_side: float = boss._side
	for f in 200:
		await physics_frame
		if boss.state_name() != &"bank":
			break
	lp1 = boss.global_transform.affine_inverse() * player.global_position
	_check("argosy bank: it tilts and you slide toward the low wing; it ends", (lp1.x - lp0.x) * -bank_side > 1.5 and boss.state_name() != &"bank",
		[lp0, lp1, bank_side, boss.state_name()])

	# Spines: a row comes up under you = hurt (and bounced).
	if not boss.riding:
		await _argosy_board(boss, player)
	boss.force_attack(&"ride")
	_put(player, _argosy_at(boss, Vector3(1.0, boss.DECK_Y + 0.05, boss.SPINE_ROWS[4])))
	player.velocity = boss.vel
	await _frames(2)
	player.velocity = Vector3.ZERO
	player.invulnerable = false
	player.health = player.max_health
	var ph0: float = player.health
	boss.force_attack(&"spines")
	for f in 240:
		await physics_frame
		if boss.state_name() != &"spines":
			break
	_check("argosy spines: the row under you bursts up = spine_damage, once; the attack ends", is_equal_approx(ph0 - player.health, boss.spine_damage) and boss.state_name() != &"spines",
		[ph0, player.health, boss.state_name()])
	player.invulnerable = true
	player.health = player.max_health

	# Shake-off: no rope = thrown off; a rope hooked to its back = held on.
	if not boss.riding:
		await _argosy_board(boss, player)
	boss.force_attack(&"ride")
	var t0: int = boss.throws
	boss.force_attack(&"shake")
	for f in 200:
		await physics_frame
		if boss.state_name() != &"shake":
			break
	await _frames(60)
	var thrown: bool = boss.throws == t0 + 1 and not boss.riding
	await _argosy_board(boss, player)
	boss.force_attack(&"ride")
	g.enabled = false   # (no input: the rope stays hooked)
	g._target = boss._deck
	g._local = Vector3(boss.ANCHORS[0].x, boss.DECK_Y + boss.PILLAR_H, boss.ANCHORS[0].z) * boss.size
	g.anchor = boss._deck.global_transform * g._local
	g._rope_len = (g.anchor - player.global_position).length() + 1.0
	g.state = g.HOOKED
	await _frames(3)
	var held0: bool = boss.holding
	boss.force_attack(&"shake")
	for f in 200:
		await physics_frame
		if boss.state_name() != &"shake":
			break
	var held: bool = held0 and boss.throws == t0 + 1 and boss.riding
	g.release()
	g.enabled = true
	_check("argosy shake-off: without a rope you're thrown off; a rope hooked to its back holds you on", thrown and held, [thrown, held0, boss.throws - t0, boss.riding])

	# Plunge (riding): it dives into the clouds and climbs back out; it ends.
	if not boss.riding:
		await _argosy_board(boss, player)
	boss.force_attack(&"ride")
	boss.force_attack(&"plunge")
	var low := INF
	for f in 900:
		await physics_frame
		low = minf(low, boss.global_position.y)
		if boss.state_name() != &"plunge":
			break
	_check("argosy plunge: it dives into the clouds, then climbs out", low < arena.sea_y and boss.state_name() != &"plunge", [low, arena.sea_y, boss.state_name()])

	# Clouds: falling in burns you and throws you back up toward a rock.
	g.release()
	await _frames(30)
	player.invulnerable = false
	player.health = player.max_health
	var burns0: int = arena.burns
	arena._cd = 0.0
	_put(player, Vector3(0, arena.sea_y - 0.5, 12))
	await _frames(2)
	var up_v: float = player.velocity.y
	var to_rock: Vector3 = (arena.perches[arena.nearest_perch(Vector3(0, arena.sea_y, 12), true)]["top"] as Vector3) - Vector3(0, 0, 12)
	var toward: bool = Vector2(player.velocity.x, player.velocity.z).dot(Vector2(to_rock.x, to_rock.z)) > 0.0
	_check("argosy clouds: falling in burns (CLOUD_DAMAGE) and throws you up toward the nearest rock", arena.burns == burns0 + 1 \
		and is_equal_approx(player.max_health - player.health, arena.CLOUD_DAMAGE) and up_v > 15.0 and toward, [arena.burns - burns0, player.health, up_v, toward])
	player.invulnerable = true
	player.health = player.max_health

	# Learning: board during a swoop = it passes higher next time; miss it = lower.
	var x0: float = boss.swoop_extra
	boss._boarded_this = true
	boss._learn()
	var up_x: float = boss.swoop_extra
	boss._boarded_this = false
	boss._learn()
	boss._learn()
	_check("argosy swoop learns: you boarded = learn_step higher; you missed = lower", is_equal_approx(up_x, x0 + boss.learn_step) \
		and is_equal_approx(boss.swoop_extra, up_x - 2.0 * boss.learn_step), [x0, up_x, boss.swoop_extra])
	boss.swoop_extra = 0.0

	# Fins: shots lure it (fin_mult on it); enough = the next pick is a swoop.
	boss.force_attack(&"idle")
	_argosy_rock(arena, player, 4)
	await _frames(20)
	boss.lure = 0.0
	h0 = hp.call()
	boss.take_hit(100.0, _argosy_at(boss, boss._fin_local(1)))
	var fin_d: float = h0 - hp.call()
	var lured: float = boss.lure
	boss.lure = boss.lure_need
	_check("argosy fins: a shot on a fin = fin_mult on it and lure; full lure = it swoops next", is_equal_approx(fin_d, 100.0 * boss.fin_mult) \
		and is_equal_approx(lured, 100.0) and boss._attack_weights(0.0).keys() == [&"swoop"], [fin_d, lured])
	boss.lure = 0.0

	# Camping: one rock too long = gust; still there = it smashes the rock (never below min_rocks).
	boss.active = true
	var recover0: float = boss.recover_time
	boss.recover_time = 99.0
	boss._camp_i = 4
	boss._camp_t = boss.camp_time
	boss._gusted = false
	var camp_gust: Dictionary = boss._attack_weights(0.0)
	boss._gusted = true
	var camp_smash: Dictionary = boss._attack_weights(0.0)
	var min0: int = boss.min_rocks
	boss.min_rocks = arena.alive_count()
	var camp_capped: Dictionary = boss._attack_weights(0.0)
	boss.min_rocks = min0
	_check("argosy camping: too long on a rock = gust, then smash; no smash if it would leave fewer than min_rocks", camp_gust.keys() == [&"gust"] \
		and camp_smash.keys() == [&"smash"] and camp_capped.keys() == [&"gust"], [camp_gust, camp_smash, camp_capped])
	boss._camp_t = 0.0

	# Every attack from a rock runs and ends (smash breaks your rock; the spawn rock is last).
	var stuck := []
	var alive0: int = arena.alive_count()
	for a: StringName in [&"strafe", &"gust", &"swoop", &"remoras", &"breach", &"smash"]:
		_argosy_rock(arena, player, 4 if a != &"smash" else 1)
		await _frames(3)
		boss.force_attack(a)
		var done := false
		for f in 900:
			await physics_frame
			if boss.state_name() != a:
				done = true
				break
			if boss.riding:   # (a pass can scoop you up: not what this checks)
				_argosy_rock(arena, player, 4)
		if not done:
			stuck.append([a, boss.state_name()])
		boss.force_attack(&"idle")
	_check("argosy: every attack runs and ends; smash broke the rock; remoras came", stuck.is_empty() and arena.alive_count() == alive0 - 1 \
		and not arena.perches[1]["alive"] and get_nodes_in_group("argosy_remoras").size() == boss.remoras, [stuck, arena.alive_count(), get_nodes_in_group("argosy_remoras").size()])
	_clear("argosy_remoras")
	_clear("projectiles")
	boss.recover_time = recover0

	# Phases: 2/3 = the storm (clouds rise, the low rocks sink, lightning hits your rock); 1/3 = it hunts.
	_argosy_rock(arena, player, 4)
	player.invulnerable = false
	player.health = player.max_health
	boss.active = false
	boss.health.health = boss.health.max_health * 0.65
	boss.take_hit(1.0, boss.global_position)
	var p2: bool = boss.phase == 2
	boss.active = true
	boss.recover_time = 99.0
	boss._strike_t = 0.0
	var struck := false
	var rode := false
	var strikes := []
	var last_t: float = boss._strike_t
	var where := []
	var last_on := -2
	# You stay put on rock 4 until the bolt lands: a knock from an earlier attack's leftovers
	# (no damage - you were invulnerable then) once had you in the air above it when it struck,
	# which is a fair dodge, not what this checks. Struck = hurt BY the lightning, not a remora.
	player.last_hurt_source = ""
	for f in 360:
		await physics_frame
		struck = struck or player.last_hurt_source == "argosy lightning"
		rode = rode or boss.riding
		if boss._strike_t > last_t + 0.5:
			strikes.append(f)
		last_t = boss._strike_t
		var rock_now: int = arena.perch_under(player.global_position)
		if rock_now != last_on:
			where.append([f, rock_now, snappedf(player.global_position.y, 0.1)])
			last_on = rock_now
		if (not struck and rock_now != 4) or (not player.is_on_floor() and player.global_position.y < 1.0):
			_argosy_rock(arena, player, 4)
	await _frames(30)
	var sunk: bool = not arena.perches[2]["alive"] and not arena.perches[6]["alive"] and arena.perches[4]["alive"]
	_check("argosy phase 2: the storm raises the clouds, sinks the low rocks; lightning strikes the rock you're on", p2 and arena.sea_y > arena.SEA_Y + 5.0 \
		and sunk and struck, [p2, arena.sea_y, sunk, struck, player.health, "rode it: %s" % rode, "strikes at", strikes, "on rock", where, player.last_hurt_source])
	player.invulnerable = true
	boss.health.health = boss.health.max_health * 0.3
	boss.take_hit(1.0, boss.global_position)
	boss.riding = false
	boss._camp_t = 0.0
	_check("argosy phase 3: it hunts (breach is its likeliest pick)", boss.phase == 3 and boss._attack_weights(0.0).get(&"breach", 0.0) > 1.0, boss.phase)
	boss.recover_time = recover0
	boss.active = false
	boss.force_attack(&"idle")

	# Souls rules for the fight.
	player.souls_rules = false
	boss.active = true
	boss.force_attack(&"recover")
	await _frames(3)
	_check("argosy: souls rules on for the fight (the usual heals)", player.souls_rules and int(player.items.get_item(&"heal").charges) == player.items.get_item(&"heal").charges_max, [player.souls_rules, player.items.get_item(&"heal").charges])
	boss.active = false
	boss.force_attack(&"idle")
	player.souls_rules = false
	_clear("argosy_remoras")
	lab.set_value("Lab", "play_mode", null)
	await _frames(8)


# ---------------------------------------------------------------- the Real Estate Consultant (VERTIGO's NPC)

## Talk until answers show (or the talk ends). Returns the answers on screen.
func _talk_to_answers(talk) -> Array:
	for i in 400:
		if not talk.is_open:
			return []
		if talk.line != null and not talk._typing and not talk.answers().is_empty():
			return talk.answers()
		if talk.line != null and not talk._busy:
			talk.advance()
		await process_frame
	return []


## Pick the answer containing `part`; false if it isn't there.
func _say(talk, part: String) -> bool:
	var ans: Array = await _talk_to_answers(talk)
	for i in ans.size():
		if String(ans[i]).contains(part):
			talk.choose(i)
			await process_frame
			return true
	return false


## Every line he says from now until answers show or the talk ends, joined.
func _hear(talk) -> String:
	var said := []
	var last = null
	for i in 400:
		if not talk.is_open:
			break
		if talk.line != null and talk.line != last:
			last = talk.line
			said.append(talk.line.text)
		if talk.line != null and not talk._typing and not talk.answers().is_empty():
			break
		if talk.line != null and not talk._busy:
			talk.advance()
		await process_frame
	return " | ".join(said)


## The leprechaun park (VERTIGO, through the arch behind the spawn): built and open, 18
## different knee-high leprechauns, every line resolves, talking (no = left alone, maybe =
## the park heats up), noticing + following, grabbing your legs, kicking one off, the catch
## (green, a bench, a splatter, the count, all saved), popping into coins and coming back.
func _park_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "play_mode", 7)
	await _frames(12)
	var park = current_scene.find_child("LeprechaunPark", true, false)
	var player = get_first_node_in_group("player")
	var talk = root.get_node("Talk")
	_check("park: in VERTIGO, a quiet zone", park != null and park.is_in_group("quiet_zones") and park.quiet_radius > 0.0)
	if park == null:
		return
	player.invulnerable = true
	Progress.npcs.erase("leprechauns")
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var through := PhysicsRayQueryParameters3D.create(Vector3(0, 1.5, 86), Vector3(0, 1.5, 92))
	through.exclude = [player.get_rid()]
	var wall := PhysicsRayQueryParameters3D.create(Vector3(40, 1.5, 86), Vector3(40, 1.5, 92))
	var roof := PhysicsRayQueryParameters3D.create(Vector3(0, 12, 86), Vector3(0, 12, 92))
	var over := PhysicsRayQueryParameters3D.create(Vector3(0, 30, 160), Vector3(0, 30, 164))   # the unseen wall above the back hedge
	_check("park: the arch is open, the city wall stands either side and above it, the park is walled in to the sky",
		space.intersect_ray(through).is_empty() and not space.intersect_ray(wall).is_empty() and not space.intersect_ray(roof).is_empty() \
		and not space.intersect_ray(over).is_empty())
	var leps: Array = park.leps
	var looks := {}
	var tall := 0.0
	for l in leps:
		var k = l.look
		looks[[k.hat, k.beard, k.outfit, k.coat_color, k.round_body, k.extras].hash()] = true
		tall = maxf(tall, k.top())
	var kinds := {}
	for l in leps:
		kinds[l.mind.kind] = int(kinds.get(l.mind.kind, 0)) + 1
	_check("park: 18 leprechauns, every one looks different, all knee-high, 7 bold 4 shy 3 grumpy 4 drunk", leps.size() == 18 and looks.size() == 18 \
		and tall < 0.7 and kinds == {"bold": 7, "shy": 4, "grumpy": 3, "drunk": 4}, [leps.size(), looks.size(), tall, kinds])
	# Every cue the park and the leprechauns use has a line, with the {{...}} filled in.
	var mind = leps[0].mind
	mind.caught_total = 5
	mind.bosses = ["BONK"]
	var bad := []
	for cue in ["b_notice", "b_enter", "b_leave", "b_follow_bold", "b_follow_shy", "b_follow_grumpy", "b_follow_drunk", "b_grab", "b_shaken",
			"b_no_sulk", "b_maybe_shout", "b_legend", "b_idle_fish", "b_idle_nap", "b_idle_picnic", "b_idle_jig", "b_idle_swing", "b_dash",
			"b_grapple", "b_blast", "b_sword", "b_shotgun", "b_hit_self", "b_hit_other", "b_splat", "b_wake", "b_caught_0", "b_caught_few",
			"b_caught_lots", "b_boss", "chat"]:
		var line = await root.get_node("DialogueManager").get_next_dialogue_line(park.dialogue, cue, [{"lep": mind}])
		if line == null or line.text.strip_edges() == "" or line.text.contains("{{"):
			bad.append(cue)
	_check("park: every bark cue has a line, filled in", bad.is_empty(), bad)
	var pile0: int = park.pile_size
	lab.set_value("Leprechauns", "pile_size", 6)
	_check("park: its knobs are in the Lab (Game tab: Leprechauns)", lab._sections.has("Leprechauns") and park.pile_size == 6 and lab.TAB_OF.get("Leprechauns") == "Game", park.pile_size)
	lab.set_value("Leprechauns", "pile_size", pile0)
	park.bark_every = 9999.0   # quiet from here on (lines don't get in the way of the checks)
	for l in leps:
		l._bark_cd = 9999.0
	# Talking: no = that one leaves you alone for a while.
	var lep = leps[0]
	_put(player, park.CENTER + Vector3(0, 0.1, -12))
	await _frames(2)
	lep.mind.from_dict({})
	lep.interact(player)
	var ans: Array = await _talk_to_answers(talk)
	_check("park: E on one = a talk (paused), two answers, worded in full", talk.is_open and paused and ans.size() == 2 \
		and not ans.any(func(a: String) -> bool: return a.contains("{{") or a.strip_edges() == ""), ans)
	talk.choose(0)
	await _hear(talk)
	await _frames(2)
	_check("park: no = it leaves you alone a while, and remembers", not talk.is_open and lep.mind.answer == "no" and lep.mind.last == "no" \
		and lep.snub_t > 10.0 and not lep.noticed, [lep.mind.answer, lep.snub_t])
	# It remembers you next time (its own opener).
	lep.interact(player)
	var again: String = await _hear(talk)
	await _talk_to_answers(talk)
	var heat0: float = park.heat
	talk.choose(1)
	await _hear(talk)
	await _frames(2)
	var hearts := 0
	for l in leps:
		if l.noticed:
			hearts += 1
	_check("park: maybe = the park heats up, the others take notice", lep.mind.answer == "maybe" and park.heat >= heat0 + 0.99 and hearts >= 5, [park.heat, hearts, again.left(60)])
	park.heat = 0.0
	# Noticing + following: a bold one walks up to you.
	var bold = null
	for l in leps:
		if l.mind.kind == "bold" and l != lep:
			bold = l
			break
	for l in leps:
		l.noticed = false
		l.snub_t = 0.0
		if l != bold:
			l.snub_t = 9999.0   # only this one comes
			l.release()
	_put(player, bold.global_position + Vector3(6, 0.1, 0))
	await _frames(3)
	var d0: float = bold.global_position.distance_to(player.global_position)
	await _frames(70)
	var d1: float = bold.global_position.distance_to(player.global_position)
	_check("park: a bold one notices you and comes after you", bold.noticed and bold.state == "follow" and d1 < d0 - 1.5, [bold.state, d0, d1])
	# Standing still next to it: it grabs your legs and you slow down.
	park.grab_delay = 0.1
	for i in 120:
		await physics_frame
		if bold.state == "grab":
			break
	await _frames(2)
	_check("park: stand still and it grabs your legs (you're slower)", bold.state == "grab" and park.grabbers.has(bold) and player.held_mult < 1.0, [bold.state, player.held_mult])
	player.jumped.emit()
	await _frames(2)
	_check("park: jump = it's kicked off (waits before grabbing again)", bold.state == "follow" and not park.grabbers.has(bold) and bold._kick_t > 0.5 \
		and is_equal_approx(player.held_mult, 1.0), [bold.state, player.held_mult])
	# The catch: enough on your legs = green, a bench, a splatter, the count (saved).
	park.pile_size = 3
	park.fade_time = 0.6
	var splats0: int = park.splatters.splats.size()
	var count0: int = park.caught_count
	var on := 0
	for l in leps:
		if l.state != "popped" and on < 3:
			park.try_grab(l)
			on += 1
	await _frames(3)
	var greened: bool = park.catching and player.held_mult == 0.0
	for i in 200:
		await physics_frame
		if not park.catching:
			break
	await _frames(2)
	var benched: bool = park.grounds.benches.any(func(b: Dictionary) -> bool: return (b["pos"] as Vector3).distance_to(player.global_position * Vector3(1, 0, 1)) < 1.6)
	var saved: Dictionary = Progress.npc("leprechauns")
	_check("park: caught = green-out, you wake on a bench, a new splatter, the count goes up, all saved", greened and not park.catching and benched \
		and park.caught_count == count0 + 1 and park.splatters.splats.size() == splats0 + 1 and park.splatters.nodes.size() == park.splatters.splats.size() \
		and park.grabbers.is_empty() and is_equal_approx(player.held_mult, 1.0) and int(saved.get("caught", 0)) == park.caught_count \
		and (saved.get("splats", []) as Array).size() == park.splatters.splats.size() and (saved.get("leps", {}) as Dictionary).size() == 18 \
		and park.grounds.sign_count.text == str(park.caught_count), [greened, benched, park.caught_count, park.splatters.splats.size(), saved.get("caught")])
	# Leaving the park: anyone on your legs lets go.
	park.pile_size = 99
	park.try_grab(leps[1])
	_put(player, Vector3(0, 0.1, 80))
	await _frames(3)
	_check("park: walk out and they let go", park.grabbers.is_empty() and is_equal_approx(player.held_mult, 1.0) and not park.grounds.inside(player.global_position))
	# Hit one: gold coins, gone, back a bit later. The gun's ray finds it.
	var target = leps[2]
	_put(player, target.global_position + Vector3(0, 0.1, -2))
	await _frames(2)
	var ray := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 0.3, target.global_position + Vector3.UP * 0.3)
	ray.exclude = [player.get_rid()]
	var hit: Dictionary = space.intersect_ray(ray)
	park.pop_time = 0.3
	target.take_hit(10.0, target.global_position)
	var gone: bool = target.state == "popped" and not target.visible and target.mind.last == "hit"
	for i in 90:   # (pop_time, stretched by any hit-pause)
		await physics_frame
		if target.visible and target.state != "popped":
			break
	_check("park: a shot finds one; hit = it pops (gone), then comes back", hit.get("collider") == target and gone and target.visible and target.state != "popped", [hit.get("collider"), target, gone, target.visible, target.state])
	# The real E: looking at one in reach shows "talk"; a popped one (gone) doesn't.
	var near_one = leps[3]
	for l in leps:
		l.snub_t = 9999.0
		l.noticed = false
	near_one.release()
	near_one.global_position = Vector3(20, 0, 118)
	_put(player, Vector3(20, 0.05, 120))
	await _frames(2)
	_aim_at(player, near_one.interact_point())
	await _frames(3)
	var prompt_ok: bool = player.interactor.current == near_one and player.interactor.prompt().contains("talk")
	park.pop_time = 999.0
	near_one.pop()
	await _frames(3)
	_check("park: E prompt says talk when you look at one; none once it's popped (gone)", prompt_ok and player.interactor.current != near_one \
		and not near_one.is_in_group("hittable"), [prompt_ok, player.interactor.current])
	# Every real weapon pops one, looking down at it: rifle, punch, sword, explosive.
	var popped := {}
	var weapons := ["rifle", "punch", "sword", "blast"]
	for w in weapons:
		var t = null
		for l in leps:
			if l.state != "popped" and l.state != "grab" and l != near_one:
				t = l
				break
		t.global_position = Vector3(-20, 0, 118)
		t.velocity = Vector3.ZERO
		var dist: float = {"rifle": 4.0, "punch": 1.2, "sword": 1.4, "blast": 3.0}[w]
		_put(player, Vector3(-20, 0.05, 118 + dist))
		await _frames(2)
		t.global_position = Vector3(-20, 0, 118)
		_aim_at(player, t.global_position + Vector3.UP * 0.3)
		await _frames(2)
		match w:
			"rifle":
				player.gun.switch_to(0)
				await _frames(30)
				t.global_position = Vector3(-20, 0, 118)   # it wandered off during the swap
				await physics_frame
				_aim_at(player, t.global_position + Vector3.UP * 0.3)
				player.gun.shoot()
			"punch":
				player.melee.punch()
			"sword":
				player.gun.switch_to(3)
				await _frames(30)
				t.global_position = Vector3(-20, 0, 118)   # it wandered off during the swap
				await physics_frame
				_aim_at(player, t.global_position + Vector3.UP * 0.3)
				player.sword.slash()
			"blast":
				player.items.get_item(&"explosive").blast(t.global_position, 1.0, false)
		for i in 40:
			await physics_frame
			if t.state == "popped":
				break
		popped[w] = t.state == "popped"
		await _hitstop_over()
	player.gun.switch_to(0)
	_check("park: a real rifle shot, punch, sword cut and explosive each pop one (aimed down at it)", popped.values().all(func(v): return v), popped)
	# A chase round the park (past the gazebo, benches, the hill and the pond): nobody gets
	# stuck on anything, nobody ends up in the pond or outside the park.
	while not park.level.nav_ready:
		await physics_frame
	park.pop_time = 0.1
	for l in leps:   # the ones popped above come back now
		l._pop_t = 0.0
	await _frames(10)
	park.grab_delay = 999.0
	park.heat = 5.0
	park.heat_fade = 99999.0
	for l in leps:
		l.snub_t = 0.0
	var loop := [Vector3(-12, 0, 104), Vector3(-26, 0, 124), Vector3(-19, 0, 136), Vector3(-8, 0, 152), Vector3(31, 0, 150),
		Vector3(19, 0, 128), Vector3(12, 0, 112), Vector3(12, 0, 95), Vector3(-12, 0, 104)]
	var at: Vector3 = loop[0]
	var leg := 0
	var stuck_for := {}
	var worst := 0
	var last_at := {}
	for frame in 60 * 25:
		var to: Vector3 = loop[(leg + 1) % loop.size()] - at
		if to.length() < 0.2:
			leg = (leg + 1) % loop.size()
		else:
			at += to.normalized() * minf(4.5 / 60.0, to.length())
		player.global_position = at + Vector3.UP * (park.grounds.ground_y(at.x, at.z) + 0.05)
		player.velocity = to.normalized() * 4.5
		await physics_frame
		if frame % 30 == 0:
			for l in leps:
				var moved: float = l.global_position.distance_to(last_at.get(l, Vector3.INF))
				last_at[l] = l.global_position
				if l.state == "follow" and moved < 0.15 and l.global_position.distance_to(player.global_position) > 4.0:
					stuck_for[l] = int(stuck_for.get(l, 0)) + 1
					worst = maxi(worst, stuck_for[l])
				else:
					stuck_for[l] = 0
	var lost := leps.filter(func(l) -> bool: return not park.grounds.inside(l.global_position) or park.grounds.in_pond(l.global_position) or l.global_position.y < -0.5)
	var chasing := leps.filter(func(l) -> bool: return l.state == "follow")
	var bold_chasers := chasing.filter(func(l) -> bool: return l.mind.kind == "bold")
	var close := bold_chasers.filter(func(l) -> bool: return l.global_position.distance_to(player.global_position) < 15.0).size()
	_check("park: a chase round the park (8+ after you): nobody stuck over 1.5 s, nobody in the pond or out, the bold ones keep up", chasing.size() >= 8 and bold_chasers.size() >= 4 and worst <= 3 and lost.is_empty() and close == bold_chasers.size(), [chasing.size(), bold_chasers.size(), worst, lost.size(), close])
	park.heat = 0.0
	# Lines about what you do: a dash, the hook, an explosive, swapping to the sword.
	park.bark_every = 9999.0
	park.bark_gap = 0.0
	var talker = null
	for l in leps:
		l.state = "go"
		l.noticed = false
		l.snub_t = 9999.0
	talker = leps[5]
	talker.global_position = Vector3(-8, 0, 140)
	_put(player, Vector3(-8, 0.05, 143))
	await _frames(3)
	var said := {}
	for ev in ["b_dash", "b_grapple", "b_blast", "b_sword"]:
		for l in leps:
			l.hide_line()
		park._event_cd.clear()
		match ev:
			"b_dash":
				player.dashed.emit()
			"b_grapple":
				player.grapple.attached.emit(5.0)
			"b_blast":
				player.items.get_item(&"explosive").blasted.emit(Vector3(-8, 0, 141), 0)
			"b_sword":
				player.gun.swapped.emit(3)
		await _frames(4)
		said[ev] = leps.any(func(l) -> bool: return l._bark.visible and l._bark.text != "")
	player.gun.switch_to(0)
	_check("park: they comment when you dash, hook, blow something up, or draw the sword", said.values().all(func(v): return v), said)
	# Personalities. Shy: noticed you, nobody's said maybe = it backs off and peeks.
	var shy = leps.filter(func(l) -> bool: return l.mind.kind == "shy")[0]
	var grumpy = leps.filter(func(l) -> bool: return l.mind.kind == "grumpy")[0]
	var drunk = leps.filter(func(l) -> bool: return l.mind.kind == "drunk")[0]
	park.heat = 0.0
	for l in [shy, grumpy, drunk]:
		l.snub_t = 0.0
		l.noticed = false
		l.state = "go"
	shy.global_position = Vector3(-10, 0, 122)   # open lawn (the hill starts at x -8)
	grumpy.global_position = Vector3(20, 0, 150)
	drunk.global_position = Vector3(-24, 0, 108)
	_put(player, Vector3(-10, 0.05, 126))
	await _frames(3)
	var shy_d0: float = shy.global_position.distance_to(player.global_position)
	await _frames(60)
	var shy_ok: bool = shy.noticed and shy.state == "keep_away" and absf(shy.global_position.y) < 0.1 and shy.global_position.distance_to(player.global_position) > shy_d0 + 1.0
	_put(player, Vector3(20, 0.05, 145))
	await _frames(30)
	var grumpy_stays: bool = grumpy.noticed and grumpy.state != "follow"
	park.heat = 2.0
	await _frames(20)
	var grumpy_comes: bool = grumpy.state == "follow"
	park.heat = 0.0
	_put(player, Vector3(-24, 0.05, 116))
	var side := []
	for i in 90:
		await physics_frame
		if i % 10 == 0:
			side.append(drunk.global_position.x)
	var wobble: float = side.max() - side.min()
	_check("park: shy backs off; grumpy stays put until you've said maybe twice; drunk wobbles after you", shy_ok and grumpy_stays and grumpy_comes \
		and drunk.state == "follow" and wobble > 0.8, [shy_ok, grumpy_stays, grumpy_comes, drunk.state, wobble])
	# Saving through the real file format (JSON text): the count, splatters and memories come back.
	park.add_splat()
	leps[0].mind.say("maybe")
	park._save()
	var text := JSON.stringify(Progress.npc("leprechauns"))
	var back: Dictionary = JSON.parse_string(text)
	var saved_count: int = park.caught_count
	var splat_n: int = park.splatters.splats.size()
	Progress.npcs["leprechauns"] = back
	park.caught_count = 0
	park.splatters.splats.clear()
	park._load()
	park.splatters.redraw()
	leps[0].mind.from_dict({})
	leps[0].mind.from_dict((back["leps"] as Dictionary)[leps[0].mind.name])
	_check("park: saved as JSON and loaded back: count, splatters (drawn again) and what they remember", park.caught_count == saved_count \
		and park.splatters.splats.size() == splat_n and park.splatters.nodes.size() == splat_n and leps[0].mind.last == "maybe" and leps[0].mind.remembers(), \
		[park.caught_count, saved_count, park.splatters.splats.size(), splat_n, leps[0].mind.last])
	# A splatter skips what it's told to skip (the leprechauns): a slab over the whole park,
	# skipped, lets it land below; not skipped, it lands on the slab.
	var slab := StaticBody3D.new()
	slab.collision_layer = 1
	var slab_shape := CollisionShape3D.new()
	var slab_box := BoxShape3D.new()
	slab_box.size = Vector3(park.grounds.AREA.size.x + 10.0, 1.0, park.grounds.AREA.size.y + 10.0)
	slab_shape.shape = slab_box
	slab.add_child(slab_shape)
	park.add_child(slab)
	slab.global_position = Vector3(park.grounds.CENTER.x, 20.0, park.grounds.CENTER.z)
	await physics_frame
	var splat_keep: Array = park.splatters.splats.duplicate(true)
	var skipped_ok: bool = park.splatters.add([slab.get_rid()] as Array[RID]) and float(park.splatters.splats[-1][1]) < 19.0
	var on_slab: bool = park.splatters.add([] as Array[RID]) and absf(float(park.splatters.splats[-1][1]) - 20.5) < 0.05
	_check("park: a splatter skips what it's told to (the leprechauns), lands on whatever else is there", skipped_ok and on_slab,
		[skipped_ok, on_slab, park.splatters.splats.slice(-2)])
	slab.queue_free()
	park.splatters.splats = splat_keep
	park.splatters.redraw()
	# Pigeons: someone running past (over 5 m/s) flushes them; standing next to them doesn't.
	var pigeon: Dictionary = park.grounds._pigeons[0]
	for pg: Dictionary in park.grounds._pigeons:
		pg["fly"] = 0.0
	var pl_keep: Vector3 = player.global_position
	player.set_physics_process(false)   # hold the velocity we set
	player.global_position = (pigeon["node"] as Node3D).global_position
	player.velocity = Vector3.ZERO
	for i in 5:
		await physics_frame
	var stayed: bool = float(pigeon["fly"]) == 0.0
	player.velocity = Vector3(8.0, 0, 0)
	await physics_frame
	await physics_frame
	var flushed: bool = float(pigeon["fly"]) > 0.0
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	player.global_position = pl_keep
	_check("park: pigeons stay for someone standing by, fly off when someone runs past", stayed and flushed, [stayed, flushed, pigeon["fly"]])
	# Every spot is on the ground or on its thing (bench, swing, gazebo), never sunk inside the hill.
	var sunk := []
	for s: Dictionary in park.grounds.spots:
		var p: Vector3 = s["pos"]
		if p.y < park.grounds.ground_y(p.x, p.z) - 0.05:
			sunk.append([s["act"], p])
	# The walk home: all 18 let loose in the middle of the lawn find their own spot and get back to it
	# (fishing, the jig on the gazebo floor, the swings, the bench naps, picnics, wandering).
	_put(player, Vector3(0, 0.1, 70))   # out of the park: nobody notices you
	await _frames(2)
	for i in leps.size():
		var l = leps[i]
		l.snub_t = 0.0
		l._pop_t = 0.0
		l.noticed = false
		if l.state == "popped":
			l._come_back()
		l.release()
		l._leave_spot()
		l.global_position = Vector3(-5.0 + float(i % 6) * 2.0, 0.05, 116.0 + float(i / 6) * 2.0)
		l.velocity = Vector3.ZERO
	var walk0: float = park.bold_speed
	park.bold_speed = walk0 * 2.0   # home at 4.8 m/s (they rush at 5.4): same paths, half the wait
	var home_t := {}
	var t0 := Time.get_ticks_usec()
	for f in 60 * 45:
		await physics_frame
		for l in leps:
			if l.state == "act" and not home_t.has(l.mind.name):
				home_t[l.mind.name] = snappedf(float(f) / 60.0, 0.1)
		if home_t.size() == leps.size():
			break
	park.bold_speed = walk0
	var not_home := leps.filter(func(l) -> bool: return not home_t.has(l.mind.name)).map(func(l) -> Array: return [l.mind.name, l.home["act"], l.state, l.global_position])
	print("park walk home: ", home_t, " in ", (Time.get_ticks_usec() - t0) / 1000, " ms")
	_check("park: every spot on the ground (none inside the hill); all 18 walk home from the middle and sit back down", sunk.is_empty() and not_home.is_empty(), [sunk, not_home])
	# Overheard chat: two sitting side by side, you nearby: sooner or later one says the first half
	# and the other answers (the answer only comes through a chat: b can't bark on its own here).
	var ca = leps.filter(func(l) -> bool: return not l.home.has("swing") and l.home["act"] != "wander")[0]
	var cb = leps.filter(func(l) -> bool: return not l.home.has("swing") and l.home["act"] != "wander")[1]
	for l in leps:
		l.snub_t = 9999.0   # nobody comes over
		l.hide_line()
	ca.global_position = Vector3(0, 0, 118)
	cb.global_position = Vector3(1.5, 0, 118)
	_put(player, Vector3(0.7, 0.05, 122))
	await _frames(2)
	var b_said := ""
	var gap0: float = park.bark_gap
	park.bark_gap = 0.0
	ca._bark_cd = 0.0
	for f in 60 * 40:
		await physics_frame
		for l in [ca, cb]:
			l.state = "act"
			l.noticed = false
		cb._bark_cd = 99.0
		park._event_cd["b_splat"] = park._t
		if ca._bark.visible:   # said its line (a chat opener or a line of its own): next try at once
			ca.hide_line()
			ca._bark_cd = 0.0
		if cb._bark.visible:
			b_said = cb._bark.text
			break
	park.bark_gap = gap0
	_check("park: two sitting together chat (one asks, the other answers)", b_said != "", b_said)
	Progress.npcs.erase("leprechauns")


func _compile_checks() -> void:
	var bad := []
	var todo := ["res://scripts"]
	var n := 0
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		for d: String in DirAccess.get_directories_at(dir):
			todo.append(dir + "/" + d)
		for f: String in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				n += 1
				var s: Script = load(dir + "/" + f)
				if s == null or not s.can_instantiate():
					bad.append(f)
	_check("compile: every game script compiles (%d), even ones no test loads" % n, bad.is_empty() and n > 90, bad)


## Online pieces that don't need two games (tests/run_net.sh runs two real ones): the
## address Join understands, names, starting offline, and the smoothing of a friend's figure.
func _net_checks() -> void:
	var net = root.get_node("Net")
	var N = load("res://scripts/autoload/net.gd")   # loaded, not named: it uses autoloads (see top)
	var cases := {"something.ply.gg:12345": ["something.ply.gg", 12345], "1.2.3.4": ["1.2.3.4", N.PORT],
		"::1": ["::1", N.PORT], "[::1]:999": ["::1", 999], "  host.example:80 ": ["host.example", 80], "": []}
	var wrong := []
	for text: String in cases:
		if N.parse_address(text) != cases[text]:
			wrong.append([text, N.parse_address(text)])
	_check("net: Join reads host:port, a bare host (default port), IPv6 with and without a port", wrong.is_empty(), wrong)
	_check("net: names are cleaned (blank = Player, at most 16 letters)", N.clean_name("   ") == "Player" \
		and N.clean_name("A Very Long Name Indeed Yes").length() == 16 and N.my_name() != "", N.my_name())
	_check("net: the game starts offline", net.state == net.State.OFFLINE and not net.online() and not net.link.is_open())
	# A friend's figure is drawn a little behind, sliding between their positions by their own clock.
	var T = load("res://scripts/net/net_tracks.gd")
	var tr = T.new()
	tr.delay = 0.1
	var now: float = T.now()
	tr.file(2, 2, [now - 0.2, Vector3.ZERO, 0.0, 0.0, 0, false])
	tr.file(2, 2, [now, Vector3(4, 0, 0), 1.0, 0.0, 0, false])
	var mid: Array = tr.sample(2, 2)
	tr.file(2, 2, [now - 0.1, Vector3(-50, 0, 0), 0.0, 0.0, 0, false])   # late and out of order: ignored
	var after_late: Array = tr.sample(2, 2)
	_check("net: a friend is drawn 0.1 s behind, halfway between their last two positions; a late old one is ignored",
		mid.size() == 6 and absf((mid[1] as Vector3).x - 2.0) < 0.25 and absf((after_late[1] as Vector3).x - 2.0) < 0.25, [mid, after_late])
	var tp = T.new()
	tp.delay = 0.0
	var t0: float = T.now()
	tp.file(3, 3, [t0 - 0.5, Vector3.ZERO, 0.0, 0.0, 0, false])
	tp.file(3, 3, [t0 - 0.4, Vector3(1, 0, 0), 0.0, 0.0, 0, false])   # 10 m/s, then nothing for 0.4 s
	tp._offsets[3] = 0.0   # (their clock is known to match ours: those frames are 0.4 s late now)
	var ahead: Array = tp.sample(3, 3)
	tp.file(3, 3, [t0 - 0.3, Vector3(40, 0, 0), 0.0, 0.0, 0, false])   # a teleport (boss door, respawn)
	var jumped: Array = tp.sample(3, 3)
	_check("net: late frames: a friend keeps going only briefly (0.15 s), and a teleport jumps instead of sliding",
		absf((ahead[1] as Vector3).x - 2.5) < 0.2 and (jumped[1] as Vector3).x == 40.0, [ahead[1], jumped[1]])
	var N2 = load("res://scripts/autoload/net.gd")
	var RP = load("res://scripts/net/remote_player.gd")
	var bytes: PackedByteArray = N2.pack_state(7, Vector3(1.5, -2, 300), 4.0, -0.5, RP.F_LOW | RP.F_FLOOR, RP.G_CHARGE, 2, null, 2)
	var back: Array = N2.unpack_state(bytes)
	var roped: PackedByteArray = N2.pack_state(7, Vector3.ZERO, 0.0, 0.0, 0, 0, 0, Vector3(5, 6, 7), 1)
	var back_rope: Array = N2.unpack_state(roped)
	var junk: Array = N2.unpack_state(PackedByteArray([1, 2, 3]))
	var bad_item: Array = N2.unpack_state(N2.pack_state(7, Vector3.ZERO, 0.0, 0.0, 0, 0, 0, null, 99))
	_check("net: your player's update (where, look, pose, weapon, rope end, item in use) reads back the same on the other side; junk is refused",
		bytes.size() == 30 and back.size() == 10 and back[4] == 7 and (back[1] as Vector3).is_equal_approx(Vector3(1.5, -2, 300)) \
		and absf(float(back[2]) - 4.0) < 0.001 and absf(float(back[3]) + 0.5) < 0.01 and back[5] == RP.F_LOW | RP.F_FLOOR \
		and back[6] == RP.G_CHARGE and back[7] == 2 and back[8] == null and back[9] == 2 and roped.size() == 42 and back_rope[8] == Vector3(5, 6, 7) and back_rope[9] == 1 \
		and back_rope[5] & RP.F_ROPE and junk.is_empty() and bad_item.is_empty(), [bytes.size(), back, back_rope])
	var pl = root.get_tree().get_first_node_in_group("player")
	var was_sliding: bool = pl.sliding
	pl.sliding = true
	var pf: Array = N2.player_flags(pl)
	pl.sliding = was_sliding
	_check("net: your slide goes out in your update (as a slide, and low)", pf[0] & RP.F_SLIDE and pf[0] & RP.F_LOW, pf)
	# The fake bad connection keeps reliable messages in order, even with jitter.
	var link = load("res://scripts/net/net_link.gd").new()
	link.lag_ms = 150
	link.jitter_ms = 60
	for i in 30:
		link._queue(1, [i], true)
	var times: Array = link._inbox.map(func(e: Array) -> int: return int(e[0]))
	var sorted_times := times.duplicate()
	sorted_times.sort()
	_check("net: fake lag delays messages, and reliable ones keep their order under jitter", times == sorted_times \
		and int(times[0]) >= Time.get_ticks_msec() + 50, times.slice(0, 4))
	link.free()
	# A friend's body: hidden until their first frame; holds what they hold; crouches; slides.
	var r = RP.new()
	r.setup("Friend", 2)
	root.add_child(r)
	var hidden_first: bool = not r.visible
	var stand := [0.0, Vector3(3, 0, 4), 1.0, 0.2, 0, RP.F_FLOOR, 0, 1, null]
	r.place(stand)
	var shown: Array = r._weapons.map(func(w: Node3D) -> bool: return w.visible)
	_check("net: a friend appears at their first position with their name, holding what they hold (a shotgun: only the shotgun)",
		hidden_first and r.visible and r.global_position == Vector3(3, 0, 4) and r._tag.text == "Friend" \
		and r.is_in_group("remote_players") and shown == [false, true, false, false] \
		and r.muzzle().distance_to(r.global_position + Vector3.UP * 1.3) < 1.0, [shown, r.muzzle()])
	for i in 40:
		r._process(0.016)
	var hips_up: float = r._hips.position.y
	var crouched := stand.duplicate()
	crouched[5] = RP.F_FLOOR | RP.F_LOW
	r.place(crouched)
	for i in 40:
		r._process(0.016)
	var hips_low: float = r._hips.position.y
	var sliding := stand.duplicate()
	sliding[5] = RP.F_FLOOR | RP.F_LOW | RP.F_SLIDE
	r.place(sliding)
	for i in 40:
		r._process(0.016)
	_check("net: a friend's body crouches (hips down) and leans back in a slide, like they do",
		hips_up - hips_low > 0.2 and r._torso.rotation.x > 0.3, [hips_up, hips_low, r._torso.rotation.x])
	var roping := stand.duplicate()
	roping[5] = RP.F_ROPE
	roping[8] = Vector3(3, 20, -10)
	r.place(roping)
	r._process(0.016)
	_check("net: a friend's grapple rope runs from their wrist to where their hook is", r._rope.visible \
		and absf(r._rope.global_basis.y.length() - r._wrist.global_position.distance_to(Vector3(3, 20, -10))) < 0.05)
	# Friendly fire: their hitbox is on the friends' layer (guns see it, nothing walks into it).
	var aloft := stand.duplicate()
	aloft[1] = Vector3(3, 300, 4)
	r.place(aloft)
	var q := PhysicsRayQueryParameters3D.create(Vector3(3, 301, 10), Vector3(3, 301, -2))   # (up in the air: nothing else in the way)
	q.collision_mask = 1 | RP.FRIEND_LAYER
	await root.get_tree().physics_frame
	var ray_on: Dictionary = r.get_world_3d().direct_space_state.intersect_ray(q)
	var layer_on: int = r._hitbox.collision_layer
	r.set_hittable(false)
	await root.get_tree().physics_frame
	var ray_off: Dictionary = r.get_world_3d().direct_space_state.intersect_ray(q)
	var off_hit = r.take_hit(10.0, Vector3(3, 1, 4))
	_check("net: friendly fire on: your bullets find a friend; off: they pass through and nothing lands",
		ray_on.get("collider") != null and (ray_on.get("collider") as Object).get_script() == load("res://scripts/net/remote_hitbox.gd") and layer_on == RP.FRIEND_LAYER and r._hitbox.collision_layer == 0 \
		and ray_off.is_empty() and off_hit.damage == 0.0 and not r.is_in_group("hittable") \
		and r._hitbox.collision_mask == 0, [ray_on.get("collider"), ray_off])
	# The host's two switches: friendly fire, and friendly fire in boss fights.
	var bosses: Array = root.get_tree().get_nodes_in_group("boss")   # (the test scene has one: out of the group for this)
	for b: Node in bosses:
		b.remove_from_group("boss")
	var was_rules: Array = net._rules
	net.state = net.State.JOINED
	var verdicts := []
	for rules: Array in [[true, true], [true, false], [false, true]]:
		net._rules = rules
		verdicts.append(net.friendly_fire_here())
	var boss := Node.new()
	boss.add_to_group("boss")
	root.add_child(boss)
	for rules: Array in [[true, true], [true, false]]:
		net._rules = rules
		verdicts.append(net.friendly_fire_here())
	boss.free()
	net.state = net.State.OFFLINE
	net._rules = was_rules
	for b: Node in bosses:
		b.add_to_group("boss")
	_check("net: the host's switches: friendly fire on/off, and on/off in boss fights", verdicts == [true, true, false, true, false], verdicts)
	# A friend's move plays on their body (a sword cut), and is counted as shown.
	net.remotes[2] = r
	var shown_before: int = net.events_shown
	net._show_event(2, "swing", [1, 1.0])
	net.remotes.erase(2)
	_check("net: a friend's sword cut plays on their body", r._act == "swing" and r._swing_step == 1 and net.events_shown == shown_before + 1)
	# Step C: the host's game runs the enemies; friends see copies. A snapshot reads back the same.
	var lab_mode: int = root.get_node("Lab").scene_mode
	var real = load("res://scripts/enemies/foes/rusher.gd").new()
	real.respawns = false
	real.position = Vector3(500, 300, 500)
	root.add_child(real)
	real.set_physics_process(false)
	real.net_id = 77
	real.health.health = real.health.max_health * 0.5
	var snap_bytes: PackedByteArray = N.pack_foes(lab_mode, [real])
	var snap: Dictionary = N.unpack_foes(snap_bytes)
	var f0: Array = snap.foes[0] if snap.has("foes") and not (snap.foes as Array).is_empty() else []
	_check("net: the host's enemies read back the same on a friend's side (who, what, where, how hurt); junk is refused",
		not f0.is_empty() and int(snap.mode) == lab_mode and int(f0[0]) == 77 and Foes.def(int(f0[1])).id == &"rusher" \
		and (f0[2] as Vector3).distance_to(real.position) < 0.01 and absf(float(f0[5]) - 0.5) < 0.01 \
		and N.unpack_foes(snap_bytes.slice(0, snap_bytes.size() - 3)).is_empty(), f0)
	# A friend gets a copy that doesn't think or move by itself; your hit shows on it at once; it goes with the host's.
	net.state = net.State.JOINED
	net._clear_foes()   # (an earlier hosting check numbered real enemies: one may be 77 already)
	net._take_foes(snap_bytes)
	var copy = net.foes.get(77)
	var copy_ok: bool = copy != null and is_instance_valid(copy) and copy.puppet and not copy.respawns and copy.kind == "rusher"
	var stood := Vector3.ZERO
	var hit_shown := false
	if copy_ok:
		stood = copy.global_position
		copy._physics_process(0.5)
		var before: float = copy.health.health
		net.state = net.State.OFFLINE   # (the hit would go to the host: no host here)
		copy.take_hit(5.0, copy.global_position + Vector3.UP)
		hit_shown = copy.health.health < before
		copy.net_apply(true, 0.0, 0.0)
		net.state = net.State.JOINED
	var died_shown: bool = copy_ok and copy.health.is_dead
	net._take_foes(N.pack_foes(lab_mode, []))
	var gone: bool = net.foes.is_empty() and (not is_instance_valid(copy) or copy.is_queued_for_deletion())
	net.state = net.State.OFFLINE
	_check("net: a friend sees a copy of the host's enemy: it stands still on its own, shows your hit, dies when the host's does, goes with it",
		copy_ok and copy.global_position == stood and hit_shown and died_shown and gone, [copy_ok, hit_shown, died_shown, gone])
	real.free()
	# On the host, enemies chase friends through a stand-in at their figure.
	r.global_position = Vector3(600, 300, 600)
	var stand_in = load("res://scripts/net/friend_target.gd").new()
	stand_in.friend = r
	r.add_child(stand_in)
	var P = load("res://scripts/player/players.gd")
	var count_with: int = P.targets().size()
	var listed: bool = P.targets().has(stand_in) and P.nearest_target(Vector3(600, 300, 603)) == stand_in and stand_in.collision_layer == 4
	stand_in.free()
	_check("net: on the host, enemies find a friend (their stand-in is a target, the nearest one there); it goes with them",
		listed and P.targets().size() == count_with - 1)
	r.queue_free()


func _save_file_checks() -> void:
	var p := "user://_smoke_safe.json"
	for f in [p, p + ".tmp"]:
		DirAccess.remove_absolute(f)
	SafeFile.write_text(p, "{\"a\": 1}")
	var wrote: bool = SafeFile.write_text(p, "{\"a\": 2}")
	var back: Variant = SafeFile.read_json(p)
	_check("saves: a save replaces the old file whole, no temp file left", wrote and back is Dictionary and int(back["a"]) == 2 and not FileAccess.file_exists(p + ".tmp"), back)
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string("{\"a\": 2, cut off mid-wri")
	f.close()
	var t0 := int(Time.get_unix_time_from_system())
	var broken: Variant = SafeFile.read_json(p)
	var kept: Array = Array(DirAccess.get_files_at("user://")).filter(func(n: String) -> bool: return n.begins_with("_smoke_safe.json.broken-") and int(n.get_slice("-", 1)) >= t0)
	_check("saves: a file that won't read comes back empty but is kept aside, not written over", broken == null and kept.size() == 1, kept)
	for n: String in DirAccess.get_files_at("user://"):
		if n.begins_with("_smoke_safe.json"):
			DirAccess.remove_absolute("user://" + n)


func _net_npc_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "play_mode", 7)
	await _frames(12)
	var net = root.get_node("Net")
	var player = get_first_node_in_group("player")
	var c = current_scene.find_child("Consultant", true, false)
	var park = current_scene.find_child("LeprechaunPark", true, false)
	if c == null or park == null or player == null:
		_check("online NPCs: VERTIGO has the consultant and the park", false)
		return
	player.invulnerable = true
	# Online a menu or a talk can't stop the shared world: only your player waits.
	net.state = net.State.HOSTING
	net.set_paused(true)
	await _frames(2)
	var held: bool = not paused and player.process_mode == Node.PROCESS_MODE_DISABLED and net.is_paused()
	net.set_paused(false)
	await _frames(2)
	var free_again: bool = player.process_mode == Node.PROCESS_MODE_INHERIT and not net.is_paused()
	net.state = net.State.OFFLINE
	net.set_paused(true)
	var offline_pauses: bool = paused
	net.set_paused(false)
	_check("online: a menu or talk holds only your player (the world goes on); offline it still pauses the game",
		held and free_again and offline_pauses and not paused, [held, free_again, offline_pauses])
	# The consultant: the host's state shows on a friend's copy; a friend's hit shows there and goes to the host.
	c.barks = false
	c.reads_attacks = false
	c.mind.from_dict({"title": 3})
	c._show_title(false)
	c.start_act("phone")
	var host_state: Array = c.net_state()
	c.mind.from_dict({})
	c._stop_act()
	net.state = net.State.JOINED
	await _frames(2)
	c.net_apply(host_state)
	await _frames(2)
	var shows: bool = c.idle.act == "phone" and c.mind.title_i == 3 and c._banana.visible and c._sign.text == c.mind.title().to_upper()
	var hits_before: int = c.mind.hits
	var jolt_before: Vector3 = c._jolt_v
	c.hit("punch", c.global_position + Vector3(0, 1, -1))
	var hit_local: bool = c._jolt_v != jolt_before and c.mind.hits == hits_before and c._streak == 0
	net.state = net.State.OFFLINE
	await _frames(2)
	var own_again: bool = c.idle.act == "" and not c._was_copy
	_check("online NPCs: a friend's consultant does what the host's does (act, title); your hit moves him at once and is the host's to count",
		shows and hit_local and own_again, [shows, hit_local, own_again])
	c._grow_tie()
	# The park: a friend's leprechauns stand, pose and hide where the host's are; the count and splatters are the host's.
	var lep = park.leps[0]
	net.state = net.State.JOINED
	await _frames(2)
	var spot: Vector3 = lep.global_position + Vector3(1.5, 0, 0)
	park.net_place(0, [0.0, spot, 1.0, 0.0, 0.0, 2.0, 0.0, 0.2, 3.0])
	var placed: bool = lep.global_position.distance_to(spot) < 0.01 and lep.look.pose == "sit" and lep.visible and lep.is_in_group("hittable")
	park.net_place(0, [0.0, spot, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	var gone: bool = not lep.visible and not lep.is_in_group("hittable") and lep._col.disabled
	var count_was: int = park.caught_count
	park.net_take_state(count_was + 7, [[0.0, 1.0, 120.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0]])
	var state_ok: bool = park.caught_count == count_was + 7 and park.splatters.splats.size() == 1
	net.state = net.State.OFFLINE
	await _frames(2)
	_check("online NPCs: a friend's leprechauns are where the host's are (pose, hidden when popped); the host's count and splatters show; offline your own come back",
		placed and gone and state_ok and park.caught_count == count_was and lep.visible, [placed, gone, state_ok, park.caught_count])
	# On the host the leprechauns go after a friend too: enough on their legs and they're caught.
	var r = load("res://scripts/net/remote_player.gd").new()
	r.setup("Friend", 2)
	current_scene.add_child(r)
	var t = load("res://scripts/net/friend_target.gd").new()
	t.friend = r
	r.add_child(t)
	r.global_position = park.CENTER + Vector3(4, 0.1, 4)
	player.global_position = park.CENTER + Vector3(-30, 0.1, -30)   # (far: the friend is the nearest)
	net.state = net.State.HOSTING
	var picked: bool = park.target_for(r.global_position + Vector3(1, 0, 0)) == t
	var pile_was: int = park.pile_size
	park.pile_size = 4   # (an earlier check may have left it anywhere)
	var caught_before: int = park.caught_count
	for i in park.pile_size:
		park.try_grab(park.leps[i + 1], t)
	var on_legs: int = (park.friend_grabs.get(t, []) as Array).size()
	await _frames(3)
	var caught_ok: bool = park.caught_count == caught_before + 1 and (park.friend_grabs.get(t, []) as Array).is_empty() \
		and park.grabbers.is_empty() and park.target_for(r.global_position) != t
	net.state = net.State.OFFLINE
	r.queue_free()
	await _frames(2)
	_check("online NPCs: on the host the leprechauns go after the nearest friend, grab their legs, and enough of them catch the friend",
		picked and on_legs == park.pile_size and caught_ok, [picked, on_legs, park.caught_count - caught_before])
	park.pile_size = pile_was


func _consultant_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "play_mode", 7)
	await _frames(12)
	var c = current_scene.find_child("Consultant", true, false)
	var talk = root.get_node("Talk")
	var player = get_first_node_in_group("player")
	_check("consultant: in VERTIGO by the spawn, talkable, a quiet zone over the spawn", c != null and c.is_in_group("interactables") \
		and c.global_position.distance_to(Vector3(0, 0, 82)) < c.quiet_radius and c.dialogue != null)
	if c == null:
		return
	player.invulnerable = true
	c.barks = false
	c.reads_attacks = false
	c.mind.from_dict({})
	c._show_title(false)
	_check("consultant: starts as Real Estate Consultant (sign + tag)", c._sign.text == "REAL ESTATE CONSULTANT" and c._tag.text == "Real Estate Consultant", c._sign.text)
	var tr0: float = c.text_range
	var near_only: bool = c.text_range == 10.0 and c._tag.visibility_range_end == 10.0 and c._bark.visibility_range_end == 10.0
	c.text_range = 25.0   # (the Lab knob, live)
	var follows: bool = c._tag.visibility_range_end == 25.0 and c._bark.visibility_range_end == 25.0
	c.text_range = tr0
	_check("consultant: what he says and his tag show only up close (10 m), the Lab knob moves both", near_only and follows,
		[c._tag.visibility_range_end, c._bark.visibility_range_end, follows])
	# First talk: the macho intro, then the menu (no "about yourself" while you're strangers).
	c.interact(player)
	var intro: String = await _hear(talk)
	var menu: Array = talk.answers()
	_check("consultant: first talk = the intro, then the menu (pauses the game)", talk.is_open and paused and intro.contains("ten-dollar square") \
		and menu.has("What's your name?") and menu.has("Tell him what he really is") and not menu.has("Tell me about yourself."), [intro.left(60), menu])
	# Phase 1: three good pushes break the first title (the speaker's name changes with it).
	for step: Array in [["Tell him", "not a Real Estate"], ["REAL?", ""], ["Tell him", "And Estate"], ["Tell him", "Name one"], ["Exactly", ""]]:
		await _say(talk, step[0])
		if step[1] != "":
			await _say(talk, step[1])
	var flipped: String = await _hear(talk)
	_check("consultant: three good pushes = Fake Hut Beginner (sign, tag, speaker, muscles deflate)", c.mind.title_i == 1 and c._sign.text == "FAKE HUT BEGINNER" \
		and talk.line != null and talk.line.character == "Fake Hut Beginner" and c._muscles[0].scale.x < 1.0, [c.mind.title_i, c.mind.doubt, c._sign.text, flipped.left(80)])
	# His name: never.
	for i in 3:
		await _say(talk, "your name")
	var dodge: String = await _hear(talk)
	_check("consultant: dodges his name, differently each time", c.mind.dodges == 3 and dodge.contains("Nice try"), [c.mind.dodges, dodge.left(80)])
	await _say(talk, "See you around")
	await _hear(talk)
	_check("consultant: goodbye ends the talk properly (unpaused, saved)", not talk.is_open and not paused and not c.mind.walked_off \
		and Progress.npc("consultant").get("title") == 1, Progress.npc("consultant"))
	# Walking off mid-talk is remembered, and he brings it up.
	c.interact(player)
	await _talk_to_answers(talk)
	talk.stop(true)
	await process_frame
	var off: bool = c.mind.walked_off
	c.interact(player)
	var back: String = await _hear(talk)
	_check("consultant: walk off mid-talk = he brings it up next time", off and (back.contains("walked off") or back.contains("left in the middle") or back.contains("walking out")), back.left(80))
	talk.stop(true)
	await process_frame
	# Phase 2: a title needs small talk first.
	c.mind.from_dict({"title": 2, "rapport": 12, "talks": 5})
	c._show_title(false)
	c.interact(player)
	await _say(talk, "Tell him")
	var early: String = await _hear(talk)
	var early_ok: bool = c.mind.title_i == 2 and c.mind.phase() == 2 and early.contains("warmed up") or early.contains("Small talk")
	await _say(talk, "property")
	await _say(talk, "Pass")
	await _say(talk, "Tell him")
	await _say(talk, "Where?")
	await _say(talk, "Pretend Garage Intern")
	await _hear(talk)
	_check("consultant: getting to know him: chat first, then one good push (Pretend Garage Intern)", early_ok and c.mind.title_i == 3 and menu.size() > 0 \
		and talk.answers().has("Tell me about yourself."), [early.left(60), c.mind.title_i, talk.answers()])
	talk.stop(true)
	await process_frame
	# Phase 3: one line gives a title; or he names himself when you arrive.
	c.mind.from_dict({"title": 10, "rapport": 40, "talks": 30})
	c.self_title_chance = 0.0
	c.interact(player)
	await _say(talk, "You know what you are")
	await _say(talk, "Cardboard-Box Guessologist")
	var quick: String = await _hear(talk)
	var quick_ok: bool = c.mind.title_i == 11 and quick.contains("Guessologist")
	talk.stop(true)
	await process_frame
	c.self_title_chance = 1.0
	c.interact(player)
	var self_named: String = await _hear(talk)
	_check("consultant: known: one line = a new title, or he names himself on arrival", quick_ok and c.mind.title_i == 12 and self_named.contains("Porta-Potty"), [quick.left(60), c.mind.title_i, self_named.left(90)])
	talk.stop(true)
	await process_frame
	c.self_title_chance = 0.4
	# Rock bottom: no more titles to give.
	c.mind.from_dict({"title": 20, "rapport": 60, "talks": 50})
	c._show_title(false)
	c.interact(player)
	await _hear(talk)
	_check("consultant: rock bottom = Fake Nowhere Nonsense Merchant, no title option", c._sign.text == "FAKE NOWHERE NONSENSE MERCHANT" \
		and not talk.answers().any(func(a: String) -> bool: return a.contains("Tell him") or a.contains("what you are")), talk.answers())
	talk.stop(true)
	await process_frame
	# A boss fight since you last spoke: he brings it up.
	Progress.note_fight("BONK", false)
	c.mind.walked_off = false
	c.interact(player)
	var news: String = await _hear(talk)
	_check("consultant: talks about your last boss fight", news.contains("BONK") and Progress.last_fight.is_empty(), news.left(90))
	talk.stop(true)
	await process_frame
	# Every title has listing + flip lines that parse; the ladder is 21 long with 21 homes.
	var cm = c.mind
	_check("consultant: 20 titles + his real one, a home for each", cm.TITLES.size() == 21 and cm.HOMES.size() == 21 and cm.LAST == 20)
	# Barks when you walk by; flinches when you aim at him (he ducks, says something).
	c.mind.from_dict({})
	c._show_title(false)
	c.barks = true
	c._bark_cd = 0.0
	_put(player, c.global_position + Vector3(-5, 0.05, 0))
	await _frames(20)
	var barked: bool = c._bark.visible and c._bark.text != ""
	c._hide_bark()
	c.reads_attacks = true
	c.read_time = 0.05
	player.gun.switch_to(0)
	await _frames(30)
	var f0: int = c.mind.flinches
	_aim_at(player, c.interact_point())
	await _frames(40)   # longer than a held aim
	var looked: bool = c.mind.flinches == f0   # just looking at him (to talk) doesn't scare him
	for i in 30:
		if i % 10 == 0:
			player.gun.fired.emit()   # a shot right past him
		await physics_frame
		if c.mind.flinches > f0:
			break
	await _frames(6)
	_check("consultant: barks as you pass; a look doesn't scare him, a shot past him does (ducks + a line)", barked and looked and c.mind.flinches > f0 and c._flinch_t > 0.0 and c._bark.visible, [barked, c.mind.flinches, c._bark.text])
	c.barks = false
	# Getting hit: a real shot and a real punch land on him (no damage), every weapon its
	# own reaction + line, a shotgun blast is one reaction, he escalates, then brings it up.
	c.reads_attacks = false
	c.mind.from_dict({})
	c._hide_bark()
	c._flinch_t = 0.0
	await _frames(30)
	_put(player, c.global_position + c.global_basis.z * -4.0 + Vector3(0, 0.05, 0))
	await _frames(4)
	_aim_at(player, c.global_position + Vector3.UP * 1.3)
	await _frames(2)
	player.gun.shoot()
	await _frames(3)
	var shot_line: String = c._bark.text
	var shot_ok: bool = c.mind.hits == 1 and c._bark.visible and c._jolt_v.length() + c._jolt.length() > 0.01
	_put(player, c.global_position + c.global_basis.z * -1.6 + Vector3(0, 0.05, 0))
	await _frames(4)
	_aim_at(player, c.global_position + Vector3.UP * 1.3)
	await _frames(2)
	player.melee.punch()
	for i in 30:
		await physics_frame
		if c.mind.hits > 1:
			break
	_check("consultant: a real rifle shot and a real punch land on him (a line, a jolt, no damage)", shot_ok and c.mind.hits == 2, [c.mind.hits, shot_line])
	var heard := {}
	var lines := {}
	for kind: String in ["bullet", "shotgun", "rail", "punch", "hook", "sword", "slam"]:
		var l = await root.get_node("DialogueManager").get_next_dialogue_line(c.dialogue, "hit_" + kind, [{"him": c.mind}])
		lines[kind] = l != null and l.text != ""
	c._streak = 0
	c._streak_t = 0.0
	c._tier = 0
	c._line_t = 99.0
	var h0: int = c.mind.hits
	c.hit("rail", c.global_position)
	var spun: bool = c._spin > 6.0
	c.hit("rail", c.global_position)   # the same frame (a pellet of the same blast): one reaction
	var one: bool = c.mind.hits == h0 + 1
	await physics_frame
	c.hit("slam", c.global_position)
	var hopped: bool = c._hop_v > 0.0
	await physics_frame
	c.hit("sword", c.global_position)
	var tie: bool = c._tie.scale.y < 0.9
	for i in c.meltdown_at:
		await physics_frame
		c.hit("bullet", c.global_position + Vector3.LEFT)
	await _frames(3)
	var melt: bool = c._tier == 2 and c._bark.visible
	_check("consultant: each weapon its own lines + move (rail spins, slam hops, sword shortens the tie), one blast = one hit, keeps going = meltdown",
		not lines.values().has(false) and spun and one and hopped and tie and melt, [lines, spun, one, hopped, tie, c._tier, c._bark.text])
	c.mind.talks = 3   # (not the first-meeting intro)
	c.interact(player)
	var hurt_line: String = await _hear(talk)
	_check("consultant: next talk he brings up the hits (then forgives you)", (hurt_line.to_lower().contains("hit") or hurt_line.contains("shot")) and c.mind.hurt == 0 and not hurt_line.contains("handsome") and talk.answers().has("See you around."), [hurt_line.left(120), c.mind.hurt])
	talk.stop(true)
	await process_frame
	_check("consultant: ...and the tie's back after the talk", c._tie.scale.y == 1.0)
	# Idle: nobody's talking to him, so he gets up to things; each has its pose and prop.
	c.mind.from_dict({})
	c.mind.talks = 3
	c._streak = 0
	c._streak_t = 0.0
	c._flinch_t = 0.0
	c.reads_attacks = false
	_put(player, c.global_position + c.global_basis.z * -16.0 + Vector3(0, 0.05, 0))   # in sight, not close
	c._idle_cd = 0.0
	await _frames(3)
	var started: bool = c.idle.act != ""
	var looks := {}
	for a: String in ["mirror", "pushups", "phone", "boxing", "nap"]:
		c.start_act(a)
		c.idle.t = 1.25
		await _frames(25)
		match a:
			"mirror":
				looks[a] = c._mirror.visible and c._muscles[1].rotation.z > 0.8
			"pushups":
				looks[a] = c._body.position.y < -0.4
			"phone":
				looks[a] = c._banana.visible and c._muscles[1].rotation.x > 1.5
			"boxing":
				looks[a] = not c._mirror.visible and not c._banana.visible
			"nap":
				looks[a] = c._zzz.visible and c._head.rotation.x < -0.3
	c.start_act("mirror")   # (not the nap: walking up never catches a nap)
	c._hide_bark()
	_put(player, c.global_position + c.global_basis.z * -7.0 + Vector3(0, 0.05, 0))   # close enough to read him (text_range), not caught yet (catch_range): you can watch
	c._mutter_t = 0.0
	await _frames(6)
	var muttered: bool = c._bark.visible and c.idle.act != ""   # (still at it: not caught)
	_put(player, c.global_position + c.global_basis.z * -16.0 + Vector3(0, 0.05, 0))
	_check("consultant: alone, he gets up to things (mirror, push-ups behind the desk, banana phone, boxing, nap) and mutters; you can watch from 7 m without catching him", started and not looks.values().has(false) and muttered, [started, looks, c._bark.text])
	c.start_act("boxing")
	c.idle.t = c.idle.length - 3.6
	await _frames(10)
	var ow: bool = c.idle.pulled_muscle() and c._bark.visible and c._muscles[1].rotation.z > 0.4
	c.start_act("nap")
	_put(player, c.global_position + c.global_basis.z * -4.0 + Vector3(0, 0.05, 0))
	await _frames(20)
	var slept_on: bool = c.idle.act == "nap"
	c._on_threat(0, Vector3.ZERO)
	await _frames(4)
	_check("consultant: boxing ends in a pulled muscle; walking up doesn't wake a nap, a scare does", ow and slept_on and c.idle.act == "" and c._bark.visible and c._flinch_t == 0.0, [ow, slept_on, c.idle.act, c._bark.text])
	_put(player, c.global_position + c.global_basis.z * -16.0 + Vector3(0, 0.05, 0))
	await _frames(3)
	c.start_act("mirror")
	await _frames(3)
	_put(player, c.global_position + c.global_basis.z * -4.0 + Vector3(0, 0.05, 0))
	await _frames(6)
	var caught: bool = c.idle.act == "" and c._caught == "mirror" and c._bark.visible
	c.interact(player)
	var excuse: String = await _hear(talk)
	_check("consultant: walk up on him = caught (an excuse), and he explains himself when you talk", caught and excuse.contains("mirror") and c.mind.caught == "" and talk.answers().has("See you around."), [caught, excuse.left(120)])
	talk.stop(false)
	await process_frame
	c.idle_acts = false
	_put(player, c.global_position + c.global_basis.z * -16.0 + Vector3(0, 0.05, 0))
	c._idle_cd = 0.0
	await _frames(5)
	_check("consultant: Lab switch off = he just stands there", c.idle.act == "")
	c.idle_acts = true
	Progress.npcs.erase("consultant")
	lab.set_value("Lab", "play_mode", null)
	await _frames(8)


# Boss 9 SHRIKE (the hunter): what it sees (light, cone, walls, muzzle flash), noticing you
# bit by bit, losing you and guessing where you went, hearing, UNSEEN / head / open hits,
# wasting a flask, the sword counter, every attack ends, a real drink, the crane, phases
# (lights out, echoes).
func _shrike_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "boss_arenas", null)
	lab.set_value("Lab", "play_mode", 11)
	await _frames(5)
	var bosses = get_nodes_in_group("boss")
	var boss = bosses[0] if bosses.size() == 1 else null
	var arena = current_scene.get_node_or_null("Stacks")
	_check("shrike mode: only SHRIKE, in THE STACKS, floodlights on", boss != null and boss.boss_name == "SHRIKE" and arena != null and arena.power,
		[bosses.size(), arena])
	if boss == null or arena == null:
		return
	var run_node = get_first_node_in_group("run")
	run_node.enabled = false
	run_node.state = run_node.State.SANDBOX
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var top_up := func() -> void: boss.health.health = boss.health.max_health
	boss.active = false
	boss.force_attack(&"idle")
	boss.process_mode = Node.PROCESS_MODE_DISABLED   # senses driven by hand below
	boss.global_position = Vector3(0, 0, 30)
	boss.rotation.y = 0.0   # facing -z, down the yard
	await _frames(2)

	# Find spots in front of it in plain sight: one lit, one dark (beyond its dark range),
	# and one lit spot behind a container.
	var eye: Vector3 = boss.global_position + Vector3.UP * boss.EYE
	var space: PhysicsDirectSpaceState3D = boss.get_world_3d().direct_space_state
	var lit_at = null
	var dark_at = null
	var hid_at = null
	for x in range(-36, 37, 3):
		for z in range(-36, 27, 3):
			var p := Vector3(x, 0.05, z)
			var d := p.distance_to(boss.global_position)
			if arena.blocked(p, 0.8) or arena.top_at(p) > 0.1 or d < boss.sight_dark + 3.0 or d > boss.sight_lit - 5.0:
				continue
			if rad_to_deg((-boss.global_basis.z).angle_to(Vector3(p.x, 0, p.z - 30).normalized())) > boss.sight_cone - 10.0:
				continue
			var q := PhysicsRayQueryParameters3D.create(eye, p + Vector3.UP * 1.25)
			q.collision_mask = 1
			q.exclude = [boss.get_rid(), player.get_rid()]
			var clear: bool = space.intersect_ray(q).is_empty()
			var lit: bool = arena.is_lit(p + Vector3.UP * 1.25)
			if clear and lit and lit_at == null:
				lit_at = p
			elif clear and not lit and dark_at == null:
				dark_at = p
			elif not clear and lit and hid_at == null and d < 30.0:
				hid_at = p
	if lit_at == null or dark_at == null or hid_at == null:
		_check("shrike sight: INVALID (no lit / dark / hidden spot found in its view)", false, [lit_at, dark_at, hid_at])
		return
	var sees := func(at: Vector3) -> bool:
		_put(player, at)
		await _frames(1)
		return boss._can_see(player)
	boss._flash_t = 0.0
	var s_lit: bool = await sees.call(lit_at)
	var s_dark: bool = await sees.call(dark_at)
	boss._flash_t = 0.3   # your muzzle flash lights you up
	var s_flash: bool = await sees.call(dark_at)
	boss._flash_t = 0.0
	var s_hid: bool = await sees.call(hid_at)
	boss.rotation.y = PI   # looking away
	var s_back: bool = await sees.call(lit_at)
	boss.rotation.y = 0.0
	_check("shrike sight: sees you lit from far, not in the dark (unless you fire), not behind a container, not behind it",
		s_lit and not s_dark and s_flash and not s_hid and not s_back, [s_lit, s_dark, s_flash, s_hid, s_back, lit_at, dark_at, hid_at])

	# Noticing builds up ("?" fills), then "!": spotted. Out of sight long enough: it loses
	# you and guesses a bit along the way you were going; the ghost marks the guess.
	boss.active = true
	boss.aware = &"search"
	boss.noticing = 0.0
	_put(player, lit_at)
	await _frames(1)
	for i in 4:
		boss._senses(0.05)
	var early: bool = boss.aware == &"search" and boss.noticing > 0.05 and boss._mark.text == "?"
	for i in 60:
		boss._senses(0.05)
	var spotted: bool = boss.aware == &"spotted" and boss.spotted_count == 1 and boss._mark.text == "!"
	_put(player, hid_at)
	player.velocity = Vector3(6, 0, 0)
	var at_hide: Vector3 = player.global_position
	for i in int((boss.forget_time + 0.3) / 0.05):
		boss._senses(0.05)
		player.velocity = Vector3(6, 0, 0)
	var guess: Vector3 = boss.last_known - at_hide
	_check("shrike notice: '?' builds up, then '!' spotted; out of sight it loses you and searches ahead of where you went (ghost shows it)",
		early and spotted and boss.aware == &"search" and boss.lost_count == 1 and guess.x > 1.0 and boss._ghost.visible,
		[early, spotted, boss.aware, boss.lost_count, guess])

	# Hearing: a shot inside its hearing range points it at you (roughly); outside, nothing.
	var d_dark: float = boss.global_position.distance_to(dark_at)
	_put(player, dark_at)
	boss.last_known = Vector3(0, 0, 30)
	var h0: int = boss.heard
	boss.hear_shot = d_dark - 3.0
	player.gun.fired.emit()
	var deaf: bool = boss.heard == h0
	boss.hear_shot = d_dark + 3.0
	player.gun.fired.emit()
	_check("shrike hearing: hears a shot within range and goes to look near it; not from further",
		deaf and boss.heard == h0 + 1 and boss.last_known.distance_to(dark_at) < d_dark * 0.12 * 1.5 + 0.1, [deaf, boss.heard - h0, boss.last_known, dark_at])
	boss.hear_shot = 40.0
	boss._flash_t = 0.0

	# Damage: UNSEEN x2 (and that hit tells it where you are), head x2, open x1.5.
	top_up.call()
	boss.aware = &"search"
	var body: Vector3 = boss.global_position + Vector3.UP * 1.0
	var head: Vector3 = boss.global_position + Vector3.UP * boss.HEAD_Y
	var r1 = boss.take_hit(100.0, body)
	var alerted: bool = boss.aware == &"spotted"
	var r2 = boss.take_hit(100.0, head)
	boss.open = true
	var r3 = boss.take_hit(100.0, body)
	boss.open = false
	var r4 = boss.take_hit(100.0, body)
	top_up.call()
	_check("shrike damage: UNSEEN x2 (it turns on you), head x2, open x1.5, plain x1",
		is_equal_approx(r1.damage, 200.0) and alerted and is_equal_approx(r2.damage, 200.0) and is_equal_approx(r3.damage, 150.0) and is_equal_approx(r4.damage, 100.0),
		[r1.damage, alerted, r2.damage, r3.damage, r4.damage])

	# A hit while it drinks wastes the flask.
	boss.force_attack(&"heal")
	boss._step = 1
	boss.drinking = true
	boss.flasks_left = 3
	boss.take_hit(10.0, body)
	_check("shrike heal: hit it while it drinks and the flask is wasted (it stops drinking)",
		boss.wasted == 1 and boss.flasks_left == 2 and not boss.drinking and boss.state_name() == &"recover", [boss.wasted, boss.flasks_left, boss.drinking, boss.state_name()])
	top_up.call()

	# Live now. Every attack ends; the guns fire; the sword hits; a counter staggers it.
	boss.process_mode = Node.PROCESS_MODE_INHERIT
	boss.dodges = false
	boss.flasks_left = 0
	var place := func(b_at: Vector3, p_at: Vector3) -> void:
		boss.global_position = b_at
		boss.velocity = Vector3.ZERO
		boss.rotation.y = atan2(-(p_at.x - b_at.x), -(p_at.z - b_at.z))
		_put(player, p_at)
		var to: Vector3 = b_at - p_at
		player.rotation.y = atan2(-to.x, -to.z)
		player.head.rotation.x = 0.0
		boss.aware = &"spotted"
		boss._flash_t = 99.0   # it sees you at any range here
		boss._sight_t = 0.0
		boss.dash_left = 0.0
	var ends := {}
	var fired := {}
	var dist := {&"burst": 14.0, &"blast": 5.0, &"rail": 20.0, &"flare": 14.0}
	for a: StringName in dist:
		place.call(Vector3(0, 0, 30), Vector3(0, 0.05, 30 - dist[a]))
		await _frames(2)
		boss.force_attack(a)
		var most := 0
		var ok := false
		for i in 420:
			await physics_frame
			most = maxi(most, get_nodes_in_group("projectiles").size() + get_nodes_in_group("shrike_flares").size())
			if boss.state_name() != a:
				ok = true
				break
		ends[a] = ok
		fired[a] = most
		boss.force_attack(&"idle")
		boss.active = true
		_clear("projectiles")
		_clear("shrike_flares")
	_check("shrike guns: burst, blast, rail and flare each fire and end", ends.values().all(func(v): return v) and fired.values().all(func(v): return v > 0), [ends, fired])

	# Sword: no counter = it cuts you; a punch on the cut = it staggers.
	boss.feint_chance = 0.0
	player.invulnerable = false
	player.health = player.max_health
	place.call(Vector3(0, 0, 30), Vector3(0, 0.05, 28))
	await _frames(2)
	boss.force_attack(&"slash")
	for i in 120:
		await physics_frame
		if boss.state_name() != &"slash":
			break
	var cut: float = player.max_health - player.health
	player.health = player.max_health
	place.call(Vector3(0, 0, 30), Vector3(0, 0.05, 28))
	await _frames(2)
	boss.force_attack(&"slash")
	var staggered := false
	for i in 120:
		player.melee.since_punch = 0.0
		await physics_frame
		if boss.state_name() == &"stunned":
			staggered = true
			break
	player.invulnerable = true
	player.health = player.max_health
	_check("shrike sword: the cut hurts; a punch on the cut staggers it (open)", cut > 0.0 and staggered and boss.parried == 1, [cut, staggered, boss.parried])
	boss.force_attack(&"idle")
	boss.active = true

	# Drop: from a stack top onto you below.
	var top_spot := Vector3(-29.75, 0, 0)
	top_spot.y = arena.top_at(top_spot)
	place.call(top_spot + Vector3.UP * 0.05, Vector3(-24.2, 0.05, 0))
	await _frames(3)
	boss.force_attack(&"drop")
	var dropped := false
	for i in 300:
		await physics_frame
		if boss.state_name() != &"drop":
			dropped = true
			break
	_check("shrike drop: from up high it lands by you and ends (open after)", top_spot.y > 4.0 and dropped and boss.global_position.y < 1.0,
		[top_spot.y, dropped, boss.global_position])

	# A real drink: hurt, it runs off out of your sight and drinks a flask.
	boss.force_attack(&"idle")
	boss.active = true
	place.call(Vector3(0, 0, 30), Vector3(0, 0.05, 16))
	boss.flasks_left = 3
	boss.health.health = boss.health.max_health * 0.7
	boss._heal_from = 1.0
	await _frames(3)
	var drank := false
	var hp_before: float = boss.health.health
	for i in 720:
		await physics_frame
		if boss.drinks >= 1:
			drank = true
			break
	_check("shrike heal: hurt, it runs to cover and drinks (a flask, health back)", drank and boss.flasks_left == 2 and boss.health.health > hp_before,
		[drank, boss.drinks, boss.state_name(), boss.global_position, hp_before, boss.health.health])
	boss.force_attack(&"idle")
	top_up.call()

	# The crane: stacks the west mover on its target, rebuilds the jump links.
	var mover: Dictionary = arena.movers()[0]
	var target: Dictionary = arena.move_target(0)
	var links0: int = arena.jump_links.size()
	var spot: Vector2 = (target["rect"] as Rect2).get_center()   # stand where it sets the container down
	_put(player, Vector3(spot.x, float(target["y"]) + arena.H * int(target["high"]) + 0.05, spot.y))
	player.invulnerable = false
	player.health = player.max_health
	arena.crane_move(0, 1.2)
	await _frames(100)
	var chest := PhysicsPointQueryParameters3D.new()
	chest.position = player.global_position + Vector3.UP * 0.9
	chest.exclude = [player.get_rid()]
	var stuck_in: Array = player.get_world_3d().direct_space_state.intersect_point(chest)   # inside a container = something solid at your chest
	var crushed: bool = player.last_hurt_source == "crane" and player.health < player.max_health and stuck_in.is_empty()
	player.invulnerable = true
	player.health = player.max_health
	_check("stacks crane: anyone standing where it sets a container down is hit and thrown clear (not shoved inside the box below)", crushed, [player.last_hurt_source, stuck_in.size(), player.global_position])
	_check("stacks crane: the container ends up on top of its target", arena.moved == 1 and is_equal_approx(float(mover["y"]), float(target["y"]) + arena.H * int(target["high"])) \
		and arena.jump_links.size() > 0, [arena.moved, mover["y"], links0, arena.jump_links.size()])

	# Phases: lights out (the yard goes dark but for lamps), then echoes and the next crane move.
	boss.active = true
	boss.force_attack(&"recover")
	var lit_before: bool = arena.is_lit(lit_at + Vector3.UP * 1.25)
	boss.aware = &"spotted"   # (an UNSEEN hit would do double and skip a phase)
	boss.take_hit(boss.health.max_health * 0.45, body)
	await _frames(2)
	var dark_now: bool = not arena.is_lit(lit_at + Vector3.UP * 1.25)
	_check("shrike phase 2: LIGHTS OUT, the floodlit spots go dark, the alarm is on", boss.phase == 2 and not arena.power and lit_before and dark_now,
		[boss.phase, arena.power, lit_before, dark_now])
	boss._trail.clear()
	for i in 400:   # 40 s of your path to replay
		boss._trail.append(Vector3(-20 + i * 0.1, 0.05, 30))
	boss.aware = &"spotted"
	boss.take_hit(boss.health.max_health * 0.3, body)
	var echo = null
	var got_echo := false
	for i in 150:
		await physics_frame
		var es := get_nodes_in_group("shrike_echoes")
		if not es.is_empty():
			echo = es[0]
			got_echo = true
			break
	var broke := false
	if echo != null:
		echo.take_hit(1.0, echo.global_position + Vector3.UP)
		await _frames(2)
		broke = not is_instance_valid(echo) or echo.is_queued_for_deletion() or echo.dead
	_check("shrike phase 3: ECHOES of your path appear (one hit breaks one), the crane moves the next container",
		boss.phase == 3 and got_echo and broke and (arena._busy or arena.moved == 2), [boss.phase, got_echo, broke, arena._busy, arena.moved])
	boss.active = false
	boss.force_attack(&"idle")
	_clear("shrike_echoes")
	_clear("projectiles")
	_clear("shrike_flares")
	lab.set_value("Lab", "play_mode", null)
	await _frames(5)


## A bare enemy for the explosive checks: a capsule that adds up what hits it.
class BlastDummy extends Node3D:
	var taken := 0.0
	var hits := 0
	func _ready() -> void:
		add_to_group("enemies")
	func get_hit_capsule() -> Array:
		return [global_position + Vector3.UP * 0.5, global_position + Vector3.UP * 1.5, 0.5]
	func take_hit(amount: float, _at: Vector3):
		taken += amount
		hits += 1
		var r = load("res://scripts/combat/hit_result.gd").new()
		r.damage = amount
		return r


func _blast_dummy(pos: Vector3) -> Node3D:
	var d := BlastDummy.new()
	root.add_child(d)
	d.global_position = pos
	return d


func _new_grenade(belt, pos: Vector3, vel: Vector3, grav := 0.0) -> Node3D:
	var g = load("res://scripts/combat/grenade.gd").new()
	g.owner_thrower = belt
	g.velocity = vel
	g.gravity = grav
	g.fuse = belt.fuse
	root.add_child(g)
	g.global_position = pos
	return g


func _explosive_checks(player) -> void:
	var belt = player.items.get_item(&"explosive")
	var blasts := []
	var on_blast := func(at: Vector3, hits: int) -> void: blasts.append([at, hits])
	belt.blasted.connect(on_blast)
	_check("explosives: on the throwables belt, selected (HUD and D-pad see it)", player.items.belt(&"throw").size() == 1 and player.items.belt(&"throw")[0] == belt and player.items.current(&"throw") == belt and belt.charges == float(belt.charges_max), [player.items.belt(&"throw").size(), belt.charges])
	# A thrown one goes off on the first body it touches, full damage at the centre.
	_put(player, Vector3(-30, 0.05, 30))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	var dummy := _blast_dummy(Vector3(-30, 0.05, 22))
	await _frames(3)
	var g = belt.throw()
	var flew := 0
	while is_instance_valid(g) and flew < 60:
		await physics_frame
		flew += 1
	await _hitstop_over()
	_check("explosives: thrown, it goes off on touching an enemy (full damage, no dud)", blasts.size() == 1 and dummy.hits == 1 and dummy.taken > belt.damage * 0.85 and flew < 30, [blasts.size(), dummy.taken, flew])
	_check("explosives: a throw spends a charge", belt.charges < float(belt.charges_max) and belt.charges >= float(belt.charges_max) - 1.0, belt.charges)
	# Falloff: 2.5 m from the body's surface = halfway down to the edge share; past the radius = nothing.
	dummy.taken = 0.0
	dummy.hits = 0
	_put(player, Vector3(-30, 0.05, 40))   # out of push range
	belt.blast(Vector3(-30, 1.0, 22) + Vector3(0, 0, 0.5 + 2.5), 1.0, false)
	var want: float = belt.damage * lerpf(1.0, belt.edge_damage, 0.5)
	_check("explosives: damage falls off with distance", absf(dummy.taken - want) < 1.0, [dummy.taken, want])
	dummy.taken = 0.0
	belt.blast(Vector3(-30, 1.0, 22) + Vector3(0, 0, 0.5 + belt.blast_radius + 0.3), 1.0, false)
	_check("explosives: nothing past the blast radius", dummy.taken == 0.0, dummy.taken)
	# The 3-2-1 countdown: the blast can't hurt anything yet.
	var run = get_first_node_in_group("run")
	var was = run.state
	run.state = run.State.WARMUP
	belt.blast(Vector3(-30, 1.0, 22), 1.0, false)
	run.state = was
	await _hitstop_over()
	_check("explosives: no damage during the countdown", dummy.taken == 0.0, dummy.taken)
	# No duds: touching nothing, it still goes off when the fuse runs out (not before).
	blasts.clear()
	var hang = _new_grenade(belt, Vector3(-30, 60, 30), Vector3.ZERO)
	await _frames(int(belt.fuse * 60.0) - 8)
	var early := blasts.size()
	await _frames(14)
	_check("explosives: touching nothing, it goes off at the fuse (not before)", early == 0 and blasts.size() == 1 and not is_instance_valid(hang), [early, blasts.size()])
	# Shoot it: it goes off where it hangs, bigger.
	_put(player, Vector3(-30, 0.05, 30))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	player.gun.switch_to(0)
	await _frames(40)
	blasts.clear()
	var eye: Vector3 = player.camera.global_position
	var target = _new_grenade(belt, eye + Vector3(0, 0, -6), Vector3.ZERO)
	var power := [-1.0]   # (a lambda gets a copy of a plain float)
	target.exploded.connect(func(_at: Vector3, _h: int) -> void: power[0] = target.power)
	await _frames(2)
	player.gun.shoot()
	await _frames(1)
	_check("explosives: shot in the air, it goes off there, bigger", blasts.size() == 1 and power[0] == belt.shot_power and (blasts[0][0] as Vector3).distance_to(eye + Vector3(0, 0, -6)) < 0.3, [blasts.size(), power[0]])
	await _hitstop_over()
	# Punch it: it flies where you look, faster, stronger.
	var ball = _new_grenade(belt, eye + Vector3(0.3, 0, -1.6), Vector3(0, 0, 3))
	await _frames(int(player.melee.cooldown * 60.0) + 2)   # the punch cools down from nothing here
	ball.global_position = eye + Vector3(0.3, 0, -1.6)
	player.melee.punch()
	await _frames(2)
	_check("explosives: a punch bats it where you look, faster and stronger", is_instance_valid(ball) and ball.batted and ball.velocity.normalized().dot(Vector3.FORWARD) > 0.95 and absf(ball.velocity.length() - belt.bat_speed) < 1.0 and ball.power == belt.bat_power, [ball.batted if is_instance_valid(ball) else "gone", ball.velocity if is_instance_valid(ball) else null])
	if is_instance_valid(ball):
		ball.queue_free()
	# Blast-jump: one at your feet throws you up, and doesn't hurt you.
	_put(player, Vector3(-30, 0.05, 30))
	await _frames(10)
	await _hitstop_over()   # (the punch above froze time for a moment: the rise would be measured slowed)
	var jump_h: float = player.jump_velocity * player.jump_velocity / (2.0 * player.gravity)
	var hp: float = player.health
	var y0: float = player.global_position.y
	belt.blast(player.global_position + Vector3(0, 0.1, 0), 1.0, false)
	var top := y0
	for i in 60:
		await physics_frame
		top = maxf(top, player.global_position.y)
	_check("explosives: blast-jump off your own feet (free: no damage)", top - y0 > 2.0 * jump_h and player.health == hp, [top - y0, jump_h, player.health])
	# Wall hug: thrown point blank into a wall, it goes off right there (a wall blast-jump).
	var wall := _test_box(Vector3(-30, 2, 29.0), Vector3(6, 4, 0.4))
	_put(player, Vector3(-30, 0.05, 29.6))
	player.rotation.y = 0.0
	await _frames(3)
	blasts.clear()
	belt.charges = float(belt.charges_max)
	var pb = belt.throw()
	_check("explosives: point blank into a wall, it goes off there and pushes you back (never into the floor)", pb == null and blasts.size() == 1 and player.velocity.z > 5.0 and player.velocity.y >= 0.0, [pb, blasts.size(), player.velocity])
	wall.queue_free()
	# The button itself (G / Circle) throws one.
	_put(player, Vector3(-30, 0.05, 30))
	await _frames(25)   # past the throw cooldown
	belt.charges = float(belt.charges_max)
	Input.action_press("throw")
	await _frames(2)
	Input.action_release("throw")
	_check("explosives: the throw button throws one", belt.charges < float(belt.charges_max), belt.charges)
	await _frames(40)
	await _hitstop_over()
	# Charges run out and come back on their own.
	belt.charges = 0.0
	var spent: bool = not belt.can_use()
	var refill: float = belt.refill_time
	belt.refill_time = 0.25
	await _frames(20)
	_check("explosives: out of charges, then they come back", spent and belt.charges >= 1.0, [spent, belt.charges])
	belt.refill_time = refill
	# The blast wipes enemy shots inside it.
	var shot = load("res://scripts/enemies/projectile.gd").new()
	root.add_child(shot)
	shot.global_position = Vector3(-30, 40, 30)
	belt.blast(Vector3(-30, 41, 30), 1.0, false)
	await _frames(1)
	_check("explosives: the blast wipes enemy shots inside it", not is_instance_valid(shot))
	dummy.queue_free()
	belt.blasted.disconnect(on_blast)
	belt.refill()
	player.respawn()
	await _frames(5)


func _net_fight_checks() -> void:
	var lab = root.get_node("Lab")
	var net = root.get_node("Net")
	var fights = net.fights
	lab.set_value("Lab", "play_mode", 7)
	await _frames(12)
	# A hub start, then BONK's door: the next scene stays BONK (the Lab once put the hub back,
	# the value it first saw, and the game bounced into VERTIGO again).
	var lab_orig: Dictionary = lab._orig[lab.get_instance_id()]
	var orig_was: Variant = lab_orig.get("play_mode")
	lab_orig["play_mode"] = 7
	lab.choose_mode(0)
	await _frames(30)
	var stays: bool = lab.scene_mode == 0 and lab.play_mode == 0 and lab.effective_play_mode() == 0
	lab_orig["play_mode"] = orig_was
	_check("a hub start then BONK's door: the game stays in BONK (no bounce back to the hub)", stays, [lab.scene_mode, lab.play_mode])
	# The door invite, on the host: friends in the same hub are asked; yes = in, no = not; the
	# countdown waits until all have answered; a late answer does nothing.
	var names_was: Dictionary = net.names.duplicate()
	net.state = net.State.HOSTING
	var me: int = net._my_id()
	net.names = {me: "Me", 5: "Pal", 6: "Bud", 7: "Far"}
	net.peer_place = {5: 7, 6: 7, 7: 1}   # Far is in the practice arena: not asked
	fights.reset()
	fights.open(0, "DoorBonk", 7)
	var id: int = int(fights.fight.get("id", 0))
	var reg: Dictionary = fights._reg.get(id, {})
	var asked: bool = id > 0 and (reg.get("invited", []) as Array) == [5, 6] and fights.waiting()
	fights.take(5, ["answer", id, true])
	var still_waits: bool = fights.waiting() and (reg.roster as Array) == [me, 5]
	fights.take(6, ["answer", id, false])
	fights.take(7, ["answer", id, true])   # (never asked)
	var settled: bool = not fights.waiting() and (reg.roster as Array) == [me, 5] and bool(reg.closed)
	fights.take(6, ["answer", id, true])   # too late
	var late_no: bool = (reg.roster as Array) == [me, 5]
	# Nobody answers: the time runs out, the countdown goes on.
	fights.open(0, "DoorBonk", 7)
	var id2: int = int(fights.fight.get("id", 0))
	var old_gone: bool = not fights._reg.has(id) and id2 != id
	fights._reg[id2].until = 0
	fights.tick()
	var timed_out: bool = not fights.waiting() and (fights._reg[id2].roster as Array) == [me]
	# Every boss is shared now (one boss system): SPINDL asks the same friends.
	fights.open(2, "DoorSpindl", 7)
	var id3: int = int(fights.fight.get("id", 0))
	var alone: bool = (fights._reg[id3].invited as Array) == [5, 6] and fights.waiting()
	# The leader's game closes: the fight is gone.
	fights.peer_left(me)
	var cleared: bool = fights._reg.is_empty()
	_check("door invite (host): friends in the hub are asked, yes goes in, no stays, a late or stray answer does nothing; no answer = no; every boss asks (SPINDL too)",
		asked and still_waits and settled and late_no and old_gone and timed_out and alone and cleared,
		[asked, still_waits, settled, late_no, old_gone, timed_out, alone, cleared])
	# A friend's screen: the invite shows, and no answer in time is a no.
	net.state = net.State.JOINED
	fights.reset()
	fights.take(1, ["invite", 9, "Pal", 0, "DoorBonk", 0, 10.0, 5])
	var shown: bool = fights._panel.visible and fights._text.text.contains("Pal") and fights._text.text.contains("BONK")
	fights.invite.until = 0
	fights.tick()
	var hidden: bool = fights.invite.is_empty() and not fights._panel.visible
	net.state = net.State.OFFLINE
	net.names = names_was
	net.peer_place = {}
	fights.reset()
	_check("door invite (friend): it shows who and which boss; no answer in time hides it (= no)", shown and hidden, [shown, hidden])
	# The boss: a friend's copy stands, faces, bleeds and changes colour like the runner's; a hit on the copy doesn't count there.
	var b = get_first_node_in_group("boss")
	if b == null:
		_check("fight together: BONK is here", false)
		return
	b.active = false
	var spot: Vector3 = b.global_position + Vector3(3, 0, 2)
	var hp_was: float = b.health.health
	b.global_position = spot
	b.rotation.y = 1.2
	b.health.health = b.health.max_health * 0.4
	var s: PackedFloat32Array = b.net_state()
	var frame: Array = [0.0, Vector3(s[0], s[1], s[2]), s[3], 0.0]
	for i in range(4, s.size()):
		frame.append(s[i])
	b.global_position = spot + Vector3(9, 0, 9)
	b.rotation.y = 0.0
	b.health.health = b.health.max_health
	b.net_copy = true
	b.net_apply(frame)
	var copied: bool = b.global_position.distance_to(spot) < 0.01 and absf(b.rotation.y - 1.2) < 0.01 \
		and absf(b.health.health - b.health.max_health * 0.4) < 1.0 and s.size() >= b.NET_BASE
	b.take_hit(50.0, b.global_position + Vector3.UP)
	var not_counted: bool = absf(b.health.health - b.health.max_health * 0.4) < 1.0
	b.net_copy = false
	b.health.health = hp_was
	_check("fight together: a friend's BONK is where the runner's is (facing, health, look); their hit on it isn't counted on the copy",
		copied and not_counted, [copied, not_counted])
	# The shockwave hits friends too (their stand-ins); a copied ring hurts nobody.
	var gd := GDScript.new()
	gd.source_code = "extends Node3D\nvar velocity := Vector3.ZERO\nvar hits := 0\nfunc take_hit(_a: float, _d: Vector3, _w := \"\") -> void:\n\thits += 1\n"
	gd.reload()
	var dummy: Node3D = gd.new()
	current_scene.add_child(dummy)
	dummy.global_position = Vector3(40, 0.2, 40)
	var players_s = load("res://scripts/player/players.gd")
	players_s.add_stand_in(dummy)
	var player = get_first_node_in_group("player")
	if player != null:
		player.global_position = Vector3(-40, 1, -40)
	for cosmetic: bool in [true, false]:
		var ring = load("res://scripts/enemies/shock_ring.gd").new()
		ring.cosmetic = cosmetic
		ring.speed = 30.0
		ring.max_radius = 8.0
		current_scene.add_child(ring)
		ring.global_position = Vector3(36, 0, 40)
		await _frames(30)
	var ring_hits: int = dummy.hits
	players_s.remove_stand_in(dummy)
	dummy.queue_free()
	_check("fight together: the boss's shockwave hits a friend standing in it once; a copied ring hits nobody", ring_hits == 1, ring_hits)


## Every boss, online: a copy fed only what goes over the wire (NetLook + net_state) looks
## like the real one, part for part, through all its attacks. No code per boss: a new boss
## is checked the moment it's added to this list.
func _boss_look_checks() -> void:
	var lab = root.get_node("Lab")
	var look_s = load("res://scripts/net/net_look.gd")
	for mode: int in [0, 2, 3, 4, 5, 8, 9, 10, 11]:
		lab.set_value("Lab", "play_mode", mode)
		await _frames(15)
		var b = get_first_node_in_group("boss")
		var player = get_first_node_in_group("player")
		if b == null or player == null:
			_check("online look: boss of mode %d is here" % mode, false)
			continue
		player.invulnerable = true
		b.look = look_s.new(b, false)
		b.look.start()
		var c = load(b.scene_file_path).instantiate()
		c.position = b.position
		b.get_parent().add_child(c)
		c.net_copy = true
		c.collision_layer = 0
		c.collision_mask = 0
		c.look = look_s.new(c, true)
		c.look.start()
		_look_sync(b, c)   # (its things, like GLOOP's first blob, are sent: the copy may not have made them)
		var same_start: bool = b.look.nodes.size() == c.look.nodes.size() and b.look.nodes.size() > 3
		b.active = true
		var made := 0
		var attacks: Array = b.attack_names()
		for a: StringName in attacks:
			if not is_instance_valid(b) or b.health.is_dead:
				break
			b.force_attack(a)
			for i in 45:
				made += _look_sync(b, c)
				await physics_frame
		if mode == 0 and is_instance_valid(b):   # parts made mid-fight are built on the copy too, and go with the runner's
			var own_part := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.7, 0.3, 1.9)
			own_part.mesh = box
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.2, 0.9, 0.4)
			own_part.material_override = mat
			b.add_child(own_part)
			own_part.position = Vector3(0, 3, 0)
			b.look.begin()   # (as if in its update)
			var loose := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = 0.9
			loose.mesh = ball
			current_scene.add_child(loose)
			loose.global_position = b.global_position + Vector3(4, 1, 0)
			b.look.end()
			var stray := MeshInstance3D.new()   # not in its update: not its
			current_scene.add_child(stray)
			var sent: int = _look_sync(b, c)
			var id_a: int = b.look._ids.get(own_part.get_instance_id(), 0)
			var id_b: int = b.look._ids.get(loose.get_instance_id(), 0)
			var ca = c.look.nodes[id_a] if id_a > 0 and id_a < c.look.nodes.size() else null
			var cb = c.look.nodes[id_b] if id_b > 0 and id_b < c.look.nodes.size() else null
			var built: bool = sent == 2 and ca != null and cb != null and ca.get_parent() == c and (ca.mesh as BoxMesh).size == box.size \
				and (ca.material_override as StandardMaterial3D).albedo_color.is_equal_approx(mat.albedo_color) and is_equal_approx((cb.mesh as SphereMesh).radius, 0.9) \
				and cb.global_position.distance_to(loose.global_position) < 0.01 and not b.look._ids.has(stray.get_instance_id())
			var had_b: bool = cb != null
			loose.queue_free()
			stray.queue_free()
			await physics_frame
			_look_sync(b, c)
			await physics_frame
			var dropped: bool = had_b and not is_instance_valid(cb)
			own_part.queue_free()
			_check("online look: a part a boss makes mid-fight (its own, or put in the scene in its update) is built on the copy and goes with the runner's; others' aren't taken",
				built and dropped, [sent, ca != null, had_b, dropped])
		if mode == 4 and is_instance_valid(b):   # a hit on a copied blob: not taken there; the runner's blob takes it
			var pid := -1
			for id: int in c.look.props:
				if is_instance_valid(c.look.nodes[id]) and id < b.look.nodes.size() and is_instance_valid(b.look.nodes[id]):
					pid = id
					break
			var routed := false
			var info: Array = [pid]
			if pid > 0:
				var cblob = c.look.nodes[pid]
				var rblob = b.look.nodes[pid]
				var chp: float = cblob.hp
				var rhp: float = rblob.hp
				load("res://scripts/combat/combat.gd").strike(cblob, &"hit", 5.0, cblob.global_position)
				var copy_kept: bool = cblob.hp == chp and rblob.hp == rhp
				var net = root.get_node("Net")
				var was: Array = [net.state, net.names.duplicate()]
				net.state = net.State.HOSTING
				net.names = {net._my_id(): "Me", 5: "Pal"}
				net._on_received(5, [net.Msg.PROP_HIT, net.place(), "boss", pid, "hit", 5.0, rblob.global_position, 0, "rifle"])
				var taken: bool = rblob.hp < rhp - 4.0 and cblob.hp == chp
				net.state = was[0]
				net.names = was[1]
				routed = copy_kept and taken
				info = [pid, copy_kept, taken, rhp, rblob.hp]
			_check("online: a friend's hit on a copy of a boss's thing (GLOOP's blob) isn't taken there; the runner's takes it", routed, info)
		if mode == 3 and is_instance_valid(b):   # MOLTO's lava: heated tiles show the same on the copy
			var lava_id := -1
			for id: int in b.look.props:
				if is_instance_valid(b.look.nodes[id]) and b.look.nodes[id].has_method("net_show"):
					lava_id = id
			var same := false
			var lit := 0
			if lava_id > 0 and is_instance_valid(c.look.nodes[lava_id]):
				var lava = b.look.nodes[lava_id]
				lava.heat([Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)], 0.3, 5.0)
				lava.heat([Vector2i(5, 5), Vector2i(6, 5)], 5.0, 5.0)   # (still warning)
				lava.mark_safe([Vector2i(9, 9)], 5.0)
				for i in 30:
					_look_sync(b, c)
					await physics_frame
				var va: Array = _shown(lava)
				var vb: Array = _shown(c.look.nodes[lava_id])
				same = va == vb
				for k in range(0, va.size(), 2):
					if va[k]:
						lit += 1
				lava.cool_all()
				for i in 5:   # (it redraws in its own update)
					_look_sync(b, c)
					await physics_frame
			_check("online: MOLTO's lava heats, warns and marks safe tiles the same on a friend's copy", same and lit >= 9, [lava_id, same, lit])
		# Settle: the runner stops, everything goes once more, the copy catches up.
		if is_instance_valid(b):
			b.set_physics_process(false)
			b.active = false
			for id: int in b.look.props:   # its things run by themselves: they stop too
				var pn = b.look.nodes[id]
				if pn != null and is_instance_valid(pn):
					pn.process_mode = Node.PROCESS_MODE_DISABLED
			var full_props: Array = b.look.pack_props(true)
			var full: PackedFloat32Array = b.look.pack(true)
			_look_sync(b, c)
			c.look.take(full)
			c.look.take_props(full_props)
		await _frames(40)
		var compared := 0
		var props_seen := 0
		var shown_things := 0
		var bad: Array = []
		if is_instance_valid(b):
			for id in range(1, b.look.nodes.size()):
				var rn = b.look.nodes[id]
				if rn == null or not is_instance_valid(rn):
					continue
				var cn = c.look.nodes[id] if id < c.look.nodes.size() else null
				if cn == null or not is_instance_valid(cn):
					if id >= c.look.nodes.size() or b.look.specs.has(id):
						bad.append("missing %s" % rn.name)
					continue
				compared += 1
				var e := _look_diff(look_s._read(rn), look_s._read(cn))
				if e != "":
					bad.append("%s %s" % [rn.name, e])
				if b.look.props.has(id):   # one of its things (a blob, a drone): its own parts too
					props_seen += 1
					if not c.look.props.has(id):
						bad.append("not a thing on the copy: %s" % rn.name)
						continue
					if rn.has_method("net_show"):   # it shows itself (MOLTO's lava): what's shown must match
						var va: Array = _shown(rn)
						var vb: Array = _shown(cn)
						if va != vb:
							bad.append("%s shows %d, its copy %d" % [rn.name, va.count(true), vb.count(true)])
						shown_things += 1
					var rl = b.look.props[id]
					var cl = c.look.props[id]
					if rl.nodes.size() != cl.nodes.size():
						bad.append("%s has %d parts, its copy %d" % [rn.name, rl.nodes.size(), cl.nodes.size()])
					for j in range(1, mini(rl.nodes.size(), cl.nodes.size())):
						if rl.nodes[j] != null and cl.nodes[j] != null and is_instance_valid(rl.nodes[j]) and is_instance_valid(cl.nodes[j]):
							var ej := _look_diff(look_s._read(rl.nodes[j]), look_s._read(cl.nodes[j]))
							if ej != "":
								bad.append("%s/%s %s" % [rn.name, rl.nodes[j].name, ej])
		var hurt_none: bool = player.health >= player.max_health
		_check("online look: %s's copy matches it part for part after all its attacks (%d attacks, %d parts, %d of them its own things (%d drawn by themselves), %d made mid-fight)" % [b.boss_name if is_instance_valid(b) else "?", attacks.size(), compared, props_seen, shown_things, made],
			same_start and compared > 2 and bad.is_empty() and hurt_none, [same_start, b.look.nodes.size() if is_instance_valid(b) else -1, c.look.nodes.size(), bad.slice(0, 6), hurt_none])
		player.invulnerable = false
		c.queue_free()
		if is_instance_valid(b):
			b.set_physics_process(true)
		await _frames(2)


## Which of its pieces are showing, and with what material kind (in tree order).
func _shown(n: Node) -> Array:
	var out: Array = []
	for c: Node in n.find_children("*", "GeometryInstance3D", true, false):
		out.append(c.visible)
		var m = c.material_override
		out.append(m.get_class() if m != null else "")
	return out


## Where two parts' numbers differ ("" = the same): [index] runner/copy.
func _look_diff(x: PackedFloat32Array, y: PackedFloat32Array) -> String:
	for k in mini(x.size(), y.size()):
		var d := absf(x[k] - y[k])
		if k >= 3 and k <= 5:
			d = absf(angle_difference(x[k], y[k]))
		if d > 0.05:
			return "[%d] %.2f/%.2f" % [k, x[k], y[k]]
	return ""


## One update over the "wire": the runner's parts made/gone, what changed, where it is.
func _look_sync(b, c) -> int:
	var parts: Array = b.look.flush_new()
	for p: Array in parts:
		c.look.make(p[0], p[1])
	for id: int in b.look.gone_parts:
		c.look.drop(id)
	b.look.gone_parts.clear()
	c.look.take(b.look.pack())
	c.look.take_props(b.look.pack_props())
	var s: PackedFloat32Array = b.net_state()
	var frame: Array = [0.0, Vector3(s[0], s[1], s[2]), s[3], 0.0]
	for i in range(4, s.size()):
		frame.append(s[i])
	c.net_apply(frame)
	return parts.size()


## Every boss, online on the runner's game: a friend (their stand-in) is all it has to fight.
## It aims at them and lands hits through all its attacks, and nothing it asks a player is
## missing from the stand-in. No code per boss: a new boss is checked once it's on this list.
func _boss_friend_checks() -> void:
	var lab = root.get_node("Lab")
	var gd := GDScript.new()
	gd.source_code = "extends \"res://scripts/net/friend_target.gd\"\nvar hits := 0\nvar shoves := 0\nfunc take_hit(_a: float, _d: Vector3, _s := \"\") -> void:\n\thits += 1\nfunc take_hit_and_launch(_a: float, _d: Vector3, _s: String, _l: Vector3) -> void:\n\thits += 1\nfunc launch(_v: Vector3) -> void:\n\tshoves += 1\n"
	gd.reload()
	var rules_bad: Array = []
	var rules_on := 0
	for mode: int in [0, 2, 3, 4, 5, 8, 9, 10, 11]:
		lab.set_value("Lab", "play_mode", mode)
		await _frames(15)
		var b = get_first_node_in_group("boss")
		var player = get_first_node_in_group("player")
		if b == null or player == null:
			_check("friend fights: boss of mode %d is here" % mode, false)
			continue
		var ground: float = player.global_position.y
		player.global_position = Vector3(400, ground + 40.0, 400)   # far off, out of it
		player.invulnerable = true
		var hp_was: float = player.health
		var t = gd.new()
		current_scene.add_child(t)
		var near: Vector3 = b.global_position
		t.global_position = Vector3(near.x + 7.0, ground, near.z + 5.0)
		await _frames(2)
		var picks_friend: bool = b._player() == t
		player.souls_rules = false
		player.items.get_item(&"heal").charges = 0.0
		b.net_copy = true   # (a friend's copy: the rules still come on for its own player)
		b.active = true
		var rules_want: bool = b.get("souls_rules_fight") == true
		if player.souls_rules != rules_want or (rules_want and int(player.items.get_item(&"heal").charges) != player.items.get_item(&"heal").charges_max):
			rules_bad.append(b.boss_name)
		elif rules_want:
			rules_on += 1
		b.net_copy = false
		player.souls_rules = false
		var attacks: Array = b.attack_names()
		for a: StringName in attacks:
			if not is_instance_valid(b) or b.health.is_dead:
				break
			b.force_attack(a)
			for i in 90:
				await physics_frame
				if is_instance_valid(t) and is_instance_valid(b) and t.global_position.distance_to(b.global_position) > 40.0:
					t.global_position = Vector3(b.global_position.x + 7.0, ground, b.global_position.z + 5.0)   # (it moves: keep the friend in reach)
		var got: int = t.hits + t.shoves
		var name_: String = b.boss_name if is_instance_valid(b) else "?"
		_check("friend fights: %s goes after a friend's stand-in and lands hits on them through its %d attacks (you're far off and untouched)" % [name_, attacks.size()],
			picks_friend and got > 0 and player.health >= hp_was, [picks_friend, t.hits, t.shoves, player.health, hp_was])
		player.invulnerable = false
		t.queue_free()
		await _frames(2)
	_check("fight rules: a boss with its own rules (Souls: heals, no regen) turns them on for this game's player when the fight starts, a friend's copy too; the others don't (%d with rules)" % rules_on,
		rules_bad.is_empty() and rules_on >= 4, [rules_on, rules_bad])


## Online, a fight together (NetDown): die with a friend up = down, not out; the friend
## standing by you brings you back; everyone down = lost for all; win while down = up.
## The friend is fed through the real wire path (their updates, their figure, their stand-in).
func _net_down_checks() -> void:
	var lab = root.get_node("Lab")
	var net = root.get_node("Net")
	lab.set_value("Lab", "play_mode", 0)
	await _frames(15)
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	var b = get_first_node_in_group("boss")
	if run == null or player == null or b == null:
		_check("down: BONK's fight is here", false)
		return
	var was: Array = [net.state, net.names.duplicate()]
	net.state = net.State.HOSTING
	var me: int = net._my_id()
	net.names = {me: "Me", 5: "Pal"}
	net.fights.fight = {id = 1, mode = 0, leader = me, roster = [me, 5], closed = true, hub = 7, door = "DoorBonk", entered = true}
	run.start_warmup()   # (as a fight does: no respawning in it)
	run.start_fight()
	b.active = false   # (it stands still: this is about you two)
	player.invulnerable = false
	var pal: Array = [player.global_position + Vector3(20, 0, 0), 0]   # where the friend is, their flags2
	await _down_feed(net, pal, 20)
	var r = net.remotes.get(5)
	var seen: bool = r != null and is_instance_valid(r) and r.visible
	# You die with your friend up: down. The fight goes on, the boss goes after them.
	player.take_hit(9999.0, Vector3.FORWARD, "test")
	await _down_feed(net, pal, 3)
	var stand_in = null
	if r != null:
		for c in r.get_children():
			if c.has_method("is_down"):
				stand_in = c
	var went_down: bool = net.down.down and run.state == run.State.FIGHT and player.process_mode == Node.PROCESS_MODE_DISABLED \
		and (net.player_flags(player)[1] & 16) != 0
	var players_s = load("res://scripts/player/players.gd")
	var left_be: bool = stand_in != null and players_s.nearest_target(player.global_position) == stand_in
	# They stand by you for a few seconds: back up, with some health.
	pal[0] = player.global_position + Vector3(1.2, 0, 0)
	await _down_feed(net, pal, 230)
	var back: bool = not net.down.down and player.process_mode == Node.PROCESS_MODE_INHERIT \
		and is_equal_approx(player.health, player.max_health * 0.4) and net.down.revives >= 1
	# Now they're down, next to you: your screen shows you bringing them back.
	pal[1] = 16
	await _down_feed(net, pal, 150)
	var helping: bool = float(net.down.helping.get(5, 0.0)) > 0.2 and net.down._label.text.contains("Bringing Pal back")
	# They get up and walk off; you go down; then they go down too: lost, for both.
	pal[1] = 0
	pal[0] = player.global_position + Vector3(20, 0, 0)
	await _down_feed(net, pal, 60)
	player.invulnerable = false
	player.take_hit(9999.0, Vector3.FORWARD, "test")
	await _down_feed(net, pal, 5)
	var down_again: bool = net.down.down and run.state == run.State.FIGHT
	pal[1] = 16
	await _down_feed(net, pal, 40)
	var lost: bool = run.state == run.State.LOST and net.down.lost_together >= 1
	# Win while down: you won too, and you're up.
	pal[1] = 0
	run.start_fight()
	player.health = 0.0
	net.down.down = true
	run._on_boss_defeated()
	var won_up: bool = run.state == run.State.WON and not net.down.down and player.process_mode == Node.PROCESS_MODE_INHERIT and player.health >= player.max_health
	_check("down (online, a fight together): die with a friend up = down (the fight goes on, bosses go for them); they stand by you = back up at 40%%; your screen shows you bringing them back; all down = lost; win while down = up",
		seen and went_down and left_be and back and helping and down_again and lost and won_up,
		[seen, went_down, left_be, back, helping, down_again, lost, won_up, player.health])
	net._drop_remote(5)
	net.fights.reset()
	net.down.down = false
	net.down.helping.clear()
	net.down._label.visible = false
	net.state = was[0]
	net.names = was[1]
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.health = player.max_health
	lab.set_value("Lab", "play_mode", 0)
	await _frames(15)


## The friend's updates, one a frame: where they are, their flags2 (16 = down).
func _down_feed(net, pal: Array, n: int) -> void:
	for i in n:
		net.tracks.file(5, 5, [Time.get_ticks_usec() / 1000000.0, pal[0], 0.0, 0.0, net.place(), 4, pal[1], 0, null])
		await physics_frame


## A friend (their figure and stand-in, as the fight's runner has them), flags set by hand.
func _fake_friend(at: Vector3, flags2 := 0) -> Array:
	var r = load("res://scripts/net/remote_player.gd").new()
	r.setup("Pal", 5)
	current_scene.add_child(r)
	r.global_position = at
	r.flags2 = flags2
	var t = load("res://scripts/net/friend_target.gd").new()
	t.friend = r
	r.add_child(t)
	return [r, t]


## Online, what bosses read off a friend: their heals (DUELIST punishes them), their slams
## (SHRIKE hears them), riding ARGOSY (it knows, deals with them, and their slam seals a vent).
func _friend_gap_checks() -> void:
	var lab = root.get_node("Lab")
	var net = root.get_node("Net")
	# Your heal goes out in your updates.
	lab.set_value("Lab", "play_mode", 5)
	await _frames(15)
	var player = get_first_node_in_group("player")
	player.souls_rules = true
	player.items.get_item(&"heal").charges = 1.0
	player.health = player.max_health * 0.5
	var idle_item: int = net.unpack_state(net.state_of(player, 0))[9]
	var drinking: bool = player.items.use(&"use") and idle_item == 0 \
		and net.unpack_state(net.state_of(player, 0))[9] == player.items.KINDS.find(load("res://scripts/items/heal_flask.gd")) + 1
	await _frames(90)
	player.souls_rules = false
	player.health = player.max_health
	var ground: float = player.global_position.y
	# DUELIST: a friend drinking in front of it gets punished (fast), one who isn't doesn't (yet).
	var punished := []
	for heal: bool in [false, true]:
		lab.set_value("Lab", "play_mode", 5)
		await _frames(15)
		var b = get_first_node_in_group("boss")
		player = get_first_node_in_group("player")
		player.global_position = Vector3(400, ground + 40.0, 400)
		player.invulnerable = true
		var f := _fake_friend(Vector3(b.global_position.x + 6.0, ground, b.global_position.z))
		if heal:   # (their update said: using item 2, the heal flask)
			f[0].using_item = load("res://scripts/items/items.gd").id_of_number(2)
		await _frames(2)
		b.active = true
		b.force_attack(&"recover")
		b._recover_len = 5.0   # (a long rest: only a punished heal ends it inside the window)
		var hit_it := false
		for i in 40:
			await physics_frame
			if b.state_name() in [&"daggers", &"lunge"]:
				hit_it = true
				break
		punished.append(hit_it)
		player.invulnerable = false
		f[0].queue_free()
		await _frames(2)
	_check("online: a friend drinking a heal shows in your updates, and DUELIST punishes them for it (one not drinking isn't)",
		drinking and punished == [false, true], [drinking, punished])
	# SHRIKE: hears a friend's slam (their stand-in joined after it started listening).
	lab.set_value("Lab", "play_mode", 11)
	await _frames(15)
	var s = get_first_node_in_group("boss")
	player = get_first_node_in_group("player")
	player.global_position = Vector3(400, ground + 40.0, 400)
	player.invulnerable = true
	var sf := _fake_friend(s.global_position + Vector3(8.0, 0.0, 0.0))
	s.active = true
	await _frames(3)
	var heard0: int = s.heard
	sf[1].act("slam")
	var heard_slam: bool = s.heard > heard0
	_check("online: SHRIKE hears a friend's slam", heard_slam, [heard0, s.heard])
	player.invulnerable = false
	sf[0].queue_free()
	# ARGOSY: a friend standing on its back rides it; while they do, it deals with them; their
	# slam on an open vent seals it (a shot doesn't).
	lab.set_value("Lab", "play_mode", 10)
	await _frames(15)
	var a = get_first_node_in_group("boss")
	player = get_first_node_in_group("player")
	player.global_position = a.global_position + Vector3(30.0, -a.global_position.y + ground, 0.0)   # on the ground, nearer than the rider? no matter
	player.invulnerable = true
	var on_back: Vector3 = a.global_transform * (Vector3(0.0, a.DECK_Y + 0.2, 0.0) * a.size)
	var af := _fake_friend(on_back, 64)
	a.active = true
	var rides := false
	for i in 20:
		af[0].global_position = a.global_transform * (Vector3(0.0, a.DECK_Y + 0.2, 0.0) * a.size)
		await physics_frame
		if a.riding:
			rides = true
	var deals: bool = a._player() == af[1]
	a.faltered = false
	a.stunned = false
	a.vents_open.assign([true, true, false])
	a.vents_sealed.assign([false, false, false])
	var vent_at := func(k: int) -> Vector3: return a.global_transform * (Vector3(0.0, a.DECK_Y, a.VENT_Z[k]) * a.size)
	var combat_s = load("res://scripts/combat/combat.gd")
	a.hit_by = af[1]   # (as the runner takes a friend's hit)
	combat_s.strike(a, &"hit", 20.0, vent_at.call(1))
	combat_s.strike(a, &"slam", 20.0, vent_at.call(0))
	a.hit_by = null
	var sealed: bool = a.vents_sealed[0] and not a.vents_sealed[1]
	_check("online: a friend on ARGOSY's back rides it, it deals with them while they do, and their slam (not a shot) seals an open vent",
		rides and deals and sealed, [rides, deals, a.vents_sealed])
	player.invulnerable = false
	af[0].queue_free()
	a.active = false
	await _frames(2)


## The Combat helpers, loaded by path: combat.gd reads the Run, which uses autoloads, so
## naming Combat here would break this script's compile (it compiles before the autoloads).
func _combat():
	return load("res://scripts/combat/combat.gd")
