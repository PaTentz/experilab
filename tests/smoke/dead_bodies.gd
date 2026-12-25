extends "res://tests/helpers/fight_suite.gd"
## Dead bodies that stay, to go on hitting (DeadBody, DeadBodyLook; docs/boss_kit.md, "Feel and dying"): Rawhide's.

const RAWHIDE := "res://scenes/enemies/beast.tscn"
const DIES := preload("res://resources/fx/kills/beast.tres")
const HERE := Vector3(0, 300, 1300)


func sections() -> Array:
	return [
		section("deadbody", "A dead body stays: limp, it loses what you hit, is opened up, and the last hit bursts it", func() -> void: await _stages_checks(_p())).on_main(),
		section("deadweapons", "Each weapon does its own to a dead body, and the living come first", func() -> void: await _weapon_checks(_p())).on_main(),
		section("deadagain", "The same fight again: no dead bodies and no blood of the last try", func() -> void: await _again_checks()).on_main(),
		section("deadsettings", "The dead body's settings each do what they say", func() -> void: await _settings_checks(_p())),
		section("deadafter", "What a dead one still does before it lies there: it runs on without its head, round what's in its way, till it's over or you hit it", func() -> void: await _after_death_checks(_p())),
		section("deadbounce", "A dead body that bounces", func() -> void: await _bounce_checks(_p())),
	]


func _bodies() -> Array:
	return DeadBodiesOf().all


func DeadBodiesOf():
	return load("res://scripts/fx/dead/dead_bodies.gd")


func _no_bodies() -> void:
	root.get_node("Fx").clear()
	await _frames(3)


## A Rawhide `gap` metres in front of you, killed (by a shot from your side at `at` on it, or by nothing in particular), and left to fall. Null: no body.
func _dead_one(player, at := Vector3(0, 1.6, 0), falls := 75, gap := 6.0):
	var f = await _beast_at(player, RAWHIDE, HERE, gap)
	f.health.health = 0.05
	_fire_bullet(player, f.global_position + at + Vector3(0, 0, 3), Vector3.FORWARD, 10.0)
	await _until(func() -> bool: return f.health.is_dead, 30)
	await _until(func() -> bool: return not _bodies().is_empty(), 60)
	await _frames(falls)
	return _bodies().back() if not _bodies().is_empty() else null


## A shot of the gun in your hands at the middle of this piece of it, from up beside it.
func _shoot(player, piece, damage := 10.0) -> void:
	var from := _clear_way(player, piece)
	_fire_bullet(player, from, from.direction_to(piece.middle()), damage)


## Two metres off, from where nothing else of it is in the way to the middle of this piece.
func _clear_way(player, piece) -> Vector3:
	var from := Vector3.ZERO
	for i in 96:   # (round it, from flat to nearly straight above)
		from = piece.middle() + Vector3(0, sin(0.35 + 0.3 * (i / 24)), cos(0.35 + 0.3 * (i / 24))).rotated(Vector3.UP, TAU * i / 24.0) * 2.0
		if _hits_first(player, from, piece):
			break
	return from


## A shot from there at the middle of this piece hits it, and not something else of the body.
func _hits_first(player, from: Vector3, piece) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, piece.middle(), 1 << 7)
	return player.get_world_3d().direct_space_state.intersect_ray(q).get("collider") == piece


## The first piece called one of these that still hangs on it and that you can hit (it may lie on its own arm: then what's on top gets the shot). Null: none.
func _in_sight(player, b, names: Array):
	for called: String in names:
		for p in b.pieces:
			if p.called == called and p.on != null and _hits_first(player, _clear_way(player, p), p):
				return p
	return null


func _hanging(b) -> int:
	return b.pieces.filter(func(p) -> bool: return p.on != null).size()


func _fastest(b) -> float:
	return b.pieces.map(func(p) -> float: return p.linear_velocity.length()).max()


func _lowest_and_highest(b) -> Array:
	var ys: Array = b.pieces.map(func(p) -> float: return p.middle().y - HERE.y)
	return [snappedf(ys.min(), 0.01), snappedf(ys.max(), 0.01)]


func _stages_checks(player) -> void:
	var fx = root.get_node("Fx")
	var floor_box = _test_box(HERE + Vector3(0, -0.5, 0), Vector3(120, 1, 120))
	await _no_bodies()
	player.invulnerable = true

	# Killed: it's still there, in one piece, and it goes limp.
	var kills_were: int = fx.kills.pieces.size()
	var b = await _dead_one(player, Vector3(0, 1.6, 0), 0)
	var stood: Array = _lowest_and_highest(b) if b != null else [0, 0]
	await _frames(60)
	var speed := func() -> float: return _fastest(b)
	if b != null:
		await _until(func() -> bool: return speed.call() < 0.5, 150)
	if b == null or not is_instance_valid(b):
		_check("dead body: Rawhide's stays when it dies", false, "no body")
		floor_box.queue_free()
		return
	var lies: Array = _lowest_and_highest(b)
	var slowest: float = _fastest(b)
	var counts: bool = get_nodes_in_group("enemies").all(func(e) -> bool: return e.global_position.distance_to(HERE) > 20.0 or not _combat().can_hurt(e))
	_check("dead body: Rawhide's stays when it dies, all of it hanging together; it goes limp, drops to the floor and lies still; it's no enemy any more",
		b.pieces.size() == 13 and _hanging(b) >= 11 and stood[1] > 1.6 and lies[1] < 1.35 and lies[0] > -0.1 and slowest < 1.0 and counts and fx.kills.pieces.size() == kills_were,
		[b.pieces.size(), _hanging(b), stood, lies, snappedf(slowest, 0.01), counts, fx.kills.pieces.size() - kills_were])

	# Every hit: blood, a jerk, and what you hit comes off. After 3 it's opened up, the 8th bursts it.
	var rows := []
	var arms := ["ForearmR", "ForearmL", "ArmR", "ArmL"]
	var legs := ["ShinL", "ShinR", "ThighL", "ThighR"]
	var shots := [arms, legs, ["Chest"], arms, legs, ["Chest"], ["Chest"], ["Chest"]]
	var before: ArrayMesh = b.pieces.filter(func(p) -> bool: return p.called == "Chest")[0].skins[0].mesh
	var burst_at := 0
	for i in shots.size():
		var target = _in_sight(player, b, shots[i]) if shots[i].size() > 1 else b.pieces.filter(func(p) -> bool: return p.called == shots[i][0])[0]
		if target == null:
			rows.append({"what": "nothing in sight of %s" % [shots[i]], "jerk": 0.0, "drops": 0, "off": false, "hits": b.hits, "open": b.is_open})
			continue
		var was := {"hangs": _hanging(b), "blood": fx.blood.landed, "on": target.on != null, "went": target.linear_velocity}
		_shoot(player, target)
		await physics_frame
		var blood_out: int = fx.blood.flying()
		await physics_frame
		if not is_instance_valid(b) or b.is_queued_for_deletion():
			burst_at = i + 1
			break
		rows.append({"what": target.called, "jerk": snappedf((target.linear_velocity - was["went"]).length(), 0.1), "drops": blood_out, "off": was["on"] and target.on == null,
			"hits": snappedf(b.hits, 0.01), "open": b.is_open})
		await _frames(25)
	var limbs := rows.filter(func(r: Dictionary) -> bool: return r["what"] != "Chest")
	_check("dead body: every shot jerks it and throws blood, more each time; an arm or a leg you hit comes off, the chest doesn't",
		rows.size() == 7 and rows.all(func(r: Dictionary) -> bool: return r["drops"] > 15 and r["jerk"] > (0.4 if r["what"] == "Chest" else 2.0))
		and limbs.size() == 4 and limbs.all(func(r: Dictionary) -> bool: return r["off"]) and rows.filter(func(r: Dictionary) -> bool: return r["what"] == "Chest" and r["off"]).is_empty(), rows)
	_check("dead body: the 3rd hit opens it up (ribs and guts), the 8th bursts it", rows.size() == 7 and not rows[1]["open"] and rows[2]["open"] and burst_at == 8, [burst_at, rows.map(func(r: Dictionary) -> bool: return r["open"])])
	var lumps: int = fx.kills.pieces.filter(func(p) -> bool: return is_instance_valid(p)).size()
	await _frames(20)
	var stains: int = fx.blood.pools.filter(func(p) -> bool: return is_instance_valid(p)).size()
	await _until(func() -> bool: return fx.kills.pieces.all(func(p) -> bool: return not is_instance_valid(p)), 400)
	_check("dead body: the last hit is the big splatter: lumps fly, and only the stain is left",
		_bodies().is_empty() and not is_instance_valid(b) and lumps >= 12 and stains >= 1 and fx.blood.landed > 100
		and fx.kills.pieces.all(func(p) -> bool: return not is_instance_valid(p)), [_bodies().size(), lumps, stains, fx.blood.landed])

	# Opened up it's another mesh, with guts hanging out of it.
	b = await _dead_one(player)
	var chest = b.pieces.filter(func(p) -> bool: return p.called == "Chest")[0]
	var closed: bool = chest.skins[0].mesh == before and b._guts.is_empty()
	b.open_up(Vector3.FORWARD)
	await _frames(30)
	_check("dead body: opened up, its chest is the open one, and its guts hang out",
		closed and chest.skins[0].mesh == DIES.body.opened["Chest"] and b._guts.size() == 7 and b._guts.all(func(g) -> bool: return g.global_position.distance_to(b.first.global_position) < 3.0),
		[closed, chest.skins[0].mesh.resource_path, b._guts.size()])

	# You run straight through it, as fast as with nothing there; so does an enemy (neither collides with it).
	var far := {}
	for there: bool in [true, false]:
		if not there:
			await _no_bodies()
		_put(player, HERE + Vector3(0, 0.05, 5))
		player.rotation.y = 0.0
		Input.action_press("move_forward")
		player.velocity = Vector3(0, 0, -15)
		var close := INF
		for i in 45:
			await physics_frame
			if there:
				close = minf(close, b.nearest_piece(player.global_position).nearest(player.global_position).distance_to(player.global_position))
		Input.action_release("move_forward")
		far[there] = [snappedf(player.global_position.z - HERE.z, 0.001), snappedf(close, 0.01) if there else 0.0]
	_check("dead body: you run straight through it, not one bit slower", far[true][1] < 0.5 and far[true][0] < -2.0 and absf(far[true][0] - far[false][0]) < 0.01, far)
	floor_box.queue_free()
	await _no_bodies()


func _weapon_checks(player) -> void:
	var fx = root.get_node("Fx")
	var floor_box = _test_box(HERE + Vector3(0, -0.5, 0), Vector3(160, 1, 160))
	await _no_bodies()
	player.invulnerable = true

	# The sword, really swung: it's sliced where the blade goes.
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	var b = await _dead_one(player)
	_stand_over(player, b)
	await _frames(20)
	_aim_at(player, b.first.middle())
	var were: int = b.pieces.size()
	player.sword.slash()
	await _until(func() -> bool: return not player.sword.swinging(), 90)
	await _frames(10)
	_check("dead body, the sword: one slash is one hit and slices it in more pieces", is_instance_valid(b) and is_equal_approx(b.hits, 1.0) and b.pieces.size() > were + 1,
		[b.hits if is_instance_valid(b) else -1.0, were, b.pieces.size() if is_instance_valid(b) else 0])
	await _no_bodies()

	# The hit that opens it up is a cut: each half of what was cut is an open one.
	b = await _dead_one(player)
	_stand_over(player, b)
	await _frames(20)
	_aim_at(player, b.first.middle())
	b.hits = DIES.body.hits_to_open - 1.0
	player.sword.slash()
	await _until(func() -> bool: return not player.sword.swinging(), 90)
	await _frames(15)
	var halves: Array = b.pieces.filter(func(p) -> bool: return DIES.body.opened.has(p.called)) if is_instance_valid(b) else []
	var opened := halves.filter(func(p) -> bool: return p.skins[0].get_surface_override_material(0) == b.flesh and not p.skins.any(func(s) -> bool: return s.has_meta(&"inside")) and not p.cutting)
	_check("dead body, the sword: opened up by a cut, both halves of its chest or belly are open", is_instance_valid(b) and b.is_open and halves.size() > DIES.body.opened.size() and opened.size() == halves.size(),
		[b.is_open if is_instance_valid(b) else false, halves.map(func(p) -> String: return p.called), opened.size()])
	await _no_bodies()

	# Right at your feet, looking down on it: it's no floor the blade bounces off.
	b = await _dead_one(player)
	_stand_over(player, b, 0.9)
	await _frames(20)
	_aim_at(player, b.first.middle())
	var clang := [0]
	var heard := func() -> void: clang[0] += 1
	player.sword.clanged.connect(heard)
	player.sword.slash()
	await _until(func() -> bool: return not player.sword.swinging(), 90)
	player.sword.clanged.disconnect(heard)
	_check("dead body, the sword: right at your feet it's cut, the blade doesn't bounce off the floor under it", is_instance_valid(b) and is_equal_approx(b.hits, 1.0) and clang[0] == 0, [b.hits if is_instance_valid(b) else -1.0, clang])
	await _no_bodies()

	# Killed by the sword: it's cut through at once.
	var f = await _beast_at(player, RAWHIDE, HERE, 3.2)
	f.health.health = 0.05
	_aim_at(player, f.global_position + Vector3.UP * 1.5)
	player.sword.slash()
	await _until(func() -> bool: return not _bodies().is_empty(), 90)
	await _frames(40)
	_check("dead body, killed by the sword: it falls cut in two (or more), and that's no hit yet", _bodies().size() == 1 and _bodies()[0].pieces.size() > 13 and is_zero_approx(_bodies()[0].hits),
		[_bodies().size(), _bodies()[0].pieces.size() if not _bodies().is_empty() else 0])
	await _no_bodies()

	# The fist: it flies the way you look, and splats on the wall.
	b = await _dead_one(player)
	var wall = _test_box(b.first.middle() + Vector3(0, 3, -7), Vector3(20, 8, 1))
	_stand_over(player, b)
	await _frames(5)
	_aim_at(player, b.first.middle())
	var from: Vector3 = b.first.global_position
	player.fist.punch()
	await _frames(2)
	var thrown: Array = b.pieces.filter(func(p) -> bool: return p.linear_velocity.dot(Vector3.FORWARD) > 8.0)
	var hits_then: float = b.hits
	var thrown_one := [b]
	await _until(func() -> bool: return not is_instance_valid(thrown_one[0]) or thrown_one[0].is_open, 120)
	var open: bool = is_instance_valid(b) and b.is_open
	var flew: float = from.distance_to(b.first.global_position) if is_instance_valid(b) else 0.0
	_check("dead body, the fist: a punch sends all of it flying the way you look, and it splats open on the wall", is_equal_approx(hits_then, 1.0) and thrown.size() >= 10 and open and flew > 3.0,
		[hits_then, thrown.size(), open, snappedf(flew, 0.1)])
	if is_instance_valid(b):
		await _frames(40)
		var there: Vector3 = b.first.middle()
		_put(player, there + Vector3(0, 0, 2.0) * Vector3(1, 0, 1) + Vector3(0, HERE.y + 0.05 - there.y, 0))
		await _frames(5)
		_aim_at(player, b.first.middle())
		player.fist.punch()
		var it := [b]
		await _until(func() -> bool: return not is_instance_valid(it[0]), 90)
	_check("dead body, the fist: open already, the next splat bursts it", not is_instance_valid(b) and _bodies().is_empty(), _bodies().size())
	wall.free()
	await _no_bodies()

	# Two of them: the punch is for the one you look at, not the one that died first. Thrown at someone alive it splats, but leaves no stain in the air.
	var first_one = await _dead_one(player)
	b = await _dead_one(player)
	var beside: Vector3 = b.first.middle() + Vector3(1.6, 0, 0) - first_one.first.middle()
	for p in first_one.pieces:
		p.global_position += beside
	await _frames(20)
	_stand_over(player, b)
	await _frames(5)
	_aim_at(player, b.first.middle())
	var way: Vector3 = ((b.first.middle() - player.global_position) * Vector3(1, 0, 1)).normalized()
	var in_way := []   # (side by side, across the way it flies: it can't tumble past them)
	for side: float in [-1.3, 0.0, 1.3]:
		in_way.append(_spawn_fighter(b.first.middle() * Vector3(1, 0, 1) + Vector3(0, HERE.y, 0) + way * 3.5 + way.cross(Vector3.UP) * side, {"max_health": 5000.0}))
	await _frames(3)
	fx.blood.clear()
	var both_near: bool = [first_one, b].all(func(d) -> bool: return d.nearest_piece(player.camera.global_position).nearest(player.camera.global_position).distance_to(player.camera.global_position) < player.fist.reach)
	player.fist.punch()
	await _frames(2)
	var which := [first_one.hits, b.hits]
	var stuck := [0]
	for i in 60:
		await physics_frame
		for d in fx.blood.pools:
			if is_instance_valid(d) and d.global_position.y > HERE.y + 0.7:   # (a stain on a wall: there is none here)
				stuck[0] += 1
	_check("dead body, the fist: of two in reach it's the one you look at", both_near and which == [0.0, 1.0], [both_near, which])
	_check("dead body thrown at someone alive: it splats open on them, and no stain hangs in the air", (not is_instance_valid(b) or b.is_open) and stuck[0] == 0, stuck)
	await _crowd_free(in_way)
	await _no_bodies()

	# A blast of pellets on one loose arm, all in one step: it goes to lumps, and that's the end of it (it once hung the game).
	b = await _dead_one(player)
	var arm = _in_sight(player, b, ["ForearmL", "ForearmR"])
	b._comes_off(arm)
	await _frames(40)
	var pellets = load("res://scripts/weapons/gun/gun_shot.gd").new()
	pellets.damage = 3.0
	var over := _clear_way(player, arm)
	for i in 10:
		_gun_bullets().fire(player.gun, over, over.direction_to(arm.middle()), pellets)
	var gone_arm: bool = arm.is_queued_for_deletion() and not b.pieces.has(arm)
	_check("dead body: ten pellets of one blast on one loose arm: it goes to lumps, one hit", gone_arm and is_equal_approx(b.hits, 1.0) and fx.kills.pieces.size() >= 3 and fx.kills.pieces.size() <= 6, [gone_arm, b.hits, fx.kills.pieces.size()])
	await _no_bodies()

	# A shot that flies on after the body it went through is gone still hits the next one; with its side too.
	b = await _dead_one(player)
	var gone_one := Node3D.new()
	var been: Array = [gone_one]
	gone_one.free()
	var m: Vector3 = b.first.middle()
	var top := Vector3.DOWN * INF   # (the highest corner of it)
	for p in b.pieces:
		for i in 8:
			var corner: Vector3 = p.global_transform * p.box.get_endpoint(i)
			if corner.y > top.y:
				top = corner
	var past := top.y - m.y
	var fly := PackedVector3Array([top + Vector3(0, 0.2, 3), top + Vector3(0, 0.2, -3)])
	DeadBodiesOf().shot(player.get_world_3d(), fly, fly[1], func(_d: float) -> float: return 10.0, player, 77, been, 0.0)
	var thin: float = b.hits
	DeadBodiesOf().shot(player.get_world_3d(), fly, fly[1], func(_d: float) -> float: return 10.0, player, 77, been, 0.35)
	_check("dead body: a wide shot hits what it only touches with its side, whatever became of the ones it went through before", is_zero_approx(thin) and is_equal_approx(b.hits, 1.0) and been.has(b), [thin, b.hits, snappedf(past, 0.01)])
	await _no_bodies()

	# Your grenade: through it and blown up beside it is one hit, and with Dead Bodies Heal on it heals as on a living one.
	b = await _dead_one(player)
	player.healing.dead_bodies_heal = true
	player.health = 40.0
	m = b.first.middle()
	load("res://scripts/projectiles/shot.gd").fire_yours(load("res://resources/weapons/rifle/grenade_shot.tres"), player, null, m + Vector3(0, 2.5, 0), Vector3.DOWN)
	await _until(func() -> bool: return b.hits > 0.0 and b.pieces.size() - _hanging(b) > 6, 60)
	await _frames(3)
	_check("dead body, your grenade: one hit in all, it's torn apart, and it heals if dead bodies heal", is_equal_approx(b.hits, 1.0) and b.pieces.size() - _hanging(b) > 6 and player.health > 41.0,
		[b.hits, b.pieces.size() - _hanging(b), player.health])
	player.healing.dead_bodies_heal = false
	player.health = player.max_health
	await _no_bodies()

	# The sword's dive is a slam and a cut in one: one hit, thrown up once.
	b = await _dead_one(player)
	var dives: bool = player.sword.st.plunge
	player.sword.st.plunge = true
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	_put(player, Vector3(b.first.middle().x, HERE.y + 6.0, b.first.middle().z + 0.8))
	player.velocity = Vector3.ZERO
	player.head.rotation.x = -1.2
	await _frames(2)
	were = b.pieces.size()
	player.sword.slash()
	var dived: bool = player.sword.swing.diving
	await _until(func() -> bool: return b.hits > 0.0, 60)
	await _frames(1)
	var rose: float = b.pieces.map(func(p) -> float: return p.linear_velocity.y).max()
	await _frames(20)
	_check("dead body, the sword's dive: one hit, sliced, and thrown up no higher than by a slam", dived and is_instance_valid(b) and is_equal_approx(b.hits, 1.0) and b.pieces.size() > were and rose > 3.0 and rose < 14.0,
		[dived, b.hits if is_instance_valid(b) else -1.0, were, b.pieces.size() if is_instance_valid(b) else 0, snappedf(rose, 0.1)])
	player.sword.st.plunge = dives
	player.head.rotation.x = 0.0
	await _no_bodies()

	# An explosion: torn apart, thrown away from it.
	b = await _dead_one(player)
	var at: Vector3 = b.first.middle() + Vector3(0, -0.2, 1.0)
	DeadBodiesOf().blasted(at, 5.0)
	await _frames(2)
	var loose: int = b.pieces.size() - _hanging(b)
	var away: int = b.pieces.filter(func(p) -> bool: return p.linear_velocity.dot(p.middle() - at) > 2.0).size()
	_check("dead body, an explosion: it's torn apart and thrown", b.pieces.size() == 13 and loose >= 12 and away >= 10 and is_equal_approx(b.hits, 1.0), [b.pieces.size(), loose, away, b.hits])
	await _no_bodies()

	# A slam next to it throws it up off the floor.
	b = await _dead_one(player)
	_put(player, HERE + Vector3(b.first.middle().x - HERE.x, 5.0, b.first.middle().z - HERE.z + 1.5))
	player.velocity = Vector3.ZERO
	await _frames(2)
	player.slam.start()
	await _until(func() -> bool: return b.hits > 0.0, 60)
	var up: Array = b.pieces.map(func(p) -> float: return snappedf(p.linear_velocity.y, 0.1))
	_check("dead body, a slam: it's thrown up off the floor", is_equal_approx(b.hits, 1.0) and up.max() > 4.0, [b.hits, up])
	await _no_bodies()

	# The living first: a bullet goes through the dead one into whoever stands behind it; a punch with both in reach is the living one's.
	b = await _dead_one(player)
	var dummy = _spawn_fighter(b.first.middle() * Vector3(1, 0, 1) + Vector3(0, HERE.y, -4), {"max_health": 5000.0})
	await _frames(3)
	var start: Vector3 = b.first.middle() + Vector3(0, 0.25, 4)
	var hp: float = dummy.health.health
	_fire_bullet(player, start, start.direction_to(b.first.middle()), 10.0)
	await _frames(2)
	var both := [snappedf(hp - dummy.health.health, 0.1), b.hits]
	dummy.global_position = b.first.middle() * Vector3(1, 0, 1) + Vector3(0.3, HERE.y, 0.2)
	_stand_over(player, b, 1.8)
	await _frames(5)
	_aim_at(player, b.first.middle())
	hp = dummy.health.health
	var dead_hits: float = b.hits
	player.fist.punch()
	await _frames(12)
	_check("dead body: the living come first: a bullet hits both, a punch only the one alive", both[0] > 1.0 and both[1] > 0.9 and hp - dummy.health.health > 1.0 and is_equal_approx(b.hits, dead_hits),
		[both, snappedf(hp - dummy.health.health, 0.1), b.hits - dead_hits])
	await _crowd_free([dummy])
	floor_box.queue_free()
	await _no_bodies()


func _again_checks() -> void:
	await _switch_mode(Modes.id_for_key("beast"), 20)
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	run.fight.main_fighter().health.take_damage(99999.0, player.global_position, false)
	await _until(func() -> bool: return not _bodies().is_empty(), 60)
	await _frames(90)
	var there := [_bodies().size(), root.get_node("Fx").blood.pools.size()]
	run.fight.retry()
	await _frames(5)
	_check("dead body: the same fight again starts with none, and no blood", there[0] >= 1 and there[1] >= 1 and _bodies().is_empty() and root.get_node("Fx").blood.pools.is_empty(), [there, _bodies().size(), root.get_node("Fx").blood.pools.size()])


## You stand in front of it, close enough to punch.
func _stand_over(player, b, gap := 2.0) -> void:
	var m: Vector3 = b.first.middle()
	_put(player, Vector3(m.x, HERE.y + 0.05, m.z + gap))
	player.velocity = Vector3.ZERO


func _settings_checks(player) -> void:
	var fx = root.get_node("Fx")
	var floor_box = _test_box(HERE + Vector3(0, -0.5, 0), Vector3(120, 1, 120))
	await _no_bodies()
	player.invulnerable = true
	var look = DIES.body
	var was := {}
	for s: String in ["enabled", "stay_time", "sink_time", "hits_to_burst", "hits_to_open", "part_off_damage", "blood", "pool_size", "farthest", "longest_fall"]:
		was[s] = look.get(s)

	# Off: it dies as it did: no body, it breaks up.
	look.enabled = false
	fx.kills.pieces.clear()
	var b = await _dead_one(player, Vector3(0, 1.6, 0), 0)
	var broke: int = fx.kills.pieces.size()
	look.enabled = true
	var on = await _dead_one(player, Vector3(0, 1.6, 0), 10)
	_check("dead body switched off: it dies as it did before (it breaks up at once, nothing stays); on: it stays", b == null and broke >= 8 and on != null, [b, broke, on])
	await _no_bodies()

	# Left alone it sinks after Stay Time; a hit starts that anew.
	look.stay_time = 2.0
	look.sink_time = 0.5
	b = await _dead_one(player, Vector3(0, 1.6, 0), 90)
	_shoot(player, b.first)
	await _frames(60)
	var still: bool = is_instance_valid(b) and _bodies().has(b)
	await _frames(70)
	var sinking: bool = not _bodies().has(b)
	await _frames(40)
	_check("Stay Time: left alone it sinks away after it, counted from your last hit", still and sinking and not is_instance_valid(b), [still, sinking, is_instance_valid(b)])
	look.stay_time = was["stay_time"]
	look.sink_time = was["sink_time"]

	# How many hits, and how much damage takes a part off.
	look.hits_to_burst = 2.0
	look.hits_to_open = 1.0
	b = await _dead_one(player)
	_shoot(player, b.first)
	await _frames(3)
	var opened: bool = b.is_open
	_shoot(player, b.first)
	await _frames(3)
	var gone: bool = not is_instance_valid(b)
	look.hits_to_burst = was["hits_to_burst"]
	look.hits_to_open = was["hits_to_open"]
	look.part_off_damage = 25.0
	b = await _dead_one(player)
	var arm = _in_sight(player, b, ["ForearmL", "ForearmR", "ShinL", "ShinR"])
	var held := []
	for i in 3:
		_shoot(player, arm)
		await _frames(12)
		held.append(arm.on != null)
	look.part_off_damage = was["part_off_damage"]
	_check("Hits To Open, Hits To Burst and Part Off Damage: 1, 2 and 25", opened and gone and held == [true, true, false], [opened, gone, held])

	# A weak bullet is a part of a hit; a whole blast of pellets is one.
	await _no_bodies()
	b = await _dead_one(player)
	_shoot(player, b.first, 2.5)
	await _frames(3)
	var weak: float = b.hits
	var s = load("res://scripts/weapons/gun/gun_shot.gd").new()
	s.damage = 5.0
	for i in 6:
		var from: Vector3 = b.first.middle() + Vector3(0, 1.5, 2.0)
		_gun_bullets().fire(player.gun, from, from.direction_to(b.first.middle() + Vector3(0.02 * i, 0, 0)), s)
	await _frames(3)
	_check("dead body: a quarter of a shot's damage is a quarter of a hit, all the pellets of one blast are one hit", is_equal_approx(weak, 0.25) and is_equal_approx(b.hits, 1.25), [weak, b.hits])

	# No more than Max Dead Bodies: the oldest sinks. No blood at 0.
	await _no_bodies()
	var most: int = fx.max_dead_bodies
	fx.max_dead_bodies = 2
	var three := []
	for i in 3:
		three.append(await _dead_one(player, Vector3(0, 1.6, 0), 50))
	_check("Max Dead Bodies: one more than that, and the oldest sinks away", _bodies() == [three[1], three[2]], _bodies().size())
	await _until(func() -> bool: return three[2].is_down, 200)
	for p in three[1].pieces:   # (the oldest flies again: the one after it lies there, so that one goes)
		p.linear_velocity = Vector3.UP * 25.0
	await _frames(20)
	var flies: bool = not three[1].is_down and three[2].is_down
	var fourth = await _dead_one(player, Vector3(0, 1.6, 0), 5)
	_check("Max Dead Bodies: one that still flies stays, the oldest that lies there goes", flies and _bodies() == [three[1], fourth], [flies, _bodies().map(func(x) -> int: return three.find(x))])
	fx.max_dead_bodies = most
	await _no_bodies()
	look.blood = 0.0
	b = await _dead_one(player)
	var dry: int = fx.blood.landed + fx.blood.flying()
	_shoot(player, b.first)
	await _frames(20)
	dry = fx.blood.landed + fx.blood.flying() - dry
	var stains: int = fx.blood.pools.size()
	look.blood = was["blood"]
	_shoot(player, b.first)
	await _frames(20)
	_check("Blood 0: none at all, no pool either", dry == 0 and stains == 0 and fx.blood.landed + fx.blood.flying() > 5, [dry, stains, fx.blood.landed])

	# Blood goes along with what moves: a drop's mark and a pool on a floor that slides 3 m; hidden, that floor's blood is gone.
	await _no_bodies()
	var slides := AnimatableBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(6, 1, 6)
	slides.add_child(shape)
	slides.sync_to_physics = false
	root.add_child(slides)
	slides.global_position = HERE + Vector3(30, 2, 0)
	slides.reset_physics_interpolation()
	await _frames(3)
	fx.bleed(slides.global_position + Vector3.UP * 1.2, Vector3.DOWN, 30, 4.0, Color.DARK_RED)
	var pool = fx.blood.pool(slides.global_position + Vector3.UP * 0.5, 2.0, 0.1, Color.DARK_RED, slides)
	await _frames(30)
	var mid := func() -> Vector3:
		var sum := Vector3.ZERO
		for w: Transform3D in fx.blood._where:
			sum += w.origin / fx.blood._where.size()
		return sum
	var marks: int = fx.blood._where.size()
	var before_: Vector3 = mid.call()
	slides.global_position += Vector3(3, 0, 0)
	await _frames(4)
	var went: Vector3 = mid.call() - before_
	var rode: bool = pool.get_parent() == slides
	slides.visible = false
	await _frames(3)
	_check("blood on a floor that moves goes along with it, and is gone when that floor is", marks > 10 and went.distance_to(Vector3(3, 0, 0)) < 0.01 and rode and fx.blood._rides.is_empty(), [marks, went, rode, fx.blood._rides.size()])
	slides.queue_free()
	# The same on one of the endless hall's own blocks: out of the floor, bled on, back in.
	var parts := [{"xf": Transform3D(Basis.IDENTITY, Vector3(0, 1, 0)), "mesh": BoxMesh.new(), "shape": BoxShape3D.new(), "surface": null, "mat": null}]
	parts[0]["shape"].size = Vector3(6, 2, 6)
	parts[0]["mesh"].size = Vector3(6, 2, 6)
	var hall := Node3D.new()
	root.add_child(hall)
	hall.global_position = HERE + Vector3(40, 0, 0)
	var block = load("res://scripts/levels/layouts/layout_block.gd").of(parts, AABB(Vector3(-10, 0, -10), Vector3(20, 12, 20)))
	hall.add_child(block)
	block.go(true, 0.1)
	await _until(func() -> bool: return block.stands(), 60)
	await _frames(3)
	fx.blood.clear()
	fx.bleed(hall.global_position + Vector3.UP * 2.7, Vector3.DOWN, 30, 4.0, Color.DARK_RED)
	await _frames(30)
	var on_block: int = fx.blood._where.size()
	var high_up: float = mid.call().y - hall.global_position.y
	block.go(false, 0.5)
	await _frames(20)
	var on_its_way: float = mid.call().y - block.global_position.y
	var part_way: bool = block.moving() and block.global_position.y < hall.global_position.y - 1.0
	await _until(func() -> bool: return not block.visible, 60)
	await _frames(3)
	_check("blood on a block of the endless hall sinks with it, and is gone when it is", on_block > 10 and absf(high_up - 2.0) < 0.1 and part_way and absf(on_its_way - 2.0) < 0.25 and fx.blood._rides.is_empty(),
		[on_block, snappedf(high_up, 0.01), part_way, snappedf(on_its_way, 0.01), fx.blood._rides.size()])
	# Bled on while it comes up fast: a drop sees where it lands a moment before it does, and lands on it where it is by then.
	fx.blood.clear()
	block.go(true, 0.5)
	await _frames(6)
	var off := 0.0
	var on_it := 0
	for i in 5:
		fx.bleed(block.global_position + Vector3.UP * 3.2, Vector3.DOWN, 20, 6.0, Color.DARK_RED, 0.1)
		await _frames(4)
	var still_moves: bool = block.moving()
	await _until(func() -> bool: return block.stands() and not block.moving(), 60)
	await _frames(40)
	for w: Transform3D in fx.blood._where:
		var local: Vector3 = w.origin - hall.global_position
		if local.y > 0.5:   # (not the floor beside it)
			on_it += 1
			off = maxf(off, absf(local.y - 2.012))
	_check("blood on a block that comes up fast lies on it, not beside it", still_moves and on_it > 30 and off < 0.03, [still_moves, on_it, snappedf(off, 0.01)])
	hall.queue_free()

	# A wall that ends 2 m over the floor: what runs down it stops at its edge.
	fx.blood.clear()
	var short_wall := _test_box(HERE + Vector3(50, 4, 0), Vector3(0.4, 4, 8))
	await _frames(3)
	for i in 6:
		fx.bleed(HERE + Vector3(48.5, 2.5, i - 3.0), Vector3(1, 0.15, 0), 40, 9.0, Color.DARK_RED, 0.15)
	await _frames(40)
	var lowest := INF
	var on_wall := 0
	for w: Transform3D in fx.blood._where:
		if absf(w.origin.x - HERE.x - 49.8) < 0.05 and w.origin.y > HERE.y + 0.1:   # (not the floor under it)
			on_wall += 1
			lowest = minf(lowest, w.origin.y - absf(w.basis.y.y) * 0.5 - HERE.y)
	_check("blood that runs down a wall stops where the wall does", on_wall > 60 and lowest < 2.1 and lowest > 1.74, [on_wall, snappedf(lowest, 0.01)])
	short_wall.queue_free()

	# Max Blood Drops: never more in the air.
	var drops: int = fx.max_blood_drops
	fx.max_blood_drops = 100
	fx.bleed(HERE + Vector3.UP * 5.0, Vector3.UP, 300, 5.0, Color.DARK_RED)
	var up: int = fx.blood.flying()
	fx.max_blood_drops = drops
	fx.bleed(HERE + Vector3.UP * 5.0, Vector3.UP, 300, 5.0, Color.DARK_RED)
	_check("Max Blood Drops: 100 of 300 at 100, all of them as it comes", up == 100 and fx.blood.flying() == 300, [up, fx.blood.flying(), drops])

	# Killed in the middle of a leap, it flies on.
	await _no_bodies()
	var leaps = await _beast_at(player, RAWHIDE, HERE, 9.0)
	leaps.health.health = 0.05
	leaps.velocity = Vector3(6, 4, 0)
	_fire_bullet(player, leaps.global_position + Vector3(0, 1.6, 3), Vector3.FORWARD, 10.0)
	await _until(func() -> bool: return not _bodies().is_empty(), 60)
	await _frames(2)
	var on_it_goes: float = _bodies()[0].first.linear_velocity.x if not _bodies().is_empty() else 0.0
	_check("dead body: killed in the middle of a leap it flies on that way", on_it_goes > 3.0, on_it_goes)

	# As hard as from 60 m up, turning over, onto a floor of 20 cm: it splats on it, none of it goes through.
	await _no_bodies()
	var thin := _test_box(HERE + Vector3(-40, 9.9, 0), Vector3(20, 0.2, 20))
	var deepest := INF
	var lands := 0
	for i in 4:
		var falls = await _dead_one(player)
		for p in falls.pieces:
			p.global_position += Vector3(-40, 14, 0)
			p.last = Vector3.INF
			p.linear_velocity = Vector3.DOWN * 48.0 + Vector3(i, 0, 1).cross(p.middle() - falls.first.middle()) * 3.0
		await _frames(50)
		lands += int(falls.is_open)
		for p in falls.pieces:
			deepest = minf(deepest, p.middle().y - HERE.y - 10.0)
		await _no_bodies()
	_check("dead body: a hard fall onto a thin floor splats it open, and none of it goes through", lands == 4 and deepest > 0.0, [lands, snappedf(deepest, 0.01)])
	thin.queue_free()
	# Pressed into the floor (a block of the endless hall sliding down beside it did that): it comes back out on top.
	var pressed = await _dead_one(player)
	var low := func() -> float: return pressed.pieces.map(func(p) -> float: return p.middle().y - HERE.y).min()
	var lay: float = low.call()
	for p in pressed.pieces:
		p.sleeping = false
	await _frames(2)
	for p in pressed.pieces:
		p.global_position.y -= 0.9
	var sunk: float = low.call()
	await _frames(30)
	_check("dead body: pressed into the floor it comes back out", lay > 0.0 and sunk < -0.5 and low.call() > 0.0, [snappedf(lay, 0.01), snappedf(sunk, 0.01), snappedf(low.call(), 0.01)])
	await _no_bodies()

	# Thrown off where there's nothing: it has an end, by distance and by time.
	var ends := {}
	for by: String in ["farthest", "longest_fall"]:
		await _no_bodies()
		b = await _dead_one(player)
		look.set(by, 15.0 if by == "farthest" else 0.7)
		b._throw(b.first, Vector3(0, 60, 0) if by == "farthest" else Vector3(0, 12, 0), 0.0)
		var i := 0
		while is_instance_valid(b) and i < 300:
			await physics_frame
			i += 1
		ends[by] = i
		look.set(by, was[by])
	_check("Farthest and Longest Fall: it bursts in the open", ends["farthest"] > 3 and ends["farthest"] < 40 and ends["longest_fall"] > 35 and ends["longest_fall"] < 60, ends)

	# Dead Bodies Heal: off, hitting one gives nothing; on, it's as good as a living one.
	var heal = player.healing
	var heal_was: bool = heal.dead_bodies_heal
	var got := {}
	for gives: bool in [false, true]:
		await _no_bodies()
		b = await _dead_one(player)
		heal.dead_bodies_heal = gives
		player.health = 40.0
		_shoot(player, b.first)
		await _frames(3)
		got[gives] = [snappedf(player.health - 40.0, 0.01), b.hits]
	heal.dead_bodies_heal = heal_was
	player.health = player.max_health
	_check("Dead Bodies Heal: off (as it comes) hitting one gives no health, on it does", not heal_was and got[false][0] == 0.0 and got[true][0] > 1.0 and got[false][1] > 0.9, [heal_was, got])

	# A restart clears them.
	b = await _dead_one(player)
	var was_there: bool = b != null
	fx.clear()
	await _frames(2)
	_check("dead body: a restart leaves none, and no blood", was_there and _bodies().is_empty() and fx.blood.flying() == 0 and fx.blood.pools.is_empty(), [was_there, _bodies().size(), fx.blood.flying(), fx.blood.pools])
	for k: String in was:
		look.set(k, was[k])
	floor_box.queue_free()
	await _no_bodies()


# ---------------------------------------------------------------- after its death

## A Rawhide that does something after its death, with these settings, `gap` metres in front of you, looking at you. [it, that]
func _with_an_act(player, settings: Dictionary, gap := 8.0) -> Array:
	var f = await _beast_at(player, RAWHIDE, HERE, gap)
	var act: Node = load("res://scripts/enemies/special/after_death.gd").new()
	act.name = "AfterDeath"
	act.loses = PackedStringArray(["Head"])
	for k: String in settings:
		act.set(k, settings[k])
	f.add_child(act)
	f.health.health = 0.05
	return [f, act]


## Killed by a shot of yours: its body.
func _shot_dead(player, f):
	_fire_bullet(player, f.global_position + Vector3(0, 1.6, 3), Vector3.FORWARD, 10.0)
	await _until(func() -> bool: return f.health.is_dead, 30)
	await _until(func() -> bool: return not _bodies().is_empty(), 60)
	return _bodies().back() if not _bodies().is_empty() else null


func _head_of(b):
	var them: Array = b.pieces.filter(func(p) -> bool: return p.called == "Head")
	return them[0] if not them.is_empty() else null


func _after_death_checks(player) -> void:
	var floor_box = _test_box(HERE + Vector3(0, -0.5, 0), Vector3(120, 1, 120))
	player.invulnerable = true
	await _no_bodies()

	# It runs on without its head, its body on its feet, then it falls.
	var two: Array = await _with_an_act(player, {"seconds": 1.0, "runs": 8.0, "wanders": 0.0})
	var f = two[0]
	var b = await _shot_dead(player, f)
	if b == null or not two[1].on:
		_check("after death: Rawhide runs on when he's shot dead", false, [b != null, two[1].on])
		floor_box.queue_free()
		return
	var from: Vector3 = b.first.middle()
	var head = _head_of(b)
	var off: bool = head != null and head.on == null
	var lowest := INF
	var apart := 0.0
	var ticks := 0
	while is_instance_valid(f) and two[1].on and ticks < 200:
		await physics_frame
		ticks += 1
		lowest = minf(lowest, b.first.middle().y - HERE.y)
		if is_instance_valid(f) and two[1].on:
			apart = maxf(apart, b.first.global_position.distance_to(b.first.made_of.global_position))
	var ran: float = Vector2(b.first.middle().x - from.x, b.first.middle().z - from.z).length()
	var fast: float = b.first.linear_velocity.length()
	_check_all("after death: shot dead, his head comes off and he runs on for about the time it says, his body where his rig is, and falls going as fast as he ran",
		{"his head is off": off, "it lasted": ticks > 40 and ticks < 80, "he ran": ran > 4.5 and ran < 11.0, "on his feet": lowest > from.y - HERE.y - 0.6, "with his rig": apart < 0.3, "still going": fast > 4.0},
		{"ticks": ticks, "ran": snappedf(ran, 0.1), "lowest": snappedf(lowest, 0.01), "apart": snappedf(apart, 0.01), "fast": snappedf(fast, 0.1)})
	await _frames(90)
	var gone: bool = not is_instance_valid(f)
	_check("after death: then he's a dead body like any other: he lies there, and the living one is gone",
		gone and is_instance_valid(b) and b.pieces.all(func(p) -> bool: return not p.freeze) and b.first.middle().y - HERE.y < 1.1, [gone, snappedf(b.first.middle().y - HERE.y, 0.01)])
	var under := INF
	b.sink()
	for i in 400:
		await physics_frame
		if not is_instance_valid(b):
			break
		under = minf(under, b.first.middle().y - HERE.y)
	_check("after death: left alone he sinks all the way into the floor, as the others do", under < -0.2 and not is_instance_valid(b), [snappedf(under, 0.01), is_instance_valid(b)])

	# A hit of yours on him while he runs ends it at once, and counts.
	await _no_bodies()
	two = await _with_an_act(player, {"seconds": 6.0, "runs": 5.0})
	f = two[0]
	b = await _shot_dead(player, f)
	await _frames(20)
	var ran_then: bool = two[1].on
	var had: float = b.hits
	_shoot(player, b.first)
	await _frames(3)
	_check("after death: a shot at him while he runs ends it, and it's a hit on his dead body", ran_then and not is_instance_valid(f) and b.hits >= had + 0.9 and not b.first.freeze, [ran_then, is_instance_valid(f), had, b.hits])

	# A wall: he goes round it another way. One bump too many and he falls.
	await _no_bodies()
	var wall = _test_box(HERE + Vector3(0, 3, -14), Vector3(60, 6, 1))
	two = await _with_an_act(player, {"seconds": 5.0, "runs": 9.0, "wanders": 0.0, "bumps": 1}, 10.0)
	f = two[0]
	f.rotation.y = 0.0   # (at the wall behind him)
	f.velocity = Vector3.ZERO
	b = await _shot_dead(player, f)
	two[1]._way = Vector3.FORWARD
	var least := INF
	while is_instance_valid(f) and two[1]._bumped < 1:
		await physics_frame
		least = minf(least, b.first.middle().z - HERE.z)
	var turned: bool = is_instance_valid(f) and two[1].on and two[1]._way.z > 0.0
	if turned:
		two[1]._way = Vector3.FORWARD   # (at it again)
		for i in 200:
			await physics_frame
			if not is_instance_valid(f):
				break
	await _frames(40)
	_check("after death: into a wall he turns off it, the second time (one bump allowed) he falls there, and nothing of him is in the wall",
		turned and not is_instance_valid(f) and b.pieces.all(func(p) -> bool: return p.middle().z > HERE.z - 13.6), [turned, snappedf(least, 0.1), b.pieces.map(func(p) -> float: return snappedf(p.middle().z - HERE.z, 0.1))])
	wall.queue_free()

	# Something low in his way: up to 85 cm he runs up onto it, any higher is a wall. He's never inside it.
	var low := {}
	for high: float in [0.6, 0.8, 0.88, 0.95, 1.0, 1.1]:
		await _no_bodies()
		var block = _test_box(HERE + Vector3(0, high * 0.5, -14), Vector3(60, high, 8))
		two = await _with_an_act(player, {"seconds": 1.6, "runs": 9.0, "wanders": 0.0, "bumps": 0}, 6.0)
		f = two[0]
		b = await _shot_dead(player, f)
		two[1]._way = Vector3.FORWARD
		var inside := false
		var up := 0.0
		for i in 200:
			await physics_frame
			if not is_instance_valid(f) or not two[1].on:
				break
			var at: Vector3 = f.global_position - HERE
			inside = inside or (at.z < -10.05 and at.z > -17.95 and at.y < high - 0.02)
			up = maxf(up, at.y)
		low[high] = [not inside and (absf(up - high) < 0.02 if high < 0.85 else up < 0.1), snappedf(up, 0.01)]
		block.queue_free()
	_check("after death: a low block: he runs up onto it, or bumps into it, and never runs into the inside of it", low.values().all(func(r: Array) -> bool: return r[0]), low)

	# Another one in his way: he knocks it aside, and it loses nothing.
	await _no_bodies()
	two = await _with_an_act(player, {"seconds": 5.0, "runs": 9.0, "wanders": 0.0, "shoves": 1.5}, 20.0)
	f = two[0]
	var other = _spawn_fighter(HERE + Vector3(0, 0, -14), {}, "res://scenes/enemies/milk_teeth.tscn")
	await _frames(3)
	other.brain_on = false
	var stood: Vector3 = other.global_position
	var whole: float = other.health.health
	b = await _shot_dead(player, f)
	two[1]._way = (stood - f.global_position).normalized()
	await _until(func() -> bool: return not is_instance_valid(f) or two[1]._bumped > 0, 200)
	var bumped: bool = is_instance_valid(f) and two[1]._bumped > 0
	await _frames(30)
	var moved: float = other.global_position.distance_to(stood)
	_check("after death: he bumps into another one: it's knocked aside, not hurt, and he runs on", bumped and moved > 0.5 and is_equal_approx(other.health.health, whole), [bumped, snappedf(moved, 0.01), other.health.health, whole])
	other.queue_free()

	# Over an edge he runs out into the air and falls.
	await _no_bodies()
	two = await _with_an_act(player, {"seconds": 8.0, "runs": 14.0, "wanders": 0.0}, 50.0)
	f = two[0]
	b = await _shot_dead(player, f)
	two[1]._way = Vector3.FORWARD
	for i in 400:   # (not _until: he's gone when it's over, and a lambda can't hold on to that)
		await physics_frame
		if not is_instance_valid(f):
			break
	await _frames(30)
	_check("after death: over an edge he falls", is_instance_valid(b) and b.first.middle().y < HERE.y - 0.5 and b.first.middle().z < HERE.z - 59.0, [is_instance_valid(b), b.first.middle() - HERE if is_instance_valid(b) else null])

	# Switched off, or killed another way than it says: he goes limp as ever.
	var others := {}
	for how: String in ["off", "a fist", "a cut it isn't for"]:
		await _no_bodies()
		two = await _with_an_act(player, {"enabled": how != "off", "after_cut": false, "runs": 8.0})
		f = two[0]
		var blow = load("res://scripts/combat/strike.gd").new()
		if how == "a fist":
			blow.throws = Vector3.FORWARD * 10.0
		elif how == "a cut it isn't for":
			blow.cut = load("res://scripts/combat/blade_cut.gd").make(_combat().center(f), Vector3.UP, Vector3.RIGHT, Color.WHITE)
		_combat().strike(f, &"punch" if how != "off" else &"hit", 10.0, _combat().center(f), blow)
		await _until(func() -> bool: return not _bodies().is_empty(), 60)
		others[how] = is_instance_valid(two[1]) and not two[1].on and not _bodies().is_empty()
	_check_all("after death: off, or after a death it isn't for, he goes limp as ever", others, others)
	await _no_bodies()

	# The place is cleared while he runs: nothing is left.
	two = await _with_an_act(player, {"seconds": 6.0, "runs": 5.0})
	f = two[0]
	b = await _shot_dead(player, f)
	await _frames(10)
	var was_on: bool = two[1].on
	root.get_node("Fx").clear()
	await _frames(5)
	_check("after death: everything is cleared away while he runs: he's gone too", was_on and not is_instance_valid(f) and not is_instance_valid(b), [was_on, is_instance_valid(f), is_instance_valid(b)])
	floor_box.queue_free()


func _bounce_checks(player) -> void:
	var floor_box = _test_box(HERE + Vector3(0, -0.5, 0), Vector3(120, 1, 120))
	player.invulnerable = true
	var look: Resource = DIES.body
	var was: float = look.bounce
	var ups := {}
	for much: float in [0.0, 0.9]:
		look.bounce = much
		await _no_bodies()
		var b = await _dead_one(player, Vector3(0, 1.6, 0), 0)
		for p in b.pieces:
			p.linear_velocity = Vector3.UP * 8.0
		await _frames(50)
		await _until(func() -> bool: return b.first.linear_velocity.y > -0.5, 200)   # (down)
		var up := 0.0
		for i in 60:
			await physics_frame
			up = maxf(up, b.first.linear_velocity.y)
		ups[much] = snappedf(up, 0.1)
	look.bounce = was
	_check("dead body: with Bounce it hops up again where it lands, without it lies there", ups[0.9] > ups[0.0] + 1.5 and ups[0.0] < 2.0, ups)
	await _no_bodies()
	floor_box.queue_free()
