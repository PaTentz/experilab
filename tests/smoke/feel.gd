extends "res://tests/smoke/winch.gd"
## How moving and fighting feel (MoveFeel, FightFeel): shakes, view kicks, the wind, freezes, kills.


func _feel_calm(player) -> void:
	var fx = root.get_node("Fx")
	fx.clear()
	fx._hitstop_until = 0.0
	player.camera._trauma = 0.0
	player.camera._fov_punch_target = 0.0
	player.camera._jolt = Vector3.ZERO
	player.camera._jolt_to = Vector3.ZERO


## [seconds the game is frozen for from now, view kick, shake]
func _feel_now(player) -> Array:
	var fx = root.get_node("Fx")
	return [snappedf(maxf(fx._hitstop_until - fx.now(), 0.0), 0.001), snappedf(player.camera._fov_punch_target, 0.01), snappedf(player.camera._trauma, 0.001)]


func _move_feel_checks(player) -> void:
	var mf = player.move_feel
	var cam = player.camera
	# Every move that plays its feel has a knob for it, and they're the numbers they always were.
	var moves := {}
	for path: String in ["abilities/dash", "abilities/grapple", "abilities/slam", "abilities/slide", "abilities/wallrun", "player/player"]:
		var rx := RegEx.create_from_string("move_feel\\.play\\(&\"(\\w+)\"")
		for m in rx.search_all(FileAccess.get_file_as_string("res://scripts/%s.gd" % path)):
			_feel_calm(player)
			mf.play(StringName(m.get_string(1)))
			moves[m.get_string(1)] = _feel_now(player).slice(1)
	_check("move feel: each move has its own shake and view kick, at the numbers it always had",
		str(moves) == str({"dash": [8.0, 0.25], "rope_dash": [8.0, 0.2], "slingshot": [9.0, 0.12], "hook": [6.0, 0.15], "slam": [-4.0, 0.1],
			"slam_land": [0.0, 0.35], "slide": [3.0, 0.0], "wall_kick": [4.0, 0.15], "land": [0.0, 1.0]}), moves)
	var by := []
	for much: float in [0.0, 0.5, 2.0]:
		mf.move_feel = much
		_feel_calm(player)
		mf.play(&"hook")
		by.append(_feel_now(player).slice(1))
	mf.move_feel = 1.0
	_check("move feel: one strength over all of it (none, half, double)", by == [[0.0, 0.0], [3.0, 0.075], [12.0, 0.3]], by)

	# Very fast: the view and the lines keep growing to fast_full; the wind rises and dies down.
	var hud = get_first_node_in_group("hud")
	var inv: bool = player.invulnerable
	player.invulnerable = true
	_feel_calm(player)
	player.set_physics_process(false)
	var at_speed := func(v: Vector3) -> Array:
		player.velocity = v
		await _frames(150)
		return [snappedf(cam._fov_smooth - cam.base_fov, 0.1), hud._streaks.size(), snappedf(mf.wind, 0.01), mf._air.playing]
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
	for c: Array in [["small", 20.0, 1.0, false], ["mid", 120.0, 1.0, false], ["big", 200.0, 1.0, false], ["mid dashing", 120.0, 1.0, true],
			["kill", 5000.0, 1.0, false], ["kill dashing", 5000.0, 1.0, true], ["big off", 200.0, 0.0, false], ["kill off", 5000.0, 0.0, false]]:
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
	_check("fight feel: a small hit never freezes the game, a 200 one 0.1 s, between them between; not while dashing; off = none",
		got["small"][0] == 0.0 and absf(got["mid"][0] - 0.05) < 0.002 and absf(got["big"][0] - 0.1) < 0.002
			and got["mid dashing"][0] == 0.0 and got["big off"] == [0.0, 0.0, 0.0], got)
	_check("fight feel: a kill freezes, kicks and shakes the view; a dash through one only a blink; off = none",
		got["kill"] == [0.1, -4.0, 0.2] and got["kill dashing"] == [0.02, -4.0, 0.2] and got["kill off"] == [0.0, 0.0, 0.0], got)
	_check("fight feel: it never changes the damage", lost["big"] == lost["big off"] and lost["mid"] == lost["mid dashing"] and lost["big"] > 0.0, lost)

	# A shotgun: its pellets land together, so they count as one hit.
	var g = await _hasp_at(player, at, 8.0)
	g.health.max_health = 1000.0
	g.health.health = 1000.0
	g.feel.hitstop_on_it = 0.0
	_feel_calm(player)
	for i in 10:
		Combat2.strike(g, &"hit", 12.0, g.global_position + Vector3.UP * 0.1)
	var together: Array = [_feel_now(player)[0], snappedf(g.feel.blast, 0.1)]
	await _hitstop_over()
	await _frames(2)
	_feel_calm(player)
	Combat2.strike(g, &"hit", 12.0, g.global_position + Vector3.UP * 0.1)
	var alone: Array = [_feel_now(player)[0], snappedf(g.feel.blast, 0.1)]
	await _crowd_free([g])
	_check("fight feel: pellets landing together count as one hit, a later one starts anew", together[0] > 0.04 and alone[0] == 0.0
		and together[1] >= 10.0 * alone[1] - 0.5, [together, alone])

	# A bigger hit leans it further; bits fly, at most so many, and all go.
	var leans := [ff.lean(10.0), ff.lean(25.0), ff.lean(100.0)]
	fx.clear()
	await _frames(2)
	for i in 30:
		fx.hit_bits(at, Vector3.FORWARD, 10, 9.0)
	var most: int = fx._bits_up
	await _frames(60)
	_check("fight feel: big hits lean it more than small ones; at most 90 bits fly and all are gone in a second",
		leans == [0.5, 1.0, 2.5] and most == 90 and fx._bits_up == 0, [leans, most, fx._bits_up])

	# A punch that lands.
	var d = _spawn_fighter(at + Vector3(0, 0, -1.6))
	_put(player, at + Vector3(0, 0.1, 0))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _frames(4)
	_feel_calm(player)
	player.melee.punch()
	var punch: Array = _feel_now(player)
	await _hitstop_over()
	await _crowd_free([d])
	_feel_calm(player)
	player.melee.punch()
	var air: Array = _feel_now(player)
	_check("fight feel: a punch that lands freezes the game 0.04 s, one in the air doesn't", absf(punch[0] - 0.04) < 0.002 and air[0] == 0.0, [punch, air])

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
				kills.append(fx._slowmo)
		await _frames(20)
	_check("fight feel: only the last kill of a fight slows the game (to 30%)", arena != null and arena.won and kills.size() > 1
		and is_equal_approx(kills.back(), 0.3) and kills.slice(0, -1).all(func(s: float) -> bool: return s == 1.0), kills)
	fx.clear()
	await _mode_back()


func _feel_dash(player, on: bool) -> void:
	player.dash._timer = 0.1 if on else 0.0
