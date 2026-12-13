extends "res://tests/smoke/npcs.gd"
## Smoke test, part: Bosses 1-6: BONK, SPINDL, MOLTO, GLOOP, PIQUE (+ its pathfinding), DROMO.
## (A chain: each part extends the one before; tests/smoke_test.gd runs them all.)
## Untyped on purpose, like the runner: naming a game class that uses an autoload breaks the compile.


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

	# A bomb of yours fired at a real boss lands through the same door as the slam.
	var bh = boss.get_node("HealthComponent")
	var blast_hp: float = bh.health
	var bdef = load("res://resources/weapons/bomb_launcher_def.tres")
	var bg = load("res://scripts/kit/kit_shot.gd").fire_yours(bdef.actions[0].shot, player, bdef, load("res://scripts/combat/combat.gd").center(boss) + Vector3(0, 0, 4), Vector3(0, 0, -1), null, null, 1.5)
	for i in 20:
		if not is_instance_valid(bg):
			break
		await physics_frame
	_check("blasts: a bomb of yours fired at the boss hits it", not is_instance_valid(bg) and bh.health < blast_hp, [blast_hp, bh.health])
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


# Boss 5 PIQUE (the Duelist): guard, openings, posture, counters, finisher, every attack.
func _duelist_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "boss_arenas", false)   # placed for the classic box (also when run on its own)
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
	boss.take_punch(player.melee.damage, body)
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
	r = boss.take_punch(player.melee.damage, body)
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
	g.player.arsenal.switch_to(3)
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
	g.player.arsenal.switch_to(0)
	await _frames(30)
