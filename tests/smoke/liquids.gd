extends "res://tests/helpers/suite.gd"
## Liquids and swimming (docs/liquids.md), on their test level (tests/levels/liquid_test.tscn):
## a pool 2.8 m deep (surface 0.2 m under the deck), a strip of waist-high water to wade
## through, and a lava patch.

const LQ_AT := Vector3(0, 900, 0)   # (out of the way of the scene's own level)


func sections() -> Array:
	return [
		section("liquids", "Water to swim and wade in, and lava (tests/levels/liquid_test.tscn)", func() -> void: await _liquid_checks()),
	]


## Keeps the last hit it was given.
class HitCatcher extends Node3D:
	var got
	func receive_hit(hit) -> void:
		got = hit


func _liquid_checks() -> void:
	var player = get_first_node_in_group("player")
	var lab = root.get_node("Lab")
	var home: Vector3 = player.global_position
	var inv: bool = player.invulnerable
	root.get_node("Fx").kill_moment.stop()   # (a kill moment left from an earlier section would still be turning your view)
	var lvl = load("res://tests/levels/liquid_test.tscn").instantiate()
	lvl.position = LQ_AT
	root.add_child(lvl)
	await _frames(3)
	lab._bind_scene()
	var at := LQ_AT
	var pool = lvl.get_node("Pool")
	var wade = lvl.get_node("Wade")
	var swim = player.swim
	var surf: float = pool.surface_y()
	var rest: float = surf - swim.FLOAT_SUBMERGE

	_check("liquids: the level counts its liquids; kinds are files (water swims, lava burns and holds you up)",
		lvl.liquids.size() == 3 and pool.kind.resource_path.ends_with("water.tres") and pool.kind.swim \
		and not lvl.get_node("Lava").kind.swim and lvl.get_node("Lava").kind.hurts() and not pool.kind.hurts() \
		and lab.has_section("Liquids") and lab.has_section("Swimming"), [lvl.liquids.size(), lab.has_section("Liquids"), lab.has_section("Swimming")])

	# Falling in: a splash, the water takes most of the fall (you don't hit the bottom 2.8 m
	# down), then you drift up and float with your eyes just above the surface.
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	var splashes0: int = pool.splashes_made
	_put(player, at + Vector3(0, 4.0, 0))
	var swam := false
	var soft := true
	var low := INF
	for i in 120:
		await physics_frame
		low = minf(low, player.global_position.y)
		if swim.swimming() and not swam:
			swam = true
			soft = player.velocity.y > -6.0
		if swam and i > 60:
			break
	for i in 180:
		await physics_frame
	var feet: float = player.global_position.y
	var eye: float = player.camera.global_position.y
	var floats: bool = absf(feet - rest) < 0.15 and eye > surf and eye < surf + 0.6 and absf(player.velocity.y) < 0.3
	_check("liquids: falling in splashes and the water softens the fall (no hitting the bottom); idle you float, eyes just above the surface",
		swam and soft and pool.splashes_made > splashes0 and low > at.y - 3.0 + 0.4 and floats and not swim._view_visible(),
		[swam, soft, pool.splashes_made - splashes0, low - at.y, feet - rest, eye - surf, player.velocity.y])

	# Under the surface: the view takes the water's colour and sounds go muffled.
	_put(player, at + Vector3(0, -2.6, 0))
	for i in 4:
		await process_frame
	var under_ok: bool = swim.eyes_under == pool and swim._view_visible() and swim._tint.color == pool.kind.under_color and swim._muffled()
	# Paused under water (pause menu, Lab): menus aren't muffled; un-paused, it's back.
	paused_tree(true)
	await process_frame
	var pause_clear: bool = not swim._muffled()
	paused_tree(false)
	for i in 3:
		await process_frame
	under_ok = under_ok and pause_clear and swim._muffled()
	_put(player, Vector3(at.x, rest, at.z))
	for i in 4:
		await process_frame
	_check("liquids: eyes under the surface tint the view in the water's colour and muffle sound; above, both go",
		under_ok and swim.eyes_under == null and not swim._view_visible() and not swim._muffled(), [under_ok, swim.eyes_under])

	# Swimming level: about swim_speed (well under running speed), staying at the surface.
	_put(player, at + Vector3(-4.5, rest - at.y, 0))
	player.rotation.y = -PI / 2.0   # (facing +x)
	Input.action_press("move_forward")
	await _frames(70)
	var sp: float = Vector2(player.velocity.x, player.velocity.z).length()
	var level_y: float = player.global_position.y
	Input.action_release("move_forward")
	_check("liquids: swimming forward is about swim_speed (slower than running) and stays at the surface",
		absf(sp - swim.swim_speed) < 0.6 and absf(level_y - rest) < 0.25 and swim.swimming(), [sp, level_y - rest])

	# Dive: look down and push forward and you go down.
	_put(player, Vector3(at.x - 4.5, rest, at.z))
	player.head.rotation.x = deg_to_rad(-50.0)
	Input.action_press("move_forward")
	await _frames(60)
	Input.action_release("move_forward")
	var dived: float = rest - player.global_position.y
	player.head.rotation.x = 0.0
	_check("liquids: look down and swim forward to dive", dived > 1.0 and swim.swimming(), dived)

	# The slam doesn't work in water (even with room under you).
	var min_h: float = player.slam.slam_min_height
	player.slam.slam_min_height = 0.3
	_put(player, Vector3(at.x, rest - 0.5, at.z))
	await _frames(2)
	var slam_wet: bool = player.slam.can_slam()
	_put(player, at + Vector3(10, 3.0, 12))
	await _frames(2)
	var slam_dry: bool = player.slam.can_slam()
	player.slam.slam_min_height = min_h
	_check("liquids: no slam in water (the same height in the air can)", not slam_wet and slam_dry, [slam_wet, slam_dry])

	# Jump at the surface pushes you up out of the water.
	var tops := []
	var jump_was := [player.jump_height, player.jump_rise_time, player.fall_gravity]
	for jump: Array in [jump_was, [6.0, 0.5, 0.7]]:   # (the second: a much heavier fall, as high out of the water all the same)
		player.jump_height = jump[0]
		player.jump_rise_time = jump[1]
		player.fall_gravity = jump[2]
		_put(player, Vector3(at.x, rest, at.z))
		await _frames(5)
		Input.action_press("jump")
		await _frames(2)
		Input.action_release("jump")
		var top_feet := -INF
		for i in 40:
			await physics_frame
			top_feet = maxf(top_feet, player.global_position.y)
		tops.append(snappedf(top_feet - surf, 0.01))
	player.jump_height = jump_was[0]
	player.jump_rise_time = jump_was[1]
	player.fall_gravity = jump_was[2]
	_check("liquids: jump at the surface leaps you up out of the water, as high however your own jump is set", tops[0] > 0.4 and absf(tops[1] - tops[0]) < 0.12, tops)

	# Climb out: swim into the edge (0.2 m over the water) and you pull yourself onto the deck.
	_put(player, at + Vector3(4.6, rest - at.y, 0))
	player.rotation.y = -PI / 2.0
	await _frames(20)
	Input.action_press("move_forward")
	var out := false
	for i in 150:
		await physics_frame
		if player.is_on_floor() and absf(player.global_position.y - at.y) < 0.1 and player.global_position.x > at.x + 6.0:
			out = true
			break
	Input.action_release("move_forward")
	_check("liquids: swim into the pool's edge and you climb out onto the deck", out, player.global_position - at)

	# Wading: waist-high water slows your walking (the kind's wade_speed, eased by depth).
	_put(player, at + Vector3(14, 0.1, 6))
	player.rotation.y = 0.0
	await _frames(5)
	Input.action_press("move_forward")
	await _frames(70)
	var wade_sp: float = Vector2(player.velocity.x, player.velocity.z).length()
	Input.action_release("move_forward")
	var want_sp: float = player.run_speed * player.wade_mult
	_check("liquids: wading through waist-high water slows you (not swimming)", player.wade_mult < 0.85 and absf(wade_sp - want_sp) < 0.4 \
		and wade_sp < player.run_speed - 1.5 and not swim.swimming() and player.is_on_floor(), [wade_sp, player.wade_mult, swim.swimming()])
	_put(player, at + Vector3(0, 0.1, 16))
	await _frames(3)
	_check("liquids: back on dry land you walk at full speed", player.wade_mult == 1.0, player.wade_mult)

	# Enemies: in deep water they float (their middle at the surface); wading slows them.
	var body = _spawn_fighter(at + Vector3(2, -2.6, 2), {}, "res://scenes/enemies/test_dummy.tscn", lvl)
	body.set_physics_process(false)   # (only its mover works here)
	var mover = load("res://scripts/enemies/movers/mover.gd").new()
	body.add_child(mover)
	for i in 240:
		await physics_frame
		mover.fall(body, 1.0 / 60.0)
		body.move_and_slide()
	var bob: float = surf - body.global_position.y
	body.queue_free()
	var liquid_cls = load("res://scripts/levels/liquids/liquid.gd")
	var slow_wet: float = liquid_cls.wade_mult(at + Vector3(14, 0, 0))
	var slow_dry: float = liquid_cls.wade_mult(at + Vector3(0, 0, 16))
	_check("liquids: enemies float in deep water (feet ~0.9 m under) and wade slower in shallow water",
		absf(bob - mover.FLOAT_DEPTH) < 0.2 and slow_wet < 0.85 and slow_dry == 1.0, [bob, slow_wet, slow_dry])

	# Enemies' paths go round deep water but straight through the wading strip.
	for i in 900:
		if lvl.nav_ready:
			break
		await physics_frame
	var map = lvl.nav.get_navigation_map()
	var in_pool: Vector3 = NavigationServer3D.map_get_closest_point(map, at + Vector3(0, -3, 0))
	var in_wade: Vector3 = NavigationServer3D.map_get_closest_point(map, at + Vector3(14, 0, 0))
	var path: PackedVector3Array = NavigationServer3D.map_get_path(map, at + Vector3(-9, 0, 0), at + Vector3(9, 0, 0), true)
	var crosses := false
	for i in path.size() - 1:
		for k in 5:
			var p: Vector3 = path[i].lerp(path[i + 1], k / 4.0) - at
			crosses = crosses or (absf(p.x) < 5.5 and absf(p.z) < 5.5)
	_check("liquids: enemies' paths go round the deep pool, through the shallow water",
		lvl.nav_ready and Vector2(in_pool.x - at.x, in_pool.z - at.z).length() > 5.0 and Vector2(in_wade.x - at.x - 14.0, in_wade.z - at.z).length() < 0.4 \
		and path.size() > 2 and not crosses, [lvl.nav_ready, in_pool - at, in_wade - at, path.size(), crosses])

	# Lava is a liquid too: it burns you, bounces you, the HUD warns (same checks as VERTIGO's).
	await _lava_field_checks("liquids test lava", lvl, at + Vector3(-14, 0.05, 0), at + Vector3(-14, 0.1, 9))
	var lava = lvl.get_node("Lava")
	# ...and it burns enemies standing in it (Lab: hurts_enemies), not when that's off.
	var es := GDScript.new()
	es.source_code = "extends CharacterBody3D\nvar hits := 0\nfunc receive_hit(h):\n\thits += 1\n"
	es.reload()
	var foe := CharacterBody3D.new()
	foe.set_script(es)
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	var fcs := CollisionShape3D.new()
	fcs.shape = cap
	fcs.position.y = 0.9
	foe.add_child(fcs)
	foe.collision_layer = 0
	foe.collision_mask = 1
	lvl.add_child(foe)
	foe.add_to_group("enemies")
	foe.global_position = at + Vector3(-14, 0.05, 2)
	for i in 30:
		await physics_frame
		foe.velocity.y -= 24.0 / 60.0
		foe.move_and_slide()
	var burned: int = foe.hits
	lab.set_value("Liquids", "hurts_enemies", false)
	foe.global_position = at + Vector3(-14, 0.05, 2)
	foe.velocity = Vector3.ZERO
	for i in 30:
		await physics_frame
		foe.velocity.y -= 24.0 / 60.0
		foe.move_and_slide()
	var spared: bool = foe.hits == burned
	lab.set_value("Liquids", "hurts_enemies", null)
	foe.queue_free()
	_check("liquids: lava burns enemies standing in it too (Lab: hurts_enemies off spares them); its HUD words come from the kind",
		burned >= 1 and spared and lava.warning_text() == "LAVA!" and lab.knob_doc("Liquids", "hurts_enemies") != "", [burned, spared])
	var catcher := HitCatcher.new()
	lvl.add_child(catcher)
	lava._hurt(catcher)
	var by_lava = catcher.got
	var lava_kind = lava.kind
	lava.kind = lava_kind.duplicate()
	lava.kind.flags = 0
	lava._cd.clear()
	lava._hurt(catcher)
	lava.kind = lava_kind
	_check("liquids: you can't dash or block your way out of lava, because its file says so (a kind without the ticks can be), not because it's called lava",
		by_lava != null and not by_lava.can_dodge() and not by_lava.can_block() and catcher.got != by_lava and catcher.got.source == "lava"
		and catcher.got.can_dodge() and catcher.got.can_block(), [by_lava, catcher.got])
	catcher.free()

	await _unaffected_checks(lvl, at, map)
	await _liquid_switch_checks(lvl, lava, at)
	await _liquid_extra_checks(lvl, at)

	# Online: a friend's splash shows on your screen.
	var w = root.get_node("Fx").world()
	var before: int = w.get_child_count() if w != null else 0
	swim.show_remote("splash", [at + Vector3(0, -0.2, 0), 1.0, Color.WHITE], lvl, at)
	var after: int = w.get_child_count() if w != null else 0
	_check("liquids: a friend falling in shows their splash here", w != null and after >= before + 2, [before, after])

	lvl.queue_free()
	await _frames(2)
	player.invulnerable = inv
	player.health = player.max_health
	player.head.rotation.x = 0.0
	_put(player, home)
	await _frames(3)
	lab._bind_scene()
	_check("liquids: when the level is gone, you're dry again", not swim.swimming() and player.wade_mult == 1.0 and not swim._view_visible(),
		[swim.swimming(), player.wade_mult])


# Damage Scale and On go for the fire lava sets you on too (and for its LAVA! warning); water wets you whatever they say.
func _liquid_switch_checks(lvl, lava, at: Vector3) -> void:
	var lab = root.get_node("Lab")
	var player = get_first_node_in_group("player")
	var wet = load("res://resources/liquids/water.tres").gives
	var burning = load("res://resources/liquids/lava.tres").gives
	var got := {}
	for row: Array in [["as it is", null, null], ["scale 0", null, 0.0], ["off", false, null]]:
		lab.set_value("Liquids", "on", row[1])
		lab.set_value("Liquids", "damage_scale", row[2])
		var hot = _lq_dummy(lvl, at + Vector3(-15, 0.1, 2), [])
		var soaked = _lq_dummy(lvl, at + Vector3(-2, -0.5, 2), [])
		var hp: float = hot.health.health
		_put(player, at + Vector3(-14, 0.05, 0))
		var warned := false
		var fire := false
		var water := false
		for i in 30:
			await physics_frame
			warned = warned or lava.danger_under_player() == 2
			fire = fire or hot.conditions.meters.has(burning) or hot.conditions.active.has(burning)
			water = water or soaked.conditions.meters.has(wet) or soaked.conditions.active.has(wet)
		got[row[0]] = [hot.health.health < hp, fire, warned, water]   # hurt, set on fire, LAVA!, wet
		hot.queue_free()
		soaked.queue_free()
		_put(player, at + Vector3(-14, 0.1, 9))
		player.conditions.clear()
		await _frames(2)
	lab.set_value("Liquids", "on", null)
	lab.set_value("Liquids", "damage_scale", null)
	_check("liquids: with Damage Scale 0 or On off lava doesn't hurt, set on fire or say LAVA!; water still makes wet",
		got["as it is"] == [true, true, true, true] and got["scale 0"] == [false, false, false, true] and got["off"] == [false, false, false, true], got)


# An enemy's data can list liquids that do nothing to it (FighterDef.unaffected_by): lava
# doesn't burn it and its paths cross lava; water doesn't float or slow it. Everyone else as
# before (the same dummy without the list burns).
func _unaffected_checks(lvl, at: Vector3, map: RID) -> void:
	var NAV = load("res://scripts/levels/level_nav.gd")
	var LQ = load("res://scripts/levels/liquids/liquid.gd")
	var lava_kind = load("res://resources/liquids/lava.tres")
	var water_kind = load("res://resources/liquids/water.tres")
	var plain = _lq_dummy(lvl, at + Vector3(-15, 0.1, 2), [])
	var proof = _lq_dummy(lvl, at + Vector3(-13, 0.1, -2), [lava_kind])
	var hp_plain: float = plain.health.health
	var hp_proof: float = proof.health.health
	await _frames(40)
	var burned: bool = plain.health.health < hp_plain
	var unhurt: bool = proof.health.health == hp_proof
	# A copy of lava made in code (other numbers for one pool) is still lava.
	var copy = lava_kind.duplicate()
	copy.set_meta("from", lava_kind.resource_path)
	_check("liquids: lava burns an enemy, but not one whose data lists lava under unaffected_by (copies of lava too)",
		burned and unhurt and LQ.unaffected(proof, copy) and not LQ.unaffected(plain, lava_kind), [burned, unhurt])

	# Its paths cross the lava; everyone else's go round it (the floor's hole there).
	var bit: int = NAV.layers_for(proof)
	var plain_bit: int = NAV.layers_for(plain)
	for i in 600:
		if lvl.nav.across_baked.get(bit, false):
			break
		await physics_frame
	var polys: int = lvl.nav.across[bit].navigation_mesh.get_polygon_count() if lvl.nav.across.has(bit) and lvl.nav.across[bit].navigation_mesh != null else -1
	var a := at + Vector3(-14, 0, -7)
	var b := at + Vector3(-14, 0, 7)
	var across := PackedVector3Array()
	for i in 120:   # (the map takes the new mesh in on one of its next updates: later under load)
		across = NavigationServer3D.map_get_path(map, a, b, true, bit)
		if across.size() >= 2:
			break
		await physics_frame
	var round_: PackedVector3Array = NavigationServer3D.map_get_path(map, a, b, true, 1)
	var widest := func(path: PackedVector3Array) -> float:
		var w := 0.0
		for p: Vector3 in path:
			w = maxf(w, absf(p.x - at.x + 14.0))
		return w
	var w_across: float = widest.call(across)
	var w_round: float = widest.call(round_)
	var reaches: bool = across.size() >= 2 and Vector2(across[-1].x - b.x, across[-1].z - b.z).length() < 0.6
	_check("liquids: an enemy lava can't hurt paths straight across the lava; everyone else's paths go round it",
		bit > 1 and plain_bit == 1 and lvl.nav.across_baked.get(bit, false) and reaches and w_across < 1.0 and w_round > 4.0,
		[bit, plain_bit, lvl.nav.across_baked.get(bit, false), reaches, w_across, w_round, across, polys])
	plain.queue_free()
	proof.queue_free()

	# Water on the list: it doesn't float (walks the pool's bottom) or wade slower.
	var diver = _lq_dummy(lvl, at + Vector3(2, -0.5, -2), [water_kind])
	var floater = _lq_dummy(lvl, at + Vector3(-2, -0.5, 2), [])
	await _frames(150)
	var d_y: float = diver.global_position.y - at.y
	var f_y: float = floater.global_position.y - at.y
	var wade_proof: float = LQ.wade_mult(at + Vector3(14, 0, 0), diver)
	var wade_plain: float = LQ.wade_mult(at + Vector3(14, 0, 0), floater)
	_check("liquids: an enemy water can't affect sinks to the bottom and wades at full speed; others float and wade slower",
		d_y < -2.6 and f_y > -1.4 and wade_proof == 1.0 and wade_plain < 0.85, [d_y, f_y, wade_proof, wade_plain])
	diver.queue_free()
	floater.queue_free()
	await _frames(2)


# A kit test dummy standing still (no brain), its data a copy listing `unaffected`.
func _lq_dummy(lvl, where: Vector3, unaffected: Array):
	var list: Array[LiquidKind] = []   # (a new list: duplicate() shares the old one)
	list.assign(unaffected)
	return _spawn_fighter(where, {"unaffected_by": list}, "res://scenes/enemies/test_dummy.tscn", lvl)


func paused_tree(on: bool) -> void:
	paused = on


# A turned liquid is where it looks (its area turns with it); lava burning a kit enemy isn't
# you hitting it (no habit learnt, it doesn't notice you, never a finisher).
func _liquid_extra_checks(lvl, at: Vector3) -> void:
	var LQ = load("res://scripts/levels/liquids/liquid.gd")
	var turned = LQ.new()
	turned.rects.assign([Rect2(-1, -4, 2, 8)])   # long along its own z
	turned.rotation.y = PI / 2.0                  # ...turned: long along the world's x
	lvl.add_child(turned)
	turned.global_position = at + Vector3(0, 0, 30)
	var along_x: bool = turned.contains(at + Vector3(3, 0, 30))
	var along_z: bool = turned.contains(at + Vector3(0, 0, 33))
	turned.queue_free()
	_check("liquids: a liquid turned in the editor is where it looks (its area turns with it)", along_x and not along_z, [along_x, along_z])
	var f = _lq_dummy(lvl, at + Vector3(0, 0.1, 22), [])
	await _frames(3)
	var habits0: Dictionary = f.habits.current().duplicate()
	f.posture.push(f.posture.max_posture * 2.0, PackedStringArray(["melee"]))   # broken: a melee hit now would be a finisher
	var hit = load("res://scripts/combat/hit_info.gd").make(5.0, Vector3.ZERO, "lava", 0, PackedStringArray(["melee"]))
	hit.kind = &"hazard"
	hit.at = f.global_position + Vector3.UP
	var fins := [0]
	f.finished.connect(func() -> void: fins[0] += 1)
	var hp0: float = f.health.health
	f.receive_hit(hit)
	var hurt: bool = f.health.health < hp0
	_check("liquids/hazards: a hazard or lava hit hurts a kit enemy but isn't yours: no habit learnt, no noticing you, no finisher",
		hurt and f.habits.current() == habits0 and f.situation != &"fight" and fins[0] == 0, [hurt, f.habits.current(), f.situation, fins[0]])
	f.queue_free()
	await _frames(2)
