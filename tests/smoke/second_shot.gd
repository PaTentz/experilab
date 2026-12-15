extends "res://tests/smoke/hasp.gd"
## Guns for a fast game (docs/weapons_redesign.md, step 1): accurate on the move, aiming only with
## a scope, and the shotgun's Kickback on right mouse. (The old ways, behind their switches:
## basics.gd, weapons.gd.)
## (A chain: each part extends the one before; tests/smoke_test.gd runs them all.)


## Guns the way they were before the redesign: they spread on the move, every one aims, the
## shotgun pushes by itself. (lab.reset_all puts them back: call it again after one.)
func _old_guns() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Loadout", "steady_on_the_move", false)
	lab.set_value("Loadout", "aim_needs_scope", false)
	lab.set_value("Loadout", "shots_push_you", true)


func _second_shot_checks(player, tele) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var gun = player.gun
	var ars = player.arsenal
	var hud = get_first_node_in_group("hud")
	var lab = root.get_node("Lab")
	var rifle: int = W.slot_of(&"rifle")
	var shotgun: int = W.slot_of(&"shotgun")
	var sniper: int = W.slot_of(&"sniper")
	var at := Vector3(0, 300, 1100)
	_test_box(at + Vector3(0, -0.5, 0), Vector3(120, 1, 120))
	await _frames(2)

	# 1. Steady: running and in the air, the spread is the standing one. With the switch off it
	# opens wide (so this really ran and really flew).
	await _hold_weapon(player, rifle)
	var spreads := {}
	for steady in [true, false]:
		lab.set_value("Loadout", "steady_on_the_move", steady)
		_put(player, at + Vector3(0, 0.1, 20))
		await _frames(50)
		var still: float = gun.current_spread()
		Input.action_press("move_forward")
		await _frames(50)
		var run: float = gun.current_spread()
		var speed: float = player.get_horizontal_speed()
		Input.action_release("move_forward")
		await _frames(30)
		player.launch(Vector3.UP * 9.0)
		await _frames(14)
		var flew: bool = not player.is_on_floor()
		spreads[steady] = [still, run, gun.current_spread(), speed > player.run_speed * 0.9 and flew]
		await _frames(50)
	lab.set_value("Loadout", "steady_on_the_move", null)
	var on: Array = spreads[true]
	var off: Array = spreads[false]
	_check("steady guns: running and in the air a shot goes as straight as standing still; the switch brings the old spread back",
		on[3] and off[3] and absf(on[1] - on[0]) < 0.0001 and absf(on[2] - on[0]) < 0.0001 and off[1] > off[0] * 3.0 and off[2] > off[0] * 2.0, spreads)

	# 2. Right mouse: the rifle doesn't aim or slow you, the sniper scopes, the shotgun kicks
	# back; the key list says the same. With the switch off everything aims, the Kickback is gone.
	var got := {}
	for needs in [true, false]:
		lab.set_value("Loadout", "aim_needs_scope", needs)
		for slot in [rifle, shotgun, sniper]:
			await _hold_weapon(player, slot)
			_put(player, at + Vector3(0, 0.1, 20))
			Input.action_press("aim")
			Input.action_press("move_forward")
			await _frames(45)
			var two = gun.second_shot()
			got[[needs, slot]] = [gun.aim_amount > 0.95, player.get_horizontal_speed() > player.run_speed * 0.95, hud._alt_word(gun.def()),
				two.id if two != null else &"", two != null and player.buttons.held(gun, two.id)]
			Input.action_release("aim")
			Input.action_release("move_forward")
			await _frames(20)
	lab.set_value("Loadout", "aim_needs_scope", null)
	_check("right mouse: only guns with a scope aim (the rifle: nothing, at full speed; the shotgun: its Kickback); the switch gives every gun its aim back",
		got[[true, rifle]] == [false, true, "", &"", false] and got[[true, shotgun]] == [false, true, "kickback", &"kickback", true] \
		and got[[true, sniper]] == [true, false, "aim", &"", false] and got[[false, rifle]] == [true, false, "aim", &"", false] \
		and got[[false, shotgun]] == [true, false, "aim", &"", false] and got[[false, sniper]] == [true, false, "aim", &"", false], got)

	# 3. Kickback throws you straight away from where you aim: level on the ground (off your feet),
	# at the floor (up), at the sky (down). Both barrels, its own action, its own moment.
	await _hold_weapon(player, shotgun)
	var s = gun.stats
	var rays := [0]
	var on_shot := func(_a, _b, _t, _w) -> void: rays[0] += 1
	var acts := []
	var on_used := func(_d, a) -> void: acts.append(a)
	var did := []
	var on_did := func(what) -> void: did.append(what)
	gun.shot.connect(on_shot)
	ars.used.connect(on_used)
	player.did.connect(on_did)
	var thrown := []
	for pitch in [0.0, -89.0, 80.0]:
		await _second_ready(player, gun, at + Vector3(0, 0.1 if pitch < 45.0 else 12.0, 0), pitch)
		var aim: Vector3 = -player.camera.global_basis.z
		rays[0] = 0
		var fired: bool = gun.try_second()
		var v: Vector3 = player.velocity
		var left: int = gun.ammo
		await _frames(4)
		thrown.append([fired, v.dot(-aim), v, rays[0], s.magazine_size - left, player.is_on_floor()])
		await _hitstop_over()
	var level: Array = thrown[0]
	var down: Array = thrown[1]
	var sky: Array = thrown[2]
	var all_fired := true
	for t: Array in thrown:
		all_fired = all_fired and t[0] and t[3] == s.pellets * 2 and t[4] == 2 and t[1] > s.kick_push - 1.0 and not t[5]
	_check("kickback: both barrels, and it throws you away from where you aim (level: back and off your feet; at the floor: up; at the sky: down)",
		all_fired and level[2].y >= s.kick_hop - 0.1 and down[2].y > s.kick_push - 1.0 and sky[2].y < -s.kick_push * 0.8 \
		and acts == [&"kickback", &"kickback", &"kickback"] and did.count(&"kickback") == 3, [thrown, acts, did])

	# Running at them (forward held, as you do in a fight) it still throws you the whole way.
	var backs := []
	for held in [false, true]:
		await _second_ready(player, gun, at + Vector3(0, 0.1, 0), 0.0)
		if held:
			Input.action_press("move_forward")
			await _frames(30)
			gun.reloading = false
		var ran: float = -player.velocity.z
		var z0: float = player.global_position.z
		gun.try_second()
		var back := 0.0
		for i in 60:
			await physics_frame
			back = maxf(back, player.global_position.z - z0)
			if i > 10 and player.is_on_floor():
				break
		backs.append([ran, back])
		Input.action_release("move_forward")
		await _hitstop_over()
	_check("kickback: holding forward doesn't cancel it (it throws you as far as with no key)",
		backs[1][0] > player.run_speed * 0.9 and backs[0][1] > 5.0 and backs[1][1] > backs[0][1] * 0.9, backs)

	# Its pellets hit for kick_damage of a normal blast's (it's for moving, not the biggest hit).
	var per := {}
	var on_hit := func(_d, act, r) -> void:
		var one: float = r.damage / (s.head_mult if r.crit else 1.0)
		per[act] = maxf(per.get(act, 0.0), one)
	ars.landed.connect(on_hit)
	for second in [false, true]:
		await _second_ready(player, gun, at + Vector3(0, 0.1, 0), 0.0)
		var dm = load("res://scenes/parts/target.tscn").instantiate()
		root.add_child(dm)
		dm.health.max_health = 100000.0
		dm.health.health = 100000.0
		dm.global_position = player.camera.global_position - player.global_basis.z * 3.0 + Vector3.DOWN
		await _frames(2)
		if second:
			gun.try_second()
		else:
			gun.try_fire()
		dm.queue_free()
		await _hitstop_over()
	ars.landed.disconnect(on_hit)
	_check("kickback: its pellets hit for its own share of a normal blast's damage", per.get(&"fire", 0.0) > 0.0 and is_equal_approx(per.get(&"kickback", 0.0), per.get(&"fire", 0.0) * s.kick_damage), per)

	# 4. Left mouse throws nobody any more, in the air and at the floor; the switch brings it back.
	var pushes := []
	for old in [false, true]:
		lab.set_value("Loadout", "shots_push_you", old)
		await _second_ready(player, gun, at + Vector3(0, 12.0, 0), -89.0)
		var v0: Vector3 = player.velocity
		gun.try_fire()
		pushes.append((player.velocity - v0).length())
		await _hitstop_over()
	lab.set_value("Loadout", "shots_push_you", null)
	_check("kickback: a normal blast doesn't throw you any more (the switch brings that back)", pushes[0] < 0.01 and pushes[1] > 5.0, pushes)

	# 5. Its own rest, not the last shot's: right after a normal blast it goes, right after itself it
	# doesn't (a click then waits its moment), after its rest it does.
	await _second_ready(player, gun, at + Vector3(0, 0.1, 0), -89.0)
	var blast: bool = gun.try_fire() and gun._cooldown > 0.3
	var straight_after: bool = gun.try_second()
	var refused: bool = not gun.try_second()
	gun.press_second()
	await _frames(4)
	var waits: bool = gun.ammo == s.magazine_size - 3
	ars.instance(shotgun).second_cooldown = 0.05
	gun.press_second()
	await _frames(6)
	var buffered: bool = gun.ammo == s.magazine_size - 5
	_check("kickback: answers right after a normal blast, rests by itself, an early click still goes off", blast and straight_after and refused and waits and buffered,
		[blast, straight_after, refused, waits, buffered, gun.ammo])

	# 6. The last shell: one barrel, the same throw. Mid-reload with a shell left it cuts the reload
	# short; empty it only reloads.
	await _second_ready(player, gun, at + Vector3(0, 0.1, 0), -89.0)
	gun.ammo = 1
	gun.start_reload()
	await _frames(5)
	var was_reloading: bool = gun.reloading
	rays[0] = 0
	var cut_in: bool = gun.try_second()
	var one: bool = rays[0] == s.pellets and gun.ammo == 0 and not gun.reloading and player.velocity.y > s.kick_push - 1.0
	ars.instance(shotgun).second_cooldown = 0.0
	player.velocity = Vector3.ZERO
	var empty: bool = not gun.try_second() and gun.reloading and player.velocity == Vector3.ZERO
	_check("kickback: the last shell fires one barrel with the same throw, it cuts a reload short, empty it reloads", was_reloading and cut_in and one and empty,
		[was_reloading, cut_in, one, empty])

	# 7. Recordings say how many of a gun's shots were on right mouse.
	gun.reloading = false
	await _second_ready(player, gun, at + Vector3(0, 0.1, 0), 0.0)
	tele.flush_burst()
	gun.try_second()
	var b: Dictionary = tele._burst.duplicate()
	_check("kickback: recordings count it apart", b.get("shots", 0) == 1 and b.get("second", 0) == 1, b)

	gun.shot.disconnect(on_shot)
	ars.used.disconnect(on_used)
	player.did.disconnect(on_did)
	await _hitstop_over()


## You at `pos`, still, aiming `pitch` degrees up, the gun in hand full and rested.
func _second_ready(player, gun, pos: Vector3, pitch: float) -> void:
	player.velocity = Vector3.ZERO
	_put(player, pos)
	player.rotation.y = 0.0
	player.head.rotation.x = deg_to_rad(pitch)
	await _frames(3 if pos.y > 305.0 else 40)
	gun.reloading = false
	gun.ammo = gun.stats.magazine_size
	gun._cooldown = 0.0
	player.arsenal.instance(player.arsenal.weapon).second_cooldown = 0.0
