extends "res://tests/helpers/suite.gd"
## People: the leprechaun park, the consultant, and both online.


func sections() -> Array:
	return [
		section("consultant", "The Real Estate Consultant: talking, moods, what he does when you hit him", func() -> void: await _consultant_checks()).on_main(),
		section("park", "The leprechaun park: 18 of them, talking, grabbing, the catch", func() -> void: await _park_checks()).on_main(),
		section("newpark", "The park's look: trees, grass and people in the places of the plain pieces, the wind in it, and its switch", func() -> void: await _new_park_checks()),
		section("npcnet", "Online: the consultant and the park are the same for both", func() -> void: await _net_npc_checks()),
	]


# ---------------------------------------------------------------- how the park looks

## Look.new_park: everything placed in the park's scene has its new look right where it stands, the grass keeps off what isn't lawn and grows in within a few seconds, the wind follows the
## sky, everybody has a body of his own. Off: the plain pieces and the round little men, all of them.
func _new_park_checks() -> void:
	var look = root.get_node("Look")
	await _switch_mode(7, 12)
	var g = current_scene.find_child("LeprechaunPark", true, false).grounds
	var new = g.get_node_or_null("NewLook")
	_check("new park: it's there, on by default", look.new_park and new != null)
	if new == null:
		return
	# What is placed in the scene, by itself.
	var plain = (load("res://scenes/levels/vertigo/park.tscn") as PackedScene).instantiate()
	var missing := []
	for t: Node in plain.get_node("Trees").get_children():
		if new.get_children().filter(func(n: Node) -> bool: return "Trunk" in n.name and n.global_position.distance_to(t.position) < 0.01).size() != 1:
			missing.append(t.name)
	for b: Node in plain.get_node("Benches").get_children() + plain.get_node("Lamps").get_children():
		if not new.get_children().any(func(n: Node) -> bool: return (n.name.begins_with("Bench") or n.name.begins_with("Lamp")) and n.transform.is_equal_approx(b.transform)):
			missing.append(b.name)
	_check("new park: every tree, bench and lamp of the park's scene has its new look right where it stands", missing.is_empty() and plain.get_node("Trees").get_child_count() > 30, missing)
	# Nothing of the plain ones is drawn any more.
	var old := []
	for f: String in ["bark", "leaves_1", "leaves_2", "leaves_3", "leaves_4", "hedge", "white_wood", "roof_red", "bronze"]:
		old.append(load("res://assets/materials/%s.tres" % f))
	var seen := []
	for m: Node in current_scene.find_children("*", "MeshInstance3D", true, false):
		if m.material_override in old and m.is_visible_in_tree() and g.area.grow(2.0).has_point(Vector2(m.global_transform.origin.x + m.get_aabb().get_center().x, m.global_transform.origin.z + m.get_aabb().get_center().z)):
			seen.append([m.get_path(), m.material_override.resource_path])
	var cones: int = g.find_children("*", "Scatter", true, false).filter(func(s: Node) -> bool: return s.get_child_count(true) > s.get_child_count()).size()
	_check("new park: the plain ones aren't drawn under it, nor the green cones", seen.is_empty() and cones == 0, [seen, cones])
	# The grass: all there in a few seconds, on the lawn only.
	var grass = new.grass
	var began := Engine.get_physics_frames()
	await _until(func() -> bool: return grass.done, 60 * 12)
	var took := (Engine.get_physics_frames() - began) / 60.0
	var astray := []
	var space: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var n := 0
	var uphill := 0
	var as_made: Node3D = load("res://scenes/levels/vertigo/park.tscn").instantiate()   # (in the game the level draws its pieces in one go: they're gone)
	var stones: Array = as_made.get_node("Paths").get_children().filter(func(s: Node) -> bool: return s is BoxPiece)
	var on_stones := func(p: Vector3) -> bool: return stones.any(func(s: Node3D) -> bool:
		var at: Vector3 = ((as_made.transform * s.transform).affine_inverse() * p).abs()
		return at.x < s.size.x * 0.5 and at.z < s.size.z * 0.5)
	for x in range(-38, 39, 1):
		for z in range(87, 163, 1):   # (it was asked for each plant; here for a spot every metre)
			var p := Vector3(x + 0.21, 0.0, z + 0.37)
			if not grass.grows_at(p):
				continue
			n += 1
			var y: float = maxf(grass.hills[0].top_at(p.x, p.z), 0.0)
			uphill += 1 if y > 1.0 else 0
			if not g.area.has_point(Vector2(p.x, p.z)) or g.pond.has_point(Vector2(p.x, p.z)) or on_stones.call(p) \
					or grass.hills[0].off_way(p.x, p.z) < 0.0 or space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, y + 0.05, 0), p + Vector3(0, y + 1.0, 0), 1, grass.walkers)).size() > 0:
				astray.append(p)
	_check("new park: tens of thousands of blades and flowers within 10 s, none in the pond, on a path (the hill's too) or in something that stands there; the hill is as green as the lawn", grass.done and took < 10.0 and stones.size() >= 7 and grass.plants > 40000 and n > 2500 and n < 4600 and uphill > 100 and astray.is_empty(),
		[grass.done, took, grass.plants, n, uphill, stones.size(), astray.slice(0, 5)])
	as_made.free()
	var corners := []   # (the same corner is there once: without that the card works out 50 million of them a frame)
	for b: MultiMeshInstance3D in grass.get_children():
		var shape := b.multimesh.mesh.surface_get_arrays(0)
		if shape[Mesh.ARRAY_INDEX] == null or shape[Mesh.ARRAY_VERTEX].size() > shape[Mesh.ARRAY_INDEX].size() * 0.7:
			corners.append(b.multimesh.mesh)
	_check("new park: no blade, leaf or petal has the same corner twice", grass.get_child_count() > 500 and corners.is_empty(), [grass.get_child_count(), corners.slice(0, 3)])
	# The wind: a breeze; hard in lightning; none with the Lab's Park Wind at 0. All that grows gets the same.
	var skies = root.get_node("Skies")
	var wind = new.wind
	await _frames(5)
	var breeze: float = wind.hard
	skies.start_event("lightning")
	await _until(func() -> bool: return wind.hard > 0.95, 400)
	var storm: float = wind.hard
	var told: Array = wind.moves.map(func(m: ShaderMaterial) -> float: return snappedf(m.get_shader_parameter("park_wind").y, 0.01))
	skies.drop_mood("event")
	await _frames(3)
	root.get_node("Lab").set_value("Look", "park_wind", 0.0)
	await _until(func() -> bool: return wind.hard == 0.0, 600)
	var still: float = wind.hard
	root.get_node("Lab").set_value("Look", "park_wind", 1.0)
	_check("new park: a breeze, a storm in lightning, nothing with Park Wind at 0; the grass, the trees and the hedges all get it", breeze > 0.05 and breeze < 0.45 and storm > 0.95 and still == 0.0 and told.size() == 3 and told.min() > 0.9, [breeze, storm, still, told])
	# The people: everyone himself, all his parts there; the one on a swing holds its chains.
	var park = g.get_node("LeprechaunPark")
	var bare := []
	var c = current_scene.find_child("Consultant", true, false)
	for m: Node in current_scene.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null and (park.is_ancestor_of(m) or c.is_ancestor_of(m)):
			bare.append(m.get_path())
	var folk: Array = park.leps.filter(func(l: Node) -> bool: return l.look is WildMan and l.get_node("Look") == l.look)
	_check("new park: 18 wild men, those on the swings hold on, and the Consultant in his booth, nobody with a part missing", folk.size() == 18 and bare.is_empty() \
		and folk.any(func(l: Node) -> bool: return l.look.on_swing) and folk.all(func(l: Node) -> bool: return l.look.on_swing == (l.home["act"] == "swing")) and c.find_children("*", "ConsultantBody", true, false).size() == 1 and c.get_node_or_null("Visual/Desk") == null, [folk.size(), bare])
	# Far off, or behind you, one moves in every fourth frame only: nobody can tell. By you, and wherever you look, in every one.
	var cam := root.get_camera_3d()
	var moves := {}
	var edge := cam.to_local(cam.project_position(Vector2(root.get_visible_rect().size.x, root.get_visible_rect().size.y * 0.5), 15.0))   # (15 m off, right at the edge of the picture)
	for spot: Array in [["before you", Vector3(0, 0, -5)], ["farther before you", Vector3(0, 0, -20)], ["half out of the picture", edge + Vector3(1, 0, 0)], ["well out of it", edge * 0.6 + Vector3(9, 0, 0)], ["right behind you", Vector3(0, 0, 3)], ["behind you", Vector3(0, 0, 15)], ["far off", Vector3(0, 0, -50)]]:
		var man := WildMan.new()
		man.models = folk[0].look.models
		current_scene.add_child(man)
		man.build("Finn")
		man.set_process(false)
		man.global_position = cam.global_transform * (spot[1] as Vector3) - Vector3.UP * 0.5
		var moved := 0
		for i in 16:
			await process_frame
			var was: float = man._t
			man._process(0.01)
			moved += 1 if man._t > was else 0
		moves[spot[0]] = [moved, snappedf(man._t + man._waited, 0.001)]
		man.queue_free()
	_check("new park: a wild man moves in every frame where you see him, in every fourth behind you and far off, and loses no time by it",
		moves.values().map(func(m: Array) -> int: return m[0]) == [16, 16, 16, 4, 16, 4, 4] and moves.values().all(func(m: Array) -> bool: return is_equal_approx(m[1], 0.16)), moves)
	# Off: as it was, the next time you come in.
	root.get_node("Lab").set_value("Look", "new_park", false)
	await _switch_mode(12, 5)
	await _switch_mode(7, 12)
	g = current_scene.find_child("LeprechaunPark", true, false).grounds
	c = current_scene.find_child("Consultant", true, false)
	cones = g.find_children("*", "Scatter", true, false).filter(func(s: Node) -> bool: return s.placed > 0).size()
	_check("new park: switched off, the next time you're in VERTIGO it's the plain one, all of it", g.get_node_or_null("NewLook") == null and cones == plain.find_children("*", "Scatter", true, false).size() and cones > 0 \
		and not g.get_node("LeprechaunPark").leps.any(func(l: Node) -> bool: return l.look is WildMan) and c.get_node_or_null("Visual/Desk") != null, cones)
	root.get_node("Lab").set_value("Look", "new_park", true)
	plain.free()


# ---------------------------------------------------------------- the Real Estate Consultant (VERTIGO's NPC)

## Pick the answer containing `part`; false if it isn't there.
func _say(talk, part: String) -> bool:
	var ans: Array = await _talk_to_answers(talk)
	for i in ans.size():
		if String(ans[i]).contains(part):
			talk.choose(i)
			await process_frame
			return true
	return false


## Every line he says from now until answers show or the talk ends, joined.
func _hear(talk) -> String:
	var said := []
	var last = null
	for i in 400:
		if not talk.is_open:
			break
		if talk.line != null and talk.line != last:
			last = talk.line
			said.append(talk.line.text)
		if talk.line != null and not talk.answers().is_empty():
			break
		if talk.line != null and not talk._busy:
			talk.advance()
		await process_frame
	return " | ".join(said)


## The ground's height in the park: the lawn is 0, the hill higher. hill: [its transform, its ground (HillPiece.Land)].
func _hill_y(hill: Array, at: Vector3) -> float:
	var l: Vector3 = hill[0].affine_inverse() * at
	return maxf(hill[1].at(Vector2(l.x, l.z)), 0.0)


## The leprechaun park (VERTIGO, through the arch behind the spawn): built and open, 18
## different knee-high leprechauns, every line resolves, talking (no = left alone, maybe =
## the park heats up), noticing + following, grabbing your legs, kicking one off, the catch
## (green, a bench, a splatter, the count, all saved), popping into coins and coming back.
func _park_checks() -> void:
	var lab = root.get_node("Lab")
	await _switch_mode(7, 12)
	var park = current_scene.find_child("LeprechaunPark", true, false)
	var player = get_first_node_in_group("player")
	var talk = root.get_node("Talk")
	_check("park: in VERTIGO, a quiet zone", park != null and park.is_in_group("quiet_zones") and park.quiet_radius > 0.0)
	if park == null:
		return
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	# The place is a scene (scenes/levels/vertigo/park.tscn, placed in VERTIGO): its pieces became the
	# level's; the lawn and the pond the leprechauns know come from them; spots, benches,
	# swings and the sign from its nodes; the bandstand's railings run between its posts (the
	# old code stuck them out sideways: a ray past its edge hit them).
	var g = park.grounds
	var placed: bool = g.scene_file_path == "res://scenes/levels/vertigo/park.tscn" and g.get_parent() == park.level and g.find_children("*", "Piece", true, false).is_empty()
	var shape: bool = g.area == Rect2(-36, 89, 72, 72) and g.middle == Vector3(0, 0, 125) and g.pond == Rect2(10, 132, 18, 16)
	var copy = (load("res://scenes/levels/vertigo/park.tscn") as PackedScene).instantiate()   # (a copy somewhere else: they follow)
	var hill := [copy.get_node("Hill").transform, copy.get_node("Hill").land()]   # (_hill_y)
	var hanging := []   # (what stands on the hill and hangs in the air: the hill was changed, they weren't put down again)
	for r: Node3D in copy.get_node("Rocks").get_children():
		if r.position.y + r.model.get_aabb().position.y * r.size > _hill_y(hill, r.position) - 0.1:
			hanging.append(r.name)
	var tree: Node3D = copy.get_node("Trees/OnTheHill")
	for k in 8:
		if tree.position.y > _hill_y(hill, tree.position + Vector3(tree.trunk_radius, 0, 0).rotated(Vector3.UP, k * TAU / 8.0)):
			hanging.append(tree.name)
	copy.position = Vector3(100, 500, 0)
	root.add_child(copy)
	var follows: bool = copy.area.position.is_equal_approx(Vector2(64, 89)) and copy.pond.position.is_equal_approx(Vector2(110, 132)) \
		and copy.gate_point(0).is_equal_approx(g.gate_point(0) + Vector3(100, 0, 0)) \
		and copy.middle.is_equal_approx(Vector3(100, 0, 125))
	copy.queue_free()
	# The pond can go (the lawn's hole taken away in the editor): no ducks, and dry land where it was.
	var dry = (load("res://scenes/levels/vertigo/park.tscn") as PackedScene).instantiate()
	var no_holes: Array[Rect2] = []
	dry.get_node("Ground/Lawn").holes = no_holes
	dry.position = Vector3(100, 500, 0)
	root.add_child(dry)
	dry.build()
	var was_pond := Vector3(119, 0, 140)
	var no_pond_ok: bool = copy.clamp_in(was_pond) != was_pond and copy.in_pond(was_pond + Vector3.DOWN) \
		and dry.clamp_in(was_pond) == was_pond and not dry.in_pond(was_pond + Vector3.DOWN) \
		and dry.find_children("Duck*", "", false, false).is_empty() and dry.find_children("Pigeon*", "", false, false).size() == 7 \
		and g.find_children("Duck*", "", false, false).size() == 4
	_check("park: take the pond out in the editor and the park still opens: no ducks, the leprechauns walk where it was", no_pond_ok,
		[copy.clamp_in(was_pond), dry.clamp_in(was_pond), dry.find_children("Duck*", "", false, false).size(), g.find_children("Duck*", "", false, false).size()])
	dry.queue_free()
	shape = shape and follows and g.area == Rect2(-36, 89, 72, 72)   # (and this one's own stay)
	var spots: Array = g.find_children("*", "ParkSpot", true, false)
	var acts := {}
	for s in spots:
		acts[s.act] = int(acts.get(s.act, 0)) + 1
	var parts_ok: bool = acts == {"picnic": 5, "fish": 5, "jig": 4, "swing": 3, "nap": 3, "wander": 5} and g.benches.size() == 13 and g.swings.size() == 3 and g.sign_count != null
	var bandstand := Vector3(19, 0.75, 106)
	var rail_in: bool = not space.intersect_ray(PhysicsRayQueryParameters3D.create(bandstand, bandstand + Vector3(0, 0, 6))).is_empty()
	var rail_out: bool = space.intersect_ray(PhysicsRayQueryParameters3D.create(bandstand + Vector3(-7, 0, 5.2), bandstand + Vector3(7, 0, 5.2))).is_empty()
	_check("park: the place is the placed scene (pieces taken in), the leprechauns' lawn and pond come from it, 25 spots, 13 benches, 3 swings, the sign; the bandstand's railings run between its posts",
		placed and shape and parts_ok and rail_in and rail_out, [placed, shape, follows, acts, g.benches.size(), g.swings.size(), rail_in, rail_out])
	player.invulnerable = true
	Progress.npcs.erase("leprechauns")
	var through := PhysicsRayQueryParameters3D.create(Vector3(0, 1.5, 86), Vector3(0, 1.5, 92))
	through.exclude = [player.get_rid()]
	var wall := PhysicsRayQueryParameters3D.create(Vector3(40, 1.5, 86), Vector3(40, 1.5, 92))
	var roof := PhysicsRayQueryParameters3D.create(Vector3(0, 11, 86), Vector3(0, 11, 92))
	var over := PhysicsRayQueryParameters3D.create(Vector3(0, 30, 158), Vector3(0, 30, 166))   # out over the back hedge
	var side_high := PhysicsRayQueryParameters3D.create(Vector3(-34, 30, 120), Vector3(-42, 30, 120))   # out over a side hedge
	var beside_high := PhysicsRayQueryParameters3D.create(Vector3(40, 30, 86), Vector3(40, 30, 92))   # the city wall past the park, up high
	# Nothing unseen over the park: straight down from 70 m to 20 m, over it and its edges, hits nothing.
	var clear_above := true
	for gx in range(-40, 41, 5):
		for gz in range(90, 166, 5):
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(gx, 70, gz), Vector3(gx, 20, gz))).is_empty():
				clear_above = false
	_check("park: the arch is open, the city wall stands either side and above it (full height past the park); nothing unseen over or around the park",
		space.intersect_ray(through).is_empty() and not space.intersect_ray(wall).is_empty() and not space.intersect_ray(roof).is_empty() \
		and space.intersect_ray(over).is_empty() and space.intersect_ray(side_high).is_empty() and not space.intersect_ray(beside_high).is_empty() and clear_above,
		[space.intersect_ray(over).is_empty(), space.intersect_ray(side_high).is_empty(), clear_above])
	# From up high in the city you can drop over the (low) wall into the park.
	player.velocity = Vector3.ZERO
	_put(player, Vector3(20, 40, 80))
	var dropped_in := false
	for i in 300:
		player.velocity.z = 8.0   # (drifting south as you fall, as you'd steer)
		await physics_frame
		if player.is_on_floor():
			dropped_in = g.inside(player.global_position)
			break
	player.velocity = Vector3.ZERO
	_check("park: falling from high in the city over the south wall lands you in the park", dropped_in, player.global_position)
	var leps: Array = park.leps
	var looks := {}
	var tall := 0.0
	for l in leps:
		var k = l.look
		looks[k.who.hash()] = true
		tall = maxf(tall, k.top())
	var kinds := {}
	for l in leps:
		kinds[l.mind.kind] = int(kinds.get(l.mind.kind, 0)) + 1
	_check("park: 18 leprechauns, every one looks different, all knee-high, 7 bold 4 shy 3 grumpy 4 drunk", leps.size() == 18 and looks.size() == 18 \
		and tall < 0.7 and kinds == {"bold": 7, "shy": 4, "grumpy": 3, "drunk": 4}, [leps.size(), looks.size(), tall, kinds])
	# Every cue the park and the leprechauns use has a line, with the {{...}} filled in.
	var mind = leps[0].mind
	mind.caught_total = 5
	mind.bosses = ["BONK"]
	var bad := []
	for cue in ["b_notice", "b_enter", "b_leave", "b_follow_bold", "b_follow_shy", "b_follow_grumpy", "b_follow_drunk", "b_grab", "b_shaken",
			"b_no_sulk", "b_maybe_shout", "b_legend", "b_idle_fish", "b_idle_nap", "b_idle_picnic", "b_idle_jig", "b_idle_swing", "b_dash",
			"b_grapple", "b_blast", "b_sword", "b_shotgun", "b_hit_self", "b_hit_other", "b_splat", "b_wake", "b_caught_0", "b_caught_few",
			"b_caught_lots", "b_boss", "chat"]:
		var line = await root.get_node("DialogueManager").get_next_dialogue_line(park.dialogue, cue, [{"lep": mind}])
		if line == null or line.text.strip_edges() == "" or line.text.contains("{{"):
			bad.append(cue)
	_check("park: every bark cue has a line, filled in", bad.is_empty(), bad)
	var pile0: int = park.pile_size
	lab.set_value("Leprechauns", "pile_size", 6)
	_check("park: its knobs are in the Lab (World tab: Leprechauns)", lab.has_section("Leprechauns") and park.pile_size == 6 and lab.tab_of("Leprechauns") == "World", park.pile_size)
	lab.set_value("Leprechauns", "pile_size", pile0)
	park.bark_every = 9999.0   # quiet from here on (lines don't get in the way of the checks)
	for l in leps:
		l._bark_cd = 9999.0
	# Talking: no = that one leaves you alone for a while.
	var lep = leps[0]
	_put(player, park.grounds.middle + Vector3(0, 0.1, -12))
	await _frames(2)
	lep.global_position = player.global_position + Vector3(0, 0, -2)   # (beside you: a talk ends when you're far off)
	lep.mind.from_dict({})
	lep.interact(player)
	var ans: Array = await _talk_to_answers(talk)
	_check("park: E on one = a talk (the game runs on), two answers, worded in full", talk.is_open and not paused and talk.bubble == lep.line_label() and ans.size() == 2 \
		and not ans.any(func(a: String) -> bool: return a.contains("{{") or a.strip_edges() == ""), ans)
	# The talk box is its scene; each answer is the answer scene, and only the picked one is lit up.
	var rows: Array = talk._answers.get_children()
	var box_ok: bool = talk._root.scene_file_path == "res://scenes/ui/talk.tscn" and rows.size() == 2 \
		and rows.all(func(r) -> bool: return r.scene_file_path == "res://scenes/ui/talk_answer.tscn") \
		and rows[0].picked and not rows[1].picked and rows[0].text == ans[0] and rows[1].number == 2
	_check("talk: the box is its scene, answers are the answer scene, only the picked one lit up", box_ok, [talk._root.scene_file_path, rows.size(), rows[0].picked, rows[1].picked])
	# A line of its own (someone else got popped, a neighbour's chat) doesn't come up over the talk.
	for l in [leps[1], lep]:
		park.bark(l, "b_hit_other", true)
	await _frames(3)
	_check("park: while you talk to one, only the talk is over its head", talk.is_open and lep.talking and leps[1]._bark.visible and not lep._bark.visible,
		[talk.is_open, lep.talking, leps[1]._bark.visible, lep._bark.visible])
	talk.choose(0)
	await _hear(talk)
	await _frames(2)
	_check("park: no = it leaves you alone a while, and remembers", not talk.is_open and lep.mind.answer == "no" and lep.mind.last == "no" \
		and lep.snub_t > 10.0 and not lep.noticed, [lep.mind.answer, lep.snub_t])
	# It remembers you next time (its own opener).
	lep.interact(player)
	var again: String = await _hear(talk)
	await _talk_to_answers(talk)
	var heat0: float = park.heat
	talk.choose(1)
	await _hear(talk)
	await _frames(2)
	var hearts := 0
	for l in leps:
		if l.noticed:
			hearts += 1
	_check("park: maybe = the park heats up, the others take notice", lep.mind.answer == "maybe" and park.heat >= heat0 + 0.99 and hearts >= 5, [park.heat, hearts, again.left(60)])
	park.heat = 0.0
	# Noticing + following: a bold one walks up to you.
	var bold = null
	for l in leps:
		if l.mind.kind == "bold" and l != lep:
			bold = l
			break
	for l in leps:
		l.noticed = false
		l.snub_t = 0.0
		if l != bold:
			l.snub_t = 9999.0   # only this one comes
			l.release()
	_put(player, bold.global_position + Vector3(6, 0.1, 0))
	await _frames(3)
	var d0: float = bold.global_position.distance_to(player.global_position)
	await _frames(70)
	var d1: float = bold.global_position.distance_to(player.global_position)
	_check("park: a bold one notices you and comes after you", bold.noticed and bold.state == "follow" and d1 < d0 - 1.5, [bold.state, d0, d1])
	# Standing still next to it: it grabs your legs and you slow down.
	park.grab_delay = 0.1
	for i in 120:
		await physics_frame
		if bold.state == "grab":
			break
	await _frames(2)
	_check("park: stand still and it grabs your legs (you're slower)", bold.state == "grab" and park.grabbers.has(bold) and player.held_mult < 1.0, [bold.state, player.held_mult])
	player.jumped.emit()
	await _frames(2)
	_check("park: jump = it's kicked off (waits before grabbing again)", bold.state == "follow" and not park.grabbers.has(bold) and bold._kick_t > 0.5 \
		and is_equal_approx(player.held_mult, 1.0), [bold.state, player.held_mult])
	# The catch: enough on your legs = green, a bench, a splatter, the count (saved).
	park.pile_size = 3
	park.fade_time = 0.6
	var splats0: int = park.splatters.splats.size()
	var count0: int = park.caught_count
	var on := 0
	var talk_then = root.get_node("Talk")   # (caught in the middle of a talk: that's over, and no new one while it's green)
	var chatty = leps.filter(func(l) -> bool: return l.state != "popped")[-1]
	chatty.interact(player)
	await _frames(3)
	var chatted: bool = talk_then.is_open and talk_then.bubble == chatty._bark
	for l in leps:
		if l.state != "popped" and l != chatty and on < 3:
			park.try_grab(l)
			on += 1
	await _frames(3)
	var greened: bool = park.catching and player.held_mult == 0.0
	var cut: bool = not talk_then.is_open
	chatty.interact(player)
	park.net_talk(chatty, chatty.mind.to_dict(), 0)
	await _frames(2)
	_check("park: caught in the middle of a talk, it's over, and E starts no other one under the green", chatted and greened and cut and not talk_then.is_open and not chatty.talking, [chatted, greened, cut, talk_then.is_open])
	talk_then.stop(true)
	for i in 200:
		await physics_frame
		if not park.catching:
			break
	await _frames(2)
	var benched: bool = park.grounds.benches.any(func(b: Dictionary) -> bool: return (b["pos"] as Vector3).distance_to(player.global_position * Vector3(1, 0, 1)) < 1.6)
	var saved: Dictionary = Progress.npc("leprechauns")
	_check("park: caught = green-out, you wake on a bench, a new splatter, the count goes up, all saved", greened and not park.catching and benched \
		and park.caught_count == count0 + 1 and park.splatters.splats.size() == splats0 + 1 and park.splatters.nodes.size() == park.splatters.splats.size() \
		and park.grabbers.is_empty() and is_equal_approx(player.held_mult, 1.0) and int(saved.get("caught", 0)) == park.caught_count \
		and (saved.get("splats", []) as Array).size() == park.splatters.splats.size() and (saved.get("leps", {}) as Dictionary).size() == 18 \
		and park.grounds.sign_count.text == str(park.caught_count), [greened, benched, park.caught_count, park.splatters.splats.size(), saved.get("caught")])
	# Leaving the park: anyone on your legs lets go.
	park.pile_size = 99
	park.try_grab(leps[1])
	_put(player, Vector3(0, 0.1, 80))
	await _frames(3)
	_check("park: walk out and they let go", park.grabbers.is_empty() and is_equal_approx(player.held_mult, 1.0) and not park.grounds.inside(player.global_position))
	# Hit one: gold coins, gone, back a bit later. The gun's ray finds it.
	var target = leps[2]
	_put(player, target.global_position + Vector3(0, 0.1, -2))
	await _frames(2)
	var ray := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 0.3, target.global_position + Vector3.UP * 0.3)
	var skip: Array[RID] = [player.get_rid()]
	for l in leps:   # (another one wandering into the line isn't what's tested: the ray must find this one)
		if l != target:
			skip.append(l.get_rid())
	ray.exclude = skip
	var hit: Dictionary = space.intersect_ray(ray)
	park.pop_time = 0.3
	target.take_hit(10.0, target.global_position)
	var gone: bool = target.state == "popped" and not target.visible and target.mind.last == "hit"
	for i in 90:   # (pop_time, stretched by any hit-pause)
		await physics_frame
		if target.visible and target.state != "popped":
			break
	_check("park: a shot finds one; hit = it pops (gone), then comes back", hit.get("collider") == target and gone and target.visible and target.state != "popped", [hit.get("collider"), target, gone, target.visible, target.state])
	# Its last words stay in the air where it was, though it's gone itself (six times in ten: so try a few).
	var words = null
	var popped_at := Vector3.ZERO
	for i in 30:
		if target.state == "popped":
			target._come_back()
		var before: Array = park.get_children()   # (an earlier pop's words may still hang elsewhere)
		target.pop()
		popped_at = target.global_position
		await _frames(2)
		for n in park.get_children():
			if n is SpeechBubble and not before.has(n) and n.is_visible_in_tree() and n.text.contains("*poof*"):
				words = n
		if words != null:
			break
	var said_there: bool = words != null and not target.visible and words.global_position.distance_to(popped_at) < 1.2
	var it: WeakRef = weakref(words)
	var words_go: bool = words != null and words.time_left >= 3.9 and await _until(func() -> bool: return it.get_ref() == null, int(words.time_left * 60.0) + 60)
	_check("park: a popped one's last words show where it was, long enough to read, then go", said_there and words_go, [said_there, words_go])
	# The real E: looking at one in reach shows "talk to" and its name; a popped one (gone) doesn't.
	var near_one = leps[3]
	for l in leps:
		l.snub_t = 9999.0
		l.noticed = false
	near_one.release()
	near_one.global_position = Vector3(20, 0, 118)
	_put(player, Vector3(20, 0.05, 120))
	await _frames(2)
	_aim_at(player, near_one.interact_point())
	await _frames(3)
	var prompt_ok: bool = player.interactor.current == near_one and player.interactor.prompt() == "e  talk to " + near_one.mind.name
	park.pop_time = 999.0
	near_one.pop()
	await _frames(3)
	_check("park: the E says who you'd talk to when you look at one; nothing once it's popped (gone)", prompt_ok and player.interactor.current != near_one \
		and not near_one.is_in_group("hittable"), [prompt_ok, player.interactor.current])
	# Every real weapon pops one, looking down at it: rifle, punch, sword, a bomb of yours.
	var popped := {}
	var weapons := ["rifle", "punch", "sword", "blast"]
	for w in weapons:
		var t = null
		for l in leps:
			if l.state != "popped" and l.state != "grab" and l != near_one:
				t = l
				break
		t.global_position = Vector3(-20, 0, 118)
		t.velocity = Vector3.ZERO
		var dist: float = {"rifle": 4.0, "punch": 1.2, "sword": 1.4, "blast": 3.0}[w]
		_put(player, Vector3(-20, 0.05, 118 + dist))
		await _frames(2)
		t.global_position = Vector3(-20, 0, 118)
		_aim_at(player, t.global_position + Vector3.UP * 0.3)
		await _frames(2)
		match w:
			"rifle":
				player.arsenal.switch_to(0)
				await _frames(30)
				t.global_position = Vector3(-20, 0, 118)   # it wandered off during the swap
				await physics_frame
				_aim_at(player, t.global_position + Vector3.UP * 0.3)
				player.gun.shoot()
			"punch":
				player.fist.punch()
			"sword":
				player.arsenal.switch_to(3)
				await _frames(30)
				t.global_position = Vector3(-20, 0, 118)   # it wandered off during the swap
				await physics_frame
				_aim_at(player, t.global_position + Vector3.UP * 0.3)
				player.sword.slash()
			"blast":   # (a bomb of yours dropped on it)
				var bdef = load("res://resources/weapons/bomb_launcher/bomb_launcher_weapon.tres")
				load("res://scripts/projectiles/shot.gd").fire_yours(bdef.actions[0].shot, player, bdef, t.global_position + Vector3(0, 1.5, 0), Vector3.DOWN)
		for i in 40:
			await physics_frame
			if t.state == "popped":
				break
		popped[w] = t.state == "popped"
		await _hitstop_over()
	player.arsenal.switch_to(0)
	_check("park: a real rifle shot, punch, sword cut and a bomb of yours each pop one (aimed down at it)", popped.values().all(func(v): return v), popped)
	# A chase round the park (past the gazebo and benches, over the hill, past the pond): nobody gets
	# stuck on anything, nobody ends up in the pond or outside the park.
	while not park.level.nav_ready:
		await physics_frame
	park.pop_time = 0.1
	for l in leps:   # the ones popped above come back now
		l._pop_t = 0.0
	await _frames(10)
	park.grab_delay = 999.0
	park.heat = 5.0
	park.heat_fade = 99999.0
	for l in leps:
		l.snub_t = 0.0
	var loop := [Vector3(-12, 0, 104), Vector3(-26, 0, 124), Vector3(-31, 0, 134), Vector3(-30, 0, 148.5)]
	for i in range(hill[1].way.size() - 1, -1, -6):   # (up the hill and down its path)
		loop.append(hill[0] * Vector3(hill[1].way[i].x, 0, hill[1].way[i].y))
	loop += [Vector3(-8, 0, 152), Vector3(31, 0, 150),
		Vector3(19, 0, 128), Vector3(12, 0, 112), Vector3(12, 0, 95), Vector3(-12, 0, 104)]
	var long := 0.0
	for i in loop.size() - 1:
		long += loop[i].distance_to(loop[i + 1])
	var at: Vector3 = loop[0]
	var leg := 0
	var round_it := false
	var stuck_for := {}
	var worst := 0
	var last_at := {}
	for frame in int(long / 4.5 * 60.0) + 120:
		var to: Vector3 = loop[(leg + 1) % loop.size()] - at
		if to.length() < 0.2:
			leg = (leg + 1) % loop.size()
			round_it = round_it or leg == loop.size() - 1
		else:
			at += to.normalized() * minf(4.5 / 60.0, to.length())
		player.global_position = at + Vector3.UP * (_hill_y(hill, at) + 0.05)
		player.velocity = to.normalized() * 4.5
		await physics_frame
		if frame % 30 == 0:
			for l in leps:
				var moved: float = l.global_position.distance_to(last_at.get(l, Vector3.INF))
				last_at[l] = l.global_position
				if l.state == "follow" and moved < 0.15 and l.global_position.distance_to(player.global_position) > 4.0:
					stuck_for[l] = int(stuck_for.get(l, 0)) + 1
					worst = maxi(worst, stuck_for[l])
				else:
					stuck_for[l] = 0
	var lost := leps.filter(func(l) -> bool: return not park.grounds.inside(l.global_position) or park.grounds.in_pond(l.global_position) or l.global_position.y < -0.5)
	var chasing := leps.filter(func(l) -> bool: return l.state == "follow")
	var bold_chasers := chasing.filter(func(l) -> bool: return l.mind.kind == "bold")
	var close := bold_chasers.filter(func(l) -> bool: return l.global_position.distance_to(player.global_position) < 15.0).size()
	_check("park: a chase round the park (8+ after you): nobody stuck over 1.5 s, nobody in the pond or out, the bold ones keep up", round_it and chasing.size() >= 8 and bold_chasers.size() >= 4 and worst <= 3 and lost.is_empty() and close == bold_chasers.size(), [round_it, chasing.size(), bold_chasers.size(), worst, lost.size(), close])
	park.heat = 0.0
	# Lines about what you do: a dash, the hook, a blast of yours, swapping to the sword.
	park.bark_every = 9999.0
	park.bark_gap = 0.0
	var talker = null
	for l in leps:
		l.state = "go"
		l.noticed = false
		l.snub_t = 9999.0
	talker = leps[5]
	talker.global_position = Vector3(-8, 0, 140)
	_put(player, Vector3(-8, 0.05, 143))
	await _frames(3)
	var said := {}
	for ev in ["b_dash", "b_grapple", "b_blast", "b_sword"]:
		for l in leps:
			l.hide_line()
		park._event_cd.clear()
		match ev:
			"b_dash":
				player.dashed.emit()
			"b_grapple":
				player.grapple.attached.emit(5.0)
			"b_blast":
				player.own_blasted.emit(Vector3(-8, 0, 141))
			"b_sword":
				player.arsenal.swapped.emit(3)
		await _frames(4)
		said[ev] = leps.any(func(l) -> bool: return l._bark.visible and l._bark.text != "")
	player.arsenal.switch_to(0)
	_check("park: they comment when you dash, hook, blow something up, or draw the sword", said.values().all(func(v): return v), said)
	var said_by = leps.filter(func(l) -> bool: return l._bark.visible and l._bark.text != "")[0]
	var S = load("res://scripts/npc/speech_bubble.gd")
	_check("park: their lines show only within 5 m and stay up long enough to read", said_by._bark.read_from == 5.0 \
		and said_by._bark.time_left >= S.read_time(said_by._bark.text) - 0.2, [said_by._bark.read_from, said_by._bark.time_left, said_by._bark.text])
	# Personalities. Shy: noticed you, nobody's said maybe = it backs off and peeks.
	var shy = leps.filter(func(l) -> bool: return l.mind.kind == "shy")[0]
	var grumpy = leps.filter(func(l) -> bool: return l.mind.kind == "grumpy")[0]
	var drunk = leps.filter(func(l) -> bool: return l.mind.kind == "drunk")[0]
	park.heat = 0.0
	for l in [shy, grumpy, drunk]:
		l.snub_t = 0.0
		l.noticed = false
		l.state = "go"
	shy.global_position = Vector3(-10, 0, 122)   # open lawn
	grumpy.global_position = Vector3(20, 0, 150)
	drunk.global_position = Vector3(-24, 0, 108)
	_put(player, Vector3(-10, 0.05, 126))
	await _frames(3)
	var shy_d0: float = shy.global_position.distance_to(player.global_position)
	await _frames(60)
	var shy_ok: bool = shy.noticed and shy.state == "keep_away" and absf(shy.global_position.y) < 0.1 and shy.global_position.distance_to(player.global_position) > shy_d0 + 1.0
	_put(player, Vector3(20, 0.05, 145))
	await _frames(30)
	var grumpy_stays: bool = grumpy.noticed and grumpy.state != "follow"
	park.heat = 2.0
	await _frames(20)
	var grumpy_comes: bool = grumpy.state == "follow"
	park.heat = 0.0
	drunk.global_position = Vector3(-24, 0, 108)
	_put(player, Vector3(-24, 0.05, 112))
	for i in 240:   # (until it's there: from then on a sober one would stand still)
		await physics_frame
		if drunk.state == "follow" and drunk.global_position.distance_to(player.global_position) < 2.0:
			break
	await _frames(60)
	var side := []
	for i in 170:   # (once to and fro)
		await physics_frame
		side.append(drunk.global_position.x)
	var wobble: float = side.max() - side.min()
	_check("park: shy backs off; grumpy stays put until you've said maybe twice; drunk wobbles after you", shy_ok and grumpy_stays and grumpy_comes \
		and drunk.state == "follow" and wobble > 0.8, [shy_ok, grumpy_stays, grumpy_comes, drunk.state, wobble])
	# Hit while you talk to it, and you say no: it's still gone, and still comes back.
	var snubbed = leps[1]
	snubbed.pop()
	park._after_answer(snubbed, "no")
	var still_gone: bool = snubbed.state == "popped"
	var back_up: bool = await _until(func() -> bool: return snubbed.visible and snubbed.is_in_group("hittable"), int(park.pop_time * 60.0) + 120)
	# What it opens with, over many talks: the legend, its memory of you, and its own lines too.
	var opens := {"legend": 0, "memory": 0, "own": 0}
	var m = snubbed.mind
	for i in 300:
		m.begin()
		opens["legend" if m.legend() else "memory" if m.brings_it_up() else "own"] += 1
	# A talk: keys pressed in a menu over it aren't answers; it ends when its speaker goes.
	var talk_now = root.get_node("Talk")
	var speaker = load("res://scenes/npc/speech_bubble.tscn").instantiate()
	root.add_child(speaker)
	speaker.global_position = player.global_position + Vector3.UP   # (near: walking off ends a talk too)
	talk_now.start(load("res://dialogue/leprechauns.dialogue"), "start", [{"lep": m}], speaker)
	await _frames(3)
	var up_now: bool = talk_now.is_open
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	root.get_node("Pause").set_open(true)
	talk_now._input(esc)
	var ignored: bool = talk_now.is_open
	root.get_node("Pause").set_open(false)
	speaker.free()
	var ended: bool = not talk_now.is_open
	talk_now.stop(true)
	_check("park: popped mid-talk and told no, it still comes back; its openers mix the legend, its memory and its own; a menu over a talk keeps its keys, and the talk ends when its speaker is gone",
		still_gone and back_up and opens.values().all(func(n: int) -> bool: return n > 30) and ignored and ended, [still_gone, back_up, opens, up_now, ignored, ended])
	# Saving through the real file format (JSON text): the count, splatters and memories come back.
	park.add_splat()
	leps[0].mind.say("maybe")
	park._save()
	var text := JSON.stringify(Progress.npc("leprechauns"))
	var back: Dictionary = JSON.parse_string(text)
	var saved_count: int = park.caught_count
	var splat_n: int = park.splatters.splats.size()
	Progress.npcs["leprechauns"] = back
	park.caught_count = 0
	park.splatters.splats.clear()
	park._load()
	park.splatters.redraw()
	leps[0].mind.from_dict({})
	leps[0].mind.from_dict((back["leps"] as Dictionary)[leps[0].mind.name])
	_check("park: saved as JSON and loaded back: count, splatters (drawn again) and what they remember", park.caught_count == saved_count \
		and park.splatters.splats.size() == splat_n and park.splatters.nodes.size() == splat_n and leps[0].mind.last == "maybe" and leps[0].mind.remembers(), \
		[park.caught_count, saved_count, park.splatters.splats.size(), splat_n, leps[0].mind.last])
	# A splatter skips what it's told to skip (the leprechauns): a slab over the whole park,
	# skipped, lets it land below; not skipped, it lands on the slab.
	var slab := StaticBody3D.new()
	slab.collision_layer = 1
	var slab_shape := CollisionShape3D.new()
	var slab_box := BoxShape3D.new()
	slab_box.size = Vector3(park.grounds.area.size.x + 10.0, 1.0, park.grounds.area.size.y + 10.0)
	slab_shape.shape = slab_box
	slab.add_child(slab_shape)
	park.add_child(slab)
	slab.global_position = Vector3(park.grounds.middle.x, 20.0, park.grounds.middle.z)
	await physics_frame
	var splat_keep: Array = park.splatters.splats.duplicate(true)
	var skipped_ok: bool = park.splatters.add([slab.get_rid()] as Array[RID]) and float(park.splatters.splats[-1][1]) < 19.0
	var on_slab: bool = park.splatters.add([] as Array[RID]) and absf(float(park.splatters.splats[-1][1]) - 20.5) < 0.05
	_check("park: a splatter skips what it's told to (the leprechauns), lands on whatever else is there", skipped_ok and on_slab,
		[skipped_ok, on_slab, park.splatters.splats.slice(-2)])
	slab.queue_free()
	park.splatters.splats = splat_keep
	park.splatters.redraw()
	# Pigeons: someone running past (over 5 m/s) flushes them; standing next to them doesn't.
	var pigeon: Dictionary = park.grounds._pigeons[0]
	for pg: Dictionary in park.grounds._pigeons:
		pg["fly"] = 0.0
	var pl_keep: Vector3 = player.global_position
	player.set_physics_process(false)   # hold the velocity we set
	player.global_position = (pigeon["node"] as Node3D).global_position
	player.velocity = Vector3.ZERO
	for i in 5:
		await physics_frame
	var stayed: bool = float(pigeon["fly"]) == 0.0
	player.velocity = Vector3(8.0, 0, 0)
	await physics_frame
	await physics_frame
	var flushed: bool = float(pigeon["fly"]) > 0.0
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	player.global_position = pl_keep
	_check("park: pigeons stay for someone standing by, fly off when someone runs past", stayed and flushed, [stayed, flushed, pigeon["fly"]])
	# Every spot is on the ground or on its thing (bench, swing, gazebo), never sunk inside the hill.
	var sunk := []
	for s in spots:
		var p: Vector3 = s.global_position
		if p.y < _hill_y(hill, p) - 0.05:
			sunk.append([s.act, p])
	# The walk home: all 18 let loose in the middle of the lawn find their own spot and get back to it
	# (fishing, the jig on the gazebo floor, the swings, the bench naps, picnics, wandering).
	_put(player, Vector3(0, 0.1, 70))   # out of the park: nobody notices you
	await _frames(2)
	for i in leps.size():
		var l = leps[i]
		l.snub_t = 0.0
		l._pop_t = 0.0
		l.noticed = false
		if l.state == "popped":
			l._come_back()
		l.release()
		l._leave_spot()
		l.global_position = Vector3(-5.0 + float(i % 6) * 2.0, 0.05, 116.0 + float(i / 6) * 2.0)
		l.velocity = Vector3.ZERO
	var walk0: float = park.bold_speed
	park.bold_speed = walk0 * 2.0   # home at 4.8 m/s (they rush at 5.4): same paths, half the wait
	var home_t := {}
	var t0 := Time.get_ticks_usec()
	for f in 60 * 45:
		await physics_frame
		for l in leps:
			if l.state == "act" and not home_t.has(l.mind.name):
				home_t[l.mind.name] = snappedf(float(f) / 60.0, 0.1)
		if home_t.size() == leps.size():
			break
	park.bold_speed = walk0
	var not_home := leps.filter(func(l) -> bool: return not home_t.has(l.mind.name)).map(func(l) -> Array: return [l.mind.name, l.home["act"], l.state, l.global_position])
	print("park walk home: ", home_t, " in ", (Time.get_ticks_usec() - t0) / 1000, " ms")
	_check("park: every spot on the ground (none inside the hill), the hill's tree and rocks in it; all 18 walk home from the middle and sit back down", sunk.is_empty() and hanging.is_empty() and not_home.is_empty(), [sunk, hanging, not_home])
	# Overheard chat: two sitting side by side, you nearby: sooner or later one says the first half
	# and the other answers (the answer only comes through a chat: b can't bark on its own here).
	var ca = leps.filter(func(l) -> bool: return not l.home.has("swing") and l.home["act"] != "wander")[0]
	var cb = leps.filter(func(l) -> bool: return not l.home.has("swing") and l.home["act"] != "wander")[1]
	for l in leps:
		l.snub_t = 9999.0   # nobody comes over
		l.hide_line()
	ca.global_position = Vector3(0, 0, 118)
	cb.global_position = Vector3(1.5, 0, 118)
	_put(player, Vector3(0.7, 0.05, 122))
	await _frames(2)
	var b_said := ""
	var gap0: float = park.bark_gap
	park.bark_gap = 0.0
	ca._bark_cd = 0.0
	for f in 60 * 40:
		await physics_frame
		for l in [ca, cb]:
			l.state = "act"
			l.noticed = false
		cb._bark_cd = 99.0
		park._event_cd["b_splat"] = park._t
		if ca._bark.visible:   # said its line (a chat opener or a line of its own): next try at once
			ca.hide_line()
			ca._bark_cd = 0.0
		if cb._bark.visible:
			b_said = cb._bark.text
			break
	park.bark_gap = gap0
	_check("park: two sitting together chat (one asks, the other answers)", b_said != "", b_said)
	Progress.npcs.erase("leprechauns")
	await _mode_back(10)   # (back to the default place: the next checks start from there)


func _net_npc_checks() -> void:
	await _switch_mode(7, 12)
	var net = root.get_node("Net")
	var player = get_first_node_in_group("player")
	var c = current_scene.find_child("Consultant", true, false)
	var park = current_scene.find_child("LeprechaunPark", true, false)
	if c == null or park == null or player == null:
		_check("online NPCs: VERTIGO has the consultant and the park", false)
		return
	player.invulnerable = true
	# Online a menu can't stop the shared world: only your player waits.
	var SC = load("res://scripts/ui/screens.gd")
	net.state = net.State.HOSTING
	SC.set_waiting(true)
	await _frames(2)
	var held: bool = not paused and player.process_mode == Node.PROCESS_MODE_DISABLED and SC.is_waiting()
	SC.set_waiting(false)
	await _frames(2)
	var free_again: bool = player.process_mode == Node.PROCESS_MODE_INHERIT and not SC.is_waiting()
	net.state = net.State.OFFLINE
	SC.set_waiting(true)
	var offline_pauses: bool = paused
	SC.set_waiting(false)
	_check("online: a menu holds only your player (the world goes on); offline it still pauses the game",
		held and free_again and offline_pauses and not paused, [held, free_again, offline_pauses])
	# The consultant: the host's state shows on a friend's copy; a friend's hit shows there and goes to the host.
	c.barks = false
	c.reads_attacks = false
	c.mind.from_dict({"title": 3})
	c._show_title(false)
	c.start_act("phone")
	var host_state: Array = c.net_state()
	c.mind.from_dict({})
	c._stop_act()
	net.state = net.State.JOINED
	await _frames(2)
	c.net_apply(host_state)
	await _frames(2)
	var shows: bool = c.idle.act == "phone" and c.mind.title_i == 3 and c._banana.visible and c._sign.text == c.mind.title().to_upper()
	var hits_before: int = c.mind.hits
	var jolt_before: Vector3 = c._jolt_v
	c.hit("punch", c.global_position + Vector3(0, 1, -1))
	var hit_local: bool = c._jolt_v != jolt_before and c.mind.hits == hits_before and c._streak == 0
	net.state = net.State.OFFLINE
	await _frames(2)
	var own_again: bool = c.idle.act == "" and not c._was_copy
	_check("online NPCs: a friend's consultant does what the host's does (act, title); your hit moves him at once and is the host's to count",
		shows and hit_local and own_again, [shows, hit_local, own_again])
	c._grow_tie()
	# The park: a friend's leprechauns stand, pose and hide where the host's are; the count and splatters are the host's.
	var lep = park.leps[0]
	net.state = net.State.JOINED
	await _frames(2)
	var spot: Vector3 = lep.global_position + Vector3(1.5, 0, 0)
	park.net_place(0, [0.0, spot, 1.0, 0.0, 0.0, 2.0, 0.0, 0.2, 3.0])
	var placed: bool = lep.global_position.distance_to(spot) < 0.01 and lep.look.pose == "sit" and lep.visible and lep.is_in_group("hittable")
	park.net_place(0, [0.0, spot, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	var gone: bool = not lep.visible and not lep.is_in_group("hittable") and lep._col.disabled
	var count_was: int = park.caught_count
	park.net_take_state(count_was + 7, [[0.0, 1.0, 120.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0]])
	var state_ok: bool = park.caught_count == count_was + 7 and park.splatters.splats.size() == 1
	net.state = net.State.OFFLINE
	await _frames(2)
	_check("online NPCs: a friend's leprechauns are where the host's are (pose, hidden when popped); the host's count and splatters show; offline your own come back",
		placed and gone and state_ok and park.caught_count == count_was and lep.visible, [placed, gone, state_ok, park.caught_count])
	# On the host the leprechauns go after a friend too: enough on their legs and they're caught.
	var r = load("res://scripts/net/remote_player.gd").new()
	r.setup("Friend", 2)
	current_scene.add_child(r)
	var t = load("res://scripts/net/friend_target.gd").new()
	t.friend = r
	r.add_child(t)
	r.global_position = park.grounds.middle + Vector3(4, 0.1, 4)
	player.global_position = park.grounds.middle + Vector3(-30, 0.1, -30)   # (far: the friend is the nearest)
	net.state = net.State.HOSTING
	var picked: bool = park.target_for(r.global_position + Vector3(1, 0, 0)) == t
	var pile_was: int = park.pile_size
	park.pile_size = 4   # (an earlier check may have left it anywhere)
	var caught_before: int = park.caught_count
	for i in park.pile_size:
		park.try_grab(park.leps[i + 1], t)
	var on_legs: int = (park.friend_grabs.get(t, []) as Array).size()
	await _frames(3)
	var caught_ok: bool = park.caught_count == caught_before + 1 and (park.friend_grabs.get(t, []) as Array).is_empty() \
		and park.grabbers.is_empty() and park.target_for(r.global_position) != t
	net.state = net.State.OFFLINE
	r.queue_free()
	await _frames(2)
	_check("online NPCs: on the host the leprechauns go after the nearest friend, grab their legs, and enough of them catch the friend",
		picked and on_legs == park.pile_size and caught_ok, [picked, on_legs, park.caught_count - caught_before])
	park.pile_size = pile_was
	await _mode_back(10)   # (back to the default place: the next checks start from there)


func _consultant_checks() -> void:
	await _switch_mode(7, 12)
	var c = current_scene.find_child("Consultant", true, false)
	var talk = root.get_node("Talk")
	var player = get_first_node_in_group("player")
	_check("consultant: in VERTIGO by the spawn, talkable, a quiet zone over the spawn", c != null and c.is_in_group("interactables") \
		and c.global_position.distance_to(Vector3(0, 0, 82)) < c.quiet_radius and c.dialogue != null)
	if c == null:
		return
	var lab_c = root.get_node("Lab")
	var needs_ok := []   # [his settings show with their switch on, and are gone with it off]
	for row: Array in [["barks", "bark_every"], ["reads_attacks", "flinch_time"], ["hit_reactions", "meltdown_at"], ["idle_acts", "do_nap"]]:
		lab_c.set_value("NPCs", row[0], true)
		var with_it: bool = lab_c.needs_met("NPCs", row[1])
		lab_c.set_value("NPCs", row[0], false)
		needs_ok.append(with_it and not lab_c.needs_met("NPCs", row[1]))
		lab_c.set_value("NPCs", row[0], null)
	var still_there := ["NPCs", "Arcade", "Doors"].filter(func(s: String) -> bool: return not lab_c.has_section(s) or not lab_c.setting_info(s, "quiet_radius").is_empty())
	_check("consultant: his settings show in the Lab only with their switch on; Quiet Radius, which nothing uses, isn't there for him, the arcade or the doors; the three arcade sections are one category",
		not needs_ok.has(false) and still_there.is_empty() and lab_c.place_of("Arcade Grandma")[1] == "Arcade" and lab_c.place_of("Arcade Ritual God")[1] == "Arcade", [needs_ok, still_there, lab_c.place_of("Arcade Grandma")])
	player.invulnerable = true
	c.barks = false
	c.reads_attacks = false
	c.mind.from_dict({})
	c._show_title(false)
	_check("consultant: starts as Real Estate Consultant (sign + tag)", c._sign.text == "REAL ESTATE CONSULTANT" and c._tag.text == "Real Estate Consultant", c._sign.text)
	var tr0: float = c.text_range
	var near_only: bool = c.text_range == 5.0 and c._bark.read_from == 5.0 and c._tag.visibility_range_end == c.tag_range and c.catch_range < c.text_range and c.bark_range <= c.text_range
	c.text_range = 25.0   # (the Lab knob, live)
	var follows: bool = c._bark.read_from == 25.0 and c._tag.visibility_range_end == c.tag_range
	c.text_range = tr0
	var S = load("res://scripts/npc/speech_bubble.gd")
	var reads: bool = S.read_time("Hi.") >= 4.0 and S.read_time("x".repeat(100)) > 9.0
	_check("consultant: what he says shows only within 5 m (his tag on its own knob); he calls out and can be caught only where you can read him; lines stay up long enough to read", near_only and follows and reads,
		[c._tag.visibility_range_end, c._bark.read_from, follows])
	_put(player, c.global_position + Vector3(0, 0.1, -2.5))   # (talks end if you're further than Talk.walk_away_range)
	await _frames(2)
	# First talk: the macho intro, then the menu (no "about yourself" while you're strangers).
	c.interact(player)
	var intro: String = await _hear(talk)
	var menu: Array = talk.answers()
	_check("consultant: first talk = the intro, then the menu (the game runs on)", talk.is_open and not paused and intro.contains("ten-dollar square") \
		and menu.has("What's your name?") and menu.has("Tell him what he really is") and not menu.has("Tell me about yourself."), [intro.left(60), menu])
	# Phase 1: three good pushes break the first title (the speaker's name changes with it).
	for step: Array in [["Tell him", "not a Real Estate"], ["REAL?", ""], ["Tell him", "And Estate"], ["Tell him", "Name one"], ["Exactly", ""]]:
		await _say(talk, step[0])
		if step[1] != "":
			await _say(talk, step[1])
	var flipped: String = await _hear(talk)
	_check("consultant: three good pushes = Fake Hut Beginner (sign, tag, speaker, muscles deflate)", c.mind.title_i == 1 and c._sign.text == "FAKE HUT BEGINNER" \
		and talk.line != null and talk.line.character == "Fake Hut Beginner" and c._muscles[0].scale.x < 1.0, [c.mind.title_i, c.mind.doubt, c._sign.text, flipped.left(80)])
	# His name: never.
	for i in 3:
		await _say(talk, "your name")
	var dodge: String = await _hear(talk)
	_check("consultant: dodges his name, differently each time", c.mind.dodges == 3 and dodge.contains("Nice try"), [c.mind.dodges, dodge.left(80)])
	await _say(talk, "See you around")
	await _hear(talk)
	_check("consultant: goodbye ends the talk properly (unpaused, saved)", not talk.is_open and not paused and not c.mind.walked_off \
		and Progress.npc("consultant").get("title") == 1, Progress.npc("consultant"))
	# No freeze: mid-talk the game runs and you can move; his lines show over his head in his
	# colours (over the crosshair when he's off screen, its tail on his side); answers sit under the
	# crosshair and a number key says one (it's taken: no weapon swap); firing ends the talk,
	# and so does walking off past walk_away_range (for how long: tests/smoke/talking.gd).
	var to_him: Vector3 = c.global_position - player.global_position
	player.rotation.y = atan2(-to_him.x, -to_him.z)
	player.head.rotation.x = 0.0
	c.interact(player)
	await _talk_to_answers(talk)
	var runs: bool = talk.is_open and not paused and talk.choosing() and talk.bubble == c._bark
	var head: bool = talk.over_head() and talk._box.paper == c._bark.paper and talk._box.strip == c._bark.strip and talk._box.who == c.mind.title()
	var at0: Vector3 = player.global_position
	Input.action_press("move_left")
	await _frames(15)
	Input.action_release("move_left")
	var moved: bool = player.global_position.distance_to(at0) > 0.5 and talk.is_open
	player.rotation.y += PI   # (back to him)
	await _frames(2)
	var middle: float = talk._root.size.x * 0.5
	var above: bool = not talk.over_head() and talk._box.get_rect().end.y < talk._root.size.y * 0.5 and absf(talk._box.get_rect().get_center().x - middle) < 2.0 \
		and absf(talk._box.points_at.x - middle) > talk._box.size.x * 0.5
	player.rotation.y -= PI
	await _frames(2)
	var before_line = talk.line
	var k := InputEventKey.new()
	k.physical_keycode = KEY_2
	k.pressed = true
	Input.parse_input_event(k)
	await _frames(2)
	k = k.duplicate()
	k.pressed = false
	Input.parse_input_event(k)
	var number_says: bool = talk.line != before_line
	talk.stop(true)
	await process_frame
	c.interact(player)
	await _talk_to_answers(talk)
	var fire := InputEventAction.new()
	fire.action = "fire"
	fire.pressed = true
	player.head.rotation.x = 1.3   # (into the sky)
	Input.parse_input_event(fire)
	await _frames(2)
	fire = fire.duplicate()
	fire.pressed = false
	Input.parse_input_event(fire)
	player.head.rotation.x = 0.0
	var fire_ends: bool = not talk.is_open
	await _frames(2)
	c.interact(player)
	await _talk_to_answers(talk)
	var near_open: bool = talk.is_open
	_put(player, c.global_position + Vector3(0, 0.1, -(talk.walk_away_range + 1.0)))
	await _frames(int(talk.walk_away_time * 60.0) + 5)
	var walk_ends: bool = near_open and not talk.is_open
	await _frames(2)
	_put(player, c.global_position + Vector3(0, 0.1, -2.5))
	await _frames(2)
	_check("talk: no freeze (game runs, you move), his lines over his head in his colours, with his name (over the crosshair when he's off screen, its tail to his side), a number key says an answer, firing or walking off ends it",
		runs and head and moved and above and number_says and fire_ends and walk_ends, [runs, head, moved, above, number_says, fire_ends, walk_ends])
	# Walking off mid-talk is remembered, and he brings it up.
	c.interact(player)
	await _talk_to_answers(talk)
	talk.stop(true)
	await process_frame
	var off: bool = c.mind.walked_off
	c.interact(player)
	var back: String = await _hear(talk)
	_check("consultant: walk off mid-talk = he brings it up next time", off and (back.contains("walked off") or back.contains("left in the middle") or back.contains("walking out")), back.left(80))
	talk.stop(true)
	await process_frame
	# Phase 2: a title needs small talk first.
	c.mind.from_dict({"title": 2, "rapport": 12, "talks": 5})
	c._show_title(false)
	c.interact(player)
	await _say(talk, "Tell him")
	var early: String = await _hear(talk)
	var early_ok: bool = c.mind.title_i == 2 and c.mind.phase() == 2 and (early.contains("warmed up") or early.contains("Small talk"))
	await _say(talk, "property")
	await _say(talk, "Pass")
	await _say(talk, "Tell him")
	await _say(talk, "Where?")
	await _say(talk, "Pretend Garage Intern")
	await _hear(talk)
	_check("consultant: getting to know him: chat first, then one good push (Pretend Garage Intern)", early_ok and c.mind.title_i == 3 and menu.size() > 0 \
		and talk.answers().has("Tell me about yourself."), [early.left(60), c.mind.title_i, talk.answers()])
	talk.stop(true)
	await process_frame
	# Phase 3: one line gives a title; or he names himself when you arrive.
	c.mind.from_dict({"title": 10, "rapport": 40, "talks": 30})
	c.self_title_chance = 0.0
	c.interact(player)
	await _say(talk, "You know what you are")
	await _say(talk, "Cardboard-Box Guessologist")
	var quick: String = await _hear(talk)
	var quick_ok: bool = c.mind.title_i == 11 and quick.contains("Guessologist")
	talk.stop(true)
	await process_frame
	c.self_title_chance = 1.0
	c.interact(player)
	var self_named: String = await _hear(talk)
	_check("consultant: known: one line = a new title, or he names himself on arrival", quick_ok and c.mind.title_i == 12 and self_named.contains("Porta-Potty"), [quick.left(60), c.mind.title_i, self_named.left(90)])
	talk.stop(true)
	await process_frame
	c.self_title_chance = 0.4
	# Rock bottom: no more titles to give.
	c.mind.from_dict({"title": 20, "rapport": 60, "talks": 50})
	c._show_title(false)
	c.interact(player)
	await _hear(talk)
	_check("consultant: rock bottom = Fake Nowhere Nonsense Merchant, no title option", c._sign.text == "FAKE NOWHERE NONSENSE MERCHANT" \
		and not talk.answers().any(func(a: String) -> bool: return a.contains("Tell him") or a.contains("what you are")), talk.answers())
	talk.stop(true)
	await process_frame
	# A boss fight since you last spoke: he brings it up.
	Progress.note_fight("BONK", false)
	c.mind.walked_off = false
	c.interact(player)
	var news: String = await _hear(talk)
	_check("consultant: talks about your last boss fight", news.contains("BONK") and Progress.last_fight.is_empty(), news.left(90))
	talk.stop(true)
	await process_frame
	# Every title has listing + flip lines that parse; the ladder is 21 long with 21 homes.
	var cm = c.mind
	_check("consultant: 20 titles + his real one, a home for each", cm.TITLES.size() == 21 and cm.HOMES.size() == 21 and cm.LAST == 20)
	# Barks when you walk by; flinches when you aim at him (he ducks, says something).
	c.mind.from_dict({})
	c._show_title(false)
	c.barks = true
	c._bark_cd = 0.0
	_put(player, c.global_position + Vector3(-5, 0.05, 0))
	await _frames(20)
	var barked: bool = c._bark.visible and c._bark.text != ""
	c._bark.hide_line()
	c.reads_attacks = true
	c.read_time = 0.05
	player.arsenal.switch_to(0)
	await _frames(30)
	var f0: int = c.mind.flinches
	_aim_at(player, c.interact_point())
	await _frames(40)   # longer than a held aim
	var looked: bool = c.mind.flinches == f0   # just looking at him (to talk) doesn't scare him
	for i in 30:
		if i % 10 == 0:
			player.arsenal.used.emit(player.arsenal.def(), &"fire")   # a shot right past him (the holder's event enemies read)
		await physics_frame
		if c.mind.flinches > f0:
			break
	await _frames(6)
	_check("consultant: barks as you pass; a look doesn't scare him, a shot past him does (ducks + a line)", barked and looked and c.mind.flinches > f0 and c._flinch_t > 0.0 and c._bark.visible, [barked, c.mind.flinches, c._bark.text])
	c.barks = false
	# Getting hit: a real shot and a real punch land on him (no damage), every weapon its
	# own reaction + line, a shotgun blast is one reaction, he escalates, then brings it up.
	c.reads_attacks = false
	c.mind.from_dict({})
	c._bark.hide_line()
	c._flinch_t = 0.0
	await _frames(30)
	_put(player, c.global_position + c.global_basis.z * -4.0 + Vector3(0, 0.05, 0))
	await _frames(4)
	_aim_at(player, c.global_position + Vector3.UP * 1.3)
	await _frames(2)
	player.gun.shoot()
	await _frames(3)
	var shot_line: String = c._bark.text
	var shot_ok: bool = c.mind.hits == 1 and c._bark.visible and c._jolt_v.length() + c._jolt.length() > 0.01
	_put(player, c.global_position + c.global_basis.z * -1.6 + Vector3(0, 0.05, 0))
	await _frames(4)
	_aim_at(player, c.global_position + Vector3.UP * 1.3)
	await _frames(2)
	player.fist.punch()
	for i in 30:
		await physics_frame
		if c.mind.hits > 1:
			break
	_check("consultant: a real rifle shot and a real punch land on him (a line, a jolt, no damage)", shot_ok and c.mind.hits == 2, [c.mind.hits, shot_line])
	var heard := {}
	var lines := {}
	for kind: String in ["bullet", "shotgun", "rail", "punch", "hook", "sword", "slam"]:
		var l = await root.get_node("DialogueManager").get_next_dialogue_line(c.dialogue, "hit_" + kind, [{"him": c.mind}])
		lines[kind] = l != null and l.text != ""
	c._streak = 0
	c._streak_t = 0.0
	c._tier = 0
	c._line_t = 99.0
	var h0: int = c.mind.hits
	c.hit("rail", c.global_position)
	var spun: bool = c._spin > 6.0
	c.hit("rail", c.global_position)   # the same frame (a pellet of the same blast): one reaction
	var one: bool = c.mind.hits == h0 + 1
	await physics_frame
	c.hit("slam", c.global_position)
	var hopped: bool = c._hop_v > 0.0
	await physics_frame
	c.hit("sword", c.global_position)
	var tie: bool = c._tie.scale.y < 0.9
	for i in c.meltdown_at:
		await physics_frame
		c.hit("bullet", c.global_position + Vector3.LEFT)
	await _frames(3)
	var melt: bool = c._tier == 2 and c._bark.visible
	_check("consultant: each weapon its own lines + move (rail spins, slam hops, sword shortens the tie), one blast = one hit, keeps going = meltdown",
		not lines.values().has(false) and spun and one and hopped and tie and melt, [lines, spun, one, hopped, tie, c._tier, c._bark.text])
	c.mind.talks = 3   # (not the first-meeting intro)
	c.interact(player)
	var hurt_line: String = await _hear(talk)
	_check("consultant: next talk he brings up the hits (then forgives you)", (hurt_line.to_lower().contains("hit") or hurt_line.contains("shot")) and c.mind.hurt == 0 and not hurt_line.contains("handsome") and talk.answers().has("See you around."), [hurt_line.left(120), c.mind.hurt])
	talk.stop(true)
	await process_frame
	_check("consultant: ...and the tie's back after the talk", c._tie.scale.y == 1.0)
	# Idle: nobody's talking to him, so he gets up to things; each has its pose and prop.
	c.mind.from_dict({})
	c.mind.talks = 3
	c._streak = 0
	c._streak_t = 0.0
	c._flinch_t = 0.0
	c.reads_attacks = false
	_put(player, c.global_position + c.global_basis.z * -16.0 + Vector3(0, 0.05, 0))   # in sight, not close
	c._idle_cd = 0.0
	await _frames(3)
	var started: bool = c.idle.act != ""
	var looks := {}
	for a: String in ["mirror", "pushups", "phone", "boxing", "nap"]:
		c.start_act(a)
		c.idle.t = 1.25
		await _frames(25)
		match a:
			"mirror":
				looks[a] = c._mirror.visible and c._muscles[1].rotation.z > 0.8
			"pushups":
				await _frames(20)
				looks[a] = c._body.rotation.x < -0.8 and c._hitbox.global_position.distance_to(c._body.to_global(Vector3(0, 1.05, 0))) < 0.05   # (on the floor behind his desk; and a shot finds him there)
			"phone":
				looks[a] = c._banana.visible and c._muscles[1].rotation.x > 1.5
			"boxing":
				looks[a] = not c._mirror.visible and not c._banana.visible
			"nap":
				looks[a] = c._zzz.visible and c._head.rotation.x < -0.3
	c.start_act("mirror")   # (not the nap: walking up never catches a nap)
	c._bark.hide_line()
	_put(player, c.global_position + c.global_basis.z * -4.4 + Vector3(0, 0.05, 0))   # close enough to read him (text_range), not caught yet (catch_range): you can watch
	c._mutter_t = 0.0
	await _frames(6)
	var muttered: bool = c._bark.visible and c.idle.act != ""   # (still at it: not caught)
	_put(player, c.global_position + c.global_basis.z * -16.0 + Vector3(0, 0.05, 0))
	_check("consultant: alone, he gets up to things (mirror, push-ups behind the desk, banana phone, boxing, nap) and mutters; you can watch (and read him) from 4.4 m without catching him", started and not looks.values().has(false) and muttered, [started, looks, c._bark.text])
	c.start_act("boxing")
	c.idle.t = c.idle.length - 3.6
	await _frames(10)
	var ow: bool = c.idle.pulled_muscle() and c._bark.visible and c._muscles[1].rotation.z > 0.4
	c.start_act("nap")
	_put(player, c.global_position + c.global_basis.z * -4.0 + Vector3(0, 0.05, 0))
	await _frames(20)
	var slept_on: bool = c.idle.act == "nap"
	c._on_threat(0, Vector3.ZERO)
	await _frames(4)
	_check("consultant: boxing ends in a pulled muscle; walking up doesn't wake a nap, a scare does", ow and slept_on and c.idle.act == "" and c._bark.visible and c._flinch_t == 0.0, [ow, slept_on, c.idle.act, c._bark.text])
	_put(player, c.global_position + c.global_basis.z * -16.0 + Vector3(0, 0.05, 0))
	await _frames(3)
	c.start_act("mirror")
	await _frames(3)
	_put(player, c.global_position + c.global_basis.z * -3.0 + Vector3(0, 0.05, 0))
	await _frames(6)
	var caught: bool = c.idle.act == "" and c._caught == "mirror" and c._bark.visible
	c.interact(player)
	var excuse: String = await _hear(talk)
	_check("consultant: walk up on him = caught (an excuse), and he explains himself when you talk", caught and excuse.contains("mirror") and c.mind.caught == "" and talk.answers().has("See you around."), [caught, excuse.left(120)])
	talk.stop(false)
	await process_frame
	c.idle_acts = false
	_put(player, c.global_position + c.global_basis.z * -16.0 + Vector3(0, 0.05, 0))
	c._idle_cd = 0.0
	await _frames(5)
	_check("consultant: Lab switch off = he just stands there", c.idle.act == "")
	c.idle_acts = true
	Progress.npcs.erase("consultant")
	await _mode_back(8)
