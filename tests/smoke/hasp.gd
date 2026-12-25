extends "res://tests/helpers/fight_suite.gd"
## HASP, the first new enemy (docs/design/enemies_and_bosses_talk.md), and the kit pieces it brought:
## circling, planted feet, leaping at you, waiting for its moment, the knock-down, hiding when
## you're out of reach, waves in an arena, the light that says what it's doing.


func sections() -> Array:
	return [
		section("hasp", "The Hasp: circling, its leap, the knock-down, hiding, the light that says what it does", func() -> void: await _hasp_checks(_p())),
		section("haspmode", "The Hasp's own fight: one first, then a pack", func() -> void: await _hasp_mode_checks()).on_main(),
	]


func _hasp_checks(player) -> void:
	var FS2 = load("res://scripts/enemies/fighter/fighters.gd")
	var TR = load("res://scripts/combat/threat_reader.gd")
	var Combat2 = _combat()
	var inv: bool = player.invulnerable
	var was_at: Vector3 = player.global_position
	player.invulnerable = true
	var at := Vector3(0, 300, 900)
	# Its small bar hangs just over its body, not through it (it has no head to aim at: head_height 0).
	var tall = await _hasp_at(player, at, 12.0)
	var over: float = tall.over_head().y - tall.global_position.y
	# From wherever you look (from under it too, as at something flying over you): on your screen the bar
	# is above all of its body, and close to it.
	var through := []
	tall.set_physics_process(false)   # (no floor here: it would fall out of view)
	tall.global_position = at
	for spot: Vector3 in [Vector3(0, 0.1, 12), Vector3(0, 0.1, 5), Vector3(0, -7, 3), Vector3(2, -12, 6), Vector3(0, 8, 5)]:
		var eye: Camera3D = player.camera
		_put(player, at + spot)
		player.set_physics_process(false)
		for k in 3:   # (the view follows a frame behind)
			_aim_at(player, at + Vector3.UP)
			await _frames(8)
		var bar: Vector2 = eye.unproject_position(tall.over_head())
		var top_px := INF
		for m in tall.get_node("Body").find_children("*", "MeshInstance3D", true, false):
			for i in 8:
				top_px = minf(top_px, eye.unproject_position(m.global_transform * m.mesh.get_aabb().get_endpoint(i)).y)
		if bar.y < 0.0 or bar.y + 4.0 > top_px or top_px - bar.y > 90.0:   # (the bar is 4 pixels thick, hanging down from its spot)
			through.append([spot, bar.y, top_px])
		player.set_physics_process(true)
	_put(player, at + Vector3(0, 0.1, 12))
	player.set_physics_process(false)
	_aim_at(player, at + Vector3.UP)
	await _frames(30)
	tall.size = 2.0
	await _frames(30)
	var over_big: float = tall.over_head().y - tall.global_position.y
	player.set_physics_process(true)
	tall.set_physics_process(true)
	# It hears you near, wall or not, but not from a floor up.
	tall.size = 1.0
	tall.brain_on = true
	tall.def = tall.def.duplicate()
	tall.def.sight_range = 0.0   # (hearing only)
	tall.situation = &"idle"
	var hear_r: float = tall.def.hear_range
	_put(player, at + Vector3(0, hear_r + 3.0, 1.0))
	player.velocity = Vector3.ZERO
	tall._idle_update(0.016)
	var deaf_up: bool = tall.situation == &"idle"
	_put(player, at + Vector3(0, 0.1, hear_r * 0.5))
	tall.def.sight_range = 99.0
	tall._idle_update(0.016)
	var hears: bool = tall.situation != &"idle"
	_check("hasp: its bar hangs over its body as you see it, from under it too (higher when it's bigger); it hears you near, not from a floor above",
		over > 1.9 and over < 2.9 and over_big > over + 1.5 and through.is_empty() and deaf_up and hears, [through, over, over_big, hear_r, deaf_up, hears])
	await _crowd_free([tall])
	var floor_box = _test_box(at + Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	await _frames(2)

	# Circling, on planted feet: it stays at its distance and goes round you; a foot that isn't
	# stepping doesn't move.
	var f = await _hasp_at(player, at, 7.5, {"circle_turn": Vector2(30, 30)})
	f.reflexes.reflexes.clear()
	f.notice()
	f.brain_on = true
	for m in f.def.moves:
		f.blocked[m.id] = true
	var legs = f.get_node("Body/Legs")
	await _frames(60)
	var around := 0.0
	var near := INF
	var far := 0.0
	var slid := 0.0
	var steps := 0
	var dir0: Vector3 = f.global_position - player.global_position
	for i in 180:
		var feet0: Array = legs.feet()
		var down0 := [legs._step[0] >= 1.0, legs._step[1] >= 1.0]
		await physics_frame
		var dir: Vector3 = f.global_position - player.global_position
		around += absf(Vector2(dir0.x, dir0.z).angle_to(Vector2(dir.x, dir.z)))
		dir0 = dir
		near = minf(near, Vector2(dir.x, dir.z).length())
		far = maxf(far, Vector2(dir.x, dir.z).length())
		for k in 2:
			if down0[k] and legs._step[k] >= 1.0:
				slid = maxf(slid, feet0[k].distance_to(legs.feet()[k]))
			elif down0[k]:
				steps += 1
	_check("hasp: between attacks it circles you at its distance (over 35 degrees in 3 s, 6 to 9 m), stepping: a foot that's down doesn't slide",
		rad_to_deg(around) > 35.0 and near > 6.0 and far < 9.0 and slid < 0.03 and steps >= 6, [rad_to_deg(around), near, far, slid, steps])
	await _crowd_free([f])

	# Patience: give it nothing and it doesn't leap at once, but it does in the end.
	f = await _hasp_at(player, at, 7.5)
	f.reflexes.reflexes.clear()
	f.notice()
	f.brain_on = true
	var leapt := [-1]
	var tick := [0]
	f.move_started.connect(func(id: StringName) -> void: if id == &"leap" and leapt[0] < 0: leapt[0] = tick[0])
	for i in 330:
		await physics_frame
		tick[0] += 1
	_check("hasp: give it nothing and it waits, then leaps anyway (its patience: 1.5 s, a fifth more or less)",
		leapt[0] > 65 and leapt[0] < 140, leapt[0])
	await _crowd_free([f])

	# Its moment: each way you commit starts the leap well before its patience runs out; with a
	# wall between, or another one attacking on the tickets, it doesn't.
	var got := {}
	for kind: int in [TR.LAND, TR.DASHED, TR.HOOKED, TR.HEAL]:
		f = await _hasp_at(player, at, 7.5)
		got[TR.NAMES[kind]] = await _hasp_moment(f, player, kind)
		await _crowd_free([f])
	f = await _hasp_at(player, at, 7.5)
	var nothing: bool = await _hasp_moment(f, player, 0)
	await _crowd_free([f])
	var wall = _test_box(at + Vector3(0, 3, 4), Vector3(40, 6, 0.5))
	f = await _hasp_at(player, at, 7.5)
	var through_wall: bool = await _hasp_moment(f, player, TR.DASHED)
	await _crowd_free([f])
	wall.queue_free()
	f = await _hasp_at(player, at, 7.5)
	var other = _spawn_fighter(at + Vector3(12, 0, 0), {}, HASP)
	other.target = player
	await _frames(2)
	other.situation = &"move"
	other.move = other.def.moves[0]
	other.set_physics_process(false)
	var took: bool = FS2.take_ticket(other)
	var out_of_turn: bool = await _hasp_moment(f, player, TR.DASHED)
	await _crowd_free([f, other])
	_check("hasp: landing, dashing, hooking or drinking each bring the leap at once; without one it waits; not through a wall, and not while another one's attack holds the tickets",
		got.values().all(func(v) -> bool: return v) and got.size() == 4 and not nothing and not through_wall and took and not out_of_turn,
		[got, nothing, through_wall, took, out_of_turn])
	# The reader tells it: really landing, dashing and hooking are what it sees.
	f = await _hasp_at(player, at, 7.5)
	var reader = TR.find(tree)
	var told := []
	for sig: Array in [["landed", [8.0], TR.LAND], ["landed", [1.0], 0], ["dashed", [], TR.DASHED], ["did", [&"hooked"], TR.HOOKED]]:
		await _frames(25)
		player.callv("emit_signal", [sig[0]] + sig[1])
		await _frames(2)
		told.append(reader.read(f) & (TR.LAND | TR.DASHED | TR.HOOKED) == sig[2])
	_check("hasp: the threat reader sees you land (not a small step down), dash any way and hook anything", told == [true, true, true, true], told)
	await _crowd_free([f])

	# The leap: at you standing still it lands its 25; it aims where you're heading; moved aside
	# once it's in the air, it misses and skids past where you were, open.
	player.invulnerable = false
	player.health = player.max_health
	f = await _hasp_at(player, at, 8.0)
	f.force_move(&"leap")
	await _hasp_stage(f, 3)
	var lost: float = player.max_health - player.health
	var fs_far: float = f.global_position.distance_to(player.global_position)
	await _crowd_free([f])
	player.invulnerable = true
	f = await _hasp_at(player, at, 8.0)
	for i in 20:   # (really running: it goes by what you do, not by one tick)
		player.velocity = Vector3(6, 0, 0)
		await physics_frame
	var ran: float = player.velocity.x
	f.start_move(f.def.moves[0])
	var lead: Vector3 = load("res://scripts/enemies/fighter/fighter_leaps.gd").lands_at(f, 0.5) - player.global_position
	player.velocity = Vector3.ZERO
	await _crowd_free([f])
	player.invulnerable = false
	player.health = player.max_health
	f = await _hasp_at(player, at, 8.0)
	var hits := [0]
	f.struck.connect(func(_h) -> void: hits[0] += 1)
	f.force_move(&"leap")
	await _until(func() -> bool: return f.flight != null, 60)
	var flew: bool = f.flight != null
	_put(player, at + Vector3(4, 0.1, 8))
	await _hasp_stage(f, 3)
	await _frames(10)
	var open_now: bool = f.target_facts(f.global_position) & WeaponEffect.T_OPENING != 0
	_check("hasp: the leap hits you for 25 and bounces off; it aims where you're heading (half a second of your running ahead); step aside once it's in the air and it misses and skids on past, open",
		absf(lost - 25.0) < 0.6 and fs_far > 1.0 and absf(lead.x - ran * 0.5) < 0.2 and ran > 4.0 and flew and hits[0] == 0 and f.global_position.z > at.z + 8.8 and open_now,
		[lost, fs_far, lead, ran, flew, hits[0], f.global_position - at, open_now])
	await _crowd_free([f])
	player.invulnerable = true

	# A wall in its way stops the leap: it never ends up on the other side.
	f = await _hasp_at(player, at, 8.0)
	f.force_move(&"leap")
	await _frames(20)
	wall = _test_box(at + Vector3(0, 5, 4), Vector3(40, 10, 0.5))
	await _hasp_stage(f, 3)
	await _frames(20)
	_check("hasp: a wall stops its leap", f.global_position.z < at.z + 4.0 and f.global_position.z > at.z + 1.0, f.global_position - at)
	wall.queue_free()
	await _crowd_free([f])

	# The knock-down: a strong hit on its core while it folds drops it; weak ones don't; pellets
	# together count as one; more hits don't cut the opening short; on its legs or after the leap: no.
	var res := {}
	for how: String in ["weak", "strong", "pellets", "spread", "before", "body", "recover", "air"]:
		f = await _hasp_at(player, at, 8.0, {"max_health": 5000.0})
		if how == "before":   # (what you did during the leap before this one doesn't count for it)
			f.force_move(&"leap")
			await _frames(10)
			f.receive_hit(Combat2.hit_info(&"hit", 2.1, f.get_weak_spot()[0]))
		f.force_move(&"leap")
		await _frames(8 if how == "spread" else 20)
		if how == "recover":
			await _hasp_stage(f, 3)
			await _frames(3)
		elif how == "air":
			await _until(func() -> bool: return f.flight != null, 60)
			await _frames(6)
		var spot: Vector3 = f.get_weak_spot()[0]
		if how == "body":
			spot = f.global_position + Vector3.UP * 1.75
		for i in {"pellets": 8, "spread": 4}.get(how, 1):
			f.receive_hit(Combat2.hit_info(&"hit", {"weak": 0.9, "pellets": 0.36, "spread": 0.61, "before": 1.2}.get(how, 2.7), spot))   # (its core knocks at 3.6)
			if how == "spread":   # (a rifle: four bullets over a third of a second, the last one drops it)
				res["third"] = f.is_down() if i == 2 else res.get("third", false)
				await _frames(6)
		res[how] = f.is_down()
		if how == "strong":
			var t := 0
			while f.is_down() and t < 200:
				if t == 30:
					f.receive_hit(Combat2.hit_info(&"hit", 1.8, f.get_weak_spot()[0]))
				await physics_frame
				t += 1
			res["open_for"] = t
		if how == "air":
			res["fell"] = await _until(func() -> bool: return f.is_on_floor(), 60)
		await _crowd_free([f])
		await _hitstop_over()
	_check("hasp: 3.6 damage on its core while it folds or flies drops it (it falls), in one hit, in pellets or over four rifle bullets, for 1.5 s however much more you hit it; less, hits before the leap, on its body or after it landed don't",
		not res["weak"] and res["spread"] and not res["third"] and not res["before"] and res["strong"] and res["pellets"] and res["air"] and res["fell"] and not res["body"] and not res["recover"] and absi(res["open_for"] - 90) <= 4, res)

	# Shooting it: its legs can be shot where you see them (a ray as the guns cast it, at each shin's
	# foot end, outside its body), and its core answers as a weak spot: the critical marker and sound,
	# half again the damage; its legs don't. A hit knocks its body back, away from you, and it swings back.
	f = await _hasp_at(player, at, 8.0, {"max_health": 5000.0})
	var shot_legs := []
	for leg: String in ["ShinL", "ShinR", "ThighL", "ThighR"]:
		var n = f.get_node("Body/Legs/" + leg)
		var to: Vector3 = n.global_position
		var q := PhysicsRayQueryParameters3D.create(to + Vector3(0, 0, 4), to + Vector3(0, 0, -1), 64)
		var got_leg: Dictionary = f.get_world_3d().direct_space_state.intersect_ray(q)
		shot_legs.append(not got_leg.is_empty() and got_leg.collider.fighter == f)
	var leg_hit = f.receive_hit(Combat2.hit_info(&"hit", 10.0, f.get_node("Body/Legs/ShinL").global_position))
	var core_hit = f.receive_hit(Combat2.hit_info(&"hit", 10.0, f.get_weak_spot()[0]))
	await _frames(20)
	var still: Vector3 = f.get_node("Body/Core").global_position
	var back_hit = Combat2.hit_info(&"hit", 10.0, f.get_weak_spot()[0])
	back_hit.from_dir = Vector3(0, 0, -1)
	f.receive_hit(back_hit)
	var jolt := 0.0
	for i in 8:
		await _frames(1)
		jolt = maxf(jolt, still.z - f.get_node("Body/Core").global_position.z)
	await _frames(30)
	var settled: float = still.distance_to(f.get_node("Body/Core").global_position)
	_check("hasp: its legs can be shot; its core shows as a critical (15 for a 10) and its legs don't (10); a hit knocks its core back from you (over 15 cm) and it swings back",
		shot_legs == [true, true, true, true] and not leg_hit.crit and is_equal_approx(leg_hit.damage, 10.0) and core_hit.crit and is_equal_approx(core_hit.damage, 15.0) and jolt > 0.15 and settled < 0.02,
		[shot_legs, leg_hit.crit, leg_hit.damage, core_hit.crit, core_hit.damage, jolt, settled])
	await _crowd_free([f])

	# The second leap: a miss sends it straight into another (here always), once, with its whole warning
	# again; after one that hit you, or with you out of its reach, it hops back instead.
	var again := {}
	for how: String in ["miss", "hit", "high"]:
		f = await _hasp_at(player, at, 8.0)
		var leap = f.def.moves[0].duplicate()
		leap.after_miss_chance = 1.0
		f._by_id[&"leap"] = leap
		var went := []
		var times := []
		var clock := [0]
		f.move_started.connect(func(id: StringName) -> void: went.append(id); times.append(clock[0]))
		f.force_move(&"leap")
		var aside := 0
		for i in 340:
			if how != "hit" and f.flight != null and aside == 0:
				aside = 1
				_put(player, at + Vector3(6, 0.1, 8) if how == "miss" else at + Vector3(0, 12.0, 8))
			elif how == "miss" and aside == 1 and went.size() == 2 and f.flight != null:
				aside = 2
				_put(player, at + Vector3(0, 0.1, 0))
			elif how == "hit" and f.stage == 3:   # (hit: back to where a second leap could reach you)
				_put(player, at + Vector3(0, 0.1, 12))
			elif how == "high":
				player.velocity = Vector3.ZERO
				if aside == 1:
					_put(player, at + Vector3(0, 12.0, 8))
			await physics_frame
			clock[0] += 1
		again[how] = went
		if how == "miss" and times.size() > 1:
			again["gap"] = times[1] - times[0]
		await _crowd_free([f])
		await _hitstop_over()
	_check("hasp: dodge its leap and it may leap again after its opening (over 1.5 s after the first began), never a third time; if it hit you or can't reach you, it hops back",
		again["miss"] == [&"leap", &"leap", &"hop"] and again["gap"] > 90 and again["hit"] == [&"leap", &"hop"] and again["high"] == [&"leap", &"hop"], again)

	# Its death: the body flies apart the way your shot went, bounces and clears itself away.
	f = await _hasp_at(player, at, 8.0)
	var fx = root.get_node("Fx")
	var kill = Combat2.hit_info(&"hit", 5000.0, f.get_weak_spot()[0])
	kill.from_dir = Vector3(0, 0, -1)
	f.receive_hit(kill)
	await _frames(12)
	var flying: Array = fx.kills.pieces.filter(func(x) -> bool: return is_instance_valid(x))
	var middle := 0.0
	for x in flying:
		middle += (x.global_position.z - at.z) / maxf(flying.size(), 1.0)
	var hidden: bool = not f.get_node("Body").visible
	await _frames(150)
	var left_over: int = fx.kills.pieces.filter(func(x) -> bool: return is_instance_valid(x)).size()
	_check("hasp: killed, it flies apart into its 9 pieces the way your shot went, and they're gone 2.5 s later",
		flying.size() == 9 and middle < -0.4 and hidden and left_over == 0, [flying.size(), middle, hidden, left_over])
	await _crowd_free([f])

	# Killed by a real slash of the sword, it's cut in two along it: everything over the cut in one half,
	# everything under it in the others, no burst; then they fall, and they're gone. Any other weapon
	# (above), or the Lab's switch off: the burst.
	var held: int = player.arsenal.weapon
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	var halves := func() -> Array: return fx.world().get_children().filter(func(c: Node) -> bool: return c is RigidBody3D and c.mass == 5.0 and not c.is_queued_for_deletion())
	var dies = load("res://resources/fx/kills/hasp.tres")   # (how a Hasp dies, its own)
	var cuts := {}
	var never_gone := false
	for on: bool in [true, false]:
		dies.cut.enabled = on
		f = await _hasp_at(player, at, 2.2)
		_aim_at(player, at + Vector3.UP * 1.3)
		f.health.health = 0.05
		var broke_were: int = fx.kills.pieces.filter(func(x) -> bool: return is_instance_valid(x)).size()
		player.sword.slash()
		await _until(func() -> bool: return f.health.is_dead, 60)
		await _until(func() -> bool: return not f.get_node("Body").visible, 60)
		if on:   # (the cut is worked out on other threads: a copy of the body stands there meanwhile, never nothing)
			var Work = load("res://scripts/fx/body_cutter.gd").Work
			var copies: Array = fx.world().get_children().filter(func(c: Node) -> bool: return c.get_script() == Work and c.visible)
			never_gone = not halves.call().is_empty() or (copies.size() == 1 and copies[0].get_child_count() >= 9)
			await _until(func() -> bool: return not halves.call().is_empty(), 600)
		var bodies: Array = halves.call()
		var astray := 0   # (corners of a half on the wrong side of the cut)
		var above := 0
		var faces := 0
		if f.death.cut != null and not bodies.is_empty():
			var pl: Plane = f.death.cut.plane
			for m in bodies:   # (the cut that was really made: it may have been moved into the body)
				for c in m.get_children():
					if c is MeshInstance3D and c.material_override is ShaderMaterial:
						faces += 1
						pl = Plane(pl.normal, c.global_transform * (c.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0] as Vector3))
			for h in bodies:
				var signs := {}
				for c in h.get_children():
					if c is MeshInstance3D and not c.material_override is ShaderMaterial:
						for s in c.mesh.get_surface_count():
							for v: Vector3 in c.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
								var d := pl.distance_to(c.global_transform * v)
								if absf(d) > 0.01:
									signs[d > 0.0] = true
				astray += 1 if signs.size() != 1 else 0
				above += 1 if signs.has(true) else 0
		var heights: Array = bodies.map(func(h: Node3D) -> float: return h.global_position.y)
		await _frames(50)
		var fell: bool = bodies.any(func(h: Variant) -> bool: return is_instance_valid(h) and h.linear_velocity.length() > 0.5 or is_instance_valid(h) and absf(h.global_position.y - heights[bodies.find(h)]) > 0.2)
		cuts[on] = {dead = f.health.is_dead, n = bodies.size(), astray = astray, over = above, faces = faces, fell = fell,
			burst = fx.kills.pieces.filter(func(x) -> bool: return is_instance_valid(x)).size() - broke_were}
		if on:
			await _frames(ceili((dies.cut.stay_time + dies.cut.fade_out) * 60.0) + 30)
			cuts["left"] = halves.call().size()
		await _crowd_free([f])
	dies.cut.enabled = true
	_check("clean cut: killed by the sword it falls in two along the slash, each half whole on its own side, its inside closed, no burst; gone later; switched off it bursts",
		never_gone and cuts[true].dead and cuts[true].n >= 2 and cuts[true].over >= 1 and cuts[true].over < cuts[true].n and cuts[true].astray == 0 and cuts[true].faces >= 2
		and cuts[true].fell and cuts[true].burst <= 0 and cuts["left"] == 0 and cuts[false].dead and cuts[false].n == 0 and cuts[false].burst == 9, [never_gone, cuts])
	await _frames(150)
	await _hold_weapon(player, held)

	# Killed by a real punch, it flies off whole the way you look and breaks on the wall it hits, its burst
	# there; with nothing to hit (an open place) it breaks in the air, as far off as it's set; a hook punch
	# would throw it harder; switched off it bursts where it stood.
	var ways := {}
	for how: String in ["wall", "open", "off"]:
		dies.punch.enabled = how != "off"
		dies.punch.farthest = 12.0 if how == "open" else 40.0
		dies.punch.gravity = 0.0 if how == "open" else 1.0   # (the floor ends nothing: only the distance can)
		dies.punch.lift = 0.0 if how == "open" else 3.0
		var high := Vector3(0, 60, 0) if how == "open" else Vector3.ZERO
		var block = _test_box(at + Vector3(0, 3, -9), Vector3(12, 8, 1)) if how == "wall" else null
		f = await _hasp_at(player, at, 1.6)
		if how == "open":
			f.set_physics_process(false)
			f.global_position = at + high
			_put(player, at + high + Vector3(0, 0.1, 1.6))
		_aim_at(player, f.global_position + Vector3.UP * 1.4)
		f.health.health = 0.05
		player.fist.punch()
		await _until(func() -> bool: return f.health.is_dead, 30)
		var stood: Vector3 = f.global_position
		await _until(func() -> bool: return not f.get_node("Body").visible, 60)
		var thrown: Array = fx.world().get_children().filter(func(c: Node) -> bool: return c.has_signal("broke"))
		var ended := []
		if not thrown.is_empty():
			thrown[0].broke.connect(func(p: Vector3, _out: Vector3) -> void: ended.append(p))
		var early: int = fx.kills.pieces.filter(func(x) -> bool: return is_instance_valid(x)).size()
		await _until(func() -> bool: return not ended.is_empty(), 1 if thrown.is_empty() else 240)
		await _frames(2)
		ways[how] = {dead = f.health.is_dead, flew = thrown.size(), early = early, far = snappedf(ended[0].distance_to(stood), 0.1) if not ended.is_empty() else -1.0,
			pieces = fx.kills.pieces.filter(func(x) -> bool: return is_instance_valid(x)).size(),
			left = fx.world().get_children().filter(func(c: Node) -> bool: return c.has_signal("broke") and not c.is_queued_for_deletion()).size()}
		if block != null:
			block.queue_free()
		await _crowd_free([f])
		await _hitstop_over()
		await _frames(150)
	dies.punch.enabled = true
	_check("punch kill: killed by your fist it flies off whole and breaks into its 9 pieces on the wall; in the open it breaks in the air at the distance set; switched off it bursts where it stood",
		ways["wall"].flew == 1 and ways["wall"].early == 0 and ways["wall"].far > 6.0 and ways["wall"].far < 10.0 and ways["wall"].pieces == 9 and ways["wall"].left == 0
		and ways["open"].flew == 1 and ways["open"].far > 11.0 and ways["open"].far < 14.0 and ways["open"].left == 0
		and ways["off"].dead and ways["off"].flew == 0 and ways["off"].pieces == 9, ways)

	await _burnt_kill_checks(player, at)

	# Your parry: a perfect guard on the leap costs you nothing and it's down for 2 s.
	var slot_was: int = player.arsenal.weapon
	await _hold_weapon(player, load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	player.invulnerable = false
	player.health = player.max_health
	f = await _hasp_at(player, at, 8.0)
	player.rotation.y = 0.0   # (facing it: it comes from -z)
	player.head.rotation.x = 0.0
	f.force_move(&"leap")
	var downs := []
	f.knocked_down.connect(func(t: float) -> void: downs.append(t))
	var sword = player.sword
	await _until(func() -> bool: return f.flight != null and f.global_position.distance_to(player.global_position) < 3.6, 90)
	sword.force_guard = true
	await _until(func() -> bool: return not downs.is_empty(), 30)
	var panes: int = root.get_node("Fx").world().get_children().filter(func(c) -> bool: return c.has_method(&"falling")).size()
	_check("hasp: parry its leap (a perfect guard): you lose nothing, the air cracks and it's down for 2 s",
		panes == 1 and downs == [2.0] and f.is_down() and is_equal_approx(player.health, player.max_health), [downs, f.is_down(), player.health])
	sword.force_guard = false
	await _crowd_free([f])
	await _hold_weapon(player, slot_was)
	player.invulnerable = true

	# Out of its reach it doesn't leap: it goes where you can't see it. On a low roof it still reaches you.
	var tower = _test_box(at + Vector3(0, 4, 10), Vector3(4, 8, 4))
	var block = _test_box(at + Vector3(-6, 2.5, -2), Vector3(5, 5, 1))
	var FG = load("res://scripts/enemies/fighter/fighter_ground.gd")
	f = await _hasp_at(player, at, 8.0)
	_put(player, at + Vector3(0, 8.1, 8.2))
	f.notice()
	f.brain_on = true
	var leaps := [0]
	f.move_started.connect(func(id: StringName) -> void: if id == &"leap": leaps[0] += 1)
	await _frames(5)
	var seen_first: bool = not FG.hidden_at(f, f.global_position)
	await _frames(240)
	# (from then on it stays there: hidden at every look for 2.5 s, not moving)
	var stood: Vector3 = f.global_position
	var hid := true
	for i in 15:
		await _frames(10)
		hid = hid and FG.hidden_at(f, f.global_position) and f.global_position.distance_to(stood) < 0.3
	_put(player, at + Vector3(0, 0.1, -10))
	var back: bool = await _until(func() -> bool: return leaps[0] > 0, 500)
	_check("hasp: stand where it can't reach you and it doesn't leap, it gets out of your sight; come down and it comes for you again",
		seen_first and hid and back and leaps[0] >= 1, [seen_first, hid, back, leaps[0], f.global_position - at])
	tower.queue_free()
	block.queue_free()
	await _crowd_free([f])

	# You on a ledge in its reach, it right under you: it can't see you there, so it comes out to where
	# it does, and leaps (it stood under the ledge for good before, 2026-12-15).
	var ledge = _test_box(at + Vector3(0, 4.25, 6), Vector3(14, 0.5, 5))
	f = await _hasp_at(player, at, 8.0)
	_put(player, at + Vector3(0, 4.6, 6))
	f.global_position = at + Vector3(0, 0.05, 6)
	await _frames(3)
	var blind: bool = not f.sees(player)
	leaps[0] = 0
	f.move_started.connect(func(id: StringName) -> void: if id == &"leap": leaps[0] += 1)
	f.notice()
	f.brain_on = true
	var came_out: bool = await _until(func() -> bool: return leaps[0] > 0, 600)
	_check("hasp: right under your ledge, where it can't see you, it comes out to where it can and leaps at you", blind and came_out, [blind, came_out, f.global_position - at])
	ledge.queue_free()
	await _crowd_free([f])

	# On the low roof (3.5 m) its leap still reaches you; stay glued to it and it kicks you off, for 10.
	var roof = _test_box(at + Vector3(0, 3.25, 9), Vector3(8, 0.5, 4))
	player.invulnerable = false
	player.health = player.max_health
	f = await _hasp_at(player, at, 8.5)
	_put(player, at + Vector3(0, 3.6, 8.5))
	await _frames(3)
	var may: bool = f.can_use(f.def.moves[0]) if f.has_method("can_use") else true
	f.force_move(&"leap")
	await _hasp_stage(f, 3)
	var roof_lost: float = player.max_health - player.health
	roof.queue_free()
	await _crowd_free([f])
	player.health = player.max_health
	f = await _hasp_at(player, at, 1.6)
	f.reflexes.reflexes.clear()
	f.notice()
	f.brain_on = true
	var first := []
	f.move_started.connect(func(id: StringName) -> void: first.append(id))
	await _until(func() -> bool: return player.health < player.max_health, 180)
	_check("hasp: on a low roof its leap still reaches you (25); stand right next to it and it kicks you, for 10",
		may and absf(roof_lost - 25.0) < 0.6 and not first.is_empty() and first[0] == &"swipe" and absf(player.max_health - player.health - 10.0) < 0.6,
		[may, roof_lost, first, player.max_health - player.health])
	await _crowd_free([f])
	player.invulnerable = true

	var h = load("res://scripts/enemies/moves/hit_def.gd").new()
	var kept := []
	for d: float in [10.0, 15.0, 22.0]:
		h.damage = d
		ResourceSaver.save(h, "user://test_hit.tres")
		kept.append(ResourceLoader.load("user://test_hit.tres", "", ResourceLoader.CACHE_MODE_IGNORE).damage)
	DirAccess.remove_absolute("user://test_hit.tres")
	_check("kit hit: the damage you save in a hit's file is the damage it loads with", kept == [10.0, 15.0, 22.0], kept)

	# Its light: dim while it walks, white from the fold to the landing, flickering while it's open,
	# off when it's dead; a step aside doesn't light it.
	var SL = load("res://scripts/enemies/fighter/state_light.gd")
	f = await _hasp_at(player, at, 12.0)
	var moods := [SL.mood_of(f)]
	f.force_move(&"sidestep")
	await _frames(5)
	moods.append(SL.mood_of(f))
	f.force_move(&"leap")
	await _frames(10)
	moods.append(SL.mood_of(f))
	await _frames(2)
	var glow: float = f.get_node("Light")._mat.emission_energy_multiplier
	await _hasp_stage(f, 3)
	moods.append(SL.mood_of(f))
	f.knock_down(1.0)
	moods.append(SL.mood_of(f))
	f.health.take_damage(99999.0, f.global_position, false)
	moods.append(SL.mood_of(f))
	_check("hasp: its light says what it's doing: calm, calm on a step aside, the warning as it folds (bright), open after it lands and when it's down, off when it's dead",
		moods == [0, 0, 1, 2, 2, 3] and glow > 5.0, [moods, glow])
	await _crowd_free([f])

	floor_box.queue_free()
	_put(player, was_at)
	player.invulnerable = inv


## Does it leap within a third of a second of you committing (`kind`, 0 = nothing)? (Its chance made certain.)
func _hasp_moment(f, player, kind: int) -> bool:
	for r in f.reflexes.reflexes:
		if r.move == &"leap":
			r = r.duplicate()
			r.chance = 1.0
			f.reflexes.reflexes.clear()
			f.reflexes.reflexes.append(r)
			break
	f.notice()
	f.brain_on = true
	await _frames(30)
	if f.situation != &"fight":
		return false
	if kind != 0:
		load("res://scripts/combat/threat_reader.gd").find(tree).announce(kind, player.global_position, 40.0)
	await _frames(20)
	return f.move != null and f.move.id == &"leap"


## Its mode: the arena has one first, then a pack of three; only one of the pack attacks at a time;
## the fight is won when the last one's down.
func _hasp_mode_checks() -> void:
	var lab = root.get_node("Lab")
	await _switch_mode(15, 20)
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	var a = run.fight
	_check("hasp mode: no boss, so no 3-2-1: it's on at once and you can move", run.state == run.State.FIGHT and not player.controls_locked and a.main_fighter().brain_on and not a.has_boss(),
		[run.state, player.controls_locked, a.has_boss()])
	# A closed room: from any spot in it, up and all round, there's a wall or the ceiling in the way.
	var open_at := []
	var tried := 0
	var sky: PhysicsDirectSpaceState3D = a.get_world_3d().direct_space_state
	for x in range(-20, 21, 5):
		for z in range(-20, 21, 5):
			for y: float in [1.0, 11.0]:
				var from: Vector3 = a.global_position + Vector3(x + 0.3, y, z + 0.3)
				if not _in_the_open(sky, from):   # (inside a pillar)
					continue
				tried += 1
				for way: Vector3 in [Vector3.UP, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3(1, 1, 0), Vector3(0, 1, -1), Vector3(-1, 1, 1)]:
					var ray := PhysicsRayQueryParameters3D.create(from, from + way * 80.0, 1)
					ray.hit_from_inside = true
					if sky.intersect_ray(ray).is_empty():
						open_at.append([from, way])
	_check("hasp mode: its arena is a closed room (no way out, up or sideways)", open_at.is_empty() and tried > 100, [tried, open_at.slice(0, 3)])
	var first: int = a.all_fighters().size()
	var one = a.main_fighter()
	var right: bool = one != null and one.def == Modes.get_mode(15).fighter
	one.health.take_damage(99999.0, one.global_position, false)
	await _frames(10)
	var not_yet: bool = not a.won and run.state == run.State.FIGHT
	var came: bool = await _until(func() -> bool: return a.all_fighters().filter(func(x) -> bool: return not x.health.is_dead).size() == 3, 400)
	var pack: Array = a.all_fighters().filter(func(x) -> bool: return not x.health.is_dead)
	var tel = root.get_node("Telemetry")
	var tel_run = tel._run if is_instance_valid(tel._run) else null
	tel._run = run   # (recording is off in tests: hooked by hand, as a real game does four times a second)
	tel._kit_boss()
	tel._kit_boss()
	var moves0: float = tel._run_stats.get("boss_step", 0.0)
	var downs0: float = tel._run_stats.get("boss_down", 0.0)
	for x in pack:
		x.move_started.emit(&"step")
		x.knocked_down.emit(1.5)
	var heard := [tel._run_stats.get("boss_step", 0.0) - moves0, tel._run_stats.get("boss_down", 0.0) - downs0]
	tel._run = tel_run
	tel._kit = null
	_check("hasp mode: the recording hears every one of the pack (its moves and its knock-downs), each once", heard == [3.0, 3.0], heard)
	var most := 0
	var attacks := 0
	var busy := {}
	for i in 900:
		await physics_frame
		var now := 0
		for x in pack:
			var on: bool = x.situation == &"move" and x.move != null and x.move.is_attack()
			if on:
				now += 1
				if not busy.get(x, false):
					attacks += 1
			busy[x] = on
		most = maxi(most, now)
	for x in pack:
		x.health.take_damage(99999.0, x.global_position, false)
	await _frames(5)
	var won: bool = a.won and run.state == run.State.WON
	_check("hasp mode: its arena brings one, then (a breath later) a pack of three; in the pack only one attacks at a time (several attacks in 15 s); it's won when the last is down",
		first == 1 and right and not_yet and came and most == 1 and attacks >= 3 and won, [first, right, not_yet, came, most, attacks, won])
	# The win screen keeps saying who you beat after the bodies are gone (no boss: no clock).
	var ui = get_first_node_in_group("fight_ui")
	var gone: bool = await _until(func() -> bool: return a.all_fighters().is_empty(), 300)
	await _frames(5)
	var says := [ui.end_screen.visible, ui.end_screen.get_node("%Title").text, ui.end_screen.get_node("%Sub").text]
	_check("win screen: still says who you beat once the bodies are gone", gone and says[0] and says[1] == "HASP BEATEN" and not String(says[2]).contains(":"), [gone, says])
	# The win screen has a switch of its own; the death screen's leaves it alone.
	var seen := []
	for row: Array in [[true, false], [false, true]]:   # [win_screen, death_screen]
		lab.set_value("Fight UI", "win_screen", row[0])
		lab.set_value("Fight UI", "death_screen", row[1])
		await _frames(2)
		seen.append(ui.end_screen.visible)
	lab.set_value("Fight UI", "win_screen", null)
	lab.set_value("Fight UI", "death_screen", null)
	_check("win screen: Win Screen takes it away, Death Screen doesn't", a.won and seen == [true, false], [a.won, seen])
	Progress.beaten.erase("HASP")
	await _mode_back(10)


## Killed by an explosion it burns away whole, near where it died, and nothing is left; a second blast
## doesn't stop that. A bullet's kill, a condition's tick, or with the switch off: it breaks apart.
func _burnt_kill_checks(player, at: Vector3) -> void:
	var fx = root.get_node("Fx")
	var look = load("res://resources/fx/kills/hasp.tres").burn
	var burning := func() -> Array: return fx.world().get_children().filter(func(c) -> bool: return c.has_method("ignite") and not c.is_queued_for_deletion())
	var flocks := func() -> int: return fx.world().get_children().filter(func(c) -> bool: return c is MultiMeshInstance3D).size()
	var before: int = flocks.call()   # (Big Mouth's drops: one node, kept)
	var got := {}
	for how: String in ["blast", "bullet", "tick", "off"]:
		look.enabled = how != "off"
		var f = await _hasp_at(player, at, 6.0)
		fx.kills.pieces.clear()
		var was: Vector3 = f.global_position
		var h = load("res://scripts/combat/hit_info.gd").make(99999.0, Vector3(0, 0, -1), "test", 0, PackedStringArray(["bullet"] if how == "bullet" else ["shot", "explosive"]))
		h.at = was + Vector3(0.3, 0.8, 0.3)
		h.by = player
		h.soft = how == "tick"
		f.receive_hit(h)
		fx.explosion(h.at, 4.0, Color.ORANGE, BARREL) if how != "bullet" else null
		await _hitstop_over()
		await _frames(6)
		var bodies: Array = burning.call()
		got[how] = {"dead": f.health.is_dead, "burning": bodies.size(), "pieces": fx.kills.pieces.size()}
		if how == "blast" and not bodies.is_empty():
			var b = bodies[0]
			await _until(func() -> bool: return b.burn > 0.5, 200)
			got[how]["far"] = snappedf(Vector2(b.global_position.x - was.x, b.global_position.z - was.z).length(), 0.1)
			got[how]["parts"] = b._mats.size()
			got[how]["half"] = b.burn < 0.7 and b._count > 10
			await _frames(int((look.burn_time + look.flake_time * 1.5) * 60.0))
			got[how]["left"] = burning.call().size() + flocks.call() - before
		await _crowd_free([f])
	look.enabled = true
	var g: Dictionary = got["blast"]
	_check("hasp: killed by an explosion it burns away whole near where it died, flakes coming off, and nothing is left",
		g.dead and g.burning == 1 and g.pieces == 0 and g.get("parts", 0) >= 9 and g.get("half", false) and g.get("far", 99.0) < 2.5 and g.get("left", 9) == 0, g)
	_check("hasp: killed by a bullet or a condition's tick, or with the burning switched off, it breaks apart",
		["bullet", "tick", "off"].all(func(k: String) -> bool: return got[k].dead and got[k].burning == 0 and got[k].pieces == 9), got)
