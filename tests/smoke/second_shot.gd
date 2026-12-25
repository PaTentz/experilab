extends "res://tests/helpers/fight_suite.gd"
## Guns for a fast game (docs/design/weapons_redesign.md, step 1): accurate on the move, aiming only with
## a scope, and the shotgun's Kickback on right mouse. (The old ways, behind their switches:
## basics.gd, weapons.gd.)


func sections() -> Array:
	return [
		section("secondshot", "Guns for a fast game: accurate on the move, only scopes aim, every gun's right mouse", func() -> void: await _second_shot_checks(_p(), _telemetry_on())),
		section("airattack", "Attacking in the air slows your fall", func() -> void: await _air_attack_checks(_p())),
	]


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
	# back; the key list says the same. With the switch off everything can aim: the rifle and the shotgun once
	# their Right Mouse is set to it (the number after their abilities), so the numbers never shift.
	var got := {}
	for needs in [true, false]:
		lab.set_value("Loadout", "aim_needs_scope", needs)
		lab.set_value("Assault rifle", "right_mouse", null if needs else 2)
		lab.set_value("Shotgun", "right_mouse", null if needs else 1)
		for slot in [rifle, shotgun, sniper]:
			await _hold_weapon(player, slot)
			_put(player, at + Vector3(0, 0.1, 20))
			Input.action_press("aim")
			Input.action_press("move_forward")
			await _frames(45)
			var two = gun.second_shot()
			got[[needs, slot]] = [gun.aim_amount > 0.95, player.get_horizontal_speed() > player.run_speed * 0.95, hud.key_hints._alt_word(gun.def()),
				two.id if two != null else &"", two != null and player.buttons.held(gun, two.id)]
			Input.action_release("aim")
			Input.action_release("move_forward")
			await _frames(20)
	var numbers := {}   # (what each number of Right Mouse is, with the switch on, then off)
	for needs in [true, false]:
		lab.set_value("Loadout", "aim_needs_scope", needs)
		for d in [W.def(rifle), W.def(shotgun), W.def(sniper), W.def(W.slot_of(&"pistol"))]:
			var its = d.stats.duplicate()
			numbers[[needs, d.id]] = range(3).map(func(i: int) -> StringName:
				its.right_mouse = i
				return d.second_now(its).id)
	for section: String in ["Assault rifle", "Shotgun"]:
		lab.set_value(section, "right_mouse", null)
	lab.set_value("Loadout", "aim_needs_scope", null)
	_check("right mouse: an ability keeps its number whether the gun can aim or not; aiming is the one after them, once it can",
		numbers[[true, &"rifle"]] == [&"burn_out", &"grenade", &"grenade"] and numbers[[false, &"rifle"]] == [&"burn_out", &"grenade", &"aim"]
		and numbers[[true, &"pistol"]].slice(0, 2) == numbers[[false, &"pistol"]].slice(0, 2) and numbers[[false, &"pistol"]][2] == &"aim"
		and numbers[[true, &"shotgun"]] == [&"kickback", &"kickback", &"kickback"] and numbers[[false, &"shotgun"]] == [&"kickback", &"aim", &"aim"]
		and numbers[[true, &"sniper"]] == [&"aim", &"aim", &"aim"], numbers)
	_check("right mouse: only guns with a scope aim (the rifle: its Burn Out, at full speed; the shotgun: its Kickback); with the switch off every gun aims, set to it",
		got[[true, rifle]] == [false, true, "burn out", &"burn_out", true] and got[[true, shotgun]] == [false, true, "kickback", &"kickback", true] \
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

	# Its pellets hit for second_damage of a normal blast's (it's for moving, not the biggest hit).
	var per := {}
	var on_hit := func(_d, act, r) -> void:
		var one: float = r.damage / (s.head_mult if r.crit else 1.0)
		per[act] = maxf(per.get(act, 0.0), one)
	ars.landed.connect(on_hit)
	for second in [false, true]:
		await _second_ready(player, gun, at + Vector3(0, 0.1, 0), 0.0)
		var dm = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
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
	_check("kickback: its pellets hit for its own share of a normal blast's damage", per.get(&"fire", 0.0) > 0.0 and is_equal_approx(per.get(&"kickback", 0.0), per.get(&"fire", 0.0) * s.second_damage), per)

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
	# The Lab's test launcher tells the same event as your guns when it hits: its hits are no gun's.
	var hit := HitResult.new()
	hit.damage = 50.0
	var noted := func(d) -> Array:
		tele.flush_burst()
		var had: Dictionary = tele._run_stats.duplicate()
		ars.landed.emit(d, &"fire", hit)
		return ["gun_hits", "gun_dmg"].map(func(k: String) -> float: return float(tele._run_stats.get(k, 0.0)) - float(had.get(k, 0.0))) + [tele._burst.is_empty()]
	var launcher: Array = noted.call(load("res://scripts/lab/test_launcher.gd").DEF)
	var yours: Array = noted.call(W.def(rifle))
	tele.flush_burst()
	_check("recordings: a hit of the Lab's test launcher isn't one of your guns'; the rifle's is",
		launcher == [0.0, 0.0, true] and yours == [1.0, 50.0, false], [launcher, yours])

	gun.shot.disconnect(on_shot)
	ars.used.disconnect(on_used)
	player.did.disconnect(on_did)
	await _hitstop_over()
	await _gun_settings_checks()
	await _put_away_checks(player)
	await _toss_checks(player, at)
	await _thrown_up_checks(player, at)
	await _vulnerable_checks(player, at)
	await _quick_switch_checks(player, at)
	await _grenade_checks(player, at)


## In the Lab a gun shows only the settings that do something on it now: how it aims only while it can (Aim
## Down Sights on, and a scope while Aim Needs Scope is on), the magazine's, the sweet spot's and the bolt's
## with their switch. Turning Aim Needs Scope off shows them at once, with the Lab open.
func _gun_settings_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Loadout", "steady_on_the_move", false)   # (Aim Moving Spread and Aim Air Spread: only then)
	lab.open()
	lab.panel.make_tabs(true)
	var aiming := ["ads_time", "ads_zoom", "ads_spread_mult", "ads_move_mult", "ads_sens_mult", "ads_keeps_run", "ads_keeps_air", "kick_aiming"]
	var sweet_spot := ["perfect_start", "perfect_width", "jam_slowdown", "perfect_damage_mult", "perfect_buff_time"]
	var asked: Array = ["ads_recoil_mult", "ads_scope", "bolt_unscopes", "magazine_size", "reload_time", "auto_reload", "active_reload_enabled", "recoil_climb"] + aiming + sweet_spot
	# [what it is, the gun, the switches (section, name, value, the next one...), what must hide]
	var cases := [
		["a gun without a scope", "Assault rifle", [], ["bolt_unscopes"] + aiming],
		["... Aim Needs Scope off", "Assault rifle", ["Loadout", "aim_needs_scope", false, "Assault rifle", "right_mouse", 2], ["bolt_unscopes"]],
		["... which picks Burn Out", "Assault rifle", ["Loadout", "aim_needs_scope", false], ["bolt_unscopes", "ads_recoil_mult"] + aiming],
		["... no magazine", "Assault rifle", ["Assault rifle", "magazine_enabled", false], ["bolt_unscopes", "magazine_size", "reload_time", "auto_reload", "active_reload_enabled"] + aiming + sweet_spot],
		["... no perfect reload", "Assault rifle", ["Assault rifle", "active_reload_enabled", false], ["bolt_unscopes"] + aiming + sweet_spot],
		["... Endless Ammo", "Assault rifle", ["Ammo", "endless", true], ["bolt_unscopes", "magazine_size", "reload_time", "auto_reload", "active_reload_enabled"] + aiming + sweet_spot],
		["the sniper", "Sniper", [], []],
		["... no aiming", "Sniper", ["Sniper", "ads_enabled", false], ["ads_recoil_mult", "ads_scope", "bolt_unscopes"] + aiming],
		["... no scope", "Sniper", ["Sniper", "ads_scope", false], ["bolt_unscopes"] + aiming],
		["... no bolt", "Sniper", ["Sniper", "bolt_action", false], ["bolt_unscopes"]],
	]
	var wrong := []
	for c: Array in cases:
		var turned: Array = c[2]
		var was := []
		for i in range(0, turned.size(), 3):
			was.append(lab.current_value(turned[i], turned[i + 1]))
			lab.set_value(turned[i], turned[i + 1], turned[i + 2])
		await _frames(1)
		for p: String in asked:
			var shown: bool = (lab.panel.rows["%s/%s" % [c[1], p]] as Control).visible
			if shown == (c[3] as Array).has(p):
				wrong.append([c[0], p, "shown" if shown else "hidden"])
		for i in was.size():
			lab.set_value(turned[i * 3], turned[i * 3 + 1], was[i])
	lab.set_value("Loadout", "steady_on_the_move", null)
	lab.close()
	_check("Lab: a gun shows its aiming settings only while right mouse aims it (a scope, or Aim Needs Scope off and picked, at once), its magazine, sweet spot and bolt settings only with their switch on",
		wrong.is_empty(), wrong)
	_gun_needs_checks(lab)


## The rest of what a gun hides, setting by setting: [the switches that show it, the ones that hide it, "Section/setting"...].
func _gun_needs_checks(lab) -> void:
	var wrong := []
	for row: Array in [
			[{"Assault rifle/right_mouse": 0}, {"Assault rifle/right_mouse": 1}, "Assault rifle/burn_time", "Assault rifle/burn_damage"],
			[{"Assault rifle/right_mouse": 1}, {"Assault rifle/right_mouse": 0}, "Assault rifle/second_damage", "Assault rifle/second_rest", "Assault rifle/kick_push",
				"Assault rifle grenade/speed", "Assault rifle grenade/shoot_after"],
			[{"Assault rifle/right_mouse": 2}, {"Assault rifle/right_mouse": 2, "Loadout/aim_needs_scope": false}, "Assault rifle/second_damage", "Assault rifle grenade/speed"],
			[{"Assault rifle/right_mouse": 1}, {"Assault rifle/right_mouse": 1, "Assault rifle grenade/shoot_size": 0.0}, "Assault rifle grenade/air_blast_radius", "Assault rifle grenade/shoot_after"],
			[{"Pistol/right_mouse": 1}, {"Pistol/right_mouse": 0}, "Pistol/second_rest", "Pistol tossed bullet/toss_up", "Pistol burning bullet/speed"],
			[{"Pistol/right_mouse": 0}, {"Pistol/right_mouse": 1}, "Pistol/charged_damage"],
			[{"Loadout/aim_needs_scope": false}, {}, "Shotgun/right_mouse"],
			[{}, {"Loadout/aim_needs_scope": false, "Shotgun/right_mouse": 1}, "Shotgun/kick_push", "Shotgun/second_damage"],
			[{"Loadout/steady_on_the_move": false}, {}, "Shotgun/spread_air", "Shotgun/spread_move", "Sniper/ads_keeps_run"],
			[{"Loadout/shots_push_you": true}, {}, "Shotgun/blast_jump", "Shotgun/air_kick", "Shotgun/blast_jump_push"],
			[{"Pistol shots/length": 2.0}, {"Pistol shots/length": 0.0}, "Pistol shots/speed", "Pistol shots/trail_time"],
			[{"Pistol shots/length": 2.0, "Pistol shots/trail_own_color": true}, {"Pistol shots/length": 2.0, "Pistol shots/trail_own_color": false}, "Pistol shots/trail_color"],
			[{"Pistol shots/length": 0.0}, {"Pistol shots/length": 2.0}, "Pistol shots/beam_time"],
			[{}, {"Ammo/endless": true}, "Pistol shots/boosted_color", "Loadout/hot_swap", "HUD/low_ammo_distance", "HUD/reload_style", "HUD/reload_ring_radius"],
			[{"Pistol/heat_shots": 10}, {"Pistol/heat_shots": 0}, "Pistol/overheat_stop"], [{"Pistol/close_range": 5.0}, {"Pistol/close_range": 0.0}, "Pistol/close_mult"],
			[{"Ammo/mode": 1}, {"Ammo/mode": 0}, "Ammo/reserve_mags", "Ammo/kills_drop"],
			[{"Ammo/mode": 2}, {"Ammo/mode": 1}, "Ammo/pool_mags"],
			[{"Carrying/carry": 1}, {"Carrying/carry": 0}, "Carrying/slot_count", "Carrying/change_where", "Carrying/change_on_retry"],
			[{"Gun motion/motion_on": true}, {"Gun motion/motion_on": false}, "Gun motion/look_lag", "Gun motion/sway_limit", "Gun motion/jolts"],
			[{"Landing marker/on": true}, {"Landing marker/on": false}, "Landing marker/size"]]:
		var shows := []
		for switches: Dictionary in [row[0], row[1]]:
			for s: String in switches:
				lab.set_value(s.get_slice("/", 0), s.get_slice("/", 1), switches[s])
			shows.append(row.slice(2).filter(func(p: String) -> bool: return lab.needs_met(p.get_slice("/", 0), p.get_slice("/", 1))))
			for s: String in switches:
				lab.set_value(s.get_slice("/", 0), s.get_slice("/", 1), false if s == "Ammo/endless" else null)   # (the tests' own: magazines)
		if shows != [row.slice(2), []]:
			wrong.append([row, shows])
		for p: String in row.slice(2):
			if lab.setting_info(p.get_slice("/", 0), p.get_slice("/", 1)).is_empty():
				wrong.append([p, "isn't there"])
	_check("Lab: a gun shows only what its right mouse does now (the grenade's, the tossed and the burning bullet's sections too), a beam's or a bullet's settings, and what the ammo, the spread on the move, the pushes, the loadout and the sway switches leave working",
		wrong.is_empty() and lab.needs_text("Assault rifle grenade", "speed").begins_with("Right Mouse 1 "), [wrong, lab.needs_text("Assault rifle grenade", "speed")])
	var there := []
	for p: String in ["Assault rifle/charge_time", "Assault rifle/pierce", "Sniper/right_mouse", "Assault rifle grenade/long", "Assault rifle grenade/homing", "Pistol tossed bullet/hatch_count", "Carrying/items"]:
		if not lab.setting_info(p.get_slice("/", 0), p.get_slice("/", 1)).is_empty():
			there.append(p)
	_check("Lab: what never does anything on a gun isn't there at all", there.is_empty() and not lab.setting_info("Pistol burning bullet", "homing").is_empty(), there)


## Put away in the middle of a shot, a gun's model plays it out (the sniper works its bolt), then stands still: nobody
## sees it. Back in your hands it's calm (the pistol's fire doesn't flare up again).
func _put_away_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var view = player.gun.view
	var got := {}
	for id: StringName in [&"sniper", &"pistol"]:
		await _hold_weapon(player, W.slot_of(id))
		player.gun.shoot()
		var model = view.shown()
		var now := func() -> Array: return [model.playing(), model.hold_pose() == [Vector3.ZERO, Vector3.ZERO], view._away, view.visible]
		await _frames(20 if id == &"sniper" else 1)   # (the sniper: rolled over, its bolt open)
		player.arsenal.set_weapon(W.slot_of(&"sword"))
		await _frames(2)
		got[id] = [now.call()]
		await _frames(150)
		got[id].append(now.call())
		if id == &"pistol":
			model._heat = 1.0   # (as if it had been put away in the middle of a flare)
		player.arsenal.set_weapon(W.slot_of(id))
		await _frames(2)
		got[id].append(now.call())
		if id == &"pistol":
			got[id].append(model._heat)
	var ok: bool = not got[&"sniper"][0][1] and got[&"pistol"][3] == 0.0
	for id: StringName in [&"sniper", &"pistol"]:
		var put_away: Array = got[id][0]
		var later: Array = got[id][1]
		ok = ok and put_away[0] and not put_away[3] and not later[0] and later[1] and later[2] > 0.5 and not later[3] and got[id][2] == [false, true, 0.0, true]
	_check("a gun put away mid-shot: its model plays the shot out, then stands still while you hold the sword, and comes back calm", ok, got)


## The grenade in the air (yours), or null.
func _grenade() -> Node:
	for n in get_nodes_in_group("shots"):
		if n.yours and n.action == &"grenade" and not n.is_queued_for_deletion():
			return n
	return null


## The grenade's explosion, the one when it's shot in the air, and a barrel's each have their own settings;
## what was tuned when they shared one set went to all three.
func _own_explosion_checks(player, gun, at: Vector3) -> void:
	var lab = root.get_node("Lab")
	var fx = root.get_node("Fx")
	var touch_s := "Assault rifle grenade explosion"
	var air_s := "Assault rifle grenade air explosion"
	lab.set_value("FX", "impacts_enabled", false)
	lab.set_value(touch_s + " sparks", "count", 111)
	lab.set_value(air_s + " sparks", "count", 222)
	lab.set_value("Barrel explosion sparks", "count", 333)
	lab.set_value(touch_s, "explosion_ring_width", 0.3)
	lab.set_value(air_s, "explosion_ring_width", 0.6)
	lab.set_value(air_s + " sparks", "max_distance", 4.0)
	var got := {}
	for how: String in ["touch", "air", "barrel"]:
		await _second_ready(player, gun, at + Vector3(0, 0.1, 0), 30.0)
		var before: Array = fx.world().get_children()
		if how == "barrel":
			fx.explosion(at + Vector3(0, 30, 0), 3.5, Color.ORANGE, BARREL)
		else:
			gun.try_second()
			var g = _grenade()
			await _frames(10)
			if how == "air":
				g.shot_down = true
			g.end(g.global_position, Vector3.ZERO, true)
		var sparks: Array = fx.world().get_children().filter(func(c: Node) -> bool: return c is GPUParticles3D and not before.has(c))
		var rings: Array = fx.world().get_children().filter(func(c: Node) -> bool: return c is MeshInstance3D and c.mesh is TorusMesh and not before.has(c))
		got[how] = [sparks.map(func(p) -> int: return p.amount), rings.map(func(m) -> float: return snappedf(m.mesh.outer_radius - m.mesh.inner_radius, 0.01)),
			snappedf(sparks[0].process_material.get_shader_parameter("farthest"), 0.1) if not sparks.is_empty() else -1.0]
		await _hitstop_over()
	for k: Array in [["FX", "impacts_enabled"], [touch_s + " sparks", "count"], [air_s + " sparks", "count"], ["Barrel explosion sparks", "count"],
			[touch_s, "explosion_ring_width"], [air_s, "explosion_ring_width"], [air_s + " sparks", "max_distance"]]:
		lab.set_value(k[0], k[1], null)
	_check("grenade: its explosion, the one when it's shot in the air and a barrel's each have their own sparks and ring (4 m is 4 m, however big it is)",
		got == {"touch": [[111], [0.3], 8.0], "air": [[222], [0.6], 4.0], "barrel": [[333], [0.02], 7.7]}, got)
	# A new explosion looks like the others from the start: a thin faint ring, 300 big sparks that end (what its files are copied from).
	# (The Heartthrob's has a look of its own.)
	var fresh := ExplosionLook.new()
	var folder := "res://resources/fx/explosions/"
	var others: Array = Array(DirAccess.get_files_at(folder)).filter(func(f: String) -> bool: return f.ends_with(".tres") and not f.ends_with("_sparks.tres") and f != "heartthrob_explosion.tres").map(func(f: String) -> ExplosionLook: return load(folder + f))
	var alike: bool = others.all(func(look: ExplosionLook) -> bool:
		return look.explosion_ring == fresh.explosion_ring and look.explosion_ring_width == fresh.explosion_ring_width and look.explosion_smoke_time == fresh.explosion_smoke_time \
			and look.sparks.count == 300 and look.sparks.size == 4.0 and look.sparks.time == 0.8 and look.sparks.max_distance > 0.0)
	_check("explosion: a new one starts with the look all the others have", others.size() == 12 and alike and fresh.explosion_ring == 0.15 and fresh.explosion_ring_width == 0.02,
		[others.size(), fresh.explosion_ring, fresh.explosion_ring_width, fresh.explosion_smoke_time])
	# Everything that explodes has a look and sparks nothing else uses, each in the Lab, and its old tuning came along.
	var booms := []
	var without := []
	var dirs: Array = ["res://scenes/level_kit/hazards"]
	for weapon: String in DirAccess.get_directories_at("res://resources/weapons"):
		dirs.append("res://resources/weapons/" + weapon)
	for enemy: String in DirAccess.get_directories_at("res://resources/enemies"):
		dirs.append("res://resources/enemies/" + enemy)
	for dir: String in dirs:
		for file: String in DirAccess.get_files_at(dir):
			var thing: Object = load(dir.path_join(file))
			if thing is PackedScene:
				thing = (thing as PackedScene).instantiate()
				if not thing.get_script() or thing.get("harm") != 4:   # (4: it explodes)
					thing.free()
					continue
			elif not "blast_radius" in thing or thing.blast_radius <= 0.0:
				continue
			var own: Array = [thing.explosion] + ([thing.air_explosion] if thing.get("shoot_size") and thing.air_explosion != null else [])
			if thing is Node:
				thing.free()
			for look in own:
				if look == null or look.sparks == null:
					without.append(file)
				else:
					booms.append_array([look, look.sparks])
	var twice: bool = booms.any(func(l) -> bool: return booms.count(l) > 1)
	var in_lab: Array = []
	for s: String in LabLayout.EXPLOSIONS:
		for e: String in [s, s + " sparks"]:
			if lab.has_section(e) and LabLayout.places().has(e):
				in_lab.append_array(lab.find_section(e).objects)
	_check("explosions: everything that explodes has its own look and sparks, shared with nothing, and all of them are in the Lab", without.is_empty() and booms.size() == 24 and not twice
		and booms.all(func(l) -> bool: return in_lab.has(l)) and in_lab.size() == 24 and TuningMigrations.EXPLOSION_SIZES.keys().all(func(k: String) -> bool: return LabLayout.EXPLOSIONS.has(k)) and TuningMigrations.EXPLOSION_SIZES.size() == 9, [without, booms.size(), in_lab.size()])
	var old: Dictionary = TuningMigrations.carry_over({"FX": {"explosion_ring": 0.2, "tracers_enabled": false}, "Explosion sparks": {"count": 300, "max_distance": 7.0}})
	var again: Dictionary = TuningMigrations.carry_over(old.duplicate(true))
	var mine: Dictionary = TuningMigrations.carry_over({"Assault rifle grenade": {"air_blast_radius": 12.0, "self_push": 9.0}, "Explosion sparks": {"max_distance": 6.0}})
	var later: Dictionary = mine.duplicate(true)
	later["Assault rifle grenade"]["air_blast_radius"] = 3.0
	_check("lab: a grenade whose size was changed keeps its sparks' speed and reach, and how it throws you; changing the size later changes nothing else",
		["max_distance", "speed", "upward"].map(func(k: String) -> String: return "%.1f" % mine["Assault rifle grenade air explosion sparks"][k]) == ["20.6", "89.1", "10.3"] and mine["Assault rifle grenade explosion sparks"] == {"max_distance": 6.0}
		and mine["Assault rifle grenade"]["air_self_push"] == 9.0 and TuningMigrations.carry_over(later.duplicate(true)) == later, mine)
	_check("lab: what was tuned for every explosion goes to each explosion, once", again == old and old["FX"] == {"tracers_enabled": false} and not old.has("Explosion sparks")
		and [touch_s, air_s, "Barrel explosion"].all(func(k: String) -> bool: return old[k] == {"explosion_ring": 0.2} and old[k + " sparks"]["count"] == 300)
		and old[touch_s + " sparks"]["max_distance"] == 7.0 and old[air_s + " sparks"]["max_distance"] == 12.0 and old["Barrel explosion sparks"]["max_distance"] == 9.0, old)


## Every enemy dies its own way, every weapon has its own hit sparks, every ring and small burst its own look:
## one tuned leaves the others alone. Real kills and hits; then that nothing is shared or missing in the Lab.
func _own_effects_checks(player, at: Vector3) -> void:
	var lab = root.get_node("Lab")
	var fx = root.get_node("Fx")
	var Book = load("res://scripts/fx/effect_book.gd")
	var new_sparks := func(before: Array) -> Array:
		return fx.world().get_children().filter(func(c: Node) -> bool: return c is GPUParticles3D and not before.has(c))
	# Kills: each enemy's sparks set to another number, then each is killed by a plain hit.
	var Tabs = load("res://scripts/lab/lab_enemy_tabs.gd")
	var foes := {}   # its name -> its scene: every enemy there is that dies its own way (its scene has a Feel), and the practice targets
	for file: String in DirAccess.get_files_at("res://scenes/enemies"):
		if file.ends_with(".tscn"):
			var one = load("res://scenes/enemies/" + file).instantiate()
			if one.get_node_or_null("Feel") != null and Tabs.pair_of(one.def.title) == null:   # (not two that are one boss: they can't die yet)
				foes[one.def.title] = one.scene_file_path
			one.free()
	foes["Practice targets"] = "res://scenes/level_kit/gameplay/target.tscn"
	var n := 100
	for foe: String in foes:
		n += 11
		lab.set_value(foe + ": kill bits", "count", n)
	var died := {}
	var kept: Array = []
	var bodies: Array = []
	for foe: String in foes:
		var f = load(foes[foe]).instantiate()
		kept.append(f.get("kill") if "kill" in f else f.get_node("Feel").kill)
		if "brain_on" in f:   # (none attacks: the Choir hit while it sings bursts, which is another effect)
			f.brain_on = false
		var stays = kept[-1].get("body")
		if stays != null:   # (a body that stays has no sparks: smoke/dead_bodies.gd)
			stays.enabled = false
		root.add_child(f)
		if foe == "Deepmouth":   # (its water splashes out too: another effect)
			f.find_child("Rig", true, false).spills = false
		f.global_position = at + Vector3(0, 0.1, -6)
		await _frames(4)
		if foe == "Undertaker":   # (under the floor only a slam or an explosion reaches it: pulled out first)
			var pull = load("res://scripts/combat/combat.gd").hit_info(&"hit", 0.05, f.global_position)
			pull.tags = PackedStringArray(["slam"])
			f.receive_hit(pull)
			await _frames(20)
		var where: Vector3 = f.global_position + Vector3.UP
		if foe == "Cold Cuts":   # (it comes in shut: nothing of it is there to be hit till it opens)
			f.target = player
			f.notice()
			f.brain_on = true
			await _until(func() -> bool: return f.get_node("Body/Rig").can_be_hurt(), 240)
			f.brain_on = false
			where = f.body.chest()
		elif foe == "Tapeworm":   # (only its head kills it)
			where = f.rig.head_at()
		var before: Array = fx.world().get_children()
		var s = load("res://scripts/combat/strike.gd").new()
		load("res://scripts/combat/combat.gd").strike(f, &"hit", 99999.0, where, s)
		await _hitstop_over()
		await _until(func() -> bool: return not kept[-1].kill_bursts_enabled and not f.get_node("Body").visible or (new_sparks.call(before) as Array).any(func(p) -> bool: return p.amount > 100), 300)   # (some play their death first)
		died[foe] = (new_sparks.call(before) as Array).map(func(p) -> int: return p.amount).filter(func(a: int) -> bool: return a > 100)
		bodies.append(f)
		if stays != null:
			stays.enabled = true
	await _crowd_free(bodies)
	for foe: String in foes:
		lab.set_value(foe + ": kill bits", "count", null)
	_check("kills: each enemy (and the practice targets) dies with its own sparks, whatever the others are set to",
		foes.size() >= 12 and died.keys() == foes.keys() and range(foes.size()).all(func(k: int) -> bool: return died.values()[k] == ([111 + 11 * k] if kept[k].kill_bursts_enabled else [])), died)   # (one whose burst is off throws none)
	# Hits: a hit by each weapon, by your fist and by a parried shot brings that one's sparks.
	var W = load("res://scripts/weapons/weapons.gd")
	var looks := {}
	for e: Array in Book.HITS:
		looks[e[0]] = e[1]
	var wrong := []
	var dummy = load("res://scenes/enemies/test_dummy.tscn").instantiate()
	root.add_child(dummy)
	dummy.global_position = at + Vector3(0, 0.1, -6)
	await _frames(4)
	dummy.health.max_health = 1e7
	dummy.health.health = 1e7
	var weapons: Array = W.LIST + [load("res://resources/weapons/test_launcher/test_launcher_weapon.tres")]
	var i := 0
	for e: Array in weapons.map(func(d) -> Array: return [d, null]) + [[null, fx.punch_hits], [null, fx.parried_shot_hits], [null, fx.slam_hits]]:
		i += 1
		var mine = e[1] if e[1] != null else e[0].hit_sparks
		if mine == null or not looks.values().has(mine):
			wrong.append(e)
			continue
		var section: String = looks.find_key(mine)
		lab.set_value(section, "opacity", 0.3)
		var before: Array = fx.world().get_children()
		var s = load("res://scripts/combat/strike.gd").new()
		s.weapon = e[0]
		s.hit_sparks = e[1]
		load("res://scripts/combat/combat.gd").strike(dummy, &"hit", 20.0, dummy.global_position + Vector3.UP, s)
		var seen: Array = (new_sparks.call(before) as Array).map(func(p) -> float: return snappedf(p.transparency, 0.1))
		lab.set_value(section, "opacity", null)
		if seen.size() != 1 or not is_equal_approx(seen[0], 0.7):
			wrong.append([section, seen])
		await _hitstop_over()
	await _crowd_free([dummy])
	_check("hit sparks: each weapon, your fist, a parried shot and the slam bring their own, and only those change when theirs are set", wrong.is_empty() and i == 16 and Book.HITS.size() == 19, [i, wrong])
	# Nothing shared, nothing missing in the Lab: every look there is, once.
	var all: Array = []
	for k in kept:
		all.append_array([k, k.bits, k.sparks, k.chunks, k.embers, k.cut, k.punch, k.burn] if k != null else [null])
	all.append_array(looks.values())
	var nade = load("res://resources/weapons/rifle/grenade_shot.tres")
	var bullet_own: bool = load("res://resources/weapons/pistol/burning_bullet_shot.tres").hit_sparks == looks["Pistol burning bullet hit sparks"]
	var grenade_own: bool = bullet_own and nade.hit_sparks == looks["Assault rifle grenade hit sparks"] and nade.air_hit_sparks == looks["Assault rifle grenade air hit sparks"]
	var rings := [fx.slam_ring, fx.double_jump_ring, fx.parry_ring, fx.sword_plunge_ring, fx.jump_pad_ring, fx.checkpoint_ring, fx.falling_rock_ring, fx.mark_ring, fx.winch_crash_ring]
	for r in load("res://scripts/conditions/condition_book.gd").main().reactions:
		if r != null and r.burst:
			rings.append(r.ring)
	var winch = load("res://scenes/enemies/winch.tscn").instantiate()
	var crash_own: bool = winch.get_node("Tether").crash_ring == fx.winch_crash_ring
	winch.free()
	all.append_array(rings)
	for b in [fx.heal_flask_burst, fx.lava_burn_burst, fx.breaking_cover_burst]:
		all.append_array([b, b.sparks])
	all.append(fx.leprechaun_gold)   # (not boss_confetti: Fx.lab_leaves_out)
	var in_lab := []
	for s: String in lab.section_titles():
		in_lab.append_array(lab.find_section(s).objects)
	var missing: Array = all.filter(func(l) -> bool: return l == null or in_lab.count(l) != 1 or all.count(l) != 1)
	var spare: Array = [fx.kill_look, fx.hit_sparks, fx.ground_ring, fx.small_burst].filter(func(l) -> bool: return in_lab.has(l))
	var homeless: Array = foes.keys().filter(func(foe: String) -> bool: return not in_lab.has(kept[foes.keys().find(foe)]))   # (a new enemy without its line in KILLS)
	_check("effects: every enemy's death, weapon's hit sparks, ring and small burst has its own settings in the Lab, shared with nothing",
		missing.is_empty() and spare.is_empty() and homeless.is_empty() and grenade_own and crash_own and rings.size() == 15 and all.size() == 8 * foes.size() + 19 + 15 + 7,
		[homeless, missing, spare, grenade_own, crash_own, rings.size(), all.size()])
	# What was tuned while they were shared went to each, once; what's set in a new place since stays.
	var old: Dictionary = TuningMigrations.carry_over({"Kill sparks": {"count": 449}, "FX": {"kill_size": 2.0, "tracers_enabled": false}, "Clean cut": {"enabled": false},
		"Fight feel": {"hit_bits": 3.0}, "Hit sparks": {"size": 2.0}, "Other ground rings": {"width": 0.4}, "Small bursts": {"count": 30}, "Winch: kill sparks": {"count": 50}})
	var gone: Array = ["Kill sparks", "Clean cut", "Fight feel", "Hit sparks", "Other ground rings", "Small bursts"].filter(func(k: String) -> bool: return old.has(k))
	var nowhere: Array = old.keys().filter(func(k: String) -> bool: return not lab.has_section(k) and Tabs.pair_of(k.get_slice(":", 0)) == null)
	_check("lab: what was tuned for all enemies, weapons, rings and bursts goes to each, once", gone.is_empty() and nowhere.is_empty() and TuningMigrations.carry_over(old.duplicate(true)) == old
		and Array(TuningMigrations.ENEMIES_THEN).all(func(k: String) -> bool: return old[k + ": kill sparks"]["count"] == (50 if k == "Winch" else 449) and old[k + ": kill"] == {"kill_size": 2.0} and old[k + ": sword kill"] == {"enabled": false})
		and looks.keys().all(func(k: String) -> bool: return old[k] == {"hit_bits": 3.0, "size": 2.0}) and old["FX"] == {"tracers_enabled": false}
		and old["Jump pad ring"] == {"width": 0.4} and old["Reaction: Steam ring"] == {"width": 0.4} and old["Heal flask burst sparks"] == {"count": 30} and old["Leprechaun gold sparks"] == {"count": 30}, [gone, nowhere])


## The rifle's grenade (the user's idea, 2026-12-15): it goes off on what it touches; shot in the air,
## by any gun, it goes off bigger; your own blast throws you and doesn't hurt.
func _grenade_checks(player, at: Vector3) -> void:
	root.get_node("Lab").set_value("Assault rifle", "right_mouse", 1)   # (the grenade: Burn Out is first)
	await _grenade_checks_on(player, at)
	root.get_node("Lab").set_value("Assault rifle", "right_mouse", null)


func _grenade_checks_on(player, at: Vector3) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var gun = player.gun
	var ars = player.arsenal
	var rifle: int = W.slot_of(&"rifle")
	var sd = load("res://resources/weapons/rifle/grenade_shot.tres")
	var dummy := func(pos: Vector3) -> Node3D:
		var d = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
		root.add_child(d)
		d.health.max_health = 100000.0
		d.health.health = 100000.0
		d.global_position = pos
		return d
	var lost := func(d) -> float: return 100000.0 - d.health.health
	var acts := {}
	var on_hit := func(_d, act, r) -> void: acts[act] = float(acts.get(act, 0.0)) + r.damage
	var did := []
	var on_did := func(what) -> void: did.append(what)
	ars.landed.connect(on_hit)
	player.did.connect(on_did)

	# 0. The Lab shows a gun only the right mouse settings it uses, named so they say what they do.
	var lab = root.get_node("Lab")
	var shown := func(section: String) -> Array:
		return lab.find_section(section).props.map(func(p) -> String: return p["name"]).filter(func(n: String) -> bool: return n.begins_with("second_") or n == "kick_push")
	var lists := {"rifle": shown.call("Assault rifle"), "shotgun": shown.call("Shotgun"), "pistol": shown.call("Pistol"), "sniper": shown.call("Sniper")}
	_check("lab: each gun shows only the right mouse settings it uses, in plain words",
		lists == {"rifle": ["second_damage", "second_rest", "kick_push"], "shotgun": ["second_rounds", "second_damage", "second_rest", "kick_push"],
			"pistol": ["second_rest"], "sniper": []} \
		and LabNames.of("Assault rifle", "second_rest") == "Cooldown" and lab.knob_doc("Assault rifle", "second_rest").contains("grenade") \
		and lab.panel.search.matches("explosion ring width").size() == LabLayout.EXPLOSIONS.size(), lists)

	# Every setting's name fits its row without the code's shorthand, and no two in one group share one; a description
	# never shows a variable's name. (Online ones keep theirs.)
	var font := ThemeDB.fallback_font
	var bad := []
	var seen_n := 0
	for s: String in lab.section_titles():
		var used := {}
		for p: Dictionary in lab.find_section(s).props:
			var n: String = p["name"]
			if p["usage"] & PROPERTY_USAGE_GROUP:
				used = {}
				continue
			if s == "Online" or n.begins_with("friend_") or n.begins_with("fling_") or n == "hook_stagger_player":
				continue
			seen_n += 1
			var name: String = LabNames.of(s, n)
			if used.has(name):
				bad.append("%s/%s: same name as %s" % [s, n, used[name]])
			if font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > 180.0:
				bad.append("%s/%s: too long" % [s, n])
			if Array(name.split(" ")).any(func(w: String) -> bool: return LabNames.WORDS.has(w)):
				bad.append("%s/%s: the code's shorthand (scripts/lab/lab_names.gd)" % [s, n])
			used[name] = n
	_check("lab: every setting's name fits, has no code shorthand, and is there once in a group", bad.is_empty() and seen_n > 1500, [seen_n, bad.slice(0, 12)])

	# An explosion looks as big as what it hurts, and its size slider changes only the look.
	var fx = root.get_node("Fx")
	var Book = load("res://scripts/fx/effect_book.gd")
	var far: Vector3 = at + Vector3(0, 40, 0)
	var widest := func(size: float) -> float:
		BARREL.explosion_size = size
		var before: Array = fx.world().get_children()
		fx.explosion(far, 4.0, Color.ORANGE, BARREL)
		var new_ones: Array = fx.world().get_children().filter(func(c) -> bool: return c is MeshInstance3D and c.mesh == fx.stage.ball and not before.has(c))
		var most := 0.0
		for i in 40:
			await process_frame
			for m in new_ones:
				if is_instance_valid(m):
					most = maxf(most, m.scale.x * 0.5)
		return most
	var wide := [await widest.call(1.0), await widest.call(0.5)]
	BARREL.explosion_size = 1.0
	# The ring round it: its width is its own slider.
	var band := func(w: float) -> float:
		BARREL.explosion_ring_width = w
		var before: Array = fx.world().get_children()
		fx.explosion(far, 4.0, Color.ORANGE, BARREL)
		for c in fx.world().get_children():
			if c is MeshInstance3D and c.mesh is TorusMesh and not before.has(c):
				return c.mesh.outer_radius - c.mesh.inner_radius
		return -1.0
	var bands := [band.call(0.15), band.call(0.5)]
	BARREL.explosion_ring_width = 0.02
	_check("explosion: the ring's width slider sets how wide it is", is_equal_approx(bands[0], 0.15) and is_equal_approx(bands[1], 0.5), bands)
	# The rings along the ground: wider, but as flat and as far out as before.
	var flat := func(w: float) -> Array:
		fx.ground_ring.width = w
		var before: Array = fx.world().get_children()
		fx.shockwave(far, 4.0, Color.ORANGE)
		for c in fx.world().get_children():
			if c is MeshInstance3D and c.mesh is TorusMesh and not before.has(c):
				var wide_by: float = c.mesh.outer_radius - c.mesh.inner_radius
				return [wide_by, wide_by * c.scale.y, c.mesh.outer_radius]
		return [-1.0, -1.0, -1.0]
	var thin: Array = flat.call(0.15)
	var thick: Array = flat.call(0.5)
	fx.ground_ring.width = 0.15
	_check("ground rings: the width slider makes them wider, not taller or bigger", is_equal_approx(thin[0], 0.15) and is_equal_approx(thick[0], 0.5) and absf(thin[1] - thick[1]) < 0.001 and thin[2] == thick[2], [thin, thick])
	# An explosion's sparks: their own settings, as many as asked; no other burst's change them.
	var sparks := func(go: Callable) -> Array:
		var before: Array = fx.world().get_children()
		go.call()
		return fx.world().get_children().filter(func(c: Node) -> bool: return c is GPUParticles3D and not before.has(c))
	var boom := func() -> void: fx.explosion(far, 4.0, Color.ORANGE, BARREL)
	lab.set_value("Parry sparks", "size", 9.0)
	lab.set_value("Hasp: kill sparks", "count", 7)
	lab.set_value("Pistol hit sparks", "opacity", 0.2)
	lab.set_value("FX", "impacts_enabled", false)
	lab.set_value("Hasp: kill", "kill_bursts_enabled", false)
	lab.set_value("Barrel explosion sparks", "max_distance", 0.0)
	var plain: Array = sparks.call(boom)
	lab.set_value("Barrel explosion sparks", "count", 3000)
	lab.set_value("Barrel explosion sparks", "opacity", 0.5)
	lab.set_value("Barrel explosion sparks", "pattern", 3)
	var many: Array = sparks.call(boom)
	lab.set_value("Barrel explosion sparks", "max_distance", 5.0)
	var limits := []   # (0 = no limit; 5 m is 5 m, however big the explosion is)
	for go: Callable in [func() -> void: fx.explosion(far, 3.5, Color.ORANGE, BARREL), func() -> void: fx.explosion(far, 7.0, Color.ORANGE, BARREL)]:
		limits.append(snappedf(sparks.call(go)[0].process_material.get_shader_parameter("farthest"), 0.01))
	_check("sparks: Max Distance is how far they get however big the explosion is; 0 = no limit",
		plain[0].process_material.get_shader_parameter("farthest") == 0.0 and limits == [5.0, 5.0], limits)
	lab.set_value("Barrel explosion sparks", "max_distance", null)
	var found: Array = lab.panel.search.matches("spark").filter(func(m) -> bool: return m.info.name == "max_distance").map(func(m) -> String: return m.section)
	_check("lab: searching \"spark\" finds how far every kind of spark goes", found.size() == LabLayout.EXPLOSIONS.size() + 1 + load("res://scripts/fx/effect_book.gd").kills_shown().size() * 4 + LabLayout.SPARKS_OF.size() + 1 - 2,   # (the slam's and the hook's pieces aren't sparks)
		 [found.size(), found])
	lab.set_value("Hasp: kill", "kill_bursts_enabled", null)
	var simple: Array = sparks.call(func() -> void: fx.kill(far, Color.RED, [], Vector3.RIGHT, load("res://resources/fx/kills/hasp.tres")))
	_check("kill: no enemy explodes as it comes: one small burst (14 sparks from a Hasp), and nothing of the big one's settings touches it",
		simple.size() == 1 and simple[0].amount == 14 and Book.KILLS.all(func(k: Array) -> bool: return not k[1].big_explosion and k[1].bits.count <= 40), simple.map(func(p) -> int: return p.amount))
	lab.set_value("Hasp: kill", "big_explosion", true)
	var kill: Array = sparks.call(func() -> void: fx.kill(far, Color.RED, [], Vector3.RIGHT, load("res://resources/fx/kills/hasp.tres")))
	lab.set_value("Hasp: kill", "big_explosion", null)
	var par: Array = sparks.call(func() -> void: fx.spray(fx.parry_sparks, far, Vector3.UP, [Color.WHITE]))
	var par_size: float = par[0].process_material.get_shader_parameter("width") / 0.08
	for k: Array in [["Parry sparks", "size"], ["Hasp: kill sparks", "count"], ["Pistol hit sparks", "opacity"], ["FX", "impacts_enabled"], ["Barrel explosion sparks", "count"], ["Barrel explosion sparks", "opacity"], ["Barrel explosion sparks", "pattern"]]:
		lab.set_value(k[0], k[1], null)
	_check("explosion: 3000 sparks when 3000 are asked for, flying the way they're set; nothing set for kills, hits or parries touches them",
		plain.size() == 1 and plain[0].amount == 300 and plain[0].transparency == 0.0 and many[0].amount == 3000 and is_equal_approx(many[0].transparency, 0.5)
		and many[0].process_material.get_shader_parameter("pattern") == 3, [plain.size(), many.size()])
	_check("kill, with the big explosion on: three layers of sparks, the streaks fly the way the hit went; the flask's burst stays small", kill.size() == 3
		and (kill[0].process_material.get_shader_parameter("way") as Vector3).x > 0.9 and sparks.call(func() -> void: fx.kill_burst(far, Color.RED))[0].amount == 14, kill.size())
	_check("sparks: kills' and parries' own settings stay theirs", kill[0].amount == 7 and par[0].amount == 16 and is_equal_approx(par_size, 9.0) and par[0].transparency == 0.0, [kill[0].amount, par[0].amount, par_size])
	# A number typed past the slider's end is taken, and the slider reaches further from then on.
	lab.open()
	var rw: Control = load("res://scripts/lab/lab_row.gd").new("Barrel explosion", lab.setting_info("Barrel explosion", "explosion_light"))
	root.add_child(rw)
	rw.refresh()
	var typed: SpinBox = rw.find_children("*", "SpinBox", true, false)[0]
	typed.value = 500.0
	_check("lab: a number typed past the slider is taken and the slider grows", is_equal_approx(BARREL.explosion_light, 500.0) and is_equal_approx(typed.max_value, 1000.0), [BARREL.explosion_light, typed.max_value])
	rw.queue_free()
	lab.set_value("Barrel explosion", "explosion_light", null)
	lab.close()
	_check("explosion: its fire reaches as far as it hurts (4 m); the size slider halves it", absf(wide[0] - 4.0) < 0.3 and absf(wide[1] - 2.0) < 0.2, wide)

	# 1. It costs no rounds, goes with an empty magazine, leaves a reload running, then rests.
	await _hold_weapon(player, rifle)
	await _second_ready(player, gun, at + Vector3(0, 0.1, 0), 30.0)
	gun.ammo = 0
	gun.start_reload()
	await _frames(3)
	var went: bool = gun.try_second()
	var one = _grenade()
	var again: bool = gun.try_second()
	_check("grenade: no rounds, goes on an empty magazine, the reload carries on, it rests between two", went and one != null and gun.reloading and gun.ammo == 0 and not again, [went, one, gun.reloading, gun.ammo, again])
	await _until(func() -> bool: return _grenade() == null, 360)
	await _hitstop_over()

	# 2. On what it touches: full on that one, nothing for one 5 m to the side.
	await _second_ready(player, gun, at + Vector3(0, 0.1, 0), 0.0)
	var d1 = dummy.call(at + Vector3(0, 0, -8))
	var d2 = dummy.call(at + Vector3(5.4, 0, -8))
	await _frames(2)
	_aim_at(player, _combat().center(d1))
	await _frames(1)
	acts.clear()
	did.clear()
	gun.try_second()
	await _until(func() -> bool: return _grenade() == null, 120)
	var touch := [lost.call(d1), lost.call(d2), acts.duplicate(), did.has(&"airburst")]
	d1.queue_free()
	d2.queue_free()
	await _hitstop_over()
	_check("grenade: it goes off on what it touches (a direct hit and the blast), counted as the grenade, not as a burst in the air",
		touch[0] > sd.damage + sd.blast_damage * 0.5 and touch[1] == 0.0 and touch[2].keys() == [&"grenade"] and not touch[3], touch)

	await _own_explosion_checks(player, gun, at)
	await _own_effects_checks(player, at)

	# 3. Shot in the air, by each gun: it goes off there, over 5 m away too. A wall in front of it: nothing.
	var shots := {}
	for how in [&"rifle", &"pistol", &"shotgun", &"sniper", &"shotgun2", &"shotgun3", &"wall"]:   # (the shotgun a few times: its pellets spread at random)
		await _hold_weapon(player, rifle)
		await _second_ready(player, gun, at + Vector3(0, 0.1, 0), 35.0)
		gun.try_second()
		var g = _grenade()
		if how != &"wall":
			await _hold_weapon(player, W.slot_of(StringName(String(how).rstrip("23"))))
		await _until(func() -> bool: return not is_instance_valid(g) or g.age > 0.75, 120)
		if not is_instance_valid(g):
			shots[how] = "gone"
			continue
		g.set_physics_process(false)   # (held still: this is about the hit, not about the test's aim)
		var under: Vector3 = g.global_position
		var d = dummy.call(under + Vector3(4.6, -1.0, 0))
		var box: Node = null
		if how == &"wall":
			box = _test_box(player.camera.global_position.lerp(under, 0.5), Vector3(3, 3, 0.4))
		await _frames(2)
		_aim_at(player, under)
		await _frames(1)
		_aim_at(player, under)
		gun.reloading = false
		gun.ammo = gun.stats.magazine_size
		gun._cooldown = 0.0
		acts.clear()
		did.clear()
		var fired: bool = gun.try_fire()
		shots[how] = [fired, is_instance_valid(g) and g.shot_down, lost.call(d), acts.get(&"grenade", 0.0) > 0.0, did.has(&"airburst")]
		if is_instance_valid(g):
			g.queue_free()
		if box != null:
			box.queue_free()
		d.queue_free()
		await _hitstop_over()
		await _frames(3)
	var good := true
	for how in [&"rifle", &"pistol", &"shotgun", &"sniper", &"shotgun2", &"shotgun3"]:
		good = good and shots[how] is Array and shots[how][0] and shots[how][1] and shots[how][2] > sd.blast_damage * 0.5 and shots[how][3] and shots[how][4]
	_check("grenade: any gun sets it off in the air, bigger (it reaches 4.7 m away, which a touch doesn't); a wall in between stops the shot",
		good and shots[&"wall"] is Array and shots[&"wall"][0] and not shots[&"wall"][1] and shots[&"wall"][2] == 0.0, shots)

	# 4. Holding left mouse while you throw it doesn't blow it up in your face; with no waiting time it does.
	var held := {}
	var wait_was: float = sd.shoot_after
	for how in [[wait_was, 0.1], [wait_was, 12.0], [0.0, 0.1]]:   # (on the ground, in the air where you fall with it, and without the wait)
		sd.shoot_after = how[0]
		await _hold_weapon(player, rifle)
		await _second_ready(player, gun, at + Vector3(0, how[1], 0), 0.0)
		gun.trigger_held = true
		gun.try_second()
		var g = _grenade()
		var burst := false
		var n0: int = gun.ammo
		var ended := [false]
		g.tree_exiting.connect(func() -> void: ended[0] = g.shot_down)
		for i in 40:
			await physics_frame
			if not is_instance_valid(g):
				break
		burst = ended[0]
		gun.trigger_held = false
		held[how] = [burst, n0 - gun.ammo]
		if is_instance_valid(g):
			g.queue_free()
		await _hitstop_over()
		await _frames(5)
	sd.shoot_after = wait_was
	_check("grenade: with left mouse held it still flies off (shoot_after, and it drops out of your line of fire)",
		not held[[wait_was, 0.1]][0] and not held[[wait_was, 12.0]][0] and held[[wait_was, 0.1]][1] >= 3 and held[[wait_was, 12.0]][1] >= 3 and held[[0.0, 0.1]][0], held)

	# 5. At your feet: up you go, unhurt.
	var inv: bool = player.invulnerable
	player.invulnerable = false
	await _hold_weapon(player, rifle)
	await _second_ready(player, gun, at + Vector3(0, 0.1, 0), -89.0)
	var h0: float = player.health
	var y0: float = player.global_position.y
	gun.try_second()
	var top := 0.0
	for i in 70:
		await physics_frame
		top = maxf(top, player.global_position.y - y0)
	_check("grenade: at your feet it throws you up (far over a jump's 1.6 m) and doesn't hurt", top > 3.0 and player.health == h0, [top, h0, player.health])
	player.invulnerable = inv
	ars.landed.disconnect(on_hit)
	player.did.disconnect(on_did)
	await _hitstop_over()


## The pistol's right mouse (the user's idea, 2026-12-16): an unfired bullet tossed up; hit in the air with any
## weapon it ignites and flies at an enemy. Every weapon is used for real (its button), with the enemy off to the
## side where that weapon can't reach it: what hurts it is the burning bullet.
func _toss_checks(player, at: Vector3) -> void:
	root.get_node("Lab").set_value("Pistol", "right_mouse", 1)   # (the tossed bullet: the charged shot is first)
	await _toss_checks_on(player, at)
	root.get_node("Lab").set_value("Pistol", "right_mouse", null)


func _toss_checks_on(player, at: Vector3) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var KS = load("res://scripts/projectiles/shot.gd")
	var sd = load("res://resources/weapons/pistol/tossed_bullet_shot.tres")
	var burning = sd.ignites
	var weak: float = burning.damage * 1.5   # (a HASP's core is its weak spot: 1.5 times)
	var gun = player.gun
	var ars = player.arsenal
	var inv: bool = player.invulnerable
	player.invulnerable = true
	var pistol: int = W.slot_of(&"pistol")
	var in_air := func(what) -> Array: return get_nodes_in_group("shots").filter(func(k) -> bool: return k.def == what and not k.ended and not k.is_queued_for_deletion())
	var did := []
	var on_did := func(what) -> void: did.append(what)
	player.did.connect(on_did)

	# 1. Tossed and left alone: one round, left mouse free at once, it goes up and comes down through nobody's
	# harm, and it's gone on the floor. It rests before the next.
	await _hold_weapon(player, pistol)
	var f = await _hasp_at(player, at, 2.5, {"max_health": 5000.0})
	await _second_ready(player, gun, at + Vector3(0, 0.1, 2.5), 0.0)
	var pitch: float = player.head.rotation.x
	var tossed: bool = gun.try_second()
	var b: Array = in_air.call(sd)
	var left: int = gun.stats.magazine_size - gun.ammo
	var again: bool = gun.try_second()
	var y0: float = b[0].global_position.y if not b.is_empty() else 0.0
	var top := 0.0
	var air := 0
	while not (in_air.call(sd) as Array).is_empty() and air < 300:
		top = maxf(top, b[0].global_position.y - y0)
		await physics_frame
		air += 1
	_check("toss: one round, up over 1.5 m and down again in about a second, it hurts nobody, no recoil, and it rests before the next",
		tossed and b.size() == 1 and left == 1 and not again and top > 1.5 and top < 2.2 and air > 50 and air < 110 and f.health.health == 5000.0
		and absf(player.head.rotation.x - pitch) < 0.001 and (in_air.call(burning) as Array).is_empty(), [tossed, b.size(), left, again, top, air, f.health.health])
	await _crowd_free([f])

	# ...with no Forward Speed it still goes up, as high, and takes your own speed along.
	var forward: float = sd.speed
	sd.speed = 0.0
	await _second_ready(player, gun, at + Vector3(0, 0.1, 2.5), 0.0)
	player.velocity = Vector3(6.0, 0, 0)
	var straight: bool = gun.try_second()
	b = in_air.call(sd)
	var went: Vector3 = b[0].velocity if not b.is_empty() else Vector3.ZERO
	sd.speed = forward
	_check("toss: at Forward Speed 0 it still flies up, with your own speed", straight and absf(went.y - sd.toss_up) < 0.5 and absf(went.x - 6.0 * sd.toss_carry) < 0.5 and absf(went.z) < 0.1, [straight, went])
	player.velocity = Vector3.ZERO
	await _until(func() -> bool: return (in_air.call(sd) as Array).is_empty(), 300)

	# 2. A real toss, shot in the air by the same pistol, the real way: aimed at it, clicked.
	f = await _hasp_at(player, at, 12.0, {"max_health": 5000.0})
	f.set_physics_process(false)
	await _second_ready(player, gun, at + Vector3(0, 0.1, 12), 0.0)
	player.style._ensure_fight()
	player.style.fight["used"].clear()
	did.clear()
	gun.try_second()
	await _frames(20)
	b = in_air.call(sd)
	_aim_at(player, b[0].global_position)
	await _frames(1)
	_aim_at(player, b[0].global_position)
	var shot: bool = gun.try_fire()
	await _until(func() -> bool: return f.health.health < 5000.0, 60)
	_check("toss: shot in the air by the pistol, it ignites and hits the enemy on its weak spot, told and credited as the toss",
		shot and absf(5000.0 - f.health.health - weak) < 0.1 and did.count(&"ignited") == 1 and did.count(&"bullet_chain") == 0 and player.style.fight["used"].keys() == ["pistol/toss"],
		[shot, 5000.0 - f.health.health, did.count(&"ignited"), player.style.fight["used"].keys()])
	await _crowd_free([f])
	await _hitstop_over()

	# 3. Every weapon, and the fist: a bullet hanging in front of you, the enemy off to the side.
	var hang = sd.duplicate()
	hang.gravity = 0.0
	hang.toss_up = 0.0
	hang.life = 30.0
	player.buttons.always_read = true
	var lit := {}
	var slots: Array = [-1]
	for d in W.LIST:
		if d.id != &"test_launcher":
			slots.append(W.slot_of(d.id))
	for slot: int in slots:
		var name: String = String(W.def(slot).id) if slot >= 0 else "fist"
		f = await _hasp_at(player, at, 9.0, {"max_health": 5000.0})
		f.set_physics_process(false)
		f.global_position = at + Vector3(8, 0, 2)
		await _hold_weapon(player, slot if slot >= 0 else pistol)
		await _second_ready(player, gun, at + Vector3(0, 0.1, 9), 0.0)
		var eye: Vector3 = player.camera.global_position
		var k = KS.fire_yours(hang, player, W.def(pistol), eye + Vector3(0, 0, -1.7), Vector3(0, 0, -0.01), null, null, 0.001)
		k.velocity = Vector3.ZERO
		await _frames(10)
		if slot < 0:
			player.fist.punch()
		else:
			Input.action_press("fire")
			await _frames(45 if gun.charges() else 12)
			Input.action_release("fire")
		await _until(func() -> bool: return f.health.health < 5000.0, 90)
		lit[name] = [not is_instance_valid(k) or k.ended, snappedf(5000.0 - f.health.health, 0.1)]
		for left_over in get_nodes_in_group("shots"):
			left_over.queue_free()
		await _crowd_free([f])
		await _hitstop_over()
		await _frames(20)
	player.buttons.always_read = false
	_check("toss: every weapon and your fist ignite a bullet in the air, and it flies at an enemy they can't reach themselves",
		lit.size() >= 13 and lit.values().all(func(v) -> bool: return v[0] and absf(v[1] - weak) < 0.1), lit)

	# 4. Which enemy: the one nearest your crosshair, not the nearest one; not one behind a wall; none: where you look.
	# And a wall between you and the bullet: a swing doesn't reach it.
	await _hold_weapon(player, pistol)
	var near = await _hasp_at(player, at, 12.0, {"max_health": 5000.0})
	var far = _spawn_fighter(at, {"max_health": 5000.0}, HASP)
	far.target = player
	for e in [near, far]:
		e.set_physics_process(false)
	var took := []
	var wall = null
	for how in ["open", "walled", "nobody"]:
		near.global_position = at + Vector3(-5, 0, 8)
		far.global_position = at + Vector3(2, 0, -12)
		if how == "walled":
			wall = _test_box(at + Vector3(2, 3, -9), Vector3(6, 14, 0.5))
		if how == "nobody":
			wall.queue_free()
			await _crowd_free([near, far])
		await _second_ready(player, gun, at + Vector3(0, 0.1, 12), 0.0)
		var n0: float = near.health.health if how != "nobody" else 0.0
		var f0: float = far.health.health if how != "nobody" else 0.0
		var k = KS.fire_yours(hang, player, W.def(pistol), player.camera.global_position + Vector3(0, 0, -3), Vector3(0, 0, -0.01), null, null, 0.001)
		k.velocity = Vector3.ZERO
		await _frames(10)
		k.set_off()
		if how == "nobody":
			var out: Array = in_air.call(burning)
			took.append(out.size() == 1 and (out[0].velocity.normalized() as Vector3).dot(-player.camera.global_basis.z) > 0.999)
			for o in out:
				o.queue_free()
			continue
		await _until(func() -> bool: return near.health.health < n0 or far.health.health < f0, 90)
		took.append("near" if near.health.health < n0 else ("far" if far.health.health < f0 else "none"))
		await _hitstop_over()
	var hidden = KS.fire_yours(hang, player, W.def(pistol), player.camera.global_position + Vector3(0, 0, -2), Vector3(0, 0, -0.01), null, null, 0.001)
	hidden.velocity = Vector3.ZERO
	var pane = _test_box(at + Vector3(0, 2, 11), Vector3(4, 4, 0.1))
	await _frames(10)
	var through: bool = KS.ignite_where(tree, player.camera.global_position, func(_p, _s) -> bool: return true)
	pane.queue_free()
	await _frames(3)
	var open: bool = KS.ignite_where(tree, player.camera.global_position, func(_p, _s) -> bool: return true)
	_check("toss: it flies at the enemy nearest your crosshair, not at one behind a wall, and where you look when there's nobody; a swing doesn't reach it through a wall",
		took == ["far", "near", true] and not through and open, [took, through, open])
	for left_over in get_nodes_in_group("shots"):
		left_over.queue_free()

	# 5. Chained: three in the air, one hit: it goes through all of them (a wall keeps one out), does three times the
	# damage, and the style feed counts each bounce. Its range at 0: each on its own.
	f = await _hasp_at(player, at, 12.0, {"max_health": 5000.0})
	f.set_physics_process(false)
	var chained := {}
	for how in ["three", "walled", "no range"]:
		if how == "no range":
			hang.chain_range = 0.0
		var n0: float = f.health.health
		did.clear()
		player.style.feed.clear()
		await _second_ready(player, gun, at + Vector3(0, 0.1, 12), 0.0)
		var ks := []
		for x: float in [0.0, 3.0, 6.0]:
			var k = KS.fire_yours(hang, player, W.def(pistol), player.camera.global_position + Vector3(x - 3.0, 0, -3), Vector3(0, 0, -0.01), null, null, 0.001)
			k.velocity = Vector3.ZERO
			ks.append(k)
		var box = _test_box(at + Vector3(1.5, 2, 9), Vector3(0.2, 6, 3)) if how == "walled" else null
		await _frames(10)
		ks[0].set_off()
		await _until(func() -> bool: return f.health.health < n0, 120)
		await _frames(5)
		var line: Array = player.style.feed.filter(func(e) -> bool: return String(e["key"]).contains("bullet_chain"))
		chained[how] = [snappedf(n0 - f.health.health, 0.1), did.count(&"bullet_chain"), line.reduce(func(sum, e) -> int: return sum + int(e["count"]), 0), (in_air.call(hang) as Array).size()]
		if box != null:
			box.queue_free()
		for left_over in get_nodes_in_group("shots"):
			left_over.queue_free()
		await _hitstop_over()
		await _frames(3)
	_check("toss: hit one of three in the air and it bounces off the others first: triple damage, points for each bounce; not through a wall, not with no range",
		absf(chained["three"][0] - weak * 3.0) < 0.2 and chained["three"].slice(1) == [2, 2, 0] and absf(chained["walled"][0] - weak * 2.0) < 0.2
		and chained["walled"].slice(1) == [1, 1, 1] and absf(chained["no range"][0] - weak) < 0.2 and chained["no range"].slice(1) == [0, 0, 2], chained)
	await _crowd_free([f])

	# 6. An enemy with a head gets it in the head (times the pistol's head bonus); switched off, in the body.
	var g = _spawn_fighter(at, {"max_health": 5000.0}, "res://scenes/enemies/gunner_dummy.tscn")
	g.target = player
	await _frames(3)
	g.set_physics_process(false)
	var heads := []
	for on in [true, false]:
		hang.weak_aim = on
		var n0: float = g.health.health
		var k = KS.fire_yours(hang, player, W.def(pistol), player.camera.global_position + Vector3(2, 0, -3), Vector3(0, 0, -0.01), null, null, 0.001, 1.0, gun.stats.head_mult)
		k.velocity = Vector3.ZERO
		await _frames(10)
		k.set_off()
		await _until(func() -> bool: return g.health.health < n0, 120)
		heads.append(snappedf(n0 - g.health.health, 0.1))
		await _hitstop_over()
	_check("toss: it goes for the head, double damage; told not to, the middle of the body", absf(heads[0] - burning.damage * gun.stats.head_mult) < 0.1 and absf(heads[1] - burning.damage) < 0.1, heads)
	await _crowd_free([g])

	# A weak spot on its far side isn't one it can fly at: the test dummy's weak back, from the front and from behind.
	var d2 = _spawn_fighter(at)
	await _frames(3)
	var back: Vector3 = d2.get_node("Body/Back").spot()[0]
	var out_way: Vector3 = ((back - _combat().center(d2)) * Vector3(1, 0, 1)).normalized()
	var none := PackedStringArray()
	_check("toss: a weak back is only aimed at from behind", _combat().weak_spot(d2, back - out_way * 8.0, none, 1.0).distance_to(_combat().center(d2)) < 0.01
		and _combat().weak_spot(d2, back + out_way * 8.0, none, 1.0).distance_to(back) < 0.01)
	await _crowd_free([d2])
	player.did.disconnect(on_did)
	player.invulnerable = inv
	await _hitstop_over()
	await _frames(5)


## Thrown up in the middle of its leap, an enemy stops coming; slammed up there, it's spiked into the floor.
func _thrown_up_checks(player, at: Vector3) -> void:
	var gun = player.gun
	var inv: bool = player.invulnerable
	player.invulnerable = true
	var f2 = await _hasp_at(player, at, 9.0)
	f2.reflexes.reflexes.clear()
	f2.notice()
	await _second_ready(player, gun, at + Vector3(0, 0.1, 9), 0.0)
	f2.start_move(f2.def.moves[0])
	var leapt: bool = await _until(func() -> bool: return f2.flight != null, 200)
	await _frames(8)
	var flying: bool = f2.flight != null
	var p1: Vector3 = f2.global_position
	_throw_up(f2, player)
	var up := 0.0
	for i in 30:
		await physics_frame
		up = maxf(up, f2.global_position.y - p1.y)
	var on: float = Vector2(f2.global_position.x - p1.x, f2.global_position.z - p1.z).length()
	_check("thrown up: caught in the middle of its leap, it stops coming and goes up", leapt and flying and f2.flight == null and up > 2.0 and on < 1.0, [leapt, flying, up, on])
	await _crowd_free([f2])
	await _hitstop_over()

	var f3 = await _hasp_at(player, at, 3.5)
	await _second_ready(player, gun, at + Vector3(0, 0.1, 3.5), 0.0)
	var reacted := []
	f3.conditions.reacted.connect(func(r) -> void: reacted.append(r.id))
	_throw_up(f3, player)
	await _frames(6)
	player.launch(Vector3.UP * player.jump_velocity)
	await _until(func() -> bool: return player.slam.can_slam(), 60)
	player.slam.start()
	await _until(func() -> bool: return not reacted.is_empty(), 60)
	_check("thrown up: slam it and it's spiked into the floor", reacted.has(&"spike"), reacted)
	await _crowd_free([f3])
	await _hitstop_over()
	player.invulnerable = inv


## The Vulnerable condition: everything does double damage to it for 3 s, on a boss too; it glows and fades.
func _vulnerable_checks(player, at: Vector3) -> void:
	var ST = load("res://scripts/combat/strike.gd")
	var rifle = load("res://resources/weapons/rifle/rifle_weapon.tres")
	var got := {}
	for who in ["light", "boss"]:
		var f = await _hasp_at(player, at, 6.0, {"max_health": 5000.0, "tier": 3} if who == "boss" else {"max_health": 5000.0})
		var low := func() -> Vector3: return f.global_position + Vector3.UP * 0.5   # (never its head)
		var hit := func() -> float: return _combat().strike(f, &"hit", 10.0, low.call(), ST.of(rifle)).damage
		var before: float = hit.call()
		f.conditions.meters.clear()   # (the rifle's rattle)
		f.conditions.apply(load("res://resources/conditions/exposed.tres"))
		await _frames(1)
		var glow: float = f.feel.mark_glow_now()
		var during: float = hit.call() / before
		var t := 0
		var dimmer := false
		while f.conditions.has_id(&"exposed") and t < 400:
			await physics_frame
			t += 1
			if t == 90:
				dimmer = f.feel.mark_glow_now() < glow * 0.8 and f.feel.mark_glow_now() > 0.0
		await _hitstop_over()
		got[who] = [glow > 0.3, dimmer, f.feel.mark_glow_now() == 0.0, during, t / 60.0, hit.call() / before]
		await _crowd_free([f])
		await _hitstop_over()
	_check("vulnerable: everything does double damage to it for 3 s, a boss too; it glows and fades",
		got.values().all(func(g) -> bool: return g[0] and g[1] and g[2] and absf(g[3] - 2.0) < 0.01 and g[4] > 2.8 and g[4] < 3.6 and absf(g[5] - 1.0) < 0.01), got)


## Switching is quick, and a click made during it fires the weapon coming up, however early you
## clicked (from a gun or from the sword, left mouse or right). A click that was for the old one
## doesn't carry over.
func _quick_switch_checks(player, at: Vector3) -> void:
	root.get_node("Lab").set_value("Pistol", "right_mouse", 1)   # (a click: the tossed bullet; the charged shot needs holding)
	await _quick_switch_checks_on(player, at)
	root.get_node("Lab").set_value("Pistol", "right_mouse", null)


func _quick_switch_checks_on(player, at: Vector3) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var gun = player.gun
	var ars = player.arsenal
	var pistol: int = W.slot_of(&"pistol")
	var shotgun: int = W.slot_of(&"shotgun")
	var used := []
	var on_used := func(d, a) -> void: used.append([d.id, a])
	ars.used.connect(on_used)
	player.buttons.always_read = true
	var took := {}
	var long: float = ars.swap_time
	for c in [["pistol", "fire", long, "shotgun"], ["pistol", "aim", long, "shotgun"], ["sword", "fire", long, "shotgun"], ["pistol", "fire", 0.5, "shotgun"],
			["shotgun", "fire", 0.5, "sword"], ["shotgun", "fire", 0.5, "hammer"], ["sword", "fire", 0.5, "hammer"], ["hammer", "fire", 0.5, "sword"]]:
		var to: int = W.slot_of(StringName(c[3]))
		ars.swap_time = c[2]   # (the last one: far longer than a click is kept otherwise)
		await _hold_weapon(player, shotgun)
		await _second_ready(player, gun, at + Vector3(0, 0.1, 0), 0.0)
		await _hold_weapon(player, W.slot_of(StringName(c[0])))
		await _frames(20)
		used.clear()
		ars.switch_to(to)
		Input.action_press(c[1])
		await _frames(2)
		Input.action_release(c[1])
		var t := 2
		while used.is_empty() and t < 60:
			await physics_frame
			t += 1
		took[c] = [t / 60.0, used.duplicate()]
		await _hitstop_over()
		await _frames(30)
	ars.swap_time = long
	var all_ok := long <= 0.16
	for c in took:
		var act: StringName = {"shotgun": &"kickback" if c[1] == "aim" else &"fire", "sword": &"slash", "hammer": &"fire"}[c[3]]
		all_ok = all_ok and took[c][1] == [[StringName(c[3]), act]] and took[c][0] <= c[2] + 0.06
	# Clicked on the pistol while it still rested, then switched: the shotgun stays quiet.
	await _hold_weapon(player, pistol)
	await _second_ready(player, gun, at + Vector3(0, 0.1, 0), 0.0)
	gun._cooldown = 0.4
	gun._fire_buffer_t = gun.fire_buffer
	gun._second_buffer_t = gun.fire_buffer
	ars.instance(pistol).second_cooldown = 0.4
	used.clear()
	ars.switch_to(shotgun)
	await _frames(40)
	var quiet: bool = used.is_empty() and ars.weapon == shotgun
	# Both settings at 0: the switch is instant (it still happens), a click still shoots (it's only
	# never kept for later).
	ars.swap_time = 0.0
	ars.switch_to(pistol)
	await _frames(2)
	var instant: bool = ars.weapon == pistol and not ars.swapping
	ars.swap_time = long
	var keep_buffer: float = gun.fire_buffer
	gun.fire_buffer = 0.0
	var zero := []
	for b in ["fire", "aim"]:
		await _second_ready(player, gun, at + Vector3(0, 0.1, 0), 0.0)
		used.clear()
		Input.action_press(b)
		await _frames(2)
		Input.action_release(b)
		await _frames(2)
		zero.append(used.duplicate())
	gun.fire_buffer = keep_buffer
	_check("switching: a switch time of 0 switches at once, and with early clicks off (0) a click still shoots, left and right mouse",
		instant and zero == [[[&"pistol", &"fire"]], [[&"pistol", &"toss"]]], [instant, zero])
	_check("switching: 0.15 s, and a click during it fires the weapon coming up (left or right mouse, guns, the sword and swung ones alike); a click for the old one doesn't carry over",
		all_ok and quiet, [long, took, quiet, used])
	player.buttons.always_read = false
	ars.used.disconnect(on_used)


## Attacking in the air slows your fall (Player.attack_float_time): every weapon and the fist, with
## the real buttons; it wears off; a held charge holds you; the plunge and the slam still dive.
func _air_attack_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var ars = player.arsenal
	var at := Vector3(0, 300, 1700)
	var floor_box := _test_box(at + Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	var keep := [player.attack_float_time, player.attack_float_fall, player.invulnerable]
	player.invulnerable = true
	await _frames(2)
	# Your trigger (or fist), down or up. (Without a window the mouse doesn't count: held by code, as the
	# range does.)
	var trigger := func(key: String, down: bool) -> void:
		if key == "melee":
			if down:
				player.fist.punch()
		elif player.held_handler() == player.sword:
			if down:
				player.sword.slash()
		elif player.held_handler() == player.swinger:
			player.swinger.held_by_code[&"fire"] = down
		else:
			player.gun.trigger_held = down
	# Falling at 20 m/s from 60 m up, `key` held for `held` frames from the start: your fall speed each frame.
	var drop := func(key: String, held: int, n: int, pitch := 0.0) -> Array:
		_put(player, at + Vector3(0, 60, 0))
		player.head.rotation.x = deg_to_rad(pitch)
		await _hitstop_over()
		player.global_position = at + Vector3(0, 60, 0)
		player.velocity = Vector3(0, -20, 0)
		var out := []
		for i in n:
			if key != "" and i == 1:
				trigger.call(key, true)
			if key != "" and i == 1 + held:
				trigger.call(key, false)
			await physics_frame
			out.append(snappedf(player.velocity.y, 0.01))
		if key != "":
			trigger.call(key, false)
		return out
	var ready := func() -> void:   # on the floor, everything loaded and settled
		_put(player, at + Vector3(0, 0.1, 0))
		player.head.rotation.x = 0.0
		await _frames(45)
	var plain: Array = await drop.call("", 0, 20)
	var rail = player.gun.stats_of(W.slot_of(&"rail"))
	var rail_in: bool = rail.in_loadout
	rail.in_loadout = true   # (not carried by default)
	var got := {}
	var bad := []
	for id: StringName in [&"pistol", &"rifle", &"shotgun", &"sniper", &"rail", &"sword", &"fire_bow", &"bomb_launcher", &"hammer", &"plasma_whip", &"chainsaw", &"boomerang"]:
		await ready.call()
		await _hold_weapon(player, W.slot_of(id))
		if ars.weapon != W.slot_of(id):
			bad.append([id, "never in hand"])
			continue
		var vy: Array = await drop.call("fire", 18, 20)
		got[id] = vy[19]
		if vy[19] < -player.attack_float_fall - 0.01 or vy[0] > -19.0:
			bad.append([id, vy])
	rail.in_loadout = rail_in
	await ready.call()
	var fist: Array = await drop.call("melee", 3, 20)
	_check("air attacks: every weapon and the fist slow your fall from 20 m/s to attack_float_fall (no attack: you keep falling)",
		bad.is_empty() and got.size() == 12 and fist[19] >= -player.attack_float_fall - 0.01 and plain[19] < -26.0, [plain[19], got, fist[19], bad])
	# One pistol shot: it holds you for attack_float_time, then you fall again. 0: off.
	await ready.call()
	await _hold_weapon(player, W.slot_of(&"pistol"))
	var one: Array = await drop.call("fire", 2, 60)
	var held_for: int = one.filter(func(v: float) -> bool: return v >= -player.attack_float_fall - 0.01).size()
	player.attack_float_time = 0.0
	await ready.call()
	var off: Array = await drop.call("fire", 2, 20)
	player.attack_float_time = keep[0]
	await ready.call()
	player.attack_float_fall = 0.0
	var still: Array = await drop.call("fire", 2, 20)
	player.attack_float_fall = keep[1]
	_check("air attacks: one shot holds you up for attack_float_time, then you fall again; time 0 is off; fall 0 hangs still",
		held_for >= int(keep[0] * 60.0) - 9 and held_for <= int(keep[0] * 60.0) + 2 and one[59] < -5.0 and off[19] < -26.0 and absf(still[19]) < 0.01, [held_for, one[59], off[19], still[19]])
	# Going up is never slowed.
	await ready.call()
	_put(player, at + Vector3(0, 60, 0))
	player.velocity = Vector3(0, 12, 0)
	trigger.call("fire", true)
	await _frames(4)
	var up_shot: float = player.velocity.y
	trigger.call("fire", false)
	await ready.call()
	_put(player, at + Vector3(0, 60, 0))
	player.velocity = Vector3(0, 12, 0)
	await _frames(4)
	_check("air attacks: a shot on the way up changes nothing", absf(up_shot - player.velocity.y) < 0.5 and up_shot > 8.0, [up_shot, player.velocity.y])
	# A held charge holds you past attack_float_time; dropping it lets you fall.
	await ready.call()
	await _hold_weapon(player, W.slot_of(&"fire_bow"))
	var drawn: Array = await drop.call("fire", 70, 72)
	_check("air attacks: a drawn bow holds you up as long as you hold it", drawn[65] >= -player.attack_float_fall - 0.01, drawn[65])
	# Looking down, the sword's slash is the plunge: a dive, not a float. So is the slam after a shot.
	await ready.call()
	await _hold_weapon(player, W.slot_of(&"sword"))
	var dive: Array = await drop.call("fire", 2, 20, -70.0)
	await ready.call()
	await _hold_weapon(player, W.slot_of(&"pistol"))
	_put(player, at + Vector3(0, 60, 0))
	trigger.call("fire", true)
	await _frames(3)
	trigger.call("fire", false)
	Input.action_press("slide")
	await _frames(4)
	var slam_vy: float = player.velocity.y
	Input.action_release("slide")
	_check("air attacks: the sword's plunge and a slam still dive", dive[19] < -30.0 and slam_vy < -30.0, [dive[19], slam_vy])
	await ready.call()
	player.invulnerable = keep[2]
	_put(player, Vector3(0, 0.05, 34))
	floor_box.queue_free()
	await _frames(5)
