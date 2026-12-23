extends "res://tests/helpers/fight_suite.gd"
## What many fighters cost (docs/history/fix_first_2_2026-12-14.md, part 2): the savings each keep the
## same behaviour. (The timings themselves: tests/perf/crowd.gd, bash tests/run_perf.sh.)

var FS   # (Fighters, loaded as the section runs)


func sections() -> Array:
	return [
		section("crowdcost", "What many enemies save, without behaving differently", func() -> void: await _crowd_cost_checks(_p())),
	]


func _crowd_cost_checks(player) -> void:
	FS = load("res://scripts/enemies/fighter/fighters.gd")
	var keep_inv: bool = player.invulnerable
	player.invulnerable = true
	var home: Vector3 = player.global_position

	# A fighter with nothing it can do from where it is (only a 2.6 m slam, you 20 m off) looks
	# again in a moment, not every tick: its rest is set after an empty pick.
	var def = load("res://resources/enemies/test_dummy/test_dummy.tres").duplicate()
	def.tier = 0
	def.set("phases", def.phases.filter(func(_p) -> bool: return false))
	def.set("moves", def.moves.filter(func(m) -> bool: return m.id == &"slam"))
	def.walk_speed = 0.0   # (it stays 20 m off)
	var far: Array = await _crowd(1, home + Vector3(0, 0, -20), 0.0, def)
	far[0].brain_on = true
	far[0].notice()
	await _frames(6)
	var rest: float = far[0]._rest
	var still_fighting: bool = far[0].situation == &"fight"
	var again: float = far[0].PICK_AGAIN
	await _crowd_free(far)
	_check("crowd cost: a fighter with no move it can use from where it is waits a moment before it looks again (not a full pick every tick)",
		still_fighting and rest > 0.0 and rest <= again, [still_fighting, rest])

	await _think_checks(player, home)

	# Near and keeping apart go through a grid of 4 m cells: two either side of a cell's edge
	# still find each other, and each is pushed away from the other.
	var floor_box := _test_box(Vector3(1004.0, -0.5, 1000.0), Vector3(20, 1, 20))
	var pair: Array = await _crowd(2, Vector3(1000.0, 0.0, 1000.0), 0.0, def)
	var a = pair[0]
	var b = pair[1]
	a.global_position = Vector3(1003.9, 0.0, 1000.0)   # (cell x 250)
	b.global_position = Vector3(1004.4, 0.0, 1000.0)   # (cell x 251)
	await physics_frame
	await physics_frame
	var found: Array = FS.near(a.global_position, 1.0)
	var too_far: Array = FS.near(a.global_position, 0.3)
	var push: Vector3 = FS.push_apart(a, 2.0)
	var grid_ok: bool = found.has(b) and found.has(a) and not too_far.has(b) and push.x < -1.0 and absf(push.z) < 0.01
	await _crowd_free(pair)
	floor_box.queue_free()
	_check("crowd cost: near() and keeping apart (a grid of 4 m cells): one across a cell's edge is found, one too far isn't, and the push points away from it",
		grid_ok, [found.size(), too_far.size(), push])

	await _near_checks(def)
	await _habit_checks(player, home)

	# The Lab's enemy sections listen to the fighter list: with no level in the Lab (the main menu, the game closing) a fighter
	# coming and going is ignored (it was a script error at quit).
	var lab = root.get_node("Lab")
	var you = lab._player
	lab._player = null
	var tabs = load("res://scripts/lab/lab_enemy_tabs.gd").new()
	var passer: Array = await _crowd(1, home + Vector3(0, 0, -30), 0.0, def)
	await _crowd_free(passer)
	_check("crowd cost: with no level in the Lab its enemy sections ignore a fighter coming and going (no error as the game closes)",
		you != null and tabs.rebuilds == 0 and tabs.titles.is_empty(), [you, tabs.rebuilds, tabs.titles])
	tabs = null
	lab._player = you

	# A walker's path: on a small navmesh made here, a walker standing off it (2 m up, a ledge)
	# with a goal that stays put asks for a path once, not every tick; the goal moving 2 m asks again.
	var region := NavigationRegion3D.new()
	var mesh := NavigationMesh.new()
	var o := Vector3(2000, 0, 2000)
	mesh.vertices = PackedVector3Array([o + Vector3(-10, 0, -10), o + Vector3(10, 0, -10), o + Vector3(10, 0, 10), o + Vector3(-10, 0, 10)])
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	region.navigation_mesh = mesh
	root.add_child(region)
	var body := Node3D.new()
	root.add_child(body)
	body.global_position = o + Vector3(0, 3.0, 0)
	for i in 4:
		await physics_frame
	var NP = load("res://scripts/enemies/movers/nav_path.gd")
	var nav = NP.new()
	var q0: int = NP.queries
	for i in 60:   # (one second)
		nav.next(body, o + Vector3(5, 0, 5), 1.0 / 60.0)
	var still_goal: int = NP.queries - q0
	for i in 30:   # (half a second, the goal 2 m off)
		nav.next(body, o + Vector3(7, 0, 5), 1.0 / 60.0)
	var moved_goal: int = NP.queries - q0 - still_goal
	body.queue_free()
	region.queue_free()
	player.invulnerable = keep_inv
	_check("crowd cost: a walker off the navmesh with a goal that stays put asks for a path once a second at most (asked %d times); the goal 2 m off asks again (%d)" % [still_goal, moved_goal],
		still_goal == 1 and moved_goal == 1, [still_goal, moved_goal])

	# What a shot leaves on the floor (a fire patch) is read ahead as its fighter comes, through a
	# volley, the shot and what it splits into: the first one landing mid-fight read fire.tscn
	# then (~56 ms, a hitch). Proven on a scene nothing else has loaded yet.
	var fresh := ""
	for f: String in ["res://scenes/level_kit/hazards/sweeping_laser.tscn", "res://scenes/level_kit/hazards/moving_saw.tscn", "res://scenes/level_kit/zones/event_zone.tscn", "res://scenes/level_kit/hazards/falling_platform.tscn"]:
		if not ResourceLoader.has_cached(f):
			fresh = f
			break
	var inner = load("res://scripts/projectiles/shot_def.gd").new()
	inner.leave = fresh
	var split = load("res://scripts/projectiles/volley_def.gd").new()
	split.shot = inner
	var outer = load("res://scripts/projectiles/shot_def.gd").new()
	outer.split = split
	var vol = load("res://scripts/projectiles/volley_def.gd").new()
	vol.shot = outer
	var mv = def.moves[0].duplicate()
	mv.volleys.append(vol)
	var wdef = def.duplicate()
	wdef.set("moves", def.moves.filter(func(_m) -> bool: return false))
	wdef.moves.append(mv)
	var warmer: Array = await _crowd(1, home + Vector3(0, 0, -40), 0.0, wdef)
	var reader = load("res://scripts/game/background_reader.gd")
	var read_ahead: bool = fresh != "" and (reader.is_reading(fresh) or reader._kept.has(fresh))
	await _crowd_free(warmer)
	reader.settle()
	reader.forget(fresh)
	_check("crowd cost: what a fighter's shots leave on the floor starts loading as it comes (through its volley, the shot, what it splits into), not as the first lands%s" % ("" if fresh != "" else " - INVALID: every candidate scene was already loaded"),
		read_ahead, [fresh])

	# A big group comes in a few a tick (each fighter is ~1 ms to make: 20 at once was a ~33 ms
	# hitch): 3 at the call, all 8 a few ticks later, `spawned` once with all of them; one killed
	# before the rest came doesn't count as the group cleared.
	var still = def.duplicate()
	still.set("moves", def.moves.filter(func(_m) -> bool: return false))
	var g = _group(home + Vector3(0, 0, -60), still, func(gr) -> void:
		gr.trigger = 2   # CALLED
		gr.pack[0].count = 8)
	var heard := []
	var cleared := [0]
	g.spawned.connect(func(fs: Array) -> void: heard.append(fs.size()))
	g.cleared.connect(func() -> void: cleared[0] += 1)
	await _frames(2)
	g.bring_in()
	var at_call: int = g.fighters.size()
	_group_kill(g)   # (all three that came: the other five aren't in yet)
	var early_clear: int = cleared[0]
	await _frames(6)
	var later: int = g.fighters.size()
	_check("crowd cost: a group of 8 comes in 3 a tick (3 at the call, all 8 a few ticks later), says it came once with all 8, and isn't cleared by killing the first ones before the rest came",
		at_call == 3 and later == 8 and heard == [8] and early_clear == 0 and cleared[0] == 0, [at_call, later, heard, early_clear, cleared[0]])
	_group_kill(g)
	await _frames(2)
	_check("crowd cost: ...and once all 8 are down it is cleared (once)", cleared[0] == 1, [cleared[0]])
	g.queue_free()
	await _frames(3)

	# Feel's per-frame update only drives the posture-broken glow: it stops while there's nothing to
	# show, and a posture break turns it back on (it glows).
	var plain: Array = await _crowd(1, home + Vector3(0, 0, -70), 0.0, def)
	await _frames(2)
	var pf = plain[0]
	var idle_before: bool = pf.feel != null and not pf.feel.is_processing()
	var can_break: bool = pf.posture != null and pf.feel != null and pf.feel.broken_glow.a > 0.0
	if can_break:
		pf.posture.push(pf.posture.max_posture * 2.0, PackedStringArray())
	await _frames(2)
	var glows: bool = can_break and pf.feel.is_processing() and pf.feel.glowing()
	await _crowd_free(plain)
	_check("crowd cost: Feel doesn't update every frame while there's nothing to glow; a posture break turns it on and it glows%s" % ("" if can_break else " - INVALID: needs a fighter with Feel, a posture and a glow colour"),
		idle_before and glows, [idle_before, can_break, glows])


# In a fight it works out where to go a few times a second (Lab > Enemies > All enemies > enemy_think_gap), not every tick:
# it still gets to the same place, turns to you every tick, and attacks on the very tick it would have.
func _think_checks(player, home: Vector3) -> void:
	var F = load("res://scripts/enemies/fighter/fighter.gd")
	var keep: float = F.think_gap
	var pad := _test_box(Vector3(3000.0, -0.5, 3000.0), Vector3(80, 1, 80))
	var def = load("res://resources/enemies/test_dummy/test_dummy.tres").duplicate()
	def.set("phases", def.phases.filter(func(_p) -> bool: return false))
	def.set("moves", def.moves.filter(func(m) -> bool: return m.id == &"slam"))
	def.walk_speed = 6.0
	def.circle_speed = 0.0
	def.rest_min = 0.5
	def.rest_max = 0.5
	var counts := GDScript.new()   # (a walker that counts how often it's told where to go; made here: the tests load before the game does)
	counts.source_code = "extends WalkMover\nvar drives := 0\nfunc drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:\n\tdrives += 1\n\tsuper.drive(f, goal, speed, delta)\n"
	counts.reload()
	var res := {}
	for how: Array in [["old", 0.0, 0], ["new", 0.1, 0], ["boss", 0.1, 3]]:
		F.think_gap = how[1]
		def.tier = how[2]
		player.global_position = Vector3(3000.0, 1.0, 3000.0)
		player.velocity = Vector3.ZERO
		var mover = counts.new()
		var one: Array = await _crowd(1, Vector3(3000.0, 0.0, 2984.0), 0.0, def, mover)
		var f = one[0]
		f.rotation.y = 2.0
		f.brain_on = true
		f.notice()
		mover.drives = 0
		var fought := 0
		var turned := 0
		var started := -1
		for i in 600:
			var was: float = f.rotation.y
			var by: StringName = f.situation
			await physics_frame
			if by == &"fight" and f.situation == &"fight":
				fought += 1
				if i < 10 and f.rotation.y != was:
					turned += 1
			if f.move != null and f.move.is_attack():
				started = i
				break
		res[how[0]] = [mover.drives, fought, turned, started, f.global_position.distance_to(player.global_position)]
		await _crowd_free(one)
	F.think_gap = keep
	pad.queue_free()
	player.global_position = home
	player.velocity = Vector3.ZERO
	var o: Array = res["old"]
	var n: Array = res["new"]
	_check("crowd cost: an enemy works out where to go a few times a second, a boss every tick; it turns every tick and attacks at the same moment, from the same place",
		o[3] > 30 and absi(o[3] - n[3]) <= 2 and absf(o[4] - n[4]) < 0.4 and n[0] < o[0] * 0.35 and n[0] > 3 and n[2] == o[2] and n[2] > 5 and res["boss"][0] == o[0], res)


# Looking far round (more cells than anybody stands in) goes over the taken cells only: the same ones, in the same order, as cell by cell. A
# question that one answer settles (any_near) says the same as the whole list.
func _near_checks(def) -> void:
	var at := Vector3(1200.0, 0.0, 1200.0)
	var floor_box := _test_box(at + Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	var them: Array = await _crowd(9, at, 13.0, def)
	await physics_frame
	var differs := []
	var ways := {"cell by cell": 0, "taken cells": 0}
	for r: float in [3.0, 9.0, 14.0, 27.0, 45.0]:
		for off: Vector3 in [Vector3.ZERO, Vector3(11.0, 0.0, -7.0)]:
			var grid: Dictionary = FS._grid_now()
			var from: Vector3 = at + off
			var plain := []
			var cells := 0
			for cx in range(floori((from.x - r) / FS.CELL), floori((from.x + r) / FS.CELL) + 1):
				for cz in range(floori((from.z - r) / FS.CELL), floori((from.z + r) / FS.CELL) + 1):
					cells += 1
					for e: Array in grid.get(Vector2i(cx, cz), []):
						if (e[1] as Vector3).distance_to(from) <= r:
							plain.append(e[0])
			ways["taken cells" if cells > grid.size() else "cell by cell"] += 1
			var found: Array = FS.near(from, r)
			var last = them[8]
			var one: bool = FS.any_near(from, r, func(f) -> bool: return f == last)
			if found != plain or one != plain.has(last) or FS.any_near(from, r, func(_f) -> bool: return false):
				differs.append([r, off, plain.size(), found.size(), one])
	var all_round: int = FS.near(at, 45.0).size()
	await _crowd_free(them)
	floor_box.queue_free()
	_check("crowd cost: who's near is the same list in the same order, looking cell by cell or (far round) only where somebody stands; asking for just one says the same",
		differs.is_empty() and all_round == 9 and ways["cell by cell"] > 0 and ways["taken cells"] > 0, [differs, all_round, ways])


# Only one that answers how you fight (or whose later phase does) keeps count of it.
func _habit_checks(player, home: Vector3) -> void:
	var def = load("res://resources/enemies/test_dummy/test_dummy.tres").duplicate()
	var later: Array = def.phases.filter(func(p) -> bool: return p != null and p.answers_habits)
	var plain = def.duplicate()
	plain.set("phases", def.phases.filter(func(_p) -> bool: return false))
	var pad := _test_box(Vector3(3100.0, -0.5, 3100.0), Vector3(40, 1, 40))
	player.global_position = Vector3(3100.0, 1.0, 3100.0)
	player.velocity = Vector3.ZERO
	var one: Array = await _crowd(1, Vector3(3100.0, 0.0, 3097.5), 0.0, plain)
	var two: Array = await _crowd(1, Vector3(3106.0, 0.0, 3097.5), 0.0, def)
	for g in [one[0], two[0]]:
		g.target = player
		g.notice()
		g._go(&"fight")   # (its brain stays off: it only stands and watches)
	await _frames(20)
	var counts := [one[0].habits._t.size(), two[0].habits._t.size()]
	plain.answers_habits = true   # (switched on in the Lab while it's alive)
	await _frames(20)
	counts.append(one[0].habits._t.size())
	await _crowd_free(one)
	await _crowd_free(two)
	pad.queue_free()
	player.global_position = home
	player.velocity = Vector3.ZERO
	_check("crowd cost: how you fight is counted by one whose later phase answers it, not by one that never does, and from the moment that's switched on",
		later.size() > 0 and counts[0] == 0 and counts[1] > 0 and counts[2] > 0, [later.size(), counts])
