extends "res://tests/smoke/skinless.gd"
## (A chain: each part extends the one before; tests/smoke_test.gd runs them all.)
## Pieces melted into one surface (scripts/levels/whole/, docs/level_pieces.md "Whole"): nothing is lost in the
## bake, and moving on it is the same as on the plain pieces.


# The same little course, as plain pieces or melted into one: a floor, a long wall, a block to climb.
func _whole_course(at: Vector3, melted: bool, wander := 0.0) -> Node3D:
	var lvl = load("res://scripts/levels/greybox.gd").new()
	var into: Node3D = lvl
	if melted:
		into = load("res://scripts/levels/whole/whole.gd").new()
		into.rock = false
		into.wander = wander
		into.blend = 0.3
		lvl.add_child(into)
	for b: Array in [[Vector3(0, -1, 0), Vector3(50, 1, 90)], [Vector3(6.8, 0, -10), Vector3(2, 14, 60)], [Vector3(-12, 0, -6), Vector3(8, 2.2, 4)]]:
		var p = load("res://scenes/pieces/box.tscn").instantiate()
		p.size = b[1]
		p.position = b[0]
		into.add_child(p)
	if melted:
		into.baked = into.bake()
	root.add_child(lvl)
	lvl.global_position = at
	await _frames(3)
	return lvl


func _whole_checks(p) -> void:
	# Every piece kind, melted: closed (each edge between two triangles), and it knows when it's out of date.
	var w = load("res://scripts/levels/whole/whole.gd").new()
	w.rock = true
	for f: String in ["round_room", "tunnel", "arch", "buttress", "box", "ball"]:
		var q = load("res://scenes/pieces/%s.tscn" % f).instantiate()
		q.carves = f in ["round_room", "tunnel"]
		w.add_child(q)
	w.baked = w.bake()
	var sides := {}
	for s: ConcavePolygonShape3D in w.baked.shapes:
		var f := s.get_faces()
		for i in f.size():
			var a := Vector3i((f[i] * 500.0).round())
			var b := Vector3i((f[i - 2 if i % 3 == 2 else i + 1] * 500.0).round())
			if a != b:
				var key := [a, b] if a < b else [b, a]
				sides[key] = int(sides.get(key, 0)) + 1
	var open: int = sides.values().filter(func(n: int) -> bool: return n % 2 == 1).size()
	_check("whole: every kind of piece melts into one surface without holes", sides.size() > 5000 and open == 0, [sides.size(), open])
	var fresh: bool = w.baked.made_from == w.state()
	w.get_child(0).position.x += 1.0
	_check("whole: it knows when a piece moved after the bake", fresh and w.baked.made_from != w.state())
	w.free()
	# The levels that use it were baked after their pieces were last changed.
	for path: String in ["res://scenes/levels/throat.tscn"]:
		var lvl = load(path).instantiate()
		var wholes: Array = lvl.find_children("*", "Whole", true, false)
		_check("whole: %s is baked as its pieces are now (else: press its Bake button)" % path.get_file(),
			not wholes.is_empty() and wholes.all(func(x) -> bool: return x.baked != null and x.baked.made_from == x.state()))
		lvl.free()
	# The same moves, at the speeds the game is played at, on plain pieces and on the melted ones.
	if root.get_node_or_null("MoveTraceFloor") == null:
		await _mt_reset(p, Vector3(700, 0.05, 700))
	var was := [p.run_speed, p.jump_velocity]
	p.run_speed = 15.0
	p.jump_velocity = 12.0
	var at := {"plain": Vector3(1500, 0, 700), "melted": Vector3(1500, 0, 900), "wandering": Vector3(1500, 0, 1100)}
	var courses := [await _whole_course(at["plain"], false), await _whole_course(at["melted"], true), await _whole_course(at["wandering"], true, 0.3)]
	var fwd := [[0, "press", "move_forward"]]
	var got := {}
	for k: String in at:
		var o: Vector3 = at[k]
		got[k] = {
			"run": await _mt_run(p, o + Vector3(0, 0.05, 30), 120, fwd),
			"slide": await _mt_run(p, o + Vector3(0, 0.05, 30), 130, fwd + [[40, "press", "slide"]]),
			"jump": await _mt_run(p, o + Vector3(0, 0.05, 30), 90, fwd + [[30, "press", "jump"], [32, "release", "jump"]]),
			"wall": await _mt_run(p, o + Vector3(5.2, 2.5, 16), 90, fwd + [[0, "press", "move_right"]], func(f: int) -> void:
				if f == 0:
					p.velocity = Vector3(3, 4, -15)),
			"climb": await _mt_run(p, o + Vector3(-12, 0.05, 1), 90, fwd + [[0, "press", "jump"], [25, "release", "jump"], [40, "release", "move_forward"]]),
		}
		for m: String in got[k]:
			for r: Array in got[k][m]:
				r[0] -= o.x
				r[2] -= o.z
	var speed := func(r: Array) -> float: return Vector2(r[3], r[5]).length()
	var most := func(rows: Array, v: Callable) -> float: return rows.map(v).max()
	var on_wall := func(rows: Array) -> int: return rows.filter(func(r: Array) -> bool: return r[14] == 1).size()
	for k: String in ["melted", "wandering"]:
		for m: String in ["run", "slide", "jump"]:
			var a: Array = got["plain"][m]
			var b: Array = got[k][m]
			var off := 0.0
			var slower := 0.0
			for i in a.size():
				off = maxf(off, Vector3(a[i][0] - b[i][0], a[i][1] - b[i][1], a[i][2] - b[i][2]).length())
				slower = maxf(slower, speed.call(a[i]) - speed.call(b[i]))
			_check("whole (%s): %s is the same as on plain pieces" % [k, m], most.call(a, speed) > 14.0 and off < 0.1 and slower < 0.1, [snappedf(most.call(a, speed), 0.01), snappedf(off, 0.001), snappedf(slower, 0.001)])
		var wa: Array = got["plain"]["wall"]
		var wb: Array = got[k]["wall"]
		if k == "wandering":   # (the wall really does wander, or this proves nothing)
			var to_wall := wb.filter(func(r: Array) -> bool: return r[14] == 1).map(func(r: Array) -> float: return r[0])
			_check("whole (wandering): its wall wanders", to_wall.max() - to_wall.min() > 0.1, to_wall.max() - to_wall.min())
		_check("whole (%s): a wall-run holds as long and keeps its speed" % k, on_wall.call(wa) > 45 and on_wall.call(wb) >= on_wall.call(wa) - 3 and speed.call(wb[60]) > speed.call(wa[60]) - 0.3 and absf(wb[60][1] - wa[60][1]) < 0.5,
			[on_wall.call(wa), on_wall.call(wb), snappedf(speed.call(wa[60]), 0.01), snappedf(speed.call(wb[60]), 0.01), snappedf(wa[60][1], 0.01), snappedf(wb[60][1], 0.01)])
		_check("whole (%s): you climb onto its edges" % k, got["plain"]["climb"][-1][1] > 2.15 and absf(got[k]["climb"][-1][1] - got["plain"]["climb"][-1][1]) < 0.1, [got["plain"]["climb"][-1][1], got[k]["climb"][-1][1]])
	p.run_speed = was[0]
	p.jump_velocity = was[1]
	for c: Node in courses:
		c.queue_free()
	await _mt_reset(p, Vector3(700, 0.05, 700))
	await _frames(2)


# The Throat, as you play it: closed, its way up can be walked and climbed, its hooks catch, its round wall
# can be run along at the speeds you play at.
func _throat_checks() -> void:
	await _switch_mode(23, 20)
	var p = get_first_node_in_group("player")
	p.invulnerable = true
	var lv = get_first_node_in_group("greybox")
	var o: Vector3 = lv.global_position
	await _until(func() -> bool: return lv.nav_ready, 900)
	await _frames(5)
	_check("the throat: you stand on its floor", lv.name == "Throat" and p.is_on_floor() and absf(p.global_position.y - o.y) < 0.2, [lv.name, p.global_position - o])
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var holes := []
	for at: Vector3 in [Vector3(0, 2, 27), Vector3(4, 2, 10), Vector3(4, 2, -5), Vector3(2, 2, -20), Vector3(0, 2, -43), Vector3(-6, 12, -50), Vector3(6, 25, -36)]:
		for i in 60:
			var way := Vector3.UP.rotated(Vector3.RIGHT, 0.5 + PI * 0.8 * float(i) / 60.0).rotated(Vector3.UP, i * 2.4)
			var ray := PhysicsRayQueryParameters3D.create(o + at, o + at + way * 150.0, 1)
			if space.intersect_ray(ray).is_empty():
				holes.append([at, way])
	_check("the throat: closed all round (no hole to fall out of)", holes.is_empty(), holes.slice(0, 3))
	# Enemies can walk the hall and the first stretch of the ledge.
	var map: RID = lv.get_world_3d().navigation_map
	var off := {}
	for to: Vector3 in [Vector3(2, 0, 0), Vector3(0, 0, -28), Vector3(0, -7, -43)]:
		var path := NavigationServer3D.map_get_path(map, o + Vector3(0, 0, 25), o + to, true)
		off[to] = snappedf(path[-1].distance_to(o + to), 0.1) if path.size() > 1 else 99.0
	_check("the throat: enemies can walk through the hall and down into the Well", off.values().all(func(d: float) -> bool: return d < 2.5), off)
	# Each hook: aimed at from below, it catches and pulls you up.
	var g = p.grapple
	var up := {}
	for h: Vector3 in lv.hook_points:
		var from: Vector3 = o + Vector3(0, h.y - 9.0, -43)
		_put(p, from)
		p.grapple.release()
		_aim_at(p, o + h + Vector3.DOWN * 0.5)
		await _frames(2)
		_aim_at(p, o + h + Vector3.DOWN * 0.5)
		Input.action_press("grapple")
		var top := -99.0
		for i in 80:
			await physics_frame
			top = maxf(top, p.global_position.y - from.y)
		Input.action_release("grapple")
		await _frames(2)
		up[h.snapped(Vector3.ONE * 0.1)] = snappedf(top, 0.1)
	_check("the throat: every hook over the drop catches and pulls you up", up.size() == 4 and up.values().all(func(y: float) -> bool: return y > 4.0), up)
	# Round the Well on its wall.
	var was := [p.run_speed, p.jump_velocity]
	p.run_speed = 15.0
	p.jump_velocity = 12.0
	p.rotation = Vector3(0, -PI / 2, 0)   # (along the wall there)
	p.head.rotation = Vector3.ZERO
	_put(p, o + Vector3(0, -2.0, -43 - 15.2))
	Input.action_press("move_forward")
	var on := 0
	var slow := 99.0
	var first := -1
	for i in 110:
		if i == 0:
			p.velocity = Vector3(14.5, 6, -4)
		p.rotation.y -= 0.0165   # (you look where you're going)
		await physics_frame
		if _mt_wallrunning(p):
			on += 1
			first = i if first < 0 else first
			slow = minf(slow, p.get_horizontal_speed())
	Input.action_release("move_forward")
	_check("the throat: you can run round the Well's wall and keep your speed", on > 25 and slow > 12.0, [on, first, slow])
	p.run_speed = was[0]
	p.jump_velocity = was[1]
	await _mode_back()
