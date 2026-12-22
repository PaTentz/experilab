extends SceneTree
## Smoke test, part: Shared helpers and the run's bookkeeping (_check, _frames, _put, ...).
## (A chain: each part extends the one before; tests/smoke_test.gd runs them all.)
## Untyped on purpose, like the runner: naming a game class that uses an autoload breaks the compile.


var BARREL = load("res://resources/fx/explosions/barrel_explosion.tres")   ## how a barrel explodes (the tests' explosion)
var _fails := 0
## Pass `-- --only=argosy,shrike` to run just those sections (the setup checks always run), and
## `-- --times` to print how long each section took (wall clock), slowest first, at the end.
## `-- --skip=park,vertigo` runs every section but those, and `-- --quiet-setup` leaves out the
## setup checks' PASS lines (a FAIL still shows): run_smoke.sh uses both to run the sections
## in a few processes at once, each doing the setup, only one printing it.
var _only: PackedStringArray = []
var _skip: PackedStringArray = []
var _times := {}
var _lap_ms := Time.get_ticks_msec()
var _print_times := false
var _quiet := false
var _record_traces := false   ## --record-traces: the move traces are saved anew (after a deliberate change to a move)
var _args_read := false


func _read_args() -> void:
	if _args_read:
		return
	_args_read = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			_only.append_array(a.trim_prefix("--only=").split(","))
		elif a.begins_with("--skip="):
			_skip.append_array(a.trim_prefix("--skip=").split(","))
		_print_times = _print_times or a == "--times"
		_quiet = _quiet or a == "--quiet-setup"
		_record_traces = _record_traces or a == "--record-traces"


## Every name given to --only and --skip (and the runner's own lists) must be a section: a typo would test nothing and
## still say PASS. Returns the ones that aren't.
func _unknown_names(sections: PackedStringArray, more: Array) -> PackedStringArray:
	_read_args()
	var out := PackedStringArray()
	for s: String in Array(_only) + Array(_skip) + more:
		if not sections.has(s) and not out.has(s):
			out.append(s)
	return out


func _want(section: String) -> bool:
	_read_args()
	if _times.is_empty():
		_lap("setup")
	return (_only.is_empty() or section in _only) and not section in _skip


func _lap(section: String) -> void:
	var now := Time.get_ticks_msec()
	_times[section] = now - _lap_ms
	_lap_ms = now


func _check(label: String, ok: bool, detail: Variant = "") -> void:
	_read_args()
	if ok and _quiet and _times.is_empty():   # a setup check, and another process prints those
		return
	print("%s  %s  %s" % ["PASS" if ok else "FAIL", label, str(detail)])
	if not ok:
		_fails += 1


## For pictures: the user's own tuning (lab/active.json, or a preset's path), loaded the way the
## Lab loads it (moved values carried). Read only: a --lab-defaults run never writes it back.
## Returns how many values it holds. Call it first: it replaces every Lab value, so a picture's own
## extras (ring always on...) go after it. Tests themselves stay at the defaults.
func _their_values(path := "") -> int:
	var lab = root.get_node("Lab")
	assert(not lab._use_files, "pictures run with --lab-defaults, so nothing is saved over")
	var here: int = lab.effective_play_mode()
	lab._overrides = TuningFiles.read_tuning(path if path != "" else lab.active_path)
	if not lab._overrides.has("Lab"):
		lab._overrides["Lab"] = {}
	lab._overrides["Lab"]["play_mode"] = here   # (you stay in the place the picture is of: no switch)
	lab._apply_all()
	var n := 0
	for s: String in lab._overrides:
		if lab._overrides[s] is Dictionary:
			n += (lab._overrides[s] as Dictionary).size()
	return n


## The game as an exe has it: the MAIN preset as every setting's default (Lab.start_from); false = the scripts'
## own numbers again. How many settings MAIN has (0: there is no MAIN here).
func _main_numbers(on: bool) -> int:
	var lab = root.get_node("Lab")
	for id: int in lab._own:   # (first what they came with, on everything the Lab ever touched: an enemy's numbers outlive its fight)
		var o: Object = instance_from_id(id)
		if o != null:
			for prop: String in lab._own[id]:
				o.set(prop, lab._own[id][prop])
	lab.start_from(_all_carried(TuningFiles.read(lab.preset_folder + "/MAIN.json")) if on else {})
	lab._apply_all()
	return lab._base.values().reduce(func(n: int, s: Dictionary) -> int: return n + s.size(), 0)


# MAIN without which weapons are switched off in it: a check that asks for the rifle must hold the rifle, not
# whatever is left (the user switches weapons on and off as they tune). The same for the glint: a check that guards as it
# glints must have one. A check that runs on a wall needs the wall-run on, and one that throws the player about by his speed, no key
# held, needs him not to stop dead (Instant Ground / Air Control; those have their own checks: instant).
func _all_carried(main: Dictionary) -> Dictionary:
	var out := main.duplicate(true)
	for s: String in out:
		if out[s] is Dictionary:
			(out[s] as Dictionary).erase("in_loadout")
	for prop: String in ["glint", "parry_attacks", "can_parry"]:
		(out.get("Melee", {}) as Dictionary).erase(prop)
	(out.get("Wall-run", {}) as Dictionary).erase("wallrun_enabled")
	for prop: String in ["instant_ground", "instant_air"]:
		(out.get("Player", {}) as Dictionary).erase(prop)
	return out


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## Wait until `ready_now` says so (checked every physics frame), at most `cap` frames: true if
## it did. Wait on what a check is waiting for, not a fixed time (faster, and no guessing).
func _until(ready_now: Callable, cap := 400) -> bool:
	for i in cap:
		if ready_now.call():
			return true
		await physics_frame
	return ready_now.call()


func _tap_jump() -> void:
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")


func _put(player, pos: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func _clear(group: String) -> void:
	for n in get_nodes_in_group(group):
		n.queue_free()


## Static box on the world layer, for mechanic tests away from the arena.
func _test_box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.add_to_group("test_boxes")   # (the reset between sections clears any left over)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	root.add_child(body)
	body.global_position = pos
	return body


## Hit-stop runs on real time; uncapped headless frames would all land inside it.
func _hitstop_over() -> void:
	while Engine.time_scale < 1.0:
		await process_frame


func _gd_files(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and d != "addons":
			_gd_files(dir.path_join(d), out)


func _script_members(path: String) -> Dictionary:
	var out := {}
	var s: Script = load(path)
	var native := s.get_instance_base_type()
	while s != null:
		for p in s.get_script_property_list():
			out[p.name] = true
		for m in s.get_script_method_list():
			out[m.name] = true
		for sg in s.get_script_signal_list():
			out[sg.name] = true
		for k in s.get_script_constant_map():
			out[k] = true
		s = s.get_base_script()
	for p in ClassDB.class_get_property_list(native):
		out[p.name] = true
	for m in ClassDB.class_get_method_list(native):
		out[m.name] = true
	return out


## The hub has a door to THE BLADE only (2026-12-19): this opens one
## of its sealed frames as a door to `key`'s fight, for this visit (the placed frame comes back
## on the next load, so a trip still comes back out of it). The door, hooked up like a placed one.
func _open_test_door(door_name: String, key: String) -> Node:
	var frame = current_scene.find_child(door_name, true, false)
	var door = load("res://scripts/levels/gameplay/portal.gd").new()
	door.name = door_name
	door.mode_key = key
	door.transform = frame.transform
	var parent: Node = frame.get_parent()
	parent.remove_child(frame)
	frame.free()
	parent.add_child(door)
	var run = get_first_node_in_group("run")
	door.connect("entered_door", run._on_door.bind(door))
	return door


## Use a hub's fight door and wait for the fight scene.
func _door_enter(door_name: String) -> bool:
	var door = current_scene.find_child(door_name, true, false)
	get_first_node_in_group("player").invulnerable = true
	var used: bool = await _use_door(door)
	await _frames(10)
	get_first_node_in_group("player").invulnerable = true
	return used


## A fight's 3-2-1 still going: skip to GO (you can't do anything but look during it).
func _countdown_over() -> void:
	var r = get_first_node_in_group("run")
	if r != null and r.state == r.State.WARMUP:
		r.warmup_left = 0.0
		await _frames(2)


## Stand in front of a door looking at it and press interact (E). False if it wasn't the
## thing in reach (no prompt).
func _use_door(door) -> bool:
	await _countdown_over()   # (hands are off during a fight's 3-2-1)
	door._armed = 0.0
	var player = get_first_node_in_group("player")
	_put(player, door.global_position + door.global_basis.z * 2.0 + Vector3.UP * 0.1)
	player.rotation.y = door.exit_yaw() + PI
	player.head.rotation.x = 0.0
	await _frames(3)
	var ok: bool = player.interactor.current == door and player.interactor.prompt() != ""
	var ev := InputEventAction.new()
	ev.action = "interact"
	ev.pressed = true
	player.interactor._unhandled_input(ev)
	return ok


func Combat_center(n) -> Vector3:
	return _combat().center(n)


## A kit fighter for a test, brain off: the test dummy (or `scene`), in the root (or `parent`),
## at `at`. `def_values` are set on its own copy of its def (the file is shared).
func _spawn_fighter(at: Vector3, def_values := {}, scene := "res://scenes/enemies/test_dummy.tscn", parent: Node = null):
	var f = load(scene).instantiate()
	if not def_values.is_empty():
		f.def = f.def.duplicate()
		for k: String in def_values:
			f.def.set(k, def_values[k])
	f.brain_on = false
	(parent if parent != null else root).add_child(f)
	f.global_position = at
	return f


## Switch the game to a mode (as the Lab's PLAY menu does) and let it load; returns the new player.
func _switch_mode(mode: int, frames := 12):
	root.get_node("Lab").set_value("Lab", "play_mode", mode)
	await _frames(frames)
	var player = get_first_node_in_group("player")
	_test_gun(player)
	return player


## You start with the sword; the tests start with the hand cannon in hand: most are about shooting or about what
## enemies do when a gun is aimed at them (the sword ones pick the sword themselves).
func _test_gun(player) -> void:
	if player != null:   # (what you held comes with you into a new place: whatever that was)
		player.arsenal.set_weapon(Weapons.slot_of(&"pistol"))


## Back to the mode the tests start in.
func _mode_back(frames := 5) -> void:
	root.get_node("Lab").set_value("Lab", "play_mode", null)
	await _frames(frames)


## Point the player's view at a world point.
func _aim_at(player, at: Vector3) -> void:
	var d: Vector3 = at - player.head.global_position   # the camera rig trails a frame behind a teleport
	player.rotation.y = atan2(-d.x, -d.z)
	player.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


## Switch the gun in hand and wait out the swap.
func _hold_weapon(player, w: int, pin: Node3D = null) -> void:
	await _hitstop_over()
	player.arsenal.switch_to(w)
	for i in 120:
		if player.arsenal.weapon == w and not player.arsenal.swapping:
			break
		await physics_frame
	await _frames(5)
	if pin != null:   # (it turns to face you while it waits: put it back)
		pin.rotation.y = 0.0
		pin.velocity = Vector3.ZERO


## The Combat helpers, loaded by path: combat.gd reads the Run, which uses autoloads, so
## naming Combat here would break this script's compile (it compiles before the autoloads).
func _combat():
	return load("res://scripts/combat/combat.gd")


## What a gun's bullets do, loaded by path for the same reason.
func _gun_bullets():
	return load("res://scripts/weapons/gun/gun_bullets.gd")


## One bullet of the gun in hand, from where you like, doing `damage`.
func _fire_bullet(player, from: Vector3, dir: Vector3, damage: float) -> void:
	var s = load("res://scripts/weapons/gun/gun_shot.gd").new()
	s.damage = damage
	_gun_bullets().fire(player.gun, from, dir, s)


## What starts and changes the game (its "mode": the one being played), loaded by path for the same reason.
func _flow():
	return load("res://scripts/game/game_flow.gd")


## A player as it goes over the wire (online), loaded by path for the same reason.
func _frame():
	return load("res://scripts/net/net_frame.gd")


## Telemetry, hooked to you as a real game does (recording is off in tests: nothing is written).
## It stays bound, like the game leaves it.
func _tel():
	var tel = root.get_node("Telemetry")
	tel._bind()
	return tel


## One of this run's telemetry numbers (0 if never counted).
func _stat(key: String) -> float:
	return float(root.get_node("Telemetry")._run_stats.get(key, 0.0))


## Is this point in the air of a room cut out of rock? (The rock is only a skin that faces the air: from inside it a
## ray goes out through it, and the way back is stopped.)
func _in_the_open(space: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var seen := 0
	for way: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + way * 120.0, 1))
		if r.is_empty():
			continue
		seen += 1
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(r["position"] - way * 0.05, at, 1)).is_empty():
			return false
	return seen > 0


## The game starts with Endless Ammo; the tests start with magazines, what most weapon tests are about ("endless"
## tests it on).
func _magazines() -> void:
	root.get_node("Lab").set_value("Ammo", "endless", false)


## The Lab's tabs that show these sections, built as opening each one would. (Every tab at once, lab.panel.make_tabs(true),
## takes about 5 s: only for a check that reads them all. What is in the Lab at all is in lab.section_titles(), no tab needed.)
func _lab_tabs_of(lab: Node, sections: Array) -> void:
	if lab.panel.out_of_date:
		lab.panel._make_empty_tabs()
	for i: int in lab.panel.tabs.get_tab_count():
		if (lab.panel.tab_entries[lab.panel.tabs.get_tab_title(i)] as Array).any(func(e: String) -> bool: return sections.has(LabLayout.section_of(e))):
			lab.panel._fill_tab(i)


## Every Lab setting back to its default (magazines: see above).
func _lab_reset() -> void:
	root.get_node("Lab").reset_all()
	_magazines()
