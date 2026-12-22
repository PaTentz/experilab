extends "res://tests/smoke/basics.gd"
## Fast headless smoke test. Run via:  bash tests/run_smoke.sh
## Runs with --fixed-fps 60 and no frame cap, so simulated time is realistic
## (10 shots/s, 2 s casing life, respawn timers) but finishes in a few real seconds.
## Untyped on purpose: naming a game class here compiles it before the autoloads exist (-s mode),
## and any class that uses an autoload by name (Fx, Lab...) then fails. Load those by path at runtime.

func _initialize() -> void:
	if not OS.get_cmdline_user_args().has("--lab-defaults"):   # (without it the Lab saves into lab/active.json: the user's own tuning, overwritten)
		printerr("STOPPED: run with -- --lab-defaults, or the user's saved Lab values get overwritten")
		quit(1)
		return
	var known := PackedStringArray(_sections().map(func(s: Array) -> String: return s[0]))
	var unknown := _unknown_names(known, ON_MAIN)
	if not unknown.is_empty():
		for u: String in unknown:
			var near := Array(known)
			near.sort_custom(func(a: String, b: String) -> bool: return a.similarity(u) > b.similarity(u))
			printerr("STOPPED: there is no section \"%s\" (closest: %s). The names are in _sections(), tests/smoke_test.gd" % [u, ", ".join(near.slice(0, 3))])
		quit(1)
		return
	Engine.max_fps = 0
	root.get_node("Fx").frame_clock = true   # (hit-stop and the kill moment count frames, not the real clock: same results on a busy machine)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	main.get_node("Run").enabled = false   # sandbox; the run loop gets its own checks at the end
	await _frames(20)

	var player = main.get_node("Player")
	_check("setup: player on the floor, wired up", player.is_on_floor() and player.gun.player == player and player.gun.stats != null and player.camera.player == player)

	_inv0 = player.invulnerable
	# You start holding the roster's Start Weapon: the sword (not the first in the list, the AR).
	_check("you start holding the sword (the roster's Start Weapon), in your hand and ready", Weapons.def(player.arsenal.weapon).id == &"sword" and player.sword.in_hand() and not player.arsenal.swapping, Weapons.def(player.arsenal.weapon).id)
	_test_gun(player)
	_weapon0 = player.arsenal.weapon
	_mode0 = root.get_node("Lab").effective_play_mode()
	var on_main := false
	for s: Array in _sections():
		if _want(s[0]):
			var main_now: bool = ON_MAIN.has(s[0]) or OS.get_cmdline_user_args().has("--main")
			if main_now != on_main:
				on_main = main_now
				if _main_numbers(on_main) < 100 and on_main:
					_check("the user's MAIN preset is there (lab/presets/MAIN.json: what every exe starts from)", false)
			await _reset_section()
			await (s[1] as Callable).call()
			_lap(s[0])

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




# ---------------------------------------------------------------- sections

var _inv0 := false
var _weapon0 := 0
var _mode0 := 0


## The sections about playing: they run on the user's MAIN preset, the numbers every exe starts from (user, 2026-12-19:
## "the tests should also work in a similar manner when and where needed"). One that fails after MAIN was saved anew says
## something no longer works at the new numbers. The others check what one setting does, from its script's own number.
## `--main` runs any section on MAIN.
const ON_MAIN := ["movefix", "ramp_walk", "crawl", "grapple", "hookenemy", "crowd", "haspmode", "winch", "winchmode", "rawhide", "rawhidemode", "reunion",
	"undertaker", "hide", "witness", "deepmouth", "knockdoor", "blade", "bladeanswers", "bladeline", "bladeshapes", "bladeside", "blademode", "bladeending", "bladehall", "bladefall", "bladerally", "vow", "vowline", "vowend", "bladedark", "openlight", "edgelight", "fallcuts", "bladepurple", "hitparts", "guardhits", "turninground", "round", "skinlessmode", "ways", "pitwalls",
	"throat", "run", "telemetry", "sky", "consultant", "park", "leap", "threat", "parts", "hazards", "kitmode"]


## Every section, in the order they run: a name (for --only/--skip and the shards in
## run_smoke.sh) and what it runs. Each one gets the player and the scene there are when it
## starts (a section that switches the mode leaves a new player), after _reset_section().
## A new section: a line here (in its own file under tests/smoke/, extended in the chain).
func _sections() -> Array:
	return [
		["basics_lab", func() -> void: await _basics_lab(_p(), _hud())],
		["basics_moves", func() -> void: await _basics_moves(_p(), _hud())],
		["basics_guns", func() -> void: await _basics_guns(_p(), _hud())],
		["oneshot", func() -> void: await _one_shot_checks(_p())],
		["basics_combat", func() -> void: await _basics_combat(_p(), _hud())],
		["ramp_walk", func() -> void: await _ramp_walk_checks(_p())],
		["crawl", func() -> void: await _crawl_checks(_p())],
		["crouch", func() -> void: await _crouch_checks(_p())],
		["jump", func() -> void: await _jump_checks(_p())],
		["tick", func() -> void: await _tick_checks(_p())],
		["number", func() -> void: await _number_checks()],
		["souls", func() -> void: await _souls_checks(_p())],
		["items", func() -> void: await _items_checks(_p())],
		["weaponlist", func() -> void: await _weapon_list_checks(_p())],
		["secondshot", func() -> void: await _second_shot_checks(_p(), _telemetry_on())],
		["abilities", func() -> void: await _ability_checks(_p())],
		["movefix", func() -> void: await _move_fix_checks(_p())],
		["movetrace", func() -> void: await _move_trace_checks(_p())],
		["ttk_a", func() -> void: await _kit_weapon_ttk(_p(), 0, 3)],   # (every weapon's time to kill: game time, so in three parts the runner spreads over its shards)
		["ttk_b", func() -> void: await _kit_weapon_ttk(_p(), 1, 3)],
		["ttk_c", func() -> void: await _kit_weapon_ttk(_p(), 2, 3)],
		["kit", func() -> void: await _kit_checks(_p())],
		["style", func() -> void: await _style_checks(_p(), current_scene)],
		["rip", func() -> void: await _rip_checks(_p())],
		["crowd", func() -> void: await _crowd_checks(_p())],
		["hasp", func() -> void: await _hasp_checks(_p())],
		["haspmode", func() -> void: await _hasp_mode_checks()],
		["winch", func() -> void: await _winch_checks(_p())],
		["winchmode", func() -> void: await _winch_mode_checks()],
		["rawhide", func() -> void: await _rawhide_checks(_p())],
		["rawhidemode", func() -> void: await _rawhide_mode_checks()],
		["headsman", func() -> void: await _headsman_checks(_p())],
		["reunion", func() -> void: await _reunion_checks(_p())],
		["undertaker", func() -> void: await _undertaker_checks(_p())],
		["hide", func() -> void: await _hide_checks(_p())],
		["choir", func() -> void: await _choir_checks(_p())],
		["witness", func() -> void: await _witness_checks(_p())],
		["deepmouth", func() -> void: await _deepmouth_checks(_p())],
		["knockdoor", func() -> void: await _knockdoor_checks(_p())],
		["blade", func() -> void: await _blade_checks(_p())],
		["bladebody", func() -> void: await _body_drag_checks(_p())],
		["bladehook", func() -> void: await _hook_parry_checks(_p())],
		["bladelab", func() -> void: await _blade_lab_checks(_p())],
		["bladeearned", func() -> void: await _earned_checks(_p())],
		["bladeanswers", func() -> void: await _answer_checks(_p())],
		["bladeline", func() -> void: await _line_checks(_p())],
		["bladeshapes", func() -> void: await _shape_checks(_p())],
		["bladeside", func() -> void: await _side_checks(_p())],
		["attackcolors", func() -> void: await _attack_color_checks(_p())],
		["openlight", func() -> void: await _open_light_checks(_p())],
		["edgelight", func() -> void: await _edge_light_checks(_p())],
		["fallcuts", func() -> void: await _fall_cut_checks()],
		["bladepurple", func() -> void: await _purple_checks()],
		["hitparts", func() -> void: await _hit_parts_checks()],
		["guardhits", func() -> void: await _guard_hits_checks(_p())],
		["blademode", func() -> void: await _blade_mode_checks()],
		["bladeending", func() -> void: await _ending_checks()],
		["bladehall", func() -> void: await _hall_checks()],
		["bladefall", func() -> void: await _fall_checks()],
		["bladerally", func() -> void: await _rally_checks(_p())],
		["bladedark", func() -> void: await _dark_checks()],
		["vow", func() -> void: await _vow_checks()],
		["vowline", func() -> void: await _vow_line_checks()],
		["vowend", func() -> void: await _vow_end_checks()],
		["fov", func() -> void: await _fov_time_checks(_p())],
		["foresight", func() -> void: await _foresight_checks()],
		["yourspeed", func() -> void: await _your_speed_checks()],
		["turninground", func() -> void: await _turning_round_checks(_p())],
		["ahead", func() -> void: await _ahead_checks()],
		["lob", func() -> void: await _lob_checks()],
		["landingaim", func() -> void: await _landing_aim_checks()],
		["round", func() -> void: await _round_checks()],
		["skinlessmode", func() -> void: await _skinless_mode_checks()],
		["pit", func() -> void: await _pit_checks()],
		["ways", func() -> void: await _ways_checks()],
		["pitwalls", func() -> void: await _pit_walls_checks()],
		["whole", func() -> void: await _whole_checks(_p())],
		["throat", func() -> void: await _throat_checks()],
		["partsettings", func() -> void: await _part_settings_checks()],
		["crowdcost", func() -> void: await _crowd_cost_checks(_p())],
		["hits", func() -> void: await _hit_move_checks(_p())],
		["conditions", func() -> void: await _condition_checks(_p())],
		["state", func() -> void: await _state_checks(_p())],
		["framework", func() -> void: await _framework_checks(_p())],
		["jobs", func() -> void: await _jobs_checks(_p())],
		["carrying", func() -> void: await _carrying_checks(_p())],
		["holder", func() -> void:
			var p = _p()
			await _holder_checks(p)
			await _own_numbers_checks(p)
			await _weapon_event_checks(p)
			await _aim_answer_checks(p)
			await _action_checks(p)
			await _range_checks(p)
			await _launcher_checks(p)
			await _swung_checks(p)
			await _step8_checks(p)],
		["ammo", func() -> void: await _ammo_checks(_p())],
		["endless", func() -> void: await _endless(_p(), _hud())],
		["riflelook", func() -> void: await _rifle_look(_p())],
		["heat", func() -> void: await _heat_checks(_p())],
		["charged", func() -> void: await _charged_checks(_p())],
		["pullback", func() -> void: _pullback_checks()],
		["names", func() -> void: _name_lookup_checks()],
		["grapple", func() -> void: await _grapple_checks(_p())],
		["hookaim", func() -> void: await _hook_aim_checks(_p())],
		["hookenemy", func() -> void: await _hook_enemy_checks(_p())],
		["wallrunset", func() -> void: await _wallrun_settings_checks(_p())],
		["instant", func() -> void: await _instant_checks(_p())],
		["airturn", func() -> void: await _air_turn_checks(_p())],
		["mantleset", func() -> void: await _mantle_settings_checks(_p())],
		["airattack", func() -> void: await _air_attack_checks(_p())],
		["dashset", func() -> void: await _dash_settings_checks(_p())],
		["movefeel", func() -> void: await _move_feel_checks(_p())],
		["fightfeel", func() -> void: await _fight_feel_checks(_p())],
		["clearfreezes", func() -> void: await _clear_freeze_checks(_p())],
		["fistparry", func() -> void: await _fist_parry_checks(_p())],
		["parryrip", func() -> void: await _parry_rip_checks(_p())],
		["firerate", func() -> void: await _fire_rate_checks(_p())],
		["shotlook", func() -> void: await _shot_look_checks(_p())],
		["popups", func() -> void: await _pop_up_checks(_p())],
		["colors", func() -> void: await _color_checks(_p())],
		["fxpreview", func() -> void: await _fx_preview_checks(_p())],
		["transparency", func() -> void: await _transparency_checks(_p())],
		["fades", func() -> void: await _fade_checks(_p())],
		["contact", func() -> void: await _contact_checks()],
		["pad", func() -> void: await _pad_checks(_p())],
		["sword", func() -> void: await _sword_checks(_p())],
		["swordtrace", func() -> void: await _sword_trace_checks(_p())],
		["dashnohit", func() -> void: await _dash_no_hit_checks(_p())],
		["modes", func() -> void: await _modes_checks(current_scene)],
		["run", func() -> void:
			_telemetry_on()
			await _run_checks(current_scene, _p())],
		["telemetry", func() -> void:   # (it reads what the run section recorded: that runs first if it didn't)
			var tel = _telemetry_on()
			if not _times.has("run"):
				await _run_checks(current_scene, _p())
			await _telemetry_checks(tel)],
		["vertigo", func() -> void: await _vertigo_checks()],
		["sky", func() -> void: await _sky_checks()],
		["consultant", func() -> void: await _consultant_checks()],
		["park", func() -> void: await _park_checks()],
		["down", func() -> void: await _net_down_checks()],
		["gaps", func() -> void: await _friend_gap_checks()],
		["fightnet", func() -> void: await _net_fight_checks()],
		["npcnet", func() -> void: await _net_npc_checks()],
		["paths", func() -> void:
			_path_checks()
			_group_name_checks()],
		["compile", func() -> void: _compile_checks()],
		["saves", func() -> void:
			_save_file_checks()
			_settings_file_checks()],
		["net", func() -> void: await _net_checks()],
		["party", func() -> void: await _net_party_checks()],
		["ask", func() -> void: await _net_ask_checks()],
		["players", func() -> void: await _online_players_checks()],
		["junk", func() -> void: await _net_junk_checks(_p())],
		["moveflags", func() -> void: _move_flags_checks(_p(), _hud())],
		["score", func() -> void: await _net_score_checks()],
		["death", func() -> void: await _net_death_checks()],
		["pvpdamage", func() -> void: await _pvp_damage_checks()],
		["friendrope", func() -> void: await _friend_rope_checks()],
		["samelooks", func() -> void: await _same_looks_checks()],
		["killmoment", func() -> void: await _kill_moment_checks()],
		["enemystats", func() -> void: await _enemy_stats_checks()],
		["leap", func() -> void: await _leap_checks()],
		["threat", func() -> void: await _threat_checks()],
		["parts", func() -> void: await _level_part_checks()],
		["pieces", func() -> void: await _piece_checks()],
		["hazards", func() -> void: await _hazard_checks()],
		["zones", func() -> void:
			await _zone_checks()
			await _indoor_zone_checks()],
		["levelkit", func() -> void: await _level_kit_checks()],
		["liquids", func() -> void: await _liquid_checks()],
		["surfaces", func() -> void: await _surface_checks()],
		["flicker", func() -> void: await _flicker_checks()],
		["sound_lab", func() -> void: await _sound_lab_checks()],
		["music", func() -> void: _music_checks()],
		["look", func() -> void: await _look_checks()],
		["yourbody", func() -> void: await _your_body_checks(_p())],
		["pause", func() -> void: await _pause_checks()],
		["codex", func() -> void: await _codex_checks()],
		["stale", func() -> void: _stale_checks()],
		["labparts", func() -> void: await _lab_parts_checks()],
		["maindefaults", func() -> void: await _main_default_checks()],
		["labgone", func() -> void: await _lab_gone_enemy_checks()],
		["perf", func() -> void: await _perf_checks()],
		["kitmode", func() -> void: await _kit_mode_checks()],   # (last: it switches the scene to the kit mode)
	]


## Before every section: what the ones before it may have left is put back, so a section
## passes the same alone, after any other, or in any shard. Out of hit-stop, the start mode on; the player
## there is now back at its spawn, whole, its start weapon in hand, the style meter empty;
## test fighters a section left in the root gone; rip shards gone.
func _reset_section() -> void:
	await _hitstop_over()
	if root.get_node("Lab").effective_play_mode() != _mode0:   # (a section left another mode on)
		await _mode_back()
	_knobs_to_defaults()
	_magazines()
	for a: StringName in InputMap.get_actions():   # (a key a section pressed and never let go)
		if Input.is_action_pressed(a):
			Input.action_release(a)
	_combat().disarm()   # (the hit globals a section left armed)
	for b in get_nodes_in_group("test_boxes"):
		b.free()
	for f in get_nodes_in_group("fighters"):
		if f.get_parent() == root and not f.is_queued_for_deletion():
			f.queue_free()
	_rip_clear()
	var p = _p()
	if p != null and p.is_inside_tree():
		p.respawn()
		p.head.rotation.x = 0.0   # (looking level: a section aimed up or down)
		p.buttons.always_read = false
		p.invulnerable = _inv0
		if p.style != null:
			p.style.reset()
		if p.arsenal.weapon != _weapon0 and p.arsenal.loadout().has(_weapon0):
			await _hold_weapon(p, _weapon0)
	await _frames(2)
	for i in 90:   # (the spawn point is a little above the floor: landed, as a section expects to start)
		if p == null or not p.is_inside_tree() or p.is_on_floor():
			break
		await physics_frame


## Every Lab knob back to what its script has (a section that changed one, through the Lab or
## straight on the object, and didn't put it back, or returned early on a failed check).
func _knobs_to_defaults() -> void:
	var lab = root.get_node("Lab")
	for section: String in lab.section_titles():
		for info: Dictionary in lab.find_section(section).props:
			var prop: String = info["name"]
			if info["usage"] & (PROPERTY_USAGE_GROUP | PROPERTY_USAGE_SUBGROUP | PROPERTY_USAGE_CATEGORY) or (section == "Lab" and prop == "play_mode"):
				continue
			if not TuningFiles.same(lab.current_value(section, prop), lab.default_value(section, prop)) or (lab._overrides.get(section, {}) as Dictionary).has(prop):
				lab.set_value(section, prop, null)


func _p():
	return get_first_node_in_group("player")


func _hud():
	return get_first_node_in_group("hud")


func _telemetry_on():
	var tel = root.get_node("Telemetry")
	tel.dir = "user://test_runs"
	tel.enabled = true
	return tel
