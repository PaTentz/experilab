extends "res://tests/helpers/fight_suite.gd"
## How moving and fighting feel (MoveFeel, FightFeel): shakes, view kicks, the wind, freezes, kills.


func sections() -> Array:
	return [
		section("fov", "How fast the view widens, comes back and kicks", func() -> void: await _fov_time_checks(_p())),
		section("movefeel", "Shakes and view kicks of every move, the wind, the speed lines", func() -> void: await _move_feel_checks(_p())),
		section("fightfeel", "Freezes, shakes and view kicks of hits and kills", func() -> void: await _fight_feel_checks(_p())),
		section("clearfreezes", "The sword's freezes and the one for a hit on you", func() -> void: await _clear_freeze_checks(_p())),
		section("fistparry", "Your fist against a leap: on time, early, late, looking away", func() -> void: await _fist_parry_checks(_p())),
		section("parryrip", "The glint, a parry that opens instead of kills, and the rip", func() -> void: await _parry_rip_checks(_p())),
		section("firerate", "Every fire rate is the rate you get", func() -> void: await _fire_rate_checks(_p())),
		section("shotlook", "How shots look: speed, length, trail", func() -> void: await _shot_look_checks(_p())),
		section("popups", "Everything that pops up: how solid, how big, numbers adding up", func() -> void: await _pop_up_checks(_p())),
		section("colors", "The Lab's colours are all found by that word, and each changes what is drawn", func() -> void: await _color_checks(_p())),
		section("fxpreview", "Every effect file is in the preview scene and plays", func() -> void: await _fx_preview_checks(_p())),
		section("transparency", "The Lab's transparency sliders each reach what they are about", func() -> void: await _transparency_checks(_p())),
		section("fades", "The fade in and fade out times", func() -> void: await _fade_checks(_p())),
		section("balls", "Fire, smoke and flashes that move by themselves: their clock, and that they go", func() -> void: await _ball_checks()),
		section("contact", "The switch for contact shadows", func() -> void: await _contact_checks()),
		section("yourbody", "Your own arms: the hand is on what it holds", func() -> void: await _your_body_checks(_p())),
	]


func _feel_calm(player) -> void:
	var fx = root.get_node("Fx")
	fx.clear()
	player.camera._trauma = 0.0
	player.camera._fov_punch_target = 0.0
	player.camera._jolt = Vector3.ZERO
	player.camera._jolt_to = Vector3.ZERO


## [seconds the game is frozen for from now, view kick, shake]
func _feel_now(player) -> Array:
	var fx = root.get_node("Fx")
	return [snappedf(fx.freeze_left(), 0.001), snappedf(player.camera._fov_punch_target, 0.01), snappedf(player.camera._trauma, 0.001)]


func _move_feel_checks(player) -> void:
	var mf = player.move_feel
	var cam = player.camera
	# Every move that plays its feel has a knob for it, and they're the numbers they always were.
	var moves := {}
	for path: String in ["abilities/dash", "abilities/grapple/grapple", "abilities/slam", "abilities/slide", "abilities/wallrun", "player/player"]:
		var rx := RegEx.create_from_string("move_feel\\.play\\(&\"(\\w+)\"")
		for m in rx.search_all(FileAccess.get_file_as_string("res://scripts/%s.gd" % path)):
			_feel_calm(player)
			mf.play(StringName(m.get_string(1)))
			moves[m.get_string(1)] = _feel_now(player).slice(1)
	var always := {"dash": [8.0, 0.25], "rope_dash": [8.0, 0.2], "slingshot": [9.0, 0.12], "hook": [6.0, 0.15], "slam": [-4.0, 0.1],
		"slam_land": [0.0, 0.75], "slide": [3.0, 0.0], "wall_kick": [4.0, 0.15], "land": [0.0, 1.0]}
	_check("move feel: each move has its own shake and view kick, at the numbers it always had",
		moves.size() == always.size() and always.keys().all(func(m: String) -> bool: return str(moves.get(m)) == str(always[m])), moves)
	var by := []
	for much: float in [0.0, 0.5, 2.0]:
		mf.move_feel = much
		_feel_calm(player)
		mf.play(&"hook")
		by.append(_feel_now(player).slice(1))
	mf.move_feel = 1.0
	_check("move feel: one strength over all of it (none, half, double)", by == [[0.0, 0.0], [3.0, 0.075], [12.0, 0.3]], by)

	# A slam's landing: only its own shake (0.75, what it and a hard landing's came to together), a plain landing only the other.
	var landing := func(slams: bool, own: float, other: float) -> float:
		_feel_calm(player)
		mf.slam_land_shake = own
		mf.land_shake = other
		player.slam._slamming = slams
		player._air_vy = -player.slam.slam_speed
		player._on_land()
		return snappedf(cam._trauma, 0.001)
	var frame_was: int = player.slam.last_slam_frame
	var plain: float = landing.call(false, 0.75, 1.0)
	var plain_off: float = landing.call(false, 0.75, 0.0)
	var slammed: float = landing.call(true, 0.75, 1.0)
	var did_slam: bool = player.slam.last_slam_frame != frame_was
	var slam_off: float = landing.call(true, 0.0, 1.0)
	mf.slam_land_shake = 0.75
	mf.land_shake = 1.0
	_check("move feel: a slam's landing shakes only as Slam Land Shake says (0 = not at all), a plain one as Landing Shake says",
		did_slam and slammed == 0.75 and slam_off == 0.0 and plain == 0.4 and plain_off == 0.0, [did_slam, slammed, slam_off, plain, plain_off])
	# The dip of a landing: up to Max Landing Dip, other dips keep their own most.
	var dipped := func(most: float, fall_speed: float) -> float:
		cam.max_landing_dip = most
		cam._dip_vel = 0.0
		cam.land_impulse(fall_speed)
		return cam._dip_vel
	var dips := [dipped.call(6.0, 20.0), dipped.call(6.0, 60.0), dipped.call(12.0, 40.0), dipped.call(2.0, 40.0)]
	cam._dip_vel = 0.0
	cam.dip(9.0)
	dips.append(cam._dip_vel)
	cam.max_landing_dip = 6.0
	cam._dip_vel = 0.0
	cam.land_dip = 0.0
	_check("camera: a landing dips the view by how fast you fell, never past Max Landing Dip; a climb's dip isn't touched by it", dips == [5.0, 6.0, 10.0, 2.0, 6.0], dips)

	# Very fast: the view keeps growing to fast_full, the lines to their own speed_lines_most; the wind rises and dies down.
	var hud = get_first_node_in_group("hud")
	var inv: bool = player.invulnerable
	player.invulnerable = true
	_feel_calm(player)
	player.set_physics_process(false)
	var at_speed := func(v: Vector3) -> Array:
		player.velocity = v
		await _frames(150)
		return [snappedf(cam._fov_smooth - cam.base_fov, 0.1), hud.speed_lines._streaks.size(), snappedf(mf.wind, 0.01), mf._air.playing]
	var usual_top: float = player.run_speed + cam.max_speed_fov / cam.fov_per_speed
	var still: Array = await at_speed.call(Vector3.ZERO)
	var top: Array = await at_speed.call(Vector3(0, 0, -usual_top))
	var fast: Array = await at_speed.call(Vector3(0, 0, -80))
	var fall: Array = await at_speed.call(Vector3(0, -60, 0))
	mf.fast_view = 0.0
	mf.fast_lines = 0.0
	var old: Array = await at_speed.call(Vector3(0, 0, -80))
	mf.fast_view = 6.0
	mf.fast_lines = 1.0
	_check("move feel: the view widens 15 degrees at its usual most, 6 more at 80 m/s; twice the speed lines there (off: as before)",
		still[0] == 0.0 and absf(top[0] - 15.0) < 0.3 and absf(fast[0] - 21.0) < 0.3 and absf(old[0] - 15.0) < 0.3
			and fast[1] >= 65 and old[1] <= 40, [still, top, fast, old])
	_check("move feel: no wind standing, full wind at 60 m/s, falling counts", still[2] == 0.0 and not still[3] and fast[2] > 0.98 and fast[3]
		and fall[2] > 0.98 and fall[3], [still, fast, fall])
	player.process_mode = Node.PROCESS_MODE_DISABLED   # (as a lost fight leaves you)
	await _frames(150)
	var dead := [snappedf(mf.wind, 0.01), mf._air.playing]
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	_check("move feel: die at full speed and the wind stops", dead == [0.0, false], dead)
	var data: PackedByteArray = mf._air.stream.data
	var sum := 0.0
	var step := 0.0
	var last: int = data.decode_s16(data.size() - 2)
	var seam: int = absi(data.decode_s16(0) - last)
	for i in range(0, data.size() - 2, 2):
		var v: int = data.decode_s16(i)
		sum += float(v) * v
		step = maxf(step, absi(data.decode_s16(i + 2) - v))
	var rms := sqrt(sum / (data.size() / 2.0)) / 32768.0
	_check("move feel: the wind is a real sound, and its loop has no click", rms > 0.08 and rms < 0.5 and seam <= step, [rms, seam, step])
	# (MoveFeel finds a move's settings by its name: one it has no setting for would be silent.)
	var played := {}
	var name_in := RegEx.create_from_string("move_feel\\.play\\(&\"(\\w+)\"")
	for f in _files_in("res://scripts", ".gd", 300):
		for m in name_in.search_all(FileAccess.get_file_as_string(f)):
			played[m.get_string(1)] = "%s_shake" % m.get_string(1) in mf or "%s_kick" % m.get_string(1) in mf
	_check("move feel: every move that plays its shake and kick has a setting for it", played.size() >= 8 and not played.values().has(false), played)
	player.invulnerable = inv


func _fight_feel_checks(player) -> void:
	var ff = player.fight_feel
	var fx = root.get_node("Fx")
	var Combat2 = _combat()
	var was_at: Vector3 = player.global_position
	var inv: bool = player.invulnerable
	player.invulnerable = true
	var at := Vector3(0, 300, 1100)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	await _frames(2)

	# Your hits by their size; a kill; a kill in a dash; none of it at strength 0. The same damage always.
	var got := {}
	var lost := {}
	for c: Array in [["small", 10.0, 1.0, false], ["mid", 60.0, 1.0, false], ["big", 100.0, 1.0, false], ["mid dashing", 60.0, 1.0, true],
			["kill", 5000.0, 1.0, false], ["kill dashing", 5000.0, 1.0, true], ["big off", 100.0, 0.0, false], ["kill off", 5000.0, 0.0, false]]:
		var f = await _hasp_at(player, at, 8.0)
		f.health.max_health = 1000.0
		f.health.health = 1000.0
		f.feel.hitstop_on_it = 0.0   # (its own freeze aside)
		ff.fight_feel = c[2]
		_feel_dash(player, c[3])
		_feel_calm(player)
		var h = Combat2.hit_info(&"hit", c[1], f.global_position + Vector3.UP * 0.1)
		h.from_dir = Vector3(0, 0, -1)
		f.receive_hit(h)
		got[c[0]] = _feel_now(player)
		lost[c[0]] = 1000.0 - f.health.health
		_feel_dash(player, false)
		ff.fight_feel = 1.0
		await _crowd_free([f])
	_check("fight feel: a small hit never freezes the game, a 100 one (ten pistol shots in one) 0.1 s, between them between; not while dashing; off = none",
		got["small"][0] == 0.0 and absf(got["mid"][0] - 0.05) < 0.002 and absf(got["big"][0] - 0.1) < 0.002
			and got["mid dashing"][0] == 0.0 and got["big off"] == [0.0, 0.0, 0.0], got)
	_check("fight feel: a kill freezes, kicks and shakes the view; a dash through one only a blink; off = none",
		got["kill"] == [0.1, -4.0, 0.2] and got["kill dashing"] == [0.02, -4.0, 0.2] and got["kill off"] == [0.0, 0.0, 0.0], got)
	_check("fight feel: it never changes the damage", lost["big"] == lost["big off"] and lost["mid"] == lost["mid dashing"] and lost["big"] > 0.0, lost)

	# Overall Strength leaves the sparks and what a parry shows alone; the freeze of a hit on you goes with it. Hit Sparks off: a parry's flash and the blood of a rip stay.
	var Feel2 = load("res://scripts/enemies/fighter/fighter_feel.gd")
	var glass_was: bool = fx.parry_glass.enabled
	fx.parry_glass.enabled = true
	var there := func(what: Callable) -> int: return fx.world().get_children().filter(func(c) -> bool: return not c.is_queued_for_deletion() and what.call(c)).size()
	var flashes := func(c) -> bool: return c is MeshInstance3D and c.mesh == fx.stage.ball and is_equal_approx(c.scale.x, c.scale.y) and c.scale.x > 0.24 * 2.9 and c.transparency < 0.01   # (round, 3 times a hit's; the ring's dust is flat)
	var at_strength := {}
	for c: Array in [[1.0, true, 1.0], [0.0, true, 1.0], [2.0, true, 1.0], [1.0, false, 0.0]]:
		var e = await _hasp_at(player, at, 8.0)
		e.health.max_health = 1000.0
		e.health.health = 1000.0
		ff.fight_feel = c[0]
		fx.impacts_enabled = c[1]
		fx.hit_flash_opacity = c[2]
		_feel_calm(player)
		await _frames(1)
		var h2 = Combat2.hit_info(&"hit", 100.0, e.global_position + Vector3.UP * 0.1)
		h2.from_dir = Vector3(0, 0, -1)
		e.receive_hit(h2)
		var row := [there.call(func(c2) -> bool: return c2 is GPUParticles3D)]
		var thrown: Array = fx.world().get_children().filter(func(c2) -> bool: return c2 is GPUParticles3D and not c2.is_queued_for_deletion())
		row.append(thrown[0].amount if not thrown.is_empty() else 0)
		_feel_calm(player)
		await _frames(1)
		ff.parried(player.camera.global_position + Vector3(0, 0, -2), Vector3(0, 0, -1))
		row.append_array([_glass().size(), there.call(func(c2) -> bool: return c2 is GPUParticles3D), there.call(func(c2) -> bool: return c2 is MeshInstance3D and c2.mesh is TorusMesh), there.call(flashes), _feel_now(player)[0]])
		_feel_calm(player)
		await _frames(1)
		fx.throw_bits(at, Vector3.UP, 28, 7.0, [Color.RED])
		row.append(there.call(func(c2) -> bool: return c2 is GPUParticles3D))
		_feel_calm(player)
		Feel2._you_stopped_at = -100.0
		e.feel.hit_you(50.0)
		row.append(_feel_now(player)[0])
		at_strength["%s %s" % [c[0], c[1]]] = row
		_feel_calm(player)
		await _crowd_free([e])
	ff.fight_feel = 1.0
	fx.impacts_enabled = true
	fx.hit_flash_opacity = 1.0
	fx.parry_glass.enabled = glass_was
	var full: Array = at_strength["1.0 true"]
	var none_of_it: Array = at_strength["0.0 true"]
	var double: Array = at_strength["2.0 true"]
	_check("fight feel: Overall Strength changes the freezes (a hit on you too), not how many sparks fly nor a parry's glass, sparks, ring and flash",
		full[0] == 1 and full[1] > 0 and full.slice(2, 6) == [1, 1, 1, 1] and full[6] > 0.0 and full[8] > 0.0
		and none_of_it.slice(0, 6) == full.slice(0, 6) and double.slice(0, 6) == full.slice(0, 6)
		and none_of_it[6] == 0.0 and none_of_it[8] == 0.0 and is_equal_approx(double[6], full[6] * 2.0) and is_equal_approx(double[8], full[8] * 2.0), at_strength)
	var no_sparks: Array = at_strength["1.0 false"]
	_check("fight feel: Hit Sparks off and Hit Flash Opacity 0 take a hit's sparks, not the white flash of a parry nor the blood of a rip",
		no_sparks[0] == 0 and no_sparks[5] == 1 and no_sparks[7] == 1, no_sparks)

	# A shotgun: its pellets land together, so they count as one hit.
	var g = await _hasp_at(player, at, 8.0)
	g.health.max_health = 1000.0
	g.health.health = 1000.0
	g.feel.hitstop_on_it = 0.0
	_feel_calm(player)
	for i in 10:
		Combat2.strike(g, &"hit", 6.0, g.global_position + Vector3.UP * 0.1)
	var together: Array = [_feel_now(player)[0], snappedf(g.feel.blast, 0.1)]
	await _hitstop_over()
	await _frames(2)
	_feel_calm(player)
	Combat2.strike(g, &"hit", 6.0, g.global_position + Vector3.UP * 0.1)
	var alone: Array = [_feel_now(player)[0], snappedf(g.feel.blast, 0.1)]
	await _crowd_free([g])
	_check("fight feel: pellets landing together count as one hit, a later one starts anew", together[0] > 0.04 and alone[0] == 0.0
		and together[1] >= 10.0 * alone[1] - 0.5, [together, alone])

	# A bigger hit leans it further; every bit asked for flies, and all go.
	var leans := [ff.lean(5.0), ff.lean(12.5), ff.lean(50.0)]
	fx.clear()
	await _frames(2)
	for i in 30:
		fx.hit_bits(at, Vector3.FORWARD, 10, 9.0)
	var flying := func() -> int:
		var n := 0
		for c in fx.world().get_children():
			if c is GPUParticles3D and not c.is_queued_for_deletion():
				n += c.amount
		return n
	var most: int = flying.call()
	await _frames(60)
	_check("fight feel: big hits lean it more than small ones; all 300 bits fly (no hidden limit) and all are gone in a second",
		leans == [0.5, 1.0, 2.5] and most == 300 and flying.call() == 0, [leans, most, flying.call()])

	# A punch that lands.
	var d = _spawn_fighter(at + Vector3(0, 0, -1.6))
	_put(player, at + Vector3(0, 0.1, 0))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _frames(4)
	_feel_calm(player)
	player.fist.punch()
	var punch: Array = _feel_now(player)
	await _hitstop_over()
	await _crowd_free([d])
	_feel_calm(player)
	player.fist.punch()
	var air: Array = _feel_now(player)
	_check("fight feel: a punch that lands freezes the game 0.1 s, one in the air doesn't", absf(punch[0] - 0.10) < 0.002 and air[0] == 0.0, [punch, air])

	# Getting hit: by how hard, and the way it went; it comes back by itself.
	player.invulnerable = false
	var hurt := []
	for c: Array in [[25.0, Vector3(0, 0, 1)], [10.0, Vector3(0, 0, 1)], [25.0, Vector3(1, 0, 0)], [25.0, Vector3(-1, 0, 0)], [25.0, Vector3.ZERO]]:
		player.health = player.max_health
		player.global_rotation = Vector3.ZERO
		_feel_calm(player)
		player.take_hit(c[0], c[1], "test")
		hurt.append([snappedf(player.camera._trauma, 0.01), player.camera._jolt_to.snappedf(0.1)])
	_check("fight feel: a hit shakes by how hard it is and knocks your view the way it went (front: back; left and right apart; from nowhere: not)",
		str(hurt) == str([[0.35, Vector3(4, 0, 0)], [0.14, Vector3(1.6, 0, 0)], [0.35, Vector3(0, -1.6, -4)], [0.35, Vector3(0, 1.6, 4)], [0.35, Vector3.ZERO]]), hurt)
	player.take_hit(5.0, Vector3(1, 0, 0), "test")
	await _frames(80)
	_check("fight feel: your view comes back by itself", player.camera._jolt.length() < 0.02, player.camera._jolt)
	player.health = player.max_health
	player.invulnerable = inv
	_put(player, was_at)
	floor_box.queue_free()
	_feel_calm(player)

	# The last kill of a real fight slows the game; the ones before don't.
	player = await _switch_mode(15, 30)
	player.invulnerable = true
	var arena = null
	for n in root.find_children("*", "", true, false):
		if "won" in n and n.has_method("more_to_come"):
			arena = n
	var kills := []
	for i in 60:
		if arena == null or arena.won:
			break
		for f in arena.all_fighters():
			if is_instance_valid(f) and not f.health.is_dead and not arena.won:
				fx.clear()
				Combat2.strike(f, &"hit", 5000.0, f.global_position + Vector3.UP * 0.5)
				kills.append(fx.speed._slowmo)
		await _frames(20)
	_check("fight feel: only the last kill of a fight slows the game (to 30%)", arena != null and arena.won and kills.size() > 1
		and is_equal_approx(kills.back(), 0.3) and kills.slice(0, -1).all(func(s: float) -> bool: return s == 1.0), kills)
	fx.clear()
	await _mode_back()


## The sword's freezes and the one for a hit on you: each moment its own, always as long; what you hit shakes in it, or your view does.
func _clear_freeze_checks(player) -> void:
	var fx = root.get_node("Fx")
	var sw = player.sword
	var ff = player.fight_feel
	var Feel = load("res://scripts/enemies/fighter/fighter_feel.gd")
	var was_at: Vector3 = player.global_position
	var inv: bool = player.invulnerable
	player.invulnerable = true
	var at := Vector3(0, 300, 1500)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(40, 1, 40))
	await _frames(2)
	_check("clear freezes: on from the start, for the sword and for hits on you", sw.st.clear_freezes and ff.same_hurt_freeze)
	player.arsenal.switch_to(3)   # (the sword)
	await _until(func() -> bool: return sw._can_act(), 120)
	# [enemies, health of each, your speed, clear freezes]
	var got := {}
	for c: Array in [["cut", 1, 500.0, 0.0, true], ["fast cut", 1, 500.0, 60.0, true], ["kill", 1, 0.1, 0.0, true], ["fast kill", 1, 0.1, 60.0, true],
			["three", 3, 0.1, 0.0, true], ["old", 1, 0.1, 0.0, false], ["old cut", 1, 500.0, 0.0, false], ["old fast cut", 1, 500.0, 60.0, false], ["no freezes", 1, 0.1, 0.0, true]]:
		got[c[0]] = await _slash_at(player, sw, at, c)
	sw.st.clear_freezes = true
	_check("clear freezes: a cut freezes 0.05 s and a kill 0.1 s, as long at full speed as standing",
		[got["cut"], got["fast cut"]].all(func(g: Dictionary) -> bool: return g.hits == 1 and g.dead == 0 and is_equal_approx(g.freeze, 0.05))
			and [got["kill"], got["fast kill"]].all(func(g: Dictionary) -> bool: return g.hits == 1 and g.dead == 1 and is_equal_approx(g.freeze, 0.1)), got)
	_check("clear freezes off: longer the faster you go", got["old cut"].hits == 1 and is_equal_approx(got["old cut"].freeze, 0.045) and got["old fast cut"].freeze > 0.06, [got["old cut"], got["old fast cut"]])
	_check("clear freezes: what you cut shakes in it, what you killed more, and both are back in their place after",
		got["cut"].shook > 0.03 and got["cut"].shook <= 0.061 and got["kill"].shook > 0.09 and got["kill"].shook <= 0.141 and got["cut"].back and got["kill"].back, got)
	_check("clear freezes: the dead stand until the freeze ends, then come apart", got["kill"].gone_frozen == 0 and got["kill"].gone == 1, got["kill"])
	_check("clear freezes: one slash through three freezes as long as one kill, not three times", got["three"].dead == 3 and got["three"].gone == 3
		and got["three"].frozen_frames <= got["kill"].frozen_frames + 1 and got["three"].frozen_frames > 0, [got["three"], got["kill"]])
	_check("clear freezes off: nothing shakes or waits, a kill's body goes while it's frozen", got["old"].dead == 1 and got["old"].shook == 0.0 and got["old"].gone_frozen == 1, got["old"])
	_check("clear freezes with every freeze off (Lab): the dead fall at once, nobody is left standing", got["no freezes"].dead == 1 and got["no freezes"].frozen_frames == 0
		and got["no freezes"].gone == 1 and got["no freezes"].shook == 0.0, got["no freezes"])
	# A restart in the middle of one ends it, and the next is only as long as it asks for (it lasted till the old one would have ended).
	await _hitstop_over()
	fx.hitstop(2.0)
	var long: float = fx.freeze_left()
	fx.clear()
	var cleared: float = fx.freeze_left()
	fx.hitstop(0.05)
	var next: float = fx.freeze_left()
	await _hitstop_over()
	_check("clear freezes: a restart in the middle of a freeze ends it, the next one is as short as ever", long > 1.5 and cleared == 0.0 and next > 0.0 and next <= 0.051, [long, cleared, next])

	# A hit on you.
	player.invulnerable = false
	var by = await _hasp_at(player, at, 8.0)
	var hurt := {}
	for c: Array in [["small", 9.0, true], ["heavy", 10.0, true], ["heavier", 60.0, true], ["old small", 9.0, false], ["old heavier", 60.0, false]]:
		ff.same_hurt_freeze = c[2]
		player.health = player.max_health
		_feel_calm(player)
		Feel._you_stopped_at = -100.0
		var h = load("res://scripts/combat/hit_info.gd").make(c[1], Vector3(0, 0, 1), "test")
		h.by = by
		player.receive_hit(h)
		var froze: float = _feel_now(player)[0]
		var still: Vector3 = by.get_node("Body").position
		var turned := 0.0
		var theirs := 0.0
		var rest: float = player.rotation.y
		while fx.freeze_left() > 0.0:
			await process_frame
			turned = maxf(turned, absf(rad_to_deg(player.camera.global_rotation.y - rest)))
			theirs = maxf(theirs, by.get_node("Body").position.distance_to(still))
		hurt[c[0]] = [froze, snappedf(turned, 0.01), theirs < 0.001, snappedf(player.max_health - player.health, 0.1)]
		await _hitstop_over()
	ff.same_hurt_freeze = true
	_check("hit on you: 10 damage or more freezes 0.05 s however hard it is, less doesn't", hurt["small"][0] == 0.0 and hurt["heavy"][0] == 0.05 and hurt["heavier"][0] == 0.05
		and hurt["small"][3] > 0.0, hurt)
	_check("hit on you: your view shakes while it's frozen, the enemy stands still", hurt["heavy"][1] > 0.5 and hurt["heavy"][2] and hurt["heavier"][2], hurt)
	_check("hit on you, Same Freeze Every Time off: small ones freeze too, hard ones twice as long, also one that comes from afar (a shot: only this told of it)", is_equal_approx(hurt["old small"][0], 0.025) and is_equal_approx(hurt["old heavier"][0], 0.1), hurt)
	await _crowd_free([by])
	# The view's shake goes on through a freeze (it used to be over in its first frame).
	_feel_calm(player)
	player.camera.add_trauma(0.8)
	fx.hitstop(0.1)
	await process_frame
	await process_frame
	var left: float = player.camera._trauma
	await _hitstop_over()
	_check("the view's shake lasts through a freeze", left > 0.5, left)
	player.health = player.max_health
	player.invulnerable = inv
	_put(player, was_at)
	floor_box.queue_free()
	_feel_calm(player)


func _slash_at(player, sw, at: Vector3, c: Array) -> Dictionary:
	var fx = root.get_node("Fx")
	sw.st.clear_freezes = c[4]
	fx.hitstop_enabled = c[0] != "no freezes"
	var fs := []
	for i in c[1]:
		var f = _spawn_fighter(at + Vector3(0.9 * (i - (c[1] - 1) / 2.0), 0, -1.8), {}, HASP)
		f.health.max_health = c[2]
		f.health.health = c[2]
		f.feel.hitstop_on_it = 0.0
		fs.append(f)
	_put(player, at + Vector3(0, 0.1, 0))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _frames(40)
	_feel_calm(player)
	var rest: Vector3 = fs[0].get_node("Body").position
	var hits := [0]
	var on_hit := func(_r) -> void: hits[0] += 1
	sw.slashed.connect(on_hit)
	sw.swing.step = 0
	sw.since_end = 99.0
	player.velocity = Vector3(0, 0, -c[3])
	sw.slash()
	sw.swing.power = sw.power_at(c[3]) if c[3] > 0.0 else sw.swing.power
	var r := {"hits": 0, "dead": 0, "freeze": 0.0, "frozen_frames": 0, "shook": 0.0, "gone_frozen": 0, "gone": 0, "back": true}
	for i in 60:
		await process_frame
		player.velocity = Vector3.ZERO
		var frozen: bool = fx.freeze_left() > 0.0
		r.freeze = maxf(r.freeze, snappedf(fx.freeze_left(), 0.001))
		r.frozen_frames += 1 if frozen else 0
		var gone := fs.filter(func(f) -> bool: return not is_instance_valid(f) or not f.get_node("Body").visible).size()
		if frozen:
			r.gone_frozen = maxi(r.gone_frozen, gone)
		r.gone = gone
		if is_instance_valid(fs[0]) and fs[0].feel.shaking():
			r.shook = maxf(r.shook, snappedf(fs[0].get_node("Body").position.distance_to(rest), 0.001))
	r.hits = hits[0]
	r.dead = fs.filter(func(f) -> bool: return not is_instance_valid(f) or f.health.is_dead).size()
	if is_instance_valid(fs[0]):
		r.back = fs[0].get_node("Body").position.distance_to(rest) < 0.05 and not fs[0].feel.shaking()
	sw.slashed.disconnect(on_hit)
	fx.hitstop_enabled = true
	await _crowd_free(fs.filter(func(f) -> bool: return is_instance_valid(f)))
	return r


func _feel_dash(player, on: bool) -> void:
	player.dash._timer = 0.1 if on else 0.0


func _glass() -> Array:
	return root.get_node("Fx").world().get_children().filter(func(c) -> bool: return c.has_method(&"falling"))


## Your fist against a leap: it meets it, you press early, you press a moment late, far too late,
## looking away, with the switch off. And how a punch and a parry show.
func _fist_parry_checks(player) -> void:
	var fx = root.get_node("Fx")
	var me = player.fist
	var ff = player.fight_feel
	var was_at: Vector3 = player.global_position
	var inv: bool = player.invulnerable
	player.invulnerable = false
	var at := Vector3(0, 300, 1300)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	await _frames(2)
	var parries := [0]
	var count := func(n: int) -> void: parries[0] += n
	me.parried.connect(count)

	# [when you press, looking away, switch on] -> [parries, health lost, down for, thrown back from you]
	var got := {}
	var heals_were := [player.healing.parry_heals, player.healing.hard_damage]
	for c: Array in [["met", 0.0, false, true], ["early", 0.15, false, true], ["late", -0.07, false, true], ["too late", -0.3, false, true],
			["away", 0.15, true, true], ["off", 0.15, false, false], ["late, no parry heals", -0.07, false, true],
			["can't parry: met", 0.0, false, true], ["can't parry: early", 0.15, false, true], ["can't parry: late", -0.07, false, true]]:
		player.healing.parry_heals = c[0] != "late, no parry heals"
		player.healing.hard_damage = c[0] == "late, no parry heals"   # (and nothing left of the hit)
		player.healing.clear()
		player.health = player.max_health
		me._cd = 0.0
		me.since_punch = 99.0
		me._active = 0.0
		me._late_by = null
		me.parry_attacks = c[3]
		me.can_parry = not String(c[0]).begins_with("can't")   # (Punch Can Parry off: nothing else changes)
		me.reach = 2.6 if String(c[0]).ends_with("met") else 0.5   # (the others: the sweep itself mustn't meet it, only the window)
		var f = await _hasp_at(player, at, 8.0, {"max_health": 50.0})   # (a parry does 2: it mustn't die of it)
		player.rotation.y = PI if c[2] else 0.0
		player.head.rotation.x = 0.0
		parries[0] = 0
		var downs := []
		f.knocked_down.connect(func(t: float) -> void: downs.append(t))
		var hurts := [0]
		var on_hurt := func(_a: float) -> void: hurts[0] += 1
		player.hurt.connect(on_hurt)
		f.force_move(&"leap")
		await _until(func() -> bool: return f.flight != null, 90)
		if c[1] >= 0.0:   # (pressed before it gets here)
			var near: float = 3.2 if String(c[0]).ends_with("met") else 4.2
			await _until(func() -> bool: return f.global_position.distance_to(player.global_position) < near, 60)
			me.punch()
		else:
			await _until(func() -> bool: return hurts[0] > 0, 90)
			await _hitstop_over()
			var t0: float = fx.now()
			while fx.now() - t0 < -c[1] - 0.06:
				await physics_frame
			if c[0] == "too late":
				await _frames(10)
			me.punch()
		var froze := 0.0
		var flashed := 0.0
		var panes := 0
		for i in 40:
			panes = maxi(panes, _glass().size())
			froze = maxf(froze, fx.freeze_left())
			flashed = maxf(flashed, ff.flash)
			await physics_frame
		await _hitstop_over()
		got[c[0]] = [parries[0], snappedf(player.max_health - player.health, 1.0), downs.duplicate(), snappedf(froze, 0.01), flashed > 0.1,
			f.global_position.z < player.global_position.z - 2.5, panes, load("res://scripts/enemies/fighter/fighter.gd").parry_lead]
		for g in _glass():
			g.free()
		player.hurt.disconnect(on_hurt)
		await _crowd_free([f])
	me.parry_attacks = true
	me.reach = 2.6
	me.can_parry = true
	player.healing.parry_heals = heals_were[0]
	player.healing.hard_damage = heals_were[1]
	for how: String in ["met", "early", "late", "late, no parry heals"]:
		_check("fist parry (%s): one parry, no health lost, it's down for 2 s, thrown back; the game freezes and flashes, the air cracks once" % how,
			got[how][0] == 1 and got[how][1] == 0.0 and got[how][2] == [2.0] and got[how][3] >= 0.14 and got[how][4] and got[how][5] and got[how][6] == 1, got[how])
	_check("fist parry: far too late, looking away or switched off, the leap hits you for 25, it isn't down, no cracked air",
		["too late", "away", "off"].all(func(k: String) -> bool: return got[k][0] == 0 and got[k][1] == 25.0 and got[k][2] == [] and got[k][6] == 0), got)
	# (Met in mid-leap, the punch still lands as a plain hit: a hit on its body knocks a leaping hasp down, as any of your hits does. Not a parry.)
	# (The white glint is for every parry, the sword's guard too: with the punch's own parry or the whole punch off, enemies still glint in time.
	# How long before: _glint_time_checks. Here both times are the same.)
	me.enabled = false
	await _frames(3)
	var no_punch: float = load("res://scripts/enemies/fighter/fighter.gd").parry_lead
	me.enabled = true
	_check("fist parry: Parry Enemy Attacks off, or the punch itself off: enemies still glint before a blow you can parry", got["off"][7] == me.parry_window and no_punch == me.parry_window
		and me.parry_window > 0.0, [got["off"][7], no_punch, me.parry_window])
	var lab = root.get_node("Lab")
	lab.set_value("Melee", "rip_heart_color", Color(0.1, 0.6, 0.2))
	var torn: Color = me._heart.get_active_material(0).albedo_color
	lab.set_value("Melee", "rip_heart_color", null)
	_check("fist: Torn Out Color colours what your fist tears out", torn.is_equal_approx(Color(0.1, 0.6, 0.2)), torn)
	_check("Punch Can Parry off: met, early or late, the punch parries nothing (no parry, no freeze, no cracked air); early or late the leap hits you for 25; enemies still glint",
		["can't parry: met", "can't parry: early", "can't parry: late"].all(func(k: String) -> bool: return got[k][0] == 0 and got[k][3] < 0.12 and got[k][6] == 0 and got[k][7] == got["met"][7] and got[k][7] > 0.0)
		and ["can't parry: early", "can't parry: late"].all(func(k: String) -> bool: return got[k][1] == 25.0 and got[k][2] == []), got)

	# The cracked air: it runs out and hangs while the game is frozen, falls after, and is gone; facing a
	# wall it's in front of it, smaller by the same share; switched off there's none.
	_put(player, at + Vector3(0, 0.1, 0))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _frames(3)
	var eye: Vector3 = player.camera.global_position
	var look = fx.parry_glass
	fx.hitstop(0.3)
	var pane = fx.crack_air(eye + Vector3(0, 0, -3), Color.CYAN)
	while fx.freeze_left() > 0.05:
		await physics_frame
	var frozen: Array = [pane._front >= look.crack_time, pane.falling()]
	await _hitstop_over()
	await _until(func() -> bool: return pane.falling() > 0.1, 60)
	var fell: bool = pane.falling() > 0.1
	await _frames(int((look.hang + look.fall_time) * 60.0) + 5)
	var gone := _glass().is_empty()
	var wall = _test_box(eye + Vector3(0, 0, -1.2), Vector3(6, 6, 1))
	await _frames(2)
	var near_pane = fx.crack_air(eye + Vector3(0, 0, -3), Color.CYAN)
	var off: float = eye.distance_to(near_pane.global_position)
	var share: float = near_pane.scale.x
	near_pane.free()
	wall.queue_free()
	look.enabled = false
	var none: bool = fx.crack_air(eye + Vector3(0, 0, -3), Color.CYAN) == null
	look.enabled = true
	# A blast throws what's loose around it, harder the nearer, not through a wall and not far off; off: nothing.
	var shield = _test_box(at + Vector3(0, 1, -9), Vector3(6, 2, 0.4))
	await _frames(2)
	var thrown := {}
	for on: bool in [true, false]:
		BARREL.explosion_throws = on
		var bits := []
		for where: Vector3 in [Vector3(1, 0.3, -6), Vector3(3, 0.3, -6), Vector3(0, 0.3, -10), Vector3(20, 0.3, -6)]:
			var rb := RigidBody3D.new()
			rb.collision_layer = 2
			rb.collision_mask = 1
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			shape.shape.size = Vector3.ONE * 0.3
			rb.add_child(shape)
			fx.world().add_child(rb)
			rb.global_position = at + where
			bits.append(rb)
		await _frames(20)
		fx.explosion(at + Vector3(0, 0.3, -6), 4.0, Color.ORANGE, BARREL)
		await _frames(5)
		thrown[on] = bits.map(func(b) -> float: return snappedf(b.linear_velocity.length(), 0.1))
		for b in bits:
			b.free()
	# What the blast itself killed (it breaks up a moment after): its pieces are thrown too.
	var own := {}
	for on: bool in [true, false]:
		BARREL.explosion_throws = on
		var k = await _hasp_at(player, at, 8.0)
		fx.kills.pieces.clear()
		var where: Vector3 = k.global_position + Vector3(0, 0.2, 0)
		k.health.take_damage(99999.0, where, false)
		fx.explosion(where, 4.0, Color.ORANGE, BARREL)
		await _frames(5)
		var fast := 0.0
		for p in fx.kills.pieces:
			fast += p.linear_velocity.length() / fx.kills.pieces.size()
		own[on] = [fx.kills.pieces.size(), snappedf(fast, 0.1)]
		await _crowd_free([k])
	_check("explosions throw the pieces of what they just killed", own[true][0] > 3 and own[true][0] == own[false][0] and own[true][1] > own[false][1] + 4.0, own)
	BARREL.explosion_throws = true
	shield.queue_free()
	_check("explosions throw what's loose around them: harder the nearer, not through a wall, not far away; switched off: nothing",
		thrown[true][0] > 7.0 and thrown[true][1] > 3.0 and thrown[true][0] > thrown[true][1] and thrown[true][2] < 0.5 and thrown[true][3] < 0.5
		and thrown[false].all(func(v: float) -> bool: return v < 0.5), thrown)

	_check("parry glass: it cracks and hangs while the game is frozen, falls after, then it's gone; never inside a wall; off: none",
		frozen == [true, 0.0] and fell and gone and off < 0.65 and absf(off / look.distance - share) < 0.01 and none, [frozen, fell, gone, off, share, none])

	# The arm is out the moment it lands; a miss and a hit sound different; what it hits is shoved.
	var d = await _hasp_at(player, at, 1.9, {"max_health": 50.0})   # (a punch on its core is more than its 1.2: it mustn't die of it)
	player.rotation.y = 0.0
	player.head.rotation.x = -0.5
	await _frames(3)
	me._cd = 0.0
	var sounds := []
	var hit_it := func() -> void: sounds.append("hit")
	me.punch_landed.connect(hit_it)
	var from: float = d.global_position.z
	me.punch()
	var out: float = me._fist.position.distance_to(me.OUT)
	await _hitstop_over()
	await _frames(20)
	var shoved: float = from - d.global_position.z
	await _crowd_free([d])
	me.punch()
	var miss_out: float = me._fist.position.distance_to(me.OUT)
	await _frames(25)
	_check("punch: landing, the arm is all the way out at once (a miss reaches out), a miss has no hit sound, what it hits is shoved back, the arm goes away",
		out < 0.01 and miss_out > 0.3 and sounds == ["hit"] and shoved > 0.4 and not me._fist.visible, [out, miss_out, sounds, shoved, me._fist.visible])
	me.punch_landed.disconnect(hit_it)
	me.parried.disconnect(count)
	player.health = player.max_health
	player.invulnerable = inv
	player.head.rotation.x = 0.0
	_put(player, was_at)
	floor_box.queue_free()
	_feel_calm(player)


## Hold the trigger: every fire rate is the rate you get (not rounded to the game's steps), and a
## tap after a rest is one shot, with a whole wait after it.
func _fire_rate_checks(player) -> void:
	var gun = player.gun
	var inv: bool = player.invulnerable
	player.invulnerable = true
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"rifle"))
	var was: float = gun.stats.fire_rate
	var heats: int = gun.stats.heat_shots
	gun.stats.heat_shots = 0   # (held for 4 s, the AR would overheat)
	var got := {}
	for rate: float in [5.0, 9.0, 10.0, 13.0, 17.0, 19.0, 25.0]:
		gun.stats.fire_rate = rate
		gun._cooldown = 0.0
		var shots := 0
		for i in 240:
			gun.ammo = 30
			if gun.try_fire():
				shots += 1
			await physics_frame
		got[rate] = shots / 4.0
	gun.stats.heat_shots = heats
	_check("fire rate: held for 4 s, every setting gives that many shots a second", got.keys().all(func(r: float) -> bool: return absf(got[r] - r) <= 0.3), got)
	gun.stats.fire_rate = 10.0
	gun._cooldown = -5.0   # (long rested)
	gun.ammo = 30
	gun.try_fire()
	_check("fire rate: after a rest, the wait after one shot is whole", is_equal_approx(gun._cooldown, 0.1), gun._cooldown)
	gun.stats.fire_rate = was
	player.invulnerable = inv


## How shots look (StreakDef, ShotDef's trail) and their Lab tab. The hit itself stays instant.
func _shot_look_checks(player) -> void:
	var fx = root.get_node("Fx")
	var lab = root.get_node("Lab")
	var W2 = load("res://scripts/weapons/weapons.gd")
	var rifle = W2.def(W2.slot_of(&"rifle"))
	var look = rifle.streak.duplicate()
	fx.clear()
	await _frames(2)
	var meshes := func() -> Array:
		return fx.world().get_children().filter(func(n) -> bool: return n is MeshInstance3D and not n.is_queued_for_deletion())
	var way := PackedVector3Array([Vector3(0, 400, 0), Vector3(0, 400, -60)])

	# A bullet: where it is after 10 frames is its speed; as long and thick as set; then all gone.
	look.speed = 120.0
	look.length = 4.0
	look.width = 2.0
	look.trail_time = 0.05
	look.trail_width = 0.5
	fx.streak(way, look, look.color, look.width)
	await process_frame
	var first: Array = meshes.call()
	var z0: float = first[0].global_position.z if first.size() == 2 else 0.0
	for i in 10:
		await process_frame
	var b: Array = meshes.call()
	var flew: float = z0 - b[0].global_position.z if b.size() == 2 else 0.0
	var size: Vector3 = b[0].global_basis.get_scale() if b.size() == 2 else Vector3.ZERO
	var trail: Vector3 = b[1].global_basis.get_scale() if b.size() == 2 else Vector3.ZERO
	await _frames(60)
	_check("shot look: a bullet flies at its speed (2 m a frame at 120), 4 m long and 7 cm thick as set, a 6 m trail half as thick behind it (soft: and 60% of the bullet, under it), then nothing is left",
		absf(flew - 20.0) < 2.1 and size.is_equal_approx(Vector3(0.07, 0.07, 4.0)) and absf(trail.z - 6.0 - 0.6 * 4.0) < 0.1 and is_equal_approx(trail.x, 0.035)
			and meshes.call().is_empty(), [first.size(), flew, size, trail, meshes.call().size()])
	look.length = 0.0
	look.beam_time = 0.1
	fx.streak(way, look, look.color, look.width)
	await process_frame
	var beam: Array = meshes.call()
	var whole: float = beam[0].global_basis.get_scale().z if beam.size() == 1 else 0.0
	look.length = 4.0
	look.trail_time = 0.0
	fx.clear()
	await _frames(2)
	fx.streak(way, look, look.color, look.width)
	fx.impact(way[0], Color.WHITE, 0.0)
	await process_frame
	var bare: int = meshes.call().size()
	fx.clear()
	_check("shot look: length 0 is one line over the whole way; no trail, no second line; a flash of size 0 is none", is_equal_approx(whole, 60.0) and bare == 1, [whole, bare])

	# The slowest bullet there is still hits this very moment.
	var at := Vector3(0, 300, 1500)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	var was_at: Vector3 = player.global_position
	var inv: bool = player.invulnerable
	player.invulnerable = true
	await _hold_weapon(player, W2.slot_of(&"rifle"))
	var f = await _hasp_at(player, at, 12.0)
	player.look_at(f.global_position * Vector3(1, 0, 1) + Vector3.UP * player.global_position.y)
	var was: float = rifle.streak.speed
	rifle.streak.speed = 20.0
	var hp: float = f.health.health
	var from: Vector3 = player.camera.global_position
	_fire_bullet(player, from, from.direction_to(f.get_weak_spot()[0]), 10.0)
	_check("shot look: a bullet you can watch fly still hits at once", f.health.health < hp, [hp, f.health.health])
	rifle.streak.speed = was
	await _crowd_free([f])

	# A trail: behind what flies, along its way, gone after it; none with trail_time 0.
	var ST = load("res://scripts/fx/shot_trail.gd")
	var shot_def = load("res://resources/weapons/boomerang/boomerang_shot.tres").duplicate()
	var trails := func() -> Array:
		return fx.world().get_children().filter(func(n) -> bool: return n.get_script() == ST)
	var KS = load("res://scripts/projectiles/shot.gd")
	fx.clear()
	await _frames(2)
	var seen := []
	for t: float in [0.0, 0.3]:
		shot_def.trail_time = t
		var ks = KS.fire_yours(shot_def, player, W2.def(W2.slot_of(&"boomerang")), at + Vector3(0, 2, 0), Vector3.FORWARD, player.gun)
		await _frames(20)
		var n: int = trails.call().size()
		seen.append([n, trails.call()[0]._points.size() > 5 if n > 0 else false])
		ks.queue_free()
		await _frames(40)
		seen.append(trails.call().size())
	_check("shot look: a flying shot's trail follows it and fades away after it; trail_time 0 = none", seen == [[0, false], 0, [1, true], 0], seen)

	# The Lab: one section a gun, in its own tab, described; nothing in it that does nothing.
	var missing := []
	for s: String in ["Assault rifle shots", "Pistol shots", "Shotgun shots", "Sniper shots", "Fire bow shots", "Bomb launcher shots", "Boomerang shots"]:
		if not lab.has_section(s) or not String(lab.path_of(s, "Trail")).begins_with("Weapons  ›  " + s.trim_suffix(" shots")):
			missing.append(s)
	var arrow: Array = lab.find_section("Fire bow shots").props.map(func(p: Dictionary) -> String: return p["name"]) if missing.is_empty() else []
	lab.set_value("Assault rifle shots", "width", 6.0)
	var wide: float = rifle.streak.width
	lab.set_value("Assault rifle shots", "width", null)
	_check("shot look: every gun's shots are with the gun in the Lab, described, and changing one changes that gun", missing.is_empty() and wide == 6.0
		and rifle.streak.width == 1.0 and lab.knob_doc("Assault rifle shots", "speed") != "" and arrow.has("speed") and arrow.has("gravity") and arrow.has("trail_time")
		and arrow.has("radius") and not arrow.has("damage") and not arrow.has("flags"), [missing, wide, rifle.streak.width, arrow])
	player.invulnerable = inv
	_put(player, was_at)
	floor_box.queue_free()


## Everything that pops up (the Lab's Pop-ups tab): how solid, how big, numbers adding up.
func _pop_up_checks(player) -> void:
	var fx = root.get_node("Fx")
	var lab = root.get_node("Lab")
	var hud = get_first_node_in_group("hud")
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	var at: Vector3 = cam.global_position - cam.global_basis.z * 8.0
	var num := func(i: int) -> Label: return fx.numbers.shown[i].label

	# See-through, its own and the one over all; a change shows on one that's already up.
	fx.clear()
	fx.damage_number(at, 10.0, false)
	await _frames(2)
	var solid: float = num.call(0).modulate.a
	var big: float = num.call(0).scale.x
	lab.set_value("FX", "number_opacity", 0.5)
	lab.set_value("FX", "pop_opacity", 0.5)
	lab.set_value("FX", "pop_size", 2.0)
	fx.numbers.step(0.0)
	var got := [solid, num.call(0).modulate.a, num.call(0).scale.x / big]
	_check("pop-ups: a number half see-through, everything half again = a quarter, twice as big, on one already up",
		is_equal_approx(got[0], 1.0) and is_equal_approx(got[1], 0.25) and is_equal_approx(got[2], 2.0), got)
	for k: String in ["number_opacity", "pop_opacity", "pop_size"]:
		lab.set_value("FX", k, null)

	# Adding up: one running total while the hits keep coming, a new number after a rest.
	var totals := {}
	for join: float in [0.0, 0.3]:
		fx.clear()
		fx.number_join = join
		for i in 10:
			fx.damage_number(at, 10.0, false)
			await _frames(6)   # (a tenth of a second apart: longer than one number lives)
		totals[join] = [fx.numbers.shown.size(), num.call(-1).text]
		await _frames(24)
		fx.damage_number(at, 7.0, false)
		totals[join].append(num.call(-1).text)
	fx.number_join = 0.0
	_check("pop-ups: number_join 0.3 = one running total, then a new one; 0 = a number a hit",
		totals[0.3] == [1, "100", "7"] and totals[0.0][0] > 3 and totals[0.0][1] == "10", totals)

	# How much bigger they start: a word its own, 1 = no pop at all (a critical one too).
	var starts := []
	for c: Array in [[1.3, 1.3], [1.0, 1.3], [1.3, 1.0]]:
		fx.clear()
		fx.number_pop = c[0]
		fx.word_pop = c[1]
		fx.damage_number(at, 10.0, false)
		fx.damage_number(at + Vector3.UP * 6.0, 10.0, true)
		fx.word(at, "CRASH", Color.WHITE)
		fx.numbers.step(0.0)
		starts.append(range(3).map(func(i: int) -> float: return snappedf(num.call(i).scale.x, 0.01)))
	fx.number_pop = 1.3
	fx.word_pop = 1.3
	_check("pop-ups: numbers and words start bigger each by their own setting, at 1 none does, a critical one neither",
		starts == [[1.3, 1.43, 1.3], [1.0, 1.0, 1.3], [1.3, 1.43, 1.0]], starts)

	# Words and numbers are switched apart.
	fx.clear()
	fx.damage_numbers = false
	fx.word(at, "CRASH", Color.WHITE)
	fx.damage_number(at, 5.0, false)
	var only_word: bool = fx.numbers.shown.size() == 1 and num.call(0).text == "CRASH"
	fx.damage_numbers = true
	fx.words = false
	fx.word(at, "CRASH", Color.WHITE)
	fx.damage_number(at, 5.0, false)
	fx.words = true
	_check("pop-ups: damage numbers off leaves the words, words off leaves the numbers", only_word and fx.numbers.shown.size() == 2 and num.call(1).text == "5", fx.numbers.shown.size())
	fx.clear()

	# Names and rings over an enemy; the rings round the crosshair; the corner.
	var spot := Vector3(0, 300, 1500)
	var floor_box = _test_box(spot + Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	var was_at: Vector3 = player.global_position
	var f = await _hasp_at(player, spot, 8.0)
	f.conditions.apply(load("res://resources/conditions/marked.tres"))
	var look = f.conditions.look
	look.show_meters({load("res://resources/conditions/rattled.tres"): 0.5})
	fx.pop_opacity = 0.5
	fx.pop_size = 2.0
	fx.badge_opacity = 0.5
	fx.meter_opacity = 0.4
	hud.gauges.gauge_opacity = 0.6
	hud.gauges.gauge_size = 1.5
	hud.counters.corner_opacity = 0.0
	hud.note("kills")
	look._process(0.0)
	await _frames(2)
	var ring = look._rings.values()[0].material_override
	var over := [look._badges[0].modulate.a, ring.get_shader_parameter("opacity"), hud.gauges.modulate.a, hud.gauges.scale.x, hud.counters.kills_label.modulate.a]
	_check("pop-ups: names and rings over an enemy, the counters and the rings on the crosshair go by their own sliders, whatever the hit numbers' one says",
		is_equal_approx(over[0], 0.5) and is_equal_approx(over[1], 0.4) and is_equal_approx(over[2], 0.6) and is_equal_approx(over[3], 1.5) and over[4] == 0.0, over)
	fx.pop_opacity = 1.0
	fx.pop_size = 1.0
	fx.badge_opacity = 1.0
	fx.meter_opacity = 1.0
	hud.gauges.gauge_opacity = 1.0
	hud.gauges.gauge_size = 1.0
	hud.counters.corner_opacity = 1.0
	await _crowd_free([f])
	_put(player, was_at)
	floor_box.queue_free()

	# The tab: every knob in it says what it does, and something reads it.
	var silent := []
	var unread := []
	var n := 0
	var pops: Array = ["Countdown", "Style meter UI", "Fight UI/Small bars", "Fight UI/Boss bar", "Fight UI/Both bars", "Threat ring"]
	for e: String in LabLayout.places().keys().filter(LabLayout.is_group):
		if (e.begins_with("HUD/") and e != "HUD/Speed lines") or e in ["FX/Damage numbers", "FX/Hit numbers and words together", "FX/Words over enemies", "FX/Conditions on enemies"]:
			pops.append(e)
	for e: String in pops:
		var sec := LabLayout.section_of(e)
		var paths: Array = ["res://scripts/fx/hit_numbers.gd", "res://scripts/conditions/condition_look.gd", "res://scripts/weapons/gun/gun_hud.gd"]
		paths.append_array(lab.find_section(sec).here().map(func(o) -> String: return o.get_script().resource_path))
		for p: String in lab.find_section(sec).settings_at(e):
			n += 1
			if lab.knob_doc(sec, p) == "":
				silent.append(p)
			var code := ""
			for path: String in paths:
				code += FileAccess.get_file_as_string(path)
			if RegEx.create_from_string("\\b" + p + "\\b").search_all(code).size() < 2:
				unread.append(p)
	_check("pop-ups: every setting explained and used", n > 70 and silent.is_empty() and unread.is_empty(), [n, silent, unread])


## Colours in the Lab: all found by "color" or "colour", and changing one changes what's drawn.
func _color_checks(player) -> void:
	var lab = root.get_node("Lab")
	var US = load("res://scripts/ui/ui_style.gd")
	var found: Array = lab.panel.search.matches("colour").map(func(f) -> String: return "%s/%s" % [f.section, f.info["name"]])
	var missing: Array = ["HUD/speed_lines_color", "HUD/crosshair_color", "HUD/hit_marker_kill_color", "HUD colors/danger", "HUD colors/health",
		"Grapple/rope_color", "Slam/slam_color", "Sword/hot_color", "Fight feel/parry_color", "Pistol shots/flash_color", "Fight UI/small_bar_color",
		"FX/number_color"].filter(func(k: String) -> bool: return not found.has(k))
	var plain := []   # (anything that isn't a colour found by its type)
	for f in lab.panel.search.matches("color"):
		if int(f.info["type"]) == TYPE_COLOR and lab.knob_doc(f.section, f.info["name"]) == "":
			plain.append(f.info["name"])
	_check("colours: every one found by \"color\" and \"colour\", each explained", missing.is_empty() and plain.is_empty()
		and found.size() == lab.panel.search.matches("color").size() and found.size() > 60, [found.size(), missing, plain])
	var pink := Color(1.0, 0.0, 0.6)
	var was := {"danger": US.DANGER, "rope": player.grapple.old_rope.MATERIAL.albedo_color}
	lab.set_value("HUD colors", "danger", pink)
	lab.set_value("Grapple", "rope_color", pink)
	lab.set_value("Pistol shots", "flash_color", pink)
	var W2 = load("res://scripts/weapons/weapons.gd")
	await _hold_weapon(player, W2.slot_of(&"pistol"))
	player.gun.ammo = 5
	player.gun.shoot()
	var got := [US.DANGER, player.grapple.old_rope.MATERIAL.albedo_color, player.gun.view.flash.material_override.get_shader_parameter("color")]
	lab.set_value("HUD colors", "danger", null)
	lab.set_value("Grapple", "rope_color", null)
	lab.set_value("Pistol shots", "flash_color", null)
	_check("colours: a change reaches the HUD's shared colours, the rope and the gun's flash at once, and goes back",
		got.all(func(c: Color) -> bool: return c.is_equal_approx(pink)) and US.DANGER == was["danger"]
		and player.grapple.old_rope.MATERIAL.albedo_color.is_equal_approx(was["rope"]), [got, US.DANGER])

	await _soft_checks(player)


## Round flashes are soft light, set from the Lab: the gun's, hits, explosions (which still fade to nothing).
## Bullets too, and a switch each brings the old look back. What warns you ignores the pop-ups' one slider.
func _soft_checks(player) -> void:
	var lab = root.get_node("Lab")
	var fx = root.get_node("Fx")
	var mats := func() -> Array:   # (what a bullet and its trail are drawn with)
		var before: Array = fx.world().get_children()
		var look = load("res://scripts/weapons/gun/streak_def.gd").new()
		look.bullet_softness = 0.45   # (each gun's own, with its shots)
		fx.streak(PackedVector3Array([Vector3(0, 50, 0), Vector3(0, 50, -30)]), look, look.color, 1.0)
		var out := []
		for n in fx.world().get_children():
			if not before.has(n):
				out.append(n.material_override)
				n.queue_free()
		return out
	var softs: Array = mats.call()
	lab.set_value("FX", "soft_bullets", false)
	lab.set_value("FX", "soft_flashes", false)
	var hards: Array = mats.call()
	var old_ball = fx.stage.soft(Color.RED)
	lab.set_value("FX", "soft_bullets", null)
	lab.set_value("FX", "soft_flashes", null)
	_check("soft bullets: the bullet and its trail are as soft as their gun's Softness, and the switches bring back the old bullets and flashes",
		softs.size() == 2 and softs.all(func(m) -> bool: return m is ShaderMaterial and is_equal_approx(m.get_shader_parameter("softness"), 0.45))
		and hards.size() == 2 and hards.all(func(m) -> bool: return m is StandardMaterial3D)
		and old_ball.get_shader_parameter("softness") == 0.0 and old_ball.get_shader_parameter("core") == 0.0 and old_ball.get_shader_parameter("glow") == 0.0
		and fx.soft_bullets and fx.soft_flashes, [softs, hards])
	await _bullet_shape_checks(fx)
	var users := []   # (one slider once faded ten other things: it may only be read by the hit numbers and words)
	for path in _files_in("res://scripts", ".gd", 300):
		var code := FileAccess.get_file_as_string(path)
		if not path.get_file() in ["fx.gd", "hit_numbers.gd", "lab_names.gd"] and (code.contains("pop_opacity") or code.contains("pop_size")):
			users.append(path.get_file())
	_check("pop-ups: the hit numbers' one slider reaches nothing but them (no other script reads it)", users.is_empty(), users)
	var flash_new := {"flash_softness": 0.35, "flash_spikes": 0.2, "flash_size": 3.0, "flash_randomness": 0.0, "flash_width": 0.5, "flash_length": 4.0,
		"flash_spike_count": 9, "flash_middle_color": Color(1, 0, 0), "flash_light": 7.0, "flash_light_reach": 12.0, "flash_time": 2.0}
	for k: String in flash_new:
		lab.set_value("Pistol shots", k, flash_new[k])
	player.gun.ammo = 5
	player.gun.view.flash_in(player.gun.def().streak_now())
	player.gun.view.shot(0.0, 0.0)
	var m = player.gun.view.flash.material_override
	var big: float = player.gun.view.flash.scale.x
	var fv = player.gun.view
	var flash_shape: Array = [fv.flash.scale / 3.0, m.get_shader_parameter("spike_count"), m.get_shader_parameter("middle"), fv.flash_light.light_energy, fv.flash_light.omni_range, fv._flash_time]
	var got := [m.get_shader_parameter("softness"), m.get_shader_parameter("spikes"), big]
	var ball = fx.stage.soft(Color(1, 0, 0, 0.8), 0.0)
	var tw := tree.create_tween()
	fx.stage.fade_soft(tw, ball, 1.0)
	tw.custom_step(0.5)
	var half: float = (ball.get_shader_parameter("color") as Color).a
	tw.custom_step(0.6)
	var gone: float = (ball.get_shader_parameter("color") as Color).a
	for k: String in flash_new:
		lab.set_value("Pistol shots", k, null)
	var flash_ok: bool = flash_shape[0].is_equal_approx(Vector3(0.5, 0.5, 4.0)) and is_equal_approx(flash_shape[1], 9.0) and flash_shape[2] == Color(1, 0, 0) \
		and is_equal_approx(flash_shape[3], 7.0) and is_equal_approx(flash_shape[4], 12.0) and is_equal_approx(flash_shape[5], 0.09)
	_check("gun flash: its own Flash Width and Length (Randomness 0: exactly them), Spike Count, Middle Color, Light, Light Reach and Time (x2: 0.09 s)", flash_ok, flash_shape)
	_check("soft glow: the gun's Flash Softness, spikes and size reach its flash, and a soft ball fades to nothing",
		is_equal_approx(got[0], 0.35) and is_equal_approx(got[1], 0.2) and big >= 1.49 and is_equal_approx(half, 0.4) and is_zero_approx(gone)
		and ball.get_shader_parameter("glow") == 0.0, [got, half, gone])


## Transparency in the Lab: each slider reaches what it's about, all at once, and goes back.
func _transparency_checks(player) -> void:
	var lab = root.get_node("Lab")
	var fx = root.get_node("Fx")
	var found: Array = lab.panel.search.matches("transparency").map(func(f) -> String: return "%s/%s" % [f.section, f.info["name"]])
	var need := ["FX/effects_opacity", "FX/weapon_opacity", "FX/slash_opacity", "FX/rope_opacity", "Barrel explosion/explosion_opacity", "FX/number_opacity",
		"Pistol shots/opacity", "Pistol shots/flash_opacity", "Pistol shots/hit_opacity", "HUD/hud_opacity", "HUD/panel_opacity", "HUD/crosshair_opacity", "Fight UI/small_bar_opacity"]
	_check("transparency: every slider found by that word", need.all(func(k: String) -> bool: return found.has(k))
		and lab.panel.search.matches("transparent").size() == found.size(), [found.size(), need.filter(func(k: String) -> bool: return not found.has(k))])
	var W2 = load("res://scripts/weapons/weapons.gd")
	await _hold_weapon(player, W2.slot_of(&"pistol"))
	var seen := func(opacity: float) -> Array:   # (how see-through the effects of one go are)
		var had: Array = fx.world().get_children()
		var look = W2.def(W2.slot_of(&"pistol")).streak_now()
		player.gun.view.flash_in(look)
		fx.streak(PackedVector3Array([Vector3(0, 50, 0), Vector3(0, 50, -20)]), look, look.color, 1.0)
		fx.impact(Vector3(0, 50, 0), look.hit_look(), 1.0)
		fx.explosion(Vector3(0, 50, 0), 2.0, Color.RED, BARREL)
		fx.shockwave(Vector3(0, 50, 0), 2.0, Color.RED)
		fx.kill_burst(Vector3(0, 50, 0), Color.RED)
		fx.hit_bits(Vector3(0, 50, 0), Vector3.UP, 3, 1.0)
		var off := 0
		var n := 0
		for c in fx.world().get_children():
			if c is GeometryInstance3D and not had.has(c):
				n += 1
				off += 0 if absf(c.transparency - (1.0 - opacity)) < 0.01 else 1
				c.queue_free()
		return [n, off, player.gun.view.flash.transparency]
	lab.set_value("Barrel explosion", "explosion_ring", 1.0)   # (it comes faint: what's asked here is what the sliders do to it)
	var solid: Array = seen.call(1.0)
	lab.set_value("FX", "effects_opacity", 0.4)
	var faint: Array = seen.call(0.4)
	lab.set_value("FX", "effects_opacity", null)
	_check("transparency: one slider reaches bullets, flashes, hits, explosions, rings, kills and bits; solid as they come",
		solid[0] >= 14 and solid[1] == 0 and solid[2] == 0.0 and faint[0] == solid[0] and faint[1] == 0 and absf(faint[2] - 0.6) < 0.01, [solid, faint])
	# An explosion's ring has its own sliders: the fire's opacity and duration leave it alone.
	lab.set_value("Barrel explosion", "explosion_opacity", 0.0)
	lab.set_value("Barrel explosion", "explosion_time", 3.0)
	lab.set_value("Barrel explosion", "explosion_ring_time", 0.05)
	var before: Array = fx.world().get_children()
	fx.explosion(Vector3(0, 50, 0), 2.0, Color.RED, BARREL)
	var ring: Array = fx.world().get_children().filter(func(c: Node) -> bool: return c is MeshInstance3D and c.mesh is TorusMesh and not before.has(c))
	var ring_solid: bool = ring.size() == 1 and ring[0].transparency == 0.0
	var rid: int = ring[0].get_instance_id() if not ring.is_empty() else 0
	await _frames(48)
	var ring_gone: bool = rid != 0 and not is_instance_id_valid(rid)
	for k: String in ["explosion_opacity", "explosion_time", "explosion_ring_time", "explosion_ring"]:
		lab.set_value("Barrel explosion", k, null)
	# Practice targets burst the way your hit went, as enemies do.
	var dummy = load("res://scripts/levels/gameplay/target.gd").new()
	var way_known: bool = "_hit_way" in dummy
	dummy.free()
	_check("transparency: the fire's opacity and duration leave the ring alone; practice targets know which way they were hit", ring_solid and ring_gone and way_known, [ring.size(), ring_solid, ring_gone, way_known])
	lab.set_value("Pistol shots", "flash_opacity", 0.25)
	lab.set_value("Pistol shots", "hit_opacity", 0.25)
	var gun_look = W2.def(W2.slot_of(&"pistol")).streak_now()
	player.gun.ammo = 5
	player.gun.shoot()
	var one := [player.gun.view.flash.transparency, gun_look.hit_look().a]
	lab.set_value("Pistol shots", "flash_opacity", null)
	lab.set_value("Pistol shots", "hit_opacity", null)
	lab.set_value("FX", "weapon_opacity", 0.3)
	var plates: Array = player.looks.get_node("Arms").find_children("*", "MeshInstance3D", true, false)
	_check("fades: Weapon Opacity: you see through Keres's arms without the glowing inside of her plates showing", player.looks.who == PlayerBody.KERES and plates.size() > 10 and plates.all(func(m: Node) -> bool: return is_equal_approx(m.transparency, 0.7) and is_equal_approx(m.get_instance_shader_parameter(&"fading"), 0.7)), plates.size())
	var hands: Array = get_nodes_in_group("in_your_hands")
	var fit: bool = hands.all(func(g) -> bool: return absf(g.transparency - 0.7) < 0.01)
	lab.set_value("FX", "weapon_opacity", null)
	var hud = get_first_node_in_group("hud")
	lab.set_value("HUD", "hud_opacity", 0.5)
	lab.set_value("HUD", "panel_opacity", 0.5)
	await process_frame
	await process_frame
	var h := [hud.modulate.a, hud.panel.modulate.a]
	lab.set_value("HUD", "hud_opacity", null)
	lab.set_value("HUD", "panel_opacity", null)
	await process_frame
	await process_frame
	_check("transparency: a gun's own flash and hits, the weapons and arm in your hands, the HUD and its box; and back",
		one[0] == 0.75 and one[1] == 0.25 and hands.size() > 20 and hands.has(player.camera.get_node("FistArm")) and fit and hands.all(func(g) -> bool: return g.transparency == 0.0)
		and h == [0.5, 0.5] and hud.modulate.a == 1.0 and hud.panel.modulate.a == 1.0, [one, hands.size(), fit, h])


## Fade in and fade out settings: pop-ups, flashes, bars and effects come up and go over the time you set.
# (kept apart from _fade_checks: these are drawn by the graphics card, so what's asked is what it's told)
func _ball_checks() -> void:
	var fx = root.get_node("Fx")
	fx.clear()
	await _frames(2)
	var stage = fx.stage
	var at := Vector3(0, 60, 0)
	# The clock goes on by one frame every frame, over several seconds (a tween that starts over calls twice in that frame).
	var long_one = stage.add_ball(stage.glow_of(1.0), Color.RED, 1.0, at, 2.0, 0.5, 0.1, stage.Grow.EVENLY, 2.5, 0.5)
	var born: float = long_one.get_instance_shader_parameter("grows").x
	var jumps := []
	var steps := 0
	await process_frame   # (count from the start of a frame)
	var was: float = stage._now
	for i in 150:
		await process_frame
		var step: float = stage._now - was
		was = stage._now
		steps += 1
		if absf(step - 1.0 / 60.0) > 0.0005:
			jumps.append([i, step])
	var told: bool = is_equal_approx(long_one.material_override.get_shader_parameter("now"), stage._now)
	var up_then: bool = is_instance_valid(long_one) and stage._now - born < 3.0
	await _frames(40)
	var gone: bool = not is_instance_valid(long_one)
	_check("balls: their clock goes on by exactly a frame each frame, what draws them is told, and one is up until its time is over and then gone",
		steps == 150 and jumps.is_empty() and told and up_then and gone, [steps, jumps, told, up_then, gone])
	# One that drifts goes itself, not only its picture: what is drawn in front of what goes by where it is.
	var drifter = stage.add_ball(stage.glow_of(0.0), Color.GRAY, 1.0, at, 1.0, 0.5, 0.5, stage.Grow.EVENLY, 0.5, 0.5, Vector3(0, 3, 0))
	await _frames(15)
	var half_way: float = drifter.position.y - at.y
	await _frames(25)
	_check("balls: one that drifts is half way after half its time and stays at its end", absf(half_way - 1.5) < 0.11 and is_equal_approx(drifter.position.y - at.y, 3.0), [half_way, drifter.position.y - at.y])
	# As slow as the game, and on while it's paused.
	var ages := []
	for how: String in ["plain", "slow", "paused"]:
		fx.clear()
		await _frames(2)
		stage.add_ball(stage.glow_of(1.0), Color.RED, 1.0, at, 2.0, 0.5, 0.1, stage.Grow.EVENLY, 2.0, 0.5)
		Engine.time_scale = 0.25 if how == "slow" else 1.0
		paused = how == "paused"
		var from: float = stage._now
		await _frames(20)
		ages.append(snappedf((stage._now - from) * 60.0, 0.1))
		paused = false
		Engine.time_scale = 1.0
	_check("balls: slow motion slows them, a pause doesn't stop them", absf(ages[0] - 20.0) < 1.1 and absf(ages[1] - 5.75) < 0.3 and absf(ages[2] - 20.0) < 1.1, ages)
	# An explosion's balls have their look's numbers, share what they're drawn with, and are all gone when it's over; a restart takes them at once.
	fx.clear()
	await _frames(2)
	var look: Resource = BARREL.duplicate()
	look.sparks = null
	look.explosion_sooty = false
	look.explosion_smoke_puffs = 5
	look.explosion_smoke_time = 0.6
	look.explosion_time = 0.3
	look.explosion_fade_out = 1.0
	look.explosion_grow_time = 0.2
	var balls := func() -> Array: return fx.world().get_children().filter(func(c) -> bool: return c is MeshInstance3D and c.mesh == stage.ball and not c.is_queued_for_deletion())
	fx.explosion(at, 3.0, Color.ORANGE, look)
	fx.explosion(at + Vector3(9, 0, 0), 3.0, Color.RED, look)
	var up: Array = balls.call()
	var drawn_with := {}
	for b in up:
		drawn_with[b.material_override] = true
	var fires: Array = up.filter(func(b) -> bool: return b.material_override.render_priority == 1)
	var fire_right: bool = fires.size() == 2 and fires.all(func(b) -> bool:
		var g: Vector4 = b.get_instance_shader_parameter("grows")
		var f: Vector4 = b.get_instance_shader_parameter("fades")
		return is_equal_approx(g.y, 0.3) and is_equal_approx(g.z, 0.2) and is_equal_approx(f.x, 0.3) and is_equal_approx(f.y, 0.25))
	var colours: Array = fires.map(func(b) -> Color: return b.get_instance_shader_parameter("tint"))
	await _frames(75)   # (a puff lasts up to 1.2 x its time and 0.15 s more)
	var left: int = balls.call().size()
	fx.explosion(at, 3.0, Color.ORANGE, look)
	var before: int = balls.call().size()
	fx.clear()
	_check("balls: two explosions of 7 balls each keep their own colour and share three materials; all go when they're over, and at once when everything is cleared",
		up.size() == 14 and drawn_with.size() == 3 and fire_right and colours == [Color.ORANGE, Color.RED] and left == 0 and before == 7 and balls.call().is_empty(),
		[up.size(), drawn_with.size(), fire_right, colours, left, before, balls.call().size()])
	await _frames(2)


func _fade_checks(player) -> void:
	var lab = root.get_node("Lab")
	var fx = root.get_node("Fx")
	var hud = get_first_node_in_group("hud")
	var found: Array = lab.panel.search.matches("fade").map(func(f) -> String: return "%s/%s" % [f.section, f.info["name"]])
	var need := ["FX/number_fade_in", "FX/word_fade_in", "FX/condition_fade_out", "FX/rope_fade_out", "FX/effects_fade_in", "Barrel explosion/explosion_fade_out", "HUD/fade_in_time", "HUD/fade_out_time",
		"HUD/hit_marker_fade_in", "HUD/hurt_flash_fade_in", "Fight UI/small_bar_fade_in", "Pistol shots/fade_out", "Pistol shots/flash_fade_out"]
	_check("fades: found by \"fade\", in and out", need.all(func(k: String) -> bool: return found.has(k)), need.filter(func(k: String) -> bool: return not found.has(k)))
	# The hit marker: up over its time, and a second hit on the way doesn't start it again.
	lab.set_value("HUD", "hit_marker_fade_in", 0.2)
	var x = hud.hit_marker
	var hit = load("res://scripts/combat/hit_result.gd").new()
	player.hit_confirmed.emit(hit)
	x._process(0.1)
	var half: float = x.flash.risen(x.hit_marker_fade_in)
	player.hit_confirmed.emit(hit)
	x._process(0.05)
	var more: float = x.flash.risen(x.hit_marker_fade_in)
	var held: float = x.flash.left
	x._process(0.1)
	x._process(0.1)
	var after: float = x.flash.left
	lab.set_value("HUD", "hit_marker_fade_in", null)
	x.flash.left = 0.0
	_check("fades: the hit marker comes up over its time, quick hits don't restart it, then it goes",
		absf(half - 0.5) < 0.05 and more > half + 0.2 and held == 1.0 and after < 0.6, [half, more, held, after])
	# The parts that show when they change.
	lab.set_value("HUD", "fade_in_time", 1.0)
	lab.set_value("HUD", "fade_out_time", 2.0)
	hud._came.erase("smoke")
	hud.note("smoke")
	var parts := []
	var start: float = hud._clock
	for t: float in [0.0, 0.5, 1.5, 3.0, 4.5]:   # (shown 2 s, out over 2)
		hud._clock = start + t
		parts.append(hud.shown("smoke"))
	hud._clock = start
	hud._changed.erase("smoke")
	lab.set_value("HUD", "fade_in_time", null)
	lab.set_value("HUD", "fade_out_time", null)
	_check("fades: parts that show on a change come up and melt away over your times", absf(parts[0]) < 0.05 and absf(parts[1] - 0.5) < 0.05
		and parts[2] == 1.0 and absf(parts[3] - 0.5) < 0.05 and parts[4] == 0.0, parts)
	# A gun's flash, and the rope after you let go.
	var W2 = load("res://scripts/weapons/weapons.gd")
	await _hold_weapon(player, W2.slot_of(&"pistol"))
	lab.set_value("Pistol shots", "flash_fade_in", 0.1)
	lab.set_value("Pistol shots", "flash_fade_out", 0.2)
	var view = player.gun.view
	view.set_process(false)
	view.flash_in(W2.def(W2.slot_of(&"pistol")).streak_now())
	view.shot(0.0, 0.0)
	var flash := [view.flash.transparency]
	for i in 10:
		view._process(0.04)
		flash.append(view.flash.transparency if view.flash.visible else 1.0)
	view.set_process(true)
	lab.set_value("Pistol shots", "flash_fade_in", null)
	lab.set_value("Pistol shots", "flash_fade_out", null)
	lab.set_value("FX", "rope_fade_out", 0.4)
	var g = player.grapple
	lab.set_value("Grapple", "chain_hook", false)   # (the old rope)
	g.old_rope._seen = 1.0
	g.old_rope._end = player.global_position + Vector3(0, 6, -6)
	g.old_rope.draw(0.2)
	var rope := [g.old_rope.line.visible, g.old_rope.line.transparency]
	g.old_rope.draw(0.3)
	rope.append(g.old_rope.line.visible)
	lab.set_value("FX", "rope_fade_out", null)
	lab.set_value("Grapple", "chain_hook", null)
	_check("fades: a gun's flash glows up and away, the rope fades after you let go",
		flash[0] == 1.0 and flash.min() < 0.1 and flash[5] > flash.min() and flash[5] < 1.0 and flash[-1] == 1.0 and rope[0] and absf(rope[1] - 0.5) < 0.05 and not rope[2], [flash, rope])
	# Effects and numbers.
	lab.set_value("FX", "effects_fade_in", 0.2)
	lab.set_value("FX", "number_fade_in", 0.5)
	fx.numbers.last = null
	var had: Array = fx.world().get_children()
	fx.explosion(player.global_position + Vector3(0, 30, 0), 2.0, Color.RED, BARREL)
	var balls: Array = fx.world().get_children().filter(func(n) -> bool: return n is MeshInstance3D and not had.has(n))
	var kinds := []   # (a clean one's fire is a soft glow, a sooty one's is dirty fire and so is its smoke; its splinters cool)
	for sooty: bool in [false, true]:
		var kind: Resource = BARREL.duplicate()
		kind.explosion_sooty = sooty
		kind.sparks = BARREL.sparks.duplicate()
		kind.sparks.splinters = sooty
		kind.sparks.cools = 1.0 if sooty else 0.0
		var before: Array = fx.world().get_children()
		fx.explosion(player.global_position + Vector3(0, 40, 0), 2.0, Color.RED, kind)
		var new: Array = fx.world().get_children().filter(func(n) -> bool: return not before.has(n))
		var dirty: int = new.filter(func(n) -> bool: return n is MeshInstance3D and n.material_override is ShaderMaterial and n.material_override.shader == fx.stage.SOOTY_FIRE).size()
		var flung: Array = new.filter(func(n) -> bool: return n is GPUParticles3D)
		kinds.append([dirty, flung.size() == 1 and (flung[0].draw_pass_1 is ArrayMesh) == sooty and flung[0].process_material.get_shader_parameter("cools") == kind.sparks.cools])
	_check("effects: an explosion with Sooty Fire on burns dirty, fire and smoke, with splinters that cool; off, it's the clean glow with blocks",
		kinds[0] == [0, true] and kinds[1] == [1 + BARREL.explosion_smoke_puffs, true], kinds)
	var clear: bool = balls.size() >= 4 and balls.all(func(n) -> bool: return n.transparency == 1.0)
	fx.damage_number(player.camera.global_position - player.camera.global_basis.z * 4.0, 5.0, false)
	var num = fx.numbers.shown.back()
	fx.numbers.step(0.1)
	var a1: float = num.label.modulate.a
	lab.set_value("FX", "effects_fade_in", null)
	lab.set_value("FX", "number_fade_in", null)
	fx.numbers.step(0.01)
	_check("fades: effects start clear, a damage number comes up over its time", clear and a1 > 0.15 and a1 < 0.35 and num.label.modulate.a == 1.0, [balls.size(), clear, a1, num.label.modulate.a])


## Contact shadows: a Lab switch over the engine's own setting; off as it comes, and back.
func _contact_checks() -> void:
	var lab = root.get_node("Lab")
	var key := "rendering/lights_and_shadows/contact_shadow/"
	var was := [ProjectSettings.get_setting(key + "enabled"), ProjectSettings.get_setting(key + "shadow_length")]
	lab.set_value("Engine", "contact_shadows", true)
	lab.set_value("Engine", "contact_shadow_length", 2)
	lab.set_value("Engine", "contact_shadow_thickness", 0.05)
	var got := [ProjectSettings.get_setting(key + "enabled"), ProjectSettings.get_setting(key + "shadow_length"), ProjectSettings.get_setting(key + "surface_thickness")]
	for k: String in ["contact_shadows", "contact_shadow_length", "contact_shadow_thickness"]:
		lab.set_value("Engine", k, null)
	var back := [ProjectSettings.get_setting(key + "enabled"), ProjectSettings.get_setting(key + "shadow_length")]
	_check("contact shadows: the Lab switches them (World tab), with length and thickness, and back", lab.place_of("Engine/Contact shadows")[0] == "World" and got[0] == true and got[1] == 2 and is_equal_approx(got[2], 0.05)
		and was[0] == false and back == was, [was, got, back])


## Each gun's bullet: its middle colour, its taper, how its back fades, its glow; a trail of its own colour that hangs
## where the shot went (one piece per bend) and is gone after it faded.
func _bullet_shape_checks(fx) -> void:
	var look = load("res://scripts/weapons/gun/streak_def.gd").new()
	look.middle_color = Color(1, 0, 0)
	look.front_width = 1.0
	look.back_width = 0.2
	look.back_fade = 0.1
	look.bullet_glow = 2.0
	look.trail_own_color = true
	look.trail_color = Color(0, 0, 1)
	look.trail_stays = 0.2
	look.trail_fade_time = 0.3
	look.speed = 300.0
	var before: Array = fx.world().get_children()
	fx.streak(PackedVector3Array([Vector3(0, 50, 0), Vector3(0, 50, -30), Vector3(10, 50, -60)]), look, Color(1, 1, 0), 1.0)
	var made: Array = fx.world().get_children().filter(func(n) -> bool: return not before.has(n))
	var bullet = made[0].material_override
	var trails: Array = made.slice(1)
	var shaped: bool = bullet.get_shader_parameter("middle") == Color(1, 0, 0) and is_equal_approx(bullet.get_shader_parameter("back_w"), 0.2) \
		and is_equal_approx(bullet.get_shader_parameter("tail"), 0.1) and is_equal_approx(bullet.get_shader_parameter("glow"), fx.glow_power * 2.0)
	var hang: bool = trails.size() == 2 and trails.all(func(n) -> bool: return (n.material_override.get_shader_parameter("color") as Color).b == 1.0 \
		and is_equal_approx(n.get_instance_shader_parameter("hang_stays"), 0.2) and is_equal_approx(n.get_instance_shader_parameter("hang_fade"), 0.3))
	await _frames(12)   # (the bullet is past the bend: both pieces are out)
	var both_out: bool = trails.all(func(n) -> bool: return is_instance_valid(n) and n.visible)
	var t_now: float = trails[0].get_instance_shader_parameter("hang_t") if is_instance_valid(trails[0]) else -1.0
	var still_bullet: bool = is_instance_valid(made[0])
	await create_timer(0.2 + 0.3 + 0.4).timeout
	var gone: bool = trails.all(func(n) -> bool: return not is_instance_valid(n))
	var moved: Dictionary = TuningMigrations.carry_over({"FX": {"bullet_softness": 0.0, "soft_bullets": true}})
	var carried: bool = ["Pistol shots", "Assault rifle shots", "Shotgun shots", "Sniper shots", "Rail shots"].all(func(s: String) -> bool: return moved.get(s, {}).get("bullet_softness", -1.0) == 0.0) \
		and not moved["FX"].has("bullet_softness")
	_check("bullet softness: one tuned for all guns before goes to each gun's own Softness", carried, moved)
	_check("bullet shape: its own Middle Color, Back Width (a taper), Back Fade and Glow; a trail of its own colour hangs where the shot went (a piece per bend), fades on its own clock and is gone after",
		shaped and hang and both_out and t_now > 0.1 and gone, [shaped, hang, both_out, t_now, still_bullet, gone])


## The parry's glint, a parry that opens instead of kills, and the rip (a Hasp's leap; it has 1.2
## health): the leap glints once, just before it lands; you parry it, it's down and alive; you
## punch it and your hand rips into it: it dies, all it held flies to you, RIPPED, the game freezes.
## Glint off: no glint. Rip off: the punch is a punch. Opens off: the parry kills it, as before.
func _parry_rip_checks(player) -> void:
	var fx = root.get_node("Fx")
	var FS2 = load("res://scripts/enemies/fighter/fighters.gd")
	var GLINT = load("res://scripts/fx/parry_glint.gd")
	var me = player.fist
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	player.invulnerable = false
	var at := Vector3(0, 300, 1400)
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	await _frames(2)
	var glints := []
	var on_glint := func(_f, _where, left: float) -> void:
		var world: Node = current_scene if current_scene != null else root
		glints.append([snappedf(left, 0.01), world.get_children().filter(func(c) -> bool: return c.get_script() == GLINT).size()])
	FS2.events.glint.connect(on_glint)
	var rips := []
	var on_rip := func(id: StringName, amount: float) -> void: rips.append([id, snappedf(amount, 0.1)])
	player.rip.ripped.connect(on_rip)
	var did := []
	var on_did := func(w: StringName) -> void: did.append(w)
	player.did.connect(on_did)
	var parried := [0]
	var on_parried := func(n: int) -> void: parried[0] += n
	me.parried.connect(on_parried)
	var got := {}
	for c: String in ["rip", "glint off", "rip off", "opens off"]:
		me.glint = c != "glint off"
		me.rip = c != "rip off"
		me.parry_opens = c != "opens off"
		player.healing.clear()
		player.health = 40.0
		me._cd = 0.0
		me.since_punch = 99.0
		me._active = 0.0
		me._late_by = null
		glints.clear()
		rips.clear()
		did.clear()
		var f = await _hasp_at(player, at, 8.0)
		player.rotation.y = 0.0
		player.head.rotation.x = 0.0
		f.force_move(&"leap")
		await _until(func() -> bool: return f.flight != null, 90)
		await _until(func() -> bool: return not glints.is_empty() or f.global_position.distance_to(player.global_position) < 2.0, 90)   # (punch when it glints)
		var glint_before_parry := glints.size()
		parried[0] = 0
		me.punch()
		await _until(func() -> bool: return parried[0] > 0 or not is_instance_valid(f) or f.health.is_dead, 30)   # (it meets your fist within Parry Time)
		await _frames(2)
		await _hitstop_over()
		var opened := [is_instance_valid(f) and not f.health.is_dead, is_instance_valid(f) and f.rip_until > fx.now()]
		var froze := 0.0
		if opened[0]:
			_put(player, f.global_position + Vector3(0, 0.1, 1.6))
			player.rotation.y = 0.0
			player.head.rotation.x = -0.3
			await _frames(2)
			me._cd = 0.0
			me.punch()
			for i in 20:
				froze = maxf(froze, fx.freeze_left())
				await physics_frame
		await _hitstop_over()
		await _frames(40)   # (the shards fly)
		got[c] = {"glints": glints.duplicate(), "glint first": glint_before_parry, "alive after parry": opened[0], "open": opened[1], "parried": parried[0],
			"dead": not is_instance_valid(f) or f.health.is_dead, "rips": rips.duplicate(), "RIPPED": did.has(&"parry_rip"),
			"froze": snappedf(froze, 0.01), "health": snappedf(player.health, 1.0)}
		await _crowd_free([f])
	FS2.events.glint.disconnect(on_glint)
	player.rip.ripped.disconnect(on_rip)
	player.did.disconnect(on_did)
	me.parried.disconnect(on_parried)
	me.glint = true
	me.rip = true
	me.parry_opens = true
	var r: Dictionary = got["rip"]
	_check("parry glint: a Hasp's leap glints once, about Parry Time (0.2 s) before it reaches you, before you parry; the glint is in the world",
		r["glints"].size() == 1 and r["glint first"] == 1 and r["glints"][0][0] <= 0.22 and r["glints"][0][1] == 1, got)
	_check("parry opens: it's down and alive after your parry; the rip kills it, all it still held (40 in all, a punch's 2 already out) flies to you as health, RIPPED, the game freezes",
		r["parried"] == 1 and r["alive after parry"] and r["open"] and r["dead"] and r["rips"].any(func(x) -> bool: return x[0] == &"parry_rip" and x[1] > 30.0) and r["rips"].reduce(func(a, x) -> float: return a + x[1], 0.0) == 40.0 and r["RIPPED"] and r["froze"] >= 0.1 and r["health"] >= 80.0, got)
	_check("parry glint off: no glint, the parry still opens it",
		got["glint off"]["glints"].is_empty() and got["glint off"]["alive after parry"] and got["glint off"]["dead"], got)
	_check("rip off: the parry opens it but your punch is a punch (no rip, no RIPPED); opens off: the parry kills it as before",
		got["rip off"]["alive after parry"] and not got["rip off"]["RIPPED"] and not got["rip off"]["rips"].any(func(x) -> bool: return x[0] == &"parry_rip")
		and not got["opens off"]["alive after parry"] and not got["opens off"]["RIPPED"], got)
	await _glint_time_checks(player, at)
	floor_box.queue_free()
	player.invulnerable = inv
	_put(player, was_at)
	await _frames(2)


## The glint comes as soon as a parry of yours works: the longest of the times that are on (the punch's Parry Time, the sword's Perfect
## Guard Time), changed in the Lab while you play. The punch itself still only parries within its own Parry Time.
func _glint_time_checks(player, at: Vector3) -> void:
	var lab = root.get_node("Lab")
	var FI = load("res://scripts/enemies/fighter/fighter.gd")
	var FS2 = load("res://scripts/enemies/fighter/fighters.gd")
	var were := {}
	var leads := {}
	for c: Array in [["both", {}, 0.3], ["punch longer", {"Melee/parry_window": 0.35}, 0.35], ["punch off", {"Melee/can_parry": false, "Melee/parry_window": 0.4}, 0.3],
			["guard off", {"Sword/guard_enabled": false}, 0.1], ["no sword", {"Sword/enabled": false}, 0.1], ["neither", {"Sword/guard_enabled": false, "Melee/can_parry": false}, 0.15]]:
		var set_to := {"Melee/parry_window": 0.1, "Sword/guard_perfect_window": 0.3}
		set_to.merge(c[1], true)
		for k: String in set_to:
			were[k] = lab._overrides.get(k.get_slice("/", 0), {}).get(k.get_slice("/", 1))
			lab.set_value(k.get_slice("/", 0), k.get_slice("/", 1), set_to[k])
		await _frames(10)
		leads[c[0]] = [snappedf(FI.parry_lead, 0.001), c[2]]
		for k: String in set_to:
			lab.set_value(k.get_slice("/", 0), k.get_slice("/", 1), were[k])
	_check("glint time: the longest parry time that is on, the punch's or the sword's (not one that's off, not a sword you don't carry); neither: a fixed 0.15 s, not a setting that's hidden then",
		leads.values().all(func(l: Array) -> bool: return is_equal_approx(l[0], l[1])), leads)
	# A swipe at you with the sword's time the longer one: it glints that long before, the punch parries it only later.
	lab.set_value("Melee", "parry_window", 0.1)
	lab.set_value("Sword", "guard_perfect_window", 0.3)
	await _frames(10)
	var glints := []
	var on_glint := func(_f, _where, left: float) -> void: glints.append(left)
	FS2.events.glint.connect(on_glint)
	player.invulnerable = true
	var f = await _hasp_at(player, at, 2.0)
	f.force_move(&"swipe")
	var ticks := 0
	var early := 0   # (ticks between the glint and the punch's own time)
	while ticks < 180 and is_instance_valid(f) and f.parry_now() <= 0.0:
		ticks += 1
		early += int(f.parry_window.open)
		await physics_frame
	var met: bool = is_instance_valid(f) and f.parry_now() > 0.0
	FS2.events.glint.disconnect(on_glint)
	await _crowd_free([f])
	player.invulnerable = false
	lab.set_value("Melee", "parry_window", null)
	lab.set_value("Sword", "guard_perfect_window", null)
	await _frames(10)
	_check("glint time: with Perfect Guard Time 0.3 and Parry Time 0.1 a swipe glints once, 0.3 s before it falls, and your punch meets it only in the last 0.1 s",
		glints.size() == 1 and glints[0] > 0.24 and glints[0] <= 0.3 and met and early >= 8 and early <= 16, [glints, met, early, ticks])


## Your own arms and legs (PlayerBody): the hand is on what it holds, each shows only when it should, and off is the old look.
func _your_body_checks(player) -> void:
	await _who_checks(player)
	for who: int in [PlayerBody.KERES, PlayerBody.HUNTER]:
		player.looks.who = who
		await _frames(5)
		await _arm_checks(player, "your body, %s" % ["the hunter", "Keres"][who])
	await _leg_checks(player)
	player.looks.who = PlayerBody.KERES
	await _frames(5)


func _arm_checks(player, me: String) -> void:
	var W2 = load("res://scripts/weapons/weapons.gd")
	var body = player.get_node("Body")
	var off_by := func(arm, hold: Node3D, squeeze: float) -> float:   # (how far the hand is from the grip, on the screen's own scale)
		for h: Node3D in arm.hands.get_children():
			if h.visible:
				var want: Vector3 = body.global_transform.affine_inverse() * hold.global_position
				var got: Vector3 = body.global_transform.affine_inverse() * (h.get_node("Grip") as Node3D).global_position
				return (want - got).length() / squeeze
		return 99.0
	var wrist := func(arm, straight: bool) -> float:   # (how bent it is: 1 = as far as a wrist goes. `straight`: if the arm came straight from the shoulder, as it did)
		for h: Node3D in arm.hands.get_children():
			if h.visible:
				var hb: Basis = h.transform.basis.orthonormalized()
				var to: Vector3 = hb.inverse() * ((arm._elbow(h.position, h.transform.basis.y.length()) if straight else arm.fore.position) - h.position).normalized()
				var flat := Vector2(to.x, to.z).normalized()
				return acos(clampf(to.y, -1.0, 1.0)) * Vector2(flat.x / deg_to_rad(arm.SIDEWAYS), flat.y / deg_to_rad(arm.FORWARD)).length()
		return 99.0
	player.head.rotation.x = 0.0
	var held := {}
	for id: StringName in [&"pistol", &"sword"]:
		await _hold_weapon(player, W2.slot_of(id))
		await _frames(20)
		body._process(0.016)
		var by = player.held_handler()
		held[id] = [body.weapon_arm.visible, off_by.call(body.weapon_arm, by.hand_hold(), by.view_squeeze())]
	_check(me + ": his hand is on the pistol's and the sword's grip", held.values().all(func(h: Array) -> bool: return h[0] and h[1] < 0.02), held)
	# Hand Grip: only the hand turns round, the sword stays where it is.
	var wrists := {"held": wrist.call(body.weapon_arm, false), "held before": wrist.call(body.weapon_arm, true)}
	var sw = player.sword
	var kept: int = sw.st.hand_grip
	var grips := {}
	for g: int in [0, 1]:
		sw.st.hand_grip = g
		sw.view._place_hand()   # (as at the end of a drawn frame)
		body._process(0.016)
		var hand: Node3D = body.weapon_arm.hands.get_node("Round")
		grips[g] = [snappedf(hand.global_basis.x.normalized().dot(sw.view.pivot.global_basis.y.normalized()), 0.01), off_by.call(body.weapon_arm, sw.hand_hold(), 1.0), sw.view.pivot.transform]
	sw.st.hand_grip = kept
	_check(me + ": Hand Grip reverse (how it starts) has the thumb at the handle's end, normal has it by the blade; the sword doesn't move",
		kept == 1 and grips[0][0] > 0.95 and grips[1][0] < -0.95 and grips[0][1] < 0.02 and grips[1][1] < 0.02 and grips[0][2] == grips[1][2], grips)
	# Guard Animation, spin: the blade goes round clockwise, the hand lets go of it and catches it across the view (where the other guard holds it), thumb by the blade.
	var kept_look: int = sw.st.guard_look
	sw.st.guard_look = 1
	var spun := {"back": 0.0, "round": 0.0, "open": 0, "up at once": false}
	var clock: float = atan2(sw.view.pivot.basis.y.x, sw.view.pivot.basis.y.y)
	var thumb := func() -> float:
		return snappedf((body.weapon_arm.hands.get_node("Round") as Node3D).global_basis.x.normalized().dot(sw.view.pivot.global_basis.y.normalized()), 0.01)
	sw.force_guard = true
	await physics_frame
	await physics_frame
	spun["up at once"] = sw.guard.up
	var ways := {"up": [], "down": []}
	for part: String in ["up", "down"]:
		for i in 45:
			await process_frame
			var now: float = atan2(sw.view.pivot.basis.y.x, sw.view.pivot.basis.y.y)
			var by_now := angle_difference(clock, now)   # (+ = clockwise)
			clock = now
			spun["round"] += by_now
			if sw.view.spin.turning():   # (up it only goes clockwise, down only the other way; and where it is, along the way)
				spun["back"] = minf(spun["back"], by_now if part == "up" else -by_now)
				(ways[part] as Array).append([sw.view.spin._k, sw.view.spin._way(sw.view.spin._k, sw.view.spin._down_now, sw.view.spin._up_now)])
			if body.weapon_arm.hands.get_node("Open").visible:
				spun["open"] += 1
		body._process(0.016)
		spun[part] = [snappedf(spun["round"], 0.01), spun["open"], thumb.call(), snappedf(sw.view.pivot.basis.y.normalized().x, 0.01), snappedf(off_by.call(body.weapon_arm, sw.hand_hold(), 1.0), 0.001)]
		sw.force_guard = false
	_check(me + ": Guard Animation spin: the guard is up at once, the blade turns clockwise, the hand lets go, catches it lying across with the thumb by the blade, and lets go again on the way back",
		kept_look == 0 and spun["up at once"] and spun["back"] > -0.1 and spun["up"][0] > 2.5 and spun["up"][1] > 0 and spun["up"][2] > 0.95 and spun["up"][3] < -0.9 and spun["up"][4] < 0.02
		and absf(spun["down"][0]) < 0.4 and spun["down"][1] > spun["up"][1] and spun["down"][2] < -0.95 and spun["down"][4] < 0.02, spun)
	# Letting go of the guard is the way up, backwards (the user, 2026-12-22: "it should be somehow, the way it came to the guard backwards. isnt that simpler?").
	var apart := 0.0
	for a: Array in ways["up"]:
		for b: Array in ways["down"]:
			if absf(a[0] - b[0]) < 0.02:
				apart = maxf(apart, rad_to_deg((a[1] as Transform3D).basis.y.angle_to((b[1] as Transform3D).basis.y)))
	# Let go half way up, and pressed again half way down: it turns back where it is, no jump.
	var jump := 0.0
	var turned_at := []
	sw.force_guard = true
	for go: bool in [true, false, true]:
		sw.force_guard = go
		await physics_frame
		for i in 60:
			var from_dir: Vector3 = sw.view.pose.basis.y
			var k0: float = sw.view.spin._k
			await process_frame
			var share := absf(sw.view.spin._k - k0)
			if sw.view.spin.turning():
				jump = maxf(jump, sw.view.pose.basis.y.angle_to(from_dir) - share * 8.0)
			if sw.view.spin.turning() and (sw.view.spin._k > 0.6 if go else sw.view.spin._k < 0.3):
				break
		turned_at.append(snappedf(sw.view.spin._k, 0.01))
	_check(me + ": Guard Animation spin: letting go of the guard is the same way backwards; let go half way, it turns back from there without a jump",
		ways["up"].size() > 3 and ways["down"].size() > 3 and apart < 25.0 and jump < 0.35 and turned_at[0] < 1.0 and turned_at[1] > 0.0, [ways["up"].size(), ways["down"].size(), apart, jump, turned_at])
	sw.force_guard = false
	await _frames(40)
	# Only a cut turns its edge to where it goes: a perfect guard, a broken one and a dive don't roll the blade in the fist.
	var rolled := {}
	for look: int in [0, 1]:
		sw.st.guard_look = look
		for what: String in ["perfect", "break", "dive"]:
			sw.force_guard = what != "dive"
			await _frames(40)
			match what:
				"perfect": sw.guard._perfect()
				"break": sw.guard._break()
				"dive": sw.view.play(load("res://scripts/weapons/sword/blade_action.gd").new().key_pose(0.0, sw.view.held()).key(0.08, sw.path.POSES.plunge_raise_pos, sw.path.POSES.plunge_raise_back).key_pose(0.17, sw.path.dive()))
			if what == "break":
				sw.force_guard = false
			var played: bool = sw.view.action != null
			var b0: Basis = sw.view.pose.basis
			var sum := 0.0
			for i in 90:
				await process_frame
				var b1: Basis = sw.view.pose.basis
				sum += absf(rad_to_deg(sw.view.held().pointed(b0, b1.y).x.signed_angle_to(b1.x, b1.y)))
				b0 = b1
				if sw.view.action == null:
					break
			rolled["%s %d" % [what, look]] = [played, snappedf(sum, 1.0)]
			sw.force_guard = false
			sw.guard.reset()
			await _frames(30)
	_check(me + ": a perfect guard, a broken guard and a dive don't roll the blade in his fist (they rolled it 280 to 980 degrees)",
		rolled.values().all(func(r: Array) -> bool: return r[0] and r[1] < 90.0), rolled)
	sw.st.guard_look = kept_look
	sw.view._place_hand()
	body._process(0.016)
	_check(me + ": Guard Animation back to turn: the hand sits where it always did", sw.hand_hold().transform == sw.view._hand_home and sw.hand_hold().pose == &"round" and sw.hand_hold().reverse, sw.hand_hold().transform)
	# In a cut it stays on the handle, wherever the sword goes.
	player.sword.slash()
	var worst := 0.0
	var moved := 0.0
	var from: Vector3 = body.global_transform.affine_inverse() * player.sword.hand_hold().global_position
	for i in 14:
		await physics_frame
		await process_frame
		body._process(0.016)
		if body.weapon_arm.visible:
			worst = maxf(worst, off_by.call(body.weapon_arm, player.sword.hand_hold(), player.sword.view_squeeze()))
			wrists["cut"] = maxf(wrists.get("cut", 0.0), wrist.call(body.weapon_arm, false))
		moved = maxf(moved, from.distance_to(body.global_transform.affine_inverse() * player.sword.hand_hold().global_position))
	_check(me + ": in a cut the hand stays on the handle", moved > 0.1 and worst < 0.02, [moved, worst])
	await _frames(40)
	# The left arm: only for a punch and the hook.
	body._process(0.016)
	var before := [body.punch_arm.visible, body.hook_arm.visible, body.lower.visible]
	var melee = player.fist
	melee.punch()
	await _frames(4)
	body._process(0.016)
	wrists["punch"] = wrist.call(body.punch_arm, false)
	_check(me + ": his wrists never bend further than a wrist goes: the sword held, in a cut, the punch",
		wrists["held before"] > 1.2 and [wrists["held"], wrists["cut"], wrists["punch"]].max() < 1.02, wrists)
	var fist := [body.punch_arm.visible, body.punch_arm.hands.get_node("Fist").visible, melee._arm.visible, melee._fist.mesh == null]
	body.arms = false
	body._process(0.016)
	await _frames(2)
	var plain := [body.punch_arm.visible, body.weapon_arm.visible, melee._arm.visible, melee._fist.mesh != null]
	body.arms = true
	await _frames(50)
	body._process(0.016)
	_check(me + ": the left arm is there only for the punch; Arms off: the plain block arm and no arm on the sword",
		before == [false, false, false] and fist == [true, true, false, true] and plain == [false, false, true, true] and not body.punch_arm.visible, [before, fist, plain])


## Your legs (the hunter's: Keres has none here).
func _leg_checks(player) -> void:
	var body = player.get_node("Body")
	# The legs: looking down, and in a slide; each with its own switch.
	var legs := func(pitch: float, sliding: bool) -> bool:
		var was: bool = player.sliding
		player.head.rotation.x = pitch
		await _frames(2)   # (the view follows)
		player.sliding = sliding
		body._process(0.016)
		player.sliding = was
		return body.lower.visible
	var in_boots := func() -> Array:   # (how far each boot is off the end of its shin, in metres, and its shaft's tilt from it)
		var r := []
		for i in 2:
			var boot: Skeleton3D = body.lower.boots[i]
			var shin: Node3D = body.lower.shins[i]
			r.append(boot.global_position.distance_to(shin.global_transform * Vector3(0.0, -body.lower.SHIN, 0.0)))
			r.append((boot.global_basis * boot.get_bone_global_pose(1).basis.y).angle_to(shin.global_basis.y))
		return r
	var fits := {}
	for slides: bool in [false, true]:
		player.sliding = slides
		player.head.rotation.x = -1.3
		for i in 30:
			body.lower.follow(player, 0.016)
		fits[slides] = in_boots.call() + [body.lower._lean]
		player.sliding = false
	body.lower.away()
	_check("your body: his shins go down into his boots, standing and in a slide",
		fits[true][4] > 0.5 and fits.values().all(func(f: Array) -> bool: return f.slice(0, 4).max() < 0.01), fits)
	var start := [body.legs, body.legs_in_slide]
	var none := [await legs.call(0.0, false), await legs.call(-1.3, false), await legs.call(0.0, true), await legs.call(-1.3, true)]
	_check("your body: you don't see your legs, looking down or sliding, until you turn them on in the Lab", start == [false, false] and none == [false, false, false, false], [start, none])
	body.legs = true
	body.legs_in_slide = true
	var shows := [await legs.call(0.0, false), await legs.call(-1.3, false), await legs.call(0.0, true)]
	body.legs = false
	var no_legs := [await legs.call(-1.3, false), await legs.call(0.0, true)]
	body.legs = true
	body.legs_in_slide = false
	var no_slide := [await legs.call(-1.3, false), await legs.call(0.0, true)]
	body.legs_in_slide = true
	player.head.rotation.x = 0.0
	await _frames(2)
	body._process(0.016)
	_check("your body: the legs show when you look down and in a slide, each with its own switch",
		shows == [false, true, true] and no_legs == [false, true] and no_slide == [true, false] and not body.lower.visible, [shows, no_legs, no_slide])
	# Looking down you see his boots at the bottom of your view, never his hips or his belly; looking down a little, nothing.
	var seen := func(at: Vector3) -> bool:
		var v: Vector3 = player.camera.global_transform.affine_inverse() * (at + Vector3(0.0, player.eye_stand - player.head.position.y, 0.0))   # (in a slide your eyes are lower)
		return v.z < 0.0 and absf(v.y) < -v.z * tan(deg_to_rad(player.camera.fov * 0.5))
	var sees := {}
	for how: Array in [["a little", -0.62, false], ["down", -1.5, false], ["down, sliding", -1.5, true]]:
		player.head.rotation.x = how[1]
		await _frames(3)
		player.sliding = how[2]
		player.head.position.y = player.eye_slide if how[2] else player.eye_stand
		for i in 60:
			body.lower.follow(player, 0.016)
		player.sliding = false
		sees[how[0]] = [body.lower.boots.any(func(b: Node3D) -> bool: return seen.call(b.global_position)), body.lower.thighs.any(func(t: Node3D) -> bool: return seen.call(t.global_position)), seen.call(body.lower.chest.global_transform * Vector3(0.0, 1.2, -0.1))]
		player.head.position.y = player.eye_stand
	body.lower.away()
	_check("your body: straight down you see his boots but not his hips or belly, standing and in a slide; a little down, nothing of him",
		sees["a little"] == [false, false, false] and sees["down"] == [true, false, false] and sees["down, sliding"] == [true, false, false], sees)
	# Looking straight down: his boots are ahead of his knees (or you'd never see them), his coat hangs; running blows it back.
	player.head.rotation.x = -1.4
	await _frames(30)
	var low = body.lower
	var ahead := []
	for i in 2:
		ahead.append(low.shins[i].position.z - low.boots[i].position.z)
	var calm: Vector3 = low.tails.get_instance_shader_parameter(&"blow")
	Input.action_press("move_forward")
	await _frames(30)
	var ran: float = player.velocity.length()
	var blown: Vector3 = low.tails.get_instance_shader_parameter(&"blow")
	Input.action_release("move_forward")
	player.head.rotation.x = 0.0
	await _frames(30)
	_check("your body: looking down, the boots are ahead of the knees; the coat hangs when you stand and blows back when you run",
		ahead.min() > -0.05 and calm.length() < 0.1 and ran > 5.0 and blown.z > 0.4, [ahead, calm, ran, blown])
	# The picture comes more often than the game's steps (here 3 to 1): the arms go with the camera, the legs turn with it.
	var ticks := Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 20
	var drawn := func(n: Node3D) -> Vector3:
		return player.camera.get_global_transform_interpolated().affine_inverse() * n.get_global_transform_interpolated().origin
	var steady := {}
	player.head.rotation.x = -1.3
	Input.action_press("move_forward")
	for hung: bool in [true, false]:   # (hung from the player, as it was when it shook: proof that this would see it)
		body.top_level = not hung
		await _frames(20)
		var off := 0.0
		var turned := 0.0
		var between := 0.0
		for i in 30:
			player.rotation.y += 0.05
			await process_frame
			for h: Node3D in body.weapon_arm.hands.get_children():
				if h.visible:
					off = maxf(off, (drawn.call(h.get_node("Grip")) - drawn.call(player.sword.hand_hold())).length())
			turned = maxf(turned, absf(angle_difference(body.lower.global_rotation.y - body.lower._yaw, player.camera.global_rotation.y)))
			between = maxf(between, player.global_position.distance_to(player.get_global_transform_interpolated().origin))
		steady[hung] = [off, turned, between]
	Input.action_release("move_forward")
	Engine.physics_ticks_per_second = ticks
	player.head.rotation.x = 0.0
	_check("your body: running and turning with more pictures than steps, the hand doesn't shake off the handle and the legs turn with your view",
		steady[false][0] < 0.002 and steady[false][1] < 0.06 and steady[false][2] > 0.1 and steady[true][0] > 0.05, steady)
	await _frames(20)
	# Nothing of him is solid.
	_check("your body: only a look, nothing solid", body.find_children("*", "CollisionObject3D", true, false).is_empty() and body.find_children("*", "CollisionShape3D", true, false).is_empty())
	body.legs = start[0]
	body.legs_in_slide = start[1]


## Who you play: Keres. The hunter is in the freezer: nothing of his in the Lab, but he still works (your own arms are his at once, and nothing of the other one stays).
func _who_checks(player) -> void:
	var lab = root.get_node("Lab")
	var body: PlayerBody = player.looks
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	await _frames(20)
	var worn := func() -> Array:   # (the folder of everything your arms are made of)
		var out := {}
		for m: Node in body.get_node("Arms").find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).mesh != null:
				out[(m as MeshInstance3D).mesh.resource_path.get_base_dir().get_file()] = true
		return out.keys()
	var starts: int = body.who
	var yours: LabSection = lab.find_section("Your body")
	var behind_you: LabSection = lab.find_section("Third person")
	_check_all("your body: the hunter is in the freezer: no Who in the Lab and nothing that is only his; what's hers shows with nothing picked", {"frozen": PlayerBody.HUNTER_FROZEN,
		"none of his": not ["who", "legs", "legs_in_slide"].any(func(s: String) -> bool: return yours.has(s)) and not behind_you.has("glow"), "hers": yours.has("hand_size") and yours.has("arms") and behind_you.has("ghosts"),
		"shown": lab.needs_met("Your body", "hand_size")}, {"your body": yours.settings.map(func(s: Dictionary) -> String: return s.name)})
	var first: Array = worn.call()
	var told := [0]
	var tell := func() -> void: told[0] += 1
	body.became.connect(tell)
	var seen := {}
	for who: int in [PlayerBody.HUNTER, PlayerBody.HUNTER, PlayerBody.KERES]:
		player.looks.who = who
		await process_frame
		await process_frame
		seen[who] = [worn.call(), body.weapon_arm.visible, body.get_children().filter(func(c: Node) -> bool: return c.has_node("WeaponArm")).size()]
	body.became.disconnect(tell)
	_check_all("your body: you're Keres from the start; as the hunter your arms are his at once, and then hers again", {"Keres first": starts == PlayerBody.KERES and first == ["keres"],
		"all his": seen[PlayerBody.HUNTER][0] == ["player"], "all hers": seen[PlayerBody.KERES][0] == ["keres"], "never without an arm": seen.values().all(func(s: Array) -> bool: return s[1]), "one pair": seen.values().all(func(s: Array) -> bool: return s[2] == 1),
		"told once each time": told[0] == 2}, {"first": first, "seen": seen, "told": told})
	# What you hold is drawn in front of the world: a hand that isn't would be under the handle it closes round.
	var behind: Array = body.get_node("Arms").find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool:
		return not m.is_in_group(WeaponModel.IN_FRONT) or not m.get_property_list().any(func(p: Dictionary) -> bool: return p.name == "instance_shader_parameters/in_front") or m.get_instance_shader_parameter(&"in_front") != WeaponModel.FRONT)   # (it's only listed when what it wears knows it)
	_check("your body: every piece of her arms is drawn in front of the world like what she holds, so her fingers lie over the handle", behind.is_empty(), behind)
	# Hand Size: her hand only, and it stays on the handle.
	var usual: float = body.hand_size
	var sizes := {}
	for size: float in [1.0, 2.0]:
		body.hand_size = size
		body._process(0.016)
		var hand: Node3D = body.weapon_arm.hands.get_node("Round")
		sizes[size] = [hand.basis.get_scale().x, body.weapon_arm.fore.basis.get_scale().x, (hand.get_node("Grip") as Node3D).global_position.distance_to(player.sword.hand_hold().global_position)]
	body.hand_size = usual
	_check_all("your body: Hand Size makes her hands bigger, not her arms, and they stay on what they hold", {"twice as big": absf(sizes[2.0][0] / sizes[1.0][0] - 2.0) < 0.01, "her arm the same": is_equal_approx(sizes[2.0][1], sizes[1.0][1]),
		"on the handle": maxf(sizes[1.0][2], sizes[2.0][2]) < 0.02}, sizes)
	# She has no legs here, even with his switched on.
	body.legs = true
	player.head.rotation.x = -1.3
	await _frames(3)
	body._process(0.016)
	var hers: bool = body.lower.visible
	player.looks.who = PlayerBody.HUNTER
	await _frames(3)
	body._process(0.016)
	_check("your body: legs switched on for him don't show on her", not hers and body.lower.visible, [hers, body.lower.visible])
	body.legs = false
	player.head.rotation.x = 0.0
	player.looks.who = PlayerBody.KERES
	await _frames(5)


## How fast the view widens, comes back and kicks (Camera/FOV): each time does only its own part, and a kick goes as far however long it takes.
func _fov_time_checks(player) -> void:
	var cam = player.camera
	var ran: Vector3 = player.velocity
	player.set_physics_process(false)
	cam.set_process(false)
	var keys := ["fov_widen_time", "fov_return_time", "fov_kick_time", "fov_kick_back_time"]
	var usual := keys.map(func(k: String) -> float: return cam.get(k))
	var fast := Vector3(0, 0, -(player.run_speed + 2.0 * cam.max_speed_fov / cam.fov_per_speed))
	# [seconds to open most of the way, to come back most of the way, how far a kick goes, seconds until it's nearly gone]
	var measure := func() -> Array:
		var dt := 1.0 / 240.0
		var until := func(v: Vector3) -> float:
			player.velocity = v
			for i in 6000:
				cam._process(dt)
			var end: float = cam.fov
			player.velocity = Vector3.ZERO if v != Vector3.ZERO else fast
			for i in 6000:
				cam._process(dt)
			var from: float = cam.fov
			player.velocity = v
			for i in 6000:
				cam._process(dt)
				if absf(cam.fov - from) >= absf(end - from) * 0.9:
					return i * dt
			return INF
		var out := [until.call(fast), until.call(Vector3.ZERO)]
		for i in 6000:
			cam._process(dt)
		var rest: float = cam.fov
		cam.punch_fov(-10.0)
		var far := 0.0
		var gone := 0.0
		for i in 4000:
			cam._process(dt)
			far = maxf(far, rest - cam.fov)
			if rest - cam.fov > 1.0:
				gone = i * dt
		return out + [far, gone]
	for i in keys.size():
		cam.set(keys[i], [0.7, 0.7, 0.08, 0.33][i])
	var now: Array = measure.call()
	cam.fov_widen_time = 2.0
	var slow_open: Array = measure.call()
	cam.fov_widen_time = 0.7
	cam.fov_return_time = 0.1
	var quick_back: Array = measure.call()
	cam.fov_return_time = 0.7
	cam.fov_kick_back_time = 1.2
	var long_kick: Array = measure.call()
	cam.fov_kick_back_time = 0.33
	for k: String in keys:
		cam.set(k, 0.0)
	var none: Array = measure.call()
	for i in keys.size():
		cam.set(keys[i], usual[i])
	cam.set_process(true)
	player.set_physics_process(true)
	player.velocity = ran
	_check("the view's times: widening, coming back and a kick's way back each change only themselves, a kick goes as far, and at 0 it's there at once",
		slow_open[0] > now[0] * 2.0 and absf(slow_open[1] - now[1]) < 0.05 and quick_back[1] < now[1] * 0.4 and absf(quick_back[0] - now[0]) < 0.05
		and long_kick[3] > now[3] * 2.0 and absf(long_kick[2] - now[2]) < 0.4 and now[2] > 4.0 and absf(slow_open[3] - now[3]) < 0.05 and none[2] < now[2] * 1.25 and none[0] < 0.05 and none[1] < 0.05,
		{"as it was": now, "opens in 2 s": slow_open, "back in 0.1 s": quick_back, "kick back in 1.2 s": long_kick, "all 0": none})


## The scene to look at effects in (scenes/fx/fx_preview.tscn, F6): every file in resources/fx is in it and plays.
func _fx_preview_checks(player) -> void:
	var fx = root.get_node("Fx")
	fx.clear()
	var files := 0
	var folders: Array[String] = ["res://resources/fx/"]
	while not folders.is_empty():
		var folder: String = folders.pop_back()
		for f: String in ResourceLoader.list_directory(folder):
			if f.ends_with("/"):
				folders.append(folder + f)
			else:
				files += 1
	var preview = load("res://scenes/fx/fx_preview.tscn").instantiate()
	preview.position = Vector3(0, 1500, 0)   # (out of the way of the scene's own level)
	root.add_child(preview)
	await _frames(2)
	var shown := {}
	var nothing: Array = []
	for i in preview.shows.size():
		var called: String = preview.shows[i][0]
		shown[called.get_slice(",", 0)] = true
		preview.turn_to(i)
		await _frames(4)   # (a body cut in two takes a few)
		if fx.world().get_child_count() == 0 and not called.begins_with("kills/"):   # (some die plainly: nothing to see but what the Lab has on)
			nothing.append(called)
	_check("effect preview: every file in resources/fx is in it, and each one plays", files > 80 and shown.size() == files and nothing.is_empty(), [files, shown.size(), nothing])
	# A hit's sparks are as many as a hit's in the game: its Lab settings work here too.
	var at: int = preview.shows.find_custom(func(s: Array) -> bool: return s[0] == "hits/pistol.tres")
	var pistol = load("res://resources/fx/hits/pistol.tres")
	var was: float = pistol.hit_bits
	var many := {}
	for k: float in [0.0, 1.0, 10.0]:
		pistol.hit_bits = k
		preview.turn_to(at)
		many[k] = fx.world().get_children().filter(func(p: Node) -> bool: return p is GPUParticles3D and not p.is_queued_for_deletion()).map(func(p) -> int: return p.amount)
	pistol.hit_bits = was
	_check("effect preview: a hit throws as many sparks as in the game (Hit Spark Amount 0, 1 and 10)", many == {0.0: [], 1.0: [2], 10.0: [20]}, many)
	preview.free()
	fx.clear()
	player.camera.make_current()
