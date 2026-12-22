extends "res://tests/helpers/suite.gd"
## MoveSuite: a suite about moving. The same as every suite, with scripted runs: keys pressed at set moments, and a row a
## step of where you are and what you're doing (_mt_run). Such runs can be compared with recorded ones (tests/golden/).

const MT_ACTIONS := ["move_forward", "move_back", "move_left", "move_right", "jump", "dash", "slide", "sprint", "aim", "fire", "grapple"]


func _mt_charges(p) -> float:
	return float(p.dash.charges)


func _mt_set_charges(p, v: float) -> void:
	p.dash.charges = v
	p.dash._wait = 0.0   # (and no dash before this one to wait for)


func _mt_slamming(p) -> bool:
	return bool(p.slam.active())


## What each number in a row of a trace is. (WALL_X: the wall's own direction along x; ROPE: 0 idle, 1 flying, 2 hooked, 3 coming
## back; ROPE_LENGTH: -1 = a miss; _WAIT: how long till you can again.)
enum Col { X, Y, Z, VX, VY, VZ, CHARGES, DASHING, SLAMMING, SLIDING, HEALTH, CLIMBING, NOD, GUN_TUCK, WALLRUNNING, WALL_X, SAVED_JUMP, DOUBLE_JUMP, HEIGHT,
	CROUCHING, ROPE, ROPE_LENGTH, HOOK_WAIT, PUNCHING, FIST_WAIT }


func _mt_row(p) -> Array:
	var r := []
	for v in [p.global_position, p.velocity]:
		r.append_array([snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)])
	r.append_array([snappedf(_mt_charges(p), 0.0001), 1 if p.is_dashing() else 0, 1 if _mt_slamming(p) else 0,
		1 if p.sliding else 0, snappedf(p.health, 0.01),
		1 if _mt_mantling(p) else 0, snappedf(p.camera.mantle_pitch, 0.0001), snappedf(p.gun.view.mantle_pose, 0.0001),
		1 if _mt_wallrunning(p) else 0, snappedf(_mt_wall_normal(p).x, 0.0001),
		1 if _mt_air_ready(p) else 0, 1 if _mt_double_ready(p) else 0,
		snappedf(p._shape.height, 0.0001), 1 if p.crouching else 0])
	r.append_array(_mt_hands(p))
	return r


## The columns from ROPE on: the rope and the fist.
func _mt_hands(p) -> Array:
	var g = p.grapple
	var m = p.fist
	return [int(g.state), snappedf(-1.0 if g._missed else float(g.pull.length), 0.0001), snappedf(float(g.cooldown_left()), 0.0001),
		1 if float(m.get("_active")) > 0.0 else 0, snappedf(maxf(float(m.get("_cd")), 0.0), 0.0001)]


func _mt_air_ready(p) -> bool:
	return bool(p.air_jump.is_ready())


func _mt_double_ready(p) -> bool:
	return bool(p.double_jump.is_ready())


func _mt_set_jumps(p, saved: bool, dbl: bool) -> void:
	p.air_jump.saved_air_jump = saved
	p.double_jump.double_jump = dbl


func _mt_wallrunning(p) -> bool:
	return bool(p.wallrun.active())


func _mt_wall_normal(p) -> Vector3:
	return p.wallrun.wall_normal


func _mt_mantling(p) -> bool:
	return bool(p.mantle.active())


func _mt_set_mantle_on(p, on: bool) -> void:
	p.mantle.mantle_enabled = on


## Same start every time: standing still on the trace floor under `at`, full dashes, all
## timers settled; then lifted to `at` (still) if it's up in the air.
func _mt_reset(p, at: Vector3) -> void:
	if root.get_node_or_null("MoveTraceFloor") == null:   # its own floor, far from everything
		var fl := StaticBody3D.new()
		fl.name = "MoveTraceFloor"
		fl.add_to_group("test_boxes")   # (the next section may run somewhere else: it makes its own)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(80, 1, 80)
		cs.shape = bs
		fl.add_child(cs)
		root.add_child(fl)
		fl.global_position = Vector3(at.x, -0.5, at.z)
	for a in MT_ACTIONS:
		Input.action_release(a)
	await _hitstop_over()
	var fx = root.get_node("Fx")
	if fx.speed._slowmo_tween != null:
		fx.speed._slowmo_tween.kill()
	fx.speed._set_slowmo(1.0)
	p.grapple.release()   # (no rope left over from the last run)
	p.launch(Vector3.ZERO)
	p.global_position = Vector3(at.x, 0.05, at.z)
	p.velocity = Vector3.ZERO
	p.rotation = Vector3.ZERO
	p.head.rotation = Vector3.ZERO
	p.health = p.max_health
	p.reset_physics_interpolation()
	await _frames(40)
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	_mt_set_charges(p, float(p.dash.max_charges()))
	p.slide._boost_cd = 0.0


## Run one scenario: `steps` = [[frame, "press"/"release", action], ...], `n` frames, plus a
## callback per frame (frame index) for anything else. Returns the frame rows.
func _mt_run(p, at: Vector3, n: int, steps: Array, each := Callable()) -> Array:
	await _mt_reset(p, at)
	var rows := []
	for f in n:
		for s: Array in steps:
			if s[0] == f:
				if s[1] == "press":
					Input.action_press(s[2])
				else:
					Input.action_release(s[2])
		if each.is_valid():
			each.call(f)
		await physics_frame
		rows.append(_mt_row(p))
	for a in MT_ACTIONS:
		Input.action_release(a)
	return rows


## Recorded runs ({name: [a row a frame]}) against the saved ones in `file`; asked with --record-traces, they are saved instead.
func _compare_traces(file: String, traces: Dictionary, section: String, says: String) -> void:
	var now_json := JSON.stringify(traces)
	if _records_anew():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://tests/golden"))
		var f := FileAccess.open(file, FileAccess.WRITE)
		var names := traces.keys()
		names.sort()
		f.store_string("{\n%s\n}\n" % ",\n".join(names.map(func(k: String) -> String: return "%s:%s" % [JSON.stringify(k), JSON.stringify(traces[k])])))   # (a line a scenario, so git shows which ones changed)
		f.close()
		_check("%s: recorded anew (--record-traces; later runs compare against these)" % section, true, traces.keys())
		return
	if not FileAccess.file_exists(file):
		_check("%s: the recorded traces are there (%s; after a deliberate change to a move: bash tests/run_smoke.sh --only=%s --record-traces)" % [section, file, section], false, "missing")
		return
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	var now: Dictionary = JSON.parse_string(now_json)   # (through JSON too, so numbers compare alike)
	var diffs := []
	for k: String in now:   # (a scenario with nothing recorded compares against nothing: it fails until it's recorded)
		if not saved.has(k):
			diffs.append([k, "not recorded: --record-traces"])
	for k: String in saved:
		var a: Array = saved[k]
		var b: Array = now.get(k, [])
		if a.size() != b.size():
			diffs.append([k, "frames", a.size(), b.size()])
			continue
		for i in a.size():
			if str(a[i]) != str(b[i]):
				var worst := 0.0
				if a[i] is Array and b[i] is Array and (a[i] as Array).size() == (b[i] as Array).size():
					for j in (a[i] as Array).size():
						if a[i][j] is float and b[i][j] is float:
							worst = maxf(worst, absf(a[i][j] - b[i][j]))
						elif str(a[i][j]) != str(b[i][j]):
							worst = 999.0
				else:
					worst = 999.0
				if worst > 0.002:
					diffs.append([k, i, a[i], b[i]])
					break
	_check("%s (every frame of %d runs)" % [says, saved.size()], diffs.is_empty(), diffs.map(func(d: Array) -> Variant: return d[0]) if diffs.size() > 4 else diffs)


## A small level far off: a street, a 6 m roof, a jump link between them (navmesh baked).
## Returns it once the navmesh is ready.
func _leap_level(at: Vector3):
	var lvl = load("res://scripts/levels/level.gd").new()
	lvl.wants_nav = true
	lvl.position = at
	for b: Array in [[Vector3(0, -1, 0), Vector3(30, 1, 30)], [Vector3(6, 0, 0), Vector3(12, 6, 12)]]:
		var piece = load("res://scripts/levels/pieces/box_piece.gd").new()
		piece.position = b[0]
		piece.size = b[1]
		lvl.add_child(piece)
	var link := NavigationLink3D.new()
	link.start_position = Vector3(-2, 0, 0)
	link.end_position = Vector3(3, 6, 0)
	lvl.add_child(link)
	current_scene.add_child(lvl)
	for i in 240:
		await physics_frame
		if lvl.nav_ready:
			break
	# The server builds the map on a thread, in real time, while --fixed-fps frames race
	# ahead: wait until the floor is findable (at most 30 s: a busy PC takes its time).
	var m: RID = lvl.get_world_3d().navigation_map
	var probe: Vector3 = at + Vector3(-10, 0, 0)
	var t0 := Time.get_ticks_msec()
	while (NavigationServer3D.map_get_iteration_id(m) == 0 or NavigationServer3D.map_get_closest_point(m, probe).distance_to(probe) > 1.0) and Time.get_ticks_msec() - t0 < 30000:
		await physics_frame
	await _frames(3)
	return lvl
