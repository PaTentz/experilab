extends "res://tests/smoke/basics.gd"
## Fast headless smoke test. Run via:  bash tests/run_smoke.sh
## Runs with --fixed-fps 60 and no frame cap, so simulated time is realistic
## (10 shots/s, 2 s casing life, respawn timers) but finishes in a few real seconds.
## Untyped on purpose: naming a game class here compiles it before the autoloads exist (-s mode),
## and any class that uses an autoload by name (Fx, Lab...) then fails. Load those by path at runtime.

func _initialize() -> void:
	Engine.max_fps = 0
	root.get_node("Fx").frame_clock = true   # (hit-stop and the kill moment count frames, not the real clock: same results on a busy machine)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main.get_node("Run").enabled = false   # sandbox; the run loop gets its own checks at the end
	await _frames(20)

	var player = main.get_node("Player")
	var hud = main.get_node("UI/Hud")
	_check("setup: player on the floor, wired up", player.is_on_floor() and player.gun.player == player and player.gun.stats != null and player.camera.player == player)

	if _want("basics_lab"):
		await _basics_lab(player, hud)
		_lap("basics_lab")
	if _want("basics_moves"):
		await _basics_moves(player, hud)
		_lap("basics_moves")
	if _want("basics_guns"):
		await _basics_guns(player, hud)
		_lap("basics_guns")
	if _want("basics_combat"):
		await _basics_combat(player, hud)
		_lap("basics_combat")

	if _want("ramp_walk"):
		await _ramp_walk_checks(player)
		_lap("ramp_walk")
	if _want("crawl"):
		await _crawl_checks(player)
		_lap("crawl")
	if _want("crouch"):
		await _crouch_checks(player)
		_lap("crouch")
	if _want("jump"):
		await _jump_checks(player)
		_lap("jump")
	if _want("tick"):
		await _tick_checks(player)
		_lap("tick")
	if _want("number"):
		await _number_checks()
		_lap("number")
	if _want("souls"):
		await _souls_checks(player)
		_lap("souls")
	if _want("items"):
		await _items_checks(player)
		_lap("items")
	if _want("weaponlist"):
		await _weapon_list_checks(player)
		_lap("weaponlist")
	if _want("abilities"):
		await _ability_checks(player)
		_lap("abilities")
	if _want("movetrace"):
		await _move_trace_checks(player)
		_lap("movetrace")
	if _want("ttk"):
		await _kit_weapon_ttk(player)
		_lap("ttk")
	if _want("kit"):
		await _kit_checks(player)
		_lap("kit")
	if _want("style"):
		await _style_checks(player, main)
		_lap("style")
	if _want("rip"):
		await _rip_checks(player)
		_lap("rip")
	if _want("crowd"):
		await _crowd_checks(player)
		_lap("crowd")
	if _want("hits"):
		await _hit_move_checks(player)
		_lap("hits")
	if _want("conditions"):
		await _condition_checks(player)
		_lap("conditions")
	if _want("state"):
		await _state_checks(player)
		_lap("state")
	if _want("framework"):
		await _framework_checks(player)
		_lap("framework")
	if _want("jobs"):
		await _jobs_checks(player)
		_lap("jobs")
	if _want("carrying"):
		await _carrying_checks(player)
		_lap("carrying")
	if _want("holder"):
		await _holder_checks(player)
		await _own_numbers_checks(player)
		await _weapon_event_checks(player)
		await _aim_answer_checks(player)
		await _action_checks(player)
		await _range_checks(player)
		await _launcher_checks(player)
		await _swung_checks(player)
		await _step8_checks(player)
		_lap("holder")
	if _want("ammo"):
		await _ammo_checks(player)
		_lap("ammo")
	if _want("names"):
		_name_lookup_checks()
		_lap("names")
	if _want("grapple"):
		await _grapple_checks(player)
		_lap("grapple")
	if _want("hookaim"):
		await _hook_aim_checks(player)
		_lap("hookaim")
	if _want("pad"):
		await _pad_checks(player)
		_lap("pad")
	if _want("sword"):
		await _sword_checks(player)
		_lap("sword")
	if _want("modes"):
		_modes_checks(main)
		_lap("modes")
	var tel = root.get_node("Telemetry")
	tel.dir = "user://test_runs"
	tel.enabled = true
	if _want("run") or _want("telemetry"):   # (the telemetry checks read what this run recorded)
		await _run_checks(main, player)
		_lap("run")
	if _want("telemetry"):
		await _telemetry_checks(tel)
		_lap("telemetry")
	if _want("vertigo"):
		await _vertigo_checks()
		_lap("vertigo")
	if _want("sky"):
		await _sky_checks()
		_lap("sky")
	if _want("consultant"):
		await _consultant_checks()
		_lap("consultant")
	if _want("park"):
		await _park_checks()
		_lap("park")
	if _want("down"):
		await _net_down_checks()
		_lap("down")
	if _want("gaps"):
		await _friend_gap_checks()
		_lap("gaps")
	if _want("fightnet"):
		await _net_fight_checks()
		_lap("fightnet")
	if _want("npcnet"):
		await _net_npc_checks()
		_lap("npcnet")
	if _want("compile"):
		_compile_checks()
		_lap("compile")
	if _want("saves"):
		_save_file_checks()
		_lap("saves")
	if _want("net"):
		await _net_checks()
		_lap("net")
	if _want("party"):
		await _net_party_checks()
		_lap("party")
	if _want("score"):
		await _net_score_checks()
		_lap("score")
	if _want("death"):
		await _net_death_checks()
		_lap("death")
	if _want("pvpdamage"):
		await _pvp_damage_checks()
		_lap("pvpdamage")
	if _want("friendrope"):
		await _friend_rope_checks()
		_lap("friendrope")
	if _want("samelooks"):
		await _same_looks_checks()
		_lap("samelooks")
	if _want("killmoment"):
		await _kill_moment_checks()
		_lap("killmoment")
	if _want("leap"):
		await _leap_checks()
		_lap("leap")
	if _want("threat"):
		await _threat_checks()
		_lap("threat")
	if _want("parts"):
		await _level_part_checks()
		_lap("parts")
	if _want("pieces"):
		await _piece_checks()
		_lap("pieces")
	if _want("hazards"):
		await _hazard_checks()
		_lap("hazards")
	if _want("zones"):
		await _zone_checks()
		await _indoor_zone_checks()
		_lap("zones")
	if _want("liquids"):
		await _liquid_checks()
		_lap("liquids")
	if _want("surfaces"):
		await _surface_checks()
		_lap("surfaces")
	if _want("flicker"):
		await _flicker_checks()
		_lap("flicker")
	if _want("sound_lab"):
		await _sound_lab_checks()
		_lap("sound_lab")
	if _want("music"):
		_music_checks()
		_lap("music")
	if _want("look"):
		await _look_checks()
		_lap("look")
	if _want("pause"):
		await _pause_checks()
		_lap("pause")
	if _want("codex"):
		await _codex_checks()
		_lap("codex")
	if _want("stale"):
		_stale_checks()
		_lap("stale")
	if _want("perf"):
		await _perf_checks()
		_lap("perf")
	if _want("kitmode"):   # (last: it switches the scene to the kit mode)
		await _kit_mode_checks()
		_lap("kitmode")

	if _print_times:
		var names := _times.keys()
		names.sort_custom(func(a, b): return _times[a] > _times[b])
		for n in names:
			print("TIME  %6d ms  %s" % [_times[n], n])
	current_scene.queue_free()   # (wind down: quitting at once can leave something in use)
	for p in root.find_children("*", "AudioStreamPlayer", true, false):   # (a playing track is held by the audio thread at exit)
		(p as AudioStreamPlayer).stop()
	OS.delay_msec(50)   # (the audio thread lets go of a stopped track in real time)
	for i in 10:
		await process_frame
	print("SMOKE PASS" if _fails == 0 else "SMOKE FAIL (%d)" % _fails)
	quit(0 if _fails == 0 else 1)


