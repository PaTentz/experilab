extends "res://tests/helpers/suite.gd"
## The game's systems: the run, telemetry, sounds, look, pause, modes, codex, perf, saved tuning, names.


func sections() -> Array:
	return [
		section("tick", "A jump, a run and a dash cover the same ground at 120 physics steps a second as at 60", func() -> void: await _tick_checks(_p())),
		section("number", "Damage numbers read as big far away as near", func() -> void: await _number_checks()),
		section("names", "Every look-up by name in the scripts names something that exists", func() -> void: _name_lookup_checks()),
		section("modes", "The list of ways to play: ids that never move, doors, starting a scene on its own", func() -> void: await _modes_checks(current_scene)),
		section("run", "A fight from the 3-2-1 to the win and the restart", func() -> void:
			_telemetry_on()
			await _run_checks(current_scene, _p())).on_main(),
		section("telemetry", "The recording of that fight can be read back afterwards", func() -> void:   # (it reads what the run section recorded: that runs first if it didn't)
			var tel = _telemetry_on()
			if not _has_run("run"):
				await _run_checks(current_scene, _p())
			await _telemetry_checks(tel)).on_main().after("run"),
		section("paths", "Every file and every group the project names exists", func() -> void:
			_path_checks()
			_group_name_checks()),
		section("compile", "Every script compiles; no dead functions; the project's tidiness rules", func() -> void: _compile_checks()),
		section("saves", "Save files: written whole, a broken one is kept aside; the settings file", func() -> void:
			_save_guard_checks()
			_save_file_checks()
			_settings_file_checks()),
		section("flicker", "No two boxes of a level draw a face in the same place", func() -> void: await _flicker_checks()),
		section("sound_lab", "Every sound is a file with its Lab rows; the PLAY menu", func() -> void: await _sound_lab_checks()),
		section("music", "The world's music follows you", func() -> void: _music_checks()),
		section("look", "The look settings: outlines, lava, the start-up log", func() -> void: await _look_checks()),
		section("pause", "The pause menu", func() -> void: await _pause_checks()),
		section("codex", "The codex: a page for every boss", func() -> void: await _codex_checks()),
		section("stale", "Every value the owner saved still reaches a setting", func() -> void: _stale_checks()),
		section("labparts", "One Lab section made by several scripts", func() -> void: await _lab_parts_checks()),
		section("maindefaults", "The MAIN preset as what every setting starts from", func() -> void: await _main_default_checks()),
		section("labgone", "The Lab opened after an enemy kind left", func() -> void: await _lab_gone_enemy_checks()),
		section("perf", "Time budgets: loading VERTIGO, opening the Lab, the hook's aim search", func() -> void: await _perf_checks()).alone(),
	]


# Run loop, in a Fight Kit fight (the test dummy): countdown -> fight (the practice box gone) ->
# lose on death; win on the kill; restart. (It ran on BONK until the old bosses went to legacy/.)
func _run_checks(_main, _player) -> void:
	var lab = root.get_node("Lab")
	await _switch_mode(12, 15)
	root.get_node("Telemetry").enabled = true   # (the reload re-applied the Lab default: off in tests; the recorder checks read this run)
	var main = current_scene
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	var boss = run.fight.main_fighter() if run.fight != null else null
	if boss == null:
		_check("run: the dummy's fight is here", false, [run.fight])
		return
	_put(player, boss.global_position + Vector3(0, 0.05, 9))
	player.health = player.max_health
	run.countdown = 0.6
	run.start_warmup()
	_check("run warmup", run.state == 1 and player.fight == run.fight)
	# The 3-2-1 is tension: you can only look around (no moving, jumping, shooting, swapping),
	# and the fighter doesn't attack yet. GO lets you go.
	await _frames(1)
	var hold_p: Vector3 = player.global_position
	var hold_yaw: float = player.rotation.y
	var go_lands := []   # a "landing" right at GO without a fall (you were standing all along)
	var on_land := func(f: float) -> void:
		if run.state == 2 and run.time < 0.3 and f < 0.5:
			go_lands.append(f)
	player.landed.connect(on_land)
	player._was_on_floor = false   # (as a player freshly spawned into the fight: not stood anywhere yet, no fall)
	player._air_vy = 0.0
	player.buttons.always_read = true   # (clicks count without a window; the number keys can't here: the Arsenal is checked switched off instead)
	var rounds: int = player.gun.ammo
	var swings := [0]
	var on_swing := func(_s: int, _pw: float) -> void: swings[0] += 1
	player.sword.swung.connect(on_swing)
	for a: String in ["move_forward", "jump", "fire", "aim"]:
		Input.action_press(a)
	await _frames(8)
	player.turn(0.3, 0.0)   # what the mouse and the stick both turn you with
	for a: String in ["move_forward", "jump", "fire", "aim"]:
		Input.action_release(a)
	player.buttons.always_read = false
	player.sword.swung.disconnect(on_swing)
	var no_act: bool = player.gun.ammo == rounds and swings[0] == 0 and player.gun.aim_amount == 0.0 and not player.sword.guard.up
	var moved_h := Vector2(player.global_position.x - hold_p.x, player.global_position.z - hold_p.z).length()
	var parts_off: bool = [player.arsenal, player.fist, player.grapple, player.interactor, player.items, player.items.get_item(&"heal")].all(
		func(n: Node) -> bool: return not n.can_process())
	var held_still: bool = run.state == 1 and moved_h < 0.05 and player.global_position.y <= hold_p.y + 0.05 and parts_off and no_act \
		and not boss.brain_on and not is_equal_approx(player.rotation.y, hold_yaw)
	_check("run countdown: you can only look around (no moving, jumping, shooting, using); the fighter doesn't attack yet", held_still,
		[run.state, moved_h, player.global_position.y - hold_p.y, parts_off, no_act, boss.brain_on, player.rotation.y - hold_yaw])
	# The 3-2-1: your shots and punches don't hurt the fighter yet; after GO they do.
	var b_hp0: float = boss.health.health
	_put(player, boss.global_position + Vector3(0, 0.05, 6))
	_aim_at(player, boss.global_position + Vector3.UP * 1.0)
	await _frames(1)
	player.gun.shoot()
	player.fist.punch()
	await _frames(3)
	var cd_safe: bool = run.state == 1 and is_equal_approx(boss.health.health, b_hp0) and not _combat().can_hurt(boss)
	for i in 60:
		if run.state == 2:
			break
		await physics_frame
	await _frames(12)   # (the gun's fire rate)
	_aim_at(player, boss.global_position + Vector3.UP * 1.0)
	player.gun.shoot()
	await _frames(3)
	_check("run countdown: hits during the 3-2-1 don't hurt the fighter; after GO they do", cd_safe and boss.health.health < b_hp0, [cd_safe, b_hp0, boss.health.health])
	boss.health.revive()
	await _frames(20)
	player.landed.disconnect(on_land)
	_check("run fight starts: GO lets you go, the fighter fights (no fake landing at GO)", run.state == 2 and boss.brain_on and not player.controls_locked \
		and player.gun.process_mode == Node.PROCESS_MODE_INHERIT and go_lands.is_empty(), [run.state, player.controls_locked, boss.brain_on, go_lands])
	_check("practice box gone in a fight", get_nodes_in_group("targets").is_empty() and main.get_node_or_null("Arena") == null)
	await _frames(30)
	_check("run clock ticks", run.time > 0.3, run.time)
	# The run's numbers (the recording's summary): each thing counted once, all of it in by the end
	# (gun damage used to be in twice, the last burst's shots missing), and a retry starts them again.
	var tel = root.get_node("Telemetry")
	tel.flush_burst()
	tel._run_stats = {}
	var summary := []   # every run_end's numbers, and what every run_start said
	var starts := [0]
	var at_state := func(s: int) -> void:   # (after the recorder's own: it was connected first)
		if s == 3 or s == 4:
			summary.append(tel._run_stats.duplicate())
		elif s == 2:
			starts[0] += 1 if tel._run_stats.is_empty() and tel._in_run else 0
	run.state_changed.connect(at_state)
	player.invulnerable = true
	boss.brain_on = false   # (it stands still: the numbers are yours)
	var hr := HitResult.new()
	hr.crit = true
	hr.damage = 12.0
	player.gun.fired.emit()
	player.gun.fired.emit()
	player.arsenal.landed.emit(Weapons.def(player.arsenal.weapon), &"fire", hr)   # (the held gun fired those shots)
	player.invulnerable = false
	player.take_hit(10.0, Vector3.FORWARD, "test poke")
	player.take_hit(9999.0, Vector3.FORWARD, "test poke")
	await _frames(2)
	var st: Dictionary = summary[0] if not summary.is_empty() else {}
	var gun_id := String(Weapons.def(player.arsenal.weapon).id)
	_check("recorder: a fight's numbers count each shot and its damage once, the last burst too", st.get("shots") == 2.0 and st.get("shots_" + gun_id) == 2.0
		and st.get("gun_hits") == 1.0 and st.get("gun_crits") == 1.0 and st.get("gun_dmg") == 12.0 and st.get("dmg_" + gun_id) == 12.0
		and float(st.get("hurt_test poke", 0.0)) > 10.0 and tel._burst.is_empty(), st)
	_check("death loses the run (the fight's death screen)", run.state == 4 and run.fight.lost, run.state)
	_check("no stray shots after end", get_nodes_in_group("projectiles").is_empty() and get_nodes_in_group("hazards").is_empty())
	# A fresh try, then the kill wins it.
	run.fight.retry()
	_check("recorder: a retry from the death screen is a new run, its numbers start at nothing", starts[0] == 1, [starts[0], tel._run_stats])
	await _frames(5)
	run.state_changed.disconnect(at_state)
	run = get_first_node_in_group("run")
	player = get_first_node_in_group("player")
	player.invulnerable = true
	boss = run.fight.main_fighter()
	boss.take_hit(99999.0, boss.global_position + Vector3.UP)
	await _hitstop_over()
	await _frames(5)
	_check("the kill wins the run", run.state == 3 and run.fight.won, run.state)
	Progress.beaten.erase(run.boss_label())
	player.invulnerable = false
	var labt = root.get_node("Lab")
	labt.set_value("HUD", "kill_counter", false)
	var cosmetic_ok: bool = labt.tweaked().is_empty()
	labt.set_value("Lab", "enemy_damage", 2.0)
	var fight_tweak: bool = labt.tweaked() == ["Lab"]
	labt.set_value("Lab", "enemy_damage", null)
	labt.set_value("HUD", "kill_counter", null)
	_check("tweaks: looks don't count as a tweak, fight changes do", cosmetic_ok and fight_tweak and labt.tweaked().is_empty(), labt.tweaked())
	labt.set_value("HUD", "crosshair", false)   # dev switch: no crosshair at all (a look, not a fight tweak)
	var hud_x = get_first_node_in_group("hud")
	hud_x.crosshair.queue_redraw()
	await process_frame
	_check("hud: crosshair switch hides it, doesn't count as a tweak", not hud_x.crosshair.showing() and labt.tweaked().is_empty(), labt.tweaked())
	labt.set_value("HUD", "crosshair", null)

	run.restart()
	await _frames(5)
	var run2 = get_first_node_in_group("run")
	_check("restart reloads into countdown", run2 != null and run2 != run and run2.state == 1
		and root.get_node("Fx").world().get_child_count() == 0, run2.state if run2 else null)
	var mu = root.get_node("Music")
	_check("music: a restart (a scene change) is a new arrival: the track will start over", mu._bound == run2.get_parent().get_node("Player")
		and (mu._restart or (mu.want == 1.0 and mu.player.playing)), [mu._bound, mu._restart, mu.want])

	# Scene changes fade: to black, swap, wait for smooth frames, back in.
	var tr = root.get_node("Transition")
	tr.force_fades = true
	tr.fade_out = 0.05   # short, to keep the test fast
	tr.fade_in = 0.05
	tr.max_wait = 0.2
	var swaps := [0]
	var count_swap := func() -> void: swaps[0] += 1
	tr.swapped.connect(count_swap)
	tr.reload()
	await _frames(1)
	var still_old: bool = get_first_node_in_group("run") == run2 and tr.busy()
	tr.reload()   # a second request while fading doesn't start another fade
	var started_ms := Time.get_ticks_msec()   # (it fades by the real clock; plenty, for a busy PC)
	while tr.busy() and Time.get_ticks_msec() - started_ms < 30000:
		await process_frame
	var run_faded = get_first_node_in_group("run")
	_check("transition: old scene fades out, swaps once, fades back in", still_old and swaps[0] == 1 and not tr.busy()
		and run_faded != null and run_faded != run2 and not tr.visible, [still_old, swaps[0], tr.phase, Time.get_ticks_msec() - started_ms])
	# Asked again once the new scene is in (still black, or fading back in): that one goes too.
	tr.reload()
	while tr.phase != tr.Phase.IN and Time.get_ticks_msec() - started_ms < 60000:
		await process_frame
	var in_phase: bool = tr.phase == tr.Phase.IN
	var seen_run = get_first_node_in_group("run")
	tr.reload()
	while tr.busy() and Time.get_ticks_msec() - started_ms < 90000:
		await process_frame
	run_faded = get_first_node_in_group("run")
	_check("transition: a change asked for while it's fading back in happens too", in_phase and swaps[0] == 3 and run_faded != seen_run and not tr.visible, [in_phase, swaps[0], tr.phase])
	tr.swapped.disconnect(count_swap)
	tr.force_fades = false
	tr.fade_out = 0.15
	tr.fade_in = 0.25
	tr.max_wait = 2.0
	run2 = run_faded

	# Play mode (Lab PLAY menu): arena = no fight, practice stuff stays; back to the fight.
	lab.open()   # picked from the Lab's PLAY menu: the Lab closes, the game runs (once stayed paused = frozen)
	await _switch_mode(1, 5)
	var run3 = get_first_node_in_group("run")
	_check("arena mode: no fight, targets stay", run3 != run2 and run3.mode == 1 and run3.state == 0
		and get_nodes_in_group("fighters").is_empty() and not get_nodes_in_group("targets").is_empty() and _flow().mode == 1 and not lab.is_open and not paused)
	await _switch_mode(12, 5)
	var run4 = get_first_node_in_group("run")
	_check("back to the fight", run4 != run3 and run4.mode == 12 and run4.state == 1 and get_nodes_in_group("fighters").size() >= 1, [run4.mode, run4.state])
	await _mode_back(5)
	_check("play mode back to the default: the practice box, nothing left over", get_first_node_in_group("run").mode == 1 and lab._overrides == {"Ammo": {"endless": false}}, lab._overrides)


# Run recorder: the run above must be readable from its file afterwards.
func _telemetry_checks(tel) -> void:
	tel.enabled = true   # the scene reloads above re-applied the Lab default (off in tests)
	tel.mark("test")
	await _frames(2)
	tel._file.flush()
	var text: String = FileAccess.get_file_as_string(tel.path)
	var kinds := {}
	var hurt_src := ""
	for line in text.split("
", false):
		var e = JSON.parse_string(line)
		kinds[e["ev"]] = true
		if e["ev"] == "hurt":
			hurt_src = e["src"]
	_check("recorder logs the run", kinds.has("session") and kinds.has("run_start") and kinds.has("run_end") and kinds.has("s") and kinds.has("died") and kinds.has("mark"), kinds.keys())
	_check("recorder knows what hurt you", hurt_src != "", hurt_src)
	# Hitches say what just happened: shots, swaps, spawns, first-time scenes.
	await process_frame
	tel.count("shots")
	tel.count("gun_dmg", 20.0)
	tel.note("swap_shotgun")
	var probe := Node.new()
	root.add_child(probe)
	var ctx: Dictionary = tel._watch.report(120, root.get_viewport_rid())
	probe.queue_free()
	var before: Dictionary = ctx.get("before", {})
	_check("hitch report: what happened just before", ctx["ms"] == 120 and before.get("shots") == 1 and before.has("swap_shotgun")
		and not before.has("gun_dmg") and int(ctx["spawned"]) >= 1, ctx)
	# Guns: one "gun" event per burst (a different gun or a pause ends it), damage per weapon.
	tel._burst = {}
	var bu: Dictionary = tel.burst_for(1)
	bu["shots"] += 2
	bu["hits"] += 12
	bu["dmg"] += 300.0
	bu["dist"].append_array([2.0, 3.0, 9.0])
	var sg_dmg := _stat("dmg_shotgun")
	tel.burst_for(0)
	_check("recorder: another gun ends the burst; its event adds nothing to the totals (its hits already did)", _stat("dmg_shotgun") == sg_dmg and int(tel._burst["w"]) == 0, tel._run_stats)
	# A flying shot's hit (arrow, bomb, boomerang, and their blasts) counts in its own gun's burst:
	# before, only bullets did (a session online, 2026-12-13: the fire bow read 0 damage over 38 arrows).
	tel.flush_burst()
	var fb := HitResult.new()
	fb.damage = 40.0
	var fb_slot: int = Weapons.slot_of(&"fire_bow")
	tel._player.arsenal.landed.emit(Weapons.def(fb_slot), &"fire", fb)
	var fbb: Dictionary = tel._burst.duplicate()
	var sw_hr := HitResult.new()
	sw_hr.damage = 30.0
	tel._player.arsenal.landed.emit(Weapons.def(Weapons.slot_of(&"sword")), &"fire", sw_hr)
	var sword_kept_out: bool = tel._burst.get("dmg", -1.0) == 40.0
	_check("recorder: a flying shot's hit counts for the gun that fired it (not the sword's)", int(fbb.get("w", -1)) == fb_slot and int(fbb.get("hits", 0)) == 1
		and is_equal_approx(float(fbb.get("dmg", 0.0)), 40.0) and sword_kept_out, [fbb, tel._burst])
	tel._burst = {}
	tel._burst = {}
	# Errors on a friend's PC land in the recording: where, what, how often. One error firing
	# every frame is written 3 times, then only counted (totals at the end of the session).
	# (Fed straight to the logger: a real push_error would trip this runner's error check.)
	var el = load("res://scripts/game/error_log.gd").new()
	tel.errors = el
	for i in 5:
		el._log_error("_tick", "res://scripts/x.gd", 12, "", "boom every frame", false, 2, [])
	el._log_error("", "core/thing.cpp", 40, "Condition \"p.d == 0\" is true.", "", false, 0, [])
	tel._write_errors()
	tel._close()
	var etext: String = FileAccess.get_file_as_string(tel.path)
	var boom := 0
	var engine_err := false
	var counted := 0
	for line in etext.split("\n", false):
		var e = JSON.parse_string(line)
		if e["ev"] == "error" and e["msg"] == "boom every frame":
			boom += 1
		elif e["ev"] == "error" and String(e["msg"]).contains("p.d == 0") and e["kind"] == "error" and String(e["where"]).begins_with("core/thing.cpp:40"):
			engine_err = true
		elif e["ev"] == "error_counts":
			counted = int(e["counts"].get("script|res://scripts/x.gd:12 @ _tick|boom every frame", 0))
	tel.errors = null
	_check("recorder: errors go in the recording (script + engine), repeats written 3x then counted", boom == 3 and engine_err and counted == 5, [boom, engine_err, counted])
	# Closing the window: what the level still says as it leaves goes in the same recording, and nothing after that starts another.
	tel.mark("open again")
	var last_path: String = tel.path
	var files_before := DirAccess.get_files_at(tel.dir).size()
	tel._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	tel.log_event("layers", {"from": "a level leaving"})
	tel._exit_tree()
	tel.log_event("layers", {"from": "too late"})
	var last_text: String = FileAccess.get_file_as_string(last_path)
	_check("recorder: closing the window ends the one recording there is, the level's last lines in it, and starts no other",
		files_before > 0 and DirAccess.get_files_at(tel.dir).size() == files_before and tel.path == last_path and last_text.contains("a level leaving") and not last_text.contains("too late"),
		[files_before, DirAccess.get_files_at(tel.dir).size(), last_path, tel.path])
	tel._ended = false
	# A fight you leave before its end: its numbers are written too.
	tel.enabled = false
	await _switch_mode(12, 10)
	tel.enabled = true
	tel._bind()
	var left_run = get_first_node_in_group("run")
	left_run.start_fight()
	await _frames(20)
	tel.count("dashes", 3.0)
	await _mode_back(12)
	var left := {}
	tel._file.flush()
	for line in FileAccess.get_file_as_string(tel.path).split("\n", false):
		var e = JSON.parse_string(line)
		if e["ev"] == "run_end":
			left = e
	_check("recorder: a fight you leave writes its summary too", left.get("result") == "left" and left["stats"].get("dashes") == 3 and float(left["time"]) > 0.2 \
		and left.has("fight_time") and int(left["boss_hp_left"]) > 0, left)
	tel._close()
	# Which commit this is: a git worktree (its .git is a file) and a branch git has packed away say it too.
	var B = load("res://scripts/game/build_info.gd")
	var at: String = tel.dir + "/git"
	DirAccess.make_dir_recursive_absolute(at + "/main/worktrees/side")
	for put: Array in [["main/HEAD", "ref: refs/heads/main"], ["main/packed-refs", "# pack-refs\n1234567890 refs/heads/other\nabcdef1234 refs/heads/main\n"],
			["main/worktrees/side/HEAD", "ref: refs/heads/other"], ["main/worktrees/side/commondir", "../.."], ["dotgit", "gitdir: " + ProjectSettings.globalize_path(at) + "/main/worktrees/side"]]:
		var f := FileAccess.open(at + "/" + put[0], FileAccess.WRITE)
		f.store_string(put[1])
		f.close()
	_check("build: the commit is found with a packed branch and in a worktree", B._git_commit(at + "/main") == "abcdef1" and B._git_commit(at + "/dotgit") == "1234567",
		[B._git_commit(at + "/main"), B._git_commit(at + "/dotgit")])
	for gone: String in ["main/HEAD", "main/packed-refs", "main/worktrees/side/HEAD", "main/worktrees/side/commondir", "dotgit", "main/worktrees/side", "main/worktrees", "main", ""]:
		DirAccess.remove_absolute((at + "/" + gone).trim_suffix("/"))
	_drop_recordings()


# Music: the world theme follows you: in when you appear, a dip on death, out when you leave.
func _music_checks() -> void:
	var mu = root.get_node("Music")
	var settings = root.get_node("Settings")
	var sfx = root.get_node("Sfx")
	var player = current_scene.get_node("Player")
	var fin: float = mu.fade_in
	var fout: float = mu.fade_out
	_check("music: follows this scene's player, the world theme loops (whole track)", mu._bound == player and mu.track == mu.WORLD_THEME
		and mu.track.loop_mode == AudioStreamWAV.LOOP_FORWARD and mu.track.loop_begin == 0 and mu.track.get_length() > 120.0
		and absf(mu.track.loop_end - mu.track.get_length() * mu.track.mix_rate) < 2.0
		and root.get_node("Lab")._sections.has("Music"), [mu._bound, mu.track.loop_mode, mu.track.get_length()])
	var others := {}   # (any other track someone sets on a boss or a music zone)
	var mp3 := AudioStreamMP3.new()
	var silence := PackedByteArray([0xFF, 0xFB, 0x90, 0x00])   # (one frame of nothing, 417 bytes: an empty one can't be copied)
	silence.resize(417)
	mp3.data = silence + silence + silence + silence
	for kind: AudioStream in [AudioStreamOggVorbis.new(), mp3]:
		others[kind.get_class()] = [mu._looped(kind).loop, kind.loop]
	_check("music: an .ogg and an .mp3 loop too, on a copy (the file itself stays as it is)",
		others == {"AudioStreamOggVorbis": [true, false], "AudioStreamMP3": [true, false]}, others)
	# Appearing: silent first (an old track fades out), then the track from the top, fading in.
	mu.level = 0.8
	mu.want = 1.0
	mu.arrive()
	mu.step(fout * 0.5)
	var tail: bool = absf(mu.level - 0.3) < 0.01   # (the old one still dying away)
	mu.step(fout)
	var from_top: bool = mu.player.playing and mu.player.stream == mu.track and mu.want == 1.0 and mu.level == 0.0
	mu.step(fin * 0.5)
	var half: float = mu.level
	mu.step(fin)
	_check("music: arriving fades the old out, starts the track over, fades in over fade_in", tail and from_top
		and absf(half - 0.5) < 0.02 and mu.level == 1.0, [tail, from_top, half, mu.level])
	# Loudness: Lab volume x pause menu music slider; the sound box and the Lab switch silence it.
	var full: float = mu.gain()
	settings.set_value("music_volume", 0.5)   # (the Lab's Music volume gets it on top)
	var halved: float = mu.gain()
	settings.set_value("music_volume", 1.0)
	settings._saved_keys.erase("music_volume")
	sfx.enabled = false
	var sound_off: float = mu.gain()
	sfx.enabled = true
	mu.enabled = false
	var music_off: float = mu.gain()
	mu.enabled = true
	_check("music: Lab volume x music slider; sound box off or music off = silent", is_equal_approx(full, mu.volume)
		and is_equal_approx(halved, mu.volume * 0.5) and sound_off == 0.0 and music_off == 0.0, [full, halved, sound_off, music_off])
	# Dying: a dip (all the way out, even with an instant respawn), then back in; the track goes on.
	# (the real signals: a death here could end a run, so the music is told directly, its hookup checked)
	var hooked: bool = player.died.is_connected(mu.died) and player.respawned.is_connected(mu.back)
	var was_at: Transform3D = player.global_transform
	var backs := [0]
	var count := func() -> void: backs[0] += 1
	player.respawned.connect(count)
	player.respawn()   # (says so: respawned)
	player.respawned.disconnect(count)
	player.global_transform = was_at
	mu.level = 1.0
	mu.want = 1.0
	mu._back = false
	mu.died()
	mu.back()   # (outside a fight you.re back at once)
	mu.step(fout * 0.5)
	var dipping: bool = mu.want == 0.0 and mu.level > 0.3 and mu.level < 0.7
	mu.step(fout * 0.6)
	var bottom: bool = mu.level == 0.0 and mu.want == 1.0
	mu.step(fin + 0.1)
	_check("music: death fades it out, the respawn brings it back in (same track, not restarted)", hooked and backs[0] == 1 and dipping and bottom
		and mu.level == 1.0 and not mu._restart and mu.player.stream == mu.track, [hooked, backs[0], dipping, bottom, mu.level])
	# A fight lost: out, and it stays out (until you appear somewhere new).
	mu.died()
	mu.step(fout + fin + 5.0)
	var stays: bool = mu.level == 0.0 and mu.want == 0.0
	# Online, a friend gets you up: back in.
	var net = root.get_node("Net")
	net.down.get_up(player, 1.0)
	mu.step(0.01)
	mu.step(fin + 0.1)
	_check("music: a lost fight stays silent; got up online = back in", stays and mu.level == 1.0, [stays, mu.level])
	# Leaving (a door, a restart: any scene change): out, and no coming back without an arrival.
	var tr = root.get_node("Transition")
	tr.started.emit()
	mu.step(fout + fin + 5.0)
	_check("music: leaving fades it out and it stays out", mu.level == 0.0 and mu.want == 0.0, [mu.level, mu.want])
	mu.arrive()   # (as you were)
	mu.step(fout + fin + 0.1)


func _sound_lab_checks() -> void:
	var lab = root.get_node("Lab")
	lab.panel.make_tabs(true)   # (every tab built, as opening each one would: this section doesn't lean on another having done it)
	var sfx = root.get_node("Sfx")
	var names := []
	for info in lab.find_section("Sound").props:
		names.append(String(info["name"]))
	_check("sound tab: per-sound rows", names.has("shot_vol") and names.has("crack_pitch"), names.size())
	_check("sound tab: no engine group header", not names.has("Editor Description"))
	# Every sound is its own file (resources/sounds/, listed in bank.tres): unique names, each
	# with layers or a file, each builds, each has its Lab rows; a sound file wins over layers.
	var bank_bad: Array = []
	var bank_files: Array = sfx.BANK_FILE.sounds
	for s in bank_files:
		var st: AudioStream = sfx._stream_of(s) if s != null else null
		if s == null or s.id == "" or not s.resource_path.begins_with("res://resources/sounds/") or (s.layers.is_empty() and s.file == null) \
				or not (st is AudioStreamWAV and (st as AudioStreamWAV).data.size() > 100) or not names.has(s.id + "_vol"):
			bank_bad.append(s.id if s != null else "null")
	var with_file = sfx.bank["shot"].duplicate()
	with_file.file = AudioStreamWAV.new()
	_check("sounds: each its own file in the bank (unique names, layers or a file, each builds, each has its Lab rows); a file wins over the layers",
		bank_bad.is_empty() and sfx.bank.size() == bank_files.size() and bank_files.size() >= 100 and sfx._stream_of(with_file) == with_file.file,
		[bank_bad.slice(0, 4), sfx.bank.size(), bank_files.size()])
	# All of them are made ahead, on other threads: there before anything plays them, the same as made on the spot.
	await _until(func() -> bool: return sfx._to_make.is_empty() and sfx._bank_making.is_empty(), 600)
	var not_ready: Array = sfx.bank.keys().filter(func(id: String) -> bool: return not sfx._streams.has(id))
	_check("sounds: the whole bank is made while the game starts, the same as made on the spot",
		not_ready.is_empty() and sfx._streams["beep"].data == sfx._build(sfx.bank["beep"].recipe()).data and sfx._streams["beep"].data.size() > 100, not_ready.slice(0, 4))
	# The hand cannon and the AR have their own shots, with a boom or thump and a tail that rings on.
	var secs := func(id: String) -> float: return float((sfx._stream_of(sfx.bank[id]) as AudioStreamWAV).data.size() / 2) / float(sfx.RATE)
	var pistol_def = load("res://resources/weapons/pistol/pistol_weapon.tres")
	_check("sounds: the hand cannon plays its own shot (a boom ringing on), the AR a longer crack than before",
		pistol_def.shot_sounds == PackedStringArray(["hand_cannon"]) and secs.call("hand_cannon") > 0.5 and secs.call("rifle") > 0.25,
		[pistol_def.shot_sounds, secs.call("hand_cannon"), secs.call("rifle")])
	# The dot crosshair: its size is a setting, and its spread ring shows once the spread is wider than the dot.
	var hud_d = get_first_node_in_group("hud").crosshair
	lab.set_value("HUD", "crosshair_dot_size", 1.4)
	var dot_ok: bool = is_equal_approx(hud_d.crosshair_dot_size, 1.4) and hud_d.ring_shows(4.0) and not hud_d.ring_shows(3.5) \
		and lab.knob_doc("HUD", "crosshair_dot_size") != "" and lab.path_of("HUD", "Crosshair look").begins_with("HUD & screen  ›  Crosshair")
	lab.set_value("HUD", "crosshair_edge", 0.3)
	lab.set_value("HUD", "crosshair_size", 1.6)
	lab.set_value("HUD", "crosshair_dot_width", 3.0)
	dot_ok = dot_ok and not hud_d.ring_shows(4.0) and lab.knob_doc("HUD", "crosshair_dot_width") != "" and lab.knob_doc("HUD", "crosshair_dot_height") != ""   # (a wide dot: the ring waits till the spread is past its ends)
	lab.set_value("HUD", "crosshair_dot_width", null)
	dot_ok = dot_ok and hud_d.ring_shows(3.5) and is_equal_approx(hud_d.crosshair_size, 1.6) and lab.knob_doc("HUD", "crosshair_edge") != "" and lab.knob_doc("HUD", "crosshair_size") != ""
	for p: String in ["crosshair_dot_size", "crosshair_dot_width", "crosshair_dot_height", "crosshair_edge", "crosshair_size"]:
		lab.set_value("HUD", p, null)
	_check("crosshair: the dot's size, width and height, every crosshair's dark edge and the cross and circle's size are settings (HUD & screen > Crosshair); the dot's spread ring shows once the spread is wider than the dot (4 px with a 1.4 dot: it used to hide under 6; 3.5 px with a thin edge)",
		dot_ok and is_equal_approx(hud_d.crosshair_dot_size, 2.2), [hud_d.crosshair_dot_size, lab.path_of("HUD", "Crosshair look")])
	# The small cross: every gun can pick it, its spread ring waits till the spread is past its ends.
	var picks := []
	for sec: String in ["Pistol", "Assault rifle", "Shotgun", "Sniper"]:
		var pairs: Array = LabSection.choices(lab.setting_info(sec, "crosshair"))
		picks.append(pairs.any(func(p: Array) -> bool: return p[0] == "small cross" and p[1] == 4))
	var tiny: Array = [hud_d.ring_shows(5.6, 4), hud_d.ring_shows(5.8, 4)]
	lab.set_value("HUD", "small_cross_size", 6.0)
	tiny.append(hud_d.ring_shows(5.8, 4))
	lab.set_value("HUD", "small_cross_size", null)
	var told := ["small_cross_size", "small_cross_thickness", "small_cross_gap"].all(func(p: String) -> bool: return lab.knob_doc("HUD", p) != "")
	_check("crosshair: the small cross is a choice for every gun, its size, thickness and gap are settings, and its spread ring shows past its ends",
		picks == [true, true, true, true] and tiny == [false, true, false] and told, [picks, tiny, told])
	lab.set_value("Sound", "shot_vol", 0.0)
	_check("sound tab: muting one sound", is_equal_approx(float(sfx._sound_vol.get("shot", 1.0)), 0.0))
	lab.set_value("Sound", "shot_vol", null)
	_check("sound tab: reset restores 1.0", is_equal_approx(float(sfx.get("shot_vol")), 1.0))
	_check("lab: tab buttons match tabs", lab.panel._tab_buttons.get_child_count() == lab.panel.tabs.get_tab_count())
	var groups := func(section: String) -> Array:
		return lab.find_section(section).props.filter(func(i: Dictionary) -> bool: return i["usage"] & PROPERTY_USAGE_GROUP).map(func(i: Dictionary) -> String: return i["name"])
	_check("lab regroup: small tabs shared, hook groups first; the sound groups by kind (no per-boss groups: the old bosses are in legacy/)",
		lab.panel.tab_entries.get("HUD & screen", []).has("Run") and lab.panel.tab_entries["Testing"].has("Lab")
		and not lab.panel.tab_entries.has("Run") and not lab.has_section("Boss")
		and groups.call("Grapple").slice(0, 4) == ["Hook", "Aim help", "Reel", "Swing"] and groups.call("Sound").has("Enemy and boss sounds")
		and groups.call("Sound").filter(func(g: String) -> bool: return g.ends_with(" sounds")).size() == 4
		and names.has("wall_vol"), [lab.panel.tab_entries.keys(), groups.call("Sound"), groups.call("Grapple").slice(0, 4)])
	await _lab_tabs_checks(lab)

	# Search: rows from any tab in one list; they edit and show changes like the tab rows.
	var finds = lab.panel.search
	lab.panel.search_for("air jump")
	var shown: bool = finds.visible and not lab.panel.tabs.visible and finds.rows.has("Air jump/saved_air_jump")
	lab.set_value("Air jump", "saved_air_jump", false)
	var lbl: Label = finds.rows["Air jump/saved_air_jump"].label if shown else null
	var marked: bool = lbl != null and lbl.get_theme_color("font_color").g < 0.8   # orange = changed
	lab.set_value("Air jump", "saved_air_jump", null)
	# A word that finds hundreds: every place is there, none cut off, how enemies die first; one opens on its settings.
	lab.panel.search_for("spark")
	var all: Array = lab.panel.search.matches("spark")
	var spots: Array = finds._list.get_children().filter(func(c: Node) -> bool: return c is LabFold)
	var count := func(fold: LabFold) -> int: return int(fold._title.text.get_slice("(", fold._title.text.get_slice_count("(") - 1))
	var listed: int = spots.reduce(func(sum: int, fold: LabFold) -> int: return sum + count.call(fold), 0)
	var first: String = spots[0]._title.text
	spots[0]._title.pressed.emit()
	var opened: bool = finds.rows.keys().size() > 10 and finds.rows.keys().all(func(k: String) -> bool: return k.contains(": kill bits/"))
	var by_word: Array = lab.panel.search.matches("enemies die spark")
	_check("lab search: 'spark' lists every place it's in, none cut off, how enemies die first, and 'enemies die spark' finds only those",
		all.size() > lab.panel.search.MOST_ROWS and listed == all.size() and first.contains("ENEMIES") and first.contains("KILL SPARKS") and opened
		and by_word.size() > 20 and by_word.all(func(f) -> bool: return f.section.containsn("kill")), [all.size(), listed, first, opened, by_word.size()])
	var cut := []   # (the same for any word that finds a lot, not only sparks)
	for w: String in ["explosion", "speed", "color", "damage", "time", "hasp", "gun", "sound"]:
		lab.panel.search_for(w)
		var shown_n: int = finds._list.get_children().reduce(func(sum: int, c: Node) -> int: return sum + (count.call(c) if c is LabFold else 0), 0)
		if lab.panel.search.matches(w).size() <= lab.panel.search.MOST_ROWS or shown_n != lab.panel.search.matches(w).size():
			cut.append([w, lab.panel.search.matches(w).size(), shown_n])
	_check("lab search: no word's results are cut off (explosion, speed, color, damage...)", cut.is_empty(), cut)
	var none: bool = lab.panel.search.matches("zzzq").is_empty() and lab.panel.search.matches("hook range").size() >= 1
	lab.panel.search_for("")
	_check("lab search: finds across tabs, marks changes, empty = tabs back", shown and marked and none and lab.panel.tabs.visible and not finds.visible,
		[shown, marked, none])

	# A/B: A keeps the tuning you had, B is a copy you change; F2 flips; the Lab's own settings stay out.
	var panel = get_first_node_in_group("hud").panel
	var mode_before: int = lab.effective_play_mode()
	var f2 := InputEventKey.new()
	f2.keycode = KEY_F2
	f2.pressed = true
	lab._input(f2)   # in-game F2 with no A/B running: nothing happens
	var no_surprise: bool = lab.ab_slot() == ""
	lab.ab_swap()
	var on_b: bool = lab.ab_slot() == "b" and lab.panel._ab_tag.visible
	lab.set_value("HUD", "dash_box_width", 11.0)
	lab.ab_swap()
	var w_a := float(panel.dash_box_width)
	lab.ab_swap()
	var w_b := float(panel.dash_box_width)
	lab.ab_stop()
	var kept := float(panel.dash_box_width)
	lab.set_value("HUD", "dash_box_width", null)
	_check("lab A/B: F2 flips between A and B, stop keeps the one you're on, stray F2 starts nothing", no_surprise and on_b and w_a == 18.0 and w_b == 11.0 and kept == 11.0
		and lab.ab_slot() == "" and not lab.panel._ab_tag.visible and lab.effective_play_mode() == mode_before, [on_b, w_a, w_b, kept])
	# Pause menu settings scale the tuning (never replace it); Esc on the settings page goes back.
	var st = root.get_node("Settings")
	var pl = get_first_node_in_group("player")
	st.set_value("mouse_sensitivity", 2.0)
	st.set_value("ads_sensitivity", 0.5)
	st.set_value("field_of_view", 110.0)
	st.set_value("invert_y", true)
	st.set_value("volume", 0.5)
	st.set_value("fullscreen", true)
	var full_flip: bool = st.wants_fullscreen()
	lab.set_value("Engine", "fullscreen", true)   # the Lab twin says fullscreen: the setting flips it back
	full_flip = full_flip and not st.wants_fullscreen()
	lab.set_value("Engine", "fullscreen", null)
	var d_mouse: float = lab.lab_value("Player", "mouse_sensitivity")
	var d_ads: float = lab.lab_value("Player", "ads_sensitivity")
	var d_fov: float = lab.lab_value("Camera", "base_fov")
	var applied: bool = is_equal_approx(pl.mouse_sensitivity, d_mouse * 2.0) and is_equal_approx(pl.ads_sensitivity, d_ads * 0.5) and is_equal_approx(pl.camera.base_fov, d_fov + 15.0) and pl.invert_y \
		and is_equal_approx(lab.current_value("Player", "mouse_sensitivity"), d_mouse) and lab.tweaked().is_empty() \
		and is_equal_approx(AudioServer.get_bus_volume_db(0), linear_to_db(0.5)) and full_flip
	st.reset()
	_lab_tabs_of(lab, ["Engine", "Player", "Camera", "Sound"])   # the twins show once their tabs are built
	var back_to_default: bool = is_equal_approx(pl.mouse_sensitivity, d_mouse) and is_equal_approx(pl.ads_sensitivity, d_ads) and is_equal_approx(pl.camera.base_fov, d_fov) and not pl.invert_y \
		and not st.wants_fullscreen() and lab.panel.rows.has("Engine/fullscreen")
	# Every Settings item has its Lab twin (the tuning it scales or flips).
	for k in ["mouse_sensitivity", "ads_sensitivity", "invert_y"]:
		back_to_default = back_to_default and lab.panel.rows.has("Player/" + k)
	back_to_default = back_to_default and lab.panel.rows.has("Camera/base_fov") and lab.panel.rows.has("Sound/enabled") and lab.panel.rows.has("Sound/volume")
	var pause = root.get_node("Pause")
	pause.set_open(true)
	pause.show_settings(true)
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	pause._unhandled_input(esc)
	var esc_back: bool = pause.is_open and pause._main.visible and not pause.settings.visible
	pause.set_open(false)
	_check("settings: sensitivity, aim sensitivity, fov, invert, fullscreen, volume go on top of their Lab knobs (the Lab keeps its own number, no tweak counted) and reset, each has a Lab twin; esc on the page goes back", applied and back_to_default and esc_back and not paused,
		[applied, back_to_default, esc_back])
	# Every setting, from its file (a new one is checked here the day it's added): a label, a
	# heading and a help text; a row of its kind in the menu that shows its value; a Lab twin for
	# each knob it works on; set, each knob gets the Lab's value with the setting on top (the Lab's
	# own number unchanged, no tweak counted); Defaults puts each knob back to the Lab's.
	var SD = load("res://scripts/settings/setting_defs.gd")
	var pm = root.get_node("Pause")
	var sbad: Array = []
	var ids := {}
	for d in SD.LIST:
		if ids.has(d.id) or d.label == "" or d.section == "" or d.hint == "":
			sbad.append([d.id, "named"])
		ids[d.id] = true
		var r = pm.settings.rows.get(d.id)
		var widget_ok: bool = r != null and ((d.kind == 0 and r.control is HSlider) or (d.kind == 1 and r.control is CheckButton) or (d.kind == 2 and r.control is OptionButton))
		if not widget_ok:
			sbad.append([d.id, "row"])
			continue
		for t: String in d.targets:
			var p := t.split("/")
			if lab.setting_info(p[0], p[1]).is_empty():
				sbad.append([d.id, "no Lab twin", t])
		var start = d.start_value()
		var tv: Variant
		match d.kind:
			1:
				tv = not bool(start)
			2:
				tv = (int(start) + 1) % d.choices.size()
			_:
				tv = d.max_value if not is_equal_approx(float(start), d.max_value) else d.min_value
		st.set_value(d.id, tv)
		for t: String in d.targets:
			var p := t.split("/")
			if lab.setting_info(p[0], p[1]).is_empty():
				continue
			var labv = lab.lab_value(p[0], p[1])
			var want = d.combine(labv, tv, true)
			var got = lab.find_section(p[0]).owner(p[1]).get(p[1])
			var same: bool = is_equal_approx(float(got), float(want)) if typeof(want) == TYPE_FLOAT else got == want
			if not same or not (lab.current_value(p[0], p[1]) == labv):
				sbad.append([d.id, t, "got", got, "want", want])
		pm.settings.refresh()
		var w = r.control
		var shows: bool = (w is HSlider and is_equal_approx(w.value, float(tv))) or (w is CheckButton and w.button_pressed == bool(tv)) or (w is OptionButton and w.selected == int(tv))
		if not shows:
			sbad.append([d.id, "menu shows", tv])
	var no_tweak: bool = lab.tweaked().is_empty()
	st.reset()
	for d in SD.LIST:
		if d.reset_keeps:   # (sound: Defaults keeps yours; put it back by hand)
			st.set_value(d.id, d.start_value())
			st._saved_keys.erase(d.id)
			st._push(d)
		for t: String in d.targets:
			var p := t.split("/")
			if lab.setting_info(p[0], p[1]).is_empty():
				continue
			var want = d.combine(lab.lab_value(p[0], p[1]), d.start_value(), false)
			var got = lab.find_section(p[0]).owner(p[1]).get(p[1])
			if not ((is_equal_approx(float(got), float(want))) if typeof(want) == TYPE_FLOAT else got == want):
				sbad.append([d.id, t, "after Defaults", got, want])
	# Before any level (the main menu: no player yet): the always-there parts' knobs are bound, so
	# settings work there too (sky detail, music, the controller).
	var keep_player = lab._player
	lab._player = null
	lab._overrides["Transition"] = {"fade_out": 0.77}   # (your own tuning is on them too: the first fade is the one out of the menu)
	lab._bind_globals()
	var menu_fade: bool = root.get_node("Transition").fade_out == 0.77
	lab.set_value("Transition", "fade_out", null)
	var menu_bound: bool = lab.has_section("Sky") and lab.has_section("Music") and lab.has_section("Controller") and not lab.has_section("Player")
	var sk = root.get_node("Skies")
	st.set_value("sky_detail", 0)
	var menu_sky: bool = sk.detail == 0
	st.set_value("music_volume", 0.5)
	var menu_music: bool = is_equal_approx(root.get_node("Music").volume, float(lab.lab_value("Music", "volume")) * 0.5)
	st.reset()
	var menu_reset: bool = sk.detail == int(lab.lab_value("Sky", "detail"))
	lab._player = keep_player
	lab._bind_scene()
	_check("settings: before any level (the main menu) the sky, music and controller knobs are bound with your tuning on them, and settings work on them; Defaults puts them back",
		menu_bound and menu_fade and menu_sky and menu_music and menu_reset, [menu_bound, menu_fade, menu_sky, menu_music, menu_reset])
	# Parts that had numbers outside the Lab: using things, talking (lines' reading time), doors
	# (only their tuning: a door's key, target and colour are its own, not knobs), the hook's ledge
	# aim, effect caps.
	var new_knobs: bool = lab.setting_info("Using things", "reach").size() > 0 and lab.setting_info("Talking", "line_per_letter").size() > 0 \
		and lab.setting_info("Grapple", "ledge_weight").size() > 0 and lab.setting_info("FX", "max_casings").size() > 0
	var doors_ok: bool = not lab.has_section("Doors") or (lab.setting_info("Doors", "exit_distance").size() > 0 and lab.setting_info("Doors", "target_mode").is_empty() and lab.setting_info("Doors", "mode_key").is_empty())
	var t_was: float = SpeechBubble.read_time("hello there")
	lab.set_value("Talking", "line_per_letter", 1.0)
	var t_slow: float = SpeechBubble.read_time("hello there")
	lab.set_value("Talking", "line_per_letter", null)
	var talk_ok: bool = t_slow > t_was + 5.0 and is_equal_approx(SpeechBubble.read_time("hello there"), t_was)
	_check("lab: using things, talking, doors (tuning only), the hook's ledge aim and effect caps are knobs; talking's reading time changes how long lines stay",
		new_knobs and doors_ok and talk_ok, [new_knobs, doors_ok, talk_ok])
	# A choice with its own numbers (frame rate limit): unpicked it shows the Lab's number as its
	# choice; "no limit" gives the engine 0.
	var fps_lab: int = int(lab.lab_value("Engine", "max_fps"))
	var fps_shown: int = int(st.get_value("frame_limit"))
	var fps_def = SD.by_id("frame_limit")
	st.set_value("frame_limit", fps_def.choices.size() - 1)
	var no_limit: bool = Engine.max_fps == 0
	st.set_value("frame_limit", 1)
	var sixty: bool = Engine.max_fps == 60
	st.reset()
	var fps_back: bool = Engine.max_fps == fps_lab
	_check("settings: frame rate limit shows the Lab's limit until picked (240 = '240', 0 = 'no limit'), 'no limit' = 0, 60 = 60, Defaults gives the Lab's back",
		fps_def.choices[fps_shown] == ("no limit" if fps_lab == 0 else str(fps_lab)) and no_limit and sixty and fps_back, [fps_lab, fps_shown, no_limit, sixty, fps_back])
	# Every file in resources/settings is in the list, and works on some knob.
	var files_n := 0
	for fn: String in DirAccess.get_files_at("res://resources/settings"):
		if fn.ends_with(".tres"):
			files_n += 1
	var works_ok: bool = SD.LIST.all(func(d) -> bool: return not d.targets.is_empty())
	# The overall volume works on its Lab twin (Sound > master_volume): the whole mix.
	st.set_value("volume", 0.25)
	var vol_db: float = AudioServer.get_bus_volume_db(0)
	lab.set_value("Sound", "master_volume", 0.5)
	var vol_db2: float = AudioServer.get_bus_volume_db(0)
	lab.set_value("Sound", "master_volume", null)
	st.reset()
	_check("settings: the overall volume sets the whole mix on top of its Lab twin (Sound > master_volume)",
		absf(vol_db - linear_to_db(0.25)) < 0.05 and absf(vol_db2 - linear_to_db(0.125)) < 0.05, [vol_db, vol_db2])
	_check("settings: every one from its file: named, explained, a menu row that shows its value, a Lab twin per knob; set, its knobs get the Lab's value with it on top (the Lab keeps its own, no tweak); Defaults puts them back (%d settings)" % SD.LIST.size(),
		sbad.is_empty() and no_tweak and SD.LIST.size() == files_n and works_ok, [sbad, no_tweak, SD.LIST.size(), files_n, works_ok])
	# Defaults a new player gets: sound on at volume 0.5 (half); fullscreen in the exported game only
	# (dev runs from the editor stay windowed).
	var sfx_d = root.get_node("Sfx")
	var defaults_ok: bool = bool(sfx_d.get_script().get_property_default_value("enabled")) and st.default_of("sound") == true \
		and is_equal_approx(float(st.default_of("volume")), 0.5) and st.default_of("fullscreen") == OS.has_feature("template")
	_check("settings defaults: sound on, volume 50%, fullscreen only in the exported game", defaults_ok,
		[sfx_d.get_script().get_property_default_value("enabled"), st.default_of("sound"), st.default_of("volume"), st.default_of("fullscreen")])
	# Main menu: the game opens on it; only VERTIGO (PLAY, focused: Enter plays it), online
	# Join/Host greyed out until built, Settings, Quit: nothing else. Esc does nothing there; its Settings button opens just the settings page, Back returns.
	var game_scene := current_scene
	var mode_was: int = _flow().mode
	var menu = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	menu.dry_run = true
	await _frames(2)
	var reader = load("res://scripts/game/background_reader.gd")
	var preloads: bool = reader._kept.has(_flow().GAME) or reader.is_reading(_flow().GAME)   # game scene loads behind the menu
	var opens_on_menu: bool = ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/ui/main_menu.tscn" \
		and ProjectSettings.get_setting("application/config/name") == "EXPERILAB"
	var buttons: Array = menu.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text)
	var only_vertigo: bool = buttons == ["PLAY", "Join game", "Host game", "Settings", "Quit"] and pause.in_menu() \
		and menu.play_button.has_focus() and menu.join_button.disabled == (root.get_node("Net").host_address == "") and not menu.host_button.disabled
	# The layout is the scene; each button's line is its `says` (PLAY is focused: its line shows); the build stamp.
	var from_scene: bool = menu.blurb.text.begins_with("VERTIGO") and menu.get_node("%Stamp").text != "" and menu.get_node_or_null("Center/Buttons/OnlineRow/Join") == menu.join_button
	lab.set_value("Lab", "play_mode", 12)   # a fight picked in the Lab before
	menu.play_button.pressed.emit()
	var picked: bool = lab.effective_play_mode() == 7
	pause._unhandled_input(esc)
	var esc_ignored: bool = not pause.is_open
	menu._open_settings()
	var menu_settings: bool = pause.is_open and pause.settings.visible
	pause._unhandled_input(esc)   # Esc on that page = Back = straight to the menu
	var menu_back: bool = not pause.is_open and not paused
	current_scene = game_scene
	menu.queue_free()
	lab.set_value("Lab", "play_mode", null)
	_flow().mode = mode_was
	_check("main menu: opens first, only PLAY (VERTIGO, focused, wins over a Lab pick) + Join (greyed out without a host address) / Host + Settings + Quit, esc ignored, settings + back, game scene preloads",
		opens_on_menu and only_vertigo and picked and esc_ignored and menu_settings and menu_back and preloads and from_scene,
		[opens_on_menu, from_scene, buttons, picked, esc_ignored, menu_settings, menu_back, preloads])
	# F9 note: freezes the game, enter saves the line, esc skips; the pause menu shows the build.
	var tel = root.get_node("Telemetry")
	tel.open_note()
	var froze: bool = paused and tel.note_open()
	var wrote := []
	tel._note.written.connect(func(text: String) -> void: wrote.append(text))
	tel._note.submit("  grab came out of nowhere ")
	var saved: bool = wrote == ["grab came out of nowhere"] and not paused and not tel.note_open()
	tel.open_note()
	root.push_input(esc)
	var skipped: bool = not tel.note_open() and not paused and not pause.is_open and wrote.size() == 1
	var build: String = load("res://scripts/game/build_info.gd").label()
	_check("F9 note: freezes, enter saves, esc skips; build id shown", froze and saved and skipped and build.begins_with("dev build"), [froze, saved, skipped, build])
	var ml = lab.panel._modes
	var items := []
	for i in ml.item_count:
		items.append("%s=%d" % [ml.get_item_text(i), ml.get_item_id(i)])
	var offered := Modes.LIST.map(func(m: ModeInfo) -> String: return "%s=%d" % [m.lab_label, m.id])   # (that every mode file is in the list, and that ids never move: _modes_checks)
	_check("play menu: the fights, the hub and the test places, saved ids kept",
		items == offered and items.size() > 20 and items[0].ends_with("=%d" % Modes.VERTIGO) and Modes.LIST.all(func(m: ModeInfo) -> bool: return m.lab_label != ""), items)


## Lab tabs by what you change (user 2026-12-13, "not categorized correctly"): the tabs in their
## order, a group shown in another tab (your health, the mouse, the Lab's own panel, the knobs on
## every enemy), every knob shown exactly once, Reset tab touches only what that tab shows, and
## a search result names its tab first.
func _lab_tabs_checks(lab: Node) -> void:
	lab.panel.make_tabs(true)   # (built now: the tabs may be from before this scene's sections came in)
	var tabs: Array = []
	for i in lab.panel.tabs.get_tab_count():
		tabs.append(lab.panel.tabs.get_tab_title(i))
	var names: Array = LabLayout.tab_names()
	var listed: Array = tabs.filter(func(t: String) -> bool: return names.has(t))
	# No tab outside the list: a new system's section that names none would quietly get one of its own.
	var stray: Array = tabs.filter(func(t: String) -> bool: return not names.has(t) and t != "Boss")
	var in_order: bool = listed == names.filter(func(t: String) -> bool: return tabs.has(t)) and names.size() == 11 \
		and tabs.slice(0, 4) == ["Movement", "Weapons", "Hits & kills", "Enemies"]
	# What the layout names is really there (a renamed section or group would leave a hole in it).
	var entry_props := func(e: String) -> Array: return lab.find_section(LabLayout.section_of(e)).settings_at(e)
	for e: String in LabLayout.places():
		var sec: String = e.get_slice("/", 0)
		if lab.has_section(sec) and entry_props.call(e).is_empty():
			stray.append("nothing in " + e)
	var placed: bool = lab.panel.tab_entries["Testing"].has("Lab/Lab panel") and lab.panel.tab_entries["Camera & controls"].has("Player/Mouse") \
		and lab.panel.tab_entries["Health & style"][0] == "Player/Health" and lab.panel.tab_entries["Enemies"][0] == "Lab/All enemies" \
		and lab.path_of("FX", "Soft bullets").begins_with("Weapons  ›  All guns: bullets") and lab.path_of("Pistol shots", "Bullet") == "Weapons  ›  Pistol  ›  Bullet" and lab.path_of("Fight UI", "Small bars") == "Enemies  ›  Health bars  ›  Normal enemies" \
		and entry_props.call("Lab/Numbers on screen").has("show_stats") and entry_props.call("FX/Shell casings") == ["casings_enabled", "max_casings", "casing_time"] and not entry_props.call("Player").has("max_health") \
		and not entry_props.call("Lab").has("enemy_damage")
	var seen := {}
	var twice: Array = []
	for t: String in lab.panel.tab_entries:
		for e: String in lab.panel.tab_entries[t]:
			var sec := LabLayout.section_of(e)
			for p: String in entry_props.call(e):
				var k := "%s/%s" % [sec, p]
				if seen.has(k):
					twice.append(k)
				seen[k] = true
	var lost: Array = []
	for sec: String in lab.section_titles():
		for info: Dictionary in lab.find_section(sec).props:
			if not (info["usage"] & PROPERTY_USAGE_GROUP) and not seen.has("%s/%s" % [sec, info["name"]]):
				lost.append("%s/%s" % [sec, info["name"]])
	# Reset tab on Controls puts the mouse back but leaves running (same section, Movement tab).
	lab.set_value("Player", "mouse_sensitivity", 0.004)
	lab.set_value("Player", "run_speed", 12.0)
	lab.panel.tabs.current_tab = tabs.find("Camera & controls")
	(lab.panel.get_node("%ResetTab") as Button).pressed.emit()
	var reset_ok: bool = not (lab._overrides.get("Player", {}) as Dictionary).has("mouse_sensitivity") \
		and (lab._overrides.get("Player", {}) as Dictionary).has("run_speed")
	lab.set_value("Player", "run_speed", null)
	lab.panel.search_for("fold by default")
	await _frames(1)
	var heads: Array = lab.panel.search._list.get_children().filter(func(c: Node) -> bool: return c is Label).map(func(c: Label) -> String: return c.text)
	lab.panel.search_for("")
	var search_ok: bool = heads.has("TESTING  ›  THIS LAB PANEL  ›  LAB PANEL")
	_check("lab tabs: in order, moved groups where they act, every knob shown once, Reset tab only its own, search names the tab",
		in_order and stray.is_empty() and placed and twice.is_empty() and lost.is_empty() and seen.size() > 500 and reset_ok and search_ok,
		[tabs, stray, placed, twice.slice(0, 4), lost.slice(0, 4), seen.size(), reset_ok, heads])
	# Things declare their own section and tab (LabKnobs): every one in the group is in the
	# section it names, in the tab it names; a jump pad dropped into this level (it has none)
	# shows up in "Jump pads" on the World tab once the Lab binds again, with no Lab edit.
	var misplaced: Array = []
	for n: Node in get_nodes_in_group(LabKnobs.GROUP):
		var w: Array = LabKnobs.of(n)
		for more: Array in n.lab_sections() if n.has_method("lab_sections") else []:
			if lab.has_section(more[0]) and more[2] != "" and lab.tab_of(more[0]) != more[2]:
				misplaced.append("%s, brought by %s" % [more[0], n.name])
		if w[0] == "":
			continue
		if not lab.has_section(w[0]) or not (lab.find_section(w[0]).objects as Array).has(n) or (w[1] != "" and lab.tab_of(w[0]) != w[1]):
			misplaced.append("%s (%s)" % [n.name, w[0]])
	var had_pads: bool = lab.has_section("Jump pads")
	var pad: Node = load("res://scripts/levels/zones/jump_pad.gd").new()
	current_scene.add_child(pad)
	lab._bind_scene()
	var pad_in: bool = lab.has_section("Jump pads") and (lab.find_section("Jump pads").objects as Array).has(pad) and lab.tab_of("Jump pads") == "World"
	pad.free()
	lab._bind_scene()
	_check("lab: every thing names its own section and tab (LabKnobs) and sits there; a new jump pad shows up by itself",
		misplaced.is_empty() and not had_pads and pad_in and not lab.has_section("Jump pads"), [misplaced.slice(0, 4), had_pads, pad_in])


## The Lab panel stays on the screen: every tab (all groups open) and the presets, nothing
## past the right edge (long fight names in the PLAY list used to push the panel off it).
func _lab_fits_checks() -> void:
	var lab = root.get_node("Lab")
	lab.open()
	var was_folded: bool = lab.is_folded(lab.panel.PRESETS_FOLD[0], lab.panel.PRESETS_FOLD[1])
	lab.set_folded(lab.panel.PRESETS_FOLD[0], lab.panel.PRESETS_FOLD[1], false)
	var vp := root.get_visible_rect().size
	var panel: Control = lab.panel._window.get_child(0)
	var set_width := -panel.offset_left   # (the width set in scenes/ui/lab_panel.tscn)
	var off: Array[String] = []
	var widest := 0.0
	var tallest := 0.0   # (the tallest one-line setting, and the fewest of them a tab shows at once on a screen 648 high: the real one, this run's may be taller)
	var fewest := 1000.0
	for b: Node in lab.panel._tab_buttons.get_children():
		(b as Button).pressed.emit()
		await _frames(1)
		for fold: LabFold in lab.panel.folds.values():
			fold.show_folded(false)   # (shown only: your folds stay as they were)
		await _frames(2)
		widest = maxf(widest, panel.size.x)
		for key: String in lab.panel.rows:
			var row: Control = lab.panel.rows[key]
			if row.is_visible_in_tree():
				tallest = maxf(tallest, row.size.y)
		fewest = minf(fewest, ((lab.panel.tabs.get_current_tab_control() as Control).size.y - (vp.y - 648.0)) / maxf(tallest + 1.0, 1.0))
		if panel.size.x > set_width + 0.5 and off.size() < 4:
			off.append("%s widens the panel to %d" % [(b as Button).text, panel.size.x])
		for c: Node in panel.find_children("*", "Control", true, false):
			var ctl := c as Control
			if ctl.is_visible_in_tree() and ctl.get_global_rect().end.x > vp.x + 0.5 and off.size() < 4:
				off.append("%s: %s %s" % [(b as Button).text, ctl.get_class(), ctl.get_global_rect()])
	var presets_shown: bool = lab.panel._presets_box.is_visible_in_tree()
	lab.set_folded(lab.panel.PRESETS_FOLD[0], lab.panel.PRESETS_FOLD[1], was_folded)
	lab.close()
	_check("Lab panel: every tab and the presets fit on the screen, at its set width", off.is_empty() and presets_shown and widest <= set_width + 0.5 and lab.panel._tab_buttons.get_child_count() > 10, [off, presets_shown, widest])
	_check("Lab panel: small rows, at least 24 settings show at once (presets open too)", tallest > 0.0 and tallest <= 16.0 and fewest >= 24.0, [tallest, fewest])


## A setting that only works with a switch set (its object's lab_needs()) shows in its place only
## then: the sword's snap-only knobs hide with Swing Style lines and come back with snap (the lines
## ones hide then), a small title with nothing left under it hides too, and every name in any
## lab_needs() is a real setting of that section (a typo would leave a knob always shown).
func _lab_needs_checks() -> void:
	var lab = root.get_node("Lab")
	lab.open()
	lab.panel.make_tabs(true)
	await _frames(1)
	var bad: Array[String] = []
	for section: String in lab.section_titles():
		var needs: Dictionary = lab.find_section(section).needs()
		for prop: String in needs:
			if lab.setting_info(section, prop).is_empty():
				bad.append("%s/%s" % [section, prop])
			for sw: String in needs[prop]:
				if lab.setting_info(section, sw).is_empty():
					bad.append("%s/%s needs %s" % [section, prop, sw])
	var shown := func(prop: String) -> bool: return (lab.panel.rows["Sword/" + prop] as Control).visible
	lab.set_value("Sword", "swing_style", 2)
	await _frames(1)
	var in_lines := [shown.call("cut_time"), shown.call("whip"), shown.call("tip_lead"), shown.call("swing_style")]
	lab.set_value("Sword", "swing_style", 1)
	await _frames(1)
	var in_snap := [shown.call("cut_time"), shown.call("whip"), shown.call("tip_lead"), shown.call("swing_style")]
	lab.set_value("Sword", "swing_style", null)
	lab.set_value("Sword", "guard_enabled", false)
	await _frames(1)
	var titles_gone := 0
	for heading in lab.panel._headings:
		if heading.section == "Sword" and not heading.shown.visible:
			titles_gone += 1
	var guard_gone: bool = not shown.call("guard_meter") and shown.call("guard_enabled")
	lab.set_value("Sword", "guard_enabled", null)
	await _frames(1)
	var guard_back: bool = shown.call("guard_meter")
	lab.close()
	_check("Lab: a setting shows only when its switch lets it work (Swing Style lines hides Blade Lag and Tip Lead, snap hides Cut Time; Guard off hides the guard's numbers and their emptied title); every lab_needs() name is real",
		bad.is_empty() and in_lines == [true, false, false, true] and in_snap == [false, true, true, true] and guard_gone and guard_back and titles_gone >= 1 and lab.needs_text("Sword", "coil") == "Swing Style snap, Quick Cut off",
		[bad.slice(0, 4), in_lines, in_snap, guard_gone, guard_back, titles_gone, lab.needs_text("Sword", "coil")])


## The pause menu and the Lab panel are scenes (scenes/ui/pause_menu.tscn, lab_panel.tscn) wearing
## the theme files (resources/ui/): the menus in the game are those scenes, every button in them
## does something (a button added in the editor but never wired fails here), and the slots match
## the game's (loadout slots, wheel slots, the PLAY list).
func _menu_scene_checks() -> void:
	var pm = root.get_node("Pause")
	var lab = root.get_node("Lab")
	var US = load("res://scripts/ui/ui_style.gd")
	var lab_ui: Control = lab.panel
	var bad: Array = []
	for pair: Array in [[pm._root, "pause"], [lab_ui, "lab"]]:
		for b: Node in (pair[0] as Node).find_children("*", "BaseButton", true, true):   # (the scene's own; pickers are read, not pressed)
			if not (b is OptionButton) and (b as BaseButton).pressed.get_connections().is_empty():
				bad.append("%s %s" % [pair[1], (pair[0] as Node).get_path_to(b)])
	var from_files: bool = pm._root.scene_file_path == "res://scenes/ui/pause_menu.tscn" \
		and lab_ui != null and lab_ui.scene_file_path == "res://scenes/ui/lab_panel.tscn" \
		and pm._root.theme.resource_path == "res://resources/ui/theme.tres" \
		and lab.panel._window.theme.resource_path == "res://resources/ui/compact_theme.tres" \
		and (pm._dim.material as ShaderMaterial).shader.resource_path == "res://assets/shaders/backdrop_blur.gdshader"
	var slots_ok: bool = pm.loadout.slots.size() == load("res://scripts/weapons/loadout.gd").MAX_SLOTS and pm.loadout.wheel.size() == root.get_node("Pad").SLOTS \
		and pm._tab_buttons.size() == pm.PAGES.size() and lab.panel._modes.item_count == LabSection.choices(lab.setting_info("Lab", "play_mode")).size()
	_check("menus are scenes: the pause menu and the Lab panel come from their scenes and theme files, every button does something, the slots match the game's",
		from_files and slots_ok and bad.is_empty(), [from_files, slots_ok, bad.slice(0, 5)])


## Every piece of the HUD and of the fight's screen, and the screens that have settings, say in the editor what they are and where in the Lab
## their settings are: exactly the places those settings are shown in (move one in lab_layout.gd and its text has to follow).
func _screen_text_checks() -> void:
	var lab = root.get_node("Lab")
	var places := func(o: Object) -> Dictionary:   # where the settings of `o` are shown
		var out := {}
		var mine: Array = lab.find_section(o.lab_section).settings_of(o)
		var group := ""
		for info: Dictionary in lab.find_section(o.lab_section).props:
			if LabSection.is_heading(info):
				group = info["name"]
			elif mine.has(info["name"]):
				var entry := "%s/%s" % [o.lab_section, group]
				out[" > ".join(lab.place_of(entry if LabLayout.is_group(entry) else o.lab_section))] = true
		return out
	var hud = get_first_node_in_group("hud")
	var fight = get_first_node_in_group("fight_ui")
	var rows := [[hud, hud], [fight, fight], [fight.get_node("SmallBars"), fight.get_node("SmallBars")], [fight.get_parent().get_node("Countdown"), fight.get_parent().get_node("Countdown")],
		[fight.get_parent().get_node("StyleMeter"), fight.get_parent().get_node("StyleMeter")], [root.get_node("Talk")._root, root.get_node("Talk")], [root.get_node("Transition")._rect.owner, root.get_node("Transition")]]
	for piece: Node in hud.get_children():
		rows.append([piece, piece])
	var wrong := []
	var named := 0
	for row: Array in rows:
		var text: String = row[0].editor_description
		var said := {}
		for line: String in text.split("\n"):
			if line.begins_with("In the Lab (F1): "):
				for place: String in line.trim_prefix("In the Lab (F1): ").split("; "):
					said[place] = true
		var there: Dictionary = places.call(row[1])
		if row[0] == fight:   # (it speaks for its bars too)
			there.merge(places.call(fight.get_node("SmallBars")))
		if row[0] == hud.flashes:   # (the white one's settings are the parry's: FightFeel)
			there.merge(places.call(hud.parry_ring))
		named += said.size()
		if text.split("\n")[0].length() < 12 or not (said.has_all(there.keys()) and there.has_all(said.keys())):
			wrong.append([row[0].name, said.keys(), there.keys()])
	_check("the HUD's and the screens' scenes: every piece says what it is and exactly where in the Lab its settings are", wrong.is_empty() and rows.size() >= 24 and named >= 20, [rows.size(), named, wrong])


## The Lab's open PLAY list: a capped height with the rest reached by scrolling (down to the last
## place), in the Lab's own text size, and it opens on the place you're in, also when a door
## or the menu picked that one and not the list.
func _play_list_checks() -> void:
	var lab = root.get_node("Lab")
	var was: Variant = (lab._overrides.get("Lab", {}) as Dictionary).get("play_mode")
	var was_scene: int = _flow().mode
	_flow().mode = -1   # (picks here only change the list, no restart)
	var list: OptionButton = lab.panel._modes
	var pop := list.get_popup()
	var scroll := pop.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	var bar := scroll.get_v_scroll_bar()
	var capped: bool = pop.max_size == lab.panel.OPEN_LIST_SIZE and lab.panel.OPEN_LIST_SIZE.y <= root.get_visible_rect().size.y * 0.5
	pop.max_size.y = 120   # (too low for them all: it has to scroll)
	var got: Array = []
	var ok := true
	for i: int in [list.item_count - 1, 0, list.item_count / 2]:   # (the last one first: a first opening once stayed at the top)
		lab.choose_mode(list.get_item_id(i))   # (as a door does)
		lab.open()
		await _frames(1)
		list.show_popup()
		await _frames(3)
		var row := (bar.max_value - bar.min_value) / list.item_count   # (4 px of it is the gap between rows)
		var seen: bool = row * i >= scroll.scroll_vertical - 4.0 and row * (i + 1) <= scroll.scroll_vertical + bar.page + 4.0
		ok = ok and list.selected == i and seen and pop.size.y <= 120 and bar.max_value > bar.page \
			and pop.position.y + pop.size.y <= root.get_visible_rect().size.y
		got.append([i, list.selected, scroll.scroll_vertical, bar.page, bar.max_value, pop.position.y, pop.size])
		pop.hide()
		lab.close()
	var same_text: bool = pop.get_theme_font_size("font_size") == list.get_theme_font_size("font_size")
	pop.max_size = lab.panel.OPEN_LIST_SIZE
	lab.set_value("Lab", "play_mode", was)
	_flow().mode = was_scene
	_check("play list: at most %d high, scrolls to the last place, opens on the place you're in (a door's pick too)" % lab.panel.OPEN_LIST_SIZE.y,
		ok and capped and same_text, [got, capped, same_text])


func _look_checks() -> void:
	await _lab_fits_checks()
	await _play_list_checks()
	await _lab_needs_checks()
	var SL = load("res://scripts/game/startup_log.gd")
	SL.step("test")
	_check("startup log: off in scripted runs (--lab-defaults): nothing written into lab/startup", not SL._on and SL._path == "", [SL._on, SL._path])   # (the folder itself is there once you have played)
	_menu_scene_checks()
	_screen_text_checks()
	var look = root.get_node("Look")
	await _frames(2)
	_check("look: off by default", not look.outline_active() and look.toon_count() == 0)
	var lab = root.get_node("Lab")
	_check("look: Lab tab", lab.has_section("Look"))
	look.outline = true
	look.toon = true
	await _frames(2)
	_check("look: outline pass on the camera", look.outline_active() and look._quad.get_parent() == root.get_viewport().get_camera_3d())
	_check("look: toon shading on lit materials", look.toon_count() > 5, look.toon_count())
	look.outline = false
	look.toon = false
	_check("look: switches back off, materials restored", not look.outline_active() and look.toon_count() == 0)
	_check("look: no fog outside VERTIGO (it left with VERTIGO; this place's own environment has no haze)", look.fog_env() == null \
		and not root.find_children("*", "WorldEnvironment", true, false)[0].environment.fog_enabled, [look.fog_env(), current_scene.name, get_first_node_in_group("run").mode if get_first_node_in_group("run") else -1, root.find_children("*", "WorldEnvironment", true, false).map(func(w: Node) -> String: return str(w.get_path()) + ":" + str(w.environment.fog_enabled))])
	await _speed_lines_checks()


## Speed lines: build from speed_lines_from to speed_lines_full (falls count), a dash bursts
## them, Lab switch; with the sword out they take the blade's colour (orange = double
## damage, gold = top), with a gun they stay white.
func _speed_lines_checks() -> void:
	get_first_node_in_group("run").enabled = false   # sandbox: no 3-2-1 holding the weapon swaps below
	var lab = root.get_node("Lab")
	var lines = get_first_node_in_group("hud").speed_lines
	var player = get_first_node_in_group("player")
	var gun = player.gun
	var sw = player.sword
	var amt := func(v: Vector3) -> float:
		player.velocity = v
		player.dash.flash = 0.0
		return lines.speed_amount()
	var still: float = amt.call(Vector3.ZERO)
	var run: float = amt.call(Vector3(9.5, 0, 0))
	var dash: float = amt.call(Vector3(0, 0, -26))
	var top: float = amt.call(Vector3(40, 0, 0))
	var fall: float = amt.call(Vector3(0, -30, 0))
	_check("speed lines: none standing or running, some at dash speed, full at top speed, falls count",
		still == 0.0 and run == 0.0 and dash > 0.4 and dash < 0.85 and is_equal_approx(top, 1.0) and fall > dash,
		[still, run, dash, top, fall])
	player.velocity = Vector3.ZERO
	player.dash.flash = 1.0
	var burst: float = lines.speed_amount()
	lab.set_value("HUD", "speed_lines", false)
	var off: float = amt.call(Vector3(40, 0, 0))
	lab.set_value("HUD", "speed_lines", null)
	_check("speed lines: a dash bursts them; Lab switch off = none (described)", is_equal_approx(burst, 1.0) and off == 0.0 \
		and lab.knob_doc("HUD", "speed_lines") != "" and lab.knob_doc("HUD", "speed_lines_sword_colors") != "", [burst, off])
	# Their own numbers: a dash's burst, how many, how thick and long, and where round the screen.
	lab.set_value("HUD", "speed_lines_dash", 0.0)
	player.velocity = Vector3.ZERO
	player.dash.flash = 1.0
	var no_burst: float = lines.speed_amount()
	player.dash.flash = 0.0
	for k: Array in [["speed_lines_dash", null], ["speed_lines_count", 72], ["speed_lines_thickness", 2.0], ["speed_lines_length", 2.0], ["speed_lines_clear_center", 0.8], ["speed_lines_top_bottom", 0.0]]:
		lab.set_value("HUD", k[0], k[1])
	player.velocity = Vector3(40, 0, 0)
	lines._streaks.clear()
	lines._intensity = 1.0
	lines._update_streaks(0.0)
	var made: Array = lines._streaks.duplicate()
	var sides: bool = made.all(func(s: Dictionary) -> bool: return absf(sin(float(s["ang"]))) <= 0.501)
	var thick: bool = made.all(func(s: Dictionary) -> bool: return float(s["w"]) >= 2.99 and float(s["w"]) <= 8.01)
	var long: bool = made.all(func(s: Dictionary) -> bool: return float(s["long"]) >= lines.size.length() * 0.149 and float(s["long"]) <= lines.size.length() * 0.451)
	var apart: bool = made.all(func(s: Dictionary) -> bool: return (lines.streak_ends(s)[0] / lines.size * 2.0).length() >= 0.799)
	for k: String in ["speed_lines_count", "speed_lines_thickness", "speed_lines_length", "speed_lines_clear_center", "speed_lines_top_bottom"]:
		lab.set_value("HUD", k, null)
	lines._streaks.clear()
	lines._update_streaks(0.0)
	var round_now: bool = lines._streaks.size() == 36 and lines._streaks.any(func(s: Dictionary) -> bool: return absf(sin(float(s["ang"]))) > 0.6)
	player.velocity = Vector3.ZERO
	_check("speed lines: their own Lab numbers: Dash Burst 0 = a dash adds none; Count 72 = 72 at full speed; Thickness and Length x2; Clear Center 0.8 = none inside it; Top And Bottom 0 = only the sides; back to all round, 36",
		no_burst == 0.0 and made.size() == 72 and sides and thick and long and apart and round_now and lab.knob_doc("HUD", "speed_lines_pointed") != "",
		[no_burst, made.size(), sides, thick, long, apart, round_now])
	_speed_lines_way_checks(lines, lab, player)
	var was: int = gun.player.arsenal.weapon
	gun.player.arsenal.switch_to(0)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 6)
	sw._peak = 0.0
	player.velocity = Vector3(player.run_speed, 0, 0)
	var gun_col: Color = lines.lines_color_now()
	player.velocity = Vector3(60, 0, 0)
	var gun_gold: Color = lines.lines_color_now()
	gun.player.arsenal.switch_to(3)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 6)
	var cols := {}
	var same := true   # the number and its bar wear the lines' colour
	var one_way := true   # each step up in speed is nearer to gold than the one before, never redder than the straight way there
	var last := -0.001
	for s: float in [9.5, 14.0, 18.0, 25.0, 32.0, 40.0, 50.0, 60.0]:
		sw._peak = 0.0
		player.velocity = Vector3(s, 0, 0)
		cols[s] = lines.lines_color_now()
		var ro: Dictionary = sw.readout(null, get_first_node_in_group("hud"))
		same = same and (ro.big_color as Color).is_equal_approx(cols[s]) and (ro.bar_color as Color).is_equal_approx(Color(cols[s], 0.9))
		var way: float = inverse_lerp(1.0, sw.st.top_color.b, (cols[s] as Color).b)
		one_way = one_way and way > last and (cols[s] as Color).is_equal_approx(Color.WHITE.lerp(sw.st.top_color, way))
		last = way
	lab.set_value("HUD", "speed_lines_sword_colors", false)
	var plain: Color = lines.lines_color_now()
	lab.set_value("HUD", "speed_lines_sword_colors", null)
	lab.set_value("HUD", "speed_lines_color", Color(0.2, 0.9, 0.4, 0.5))
	lab.set_value("HUD", "speed_lines_sword_colors", false)
	var tinted: Color = lines.lines_color_now()
	lab.set_value("HUD", "speed_lines_sword_colors", null)
	lab.set_value("HUD", "speed_lines_color", null)
	_check("speed lines: their colour is a Lab setting, in the Feel tab", tinted.is_equal_approx(Color(0.2, 0.9, 0.4, 0.5))
		and lab.place_of("HUD/Speed lines")[0] == "Movement" and lines.speed_lines_color == Color.WHITE, tinted)
	player.velocity = Vector3.ZERO
	sw._peak = 0.0
	gun.player.arsenal.switch_to(was)
	await _frames(int(gun.player.arsenal.swap_time * 60.0) + 6)
	_check("speed lines: white running, then straight to gold at x3 damage, with a gun and with the sword, no red between; the number and its bar the same (switch: white)",
		gun_col == Color.WHITE and gun_gold.is_equal_approx(player.momentum.GOLD) and cols[9.5] == Color.WHITE and one_way and same \
		and cols[60.0].is_equal_approx(sw.st.top_color) and plain == Color.WHITE, [gun_col, cols, plain, one_way, same])


## Which way the speed lines stream: out of the point you're heading to, whichever way you look.
func _speed_lines_way_checks(lines: Control, lab: Node, player: Node) -> void:
	var view: Basis = player.camera.global_basis.orthonormalized()
	var made := func(seen: Vector3) -> Array:   # seen = your way as you see it: x right, y up, z back
		player.velocity = view * seen * 40.0
		lines._way = player.velocity
		lines._streaks.clear()
		lines._intensity = 1.0
		lines._update_streaks(0.0)
		return lines._streaks.duplicate()
	# How a streak's inner end really moves over its life, as drawn.
	var moves := func(s: Dictionary) -> Vector2:
		var late := s.duplicate()
		late["life"] = 0.0
		var a: PackedVector2Array = lines.streak_ends(s)
		var b: PackedVector2Array = lines.streak_ends(late)
		return ((b[0] + b[1]) - (a[0] + a[1])).normalized() if float(s["across"]) > 0.01 else (b[0] - a[0]).normalized()
	var out_of := func(s: Dictionary) -> float: return (moves.call(s) as Vector2).dot(Vector2.from_angle(s["ang"]))
	var ahead: Array = made.call(Vector3.FORWARD)
	var back: Array = made.call(Vector3.BACK)
	var right: Array = made.call(Vector3.RIGHT)
	var left: Array = made.call(Vector3.LEFT)
	var fall: Array = made.call(Vector3.DOWN)
	var rise: Array = made.call(Vector3.UP)
	_check("speed lines: forward they rush out of the middle, backward into it",
		ahead.size() == 36 and ahead.all(func(s: Dictionary) -> bool: return out_of.call(s) > 0.99)
		and back.size() == 36 and back.all(func(s: Dictionary) -> bool: return out_of.call(s) < -0.99), [ahead.size(), back.size()])
	_check("speed lines: sideways they run flat the other way, falling they shoot up, rising down",
		right.size() == 36 and right.all(func(s: Dictionary) -> bool: return (moves.call(s) as Vector2).x < -0.99)
		and left.all(func(s: Dictionary) -> bool: return (moves.call(s) as Vector2).x > 0.99)
		and fall.all(func(s: Dictionary) -> bool: return (moves.call(s) as Vector2).y < -0.99)
		and rise.all(func(s: Dictionary) -> bool: return (moves.call(s) as Vector2).y > 0.99))
	# Ahead and to the right: they all come from one point, the one on screen you're heading to.
	var slant: Array = made.call(Vector3(0.5, 0.0, -1.0).normalized())
	var cam: Camera3D = player.camera
	var aim: Vector2 = cam.unproject_position(cam.global_position + player.velocity) * lines.size / lines.get_viewport_rect().size - lines.size * 0.5
	var off_aim := 0.0
	for s: Dictionary in slant:
		off_aim = maxf(off_aim, absf((s["mid"] as Vector2 - aim).normalized().cross(s["go"])))
	_check("speed lines: ahead and to the right they come out of the point you're heading to",
		aim.x > 50.0 and absf(aim.y) < 5.0 and slant.size() == 36 and off_aim < 0.05
		and slant.all(func(s: Dictionary) -> bool: return (s["mid"] as Vector2 - aim).dot(s["go"]) > 0.0), [aim, off_aim])
	# None ever comes into the empty middle, whichever way you go and however long they are, all through their lives;
	# and longer = the same inner end, the outer one further out.
	var closest := {}
	var grows := true
	for free: float in [0.3, 0.55, 0.9]:
		lab.set_value("HUD", "speed_lines_clear_center", free)
		lab.set_value("HUD", "speed_lines_slide", 3.0)
		closest[free] = 9.0
		for seen: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.RIGHT, Vector3.LEFT, Vector3.DOWN, Vector3.UP, Vector3(1, 0, -1).normalized(), Vector3(-1, 1, 1).normalized()]:
			var short: Array = []
			for long: float in [0.5, 3.0]:
				lab.set_value("HUD", "speed_lines_length", long)
				seed(11)
				var some: Array = made.call(seen)
				for s: Dictionary in some:
					for i in 11:
						s["life"] = s["max"] * i / 10.0
						var ends: PackedVector2Array = lines.streak_ends(s)
						closest[free] = minf(closest[free], Geometry2D.get_closest_point_to_segment(Vector2.ZERO, ends[0] / lines.size * 2.0, ends[1] / lines.size * 2.0).length())
				if short.is_empty():
					short = some
				elif seen.x == 0.0 and seen.y == 0.0:
					for i in some.size():
						var a: PackedVector2Array = lines.streak_ends(short[i])
						var b: PackedVector2Array = lines.streak_ends(some[i])
						grows = grows and a[0].distance_to(b[0]) < 0.1 and b[1].length() > a[1].length() + 50.0
	# A lot of drift doesn't carry them off the screen before they're gone.
	lab.set_value("HUD", "speed_lines_clear_center", null)
	lab.set_value("HUD", "speed_lines_slide", 5.0)
	var seen_all := true
	for seen: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
		var some: Array = made.call(seen)
		seen_all = seen_all and some.size() == 36
		for s: Dictionary in some:
			for i in 11:
				s["life"] = s["max"] * i / 10.0
				var inner: Vector2 = (lines.streak_ends(s)[0] / lines.size * 2.0).abs()
				seen_all = seen_all and maxf(inner.x, inner.y) < 1.0
	_check("speed lines: with the most drift they still stay on the screen all their life, ahead and back", seen_all)
	for k: String in ["speed_lines_clear_center", "speed_lines_slide", "speed_lines_length"]:
		lab.set_value("HUD", k, null)
	_check("speed lines: none ever comes into the empty middle, any way you go, short or long (Clear Center, described)", closest.keys().all(func(f: float) -> bool: return closest[f] >= f - 0.005)
		and closest[0.3] < 0.4 and lab.knob_doc("HUD", "speed_lines_clear_center") != "", closest)
	_check("speed lines: longer = the end near the middle stays, the outer one goes further out", grows)
	# Going sideways they fill the strips along the top and bottom too, falling the ones at your sides (they were empty there).
	var strips := {}
	for free: float in [0.3, 0.55]:
		lab.set_value("HUD", "speed_lines_clear_center", free)
		for seen: Vector3 in [Vector3.RIGHT, Vector3.DOWN]:
			var got := [0, 0, 0, 0]   # (one side's inner and outer half of the last 30%, then the other side's)
			for n in 40:
				for s: Dictionary in made.call(seen):
					var at: Vector2 = lines.streak_ends(s)[0] / lines.size * 2.0
					var out: float = at.y if seen == Vector3.RIGHT else at.x
					if absf(out) >= 0.7 and absf(out) < 1.0:
						got[(0 if out < 0.0 else 2) + (0 if absf(out) < 0.85 else 1)] += 1
			strips[[free, seen]] = got
	lab.set_value("HUD", "speed_lines_clear_center", null)
	_check("speed lines: sideways they reach the top and bottom edges too, falling the left and right ones",
		strips.size() == 4 and strips.values().all(func(g: Array) -> bool: return g.min() >= 5), strips)
	# A sudden turn: the way follows, gliding.
	made.call(Vector3.RIGHT)
	player.velocity = view * Vector3.LEFT * 40.0
	lines._update_streaks(1.0 / 60.0)
	var first: float = lines._way_on_screen().x
	for i in 15:
		lines._update_streaks(1.0 / 60.0)
	_check("speed lines: turning round they glide after you, within a quarter second", first > 0.5 and lines._way_on_screen().x < -0.99, [first, lines._way_on_screen()])
	lab.set_value("HUD", "speed_lines_follow", false)
	var old: Array = made.call(Vector3.RIGHT)
	lab.set_value("HUD", "speed_lines_follow", null)
	_check("speed lines: Follow Movement off = always in to the middle (described)", old.size() == 36 and old.all(func(s: Dictionary) -> bool: return out_of.call(s) < -0.99)
		and lab.knob_doc("HUD", "speed_lines_follow") != "" and lines.speed_lines_follow)
	player.velocity = Vector3.ZERO
	lines._streaks.clear()


# Lookups by name (player.get("x"), gun.call("y"), has_method("z")) fail silently when x moves
# or is renamed: get() just returns null. Every such lookup on a receiver we know the type of
# must name something that script (or its engine class) really has. Grow TYPED_RECEIVERS when
# a new kind of thing is looked up by name.
const TYPED_RECEIVERS := {
	"player": "res://scripts/player/player.gd", "_player": "res://scripts/player/player.gd",
	"gun": "res://scripts/weapons/gun/gun.gd",
}


## Scans every script (not addons) for name lookups on TYPED_RECEIVERS that name nothing real.
func _bad_name_lookups(files: Array, texts: Dictionary) -> Array:
	var mem := {}
	for r in TYPED_RECEIVERS:
		mem[r] = _script_members(TYPED_RECEIVERS[r])
	var use := RegEx.create_from_string(r'(?<![\w.])(\w+)\.(get|set|call|call_deferred|has_method)\("(\w+)"')
	var bad: Array = []
	for f in files:
		var lines: PackedStringArray = texts[f].split("\n")
		for i in lines.size():
			if lines[i].strip_edges().begins_with("#"):
				continue
			for m in use.search_all(lines[i]):
				var r := m.get_string(1)
				if mem.has(r) and not mem[r].has(m.get_string(3)):
					bad.append("%s:%d %s.%s(\"%s\")" % [f.get_file(), i + 1, r, m.get_string(2), m.get_string(3)])
	return bad


func _name_lookup_checks() -> void:
	var files := Array(_files_in("res://scripts", ".gd", 300)) + Array(_files_in("res://tests", ".gd", 30))
	var texts := {}
	var looked := 0
	for f in files:
		texts[f] = FileAccess.get_file_as_string(f)
		for r in TYPED_RECEIVERS:
			looked += texts[f].count(r + ".get(\"") + texts[f].count(r + ".call(\"") + texts[f].count(r + ".has_method(\"")
	var bad := _bad_name_lookups(files, texts)
	# The checker itself: today's real bug (the slam field moved off the player) is caught.
	var planted := {"res://planted.gd": "\tvar s := player.get(\"last_slam_frame\")\n\tgun.call(\"view\")\n"}
	var caught := _bad_name_lookups(["res://planted.gd"], planted)
	_check("names: every by-name lookup on the player/gun names something real (checker catches a moved field)",
		bad.is_empty() and caught.size() == 1 and looked > 3, [bad, caught, looked])   # (few are left, and there should be few)
	# Everything else in the game code: lookups on things of many kinds (a hit handed to
	# whatever got hit, "interact", the online hooks) must still name something that some
	# script or the engine really has, so a rename on one side can't go quiet (the arcade's games included:
	# a machine reaching into THREE LEMONS must name what its code really has).
	var game: Array = files.filter(func(f: String) -> bool: return f.begins_with("res://scripts/"))
	var hosted := Array(_files_in("res://prototypes", ".gd", 1))   # (games our arcade machines run, with their own code: what they have counts too)
	for f in hosted:
		texts[f] = FileAccess.get_file_as_string(f)
	var known := _known_names(game + hosted, texts)
	var loose := _unknown_lookups(game, texts, known)
	var planted2 := {"res://planted.gd": "\tt.call(\"take_hitt\", 5.0)\n\tif n.has_method(\"net_spawnn\"):\n\tvar k = d.get(\"nothing_like_it\", 0)\n\tadd.call(\"brute\")\n\tt.call(\"take_hit\", 5.0)\n"}
	var caught2 := _unknown_lookups(["res://planted.gd"], planted2, known)
	_check("names: every other by-name lookup in the game names something real (checker catches a renamed hit/hook)",
		loose.is_empty() and caught2.size() == 2, [loose, caught2])
	# Two threads reading scripts that need each other can lock Godot up for good (a start in 200 did): one door for it.
	var alone := game.filter(func(f: String) -> bool: return texts[f].contains("ResourceLoader.load_threaded_"))
	_check("names: only BackgroundReader reads files on a thread, one at a time (two at once can freeze the game)",
		alone == ["res://scripts/game/background_reader.gd"], alone)
	# A button asked for by a name that isn't in the Input Map (Project Settings, or a pad's own from Pad) does nothing, without an error.
	var asked := RegEx.create_from_string(r'\.(?:is_action\w*|action_press|action_release|get_action_strength)\("(\w+)"')
	var asks := 0
	var no_button: Array = []
	for f: String in game:
		for m in asked.search_all(texts[f]):
			asks += 1
			if not InputMap.has_action(m.get_string(1)):
				no_button.append("%s: %s" % [f.get_file(), m.get_string(1)])
	_check("names: every button the scripts ask for is in the Input Map (%d times)" % asks, no_button.is_empty() and asks > 60, no_button)


## Receivers that aren't objects: lambdas (x.call("arg") passes "arg") and Dictionaries read
## without a default (d.get("key")). A new one of those goes here.
const NOT_LOOKUPS := ["add", "both", "bf", "spec", "data", "target", "info", "l", "f", "m", "e2", "Engine"]


## Every name the game's scripts declare (func, var, signal, const, enum values aside) plus
## every engine class member.
func _known_names(files: Array, texts: Dictionary) -> Dictionary:
	var out := {}
	var decl := RegEx.create_from_string(r'\b(?:func|var|signal|const)\s+(\w+)')
	for f in files:
		for m in decl.search_all(texts[f]):
			out[m.get_string(1)] = true
	for c in ClassDB.get_class_list():
		for p in ClassDB.class_get_property_list(c, true):
			out[p.name] = true
		for mm in ClassDB.class_get_method_list(c, true):
			out[mm.name] = true
		for s in ClassDB.class_get_signal_list(c, true):
			out[s.name] = true
	return out


func _unknown_lookups(files: Array, texts: Dictionary, known: Dictionary) -> Array:
	var use := RegEx.create_from_string(r'(?<![\w.])(\w+|\))\.(get|set|call|call_deferred|has_method)\("(\w+)"\s*([,)])')
	var bad: Array = []
	for f in files:
		var lines: PackedStringArray = texts[f].split("\n")
		for i in lines.size():
			if lines[i].strip_edges().begins_with("#"):
				continue
			for m in use.search_all(lines[i]):
				var how := m.get_string(2)
				if NOT_LOOKUPS.has(m.get_string(1)) or (how == "get" and m.get_string(4) == ","):
					continue   # a lambda, or a Dictionary read with a default
				if not known.has(m.get_string(3)):
					bad.append("%s:%d %s.%s(\"%s\")" % [f.get_file(), i + 1, m.get_string(1), how, m.get_string(3)])
	return bad


func _pause_checks() -> void:
	var pause = root.get_node("Pause")
	var lab = root.get_node("Lab")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	pause._unhandled_input(esc)
	_check("pause: Esc pauses + shows the menu", pause.is_open and paused and pause._root.visible)
	pause._unhandled_input(esc)
	_check("pause: Esc again resumes", not pause.is_open and not paused)
	lab.open()
	pause._unhandled_input(esc)
	_check("pause: Esc leaves the open Lab alone", not pause.is_open)
	lab.close()
	pause.set_open(true)
	pause._open_lab()
	_check("pause: Lab button opens the Lab", not pause.is_open and lab.is_open)
	lab.close()
	# Menus over menus: closing the top one leaves the game and the mouse to the one under it.
	var SC = load("res://scripts/ui/screens.gd")
	var codex = root.get_node("Codex")
	var tel = root.get_node("Telemetry")
	pause.set_open(true)
	var kept := []
	for top: Array in [[lab.open, lab.close], [lab.set_console_open.bind(true), lab.set_console_open.bind(false)],
			[codex.set_open.bind(true), codex.set_open.bind(false)], [tel.open_note, func() -> void: tel._note.close()]]:
		(top[0] as Callable).call()
		(top[1] as Callable).call()
		kept.append(paused and SC.needs_mouse())
	pause.set_open(false)
	_check("pause: the Lab, the console, the Codex and a note opened over the menu leave it paused with the mouse when they close; the last one out lets go",
		kept == [true, true, true, true] and not paused and not SC.needs_mouse(), [kept, paused, SC.needs_mouse()])
	# What you play is a pick, not tuning: a preset or "reset all" doesn't move you.
	var mode_was: int = lab.effective_play_mode()
	var ov_was: Dictionary = lab._overrides.duplicate(true)
	lab._overrides = {"Lab": {"play_mode": mode_was}, "Dash": {"dash_speed": 33.0}}
	var mine: Dictionary = lab._overrides
	_lab_reset()
	var reset_ok: bool = lab.effective_play_mode() == mode_was and not lab._overrides.has("Dash")
	var path := "res://lab/presets/_test_mode.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"Lab": {"play_mode": 12 if mode_was != 12 else 7}, "Dash": {"dash_speed": 31.0}}))
		f.close()
	var loaded: bool = lab.load_preset("_test_mode")
	var preset_ok: bool = loaded and lab.effective_play_mode() == mode_was and is_equal_approx(float(lab.current_value("Dash", "dash_speed")), 31.0)
	DirAccess.remove_absolute(path)
	lab._overrides = ov_was
	lab._apply_all()
	_check("lab: a preset and 'reset all' keep you in the mode you're in", reset_ok and preset_ok, [reset_ok, loaded, preset_ok, mine])
	# A row whose enemy is gone doesn't break the refresh.
	lab.panel.refresh("Gone enemy", "speed")
	# The enemy knobs that make a fight easier count as a tweak.
	lab.set_value("Lab", "enemy_attackers", 1)
	var counts: bool = lab.tweaked() == ["Lab"]
	lab.set_value("Lab", "enemy_attackers", null)
	_check("lab: fewer attackers at once counts as a changed fight (no best time)", counts and lab.tweaked().is_empty(), [counts, lab.tweaked()])
	await _frames(2)
	# Backspace restarts the fight, but not from behind a menu (it once did, and the menu stayed up over the new fight). Behind
	# the open Lab it still does: you restart to try what you just changed.
	var restarts := []
	for menu: Array in [[pause.set_open.bind(true), pause.set_open.bind(false)], [codex.set_open.bind(true), codex.set_open.bind(false)],
			[tel.open_note, func() -> void: tel._note.close()], [lab.set_console_open.bind(true), lab.set_console_open.bind(false)],
			[lab._set_open.bind(true), lab._set_open.bind(false)], [func() -> void: pass, func() -> void: pass]]:
		(menu[0] as Callable).call()
		var was: int = get_first_node_in_group("run").get_instance_id()
		var backspace := InputEventKey.new()
		backspace.physical_keycode = KEY_BACKSPACE
		backspace.pressed = true
		root.push_input(backspace)
		await _frames(4)
		(menu[1] as Callable).call()
		await _frames(2)
		restarts.append(get_first_node_in_group("run").get_instance_id() != was)
	_check("Backspace restarts, with the Lab open too; behind the pause menu, the Codex, a note and the console it does nothing",
		restarts == [false, false, false, false, true, true] and not paused, [restarts, paused])
	# The Lab over the pause menu (and the Codex, and a note): its Restart takes them all away, or the new fight would stand still under them.
	var before: int = get_first_node_in_group("run").get_instance_id()
	pause.set_open(true)
	codex.set_open(true)
	tel.open_note()
	lab.open()
	(lab.panel.get_node("%Restart") as Button).pressed.emit()
	await _frames(12)
	var fresh: bool = get_first_node_in_group("run").get_instance_id() != before
	var still_open: Array = [pause.is_open, codex.is_open, tel.note_open(), lab.is_open]
	tel.close_note()
	codex.set_open(false)
	pause.set_open(false)
	_check("pause: the Lab's Restart over open menus closes them, and the new game runs", fresh and still_open == [false, false, false, false] and not paused, [fresh, still_open, paused])


# Tick-rate independence: the Lab lets physics run at 30-240 Hz, so moves must cover the
# same ground at 120 Hz as at 60 (anything counting frames instead of seconds breaks here).
# Same simulated time at each rate: jump peak, a short run, a dash.
func _tick_checks(player) -> void:
	var res := {}
	for hz: int in [60, 120]:
		Engine.physics_ticks_per_second = hz
		var secs := func(s: float) -> int: return int(round(s * hz))
		_put(player, Vector3(0, 1, 34))
		player.rotation.y = 0.0
		await _frames(secs.call(0.5))
		var y0: float = player.global_position.y
		var peak := y0
		Input.action_press("jump")
		for i in secs.call(0.9):
			await physics_frame
			if i == 1:
				Input.action_release("jump")
			peak = maxf(peak, player.global_position.y)
		await _frames(secs.call(0.6))
		_put(player, Vector3(0, 1, 34))
		await _frames(secs.call(0.3))
		var z0: float = player.global_position.z
		Input.action_press("move_forward")
		await _frames(secs.call(0.6))
		Input.action_release("move_forward")
		var run: float = z0 - player.global_position.z
		_put(player, Vector3(0, 1, 34))
		await _frames(secs.call(0.3))
		z0 = player.global_position.z
		Input.action_press("move_forward")
		await physics_frame
		Input.action_press("dash")
		await physics_frame
		Input.action_release("dash")
		await _frames(secs.call(0.3))
		Input.action_release("move_forward")
		var dash: float = z0 - player.global_position.z
		res[hz] = [peak - y0, run, dash]
		_put(player, Vector3(0, 1, 34))
		await _frames(secs.call(0.8))   # dash cooldown, stand still
	Engine.physics_ticks_per_second = 60
	var off := []
	for i in 3:
		var a: float = res[60][i]
		var b: float = res[120][i]
		if a < 0.5 or absf(b - a) / a > 0.06:
			off.append(["jump", "run", "dash"][i])
	_check("tick rate: jump, run and dash match at 60 and 120 Hz", off.is_empty(), [off, res])


# Damage numbers are drawn on the screen over the hit: a hit 80 m away reads as big as one at 5 m.
func _number_checks() -> void:
	var fx = root.get_node("Fx")
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	var fwd: Vector3 = -cam.global_basis.z
	fx.clear()
	fx.damage_number(cam.global_position + fwd * 5.0, 10.0, false)
	await create_timer(0.1).timeout   # past the window where hits merge into one number
	fx.damage_number(cam.global_position + fwd * 80.0, 20.0, false)
	await process_frame
	await process_frame
	var near: Label = fx.numbers.shown[0].label
	var far: Label = fx.numbers.shown[1].label
	var centre: Vector2 = root.get_viewport().get_visible_rect().size * 0.5
	var far_mid: Vector2 = far.position + far.size * 0.5
	var tall: float = fx.number_size * fx.numbers.px() * 0.8
	_check("damage numbers: far hit as big as a near one, over the hit", far.visible and near.visible
		and far.size.y >= tall and absf(far.size.y - near.size.y) < 1.0 and far_mid.distance_to(centre) < 90.0 * fx.numbers.px(),
		"near %.0f far %.0f px, far %.0f px from aim" % [near.size.y, far.size.y, far_mid.distance_to(centre)])
	fx.damage_numbers = false
	fx.damage_number(cam.global_position + fwd * 10.0, 5.0, true)
	var off_ok: bool = fx.numbers.shown.size() == 2
	fx.damage_numbers = true
	await create_timer(fx.number_time + 0.1).timeout
	_check("damage numbers: off switch, gone after their time", off_ok and fx.numbers.shown.is_empty() and fx.numbers.get_child_count() == 0)
	fx.clear()
	# The whole damage in one number: a blast's pellets landing together on a target (some to the
	# body, some to the head) show ONE number, the health it really lost, critical (head hits in).
	fx.clear()
	var tg = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	root.add_child(tg)
	tg.global_position = cam.global_position + fwd * 6.0 + Vector3.DOWN * 1.0
	await process_frame
	var hp0: float = tg.health.health
	var CB = _combat()
	var was_mult: float = CB.now.head_mult
	CB.now.head_mult = 2.0
	var body_at: Vector3 = tg.global_position + Vector3.UP * 0.3
	var head_at: Vector3 = tg.global_position + Vector3.UP * (tg.head_height + 0.2)
	var crits := 0
	for at: Vector3 in [body_at, body_at, head_at, body_at, head_at]:
		crits += 1 if tg.take_hit(4.0, at).crit else 0
	CB.now.head_mult = was_mult
	var lost: float = hp0 - tg.health.health
	var shown: Array = fx.numbers.shown.map(func(n) -> String: return n.label.text)
	var orange: bool = not fx.numbers.shown.is_empty() and fx.numbers.shown[0].label.label_settings.font_color.is_equal_approx(Color(1.0, 0.4, 0.15))
	_check("damage numbers: pellets landing together (head and body) show one number, the whole damage, critical",
		crits == 2 and is_equal_approx(lost, 28.0) and shown == ["28!"] and orange and fx.numbers.shown[0].crit, [crits, lost, shown, orange])
	tg.queue_free()
	fx.clear()


# Modes: the one list of ways to play. Ids are saved, so they must never move; every boss
# entry's scene really is that boss; only the fought boss is in the scene.
func _modes_checks(main) -> void:
	var ids := {}
	var bad := []
	for m in Modes.LIST:
		if ids.has(m.id):
			bad.append("dup id %d" % m.id)
		ids[m.id] = true
		if Modes.id_for_key(m.key) != m.id:
			bad.append("key " + m.key)
		var place = (load(m.scene) as PackedScene).instantiate() if ResourceLoader.exists(m.scene) else null
		if place == null:
			bad.append("%s: its place is missing" % m.key)
			continue
		if m.is_fight():   # its arena's main fighter is its fighter, named as its boss
			var fa = place if "fighters" in place else null
			var scene_def = null
			if fa != null and not fa.fighters.is_empty():
				var f0 = fa.fighters[0].instantiate()
				scene_def = f0.def
				f0.free()
			var two: Node = fa.get_node_or_null("Pair") if fa != null else null   # (two that are one boss: it goes by the name of both)
			var named: String = two.def.title if two != null else m.fighter.title if m.fighter != null else ""
			var second = null
			if two != null and fa.fighters.size() > 1:
				var f1 = fa.fighters[1].instantiate()
				second = f1.def
				f1.free()
			if fa == null or scene_def != m.fighter or m.boss != named.to_upper() or m.fighter_2 != second:
				bad.append("%s: its arena and its fighter don't match" % m.key)
		elif m.boss != "":
			bad.append("%s names a boss but no fighter" % m.key)
		else:   # the run reads it as a Level (spawn, shadows): it must be one
			var s: Script = place.get_script()
			while s != null and s.resource_path != "res://scripts/levels/level.gd":
				s = s.get_base_script()
			if s == null:
				bad.append("%s: its place isn't a Level" % m.key)
		place.free()
	var listed := Modes.LIST.map(func(m: ModeInfo) -> String: return m.resource_path.get_file())
	for f in DirAccess.get_files_at("res://resources/modes"):
		f = f.trim_suffix(".remap")   # exported builds list remapped resources
		if f.ends_with(".tres") and f != "mode_list.tres" and not listed.has(f):
			bad.append(f + " not in mode_list.tres")
	_check("modes: ids unique, keys find them, fights and arenas real, every mode file listed", bad.is_empty(), bad)
	var frozen := {"arena": 1, "vertigo": 7, "dummy": 12, "gunner": 13, "range": 14, "hasp": 15, "winch": 16, "beast": 17, "headsman": 18, "reunion": 20, "undertaker": 21, "hide": 22, "throat": 23, "choir": 24, "witness": 25, "deepmouth": 27, "knock": 28, "blade": 29, "bladefall": 30, "bladedark": 31, "vow": 32}
	var moved := frozen.keys().filter(func(k: String) -> bool: return Modes.key_of(frozen[k]) != k)
	var retired: PackedInt32Array = Modes.FILE.retired_ids
	var reused: Array = Array(retired).filter(func(i: int) -> bool: return Modes.has(i))
	_check("modes: saved ids never move or come back (retired ids stay unused)", moved.is_empty() and reused.is_empty() and frozen.size() == Modes.LIST.size() \
		and Modes.ARENA == 1 and Modes.VERTIGO == 7 and retired.size() == 12, [moved, reused, retired])
	var fighters: Array = main.get_tree().get_nodes_in_group("fighters")
	_check("modes: the practice box loads no fight (no boss, no fighters)", fighters.is_empty() and main.get_tree().get_nodes_in_group("boss").is_empty(), fighters)
	_check("modes: no tutorial fights now, so a gated door needs nothing (the gate stays for later)", Progress.GATE_NEEDS.is_empty(), Progress.GATE_NEEDS)
	# A mode whose scene is gone, or is no place at all: VERTIGO, not an empty world with you falling through it.
	var broken = Modes.get_mode(14)
	var its_scene: String = broken.scene
	var went := []
	for wrong: String in ["res://x.tscn", "res://scenes/ui/hud.tscn"]:
		broken.scene = wrong
		_expect_errors([wrong])
		await _switch_mode(14, 40)
		_expect_no_errors()
		var p = get_first_node_in_group("player")
		went.append([_flow().mode, current_scene.get_node_or_null("Vertigo") != null, p != null and p.is_on_floor(), get_nodes_in_group("fight_arenas").size()])
	broken.scene = its_scene
	_check("modes: a mode with a missing or wrong scene takes you to VERTIGO", went == [[7, true, true, 0], [7, true, true, 0]], went)
	await _mode_back(12)
	await _play_alone_checks()


# F6 in the editor on a place, a part of one or an enemy (PlayAlone): the game starts there, with you in it.
func _play_alone_checks() -> void:
	var alone = load("res://scripts/game/play_alone.gd")
	var lab = root.get_node("Lab")
	var where := {}
	for path: String in ["scenes/enemies/arenas/hasp_arena", "scenes/enemies/hasp", "scenes/enemies/rooms/round_room", "scenes/enemies/rooms/blade_fall",
			"scenes/enemies/bodies/groom_body", "scenes/levels/practice_box", "scenes/levels/throat", "scenes/levels/vertigo/vertigo_dig", "scenes/levels/vertigo/park",
			"tests/levels/hazard_test", "scenes/ui/hud", "scenes/ui/main_menu", "scenes/main"]:
		var n = load("res://%s.tscn" % path).instantiate()
		var at = alone.place_for(n)
		n.free()
		where[path.get_file()] = "%s %d %d" % [at.key, at.id, at.start_phase] if at != null else ""
	_check("play alone: each scene starts the place it is or is in (a room of a later phase: that phase); the menu and the HUD start nothing",
		where == {"hasp_arena": "hasp 15 1", "hasp": "hasp 15 1", "round_room": "blade 29 1", "blade_fall": "blade 29 2", "groom_body": "vow 32 1",
			"practice_box": "arena 1 1", "throat": "throat 23 1", "vertigo_dig": "vertigo 7 1", "park": "vertigo 7 1", "hazard_test": "hazard_test 0 1",
			"hud": "", "main_menu": "", "main": ""}, where)
	# An arena, a level no mode has, new arenas (nobody in it yet; an enemy placed in it by hand), an enemy without an arena:
	# you stand in each, on its floor, with its enemy there.
	var pick: int = lab.effective_play_mode()
	var stood := []
	var arenas := [_new_arena("empty", false), _new_arena("placed", true)]
	for path: String in ["res://scenes/enemies/arenas/hasp_arena.tscn", "res://tests/levels/hazard_test.tscn"] + arenas:
		var n = load(path).instantiate()
		stood.append(await _stand_alone(alone.place_for(n), pick))
		n.free()
	var enemy = load("res://scenes/enemies/winch.tscn").instantiate()
	stood.append(await _stand_alone(alone._in_the_test_arena(enemy), pick))
	enemy.free()
	for path: String in arenas:
		DirAccess.remove_absolute(path)
	_check("play alone: you stand in the arena, the level or the test arena with its enemy (a new arena with nobody in it too), and the picked mode stays what it was",
		stood == [["hasp", true, "hasp", "HASP", 15, true], ["hazard_test", true, "", "", 0, true], ["test_arena_empty", true, "", "", 0, true],
			["test_arena_placed", true, "hasp", "HASP", 0, true], ["winch", true, "winch", "WINCH", 0, true]], stood)
	var again = get_first_node_in_group("run").fight.retry()
	await _frames(5)
	_check("play alone: a retry has the same enemy", again != null and again.main_fighter() != null and again.main_fighter().scene_file_path.ends_with("/winch.tscn"), again)
	await _left_alone_checks(alone, pick)


# The game started on this place alone: [what runs, are you on its floor, its enemy, the boss's name, the mode on, is the saved pick as it was].
func _stand_alone(where: ModeInfo, pick: int) -> Array:
	load("res://scripts/game/play_alone.gd").start(tree, where)
	await _frames(40)
	var run = get_first_node_in_group("run")
	var foe = run.fight.main_fighter() if run.fight != null else null
	return [run.info.key, get_first_node_in_group("player").is_on_floor(), foe.scene_file_path.get_file().get_basename() if foe != null else "", run.boss_label(),
		_flow().mode, root.get_node("Lab").effective_play_mode() == pick]


# An arena somebody just started building: the Hasp's floor with nobody to come in, or with a Hasp placed in the scene.
func _new_arena(what: String, placed: bool) -> String:
	var a = load("res://scenes/enemies/arenas/hasp_arena.tscn").instantiate()
	a.scene_file_path = ""   # (a scene of its own, not one made from the Hasp's)
	a.fighters.clear()
	if placed:
		var f = load("res://scenes/enemies/hasp.tscn").instantiate()
		a.add_child(f)
		f.owner = a
		f.position = Vector3(0, 0, -8)
	var packed := PackedScene.new()
	packed.pack(a)
	a.free()
	var path := "user://test_arena_%s.tscn" % what
	ResourceSaver.save(packed, path)
	return path


# Out of a scene you tried: your fights count again and the tried ones are forgotten; the mode saved before can be picked, the
# list shows where you are, and a tried scene that can't be built takes you to the menu with the pick as it was.
func _left_alone_checks(alone, pick: int) -> void:
	var lab = root.get_node("Lab")
	var SF = load("res://scripts/game/safe_file.gd")
	var Records = load("res://scripts/enemies/arena/fight_records.gd")
	var hasp = Modes.get_mode(15)
	var key: String = Records.key_of(hasp.scene)
	Records.path = "user://test_alone_records.json"
	SF.write_text(Records.path, JSON.stringify({key: {"tries": 3, "best": 0.5, "best_phase": 1, "won": false, "best_time": -1.0}}))
	Records.forget()
	alone.start(tree, hasp)
	await _frames(20)
	var p = get_first_node_in_group("player")
	p.invulnerable = false
	p.take_hit(99999.0, Vector3.FORWARD, "a test")
	await _frames(5)
	Progress.mark_beaten("NOBODY")
	var tried: Array = [get_first_node_in_group("run").fight.lost, int(Records.of(key)["tries"]), SF.trying, Progress.has_beaten("NOBODY")]
	lab.open()
	var list: OptionButton = lab.panel._modes
	var shown: int = list.get_item_id(list.selected)
	lab.close()
	list.item_selected.emit(list.get_item_index(pick))   # (a click on the mode saved before)
	await _frames(40)
	var run = get_first_node_in_group("run")
	var after: Array = [run.mode == pick, alone.place == null, SF.trying, int(Records.of(key)["tries"]), Progress.has_beaten("NOBODY")]
	DirAccess.remove_absolute(Records.path)
	Records.path = Records.PATH
	Records.forget()
	_check("play alone: a fight you tried doesn't count, and is forgotten once you leave; from then on your fights count again",
		tried == [true, 4, true, true] and after.slice(1) == [true, false, 3, false], [tried, after])
	_check("play alone: the PLAY list shows the scene you are in, and the mode saved before can be picked in it", shown == 15 and pick != 15 and after[0], [shown, pick, run.mode])
	var broken = hasp.duplicate()
	broken.scene = "res://x.tscn"
	_expect_errors(["res://x.tscn"])
	alone.start(tree, broken)
	await _frames(40)
	_expect_no_errors()
	_check("play alone: a scene that can't be built takes you to the menu, the saved pick stays", current_scene.is_in_group("main_menu") and lab.effective_play_mode() == pick and not SF.trying,
		[current_scene.name, lab.effective_play_mode(), pick])
	# On the main menu, over its Settings: a click in the Lab's PLAY list goes there, also on the one the list shows already.
	var pause = root.get_node("Pause")
	current_scene._open_settings()
	lab.open()
	var shows: int = list.get_item_id(list.selected)
	var settings_up: bool = pause.is_open and _flow().mode == -1
	list.get_popup().index_pressed.emit(list.selected)
	await _frames(40)
	var there: Array = [_flow().mode == pick, current_scene.name == "Main", get_first_node_in_group("run") != null, lab.is_open, pause.is_open, paused]
	pause.set_open(true)
	var opens: bool = pause.is_open and pause._tabs.visible   # (the whole pause menu, not the main menu's Settings page)
	pause.set_open(false)
	_check("play list: a place picked on the main menu starts it, nothing left lying over it", shows == pick and settings_up and there == [true, true, true, false, false, false] and opens,
		[shows, settings_up, there, opens])
	if not there[0]:
		tree.change_scene_to_file("res://scenes/main.tscn")
		await _frames(12)


# Codex (pause menu): every boss has a page, opens on the fight you're in, Esc goes back.
func _codex_checks() -> void:
	var lab_c = root.get_node("Lab")
	await _switch_mode(12, 10)   # (in a fight: the test dummy)
	var boss_names := []   # (every boss in the mode list, in its order)
	for m in Modes.LIST:
		if m.is_fight():
			boss_names.append(m.boss)
	var codex = root.get_node("Codex")
	var pause = root.get_node("Pause")
	var titles: Array = codex.entry_titles()
	var missing := []
	for b in boss_names:
		if not titles.has(b):
			missing.append(b)
	_check("codex: a page for every boss", missing.is_empty(), missing)
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	codex._input(tab)
	var tab_does_nothing: bool = not codex.is_open   # (Tab is the scoreboard online; the Codex is in the pause menu)
	pause.set_open(true)
	pause._open_codex()
	var fought: String = get_first_node_in_group("run").boss_label()
	_check("codex: Tab doesn't open it; the pause menu's Codex opens on the fight you're in", tab_does_nothing and codex.is_open and fought != "" \
		and codex.current_text().begins_with(fought), [fought, codex.current_text().left(20)])
	_check("codex: pages have text", codex.show_entry("Dash") and codex.current_text().contains("i-frames"))
	# Its layout is the scene (scenes/ui/codex.tscn); the page list is filled from CodexData, the title in the look file's gold.
	var cx_root: Control = codex._root
	var cats := {}
	for e in codex._entries:
		cats[e["cat"]] = true
	var cx_ok: bool = cx_root.scene_file_path == "res://scenes/ui/codex.tscn" and codex._tree == cx_root.get_node("%Pages") \
		and codex._tree.get_root().get_child_count() == cats.size() and (cx_root.get_node("%Title") as Label).get_theme_color("font_color") == UiStyle.GOLD
	_check("codex: its layout is its scene, the pages filled in from CodexData", cx_ok, [cx_root.scene_file_path, codex._tree.get_root().get_child_count()])
	_check("codex: guns, controller, hubs and reading pages", titles.has("Guns") and titles.has("Controller") and titles.has("Hubs & doors") and titles.has("Enemies that read you"))
	var no_title := Modes.LIST.filter(func(m: ModeInfo) -> bool: return m.is_fight() and m.fighter.death_title == "").map(func(m: ModeInfo) -> String: return m.key)
	_check("death screen: every boss has its own line", no_title.is_empty(), no_title)
	var lab = root.get_node("Lab")
	_check("stats overlay hides under the codex", not lab.panel._corner_wanted())
	_check("lab: knobs explain themselves (from the code's ## comment)",
		lab.knob_doc("Grapple", "yank").contains("toward it") and lab.knob_doc("Grapple", "no_such_knob") == "")
	var undocumented := []
	for section: String in lab.section_titles():
		for info: Dictionary in lab.find_section(section).props:
			if not (int(info["usage"]) & PROPERTY_USAGE_GROUP) and lab.knob_doc(section, info["name"]) == "":
				undocumented.append("%s/%s" % [section, info["name"]])
	_check("lab: every knob has a description", undocumented.is_empty(), undocumented)
	# An exported game has no comments in its scripts: it reads them from a table the export makes (addons/build_stamp).
	var live := {}
	var each := func(go: Callable) -> void:
		for section: String in lab.section_titles():
			for info: Dictionary in lab.find_section(section).settings:
				go.call("%s/%s" % [section, info["name"]], lab.knob_doc(section, info["name"]))
	each.call(func(key: String, says: String) -> void: live[key] = says)
	LabDocs._by_script = JSON.parse_string(JSON.stringify(LabDocs.everything()))
	var scripts_in_it := LabDocs._by_script.size()
	var other := []
	each.call(func(key: String, says: String) -> void:
		if says != live[key]:
			other.append(key))
	_check("lab: the table of descriptions the export makes has every setting's, the same as beside it in the script",
		live.size() > 1000 and other.is_empty() and LabDocs._by_script.size() == scripts_in_it, [live.size(), other.slice(0, 4), scripts_in_it, LabDocs._by_script.size()])
	LabDocs._by_script = {}
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	codex._input(esc)
	_check("codex: from the pause menu, Esc goes back to it", not codex.is_open and pause.is_open and paused)
	pause.set_open(false)
	await _frames(2)
	await _mode_back(10)


# The boxes VERTIGO is made of, as you see them with Lab > World > City look off (on, some are drawn with another skin, and
# Whole places have a baked surface: neither is looked at here). Two faces in the same place in different materials flicker.
func _flicker_checks() -> void:
	var lvl: Node3D = load("res://scenes/levels/vertigo/vertigo.tscn").instantiate()
	root.add_child(lvl)
	await process_frame
	var boxes: Array = []   # [where, material], by where they begin along x
	for p: Dictionary in lvl.parts:
		var xf: Transform3D = p["xf"]
		if xf.basis.is_equal_approx(Basis()):
			var s: Vector3 = p["size"]
			boxes.append([AABB(lvl.global_transform * xf.origin - s * 0.5, s), p["mat"]])
	boxes.sort_custom(func(one: Array, other: Array) -> bool: return one[0].position.x < other[0].position.x)
	var bad: Array = []
	for i in boxes.size():
		var a: AABB = boxes[i][0]
		for j in range(i + 1, boxes.size()):
			var b: AABB = boxes[j][0]
			if b.position.x > a.end.x + 0.002:   # (this one and all after it are beside it)
				break
			if boxes[i][1] != boxes[j][1] and _same_face(a, b):
				bad.append("%s %s" % [a, b])
	_check("no flickering faces in vertigo", bad.is_empty() and boxes.size() > 400, [boxes.size(), "boxes", bad.size(), bad.slice(0, 3)])
	lvl.queue_free()
	await process_frame


# The two have a face in the same place, looking the same way, for more than a hand's breadth.
func _same_face(a: AABB, b: AABB) -> bool:
	for ax in 3:
		for side in 2:
			var pa: float = a.position[ax] + (a.size[ax] if side == 1 else 0.0)
			var pb: float = b.position[ax] + (b.size[ax] if side == 1 else 0.0)
			if absf(pa - pb) > 0.002:
				continue
			var area := 1.0
			for o in 3:
				if o != ax:
					area *= maxf(minf(a.end[o], b.end[o]) - maxf(a.position[o], b.position[o]), 0.0)
			if area > 0.01:
				return true
	return false


# Performance budgets: costs that once crept in unnoticed (the Lab rebuilding ~630 rows on
# every load cost 1-2 s a load). Headless timings, limits ~4-6x today's (2026-12-07: load
# frame ~70 ms, bind ~8, open ~85, bake ~170): they catch a new stall, not a 10 % drift.
# The load frame is never seen: Transition keeps the screen black ("loading…") until frames
# run smoothly. Its budget only catches a load getting much slower (a longer loading screen).
const BUDGET_LOAD_FRAME_MS := 340.0   ## the frame VERTIGO (the biggest level) is built in, its files read ahead while black (2026-12-14: ~220-240; read inside it, as before that day, ~600 and flaky)
const BUDGET_SETTLE_FRAME_MS := 600.0  ## any frame after it while it settles: the arcade cabinet building its idle THREE LEMONS (~290-370), still under the loading screen
const BUDGET_LAB_BIND_KNOB_US := 10.0  ## the Lab re-binding to a new scene, panel closed: for each setting it has (2026-12-18: ~4.6, 36 ms for ~7960; every new enemy brings more, a fixed 40 ms flipped)
const BUDGET_LAB_OPEN_MS := 300.0     ## first Lab open after a load (shown tab only)
const BUDGET_NAV_BAKE_MS := 1000.0    ## VERTIGO navmesh bake (on a thread, start to ready)
const BUDGET_HOOK_AIM_US := 500.0     ## one hook aim search (it runs every frame for the catch dot)


func _perf_checks() -> void:
	var lab = root.get_node("Lab")
	lab.close()
	var worst := 0.0
	var loader = load("res://scripts/game/scene_loader.gd")
	loader.kept.clear()   # (read VERTIGO fresh, as the first time: earlier sections kept it)
	# As in the game: the screen fades out (tests skip fades unless asked) and picking the place
	# in the Lab starts reading its files on a thread meanwhile, so the load frame mostly builds it.
	var hub_file: String = Modes.get_mode(7).scene
	var fades = root.get_node("Transition")
	fades.force_fades = true
	var at_start := [false, false, false]   # (its files still being read as this frame began; black and waiting for them once; the swap came with them still being read)
	var on_swap := func() -> void: at_start[2] = at_start[0]
	fades.swapped.connect(on_swap)
	lab.set_value("Lab", "play_mode", 7)
	var read_ahead: bool = load("res://scripts/game/background_reader.gd").is_reading(hub_file)
	var lvl = null
	var build_ms := -1.0   # (the frame it was built in)
	var until := Time.get_ticks_msec() + 20000   # (by the clock: with no picture to draw, 300 frames went by before its files were read)
	var i := 0
	while Time.get_ticks_msec() < until:
		i += 1
		var f0 := Time.get_ticks_usec()
		await process_frame
		at_start[0] = not fades._reads.is_empty()
		at_start[1] = at_start[1] or (at_start[0] and fades._alpha >= 1.0)
		var ms := (Time.get_ticks_usec() - f0) / 1000.0
		lvl = current_scene.get_node_or_null("Vertigo") if current_scene != null else null
		if lvl != null and build_ms < 0.0:
			build_ms = ms
		else:
			worst = maxf(worst, ms)
		if lvl != null and lvl.nav_ready and get_first_node_in_group("player") != null and i > 10:
			break
	fades.force_fades = false
	fades.swapped.disconnect(on_swap)
	var bake: float = lvl.nav.bake_ms if lvl != null and lvl.nav_ready else 99999.0
	var hub_path: String = Modes.get_mode(7).scene
	var kept: bool = loader.kept.has(hub_path)   # (back out of a fight door: not read again)
	var again := Time.get_ticks_usec()
	var same: bool = loader.scene(hub_path) == loader.kept.get(hub_path)
	var again_ms := (Time.get_ticks_usec() - again) / 1000.0
	var t0 := Time.get_ticks_usec()
	lab._bind_scene()
	var bind_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var knobs := 0
	for sec: String in lab.section_titles():
		for info: Dictionary in lab.find_section(sec).props:
			knobs += 0 if info["usage"] & PROPERTY_USAGE_GROUP else 1
	var bind_max := knobs * BUDGET_LAB_BIND_KNOB_US / 1000.0
	lab.panel.out_of_date = true
	t0 = Time.get_ticks_usec()
	lab.open()
	var open_ms := (Time.get_ticks_usec() - t0) / 1000.0
	lab.close()
	await _mode_back(5)
	var words_with := true   # (a file read by path in _ready is read inside the load frame: 34 ms for his)
	for pair: Array in [["res://scenes/npc/consultant.tscn", "consultant.dialogue"], ["res://scenes/levels/vertigo/park.tscn", "leprechauns.dialogue"]]:
		if not "\n".join(ResourceLoader.get_dependencies(pair[0])).contains(pair[1]):
			words_with = false
	_check("perf budgets: the Consultant's and the leprechauns' words come with their scenes (read ahead with the level)", words_with)
	_check("perf budgets: picking a place in the Lab starts reading it on a thread, during the fade (it was read inside the load frame)", read_ahead)
	_check("perf budgets: black and waiting for VERTIGO's files, the swap comes a frame after the last one (the end of the read was inside the frame it's built in)", at_start[1] and not at_start[2], at_start)
	_check("perf budgets: VERTIGO built in one frame < %d ms, every other loading frame < %d ms, Lab bind < %d ms, Lab open < %d ms, VERTIGO navmesh < %d ms; VERTIGO's scene is kept once read (coming back: < 1 ms)" % [BUDGET_LOAD_FRAME_MS, BUDGET_SETTLE_FRAME_MS, bind_max, BUDGET_LAB_OPEN_MS, BUDGET_NAV_BAKE_MS],
		build_ms >= 0.0 and build_ms < BUDGET_LOAD_FRAME_MS and worst < BUDGET_SETTLE_FRAME_MS and knobs > 1000 and bind_ms < bind_max and open_ms < BUDGET_LAB_OPEN_MS and bake < BUDGET_NAV_BAKE_MS and kept and same and again_ms < 1.0,
		[snappedf(build_ms, 0.1), snappedf(worst, 0.1), snappedf(bind_ms, 0.1), snappedf(open_ms, 0.1), snappedf(bake, 0.1), kept, same, snappedf(again_ms, 0.01), knobs])
	var p = get_first_node_in_group("player")
	var hook_us := 99999.0
	if p != null:
		hook_us = await _hook_aim_cost(p)
	_check("perf budgets: the hook's aim search (every frame, for the catch dot) costs < %d us" % BUDGET_HOOK_AIM_US, hook_us < BUDGET_HOOK_AIM_US, "%.0f us" % hook_us)


## The hook's aim search runs every frame (for the catch dot): what one search costs, in
## microseconds, aimed just over a block's rim with a wall alongside (the search's busy case).
## Timed in the perf section, which runs alone (next to other Godots it times the crowd).
func _hook_aim_cost(player) -> float:
	var g = player.grapple
	var ground := _test_box(Vector3(500, -0.5, -20), Vector3(60, 1, 90))
	var block := _test_box(Vector3(500, 3, -12), Vector3(8, 6, 4))
	var side := _test_box(Vector3(499.2, 3, -20), Vector3(0.2, 6, 40))
	_put(player, Vector3(500, 0.05, 0))
	await _frames(3)
	_aim_at(player, Vector3(500, 6.6, -10))
	await _frames(2)
	g.aiming.find()   # (warm)
	var t0 := Time.get_ticks_usec()
	for i in 200:
		g.aiming.find()
	var us: float = (Time.get_ticks_usec() - t0) / 200.0
	for b in [ground, block, side]:
		b.queue_free()
	return us


# Saved tuning that points at nothing (a knob renamed or removed) is flagged, not silently
# ignored; a knob of a fight that isn't loaded (a fighter's stats) isn't stale; stale_drop forgets only the dead ones. Every
# shared preset must only use knobs that exist.
## An exe starts from the MAIN preset (Lab.start_from): its numbers are the defaults there, only your changes on top are saved.
func _main_default_checks() -> void:
	var lab = root.get_node("Lab")
	var p = get_first_node_in_group("player")
	var own: float = lab.default_value("Player", "run_speed")   # (the script's)
	var saved: Dictionary = lab._overrides.duplicate(true)
	lab._overrides = {}
	lab.start_from({"Player": {"run_speed": own + 5.0}, "Transition": {"fade_out": 0.77}, "Lab": {"play_mode": 12}})
	lab._apply_all()
	var starts: bool = p.run_speed == own + 5.0 and lab.default_value("Player", "run_speed") == own + 5.0 and lab._overrides.is_empty() and lab.tweaked().is_empty()
	var place: bool = lab.effective_play_mode() != 12 and lab.tuning_of("Transition") == {"fade_out": 0.77}
	lab.set_value("Player", "run_speed", own)   # (the script's own number is a change there, and stays one)
	var changed: bool = p.run_speed == own and lab._overrides == {"Player": {"run_speed": own}} and lab.tuning_of("Player")["run_speed"] == own
	lab.reset_all()
	var back: bool = p.run_speed == own + 5.0 and lab._overrides.is_empty()
	_check("an exe's defaults: they're the numbers it starts from (not where you were), Reset goes back to them, only a change on top is saved",
		starts and place and changed and back, [starts, place, changed, back])
	# The user's MAIN itself: every number of it is on the game.
	var n := _main_numbers(true)
	var off := []
	for s: String in lab._base:
		for k: String in lab._base[s]:
			var info: Dictionary = lab.setting_info(s, k)
			if not info.is_empty() and not TuningFiles.same(lab.lab_value(s, k), TuningFiles.from_json(lab._base[s][k], info["type"])):
				off.append("%s/%s" % [s, k])
	_check("an exe's defaults: the MAIN preset's numbers are all on the game", n > 100 and off.is_empty() and p.run_speed == float(lab._base["Player"]["run_speed"]), [n, off.slice(0, 5), p.run_speed])
	_main_numbers(false)
	lab._overrides = saved
	lab._apply_all()
	_check("an exe's defaults: the tests' other sections have the scripts' numbers again", p.run_speed == own and lab._base.is_empty(), [p.run_speed, own])
	# The project fresh from GitHub: no tuning of its own there (user: "will the game open with MY MAIN settings?"), so it starts with MAIN.
	var main: Dictionary = TuningFiles.read_tuning(lab.preset_folder + "/MAIN.json")
	(main.get("Lab", {}) as Dictionary).erase("play_mode")
	var fresh: Dictionary = TuningFiles.starting_tuning("user://no_such_tuning.json", lab.preset_folder)
	_check("a fresh download: with no tuning of its own yet the game starts with the MAIN preset, not where MAIN was saved",
		not FileAccess.file_exists("user://no_such_tuning.json") and fresh == main and fresh.has("Player") and not (fresh.get("Lab", {}) as Dictionary).has("play_mode"), [fresh.size(), main.size()])
	# One that's there is yours, whatever it holds: all reset (empty) stays all reset.
	var mine := "user://smoke_tuning.json"
	var read := []
	for text: String in ["{}", '{"Player": {"run_speed": 11.0}}']:
		var w := FileAccess.open(mine, FileAccess.WRITE)
		w.store_string(text)
		w.close()
		read.append(TuningFiles.starting_tuning(mine, lab.preset_folder))
	DirAccess.remove_absolute(mine)
	_check("your own tuning, once there is one, is all it starts with (MAIN isn't mixed in, reset stays reset)",
		read == [{}, {"Player": {"run_speed": 11.0}}], read)


# A tuning file with a typo in it (it's meant to be edited by hand too) must never cost what was saved in it.
func _broken_tuning_checks() -> void:
	var lab = root.get_node("Lab")
	var dir := "user://smoke_broken"
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	var typo := '{"Player": {"run_speed": 11.0,, }}'
	var write := func(path: String) -> void:
		var w := FileAccess.open(path, FileAccess.WRITE)
		w.store_string(typo)
		w.close()
	write.call(dir + "/active.json")
	var saved: Dictionary = lab._overrides.duplicate(true)
	var active: String = lab.active_path
	lab.active_path = dir + "/active.json"
	lab._read_your_tuning()   # (as the game starts)
	var first: Dictionary = lab._overrides
	lab.active_path = active
	lab._overrides = saved.duplicate(true)
	var kept := Array(DirAccess.get_files_at(dir)).filter(func(f: String) -> bool: return f.contains(".broken-"))
	var says: bool = lab._say_on_open != ""
	lab._say_on_open = ""
	_check("a tuning file that won't read: a copy is kept beside it, the game starts on MAIN and the Lab says so",
		kept.size() == 1 and FileAccess.get_file_as_string(dir + "/" + kept[0]) == typo and first.has("Player") and says, [kept, first.size(), says])
	var presets: String = lab.preset_folder
	lab.preset_folder = dir
	write.call(dir + "/BROKEN.json")
	var loaded: bool = lab.load_preset("BROKEN")
	lab.preset_folder = presets
	_check("a preset that won't read changes nothing when you load it", not loaded and lab._overrides == saved, [loaded])
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
	DirAccess.remove_absolute(dir)


## One section of the Lab made by several scripts (tests/data/lab_part_*.gd: two that build on the same one): shown, set, reset,
## saved and loaded, each setting on the things that have it; two scripts that make one with the same name is said as an error.
func _lab_parts_checks() -> void:
	var lab = root.get_node("Lab")
	var load_part := func(which: String, reach: float) -> Node:
		var n: Node = load("res://tests/data/lab_part_%s.gd" % which).new()
		n.set(which + "_reach", reach)   # (as a scene sets it: what Reset puts back)
		current_scene.add_child(n)
		return n
	var one: Node = load_part.call("one", 2.5)
	var other_one: Node = load_part.call("one", 4.0)
	var two: Node = load_part.call("two", 3.0)
	lab._bind_scene()
	# Shown: every setting of both, the one from the script they build on once, groups with one name as one, under its own rows.
	var its: LabSection = lab.find_section("Two parts")
	var headings: Array = its.props.filter(LabSection.is_heading).map(func(i: Dictionary) -> String: return i["name"])
	var settings: Array = its.settings.map(func(i: Dictionary) -> String: return i["name"])
	_lab_tabs_of(lab, ["Two parts"])
	var rows: Dictionary = lab.panel.rows
	var in_rows: bool = settings.all(func(s: String) -> bool: return rows.has("Two parts/" + s))
	var readout: String = lab.panel._readouts["Two parts"].text if lab.panel._readouts.has("Two parts") else ""
	_check("lab: a section of two different scripts shows the settings of both, the shared one once, with its docs, its line and its place",
		its.objects == [one, other_one, two] and settings.size() == 4 and headings.count("Reach") == 1 and headings.count("Both") == 1 and in_rows and its.clashes.is_empty()
		and lab.tab_of("Two parts") == "World" and lab._fight_sections.has("Two parts") and readout == "the second part reaches 3.0 m"
		and lab.knob_doc("Two parts", "two_reach") == "how far the second part reaches" and lab.knob_doc("Two parts", "shared_speed") == "how fast both parts are"
		and lab.where("Two parts", "two_reach").contains("lab_part_two.gd:"), [settings, headings, in_rows, its.clashes, readout, lab.where("Two parts", "two_reach")])
	# Set: each goes to those that have it, the shared one to all; a switch in one script shows and hides that script's.
	var hidden: bool = not (rows["Two parts/two_reach"] as Control).visible
	lab.set_value("Two parts", "two_grows", true)
	var shows: bool = (rows["Two parts/two_reach"] as Control).visible
	lab.set_value("Two parts", "one_reach", 7.0)
	lab.set_value("Two parts", "two_reach", 5.0)
	lab.set_value("Two parts", "shared_speed", 6.0)
	var parts := [one, other_one, two]
	var now := func() -> Array:
		return [parts[0].one_reach, parts[1].one_reach, parts[2].two_reach, parts[2].two_grows] + parts.map(func(part) -> float: return part.shared_speed)
	var all_set: Array = now.call()
	# Saved, and back to what each came with; then loaded again, on parts that came since too (a new level).
	var presets: String = lab.preset_folder
	lab.preset_folder = "user://_test_lab_parts"
	lab.save_preset("parts")
	var saved: Variant = TuningFiles.read(lab.preset_folder + "/parts.json").get("Two parts")
	var was: Dictionary = lab._overrides.duplicate(true)
	lab.reset_section("Two parts")
	var all_reset: Array = now.call()
	var nothing_left: bool = not lab._overrides.has("Two parts")
	two.free()
	two = load_part.call("two", 1.0)
	parts[2] = two
	lab._bind_scene()
	lab.load_preset("parts")
	var all_loaded: Array = now.call()
	DirAccess.remove_absolute(lab.preset_folder + "/parts.json")
	DirAccess.remove_absolute(lab.preset_folder)
	lab.preset_folder = presets
	was.erase("Two parts")
	lab._overrides = was
	var set_right := [7.0, 7.0, 5.0, true, 6.0, 6.0, 6.0]
	_check("lab: in a section of two scripts a setting goes to the things that have it; reset gives each its own back, a preset has them all",
		hidden and shows and all_set == set_right and all_reset == [2.5, 4.0, 3.0, false, 1.0, 1.0, 1.0] and nothing_left and all_loaded == set_right
		and saved == {"one_reach": 7.0, "two_reach": 5.0, "two_grows": true, "shared_speed": 6.0}, [hidden, shows, all_set, all_reset, nothing_left, saved, all_loaded])
	# Two scripts that make a setting with one name: said, and only the first one's works.
	var clash: Node = load("res://tests/data/lab_part_clash.gd").new()
	var mixed := LabSection.new("Mixed", [one, clash])
	_check("lab: two scripts that make a setting with the same name in one section: said with both files, and the setting stays the first one's",
		mixed.clashes.size() == 1 and mixed.clashes[0].contains("lab_part_one.gd") and mixed.clashes[0].contains("lab_part_clash.gd") and mixed.clashes[0].contains("one_reach")
		and mixed.owners("one_reach") == [one] and mixed.owners("its_own") == [clash], [mixed.clashes, mixed.owners("one_reach"), mixed.owners("its_own")])
	clash.free()
	await _lab_parts_gone_checks([one, other_one, two])
	lab._bind_scene()
	_where_checks()


# The same section when things in it are freed in the middle of a level, and others join: only what's there is shown and saved.
func _lab_parts_gone_checks(parts: Array) -> void:
	var lab = root.get_node("Lab")
	var names := func() -> Array: return lab.find_section("Two parts").settings.map(func(i: Dictionary) -> String: return i["name"])
	var errors := _ErrorCount.new()
	OS.add_logger(errors)
	lab.open()
	lab.panel.tabs.current_tab = range(lab.panel.tabs.get_tab_count()).filter(func(i: int) -> bool: return lab.panel.tabs.get_tab_title(i) == "World")[0]
	var had_row: bool = lab.panel.rows.has("Two parts/two_reach")
	# The second part goes with the Lab open: the rows there hold, and the next tab you look at makes them anew.
	parts[2].free()
	lab.panel.refresh_all()
	lab.panel.search_for("second part")
	lab.panel.search_for("")
	var world: int = lab.panel.tabs.current_tab
	lab.panel.tabs.current_tab = world - 1
	await _frames(2)
	lab.panel.tabs.current_tab = range(lab.panel.tabs.get_tab_count()).filter(func(i: int) -> bool: return lab.panel.tabs.get_tab_title(i) == "World")[0]
	await _frames(2)
	var rows: Dictionary = lab.panel.rows
	var row_gone: bool = not rows.has("Two parts/two_reach") and rows.has("Two parts/one_reach") and rows.has("Two parts/shared_speed")
	lab.close()
	var left: Array = names.call()
	lab.set_value("Two parts", "two_reach", 9.0)   # (says in the Output that there's no such setting here)
	var not_saved: bool = not lab.is_changed("Two parts", "two_reach")
	# Another one like it joins, then one with a third script once the first ones are gone: its settings are there, no clash with theirs.
	var two: Node = load("res://tests/data/lab_part_two.gd").new()
	lab.join_section("Two parts", two)
	var back: Array = names.call()
	parts[0].free()
	parts[1].free()
	var third: Node = load("res://tests/data/lab_part_clash.gd").new()
	lab.join_section("Two parts", third)
	var third_has: Array = names.call()
	third_has.sort()
	lab.set_value("Two parts", "its_own", 6.0)
	lab.set_value("Two parts", "one_reach", 3.0)
	var third_works: bool = third.its_own == 6.0 and third.one_reach == 3.0 and third_has == ["its_own", "one_reach", "shared_speed", "two_grows", "two_reach"]
	lab.reset_section("Two parts")
	# Nothing of it left: no section.
	two.free()
	third.free()
	lab.open()
	var section_gone: bool = not lab.has_section("Two parts")
	lab.close()
	OS.remove_logger(errors)
	_check("lab: a thing of a shared section is freed in the middle of a level: its settings go, the others' stay, a new one's join, no errors",
		had_row and row_gone and left == ["shared_speed", "one_reach"] and not_saved and back.has("two_reach") and third_works and section_gone and errors.n == 1,   # (1: what set_value said)
		[had_row, row_gone, left, not_saved, back, third_works, third_has, section_gone, errors.n])


# From a setting to its file (the console's `where`, and holding the mouse on its name), and the console with no player there.
func _where_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Player", "run_speed", 21.5)
	var said: String = lab.where("Player", "run_speed")
	lab.set_value("Player", "run_speed", null)
	var made_in: PackedStringArray = said.get_slice("made in ", 1).get_slice("\n", 0).get_slice(",", 0).split(":")
	var its_line: String = FileAccess.get_file_as_string("res://" + made_in[0]).split("\n")[int(made_in[1]) - 1] if made_in.size() == 2 else ""
	# ...and one that a scene or a .tres sets to something else than its script does.
	var set_in := ""
	for section: String in lab.section_titles():
		for setting: String in lab.find_section(section).settings_at(section):
			if set_in == "" and lab.where(section, setting).contains("\nset to "):
				set_in = lab.where(section, setting)
	var file: String = set_in.get_slice("\nset to ", 1).get_slice("\n", 0).get_slice(" in ", 1).get_slice(",", 0)
	_check("lab: `where` says the file and line a setting is made on, the number a scene or a .tres sets it to, and the Lab's over it",
		its_line.contains("var run_speed") and said.contains("over it: 21.5 in the Lab") and file.get_extension() in ["tscn", "tres"] and FileAccess.file_exists("res://" + file), [said, its_line, set_in])
	_check("lab: `where` finds a setting by its name in the code and by the one the Lab shows",
		lab.console.settings_called("dash_speed", ["Player", "Dash"]) == [["Dash", "dash_speed"]] and lab.console.settings_called("Show FPS And Speed", lab.section_titles()) == [["Lab", "show_stats"]],
		[lab.console.settings_called("dash_speed", ["Player", "Dash"]), lab.console.settings_called("Show FPS And Speed", lab.section_titles())])
	# ...your weapon plays with a copy of its file: the file is named.
	var pistol: WeaponStats = Weapons.def(Weapons.slot_of(&"pistol")).stats
	var in_its_file: Array = lab.find_section("Pistol").settings.map(func(i: Dictionary) -> String: return lab.where("Pistol", i["name"])).filter(func(w: String) -> bool: return w.contains("\nset to "))
	_check("lab: `where` names a weapon's own file (%d of the pistol's settings)" % in_its_file.size(),
		in_its_file.size() > 5 and in_its_file.all(func(w: String) -> bool: return w.contains(" in " + pistol.resource_path.trim_prefix("res://"))), in_its_file.slice(0, 3))
	# ...and one that no file sets: the heal flask's own script does, as it's made; the run or the arena, in a fight.
	var in_code: String = lab.where("Heal flask", "charges_max")
	_check("lab: `where` says when it's code that sets a number, not a scene",
		in_code.contains("\nset to 3 in code: scripts/items/heal_flask.gd"), in_code)
	# In the main menu there's no player and no section of one.
	var sections: Dictionary = lab._sections
	var you = lab._player
	lab._sections = {}
	lab._player = null
	lab.console.cmd_god()   # (it used to stop on an error)
	var nothing: Variant = lab.current_value("Player", "invulnerable")
	lab._sections = sections
	lab._player = you
	_check("lab: with no player there, a setting has no value and the console's `god` changes nothing", nothing == null and not lab.is_changed("Player", "invulnerable"), nothing)


func _stale_checks() -> void:
	_broken_tuning_checks()
	var lab = root.get_node("Lab")
	var saved: Dictionary = lab._overrides.duplicate(true)
	lab._overrides = {"Player": {"zz_renamed_knob": 1.0, "run_speed": 9.0}, "SOME FIGHTER: stats": {"max_health": 900.0}, "Gone section": {"zz_other": 1}}
	var st: Array = lab.stale_keys()
	st.sort()
	var flagged: bool = st == ["Gone section/zz_other", "Player/zz_renamed_knob"]
	var dropped: int = lab.drop_stale()
	var kept: bool = lab._overrides == {"Player": {"run_speed": 9.0}, "SOME FIGHTER: stats": {"max_health": 900.0}}
	lab._overrides = saved
	# Your own tuning (what you play now, and every preset: MAIN) loaded as the Lab loads it: every value still reaches a setting.
	var bad_presets := []
	var files := [lab.active_path] if FileAccess.file_exists(lab.active_path) else []
	for f in DirAccess.get_files_at(lab.preset_folder):
		if f.ends_with(".json"):
			files.append(lab.preset_folder + "/" + f)
	for path: String in files:
		var saved_there: Dictionary = TuningFiles.read_tuning(path)
		var dead: Array = lab.stale_keys(saved_there) + _saved_in_the_wrong_section(saved_there)
		if not dead.is_empty():
			bad_presets.append([path.get_file(), dead])
	# Every old name the migrations know: nothing in the game has it anymore (a step on a living name would run at every start), and
	# what was saved under it arrives in settings that are there.
	var astray := []
	for old: String in TuningMigrations.MOVED:
		var arrived: Dictionary = TuningMigrations.carry_over({old.get_slice("/", 0): {old.get_slice("/", 1): 1.0}})
		if not lab.setting_info(old.get_slice("/", 0), old.get_slice("/", 1)).is_empty() or arrived.is_empty():
			astray.append(old)
		for s: String in arrived:
			for k: String in arrived[s]:
				if lab.setting_info(s, k).is_empty():
					astray.append("%s -> %s/%s" % [old, s, k])
	for old: String in TuningMigrations.MOVED_SECTIONS:
		if lab.has_section(old) or not lab.has_section(TuningMigrations.MOVED_SECTIONS[old]):
			astray.append(old)
	for old: String in TuningMigrations.GONE:
		if not lab.setting_info(old.get_slice("/", 0), old.get_slice("/", 1)).is_empty():
			astray.append(old)
	_check("lab: a saved value in a section that has no such setting, or whose name nothing has, is found (what a renamed section leaves behind), one for an enemy that isn't here isn't",
		_saved_in_the_wrong_section({"Player": {"run_speed": 9.0, "hook_speed": 1.0}, "Swordd": {"damage": 1.0}, "Winch: move no such move": {"damage": 1.0}}) == ["Player/hook_speed", "Swordd"],
		_saved_in_the_wrong_section({"Player": {"run_speed": 9.0, "hook_speed": 1.0}, "Swordd": {"damage": 1.0}, "Winch: move no such move": {"damage": 1.0}}))
	_check("lab: what was saved under an old name (%d of them) lands on a setting that is there, and no old name is a setting today" % TuningMigrations.MOVED.size(), astray.is_empty(), astray)
	_check("lab: a saved value for a setting that is gone (the hook's Pull Time Before Swing) is left out, the rest of its section stays",
		TuningMigrations.carry_over({"Grapple": {"zip_time": 0.6, "hook_speed": 180.0}}) == {"Grapple": {"hook_speed": 180.0}} and TuningMigrations.carry_over({"Grapple": {"zip_time": 0.6}}).is_empty())
	_check("lab: stale saved values flagged (a fight not loaded here keeps its knobs), stale_drop forgets only those; your saved tuning (active.json and every preset, %d files) all still reaches a setting" % files.size(),
		flagged and dropped == 2 and kept and bad_presets.is_empty(), [st, dropped, kept, bad_presets])


# The saved values whose section is here but has no such setting ("Section/setting"), and the sections with a name nothing has: not
# here, not in the layout, not an enemy's. (Lab.stale_keys only asks if a setting with that name is made anywhere.)
func _saved_in_the_wrong_section(tuning: Dictionary) -> Array:
	var lab = root.get_node("Lab")
	var tabs = load("res://scripts/lab/lab_enemy_tabs.gd")
	var enemies: Array = (tabs.all_defs() + tabs.all_pairs()).map(func(d) -> String: return d.title)
	var out := []
	for section: String in tuning:
		if lab.has_section(section):
			for setting: String in tuning[section]:
				if lab.setting_info(section, setting).is_empty():
					out.append("%s/%s" % [section, setting])
		elif not LabLayout.places().has(section) and not enemies.has(section.get_slice(": ", 0)):
			out.append(section)
	return out


# Every file and folder the project names by its path is there: in scripts, scenes, resources, shaders, tests and tools, in
# comments too. (A path that's wrong mostly fails quietly: an empty arena, an enemy without its Lab tab.)
func _path_checks() -> void:
	const MADE := ["res://build_info.json", "res://main_tuning.json", "res://lab_docs.json"]   # (made by the export: addons/build_stamp)
	const PER_PC := ["res://lab", "res://.git", "res://lab/runs", "res://lab/startup"]
	const NOT_REAL := ["res://x.tscn", "res://scripts/x.gd", "res://planted.gd"]   # (made-up names some checks use)
	var rx := RegEx.create_from_string("res://[A-Za-z0-9_./-]*[A-Za-z0-9_](?=(.{0,3}))")
	var gone := {}
	var files := 0
	var named := 0
	var todo := ["res://scripts", "res://scenes", "res://resources", "res://assets", "res://dialogue", "res://tests", "res://tools", "res://addons/build_stamp"]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		for d: String in DirAccess.get_directories_at(dir):
			if not d in ["_scratch", "node_modules"]:
				todo.append(dir + "/" + d)
		for f: String in DirAccess.get_files_at(dir):
			if not f.get_extension() in ["gd", "tscn", "tres", "gdshader", "gdshaderinc", "dialogue", "js", "sh", "cfg"] or f.begins_with("_probe_"):
				continue
			files += 1
			for m: RegExMatch in rx.search_all(FileAccess.get_file_as_string(dir + "/" + f)):
				var path := m.get_string()
				var next := m.get_string(1)
				if next.left(1) in ["%", "*", "<", "$"] or next in ['" +', '"+ '] or next.left(2) == '"\\' or path.ends_with("_") or path in MADE or path in NOT_REAL or PER_PC.any(func(p: String) -> bool: return path == p or path.begins_with(p + "/")):
					continue   # (put together from parts, made elsewhere, or not on every PC)
				named += 1
				if not (FileAccess.file_exists(path) or ResourceLoader.exists(path) or DirAccess.dir_exists_absolute(path)):
					gone[path] = dir.trim_prefix("res://") + "/" + f
	_check("paths: every file the project names by its path is there (%d names in %d files)" % [named, files], gone.is_empty() and files > 900 and named > 3000, gone)
	_export_leaves_out_checks()


# An exported game has everything it asks for: nothing in it names a file (or a class made in one) that export_presets.cfg leaves
# out. The project itself runs without a word then: only the build is broken.
func _export_leaves_out_checks() -> void:
	const NOT_MISSED := ["res://assets/editor_icons", "res://tests/net/net_bots.gd"]   # (@icon: only the editor looks; LaunchOptions asks first whether it's there)
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	var filters := []
	for f: String in String(presets.get_value("preset.0", "exclude_filter", "")).split(",", false):
		filters.append("res://" + f.strip_edges())
	var left_out := func(path: String) -> bool: return filters.any(func(f: String) -> bool: return path.match(f))
	var class_line := RegEx.create_from_string("(?m)^class_name +(\\w+)")
	var made := {}   # class -> the file left out that makes it
	var going := {}   # path -> its text, less the comments
	var todo := ["res://scripts", "res://scenes", "res://resources", "res://assets", "res://dialogue", "res://prototypes", "res://tests", "res://tools", "res://addons/dialogue_manager", "res://addons/limbo_console"]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		for d: String in DirAccess.get_directories_at(dir):
			todo.append(dir + "/" + d)
		for f: String in DirAccess.get_files_at(dir):
			var path := dir + "/" + f
			if not f.get_extension() in ["gd", "tscn", "tres", "gdshader", "dialogue"]:
				continue
			var text := FileAccess.get_file_as_string(path)
			if left_out.call(path):
				for m: RegExMatch in class_line.search_all(text):
					made[m.get_string(1)] = path
			else:
				going[path] = "\n".join(Array(text.split("\n")).map(func(l: String) -> String: return l.get_slice("#", 0) if f.ends_with(".gd") else l))
	var missing := {}
	var names := RegEx.create_from_string("res://[A-Za-z0-9_./-]*[A-Za-z0-9_]")
	var of_class := RegEx.create_from_string("\\b(%s)\\b" % "|".join(made.keys())) if not made.is_empty() else null
	for path: String in going:
		for m: RegExMatch in names.search_all(going[path]):
			var it := m.get_string()
			if left_out.call(it) and not NOT_MISSED.any(func(known: String) -> bool: return it.begins_with(known)) and FileAccess.file_exists(it):
				missing[it] = path
		if path.ends_with(".gd") and of_class != null:
			for m: RegExMatch in of_class.search_all(going[path]):
				missing[made[m.get_string(1)]] = path
	_check("paths: an exported game has every file its own files ask for (%d go in, %d patterns stay out)" % [going.size(), filters.size()],
		missing.is_empty() and going.size() > 1500 and filters.size() > 8, missing)


## Every group a script or a scene of the game uses is registered in the project (Project Settings > Globals > Groups,
## with a line that says what it holds): a misspelt name finds nobody and says nothing.
func _group_name_checks() -> void:
	const MADE_AS_IT_RUNS := ["group", "g"]   # (a name put together by the code: nav_src_<id>; a list of names just above)
	var known := {}
	var no_words := []
	for p: Dictionary in ProjectSettings.get_property_list():
		var key: String = p["name"]
		if key.begins_with("global_group/"):
			known[key.trim_prefix("global_group/")] = true
			if String(ProjectSettings.get_setting(key)).length() < 8:
				no_words.append(key)
	var call := RegEx.create_from_string("(?:add_to|is_in|nodes_in|node_in|remove_from|count_in|call)_group\\(\\s*(&?\"([^\"]+)\"|[A-Za-z_.]+)")
	var named := RegEx.create_from_string("const (?:GROUP|IN_FRONT|IN_HANDS|WATCHERS) *:?= *&?\"([^\"]+)\"")
	var placed := RegEx.create_from_string("groups=\\[([^\\]]*)\\]")
	var strangers := {}
	var uses := 0
	var todo := ["res://scripts", "res://scenes"]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		for d: String in DirAccess.get_directories_at(dir):
			todo.append(dir + "/" + d)
		for f: String in DirAccess.get_files_at(dir):
			var names := []
			if f.ends_with(".gd"):
				var code := FileAccess.get_file_as_string(dir + "/" + f)
				for m: RegExMatch in call.search_all(code):
					if m.get_string(2) != "":
						names.append(m.get_string(2))
					elif not (m.get_string(1).get_slice(".", m.get_string(1).get_slice_count(".") - 1) in ["GROUP", "IN_FRONT", "IN_HANDS", "WATCHERS"] or m.get_string(1) in MADE_AS_IT_RUNS):
						names.append(m.get_string(1) + " (a const this check doesn't know)")
				for m: RegExMatch in named.search_all(code):
					names.append(m.get_string(1))
			elif f.ends_with(".tscn"):
				for m: RegExMatch in placed.search_all(FileAccess.get_file_as_string(dir + "/" + f)):
					for g: String in m.get_string(1).split(",", false):
						names.append(g.strip_edges().trim_prefix("\"").trim_suffix("\""))
			for g: String in names:
				uses += 1
				if not known.has(g):
					strangers[g] = f
	_check("groups: every group a script or a scene uses is in the project's list, with a line about it (%d uses, %d groups)" % [uses, known.size()],
		strangers.is_empty() and no_words.is_empty() and uses > 150 and known.size() > 40, [strangers, no_words])


func _compile_checks() -> void:
	var scripts := _files_in("res://scripts", ".gd", 300)
	var bad := Array(scripts).filter(func(path: String) -> bool:
		var s: Script = load(path)
		return s == null or not s.can_instantiate())
	_check("compile: every game script compiles (%d), even ones no test loads" % scripts.size(), bad.is_empty(), bad)
	_dead_code_checks(scripts)
	# Every material file lives under assets/materials/ (world ones at its top, the rest in folders).
	var mats: Array = (Array(_files_in("res://scenes", ".tres", 0)) + Array(_files_in("res://resources", ".tres", 200)) + Array(_files_in("res://assets", ".tres", 50))).filter(
		func(path: String) -> bool: return FileAccess.get_file_as_string(path).get_slice("\n", 0).contains("Material"))
	var strays := mats.filter(func(path: String) -> bool: return not path.begins_with("res://assets/materials/"))
	_check("tidy: every material file (%d) is under assets/materials/" % mats.size(), strays.is_empty() and mats.size() > 50, strays)
	# Godot 4.8: an exported "x: PackedStringArray = []" loads empty in the editor, and saving the
	# file then deletes its values (it wiped the skies' events, 2026-12-15). Write ":= PackedStringArray()".
	var wiped := []
	var wipe_rx := RegEx.create_from_string("(?m)^@export.*: *Packed\\w+ *= *\\[.*$")
	for path in scripts:
		for m: RegExMatch in wipe_rx.search_all(FileAccess.get_file_as_string(path)):
			wiped.append(path.get_file() + ": " + m.get_string().left(60))
	_check("tidy: no exported packed array starts as [] (the editor would wipe its saved values)", wiped.is_empty(), wiped)
	# Every sky's rare events are real ones (a wrong name would only show minutes into a visit), and the editor offers just those.
	var known: Dictionary = root.get_node("Skies").EVENTS
	var skies_with := {}
	var offered: Array = []
	for file: String in ResourceLoader.list_directory("res://resources/skies"):
		var sky: Resource = load("res://resources/skies/" + file)
		if not sky.events.is_empty():
			skies_with[file.get_basename()] = Array(sky.events)
		offered = sky.get_property_list().filter(func(p: Dictionary) -> bool: return p["name"] == "events").map(func(p: Dictionary) -> String: return p["hint_string"])
	_check("skies: the worlds with rare sky events still have them, every name a real one, all of them on offer in the editor",
		skies_with.has_all(["drift", "furnace", "hollow_city", "wrong_place"]) and skies_with.values().all(func(e: Array) -> bool: return known.has_all(e))
		and offered.size() == 1 and offered[0].ends_with(":" + ",".join(known.keys())), [skies_with, offered])


## What only the tests ask (is it so? how many?) or need to start and stop something themselves. Anything else that only the
## tests call is left over: it goes.
const FOR_TESTS := ["row_count", "since_on", "since_off", "shown_key", "search_for", "lit_open", "tickets_taken", "start_now", "has_id", "disarm",
	"unknown_hit", "unknown_weapon", "entry_titles", "current_text", "tab_of", "outline_active", "toon_count", "default_of", "can_afford", "get_ability",
	"is_ready", "_view_visible", "_muffled", "sweet_spot"]


# Every function and const in scripts/ is named somewhere besides its own line: in a script, a scene, a resource or a dialogue.
# What a comment says about it doesn't count. What Godot calls by itself is skipped.
func _dead_code_checks(scripts: PackedStringArray) -> void:
	var in_game := {}    # word -> how often
	var in_tests := {}
	var word_rx := RegEx.create_from_string("[A-Za-z_][A-Za-z0-9_]*")
	for dir: String in ["res://scripts", "res://scenes", "res://resources", "res://dialogue", "res://prototypes", "res://tests"]:   # (prototypes/: the games in the arcade use our wallet)
		var words := in_tests if dir == "res://tests" else in_game
		for ending: String in [".gd", ".tscn", ".tres", ".dialogue"]:
			for path in _files_in(dir, ending, 0):
				var text := FileAccess.get_file_as_string(path)
				for m: RegExMatch in word_rx.search_all(_without_comments(text) if ending == ".gd" else text):
					words[m.get_string()] = words.get(m.get_string(), 0) + 1
	for named: String in FOR_TESTS:   # (standing in that list isn't being used by a test)
		in_tests[named] -= 1
		if in_tests[named] == 0:
			in_tests.erase(named)
	var defs := []   # [file, name]
	var defined := {}
	var def_rx := RegEx.create_from_string("(?m)^(?:static )?(?:func|const) ([A-Za-z_][A-Za-z0-9_]*)\\b")
	for path in scripts:
		for m: RegExMatch in def_rx.search_all(FileAccess.get_file_as_string(path)):
			defs.append([path.get_file(), m.get_string(1)])
			defined[m.get_string(1)] = defined.get(m.get_string(1), 0) + 1
	var callbacks := ["_ready", "_process", "_physics_process", "_input", "_unhandled_input", "_init", "_enter_tree", "_exit_tree",
		"_notification", "_draw", "_gui_input", "_get_property_list", "_get", "_set", "_to_string", "_validate_property",
		"_get_configuration_warnings", "_create_mesh_array", "_log_message", "_log_error", "_run", "_initialize", "_finalize", "_shortcut_input", "_unhandled_key_input"]
	var unused := defs.filter(func(d: Array) -> bool: return not callbacks.has(d[1]) and in_game.get(d[1], 0) <= defined[d[1]])
	var dead := unused.filter(func(d: Array) -> bool: return not in_tests.has(d[1])).map(func(d: Array) -> String: return "%s: %s" % d)
	var tests_only := unused.filter(func(d: Array) -> bool: return in_tests.has(d[1]) and not FOR_TESTS.has(d[1])).map(func(d: Array) -> String: return "%s: %s" % d)
	_check("tidy: no dead functions or consts (every one of %d in scripts/ is used somewhere)" % defs.size(), dead.is_empty() and defs.size() > 1000, dead)
	_check("tidy: nothing in scripts/ is there only for the tests, but for what FOR_TESTS names", tests_only.is_empty() and FOR_TESTS.all(func(n: String) -> bool: return defined.has(n)), tests_only)


# A script's text without what its comments say (a # inside a string stays).
func _without_comments(text: String) -> String:
	return RegEx.create_from_string("(\"(?:\\\\.|[^\"\\\\\\n])*\"|'(?:\\\\.|[^'\\\\\\n])*')|#[^\\n]*").sub(text, "$1", true)


# Every script that writes a file asks first whether it's a test that runs (SafeFile.scripted_run, keeps_fights): a new save
# that forgets it would write over the owner's own at the next test.
func _save_guard_checks() -> void:
	const WRITES_FOR_OTHERS := ["safe_file.gd", "tuning_files.gd", "whole.gd"]   # (SafeFile itself; the Lab's files: the Lab asks; a level part baked by a tool)
	var writes := RegEx.create_from_string("FileAccess\\.open\\(.*WRITE|SafeFile\\.write_text\\(|ResourceSaver\\.save\\(|ConfigFile\\.new\\(")
	var writers := Array(_files_in("res://scripts", ".gd", 300)).filter(func(path: String) -> bool: return writes.search(_without_comments(FileAccess.get_file_as_string(path))) != null)
	var forgot := writers.filter(func(path: String) -> bool:
		var text := _without_comments(FileAccess.get_file_as_string(path))
		return not WRITES_FOR_OTHERS.has(path.get_file()) and not text.contains("SafeFile.scripted_run()") and not text.contains("SafeFile.keeps_fights("))
	_check("saves: every script that writes a file leaves yours alone in a test run", forgot.is_empty() and writers.size() >= 8, [forgot, writers.size()])


func _save_file_checks() -> void:
	var p := "user://_smoke_safe.json"
	_smoke_saves_gone()
	SafeFile.write_text(p, "{\"a\": 1}")
	var wrote: bool = SafeFile.write_text(p, "{\"a\": 2}")
	var back: Variant = SafeFile.read_json(p)
	_check("saves: a save replaces the old file whole, no temp file left", wrote and back is Dictionary and int(back["a"]) == 2 and not FileAccess.file_exists(p + ".tmp"), back)
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string("{\"a\": 2, cut off mid-wri")
	f.close()
	var t0 := int(Time.get_unix_time_from_system())
	var broken: Variant = SafeFile.read_json(p)
	var kept: Array = Array(DirAccess.get_files_at("user://")).filter(func(n: String) -> bool: return n.begins_with("_smoke_safe.json.broken-") and int(n.get_slice("-", 1)) >= t0)
	_check("saves: a file that won't read comes back empty but is kept aside, not written over", broken == null and kept.size() == 1, kept)
	DirAccess.rename_absolute("user://" + kept[0], p + ".broken-1")   # (as if kept long ago: a new copy would get another name)
	SafeFile.read_json(p)
	var copies: Array = Array(DirAccess.get_files_at("user://")).filter(func(n: String) -> bool: return n.begins_with("_smoke_safe.json.broken-"))
	_check("saves: the same damaged file read again isn't copied again", copies == ["_smoke_safe.json.broken-1"], copies)
	# Stopped right between taking the old file away and swapping the new one in: the new one is read.
	SafeFile.write_text(p, "{\"a\": 3}")
	DirAccess.rename_absolute(p, p + ".tmp")
	var late: Variant = SafeFile.read_json(p)
	_smoke_saves_gone()
	_check("saves: a save cut off between the old file and the new one gives the new one; no file at all gives nothing",
		late is Dictionary and int(late["a"]) == 3 and SafeFile.read_json(p) == null, late)
	_cut_off_checks(p)
	# Your coins: the same safe writing (a wallet that wouldn't read used to be 0 coins, and the next coin wrote that over it).
	var w = root.get_node("Wallet")
	var was := [w.path, w._save_file, w.coins]
	w.path = p
	w._save_file = true
	w.coins = 41
	w.earn(1)
	w.coins = 0
	w._read()
	var coins_back: int = w.coins
	f = FileAccess.open(p, FileAccess.WRITE)
	f.store_string("{\"coins\": 42")
	f.close()
	w._read()
	w.earn(1)
	var old_kept: Array = Array(DirAccess.get_files_at("user://")).filter(func(n: String) -> bool:
		return n.begins_with("_smoke_safe.json.broken-") and FileAccess.get_file_as_string("user://" + n) == "{\"coins\": 42")
	w.path = was[0]
	w._save_file = was[1]
	w.coins = was[2]
	_smoke_saves_gone()
	_check("saves: your coins read back as saved; a wallet file that won't read is kept aside before the next coin is written", coins_back == 42 and old_kept.size() == 1, [coins_back, old_kept])


# The same cut-off save for everything that looks for its file by itself: your fight records, the style moves you found, the Lab's
# numbers. Only p.tmp is there.
func _cut_off_checks(p: String) -> void:
	var cut_off := func(data: Dictionary) -> void:
		SafeFile.write_text(p, JSON.stringify(data))
		DirAccess.rename_absolute(p, p + ".tmp")
	var Records = load("res://scripts/enemies/arena/fight_records.gd")
	var Found = load("res://scripts/style/style_found.gd")
	var records_were := [Records.path, Records.all, Records.loaded]
	var found_was := [Found.path, Found._ids, Found._loaded]
	cut_off.call({"res://x.tscn": {"tries": 465}})
	Records.path = p
	Records.forget()
	var tries: int = int(Records.of("res://x.tscn")["tries"])
	Records.path = records_were[0]
	Records.all = records_were[1]
	Records.loaded = records_were[2]
	cut_off.call({"some_move": true})
	Found.use_file(p)
	var knows: bool = Found.is_found(&"some_move") and not Found.is_found(&"another_move")
	Found.path = found_was[0]
	Found._ids = found_was[1]
	Found._loaded = found_was[2]
	var yours := {"Player": {"run_speed": 77.0}}
	cut_off.call(yours)
	var tuning := [TuningFiles.starting_tuning(p, root.get_node("Lab").preset_folder), TuningFiles.read_tuning(p), TuningFiles.reads(p)]
	_smoke_saves_gone()
	_check("saves: a save cut off gives back your fight records, the style moves you found and the Lab's numbers too",
		tries == 465 and knows and tuning == [yours, yours, true] and not TuningFiles.reads(p), [tries, knows, tuning])


func _smoke_saves_gone() -> void:
	for n: String in DirAccess.get_files_at("user://"):
		if n.begins_with("_smoke_safe.json") or n.begins_with("_smoke_settings.cfg"):
			DirAccess.remove_absolute("user://" + n)


## Settings on disk (tests normally never save: --lab-defaults): only what the player picked
## is written; it reads back as picked; Defaults erases it from the file (the setting follows the
## game's default again); the wheel and kept things live beside it and Defaults leaves them.
func _settings_file_checks() -> void:
	var S = root.get_node("Settings")
	var defs: Array = load("res://scripts/settings/setting_defs.gd").LIST
	var d = null
	for x in defs:
		if x.kind == 1 and not x.reset_keeps:   # (a switch Defaults resets)
			d = x
			break
	if d == null:
		_check("settings file: there is a switch setting to try", false)
		return
	var keep := [S.path, S._save_file, S.values.duplicate(), S._saved_keys.duplicate(), S._wheel.duplicate(), S._wheel_loaded, S._kept.duplicate()]
	var p := "user://_smoke_settings.cfg"
	DirAccess.remove_absolute(p)
	S.path = p
	S._save_file = true
	var flipped: bool = not bool(d.start_value())
	S.set_value(d.id, flipped)
	S.set_wheel([1, 2, -1])
	S.keep("smoke", 7)
	S._flush()
	var cfg := ConfigFile.new()
	cfg.load(p)
	var only_picked: bool = cfg.get_section_keys("settings") == PackedStringArray([d.id]) and bool(cfg.get_value("settings", d.id)) == flipped
	S.values[d.id] = d.start_value()   # (as a fresh start: then read the file)
	S._saved_keys.clear()
	S._read()
	var read_back: bool = S.values[d.id] == flipped and S.picked(d.id)
	S.reset()
	S._flush()
	cfg = ConfigFile.new()
	cfg.load(p)
	var erased: bool = not cfg.has_section_key("settings", d.id) and not S.picked(d.id)
	var beside: bool = cfg.get_value("loadout", "wheel", []) == [1, 2, -1] and int(cfg.get_value("kept", "smoke", 0)) == 7
	# A damaged file (its end cut off): the next save keeps what it could read, and the whole damaged file beside it.
	var cut := FileAccess.open(p, FileAccess.WRITE)
	cut.store_string("[kept]\n\nsmoke=7\n\n[loadout]\n\nwheel=[1, 2")
	cut.close()
	_expect_errors(["ConfigFile parse error at user://_smoke_settings.cfg"])
	S.keep("smoke_2", 8)
	_expect_no_errors()
	cfg = ConfigFile.new()
	cfg.load(p)
	var whole := Array(DirAccess.get_files_at("user://")).filter(func(n: String) -> bool: return n.begins_with("_smoke_settings.cfg.broken-"))
	_check("settings file: a damaged one loses nothing: what still reads stays, and a copy of it is kept aside",
		int(cfg.get_value("kept", "smoke", 0)) == 7 and int(cfg.get_value("kept", "smoke_2", 0)) == 8 and whole.size() == 1 and FileAccess.get_file_as_string("user://" + whole[0]).ends_with("wheel=[1, 2"), whole)
	_smoke_saves_gone()
	S.path = keep[0]
	S._save_file = keep[1]
	S.values = keep[2]
	S._saved_keys = keep[3]
	S._wheel = keep[4]
	S._wheel_loaded = keep[5]
	S._kept = keep[6]
	for x in defs:
		S._push(x)
	_check("settings file: only what you picked is saved (%s), it reads back as picked, Defaults erases it; the wheel and kept things stay beside it" % d.id,
		only_picked and read_back and erased and beside, [only_picked, read_back, erased, beside])


## The Lab opened after an enemy kind left (the user, 2026-12-17: "check my last game, and the error": in THE THROAT,
## the Lab left on Hits & kills, after dying): taking its old tabs away moved it onto the next one, Enemies, which it then
## filled with enemies that were gone (an error for each). Now nothing but the shown tab gets filled.
func _lab_gone_enemy_checks() -> void:
	var M = load("res://scripts/game/modes.gd")
	await _switch_mode(M.id_for_key("throat"), 60)
	while root.get_node("Transition").busy():
		await process_frame
	var lab = root.get_node("Lab")
	var p = get_first_node_in_group("player")
	lab.open()
	await _frames(2)
	var hits: int = range(lab.panel.tabs.get_tab_count()).filter(func(i: int) -> bool: return lab.panel.tabs.get_tab_title(i) == "Hits & kills")[0]
	var enemies_next: bool = lab.panel.tabs.get_tab_title(hits + 1) == "Enemies"
	lab.panel.tabs.current_tab = hits
	lab.close()
	lab.bind_fight()   # (a new fight: the Lab, opened again, fills only the tab you were on)
	await _frames(3)
	lab.open()
	await _frames(2)
	lab.close()
	var had: bool = lab.has_section("Family Reunion")
	for f in p.get_tree().get_nodes_in_group("fighters"):
		if f.def != null and f.def.title == "Family Reunion":
			f.health.take_damage(1e6, f.global_position)
	await _frames(240)
	var gone: bool = not lab.has_section("Family Reunion") and (lab.enemy_tabs.stale or lab.panel.out_of_date)   # (its tabs are built anew as it opens)
	var before: Array = lab.panel._pages.map(func(page) -> bool: return page.is_filled)
	var caught := _ErrorCount.new()
	OS.add_logger(caught)
	lab.open()
	await _frames(2)
	OS.remove_logger(caught)
	var after: Array = lab.panel._pages.map(func(page) -> bool: return page.is_filled)
	var shown: String = lab.panel.tabs.get_tab_title(lab.panel.tabs.current_tab)
	lab.close()
	_check("Lab: opened after an enemy kind left, with the Lab on Hits & kills (Enemies next): no errors, and only that tab is filled, none with what's gone",
		enemies_next and had and gone and not before[0] and caught.n == 0 and shown == "Hits & kills" and after.count(true) == 1 and after[hits], [enemies_next, had, gone, before, caught.n, after, shown])
	await _lab_retry_checks(M.id_for_key("beast"))


## A fight started again is a new arena with new jump pads and updrafts: they have your numbers, and the Lab still sets them. What a fight
## does to you for its own sake (no respawning in it) is not your setting: the Lab shows yours, and yours doesn't get you out of a death.
func _lab_retry_checks(beast: int) -> void:
	await _switch_mode(beast, 20)
	await _countdown_over()
	var lab = root.get_node("Lab")
	var run = get_first_node_in_group("run")
	var numbers := func(kind: String, setting: String) -> Array:   # (a Breath is an Updraft with a page of its own)
		return run.fight.find_children("*", kind, true, false).filter(func(n: Node) -> bool: return n.lab_section in ["Updrafts", "Jump pads"]).map(func(n: Node) -> float: return n.get(setting))
	var own: Array = numbers.call("Updraft", "lift_speed")
	lab.set_value("Updrafts", "lift_speed", 40.0)
	lab.set_value("Jump pads", "power_scale", 2.0)
	var first = run.fight
	run.fight.retry()
	await _frames(10)
	var caught := _ErrorCount.new()   # (what the Lab knew of the old arena is gone)
	OS.add_logger(caught)
	var kept: Array = numbers.call("Updraft", "lift_speed") + numbers.call("JumpPad", "power_scale")
	lab.set_value("Updrafts", "lift_speed", 25.0)
	var live: Array = numbers.call("Updraft", "lift_speed")
	var saved: Dictionary = lab.tuning_of("Updrafts").duplicate()
	lab.set_value("Updrafts", "lift_speed", null)
	lab.set_value("Jump pads", "power_scale", null)
	var back: Array = numbers.call("Updraft", "lift_speed")
	OS.remove_logger(caught)
	_check("Lab: a fight started again keeps your numbers on its new jump pads and updrafts, and the Lab still sets them, saves them and puts them back",
		run.fight != first and own.size() >= 1 and kept.count(40.0) == own.size() and kept.count(2.0) == kept.size() - own.size() and kept.has(2.0) and live.all(func(v: float) -> bool: return v == 25.0)
		and saved == {"lift_speed": 25.0} and back == own and caught.n == 0, [own, kept, live, saved, back, caught.n])
	# The routes the Lab shows: the beast after you, on its way.
	var f = run.fight.main_fighter()
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	f.brain_on = true
	f.notice()
	var its_way: bool = await _until(func() -> bool: return lab.viz.routes().has(f.mover.nav), 240)
	_check("Lab: Show Enemy Routes has the way of an enemy that comes after you", its_way, [f.situation, f.mover.nav.path, lab.viz.routes().size()])
	f.brain_on = false
	var shows: Variant = lab.default_value("Player", "respawn_on_death")
	lab.set_value("Player", "respawn_on_death", true)
	await _mode_back(10)
	await _switch_mode(beast, 20)   # (the same place, loaded anew)
	await _countdown_over()
	run = get_first_node_in_group("run")
	player = get_first_node_in_group("player")
	player.invulnerable = false
	player.take_hit(player.max_health * 50.0, Vector3.FORWARD, "test")
	await _frames(3)
	_check("Lab: in a fight Respawn On Death shows your own setting, not what the fight does; on, a fight still ends with your death",
		shows == true and run.fight.lost and player.health <= 0.0 and player.process_mode == Node.PROCESS_MODE_DISABLED, [shows, run.fight.lost, player.health, player.process_mode])
	lab.set_value("Player", "respawn_on_death", null)
