extends "res://tests/helpers/move_suite.gd"
## Pieces melted into one surface (scripts/levels/whole/, docs/level_pieces.md "Whole"): nothing is lost in the
## bake, and moving on it is the same as on the plain pieces.


func sections() -> Array:
	return [
		section("whole", "Pieces melted into one surface: no holes, and moving on it is the same", func() -> void: await _whole_checks(_p())),
		section("throat", "The Throat: it can be walked, climbed, hooked and run along", func() -> void: await _throat_checks()).on_main(),
	]


# The same little course, as plain pieces or melted into one: a floor, a long wall, a block to climb.
func _whole_course(at: Vector3, melted: bool, wander := 0.0) -> Node3D:
	var lvl = load("res://scripts/levels/level.gd").new()
	var into: Node3D = lvl
	if melted:
		into = load("res://scripts/levels/whole/whole.gd").new()
		into.rock = false
		into.wander = wander
		into.blend = 0.3
		lvl.add_child(into)
	for b: Array in [[Vector3(0, -1, 0), Vector3(50, 1, 90)], [Vector3(6.8, 0, -10), Vector3(2, 14, 60)], [Vector3(-12, 0, -6), Vector3(8, 2.2, 4)]]:
		var p = load("res://scenes/level_kit/pieces/box.tscn").instantiate()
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
		var q = load("res://scenes/level_kit/pieces/%s.tscn" % f).instantiate()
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
	await _whole_places_checks()
	# The levels that use it were baked after their pieces were last changed.
	for path: String in ["res://scenes/levels/throat.tscn", "res://scenes/enemies/rooms/pit.tscn", "res://scenes/enemies/rooms/round_room.tscn"]:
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
				r[Col.X] -= o.x
				r[Col.Z] -= o.z
	var speed := func(r: Array) -> float: return Vector2(r[Col.VX], r[Col.VZ]).length()
	var most := func(rows: Array, v: Callable) -> float: return rows.map(v).max()
	var on_wall := func(rows: Array) -> int: return rows.filter(func(r: Array) -> bool: return r[Col.WALLRUNNING] == 1).size()
	for k: String in ["melted", "wandering"]:
		for m: String in ["run", "slide", "jump"]:
			var a: Array = got["plain"][m]
			var b: Array = got[k][m]
			var off := 0.0
			var slower := 0.0
			for i in a.size():
				off = maxf(off, Vector3(a[i][Col.X] - b[i][Col.X], a[i][Col.Y] - b[i][Col.Y], a[i][Col.Z] - b[i][Col.Z]).length())
				slower = maxf(slower, speed.call(a[i]) - speed.call(b[i]))
			_check("whole (%s): %s is the same as on plain pieces" % [k, m], most.call(a, speed) > 14.0 and off < 0.1 and slower < 0.1, [snappedf(most.call(a, speed), 0.01), snappedf(off, 0.001), snappedf(slower, 0.001)])
		var wa: Array = got["plain"]["wall"]
		var wb: Array = got[k]["wall"]
		if k == "wandering":   # (the wall really does wander, or this proves nothing)
			var to_wall := wb.filter(func(r: Array) -> bool: return r[Col.WALLRUNNING] == 1).map(func(r: Array) -> float: return r[Col.X])
			_check("whole (wandering): its wall wanders", to_wall.max() - to_wall.min() > 0.1, to_wall.max() - to_wall.min())
		_check("whole (%s): a wall-run holds as long and keeps its speed" % k, on_wall.call(wa) > 45 and on_wall.call(wb) >= on_wall.call(wa) - 3 and speed.call(wb[60]) > speed.call(wa[60]) - 0.3 and absf(wb[60][Col.Y] - wa[60][Col.Y]) < 0.5,
			[on_wall.call(wa), on_wall.call(wb), snappedf(speed.call(wa[60]), 0.01), snappedf(speed.call(wb[60]), 0.01), snappedf(wa[60][Col.Y], 0.01), snappedf(wb[60][Col.Y], 0.01)])
		_check("whole (%s): you climb onto its edges" % k, got["plain"]["climb"][-1][Col.Y] > 2.15 and absf(got[k]["climb"][-1][Col.Y] - got["plain"]["climb"][-1][Col.Y]) < 0.1, [got["plain"]["climb"][-1][Col.Y], got[k]["climb"][-1][Col.Y]])
	p.run_speed = was[0]
	p.jump_velocity = was[1]
	for c: Node in courses:
		c.queue_free()
	await _mt_reset(p, Vector3(700, 0.05, 700))
	await _frames(2)


# Where a Whole can stand: outside any level it builds its own baked surface (a hole in it is a hole, not a
# block); on a mover it rides along, and what else is under it stays there.
func _whole_places_checks() -> void:
	var made := func() -> Node3D:   # (a block 6 m wide with a hole 3 m wide through it, top to bottom)
		var w = load("res://scripts/levels/whole/whole.gd").new()
		w.rock = false
		w.wander = 0.0
		w.blend = 0.0
		for b: Array in [[6.0, 2.0, 0.0, false], [3.0, 4.0, -1.0, true]]:
			var q = load("res://scenes/level_kit/pieces/box.tscn").instantiate()
			q.size = Vector3(b[0], b[1], b[0])
			q.position.y = b[2]
			q.carves = b[3]
			w.add_child(q)
		w.baked = w.bake()
		return w
	var at := Vector3(1700, 0, 700)
	var alone: Node3D = made.call()
	root.add_child(alone)
	alone.global_position = at
	var lvl = load("res://scripts/levels/level.gd").new()
	var mover = load("res://scripts/levels/hazards/level_mover.gd").new()
	mover.kind = 4   # (Still)
	var ridden: Node3D = made.call()
	var lamp := OmniLight3D.new()
	lamp.position.y = 5.0
	ridden.add_child(lamp)
	mover.add_child(ridden)
	mover.position = Vector3(20, 0, 0)
	lvl.add_child(mover)
	lvl.position = at   # (before it's in: a mover's body stays where it started)
	root.add_child(lvl)
	await _frames(3)
	var down := func(x: float, z: float) -> Dictionary:
		return alone.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(x, 10, z), at + Vector3(x, -10, z), 1))
	var solid: Dictionary = down.call(2.2, 2.2)
	_check("whole: outside a level it builds its own surface, and a hole in it is a hole", not solid.is_empty() and alone.is_ancestor_of(solid["collider"]) \
		and absf((solid["position"] as Vector3).y - at.y - 2.0) < 0.1 and (down.call(0.0, 0.0) as Dictionary).is_empty(), [solid.get("position"), down.call(0.0, 0.0)])
	var ride: Dictionary = down.call(22.2, 2.2)
	_check("whole: on a mover it is part of the mover, and a lamp placed under it stays", not ride.is_empty() and ride["collider"] == mover \
		and (down.call(20.0, 0.0) as Dictionary).is_empty() and mover.pieces_taken == 2 and is_instance_valid(lamp) and mover.is_ancestor_of(lamp) \
		and lamp.global_position.is_equal_approx(at + Vector3(20, 5, 0)), [ride.get("position"), mover.pieces_taken, is_instance_valid(lamp)])
	# A level that adds pieces in code (_build): they're part of it like placed ones, once, not also a body of their own.
	var coded := GDScript.new()
	coded.source_code = "extends Level\nvar adds: Array[Node3D] = []\nfunc _build() -> void:\n\tfor n in adds:\n\t\tadd_child(n)\n"
	coded.reload()
	var built = coded.new()
	var block = load("res://scenes/level_kit/pieces/box.tscn").instantiate()
	block.size = Vector3(6, 2, 6)
	var rock: Node3D = made.call()
	rock.position.x = 20.0
	var rock_shapes: int = rock.baked.shapes.size()
	built.adds = [block, rock] as Array[Node3D]
	built.position = at + Vector3(0, 0, 60)
	root.add_child(built)
	await _frames(3)
	var bodies: Array = built.find_children("*", "StaticBody3D", true, false)
	var shapes: Array = bodies[0].find_children("*", "CollisionShape3D", false, false)
	var on_rock: Dictionary = down.call(22.2, 62.2)
	_check("whole: a box and a Whole that a level adds in code are part of its one body, once, and count in how big it is", bodies == [built.solid_body()] \
		and shapes.size() == 1 + rock_shapes and built.pieces_taken == 3 and not on_rock.is_empty() and on_rock["collider"] == built.solid_body() \
		and built.bounds().has_point(at + Vector3(0, 1, 60)) and built.bounds().has_point(at + Vector3(22.2, 1, 60)), [bodies.size(), shapes.size(), built.pieces_taken, on_rock.get("position"), built.bounds()])
	for n: Node3D in [alone, lvl, built]:
		n.queue_free()
	await _frames(2)


# The Throat, as you play it: closed, its way up can be walked and climbed, its hooks catch, its round wall
# can be run along at the speeds you play at.
func _throat_checks() -> void:
	await _switch_mode(23, 20)
	var p = get_first_node_in_group("player")
	p.invulnerable = true
	var lv = get_first_node_in_group("level")
	var o: Vector3 = lv.global_position
	# Whoever you leave alive on the way, never more than 30 at once (the user's rule, 2026-12-26). Its big fights come one after the other: the crown's only live once the cathedral's is won.
	var there := 0
	var fight := 0
	for q in lv.find_children("*", "EnemyGroup", true, false):
		if not q.get_parent() is Encounter:
			there += q.size()
		elif q == q.get_parent().groups()[0]:
			fight = maxi(fight, q.size())
		else:
			fight = maxi(fight, q.get_parent().next_at + q.size())
	_check("the throat: never more than 30 enemies alive at once", there > 0 and fight > 0 and there + fight <= 30, [there, fight])
	for q in lv.find_children("*", "EnemyGroup", true, false):   # (its enemies: not during the checks of the place)
		q.process_mode = Node.PROCESS_MODE_DISABLED
		q.take_back()
	await _until(func() -> bool: return lv.nav_ready, 6000)   # (made on other threads, in real time: slower on a busy PC)
	await _until(func() -> bool: return NavigationServer3D.map_get_path(lv.get_world_3d().navigation_map, o + Vector3(0, 0, 25), o + Vector3(2, 0, 0), true).size() > 1, 3000)
	var spawn_was: Transform3D = p.respawn_point()
	_check("the throat: you stand on its floor", lv.name == "Throat" and p.is_on_floor() and absf(p.global_position.y - o.y) < 0.2, [lv.name, p.global_position - o])
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var holes := []
	for at: Vector3 in [Vector3(0, 2, 27), Vector3(4, 2, 10), Vector3(4, 2, -5), Vector3(2, 2, -20), Vector3(0, 2, -34), Vector3(0, 10, -60), Vector3(-30, 4, -100), Vector3(-34, -6, -110), Vector3(25, 6, -140), Vector3(0, 4, -169), Vector3(0, 2, -186), Vector3(-6, 12, -193), Vector3(4, 22, -182)]:
		for i in 60:
			var way := Vector3.UP.rotated(Vector3.RIGHT, 0.5 + PI * 0.8 * float(i) / 60.0).rotated(Vector3.UP, i * 2.4)
			var ray := PhysicsRayQueryParameters3D.create(o + at, o + at + way * 300.0, 1)
			var eye := at + way * ((47.0 - at.y) / way.y) if way.y > 0.01 else at
			if way.y > 0.01 and Vector2(eye.x, eye.z + 186.0).length() < 9.0:   # (out of the Well's eye: up into the Crown)
				continue
			if space.intersect_ray(ray).is_empty():
				holes.append([at, way])
	_check("the throat: closed all round (no hole to fall out of)", holes.is_empty(), holes.slice(0, 3))
	# Enemies can walk the hall, every floor of the cathedral and down into the Well.
	var map: RID = lv.get_world_3d().navigation_map
	var off := {}
	for to: Vector3 in [Vector3(2, 0, 0), Vector3(0, 0, -34), Vector3(-32, 0, -110), Vector3(-37, 9, -120), Vector3(32, 0, -95), Vector3(36, 0, -130),
			Vector3(32, -9, -95), Vector3(-35, -9, -110), Vector3(4, -9, -101), Vector3(0, 0, -160), Vector3(0, -7, -186)]:
		var path := NavigationServer3D.map_get_path(map, o + Vector3(0, 0, 25), o + to, true)
		off[to] = snappedf(path[-1].distance_to(o + to), 0.1) if path.size() > 1 else 99.0
	_check("the throat: enemies can walk the hall, every floor of the cathedral, and down into the Well", off.values().all(func(d: float) -> bool: return d < 2.5), off)
	# Each hook: aimed at from below, it catches and pulls you up.
	var g = p.grapple
	var up := {}
	for h: Vector3 in lv.hook_points.filter(func(q: Vector3) -> bool: return q.y < 40.0):
		var from: Vector3 = o + Vector3(0, h.y - 9.0, -186)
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
	var least: float = minf(4.0, 9.0 - p.eye_stand - 0.5 - g.release_distance)   # (it lets go that far before the hook: yours to tune)
	_check("the throat: every hook over the drop catches and pulls you up", up.size() == 4 and least > 0.5 and up.values().all(func(y: float) -> bool: return y > least), [up, least])
	# Round the Well on its wall.
	_put(p, o + Vector3(0, 0, -186))
	await _frames(2)   # (the last hook threw you up into the Crown: its pull still counts for a step after you are moved)
	var was := [p.run_speed, p.jump_velocity]
	p.run_speed = 15.0
	p.jump_velocity = 12.0
	p.rotation = Vector3(0, -PI / 2, 0)   # (along the wall there)
	p.head.rotation = Vector3.ZERO
	_put(p, o + Vector3(0, -2.0, -186 - 15.2))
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
	# The cathedral's fight: it starts when you walk in, dying ends it as if it never began, winning opens the gate.
	p.grapple.release()
	var crown = lv.get_node("Enemies/Crown fight")
	crown._on_respawned()   # (at MAIN's numbers the last hook throws you right into the Crown: walking in starts its fight, and its checkpoint is yours)
	p.set_respawn(spawn_was)
	var e = lv.get_node("Enemies/Cathedral fight")
	e.came = 0
	for q in e.groups():
		q.process_mode = Node.PROCESS_MODE_INHERIT
	var gate = lv.get_node("Ways/Gate")
	var foot: float = gate.position.y
	var FS = load("res://scripts/enemies/fighter/fighters.gd")
	_put(p, o + Vector3(0, 0.1, 27))
	await _until(func() -> bool: return e.came == 1 and e.groups()[0].fighters.size() == e.groups()[0].size(), 200)
	await _frames(60)
	var here: Array = e.groups()[0].fighters.duplicate()
	var calm: bool = not e.going and here.size() > 10 and here.all(func(f) -> bool: return not f.fighting())
	var box := AABB(here[0].global_position - o, Vector3.ZERO)
	for f in here:
		box = box.expand(f.global_position - o)
	_check("encounter: they're there before you, all over the place, and leave you alone", calm and box.size.x > 55.0 and box.size.y > 15.0 and box.size.z > 75.0, [here.size(), box, e.going, here.filter(func(f) -> bool: return f.fighting()).map(func(f): return [f.title, (f.global_position - o).snapped(Vector3.ONE)])])
	_put(p, o + Vector3(0, -8.9, -84))
	await _frames(60)
	var after: int = here.filter(func(f) -> bool: return f.fighting()).size()
	_spot_round_check(here)
	_check("encounter: walk in and the ones near you come, more at once than usual", e.going and after > 2 and FS.fight_tickets == e.at_once, [e.going, after, here.size(), FS.fight_tickets])
	var back: Transform3D = p.respawn_point()
	p.invulnerable = false
	p.take_hit(99999.0, Vector3.FORWARD, "test")
	p.invulnerable = true
	await _frames(5)
	_check("encounter: you die, you're back at your last checkpoint and the fight is as if it never started",
		p.global_position.distance_to(back.origin) < 2.0 and not here.any(func(f) -> bool: return is_instance_valid(f)) and e.came == 1 and e.groups()[0].left() == e.groups()[0].size() and FS.fight_tickets == 0, [p.global_position - o, e.came, e.groups()[0].left(), FS.fight_tickets])
	var empty: bool = lv.get_node("Enemies/Crown fight").came == 0
	_put(p, o + Vector3(0, -8.9, -84))
	var most := 0
	for i in 400:
		await _frames(5)
		for q in e.groups():
			for f in q.fighters:
				if is_instance_valid(f) and not f.health.is_dead:
					f.health.take_damage(99999.0, f.global_position, false)
		most = maxi(most, e.came)
		if e.beaten:
			break
	_check("encounter: all its groups come, one after another, and then it's won", e.beaten and most == e.groups().size() and FS.fight_tickets == 0, [e.beaten, most, FS.fight_tickets])
	await _frames(330)
	_check("encounter: the ones up in the Crown only come once the cathedral is won", empty and lv.get_node("Enemies/Crown fight").came == 1, [empty, lv.get_node("Enemies/Crown fight").came])
	_two_fights_check(lv, p)
	_check("encounter: its gate is up, the way on is open", gate.position.y - foot > 15.0, gate.position.y - foot)
	_put(p, o + Vector3(0, 0.1, -42))
	await _frames(5)
	_put(p, o + Vector3(0, -8.9, -84))
	await _frames(20)
	_check("encounter: once won it stays won", not e.going)
	p.grapple.release()
	await _crown_checks(lv, p)
	await _mode_back()


# Two fights on at once: as many attack together as the bigger one lets, and the one that ends leaves the other its number.
func _two_fights_check(lv, p) -> void:
	var FS = load("res://scripts/enemies/fighter/fighters.gd")
	var small = load("res://scripts/levels/enemies/encounter.gd").new()
	var big = load("res://scripts/levels/enemies/encounter.gd").new()
	small.at_once = 9
	big.at_once = 10
	lv.add_child(small)
	lv.add_child(big)
	var before: int = FS.fight_tickets
	big._on_enter(p)   # (what walking into its box calls)
	small._on_enter(p)
	var both: Array = [small.going, big.going, FS.fight_tickets]
	big._win()
	var one: Array = [small.going, big.going, FS.fight_tickets]
	small._on_respawned()   # (you died in it)
	_check("encounter: two fights on at once: as many attack as the bigger one lets, the one that's won leaves the other its own number, and after both it's the usual again",
		before == 0 and both == [true, true, 10] and one == [true, false, 9] and FS.fight_tickets == 0, [before, both, one, FS.fight_tickets])
	small.queue_free()
	big.queue_free()


# The Crown: the Throat's open top, and what floats over it.
func _crown_checks(lv, p) -> void:
	var o: Vector3 = lv.global_position + Vector3(0, 50, -186)
	var map: RID = lv.get_world_3d().navigation_map
	var off := {}
	for to: Vector3 in [Vector3(-55, 6, 0), Vector3(0, 6, -55), Vector3(54, 6, -10), Vector3(30, 6, 45), Vector3(-38, 0, -38.5), Vector3(21, 0, -49.5), Vector3(50, 0, 19.5), Vector3(8, 0, 34), Vector3(37, 0, -18)]:
		var path := NavigationServer3D.map_get_path(map, o + Vector3(-16, 0, 5), o + to, true)
		off[to] = snappedf(path[-1].distance_to(o + to), 0.1) if path.size() > 1 else 99.0
	_check("the crown: enemies can walk its ground, the road round it and the passage inside that", off.values().all(func(d: float) -> bool: return d < 2.5), off)
	var hooks: Array = lv.hook_points.filter(func(q: Vector3) -> bool: return q.y > 40.0)
	_check("the crown: hooks hang from its claws", hooks.size() == 4, hooks)
	# The breath throws you out of the Well, through the ring that floats over it.
	_put(p, o + Vector3(0, -19, 0))
	var top := -99.0
	for i in 240:
		await physics_frame
		top = maxf(top, p.global_position.y - o.y)
	var ring = lv.get_node("Floating/FloatRing")
	_check("the crown: the breath throws you out of the Well and through the floating ring", top > ring.global_position.y - o.y + 5.0 and top < 45.0, [top, ring.global_position - o])
	# What floats: it carries you, and you can run along its side.
	var crown = lv.get_node("Floating/FloatCrown")
	_put(p, crown.global_transform * Vector3(0, 1.2, -30.5))
	await _frames(40)
	var from: Vector3 = p.global_position
	var held: Vector3 = crown.global_transform.affine_inverse() * from
	await _frames(90)
	var slid: float = held.distance_to(crown.global_transform.affine_inverse() * p.global_position)
	_check("floating things: the turning crown carries you", p.is_on_floor() and p.global_position.distance_to(from) > 1.0 and slid < 0.3, [p.global_position.distance_to(from), slid])
	var blade = lv.get_node("Floating/FloatBladeEast")
	var b: Basis = blade.global_basis
	_put(p, blade.global_position + b.x * 1.75 + b.z * 8.0 + Vector3.DOWN * 0.5)
	p.velocity = -b.z * 18.0 - b.x * 4.0
	p.rotation.y = atan2(b.z.x, b.z.z)
	Input.action_press("move_forward")
	var on := 0
	var slow := 99.0
	for i in 50:
		await physics_frame
		if _mt_wallrunning(p):
			on += 1
			slow = minf(slow, p.get_horizontal_speed())
	Input.action_release("move_forward")
	_check("floating things: you can run along a blade and keep your speed", on > 25 and slow > 13.0, [on, slow])
	# Off the edge: back where you last stood, as you were, and no death.
	_put(p, o + Vector3(-53, 6.1, 8))
	await _frames(40)
	var stood: Vector3 = p.global_position
	var hp: float = p.health
	_put(p, o + Vector3(-78, 4, 8))
	await _frames(60)
	_check("the edge: fall off and you're back where you last stood, unhurt", p.global_position.distance_to(stood) < 1.5 and p.health >= hp, [p.global_position - o, stood - o])
	# Its fight: all over it, on the ground and in the air; won, the breath stops and starts coming and going.
	var e = lv.get_node("Enemies/Crown fight")
	e.came = 0
	e.going = false
	for q in e.groups():
		q.process_mode = Node.PROCESS_MODE_INHERIT
	_put(p, o + Vector3(0, -50, 14))
	await _until(func() -> bool: return e.came == 1 and e.groups()[0].fighters.size() == e.groups()[0].size(), 200)
	var here: Array = e.groups()[0].fighters
	var box := AABB(here[0].global_position - o, Vector3.ZERO)
	for f in here:
		box = box.expand(f.global_position - o)
	_check("the crown: its enemies are there before you, all over it", here.size() > 12 and box.size.x > 80.0 and box.size.y > 25.0 and box.size.z > 85.0, [here.size(), box])
	var breath = lv.get_node("Zones/Breath")
	var blew: bool = breath.blowing and not lv.get_node("Zones/Breathing").blowing
	_put(p, o + Vector3(0, 0.1, 14))
	for i in 400:
		await _frames(5)
		for q in e.groups():
			for f in q.fighters:
				if is_instance_valid(f) and not f.health.is_dead:
					f.health.take_damage(99999.0, f.global_position, false)
		if e.beaten:
			break
	await _frames(60)
	var seen := [false, false]
	for i in 800:
		await physics_frame
		seen[int(lv.get_node("Zones/Breathing").blowing)] = true
		if seen[0] and seen[1]:
			break
	_check("the crown: won, the breath stops and starts to come and go, all the way down", blew and e.beaten and not breath.blowing and not breath._column.visible and seen[0] and seen[1], [blew, e.beaten, breath.blowing, seen])


## The WITNESS has a round of its own (a path under its spot); the others living there stand where they are.
func _spot_round_check(here: Array) -> void:
	var walks := here.filter(func(f) -> bool: return is_instance_valid(f) and f.patrol != null).map(func(f) -> String: return f.title)
	_check("a round: a path under one spot is walked only by who stands there (the cathedral's WITNESS)", walks == ["Witness"], walks)
