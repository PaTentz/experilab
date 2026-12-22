extends "res://tests/helpers/suite.gd"
## The basics (what used to be the setup every test process ran): running and dashing, the
## camera, the Lab and the console; mantle, slam, melee, parry, enemy shots; the guns (aiming,
## magazines, spread, the shotgun, the rail, the sniper, perfect dodge, sprint); a realistic
## stretch of combat with the HUD, then no leaks. Four sections, so they run in any process.


func sections() -> Array:
	return [
		section("basics_lab", "Running and dashing, the camera's dip and widening, the Lab window, the console and the debug pictures", func() -> void: await _basics_lab(_p(), _hud())),
		section("basics_moves", "Slam, punch and the fist's parry, enemy shots hitting you, health and what heals you", func() -> void: await _basics_moves(_p(), _hud())),
		section("basics_guns", "Aiming, magazines and reloads, spread, the shotgun, the rail, the perfect dodge, sprint", func() -> void: await _basics_guns(_p(), _hud())),
		section("oneshot", "The switch that makes anything that hurts you kill you", func() -> void: await _one_shot_checks(_p())),
		section("basics_combat", "A stretch of real fighting with the HUD: kills, key hints, the look file, and nothing left over after it", func() -> void: await _basics_combat(_p(), _hud())),
	]


func _basics_lab(player, _hud) -> void:
	var lab = root.get_node("Lab")
	player.arsenal.set_weapon(Weapons.slot_of(&"rifle"))   # (these checks are written for the AR)
	await _frames(2)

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
	var rows_before: Array = lab.panel.rows.values()   # (none, but for a section before this one that opened the Lab)
	lab._bind_scene()   # (what a scene load does)
	_check("lab: a scene load with the Lab closed builds no panel (fast loads)", lab.panel.out_of_date and lab.panel.rows.values() == rows_before, [rows_before.size(), lab.panel.rows.size()])
	lab.panel.make_tabs(true)   # build every tab, as opening each one would
	_check("lab has rows", lab.panel.rows.has("Player/run_speed") and lab.panel.rows.has("Assault rifle/damage"), lab.panel.rows.size())
	# Groups start folded; one you open stays open when the tabs are rebuilt (scene reload).
	var fold: LabFold = lab.panel.folds.get("Grapple/Swing")
	var folded_default: bool = fold != null and fold.is_folded() and fold._title.text.begins_with("▸")
	lab.set_folded("Grapple", "Swing", false)
	var shown: bool = not fold.is_folded()
	lab.panel.out_of_date = true
	_lab_tabs_of(lab, ["Grapple"])
	var kept: bool = not lab.panel.folds["Grapple/Swing"].is_folded() and lab.panel.rows.has("Grapple/swing_mode")
	lab.set_folded("Grapple", "Swing", true)
	_check("lab: groups start folded, open on click, stay open on rebuild", folded_default and shown and kept \
		and lab.panel.folds["Grapple/Swing"].is_folded(), [folded_default, shown, kept])
	lab.set_value("Assault rifle", "damage", 50.0)
	_check("lab set applies", player.gun.stats.damage == 50.0 and lab._overrides["Assault rifle"]["damage"] == 50.0)
	lab.reset_all()
	_check("lab reset", player.gun.stats.damage == 2.0 and lab._overrides.is_empty(), lab._overrides)
	_magazines()
	lab.open()
	_check("lab pauses", paused)
	lab.close()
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
	_check("console reset", player.gun.stats.damage == 2.0 and not player.sprint_mode and lab._overrides.is_empty(), lab._overrides)


func _basics_moves(player, _hud) -> void:
	# (Mantle, double and saved jumps, slides, wall-runs: the move traces, _move_trace_checks.)
	var pad := _test_box(Vector3(200, -0.5, 0), Vector3(20, 1, 20))
	await physics_frame
	# Slam: dive from 6 m next to a target, hold slide: it lands hard and hurts the target
	var dummy = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	root.add_child(dummy)
	dummy.global_position = Vector3(202, 0, 6)
	player.global_position = Vector3(200, 6, 6)
	player.velocity = Vector3(0, 0, -6)
	player.reset_physics_interpolation()
	await _frames(2)
	Input.action_press("slide")
	await _frames(2)
	var slam_fall := [0.0]
	player.slammed.connect(func(f): slam_fall[0] = f, CONNECT_ONE_SHOT)
	for i in 40:
		await physics_frame
		if player.is_on_floor():
			break
	await _frames(2)
	_check("slam: lands hard and hurts what's next to it (how it moves, into the slide: the move traces)", slam_fall[0] > 30.0 and dummy.health.health < dummy.health.max_health, [slam_fall[0], dummy.health.health])
	Input.action_release("slide")
	dummy.queue_free()

	pad.queue_free()
	player.respawn()
	await _frames(10)

	# Melee: punch a target in reach; a punch parries a projectile
	var near = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	pad = _test_box(Vector3(200, -0.5, 0), Vector3(20, 1, 40))
	root.add_child(near)
	near.global_position = Vector3(200, 0, -1.6)
	player.global_position = Vector3(200, 0.05, 0)
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _frames(5)
	player.fist.punch()
	await _frames(2)
	await _hitstop_over()
	_check("punch hits", near.health.health < near.health.max_health, near.health.health)
	near.global_position = Vector3(230, 0, 0)   # out of the way
	await _frames(30)
	var proj = load("res://scripts/projectiles/projectile.gd").new()   # loaded, not named (see top)
	proj.velocity = Vector3(0, 0, 14)
	proj.damage = 12.0
	root.add_child(proj)
	proj.global_position = Vector3(200, 1.6, -7)
	var parries := [0]
	player.fist.parried.connect(func(c): parries[0] += c, CONNECT_ONE_SHOT)
	for i in 60:
		await physics_frame
		if proj.global_position.distance_to(player.camera.global_position) < 2.5:
			player.fist.punch()
			break
	_check("parry", parries[0] == 1 and proj.is_parried and proj.parried_by == player, [parries[0], proj.parried_by])
	# Punch Can Parry off: the same punch goes through the shot: not sent back, it flies on at you. (A real enemy shot, Shot, then hurts as always.)
	await _hitstop_over()
	player.fist.can_parry = false
	player.fist._cd = 0.0
	var through = load("res://scripts/projectiles/projectile.gd").new()
	through.velocity = Vector3(0, 0, 14)
	through.damage = 12.0
	root.add_child(through)
	through.global_position = Vector3(200, 1.6, -7)
	var no_parries := [0]
	var count_none := func(c: int) -> void: no_parries[0] += c
	player.fist.parried.connect(count_none)
	var punched_it := false
	for i in 90:
		await physics_frame
		if not punched_it and is_instance_valid(through) and through.global_position.distance_to(player.camera.global_position) < 2.5:
			player.fist.punch()
			punched_it = true
	player.fist.parried.disconnect(count_none)
	player.fist.can_parry = true
	var flies_on: bool = is_instance_valid(through) and not through.is_parried and through.velocity.z > 13.0 and through.global_position.z > player.global_position.z + 3.0
	_check("Punch Can Parry off: a punch at a shot doesn't send it back, it flies on past you", punched_it and no_parries[0] == 0 and flies_on,
		[punched_it, no_parries[0], through.velocity if is_instance_valid(through) else "gone"])
	if is_instance_valid(through):
		through.queue_free()
	var players = load("res://scripts/player/players.gd")   # loaded, not named (see top)
	_check("players: the one player is the local one, the nearest from anywhere, and the only one in all()", players.local() == player \
		and players.nearest(Vector3(999, 0, -999)) == player and players.all() == [player])
	await _hitstop_over()
	proj.queue_free()   # (where a parried shot goes and the parrier's hit marker: the kit's projectile checks)
	near.queue_free()
	pad.queue_free()
	player.respawn()
	await _frames(5)


## Speed adds damage the same way to every weapon (player.momentum). A shot fired fast hits for its damage
## times the speed's (two real shots, one with it off); its number after the name shows it, in gold.
func _gun_momentum(player) -> void:
	var lab = root.get_node("Lab")
	var gun = player.gun
	var st: WeaponStats = gun.stats_of(Weapons.slot_of(&"pistol"))
	var mo = player.momentum
	player.velocity = Vector3.ZERO
	# One rule for every weapon: each gun and the sword read the same damage at the same speed.
	var was_stats: WeaponStats = gun.stats
	var sword = player.handlers.filter(func(h) -> bool: return h.get_script().get_global_name() == &"Sword")[0]
	var want := [1.0, 1.0, 1.5, 2.0, 2.5, 3.0, 3.0]
	var speeds := [0.0, player.run_speed, (player.run_speed + mo.x2_speed) * 0.5, mo.x2_speed, (mo.x2_speed + mo.x3_speed) * 0.5, mo.x3_speed, 200.0]
	var odd := []
	for id: StringName in [&"sword", &"pistol", &"rifle", &"shotgun", &"sniper", &"rail", &"fire_bow", &"boomerang"]:
		if id != &"sword":
			gun.stats = gun.stats_of(Weapons.slot_of(id))
		for k in speeds.size():
			gun._peak = speeds[k]
			sword._peak = speeds[k]
			var got: float = sword.power() if id == &"sword" else gun.speed_mult()
			if not is_equal_approx(got, sword.st.still_mult if id == &"sword" and k == 0 else want[k]):
				odd.append([id, speeds[k], got, want[k]])
	gun.stats = was_stats
	sword._peak = 0.0
	_check("speed damage: the same for every weapon: x1 up to running (the sword half standing still), x2 at 25, x3 at 60, climbing evenly between, no further",
		odd.is_empty() and mo.x2_speed == 25.0 and mo.x3_speed == 60.0 and mo.x4_speed == 0.0, odd)
	# x4 has a speed: it goes on up to it. A step at 0 is skipped. The switch off: always normal.
	lab.set_value("Speed damage", "x4_speed", 80.0)
	var four := [mo.mult(60.0), mo.mult(70.0), mo.mult(80.0), mo.top()]
	lab.set_value("Speed damage", "x4_speed", null)
	lab.set_value("Speed damage", "x2_speed", 0.0)
	var no_two: float = mo.mult((player.run_speed + 60.0) * 0.5)
	lab.set_value("Speed damage", "x2_speed", null)
	lab.set_value("Speed damage", "speed_damage", false)
	var off := [mo.mult(0.0), mo.mult(60.0)]
	lab.set_value("Speed damage", "speed_damage", null)
	_check("speed damage: x4 once it has a speed; a step at 0 is skipped; the switch off = always normal damage",
		four == [3.0, 3.5, 4.0, 4.0] and is_equal_approx(no_two, 2.0) and off == [1.0, 1.0], [four, no_two, off])
	# Speed Memory Time is exact: the whole top speed for that long, then only the speed you have now.
	var kept := []
	for keep: float in [0.0, 0.2]:
		var pk := Vector2(60.0, 0.0)
		var n := 0
		while pk.x > 10.0 and n < 200:
			pk = mo.remember(pk, 10.0, 1.0 / 60.0, keep)
			n += 1
		kept.append(n)
	_check("speed damage: Speed Memory Time 0 = gone the moment you slow down, 0.2 = after 0.2 s", kept[0] == 1 and absi(kept[1] - 13) <= 1, kept)
	# What they tuned on the sword comes along.
	var came: Dictionary = TuningMigrations.carry_over({"Sword": {"momentum_memory": 0.0, "still_mult": 0.4, "max_mult": 2.5, "reach": 4.0}})
	_check("speed damage: values saved on the sword move to it", came == {"Sword": {"still_mult": 0.4, "reach": 4.0}, "Speed damage": {"speed_memory": 0.0}}, came)
	# All your damage x10 (2026-12-22): what they tuned for the grenade's air explosion too, and only once.
	var tenfold: Dictionary = TuningMigrations.carry_over({"Assault rifle grenade": {"air_blast_damage": 7.5, "air_blast_radius": 12.0}})
	var again: Dictionary = TuningMigrations.carry_over(tenfold.duplicate(true))
	_check("damage x10: a saved Air Explosion Damage of 7.5 becomes 75, once", tenfold == {"Assault rifle grenade": {"air_hit_damage": 75.0, "air_blast_radius": 12.0}} and again == tenfold, [tenfold, again])
	var at: Vector3 = player.global_position - player.global_basis.z * 6.0
	var dm = _spawn_fighter(at, {"max_health": 5000.0})
	await _frames(3)
	var landed: Array = []
	var on_landed := func(_wd, _a, r) -> void: landed.append(r.damage)
	player.arsenal.landed.connect(on_landed)
	var shots: Array = []
	for on: bool in [false, true]:
		lab.set_value("Speed damage", "speed_damage", on)
		_aim_at(player, at + Vector3(0, 1.0, 0))
		gun.perfect_buff = 0.0
		gun.ammo = gun.stats.magazine_size
		await _frames(2)
		player.velocity = Vector3.ZERO
		gun._peak = mo.x3_speed   # (as if you'd just dashed)
		gun._peak_t = 0.0
		landed.clear()
		gun.shoot()
		for i in 40:
			if not landed.is_empty():
				break
			await physics_frame
		shots.append(landed[0] if not landed.is_empty() else 0.0)
	gun._peak = mo.x3_speed
	gun._peak_t = 0.0
	var ro: Dictionary = gun.readout(Weapons.def(Weapons.slot_of(&"pistol")), get_first_node_in_group("hud"))
	_check("gun speed damage: a shot fired at x3 speed hits for three times its damage; its number shows it in gold",
		shots[0] > 0.0 and is_equal_approx(shots[1], shots[0] * 3.0) and ro.get("note", "") == "x3.0" \
		and (ro.get("note_color", Color.WHITE) as Color).is_equal_approx(mo.GOLD), [shots, ro.get("note"), ro.get("note_color")])
	player.arsenal.landed.disconnect(on_landed)
	dm.queue_free()
	gun._peak = 0.0
	lab.set_value("Speed damage", "speed_damage", null)
	await _frames(2)


func _basics_guns(player, _hud) -> void:
	var lab = root.get_node("Lab")
	await _gun_momentum(player)
	player.arsenal.set_weapon(Weapons.slot_of(&"rifle"))   # (the tests hold the hand cannon; these checks are written for the AR)
	await _frames(2)
	_old_guns()   # (how every gun aimed before the redesign: still there, behind its switch)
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
	_lab_reset()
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
	_check("missed timing jams", gun.inst.jammed)
	var frames := 0
	while gun.reloading and frames < 600:
		await physics_frame
		frames += 1
	_check("jammed reload is slower", gun.ammo == gun.stats.magazine_size and frames / 60.0 > gun.stats.reload_time * 1.3, frames / 60.0)
	# Reload ring round the crosshair (default: ring + bar); ring only draws without the bar.
	lab.set_value("HUD", "reload_style", 1)
	gun.shoot()
	gun.start_reload()
	await _frames(4)
	_check("hud: reload ring style (ring only)", get_first_node_in_group("hud").gauges.reload_style == 1 and gun.reloading)
	lab.set_value("HUD", "reload_style", null)
	while gun.reloading:
		await physics_frame
	lab.set_value("Assault rifle", "magazine_enabled", false)
	gun.shoot()
	await physics_frame
	_check("magazine off = infinite", gun.ammo == gun.stats.magazine_size and not gun.reloading)
	_lab_reset()
	gun.perfect_buff = 0.0

	_old_guns()   # (spread on the move, every gun aiming, the shotgun pushing by itself: behind their switches)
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
	var r_crouch: float = get_first_node_in_group("hud").crosshair.spread_radius()   # rifle crouched still: under a pixel, cross fully closed
	var crouched: bool = player.crouching
	Input.action_release("slide")
	await _frames(30)
	player.velocity.y = 9.0
	await _frames(12)
	var s_air: float = gun.current_spread()
	var hud_s = get_first_node_in_group("hud")
	var px_match: bool = is_equal_approx(hud_s.crosshair.spread_radius(), gun.current_spread() / tan(deg_to_rad(player.camera.fov) * 0.5) * hud_s.size.y * 0.5)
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
	var ring: float = hud_x.crosshair.spread_radius()
	gun.shoot()
	gun.shot.disconnect(count_ray)
	# The shotgun crosshair is honest: every pellet lands on screen inside the drawn circle.
	var centre: Vector2 = hud_x.size * 0.5
	var worst := 0.0
	for e in ends:
		worst = maxf(worst, player.camera.unproject_position(e).distance_to(centre))
	var honest: bool = ring > 5.0 and worst <= ring + 1.0 and worst > ring * 0.4
	var cone: bool = rays[0] == gun.stats.pellets and gun.stats.pellets > 1
	var falls: bool = _gun_bullets().falloff(gun.stats, 3.0) == 1.0 and is_equal_approx(_gun_bullets().falloff(gun.stats, 40.0), gun.stats.falloff_min_mult)
	# Shotgun ADS (on by default, unlike the rifle): tighter cone, the circle follows.
	var hip_spread: float = gun.current_spread()
	var hip_ring: float = hud_x.crosshair.spread_radius()
	Input.action_press("aim")
	await _frames(20)
	var ads_ok: bool = gun.stats.ads_enabled and gun.aim_amount == 1.0 and gun.current_spread() < hip_spread * 0.7 \
		and hud_x.crosshair.spread_radius() < hip_ring and is_equal_approx(hud_x.crosshair.spread_radius(), gun.current_spread() / tan(deg_to_rad(player.camera.fov) * 0.5) * hud_x.size.y * 0.5)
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
	var rifle_kept: bool = gun.player.arsenal.weapon == 0 and gun.ammo == 7 and gun.stats.pellets == 1 and _gun_bullets().falloff(gun.stats, 200.0) == 1.0 and hud_x.crosshair.style() == 0
	# A quick tap fires exactly one bullet: the click (kept a moment in case the gun isn't ready)
	# is used up by the shot it fired, so letting go before the next is ready fires no second one.
	gun.inst.jammed = false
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
	gun.inst.jammed = false
	gun.ammo = gun.stats.magazine_size
	var blasted: bool = gun.try_fire()
	gun.player.arsenal.switch_to(0)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	var rifle_free: bool = gun.player.arsenal.weapon == 0 and gun.try_fire()
	gun.player.arsenal.switch_to(1)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	var still_cooling: bool = gun.player.arsenal.weapon == 1 and not gun.try_fire()
	var shells: int = gun.ammo
	await _until(func() -> bool: return gun._cooldown < gun.fire_buffer * 0.7, 120)
	still_cooling = still_cooling and gun._cooldown > 0.0 and gun.ammo == shells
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
		var dm = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
		root.add_child(dm)
		var fwd: Vector3 = -player.global_basis.z
		dm.global_position = player.camera.global_position + fwd * dist + Vector3.DOWN * 1.0   # its body centred on the crosshair
		await _frames(2)
		var got := [0.0, 0]
		var on_hit := func(r) -> void:
			if r.damage > 0.0:   # not after it died; head hits counted as body hits
				got[0] += r.damage / (gun.stats.head_mult if r.crit else 1.0)   # (the gun's head bonus)
				got[1] += 1
		gun.player.hit_confirmed.connect(on_hit)
		for attempt in 8:   # the spread is random: a far blast can (rarely) miss with every pellet
			if got[1] == 0:
				gun._cooldown = 0.0   # (a real retry: not swallowed by the last shot's cooldown)
				gun.shoot()
		gun.player.hit_confirmed.disconnect(on_hit)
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
	# A jam is over with its reload: put away empty again, the next reload goes at full speed.
	gun.reload_progress = 0.05
	gun.press_reload()
	var jammed: bool = gun.reloading and gun.inst.jammed
	await _until(func() -> bool: return not gun.reloading, 600)
	jammed = jammed and gun.ammo == gun.stats.magazine_size
	gun.ammo = 0
	for to: int in [1, 0]:
		gun.player.arsenal.switch_to(to)
		await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
	var from_k: float = gun.reload_progress
	await _frames(12)
	var pace: float = (gun.reload_progress - from_k) * gun.stats.reload_time / 0.2   # (1 = a normal reload's)
	_check("hot swap: after a jammed reload is done, the next one that carries on in your hands isn't jammed", jammed and gun.reloading and not gun.inst.jammed and absf(pace - 1.0) < 0.1,
		[jammed, gun.reloading, gun.inst.jammed, pace])
	gun.reloading = false
	gun.ammo = gun.stats.magazine_size
	lab.set_value("Shotgun", "in_loadout", false)
	_check("shotgun: on by default (Lab can turn it off), swaps with its own mag, pellet cone inside its crosshair circle, falloff, off = rifle back",
		stays_rifle and no_fire_mid_swap and on_shotgun and cone and falls and ads_ok and rifle_kept and honest and gun.player.arsenal.weapon == 0,
		[stays_rifle, no_fire_mid_swap, on_shotgun, rays[0], falls, ads_ok, rifle_kept, ring, worst, gun.player.arsenal.weapon])
	_lab_reset()

	# Rail: hold to charge (the spread and the crosshair close with it), let go to fire.
	# A full charge goes through targets in a line; a weak one stops at the first.
	# (The rail is in the freezer: off by default; its Lab section brings it back for this.)
	lab.set_value("Rail", "in_loadout", true)
	player.respawn()
	var rp := _test_box(Vector3(200, -0.5, 0), Vector3(20, 1, 40))
	var r1 = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	var r2 = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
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
	var on_rail: bool = gun.player.arsenal.weapon == 2 and gun.stats == gun.stats_of(2) and hud_x.crosshair.style() == 2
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
		and is_equal_approx(hud_x.crosshair.spread_radius(), s_full / tan(deg_to_rad(player.camera.fov) * 0.5) * hud_x.size.y * 0.5)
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
	sfx_r.play_shot(gun.def(), gun.charge)   # (what the gun plays when it fires: its WeaponDef's sounds)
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

	# Perfect dodge (with the slow motion: Feels Like A Parry off): a hit in the first moments of a dash misses, slows time and gives the
	# dash back (once per dash); lava or the switch off still hurt (the dodge itself and a late hit:
# the move traces perfect and late).
	var pd_seen := [0]
	var pd_count := func() -> void: pd_seen[0] += 1
	player.perfect_dodged.connect(pd_count)
	lab.set_value("Dash", "dodge_like_parry", false)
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
	# (a late hit landing: the move trace "late")
	lab.set_value("Dash", "perfect_dodge", false)
	player.dash.start(Vector3.ZERO, Vector3.ZERO)
	var hp2: float = player.health
	player.take_hit(5.0, Vector3.FORWARD, "test")
	var off_hurts: bool = player.health < hp2 and pd_seen[0] == 2
	_lab_reset()
	player.perfect_dodged.disconnect(pd_count)
	_check("perfect dodge: dash into a hit = miss + slow-mo + dash back (once), the slow-mo eases out; lava or off = hurt",
		pd_ok and lava_hurts and back and off_hurts, [pd_ok, pd_seen[0], player.dash.charges, slowed, lava_hurts, back, off_hurts])
	# Feels Like A Parry (as it comes): what a parry does, once per dash, and no slow motion; off = none of the parry's.
	var ff = player.fight_feel
	var fx = root.get_node("Fx")
	var felt := {}
	for like: bool in [true, false]:
		lab.set_value("Dash", "dodge_like_parry", null if like else false)
		player.respawn()
		await create_timer(1.0, true, false, true).timeout
		ff.flash = 0.0
		_hud.parry_ring.burst.left = 0.0
		player.dash.charges = 2.0
		player.dash.start(Vector3.ZERO, Vector3.ZERO)
		var hp3: float = player.health
		player.take_hit(20.0, Vector3.FORWARD, "test")
		var first := [snappedf(fx.freeze_left(), 0.01), snappedf(ff.flash, 0.01), _hud.parry_ring.burst.left, fx.speed._slowmo < 0.5]
		ff.flash = 0.0
		player.take_hit(20.0, Vector3.FORWARD, "test")   # (a second hit of the same dash: not again)
		felt[like] = [first, ff.flash, player.health == hp3]
	await create_timer(1.0, true, false, true).timeout
	var needs: Dictionary = player.dash.lab_needs()
	_check("perfect dodge: Feels Like A Parry (as it comes) = the parry's freeze and flash, without its ring, once per dash, no slow motion; off = only the slow motion; the slow motion's settings show only then",
		player.dash.dodge_like_parry == false and felt[true] == [[snappedf(ff.parry_freeze, 0.01), snappedf(ff.parry_flash, 0.01), 0.0, false], 0.0, true]
		and felt[false] == [[0.0, 0.0, 0.0, true], 0.0, true]
		and ["perfect_dodge_slowmo", "perfect_dodge_time", "perfect_dodge_kick"].all(func(s: String) -> bool: return needs[s]["dodge_like_parry"] == [false]), felt)
	_check("perfect dodge: the word \"dodge\" under the crosshair is off, with its switch in the Lab", _hud.flashes.dodge_word == false and lab.path_of("HUD", "dodge_word") != "", lab.path_of("HUD", "dodge_word"))
	_lab_reset()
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
	_lab_reset()
	await _frames(30)


## Lab > Player > Health: everything one-shots you.
func _one_shot_checks(p) -> void:
	var inv: bool = p.invulnerable
	var back: bool = p.respawn_on_death
	p.invulnerable = false
	p.respawn_on_death = false
	var Hit = load("res://scripts/combat/hit_info.gd")
	var deaths := [0]
	var count := func() -> void: deaths[0] += 1
	p.died.connect(count)
	var left := {}
	for on: bool in [false, true]:
		p.everything_one_shots_you = on
		for soft: bool in [false, true]:
			p.health = p.max_health
			await _frames(30)
			var h = Hit.make(1.0, Vector3.FORWARD, "a scratch", 0, PackedStringArray())
			h.soft = soft
			p.receive_hit(h)
			left["%s%s" % ["on" if on else "off", ", a burn ticking" if soft else ""]] = p.health
	p.health = p.max_health
	p.invulnerable = true
	p.receive_hit(Hit.make(1.0, Vector3.FORWARD, "a scratch", 0, PackedStringArray()))
	left["on, but invulnerable"] = p.health
	p.died.disconnect(count)
	p.everything_one_shots_you = false
	p.invulnerable = inv
	p.respawn_on_death = back
	p.health = p.max_health
	p.velocity = Vector3.ZERO
	_check("one-shot switch: off, a scratch costs a scratch; on, anything that hurts you kills you, unless you're invulnerable",
		left["off"] > 90.0 and left["off, a burn ticking"] > 90.0 and left["on"] == 0.0 and left["on, a burn ticking"] == 0.0 and deaths[0] == 2 and left["on, but invulnerable"] == p.max_health, [left, deaths[0]])


func _basics_combat(player, hud) -> void:
	# Realistic combat: 10 shots/s for 5 s (casings expire mid-run), a kill every 0.5 s
	var base_nodes: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	hud.counters.kills = 0   # (earlier sections' kills: the counter starts hidden)
	hud.counters.show_kills()
	var kills_before: int = hud.counters.kills
	var hidden_at_zero: bool = not hud.counters.kills_label.visible
	var targets := get_nodes_in_group("targets")
	for i in 300:
		if i % 6 == 0:
			player.gun.shoot()
		if i % 30 == 0:
			var t = targets[(i / 30) % targets.size()]
			var r = t.take_hit(5000.0, t.global_position + Vector3(0, 1.8, 0))
			if r.killed:
				player.hit_confirmed.emit(r)   # (every hit of yours comes through here, a gun's too)
		await physics_frame
	_check("hud counted kills, counter hidden until the first (top-left: no run clock here)", hud.counters.kills - kills_before == 10 and hidden_at_zero and hud.counters.kills_label.visible and hud.counters.kills_label.position.y == 18.0, [hud.counters.kills - kills_before, hidden_at_zero, hud.counters.kills_label.position.y])
	var hkey := InputEventKey.new()
	hkey.physical_keycode = KEY_H
	hkey.pressed = true
	var hint_start: String = hud.key_hints.label.text
	var small: int = hud.key_hints.label.get_theme_font_size("font_size")
	hud.key_hints._unhandled_input(hkey)
	var hint_open: String = hud.key_hints.label.text
	hud.key_hints._unhandled_input(hkey)
	_check("hud: key hints start folded, H opens and folds them, folded as big as before", hint_start == "H  show keys" and hint_open.contains("H hide this") and hud.key_hints.label.text == "H  show keys"
		and hud.key_hints.label.get_theme_font_size("font_size") == small, [hint_start, hint_open.right(20), hud.key_hints.label.text])
	# Key names come from the input map (Keys): rebind melee F -> K and jump to a mouse button, and
	# the open hints, the Codex controls page, a weapon's codex line and the use prompt all say so.
	var saved_melee: Array = InputMap.action_get_events("melee")
	var saved_use: Array = InputMap.action_get_events("interact")
	InputMap.action_erase_events("melee")
	var kk := InputEventKey.new()
	kk.physical_keycode = KEY_K
	InputMap.action_add_event("melee", kk)
	InputMap.action_erase_events("interact")
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_XBUTTON1
	InputMap.action_add_event("interact", mb)
	hud.key_hints._unhandled_input(hkey)
	var rebound_hint: String = hud.key_hints.label.text
	hud.key_hints._unhandled_input(hkey)
	var controls: String = load("res://scripts/ui/codex_data.gd").entries().filter(func(p) -> bool: return p["title"] == "Controls")[0]["body"]
	var use_name: String = load("res://scripts/player/interactor.gd").key_name("interact")
	InputMap.action_erase_events("melee")
	for ev in saved_melee:
		InputMap.action_add_event("melee", ev)
	InputMap.action_erase_events("interact")
	for ev in saved_use:
		InputMap.action_add_event("interact", ev)
	# The HUD's colours, sizes and outline are one file (HudLook): every name UiStyle gives is its value.
	var US = load("res://scripts/ui/ui_style.gd")
	var lk = US.LOOK
	var pairs := [[US.GOLD, lk.gold], [US.INK, lk.ink], [US.CYAN, lk.cyan], [US.DIM_TEXT, lk.dim_text], [US.MOVE, lk.move], [US.USE, lk.use],
		[US.DANGER, lk.danger], [US.REWARD, lk.reward], [US.INFO, lk.info], [US.HUD_DIM, lk.dim], [US.HEALTH, lk.health], [US.PANEL, lk.panel],
		[US.HUD_SMALL, lk.small], [US.HUD_MID, lk.mid], [US.HUD_BIG, lk.big], [US.HUD_OUTLINE, lk.outline], [US.HUD_OUTLINE_PX, lk.outline_px]]
	var looks_ok: bool = lk.resource_path == "res://resources/ui/hud_look.tres" and pairs.all(func(p) -> bool: return p[0] == p[1])
	_check("hud look: every colour, text size and the outline UiStyle names come from one file (resources/ui/hud_look.tres)", looks_ok,
		pairs.filter(func(p) -> bool: return p[0] != p[1]))
	_check("keys: a rebound key shows its new name everywhere (HUD hints, Codex controls, the use prompt), read from the input map",
		rebound_hint.contains("K punch/parry") and not rebound_hint.contains("F punch") and rebound_hint.contains("MOUSE 4 use") \
		and controls.contains("[b]K[/b]") and use_name == "mouse 4", [rebound_hint.left(120), controls.find("[b]K[/b]"), use_name])
	await _key_hint_checks(player)
	# The bottom-left panel is drawn again when what it shows changes, not every frame.
	var panel_draws := [0]
	var count_draw := func() -> void: panel_draws[0] += 1
	hud.panel.draw.connect(count_draw)
	await _frames(10)
	var still_draws: int = panel_draws[0]
	player.health = player.max_health * 0.5
	await _frames(2)
	var after_hurt: int = panel_draws[0] - still_draws
	player.health = player.max_health
	hud.panel.draw.disconnect(count_draw)
	_check("hud: the panel draws again when your health changes, not every frame", still_draws < 10 and after_hurt >= 1, [still_draws, after_hurt])
	var fx = root.get_node("Fx")
	# Where you got hit from: a crack in the ring toward what hit you; same side again refreshes, no direction (lava) = none.
	var inv: bool = player.invulnerable
	player.invulnerable = false
	player.rotation.y = 0.0   # facing -Z: +X is to the right
	var cracks_were: bool = hud.threat_ring.hit_cracks
	player.take_hit(5.0, Vector3(-1, 0, 0), "test right")
	var off_none: bool = cracks_were or hud.threat_ring.cracks.is_empty()   # (off as it is)
	player.health = player.max_health
	hud.threat_ring.hit_cracks = true
	hud.threat_ring.cracks.clear()
	player.take_hit(5.0, Vector3(-1, 0, 0), "test right")   # pushed left = it came from the right
	player.take_hit(5.0, Vector3(-1, 0, 0.1), "test right")
	player.take_hit(5.0, Vector3.ZERO, "lava")
	var marks: Array = hud.threat_ring.cracks.duplicate()
	_check("threat ring: what hit you cracks it on that side (right = +90°), no stacking; off, nothing", off_none and marks.size() == 1 \
		and absf(rad_to_deg(hud.threat_ring.angle_of(marks[0].dir)) - 90.0) < 10.0, [marks.size(), rad_to_deg(hud.threat_ring.angle_of(marks[0].dir)) if marks.size() > 0 else null])
	player.health = player.max_health
	player.velocity = Vector3.ZERO
	player.invulnerable = inv
	hud.threat_ring.cracks.clear()
	hud.threat_ring.hit_cracks = cracks_were
	# Casings: past the cap the oldest goes (the run above stays under it: 10 shots a second, 2 s each).
	var cap0: int = fx.max_casings
	fx.max_casings = 4
	var made: Array = []
	for i in 7:
		fx.casing(player.global_position + Vector3(0, 3, 0), Basis(), Vector3.ZERO)
		made.append(fx.shots.casings.back())
	var kept: Array = fx.shots.casings.duplicate()
	fx.max_casings = cap0
	_check("casings: past the cap (4) the oldest go, the newest 4 stay", kept.size() == 4 and kept == made.slice(3) \
		and made.slice(0, 3).all(func(c) -> bool: return not is_instance_valid(c) or c.is_queued_for_deletion()), [kept.size()])

	# Cleanup: wait on the same (process) clock effects use. Longest-lived effect
	# is a bullet hole (5.4 s), so 6 s after the last shot everything must be gone.
	await create_timer(6.0).timeout
	var after: float = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	_check("no node leaks", after <= base_nodes, "%d -> %d (fx children: %d)" % [base_nodes, after, fx.world().get_child_count()])
	# Hit-stop in tests counts frames (Fx.frame_clock), not the real clock: 0.1 s lasts the same
	# few frames on a fast machine and a slow one (on the real clock a fast run sat in it for hundreds).
	var hs_counts := []
	for wait_ms in [0, 25]:   # (no real time between frames, then a crawling machine)
		fx.hitstop(0.1)
		var n := 0
		while Engine.time_scale < 1.0 and n < 600:
			OS.delay_msec(wait_ms)
			await process_frame
			n += 1
		hs_counts.append(n)
	_check("hit-stop: tests count it in frames (0.1 s = 6-8 frames, the same fast machine or slow)", absi(hs_counts[0] - hs_counts[1]) <= 1 and hs_counts.all(func(c: int) -> bool: return c >= 6 and c <= 8), hs_counts)


## The hints that name one key in the middle of a sentence: every one says the key the input map has.
func _key_hint_checks(player) -> void:
	var pause = root.get_node("Pause")
	var actions := ["heal", "throw", "grapple", "move_back", "reload", "lab_toggle"]
	var says := func() -> Array:
		pause.set_open(true)
		var hint: String = pause._hint.text
		pause.loadout.refresh()
		var belts: String = pause.loadout.throw_button.text + pause.loadout._belts.text
		pause.set_open(false)
		var hook: String = load("res://scripts/ui/codex_data.gd").entries().filter(func(p) -> bool: return p["title"] == "Grappling hook")[0]["body"]
		player.gun.shoot()
		player.gun.start_reload()
		var gun: String = player.gun.readout(null, get_first_node_in_group("hud")).get("label", "")
		player.gun.magazine.stop()
		return [hint, belts, hook, gun]
	var endless: bool = player.ammo.endless
	player.ammo.endless = false
	root.get_node("Lab").set_value("Assault rifle", "magazine_enabled", true)
	var was: Array = says.call()
	var saved := {}
	for i in actions.size():
		saved[actions[i]] = InputMap.action_get_events(actions[i])
		InputMap.action_erase_events(actions[i])
		var k := InputEventKey.new()
		k.physical_keycode = KEY_KP_1 + i
		InputMap.action_add_event(actions[i], k)
	var now: Array = says.call()
	player.ammo.endless = endless
	root.get_node("Lab").set_value("Assault rifle", "magazine_enabled", null)
	for a: String in actions:
		InputMap.action_erase_events(a)
		for ev in saved[a]:
			InputMap.action_add_event(a, ev)
	var named := func(i: int) -> String: return OS.get_keycode_string(KEY_KP_1 + i).to_upper()
	_check("keys: the hints inside a sentence follow a rebound key too (pause menu, loadout page, the hook's codex page, a reload's sweet spot)",
		was[0].contains("F1 lab") and now[0].contains(named.call(5) + " lab") and was[1].contains("hold X to use") and now[1].contains("hold %s to use" % named.call(0))
		and was[2].contains("Hold Q:") and now[2].contains("Hold %s:" % named.call(2)) and now[2].contains("Hold %s on the rope" % named.call(3))
		and was[3] == "reload: R in the gold" and now[3] == "reload: %s in the gold" % named.call(4), [was, now])
