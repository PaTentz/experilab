## Reference only (legacy/ has a .gdignore: never compiled or run).
## The old foes' movement and reading checks, as they were in tests/smoke/movement.gd and
## tests/smoke/weapons.gd before the old enemies went to legacy/ (2026-12-13, git tag old-content).
## They need the old foes (legacy/scripts/enemies/foes/) and the old test chain.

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


## Hook punch stagger: hook a charger winding up its lunge, ride in, punch: x3 damage, its
## lunge is called off (no glow, not lunging), it's shoved back, reels with stars, can't
## move or attack for hook_stagger s, then gets back to it. A plain punch doesn't stagger;
## the boss's own rules aren't touched (bosses have no stagger()).
func _stagger_checks() -> void:
	var o := Vector3(760, 0, 0)
	var floor_box := _test_box(o + Vector3(0, -0.5, -10), Vector3(30, 1, 40))
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var c = load("res://scripts/enemies/foes/rusher.gd").new()
	c.max_health = 500.0
	c.position = o + Vector3(0, 0.05, -14)
	root.add_child(c)
	await _frames(3)
	_put(player, o + Vector3(0, 0.05, 0))
	player.rotation.y = 0.0
	player.head.rotation.x = atan2(1.0 - 1.6, 14.0)
	c.aggro = true
	c.state = c.S.WINDUP   # (mid wind-up when the punch lands)
	c._t = 0.0
	c.player = player
	var g = player.grapple
	g.hold_to_hang = false
	await _frames(int(g.cooldown * 60.0) + 5)
	c.global_position = o + Vector3(0, 0.05, -14)
	c.velocity = Vector3.ZERO
	c.state = c.S.WINDUP
	c._t = 0.0
	await physics_frame   # (its body is where we put it before the hook flies)
	await physics_frame
	Input.action_press("move_forward")
	var fired: bool = g.fire()
	var hooked := false
	for i in 90:
		await physics_frame
		hooked = hooked or g.is_pulling()
		c.state = c.S.WINDUP   # (kept winding up until the punch)
		c._t = 0.0
		if hooked and not g.is_pulling():
			break
	Input.action_release("move_forward")
	var hp: float = c.health.health
	var ready: bool = g.hook_punch_ready(c)
	player.melee.punch()
	await _frames(2)
	var hit: float = hp - c.health.health
	var on: bool = c.staggered() and c.stagger_left > g.hook_stagger - 0.2 and c._stars != null and c._stars.visible
	var called_off: bool = c.state == c.S.IDLE and c.tell_k == 0.0
	var shoved: bool = c.velocity.length() > 1.0
	await _hitstop_over()
	var at: Vector3 = c.global_position
	await _frames(40)
	var still: bool = c.staggered() and c.state == c.S.IDLE and Vector2(c.global_position.x - at.x, c.global_position.z - at.z).length() < 0.6
	for i in 120:
		if not c.staggered():
			break
		await physics_frame
	await _frames(20)
	var back: bool = not c.staggered() and c._stars != null and not c._stars.visible and c.visual.rotation.z == 0.0 and c.state != c.S.IDLE
	# A plain punch (no hook) doesn't stagger.
	_put(player, c.global_position + Vector3(0, 0.05, 1.6))
	player.rotation.y = 0.0
	player.head.rotation.x = -0.3
	await _frames(int(player.melee.cooldown * 60.0) + 5)
	var hp2: float = c.health.health
	player.melee.punch()
	await _frames(2)
	var plain: bool = c.health.health < hp2 and not c.staggered()
	g.hold_to_hang = true
	_check("hook punch stagger: hooked + punched = x3, its wind-up called off, shoved, reels with stars, stays put, then back at it; a plain punch doesn't stagger",
		fired and ready and is_equal_approx(hit, player.melee.damage * g.hook_punch_mult) and on and called_off and shoved and still and back and plain,
		[fired, ready, hit, on, called_off, shoved, still, back, plain, c.state])
	c.queue_free()
	floor_box.queue_free()
	player.respawn()
	await _frames(5)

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
	gun.player.arsenal.switch_to(0)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 3)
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


