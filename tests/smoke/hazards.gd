extends "res://tests/helpers/suite.gd"
## Level movers and hazards (docs/hazards.md), on their test level (tests/levels/hazard_test.tscn).

const HZ_AT := Vector3(0, 500, 0)   # (out of the way of the scene's own level)


func sections() -> Array:
	return [
		section("hazards", "Movers and everything that hurts by itself (tests/levels/hazard_test.tscn)", func() -> void: await _hazard_checks()).on_main(),
	]


func _hazard_checks() -> void:
	var player = get_first_node_in_group("player")
	var lab = root.get_node("Lab")
	var home: Vector3 = player.global_position
	var lvl = load("res://tests/levels/hazard_test.tscn").instantiate()
	lvl.position = HZ_AT
	root.add_child(lvl)
	await _frames(3)
	var at := HZ_AT
	var mp = lvl.get_node("MovingPlatform")
	var fp = lvl.get_node("FallingPlatform")
	var axe = lvl.get_node("Axe")
	var sweep = lvl.get_node("SweepingLaser")

	# A hit you dodged doesn't set you on fire; one that lands does.
	var burn = load("res://resources/conditions/burning.tres")
	var hot = load("res://scripts/levels/hazards/hazard.gd").new()
	hot.gives = burn
	hot.gives_amount = 60.0
	var was_inv: bool = player.invulnerable
	player.conditions.clear()
	player.invulnerable = true   # (untouchable, as in a dodge)
	hot._hurt(player, player.global_position, 5.0, Vector3.ZERO)
	var dry: float = player.conditions.filled(burn)
	player.invulnerable = false
	hot._hurt(player, player.global_position, 5.0, Vector3.ZERO)
	var lit: float = player.conditions.filled(burn)
	player.conditions.clear()
	player.health = player.max_health
	player.invulnerable = was_inv
	hot.free()
	_check("hazards: one that sets you on fire does it only when it hits you", dry == 0.0 and (lit > 0.3), [dry, lit])

	# Pieces on a mover move with it: the level merges only its own (floor, ceiling, wall), each
	# mover makes its piece its own shape; hazards under a mover stay under it.
	var left: int = 0
	for m in [mp, fp, axe]:
		left += m.find_children("*", "Piece", true, false).filter(func(p: Node) -> bool: return not p.is_queued_for_deletion()).size()
	var shapes: int = mp.find_children("*", "CollisionShape3D", false, false).size()
	_check("movers: pieces on a mover become its own shapes (not merged into the level); a hazard under it stays",
		lvl.pieces_taken == 3 and mp.pieces_taken == 1 and fp.pieces_taken == 1 and axe.pieces_taken == 1 and shapes == 1 and left == 0 \
		and axe.get_node_or_null("Blade") != null, [lvl.pieces_taken, mp.pieces_taken, fp.pieces_taken, axe.pieces_taken, shapes, left])

	# Where a mover is over time: a slide goes out, waits, comes back, waits (3 s each way, 1 s
	# waits, 8 m); a swing reaches its angle a quarter of the way in; a spin turns at its rate.
	var o := func(t: float) -> float: return mp.pose(t).origin.z
	var slide_ok: bool = absf(o.call(0.0)) < 0.01 and absf(o.call(1.5) - 4.0) < 0.01 and absf(o.call(3.0) - 8.0) < 0.01 \
		and absf(o.call(3.5) - 8.0) < 0.01 and absf(o.call(5.5) - 4.0) < 0.01 and absf(o.call(7.5)) < 0.01
	var swing: float = rad_to_deg(axe.pose(axe.time / 4.0).basis.get_euler().x)
	var spun: Vector3 = sweep.pose(1.5).basis * Vector3.FORWARD
	_check("movers: slide there-wait-back-wait, swing to its angle, spin at its rate", slide_ok and absf(swing - 65.0) < 0.5 \
		and spun.distance_to(Vector3.LEFT) < 0.01, [o.call(1.5), o.call(5.5), swing, spun])

	# Standing on a moving platform carries you; the hook catches it (it rides along).
	mp.t = 0.0
	await physics_frame
	_put(player, mp.global_position + Vector3.UP * 0.05)
	await _frames(4)
	var p0: Vector3 = player.global_position
	var m0: Vector3 = mp.global_position
	await _frames(60)
	var moved: float = mp.global_position.z - m0.z
	var carried: float = player.global_position.z - p0.z
	var hook_hit: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(mp.global_position + Vector3(0, 10, 0), mp.global_position + Vector3.DOWN, 1))
	_check("movers: a moving platform carries you, and it's what the hook catches", moved > 1.0 and absf(carried - moved) < 0.35 \
		and not hook_hit.is_empty() and hook_hit["collider"] == mp, [moved, carried])

	# Jumping off a lift: a whole jump when it goes down, thrown up higher when it goes up.
	var was := [mp.offset, mp.time]
	mp.offset = Vector3(0, 12, 0)
	mp.time = 1.0
	var jumps: Array = []   # [how fast the lift goes as you jump, how fast you go up after it]
	for when: float in [mp.time + mp.pause + 0.2, 0.2]:   # (on its way down, on its way up)
		mp.t = when
		await _frames(2)
		_put(player, mp.global_position + Vector3.UP * 0.05)
		await _until(func() -> bool: return player.is_on_floor(), 10)
		await _frames(10)
		var from: float = mp.global_position.y
		await physics_frame
		var goes: float = (mp.global_position.y - from) * Engine.physics_ticks_per_second if player.is_on_floor() else 0.0
		Input.action_press("jump")
		var up := -99.0
		for i in 4:
			await physics_frame
			up = maxf(up, player.velocity.y)
		Input.action_release("jump")
		jumps.append([goes, up])
		await _frames(5)
	mp.offset = was[0]
	mp.time = was[1]
	mp.t = 0.0
	_check("movers: a jump off a lift that goes down is a whole jump; one that goes up throws you higher", jumps[0][0] < -5.0 and jumps[0][1] > player.jump_velocity * 0.9
		and jumps[1][0] > 5.0 and jumps[1][1] > player.jump_velocity + 3.0, [jumps, player.jump_velocity])

	# A falling platform: stand on it and (after its wobble) it drops; empty again, it comes back.
	fp.time = 0.5
	fp.return_after = 0.5
	fp.delay = 0.1
	var fp_y: float = fp.global_position.y
	_put(player, fp.global_position + Vector3.UP * 0.05)
	await _frames(24)
	var dropped: bool = fp.running and fp.global_position.y < fp_y - 1.0
	_put(player, at + Vector3(0, 0.1, 24))
	await _frames(110)
	_check("movers: a falling platform drops when stood on, then comes back up", dropped and not fp.running \
		and absf(fp.global_position.y - fp_y) < 0.01, [dropped, fp.running, fp.global_position.y - fp_y])

	# A saw: touching it hurts (its damage, once until hit_every passes); its hit can be dodged
	# but not parried; fire and blasts can't be blocked either.
	var saw = lvl.get_node("Saw")
	player.health = player.max_health
	_put(player, saw.global_position - Vector3(0, 0.8, 0))
	await _frames(2)
	var first: float = player.max_health - player.health
	await _frames(12)
	var fire = lvl.get_node("Fire")
	var flags_ok: bool = saw.hit_flags() & 1 == 0 and saw.hit_flags() & 4 != 0 and fire.hit_flags() & 2 != 0 and fire.hit_flags() & 4 != 0 \
		and saw.hit_name() == "saw" and saw.hit_tags().has("hazard")
	_check("hazards: a saw hurts what touches it (once, then not again until hit_every); dodgeable, not parryable; fire can't be blocked",
		is_equal_approx(first, 20.0) and saw.hits_dealt == 1 and flags_ok, [first, saw.hits_dealt, flags_ok])
	# The dash's untouchable start gets you through.
	saw._cd.clear()
	player.health = player.max_health
	player.dash._iframes = 0.2
	_put(player, saw.global_position - Vector3(0, 0.8, 0))
	await _frames(2)
	_check("hazards: the dash's untouchable start passes through a saw", is_equal_approx(player.health, player.max_health), player.health)

	# Hazards hurt enemies too; Lab > Hazards can stop that, and switch them all off.
	_put(player, at + Vector3(0, 0.1, 24))
	saw._cd.clear()
	var dummy = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	lvl.add_child(dummy)
	dummy.global_position = saw.global_position - Vector3(0, 0.8, 0)
	var dh0: float = dummy.health.health
	await _frames(3)
	var dummy_hurt: bool = dummy.health.health < dh0
	lab._bind_scene()
	lab.set_value("Hazards", "hurts_enemies", false)
	saw._cd.clear()
	dummy.health.health = dh0
	await _frames(3)
	var spared: bool = is_equal_approx(dummy.health.health, dh0)
	lab.set_value("Hazards", "hurts_enemies", null)
	dummy.queue_free()
	lab.set_value("Hazards", "on", false)
	saw._cd.clear()
	player.health = player.max_health
	_put(player, saw.global_position - Vector3(0, 0.8, 0))
	await _frames(3)
	var off_ok: bool = is_equal_approx(player.health, player.max_health)
	lab.set_value("Hazards", "on", null)
	lab.set_value("Movers", "moving", false)
	var still_at: Vector3 = mp.global_position
	await _frames(10)
	var stopped: bool = mp.global_position.is_equal_approx(still_at)
	lab.set_value("Movers", "moving", null)
	_check("hazards: they hurt enemies too; Lab > Hazards stops that or switches them off; Lab > Movers stops movers",
		dummy_hurt and spared and off_ok and stopped and saw.on and lab.knob_doc("Hazards", "damage_scale") != "", [dummy_hurt, spared, off_ok, stopped])

	# Timed spikes: up, down, a short peek before they come up again; up, they hurt.
	var spikes = lvl.get_node("Spikes")
	_put(player, at + Vector3(0, 0.1, 24))
	var seen: Array = []
	var down_harmless := true
	for i in 430:
		await physics_frame
		if seen.is_empty() or seen[-1] != spikes.state:
			seen.append(spikes.state)
		if spikes.state == 0 and spikes._harmful():
			down_harmless = false
	var order_ok: bool = str(seen).contains("2, 0, 1, 2")   # on, off, warning, on
	while spikes.state == 2:   # (from the start of a rise, whenever this begins)
		await physics_frame
	while spikes.state != 2:
		await physics_frame
	await _frames(20)   # (all the way up)
	player.health = player.max_health
	_put(player, spikes.global_position + Vector3.UP * 0.05)
	await _frames(3)
	_check("hazards: timed spikes go up, down, peek (warning) and up again; down they're harmless, up they hurt",
		order_ok and down_harmless and is_equal_approx(player.max_health - player.health, 25.0), [seen, down_harmless, player.max_health - player.health])

	# Fire hurts a little at a time while you stand in it.
	_put(player, at + Vector3(0, 0.1, 24))
	player.health = player.max_health
	var fh0: int = fire.hits_dealt
	_put(player, fire.global_position + Vector3.UP * 0.05)
	await _frames(61)
	var burned: float = player.max_health - player.health
	_put(player, at + Vector3(0, 0.1, 24))
	player.conditions.clear()   # (the fire set you burning: not into the next checks)
	_check("hazards: fire hurts over time (every hit_every) while you're in it", fire.hits_dealt - fh0 >= 4 and burned >= 18.0 and burned <= 30.0,
		[fire.hits_dealt - fh0, burned])

	# A laser hurts what crosses it and stops at walls (behind the wall you're safe).
	var laser = lvl.get_node("Laser")
	while laser.state != 2:
		await physics_frame
	var ends: Array = laser._beam_ends()
	var stops: bool = absf((ends[1] as Vector3).z - (at.z - 15.5)) < 0.05
	laser._cd.clear()
	player.health = player.max_health
	_put(player, at + Vector3(4, 0.05, -17.5))
	await _frames(10)
	var behind_ok: bool = is_equal_approx(player.health, player.max_health)
	_put(player, at + Vector3(4, 0.05, -10))
	await _frames(3)
	_check("hazards: a laser hurts what crosses it and stops at a wall", stops and behind_ok and player.health < player.max_health,
		[ends[1], behind_ok, player.health])

	# A falling rock: walk under it, it warns (shadow), falls and hurts you.
	var rock = lvl.get_node("FallingRock")
	player.health = player.max_health
	_put(player, Vector3(rock.global_position.x, at.y + 0.05, rock.global_position.z))
	var warned := false
	for i in 200:
		await physics_frame
		warned = warned or (rock.state == 1 and rock._shadow.visible)
		if rock.state == 3:
			break
	# (It lands on the level's floor, its shadow on it: the floor is built after the rock is.)
	_check("hazards: a rock warns (its shadow, on the floor) when you walk under it, falls onto the floor and hurts you", warned and rock.state == 3 \
		and is_equal_approx(player.max_health - player.health, 35.0) and absf(rock._ground - at.y) < 0.3 and absf(rock._shadow.global_position.y - at.y) < 0.3,
		[warned, rock.state, player.max_health - player.health, rock._ground - at.y])

	# One that's back soon (Rearm 1 s, sooner than a fallen rock is gone) is whole again, and stays so.
	rock.rearm = 1.0
	_put(player, at + Vector3(0, 0.1, 24))
	await _until(func() -> bool: return rock.state == 0, 200)
	rock.set_off(0.0)
	await _until(func() -> bool: return rock.state == 3, 200)
	await _until(func() -> bool: return rock.state == 0, 200)
	var shrunk: bool = rock._rock.scale.x < 0.9
	await _frames(100)
	_check("hazards: a rock that's back soon after its fall hangs there whole", rock.gone_off == 2 and rock.state == 0 and shrunk \
		and rock._rock.scale.is_equal_approx(Vector3.ONE) and rock._rock.position == Vector3.ZERO, [rock.gone_off, rock.state, rock._rock.scale])

	# An event zone: walk in, its event sets off what listens (a rock 6 m away: it falls, you're
	# not under it).
	var zone = lvl.get_node("RockZone")
	var ev = lvl.get_node("EventRock")
	player.health = player.max_health
	_put(player, zone.global_position + Vector3.UP * 0.05)
	for i in 160:
		await physics_frame
		if ev.state == 3:
			break
	_check("hazards: walking into an event zone fires its event; a hazard set to that event goes off (and misses you over there)",
		zone.fired == 1 and ev.gone_off == 1 and ev.state == 3 and is_equal_approx(player.health, player.max_health), [zone.fired, ev.gone_off, ev.state, player.health])

	# A barrel: your shots find it (a solid body); a hit sets it off after a blink; the blast hurts
	# you less further out, throws you, and sets off the barrel next to it.
	var barrel = lvl.get_node("Barrel")
	var barrel2 = lvl.get_node("Barrel2")
	var ray: Dictionary = lvl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(barrel.global_position + Vector3(0, 0.6, 5), barrel.global_position + Vector3(0, 0.6, -5), 1))
	var shootable: bool = not ray.is_empty() and ray["collider"].has_method("take_hit")
	player.health = player.max_health
	_put(player, barrel.global_position + Vector3(0, 0.05, -3))
	await _frames(2)
	if shootable:
		ray["collider"].take_hit(50.0, ray["position"])
	var blinked: bool = barrel.state == 1
	for i in 90:
		await physics_frame
		if barrel.state == 3:
			break
	var lost: float = player.max_health - player.health   # (the first blast only: the second goes off a beat later)
	var thrown: float = Vector2(player.velocity.x, player.velocity.z).length()
	await _frames(30)
	_check("hazards: a barrel takes your shots; it blinks, blows up (hurts less at range, throws you) and sets off the one next to it",
		shootable and blinked and barrel.gone_off == 1 and barrel2.gone_off == 1 and lost > 15.0 and lost < 45.0 and thrown > 3.0 and barrel.state == 3,
		[shootable, blinked, barrel.gone_off, barrel2.gone_off, lost, thrown])

	# Back again (Rearm), it stands there at its own size, not as big as its last blink left it.
	_put(player, at + Vector3(0, 0.1, 24))
	barrel.rearm = 1.0
	var swollen: float = barrel._look.scale.x
	await _until(func() -> bool: return barrel.state == 0, 200)
	_check("hazards: a barrel that comes back is its own size", barrel.state == 0 and barrel._look.visible and swollen != 1.0 \
		and barrel._look.scale == Vector3.ONE, [barrel.state, swollen, barrel._look.scale])

	# A mine goes off when you step near it.
	var mine = lvl.get_node("Mine")
	player.health = player.max_health
	_put(player, mine.global_position + Vector3(0, 0.05, 0.5))
	await _frames(50)
	_check("hazards: a mine goes off when you come near", mine.gone_off == 1 and player.health < player.max_health, [mine.gone_off, player.health])

	# Looks are HazardLook files (resources/hazards/looks/) whose scenes fit the hazard: every
	# look but "none" has one; a saw's teeth follow its radius, spikes spread over its floor, a block
	# stretches to its size, fire's emitters grow with it; game-only pieces stay out of nothing.
	var H = load("res://scripts/levels/hazards/hazard.gd")
	var missing: Array = []
	var looks := 0
	for f: String in ResourceLoader.list_directory("res://resources/hazards/looks"):
		var lk = load("res://resources/hazards/looks/" + f)
		looks += 1
		if lk.scene == null and lk.id != &"none":
			missing.append(lk.id)
	var LK := func(id: String): return load("res://resources/hazards/looks/%s.tres" % id)
	var fits := []
	for setup in [[LK.call("saw"), Vector3.ONE, 2.0], [LK.call("spikes"), Vector3(1.45, 0.5, 0.75), 1.0], [LK.call("block"), Vector3(3, 2, 1), 1.0], [LK.call("fire"), Vector3(4, 2, 3), 1.0]]:
		var h: Node3D = H.new()
		h.look = setup[0]
		h.size = setup[1]
		h.radius = setup[2]
		root.add_child(h)
		var meshes := 0
		var widest := AABB()
		for n in h._look.find_children("*", "MeshInstance3D", true, false):
			meshes += 1
			widest = widest.merge((n as MeshInstance3D).transform * (n as MeshInstance3D).mesh.get_aabb()) if meshes > 1 else (n as MeshInstance3D).transform * (n as MeshInstance3D).mesh.get_aabb()
		fits.append([meshes, snappedf(widest.size.x, 0.01), h._flames.amount if h._flames != null else -1, h._spin != null])
		h.free()
	# What a look file says works: a saw is a disc (touched out at its rim, past a 1 m box); a
	# barrel always has a body to shoot, whatever sets it off.
	var sw: Node3D = H.new()
	sw.look = LK.call("saw")
	sw.radius = 2.0
	root.add_child(sw)
	var c0: Vector3 = sw.global_position
	var rim: bool = sw._touch_point(c0 + Vector3(1.8, -0.3, 0), c0 + Vector3(1.8, 0.3, 0), 0.1) != null
	sw.free()
	var br: Node3D = H.new()
	br.look = LK.call("barrel")
	br.harm = H.Harm.BLAST
	br.trigger = H.Trigger.NEAR
	br.near_radius = 0.1
	root.add_child(br)
	var body: bool = br._body != null
	br.free()
	_check("hazards: a look file says how it works: a saw's disc is touched at its rim, a barrel always has a body to shoot", rim and body, [rim, body])
	_check("hazards: each look is a scene whose pieces fit the hazard (saw teeth follow the radius, spikes fill the floor, a block stretches, fire's emitters grow)",
		missing.is_empty() and looks >= 10 and fits[0][0] == 30 and fits[0][3] and fits[1][0] == 9 and fits[2][0] == 2 and is_equal_approx(fits[2][1], 3.03) \
		and fits[3][2] == 168, [missing, fits])
	# The same pieces (LookPart) dress pads, checkpoints, doors and liquids: each scene has the
	# pieces its thing finds by name, and fits it (a 4 x 6 door's top bar 0.3 m wider than it,
	# its sign 0.75 m over it; a pad's ring as wide as its radius; a liquid's embers per m²).
	var named := {"jump_pad": ["Ring", "Arrow"], "checkpoint": ["Ring", "Lamp", "Arrow"],
		"door": ["Top", "Pane", "Light", "Sign", "Pip", "Beam"], "liquid_area": ["Surface", "Embers"]}
	var lacking := []
	for f: String in named:
		var made: Node3D = LookPart.make(load("res://scenes/level_kit/looks/%s.tscn" % f), Vector3(20, 1, 30) if f == "liquid_area" else (Vector3(2, 1, 2) if f == "jump_pad" else Vector3(4, 6, 1)), 2.0)   # (as each thing fits it: a pad as (radius, 1, radius))
		for want: String in named[f]:
			if made.get_node_or_null(want) == null and not (want == "Arrow" and f == "checkpoint"):   # (the checkpoint's arrow is for the editor only)
				lacking.append(f + "/" + want)
		if f == "door":
			var tb := made.get_node("Top") as MeshInstance3D
			fits.append([snappedf((tb.transform * tb.mesh.get_aabb()).size.x, 0.001), snappedf(made.get_node("Sign").position.y, 0.001)])
		elif f == "jump_pad":
			var rg := made.get_node("Ring") as MeshInstance3D
			fits.append(snappedf((rg.transform * rg.mesh.get_aabb()).size.x, 0.001))
		elif f == "liquid_area":
			fits.append((made.get_node("Embers") as GPUParticles3D).amount)
		made.free()
	_check("looks: pads, checkpoints, doors and liquids are LookPart scenes too, with the pieces they use, fitted (door top bar = width + 0.3, sign 0.75 over; pad ring 1.6 x radius; embers 1 per 25 m²)",
		lacking.is_empty() and fits[4] == 3.2 and fits[5] == [4.3, 6.75] and fits[6] == 24, [lacking, fits.slice(4)])

	lvl.queue_free()
	player.health = player.max_health
	_put(player, home)
	await _frames(2)
	lab._bind_scene()   # (its Hazards and Movers sections held the test level's, gone now)
