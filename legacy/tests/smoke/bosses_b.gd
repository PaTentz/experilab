extends "res://tests/smoke/bosses_a.gd"
## Smoke test, part: Bosses 7-9: MURMUR, ARGOSY, SHRIKE.
## (A chain: each part extends the one before; tests/smoke_test.gd runs them all.)
## Untyped on purpose, like the runner: naming a game class that uses an autoload breaks the compile.


## MURMUR changes into a shape (and settles there, waiting).
func _murmur_shape(boss, shape: StringName) -> void:
	boss.force_attack(&"reform")
	boss._next = shape
	for i in 120:
		await physics_frame
		if boss.stance == shape and boss.state_name() != &"reform":
			break
	boss.force_attack(&"idle")


## MURMUR: shapes (shell plates: the sniper cracks, parry breaks, others glance; swarm: pellets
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

	# SHELL: a rifle bullet glances off a plate, a sniper shot breaks it, then the core is open there.
	var SNIPER: int = load("res://scripts/weapons/weapons.gd").slot_of(&"sniper")
	await _hold_weapon(player, 0, boss)
	var i: int = boss._plate_at(front)
	var h0: float = hp.call()
	var bullet: float = player.gun.stats_of(0).damage   # (the real numbers: a rifle bullet, a sniper shot)
	var sniper_shot: float = player.gun.stats_of(SNIPER).damage
	var glance = boss.take_hit(bullet, front)
	var plate_after: float = boss._plate_hp[i]
	_check("murmur shell: a bullet glances off a plate (a small share on the plate, nothing on the core)", glance.armored and is_equal_approx(plate_after, boss.plate_hp - bullet * boss.other_plate_mult) \
		and hp.call() == h0, [glance.armored, plate_after, hp.call() - h0])
	await _hold_weapon(player, SNIPER, boss)
	var left0: int = boss.plates_left()
	boss.take_hit(sniper_shot, front)
	var broke: bool = boss._plate_hp[i] <= 0.0 and boss.plates_left() == left0 - 1
	var cost: float = h0 - hp.call()
	await _hold_weapon(player, 0, boss)
	var h1: float = hp.call()
	var through = boss.take_hit(bullet, front)
	_check("murmur shell: a sniper shot breaks a plate (it costs MURMUR plate_break_damage); there, bullets reach the core",
		broke and is_equal_approx(cost, boss.plate_break_damage) and not through.armored and is_equal_approx(h1 - hp.call(), bullet), [broke, cost, through.armored, h1 - hp.call()])
	# A parried shard breaks the plate it hits outright.
	var back: Vector3 = core + Vector3(0, -0.4, -1).normalized() * 2.5 * boss.size
	var j: int = boss._plate_at(back)
	boss.take_parry_hit(20.0, back)
	_check("murmur shell: a parried shard breaks a plate outright", j != i and boss._plate_hp[j] <= 0.0, [i, j, boss._plate_hp[j]])
	# Last plate gone: OPEN, then it changes shape.
	boss.active = true
	await _hold_weapon(player, SNIPER, boss)
	for k in boss._plate_hp.size():
		if boss._plate_hp[k] > 0.0:
			boss.take_hit(player.gun.stats_of(SNIPER).damage, core + boss.global_basis * boss._plate_dirs[k] * 2.5 * boss.size)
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
	var rifle_kill: bool = d0.take_hit(player.gun.stats_of(0).damage, d0.global_position).killed   # (the real numbers)
	await _hold_weapon(player, 1)
	var d1 = boss.swarm_drones()[0]
	var h4: float = hp.call()
	var pellet_kill: bool = d1.take_hit(player.gun.stats_of(1).damage, d1.global_position).killed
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
		and is_equal_approx(h7 - hp.call(), 100.0 * boss.adapt_mult), [boss.adapted, h7 - hp.call(), player.arsenal.weapon, player.arsenal.swapping, boss.melee_incoming, boss.habit])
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
