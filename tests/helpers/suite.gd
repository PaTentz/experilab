extends RefCounted
## What every test file in tests/smoke/ is: a suite. It lists its own sections (sections()) and has what checks are written
## with: _check, _frames, _until, _put, _test_box, _spawn_fighter, _switch_mode... How to add one: tests/README.md.
##
## Suites about fighting extend FightSuite (fight_suite.gd), about a look of the whole game LookSuite (look_suite.gd), suites about moving extend MoveSuite (move_suite.gd): the same,
## with more helpers. The runner (tests/smoke_test.gd) makes one of each suite and runs the sections asked for.
## Private names of the game are read here on purpose: rename one, and look for it in tests/ too.

const Section := preload("res://tests/helpers/section.gd")

# Files more than one suite loads.
const BOOK := "res://resources/conditions/book.tres"
const PSTATE := "res://scripts/player/player_state.gd"
const SCHECK := "res://scripts/player/state_check.gd"
const STYLE_HIT := "res://scripts/combat/hit_info.gd"
const STYLE_FOUND := "res://scripts/style/style_found.gd"
const STYLE_FOUND_TMP := "user://_test_style_book.json"

var BARREL = load("res://resources/fx/explosions/barrel_explosion.tres")   ## how a barrel explodes (the tests' explosion)

var _runner   ## tests/smoke_test.gd: it is the game's SceneTree, and it keeps the score


func _init(runner) -> void:
	_runner = runner


## This file's sections, one row each: section("name", "what it checks", func() -> void: ...). They get the player and the
## scene there are as they start, put back by tests/helpers/between_sections.gd. Every suite has its own.
func sections() -> Array:
	return []


func section(name: String, about: String, checks: Callable) -> Section:
	return Section.new(name, about, checks)


# ---------------------------------------------------------------- the game, by the names a SceneTree script has for it

var tree: SceneTree:
	get: return _runner
var root: Window:
	get: return _runner.root
var current_scene: Node:
	get: return _runner.current_scene
	set(scene): _runner.current_scene = scene
var paused: bool:
	get: return _runner.paused
	set(on): _runner.paused = on
var physics_frame: Signal:
	get: return _runner.physics_frame
var process_frame: Signal:
	get: return _runner.process_frame


func get_nodes_in_group(group: StringName) -> Array[Node]:
	return _runner.get_nodes_in_group(group)


func get_first_node_in_group(group: StringName) -> Node:
	return _runner.get_first_node_in_group(group)


func create_timer(seconds: float, process_always := true, in_physics := false, ignore_time_scale := false) -> SceneTreeTimer:
	return _runner.create_timer(seconds, process_always, in_physics, ignore_time_scale)


## The player and the HUD there are now (a new mode makes new ones).
func _p():
	return get_first_node_in_group("player")


func _hud():
	return get_first_node_in_group("hud")


## What is written in a shader's file. (Its `code` is the comic's while that look is on.)
func _shader_text(path: String) -> String:
	return FileAccess.get_file_as_string(path)


# ---------------------------------------------------------------- checks

## One check: PASS or FAIL, what must be true, and the numbers behind it.
func _check(label: String, ok: bool, detail: Variant = "") -> void:
	_runner.check(label, ok, detail)


## The same for a check of many parts: `parts` says each by name ({"all five are listed": listed == 5, ...}), and a FAIL
## names the ones that aren't so. `values`: the numbers behind them, by name too.
func _check_all(label: String, parts: Dictionary, values := {}) -> void:
	var wrong := parts.keys().filter(func(part: String) -> bool: return not parts[part])
	_check(label, wrong.is_empty(), values if wrong.is_empty() else "not so: %s   %s" % [", ".join(wrong), values])


## Every file under `dir` whose name ends in `ending`. Fewer than `at_least` fails: a folder that moved away has nothing wrong in it.
func _files_in(dir: String, ending: String, at_least: int) -> PackedStringArray:
	var out := PackedStringArray()
	var todo := [dir]
	while not todo.is_empty():
		var here: String = todo.pop_back()
		for sub in DirAccess.get_directories_at(here):
			todo.append(here.path_join(sub))
		for file in DirAccess.get_files_at(here):
			if file.ends_with(ending):
				out.append(here.path_join(file))
	if out.size() < at_least:
		_check("the tests find the files they go through: %s in %s" % [ending, dir], false, "%d, and there should be %d or more" % [out.size(), at_least])
	return out


## A script's text without what its comments say (a # inside a string stays).
func _without_comments(text: String) -> String:
	return RegEx.create_from_string("(\"(?:\\\\.|[^\"\\\\\\n])*\"|'(?:\\\\.|[^'\\\\\\n])*')|#[^\\n]*").sub(text, "$1", true)


## A check that makes the game say an error on purpose names it first: `parts` are pieces of the errors' lines, as a FAIL
## shows them. Any other error still fails the section. So does a part that no error had, and forgetting _expect_no_errors().
func _expect_errors(parts: PackedStringArray) -> void:
	_runner.errors.expect(parts)


func _expect_no_errors() -> void:
	var never: PackedStringArray = _runner.errors.expect([])
	if not never.is_empty():
		_check("the errors this makes on purpose really came", false, never)


## Counts the errors and warnings while it's added (OS.add_logger). (The errors still fail the section, unless it expects them.)
class _ErrorCount extends Logger:
	var n := 0
	func _log_error(_f: String, _file: String, _line: int, _code: String, _why: String, _notify: bool, _type: int, _bt: Array) -> void:
		n += 1


## Did this section run in this process already?
func _has_run(section_name: String) -> bool:
	return _runner.times.has(section_name)


## Asked with --record-traces: recordings are saved anew instead of compared.
func _records_anew() -> bool:
	return _runner.options.record_traces


# ---------------------------------------------------------------- helpers

## For pictures: the user's own tuning (lab/active.json, or a preset's path), loaded the way the
## Lab loads it (moved values carried). Read only: a --lab-defaults run never writes it back.
## Returns how many values it holds. Call it first: it replaces every Lab value, so a picture's own
## extras (ring always on...) go after it. Tests themselves stay at the defaults. No suite uses it: a picture script
## (extends SceneTree) does, with load("res://tests/helpers/suite.gd").new(self)._their_values().
func _their_values(path := "") -> int:
	var lab = root.get_node("Lab")
	assert(not lab._use_files, "pictures run with --lab-defaults, so nothing is saved over")
	var here: int = lab.effective_play_mode()
	lab._overrides = TuningFiles.read_tuning(path if path != "" else lab.active_path)
	if not lab._overrides.has("Lab"):
		lab._overrides["Lab"] = {}
	lab._overrides["Lab"]["play_mode"] = here   # (you stay in the place the picture is of: no switch)
	lab._meant = TuningFiles.main_preset(lab.preset_folder)   # (what they changed since shows as changed)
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
# held, needs him not to stop dead (Instant Ground / Air Control; those have their own checks: instant). And one that holds a weapon holds only that one: two at
# once are switched on where they're checked.
func _all_carried(main: Dictionary) -> Dictionary:
	var out := main.duplicate(true)
	for s: String in out:
		if out[s] is Dictionary:
			(out[s] as Dictionary).erase("in_loadout")
	for prop: String in ["glint", "parry_attacks", "can_parry"]:
		(out.get("Melee", {}) as Dictionary).erase(prop)
	(out.get("Wall-run", {}) as Dictionary).erase("wallrun_enabled")
	(out.get("Switching", {}) as Dictionary).erase("two_weapons")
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


## Talk until answers show (or the talk ends). Returns the answers on screen.
func _talk_to_answers(talk) -> Array:
	for i in 400:
		if not talk.is_open:
			return []
		if talk.line != null and not talk.answers().is_empty():
			return talk.answers()
		if talk.line != null and not talk._busy:
			talk.advance()
		await process_frame
	return []


## The shots in the air, each as a Shot of its own: those that fly by the hundreds (ShotField) become that first.
func _shots() -> Array[Node]:
	ShotField.make_real(Vector3.ZERO, INF)
	return get_nodes_in_group("shots")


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
	var f = BackgroundReader.here(scene).instantiate()   # (not load(): an arcade game may be read in the background, and the two together can freeze Godot)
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


## Combat, by a short name many checks use.
func _combat():
	return load("res://scripts/combat/combat.gd")


## What a gun's bullets do.
func _gun_bullets():
	return load("res://scripts/weapons/gun/gun_bullets.gd")


## One bullet of the gun in hand, from where you like, doing `damage`.
func _fire_bullet(player, from: Vector3, dir: Vector3, damage: float) -> void:
	var s = load("res://scripts/weapons/gun/gun_shot.gd").new()
	s.damage = damage
	_gun_bullets().fire(player.gun, from, dir, s)


## What starts and changes the game (its "mode": the one being played).
func _flow():
	return load("res://scripts/game/game_flow.gd")


## A player as it goes over the wire (online).
func _frame():
	return load("res://scripts/net/net_frame.gd")


## Telemetry, hooked to you as a real game does (recording is off in tests: nothing is written).
## It stays bound, like the game leaves it.
func _tel():
	var tel = root.get_node("Telemetry")
	tel._bind()
	return tel


## Telemetry recording, as for a real player, into a folder of this process alone (others may be recording too).
func _telemetry_on():
	var tel = root.get_node("Telemetry")
	tel.dir = "user://test_runs/%d" % OS.get_process_id()
	tel.enabled = true
	return tel


## Recording off again, and what this process recorded deleted.
func _drop_recordings() -> void:
	var tel = root.get_node("Telemetry")
	tel._close()
	tel.enabled = false
	var folder := "user://test_runs/%d" % OS.get_process_id()
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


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


## The Lab's tabs that show these sections, with every row, folded or not. (Every tab at once, lab.panel.make_tabs(true),
## takes about 5 s: only for a check that reads them all. What is in the Lab at all is in lab.section_titles(), no tab needed.)
func _lab_tabs_of(lab: Node, titles: Array) -> void:
	if lab.panel.out_of_date:
		lab.panel._make_empty_tabs()
	for i: int in lab.panel.tabs.get_tab_count():
		if (lab.panel.tab_entries[lab.panel.tabs.get_tab_title(i)] as Array).any(func(e: String) -> bool: return titles.has(LabLayout.section_of(e))):
			lab.panel.fill_whole_tab(i)


## Every Lab setting back to its default (magazines: see above).
func _lab_reset() -> void:
	root.get_node("Lab").reset_all()
	_magazines()


func _rip_world() -> Node:
	return current_scene if current_scene != null else root


func _rip_list() -> Array:
	var out: Array = []
	for c in _rip_world().get_children():
		if c.get_script() == load("res://scripts/rip/rip_shard.gd") and not c.is_queued_for_deletion():
			out.append(c)
	return out


## No shards around (other sections kill enemies: they spill what they held).
func _rip_clear() -> void:
	for s in _rip_list():
		s.free()


## Guns the way they were before the redesign: they spread on the move, every one aims, the
## shotgun pushes by itself. (lab.reset_all puts them back: call it again after one.)
func _old_guns() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Loadout", "steady_on_the_move", false)
	lab.set_value("Loadout", "aim_needs_scope", false)
	lab.set_value("Loadout", "shots_push_you", true)
	for gun: Array in [["Pistol", 2], ["Assault rifle", 2], ["Shotgun", 1]]:   # (aiming comes after a gun's own abilities)
		lab.set_value(gun[0], "right_mouse", gun[1])


## A throwaway style book with every move found except `but`.
func _style_found_all(m, but := "") -> void:
	var d := {}
	for mv in m.book.moves:
		if String(mv.id) != but:
			d[String(mv.id)] = true
	var f := FileAccess.open(STYLE_FOUND_TMP, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	load(STYLE_FOUND).use_file(STYLE_FOUND_TMP)


## A level's lava field (a Liquid of the lava kind): standing in it burns you and bounces you up, and the HUD
## says LAVA! meanwhile; on an island inside it (`safe`) nothing burns and the HUD is quiet;
## it's drawn with the shared lava shader (Lab > Look > lava_shader off: the old flat
## orange; embers switch off too); the navmesh has no floor over it (walkers go round).
func _lava_field_checks(tag: String, lvl, hot: Vector3, safe: Vector3) -> void:
	var player = get_first_node_in_group("player")
	var lab = root.get_node("Lab")
	var look = root.get_node("Look")
	var pool = null
	for l in lvl.liquids:
		if l.contains(hot):
			pool = l
	if pool == null:
		_check(tag + ": a lava field at %s" % hot, false)
		return
	var inv: bool = player.invulnerable
	player.invulnerable = false
	var hp0: float = player.max_health
	player.health = hp0
	_put(player, hot)
	var bounced := false
	var warned := false
	for i in 20:
		await physics_frame
		bounced = bounced or player.velocity.y > 3.0
		warned = warned or pool.danger_under_player() == 2
	var burned: bool = player.health < hp0 and player.last_hurt_source == "lava"
	player.health = hp0
	_put(player, safe)
	var quiet := true
	var landed := false
	for i in 60:   # at least 20 frames on the island; up to 60 to settle (an earlier hit-pause can still slow time)
		await physics_frame
		quiet = quiet and pool.danger_under_player() == 0
		landed = landed or player.is_on_floor()
		if landed and i >= 20:
			break
	var safe_ok: bool = quiet and player.health == hp0 and landed
	_check(tag + ": lava burns and bounces, HUD warns; an island in it is safe", burned and bounced and warned and safe_ok,
		[burned, bounced, warned, quiet, landed, player.health, player.global_position])
	var shader: bool = pool.surfaces.all(func(s): return s.material_override == look.lava_material()) and look.lava_material() is ShaderMaterial
	lab.set_value("Look", "lava_shader", false)
	lab.set_value("Look", "lava_embers", false)
	var flat: bool = pool.surfaces.all(func(s): return s.material_override is StandardMaterial3D) and pool.embers.all(func(e): return not e.emitting)
	lab.set_value("Look", "lava_shader", null)
	lab.set_value("Look", "lava_embers", null)
	var back: bool = pool.surfaces.all(func(s): return s.material_override is ShaderMaterial) and pool.embers.all(func(e): return e.emitting) \
		and lab.knob_doc("Look", "lava_shader") != ""
	for i in 900:
		if lvl.nav_ready:
			break
		await physics_frame
	var near: Vector3 = NavigationServer3D.map_get_closest_point(lvl.nav.get_navigation_map(), hot)
	var off_nav: float = Vector2(near.x - hot.x, near.z - hot.z).length()
	_check(tag + ": lava drawn with the shared shader (Lab switch: old look, embers off); no navmesh on it", shader and flat and back \
		and lvl.nav_ready and (off_nav > 1.5 or near.y > hot.y + 0.8), [shader, flat, back, lvl.nav_ready, near])
	player.invulnerable = inv
	player.health = player.max_health
