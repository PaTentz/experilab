extends "res://tests/smoke/weapons.gd"
## Smoke test, part: Places: the small enemies, VERTIGO (doors, lava, districts), boss arenas.
## (A chain: each part extends the one before; tests/smoke_test.gd runs them all.)
## Untyped on purpose, like the runner: naming a game class that uses an autoload breaks the compile.

# What these tests expect of VERTIGO's placed pieces (scenes/levels/vertigo.tscn). Moving one of
# these in the editor = update it here too (the test then checks the new spot still works).
const VG_OFFICE_H := 5.0                    # the office walls (their roof is 0.5 m on top)
const VG_ALLEY_Z := -85.0                   # the long alley's middle line (kept clear end to end)
const VG_TOWER := Vector3(0, 0, -72)        # the water tower in the north street
const VG_TOWER_TOP := 6.5
const VG_ARCADE := Rect2(-22, 66, 9, 12)    # the arcade by the spawn (x, z, width, depth)
const VG_OFFICE_ROOMS: Array[Vector2] = [Vector2(-77, -8), Vector2(-77, 8), Vector2(-63, -8), Vector2(-63, 8), Vector2(-35, -8), Vector2(-35, 8)]   # under each skylight


# The shared small-enemy list (Foes / FoeDef): every kind keeps the same contract, so the
# online copies, the encounter director and the Lab need nothing per kind.
func _foe_list_checks(_player) -> void:
	var lab = root.get_node("Lab")
	var net = root.get_node("Net")
	var bad := []
	var ids := {}
	var names := {}
	var sections := {}
	for i in Foes.count():
		var d: FoeDef = Foes.def(i)
		ids[d.id] = true
		sections[d.lab_section] = true
		if d.encounter_name != "":
			names[d.encounter_name] = true
			if Foes.by_encounter_name(d.encounter_name) != d or d.slots.is_empty():
				bad.append([d.id, "encounter name / slots"])
		if d.lab_section == "" or d.lab_tab == "":
			bad.append([d.id, "Lab section / tab"])
		var e: Node3D = d.make()
		if e == null:
			bad.append([d.id, "can't be made"])
			continue
		e.position = Vector3(600 + i * 4, 400, 600)
		root.add_child(e)
		e.set_physics_process(false)
		for m in ["net_status", "net_apply", "net_extra", "net_show"]:
			if not e.has_method(m):
				bad.append([d.id, "no " + m])
		if StringName(str(e.get("kind"))) != d.id or Foes.number_of(e) != i or not e.is_in_group("foes") or not e.is_in_group(String(d.id) + "s") \
				or not ("puppet" in e) or not ("net_id" in e) or not ("encounters_on" in e):
			bad.append([d.id, "kind / groups / online fields"])
		var st: Vector3 = e.call("net_status")
		if st.x != 0.0 or absf(st.y - 1.0) > 0.01:
			bad.append([d.id, "a new one isn't standing at full health", st])
		e.queue_free()
		# A friend's copy, made from the number alone: the same kind, and it doesn't think.
		var p: Node3D = net._make_puppet(i, Vector3(600 + i * 4, 400, 640), 0.0, root)
		if Foes.number_of(p) != i or not bool(p.get("puppet")) or ("respawns" in p and bool(p.get("respawns"))):
			bad.append([d.id, "friend's copy"])
		p.queue_free()
		if d.group_script != null:
			var g: Node3D = d.make_group()
			for k in ["kind", "size", "respawns", "prepare"]:
				if not (k in g):
					bad.append([d.id, "group has no " + k])
			if d.group_lab_section == "":
				bad.append([d.id, "group's Lab section"])
			g.free()
	_check("foes: every enemy kind has its own id, Lab section and encounter name; each is made with the shared online part (kind, groups, status, a friend's copy)",
		ids.size() == Foes.count() and sections.size() == Foes.count() and Foes.def(-1) == null and Foes.def(Foes.count()) == null
		and Foes.number_of(null) == -1 and Foes.number_of(Node3D.new()) == -1 and Foes.by_encounter_name("nope") == null and bad.is_empty(), bad)
	await process_frame
	# The encounter director: a stand-in per kind (and per group), a kind's own switch decides
	# if it's sent, and it makes each kind from the list.
	var enc = load("res://scripts/game/encounters.gd").new()
	enc.enabled = false
	root.add_child(enc)
	var have_all := true
	for d: FoeDef in Foes.all():
		have_all = have_all and enc.templates.has(String(d.id) + "s")
	var charger: FoeDef = Foes.by_encounter_name("charger")
	var on_before: bool = enc._allowed("charger")
	enc.templates[String(charger.id) + "s"].set("encounters_on", false)
	var off_now: bool = not enc._allowed("charger")
	enc.templates[String(charger.id) + "s"].set("encounters_on", true)
	var made: Node3D = enc._make("charger", Vector3(640, 400, 600))
	var made_ok: bool = made != null and Foes.number_of(made) == Foes.all().find(charger) and not bool(made.get("respawns"))
	var pack: Node3D = enc._make("hunters", Vector3(660, 400, 600))
	var pack_ok: bool = pack != null and pack.has_method("alive") and pack.alive().size() == enc.PACK_SIZE
	var turret: Node3D = enc._make("turret", Vector3(680, 400, 600))
	var turret_ok: bool = turret != null and turret.position.is_equal_approx(Vector3(680, 400, 600))
	enc.queue_free()
	# Saved tuning from the old per-kind switches on the encounter director lands on each kind's own.
	var old: Dictionary = lab._moved({"Encounters": {"chargers": false, "turrets": true, "max_active": 4}})
	var migrated: bool = old.get("Chargers", {}).get("encounters_on") == false and old.get("Turrets", {}).get("encounters_on") == true \
		and old.get("Encounters", {}) == {"max_active": 4}
	_check("foes: the encounter director has every kind's stand-in, sends a kind only while its own switch is on, makes kinds and packs from the list; old switches migrate",
		have_all and on_before and off_now and made_ok and pack_ok and turret_ok and migrated,
		[have_all, on_before, off_now, made_ok, pack_ok, turret_ok, old])
	await process_frame


# Small enemies, one at a time on a private pad (in VERTIGO, its own enemies sent away):
# each kind does its thing; the mortar, the hunter pack, the shield brute's shield.
func _foe_trial_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "play_mode", 6)   # an old save still set to CIRCUIT (removed): opens VERTIGO
	await _frames(12)
	var first_scene := current_scene
	await _frames(30)   # it stays: the save now says VERTIGO, so the Lab doesn't restart it again
	_check("modes: an old save set to a removed hub (CIRCUIT, 6) opens VERTIGO once and the save is fixed", get_first_node_in_group("run").mode == 7 \
		and current_scene.get_node_or_null("Vertigo") != null and current_scene == first_scene and lab.effective_play_mode() == 7,
		[get_first_node_in_group("run").mode, current_scene == first_scene, lab.effective_play_mode()])
	lab.set_value("Encounters", "enabled", false)
	await _frames(3)
	var player = get_first_node_in_group("player")
	player.invulnerable = false
	player.max_health = 1000.0
	_test_box(Vector3(300, -0.5, 0), Vector3(60, 1, 60))
	var made := {}
	for d in load("res://scripts/enemies/foes.gd").all():   # (by path: Foes uses autoloads)
		if String(d.id) in ["rusher", "lancer", "wisp", "mortar", "bulwark"]:
			var c: Node3D = d.make()
			c.position = Vector3(300 + made.size() * 4.0, 0.05, -40)
			current_scene.add_child(c)
			made[String(d.id)] = c
	await physics_frame
	for c in made.values():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	_check("foes: one of each kind made from its file, on the pad", made.size() == 5, made.keys())
	# One at a time on the pad: does it hurt you within a few seconds?
	var rusher = made["rusher"]
	var lost: float = await _foe_trial(rusher, player, Vector3(300, 0.05, -10), 120)
	var lost_src: String = player.last_hurt_source
	var lancer = made["lancer"]
	var beam: float = await _foe_trial(lancer, player, Vector3(300, 0.05, -25), 130)
	var beam_src: String = player.last_hurt_source
	_check("foes: charger runs in and lunges, sniper's beam lands", lost > 0.0 and lost_src == "charger" \
		and beam > 0.0 and beam_src == "sniper", [lost, lost_src, beam, beam_src])
	var wisp = made["wisp"]
	wisp._t = 0.6
	await _foe_trial(wisp, player, Vector3(300, 5, -14), 60)
	var shots := get_nodes_in_group("projectiles").filter(func(n): return n.get("label") == "floater")
	_check("foes: floater shoots", shots.size() > 0)
	_clear("projectiles")
	# Mortar: lobs a shell with a landing circle that hurts you in the open; a roof over you
	# takes it; right next to it, it can't fire and shuffles away.
	var mortar = made["mortar"]
	mortar.lead = 0.0
	mortar.spread = 0.0
	mortar._t = 0.3
	var marked := false
	mortar.process_mode = Node.PROCESS_MODE_INHERIT
	mortar.global_position = Vector3(300, 0.05, -20)
	mortar.home = mortar.global_position
	mortar.velocity = Vector3.ZERO
	_put(player, Vector3(300, 0.05, 0))
	player.health = 1000.0
	mortar.aggro = true
	for i in 200:
		await physics_frame
		for s in get_nodes_in_group("mortar_shells"):
			marked = marked or (s._marker != null and is_instance_valid(s._marker))
		if player.health < 1000.0:
			break
	_check("mortar: lobs a shell with a landing circle, it hurts you in the open", mortar.shells >= 1 and marked \
		and player.health < 1000.0 and player.last_hurt_source == "mortar", [mortar.shells, marked, player.health, player.last_hurt_source])
	var roof = _test_box(Vector3(300, 3.2, 0), Vector3(6, 0.4, 6))
	await _frames(40)
	_put(player, Vector3(300, 0.05, 0))
	player.health = 1000.0
	var fired0: int = mortar.shells
	mortar._t = 0.3
	for i in 160:
		await physics_frame
	_check("mortar: a roof over you takes the shell", mortar.shells > fired0 and player.health == 1000.0, [mortar.shells - fired0, player.health])
	roof.queue_free()
	_clear("mortar_shells")
	mortar.global_position = Vector3(300, 0.05, -4)
	mortar.velocity = Vector3.ZERO
	_put(player, Vector3(300, 0.05, 0))
	var fired1: int = mortar.shells
	mortar._t = 0.3
	await _frames(45)
	_check("mortar: too close, it can't fire and shuffles away", mortar.shells == fired1 \
		and mortar.global_position.distance_to(player.global_position) > 4.5, [mortar.shells - fired1, mortar.global_position.distance_to(player.global_position)])
	mortar.process_mode = Node.PROCESS_MODE_DISABLED
	player.health = 1000.0
	# Hunter pack: one notices you = all do; they ring you and only one goes in at a time;
	# its lunge hurts; hit one and it hops aside (dropping its turn); lose one and the rest
	# hang back wider.
	var pk = load("res://scripts/enemies/foes/hunter_pack.gd").new()
	pk.size = 3
	pk.position = Vector3(300, 0, -15)
	current_scene.add_child(pk)
	await physics_frame
	_put(player, Vector3(300, 0.05, 0))
	player.health = 1000.0
	pk.members[0].aggro = true
	await _frames(10)
	var all_on: bool = pk.members.all(func(m): return m.aggro)
	var most := 0
	for i in 420:
		await physics_frame
		var n := 0
		for m in pk.members:
			if m.state in [m.S.RUN_IN, m.S.WINDUP, m.S.LUNGE]:
				n += 1
		most = maxi(most, n)
	_check("hunters: one notices = the pack does; one goes in at a time; its lunge hurts", all_on and most == 1 \
		and pk.strikes >= 2 and player.health < 1000.0 and player.last_hurt_source == "hunter", [all_on, most, pk.strikes, player.health, player.last_hurt_source])
	var h = null
	for i in 120:
		for m in pk.members:
			if m.state == m.S.CIRCLE and m._dodge_cd <= 0.0:
				h = m
		if h != null:
			break
		await physics_frame
	var was: Vector3 = h.global_position
	h.take_hit(5.0, h.global_position + Vector3.UP)
	var dodged: bool = h.state == h.S.DODGE and pk.striker != h
	await _frames(20)
	_check("hunters: hit one and it hops aside", dodged and h.global_position.distance_to(was) > 1.0, [dodged, h.global_position.distance_to(was)])
	var r0: float = pk.slot_for(pk.members[1], Vector3.ZERO).length()
	pk.members[0].take_hit(1000.0, pk.members[0].global_position + Vector3.UP * 0.5)
	await physics_frame
	var r1: float = pk.slot_for(pk.members[1], Vector3.ZERO).length()
	_check("hunters: lose one and the rest circle wider for a while", pk._wary > 0.0 and r1 > r0 * 1.3 and pk.striker == null, [r0, r1])
	pk.queue_free()
	player.health = 1000.0
	# Shield brute: front hits barely land, back hits do, a slam staggers, a parry drops the shield.
	var brute = made["bulwark"]
	brute.global_position = Vector3(300, 0.05, -6)
	brute.rotation.y = 0.0   # faces -z
	_put(player, Vector3(300, 0.05, -12))
	await physics_frame
	var at: Vector3 = brute.global_position + Vector3.UP
	var front = brute.take_hit(20.0, at)
	_put(player, Vector3(300, 0.05, 0))
	var back = brute.take_hit(20.0, at)
	_put(player, Vector3(300, 0.05, -12))
	player.slam.last_slam_frame = Engine.get_physics_frames()
	var slam = brute.take_hit(20.0, at)
	player.slam.last_slam_frame = -1
	var staggered: bool = brute.state == brute.S.STAGGER
	brute.state = brute.S.IDLE
	var up_before: bool = brute.shield_up()
	brute.take_parry_hit(10.0, at)
	_check("foes: shield brute blocks the front, not the back; slam staggers; parry breaks the shield", front.armored \
		and not back.armored and not slam.armored and slam.damage > back.damage and staggered and up_before and not brute.shield_up(),
		[front.armored, back.armored, slam.damage, back.damage, staggered, brute.shield_up()])
	for c in made.values():
		c.queue_free()
	player.max_health = 100.0
	player.health = 100.0
	lab.set_value("Encounters", "enabled", null)
	lab.set_value("Lab", "play_mode", null)
	await _frames(8)


func _hub_door_checks(hub: String) -> void:
	var space: PhysicsDirectSpaceState3D = get_first_node_in_group("player").get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule
	q.collision_mask = 1
	var bad: Array = []
	for d in get_nodes_in_group("portals") + get_nodes_in_group("reserved_doors"):
		var at: Vector3 = d.exit_point()
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 1.0, 1)
		q.transform = Transform3D(Basis(), at + Vector3.UP * 1.0)
		if space.intersect_ray(ray).is_empty() or not space.intersect_shape(q, 1).is_empty():
			bad.append("%s %s" % [d.name, at])
	_check(hub + " doors: floor and headroom where you come out of every door", bad.is_empty(), bad)
	# Console "goto <boss>": in front of that door, looking at it (it's what E would use).
	var cmds = root.get_node("Lab/ConsoleCommands")
	var player = get_first_node_in_group("player")
	var at_all := true
	var why := []
	for t: String in cmds.goto_tokens():
		var went: bool = cmds.cmd_goto(t)
		at_all = at_all and went
		await _frames(3)
		var door = get_nodes_in_group("portals").filter(func(d): return d.title == t)[0]
		at_all = at_all and player.interactor.current == door
		why.append([t, went, player.interactor.current, player.global_position])
	_check(hub + " console: goto <boss> stands you at that door, looking at it; a boss not here says so", at_all \
		and cmds.goto_tokens().size() == get_nodes_in_group("portals").size() and not cmds.cmd_goto("nobody"), why)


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
	var near: Vector3 = NavigationServer3D.map_get_closest_point(lvl.nav_region.get_navigation_map(), hot)
	var off_nav: float = Vector2(near.x - hot.x, near.z - hot.z).length()
	_check(tag + ": lava drawn with the shared shader (Lab switch: old look, embers off); no navmesh on it", shader and flat and back \
		and lvl.nav_ready and (off_nav > 1.5 or near.y > hot.y + 0.8), [shader, flat, back, lvl.nav_ready, near])
	player.invulnerable = inv
	player.health = player.max_health


## VERTIGO: the tall hub. Nine boss doors + two sealed ones, spawn on the street, the
## model city, updrafts (lift, top out, give air jumps back, Lab switch), time per height
## band, and a trip out of a door and back.
func _vertigo_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "play_mode", 7)
	await _frames(12)
	var lvl = current_scene.get_node_or_null("Vertigo")
	var player = get_first_node_in_group("player")
	player.invulnerable = true
	_check("vertigo: built, nine boss doors, two sealed, no boss", lvl != null and get_nodes_in_group("portals").size() == 9 \
		and get_nodes_in_group("reserved_doors").size() == 2 and get_nodes_in_group("boss").is_empty(),
		[lvl, get_nodes_in_group("portals").size(), get_nodes_in_group("reserved_doors").size()])
	_check("vertigo: you start on the street, the spire's room holds the model city", player.is_on_floor() and absf(player.global_position.y) < 0.3 \
		and lvl.get_node("ModelCity").get_child_count() > 5, [player.global_position])
	lab.set_value("Encounters", "enabled", false)   # quiet while the movement checks run
	await _hub_door_checks("vertigo")
	# Every boss door is open from the start (the user's call, 2026-12-09).
	Progress.beaten.clear()
	var open_now := get_nodes_in_group("portals").filter(func(d): return not d.locked()).map(func(d): return d.title)
	_check("vertigo doors: every boss door is open from the start", open_now.size() == 9 \
		and Modes.LIST.all(func(m): return not m.door_gate), open_now)
	# Findable doors: the four tutorial doors stand in the plaza corners; each door has a beam
	# in its colour (grey while locked) that you see from the spawn; Lab switch hides them.
	var doors: Array = get_nodes_in_group("portals")
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var eye: Vector3 = lvl.spawn + Vector3.UP * 1.7
	var beams_ok := true
	var unseen := []
	for d in doors:
		var b: MeshInstance3D = d.get_node_or_null("Beam")
		var want: Color = Color(0.55, 0.55, 0.6) if d.locked() else d.color.darkened(0.1)
		beams_ok = beams_ok and b != null and b.visible and b.material_override.albedo_color.to_html(false) == want.to_html(false)
		var seen := false   # some stretch of the beam is in sight
		for h in [10.0, 20.0, 30.0, 45.0, 60.0]:
			var p: Vector3 = d.global_position + Vector3.UP * (d.height + h)
			seen = seen or space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, p, 1)).is_empty()
		if not seen:
			unseen.append(d.title)
	var plaza: bool = ["bonk", "spindl", "molto", "gloop"].all(func(t):
		var d = doors.filter(func(x): return x.title == t)[0]
		return absf(d.global_position.x) < 25.0 and absf(d.global_position.z) < 25.0 and d.global_position.y < 0.5)
	lab.set_value("Lab", "door_beacons", false)
	var hidden: bool = doors.all(func(d): return not d.get_node("Beam").visible)
	lab.set_value("Lab", "door_beacons", null)
	var shown: bool = doors.all(func(d): return d.get_node("Beam").visible)
	var bonk_beam = doors.filter(func(x): return x.title == "bonk")[0].get_node("Beam")
	var faint: float = bonk_beam.material_override.albedo_color.a
	lab.set_value("Lab", "door_beacon_strength", 0.9)
	var bold: float = bonk_beam.material_override.albedo_color.a
	lab.set_value("Lab", "door_beacon_strength", null)
	shown = shown and faint <= 0.15 and is_equal_approx(bold, 0.9) and lab.knob_doc("Lab", "door_beacon_strength") != ""
	var sealed_no_beam: bool = get_nodes_in_group("reserved_doors").all(func(d): return d.get_node_or_null("Beam") == null)
	_check("vertigo doors: tutorial four in the plaza corners; a beam in each door's colour (grey locked), every one seen from the spawn; Lab door_beacons off / on (described)",
		beams_ok and unseen.is_empty() and plaza and hidden and shown and sealed_no_beam and lab.knob_doc("Lab", "door_beacons") != "",
		[beams_ok, unseen, plaza, hidden, shown, sealed_no_beam])
	var enc_q = current_scene.find_child("Encounters", true, false)
	_check("vertigo doors: quiet zones (no enemy sent in by a door's exit)", doors.all(func(d): return enc_q._quiet(d.exit_point())),
		doors.map(func(d): return d.title))
	# Updraft: carries you up, tops out near its top, gives air jumps back; Lab switch off.
	var u = null
	for c in get_nodes_in_group("updrafts"):
		if c.global_position.is_equal_approx(Vector3(0, 0, 12)):
			u = c
	_put(player, u.global_position + Vector3.UP * 0.2)
	player.air_jump._left = false
	player.double_jump._left = false
	await _frames(45)
	var rising: bool = player.global_position.y > 6.0 and player.double_jump.is_ready() and player.air_jump.is_ready()
	await _frames(150)
	var y_top: float = player.global_position.y
	_check("vertigo: an updraft lifts you, gives your air jumps back, lets you float off its top", rising \
		and y_top > u.height - 4.0 and y_top < u.height + 2.5, [rising, y_top, u.height])
	# A slam goes straight through: mid-slam, the updraft leaves your fall speed alone.
	_put(player, u.global_position + Vector3.UP * 12.0)
	await physics_frame
	await physics_frame
	var could: bool = player.slam.can_slam() and u._inside.has(player)
	player.slam.start()
	var vy_before: float = player.velocity.y
	u._physics_process(0.1)
	var vy_after: float = player.velocity.y
	player.slam.cancel()
	_check("vertigo: a slam goes straight through an updraft (the lift leaves its fall speed alone)", could and vy_before < -10.0 \
		and is_equal_approx(vy_after, vy_before), [could, vy_before, vy_after])
	# Something else leaving it (a friend's body is a StaticBody3D): ignored, you stay in its list
	# (it threw a typed-array error each time: 83 in a session online, 2026-12-13).
	var other := StaticBody3D.new()
	u.body_exited.emit(other)
	other.free()
	_check("vertigo: something that isn't a player leaving an updraft is ignored (you stay lifted)", u._inside.has(player))
	lab.set_value("Updrafts", "enabled", false)
	_put(player, u.global_position + Vector3.UP * 0.2)
	await _frames(30)
	var off_y: float = player.global_position.y
	lab.set_value("Updrafts", "enabled", null)
	_check("vertigo: Lab > Updrafts switch turns them off (and has a description)", off_y < 1.0 and u.enabled \
		and lab.knob_doc("Updrafts", "lift_speed") != "", [off_y])
	var lt: Dictionary = lvl.layer_time
	_check("vertigo: time per height band is counted (street / city / scaffold / sky / air)", lt["city"] > 0.0 and lt["scaffold"] > 0.0 \
		and lt["air"] > 0.0 and lvl.layer_of(0.0) == "street" and lvl.layer_of(40.0) == "sky", lt)
	# Encounters: enemies arrive out of sight, within range, from that part of the map's mix,
	# never more than the cap; the Lab tunes ones already out and ones still to come; the
	# dead are removed (not respawned); off sends them all away.
	var enc = lvl.encounters
	for i in 900:
		if lvl.nav_ready:
			break
		await physics_frame
	_check("vertigo: navmesh bakes, roofs have jump links", lvl.nav_ready and lvl.jump_links.size() >= 15 \
		and lvl.spawn_points.size() > 60, [lvl.nav_ready, lvl.nav_bake_ms, lvl.jump_links.size(), lvl.spawn_points.size()])
	# Built in the editor (scenes/levels/vertigo.tscn): its pieces became the city (none left as
	# nodes), the hook posts are counted from the purple ones, its doors are the placed parts.
	var left_pieces: int = lvl.find_children("*", "Piece", true, false).size()
	_check("vertigo: built from its scene: 400+ pieces taken in, none left; hook points from the purple posts; the placed doors (9 bosses, 2 sealed)",
		lvl.pieces_taken > 400 and left_pieces == 0 and lvl.hook_points.size() >= 10 and lvl.door_spots().size() == 9 and lvl.reserved_spots().size() == 2,
		[lvl.pieces_taken, left_pieces, lvl.hook_points.size(), lvl.door_spots().keys(), lvl.reserved_spots().size()])
	await _vertigo_district_checks(lvl, enc)
	await _vertigo_fog_checks()
	_put(player, Vector3(0, 0.05, 30))
	lab.set_value("Encounters", "spawn_every", 0.1)
	lab.set_value("Encounters", "max_active", 6)
	lab.set_value("Encounters", "enabled", null)
	var most := 0
	for i in 150:
		await physics_frame
		most = maxi(most, enc.active())
	var bad: Array = []
	for h: Dictionary in enc.history:
		var pool: Dictionary = enc.POOLS[h["district"]]
		if h["seen"] or h["distance"] < enc.min_distance or h["distance"] > enc.max_distance or not pool.has(h["kind"]) \
				or not enc.fits_slot(h["kind"], h["slot"]):
			bad.append(h)
	_check("vertigo: enemies arrive out of sight, in range, from the district's mix, up to the cap", enc.history.size() >= 2 \
		and most <= 6 and enc.active() >= 4 and bad.is_empty(), [enc.history.size(), most, enc.active(), bad.slice(0, 2)])
	lab.set_value("Chargers", "run_speed", 3.0)
	var c = enc._make("charger", Vector3(60, 0, 30))
	enc.spawned.append(c)
	var tuned: bool = c.run_speed == 3.0 and get_nodes_in_group("rushers").all(func(r): return r.run_speed == 3.0)
	lab.set_value("Chargers", "run_speed", 5.0)
	tuned = tuned and c.run_speed == 5.0
	lab.set_value("Chargers", "run_speed", null)
	_check("vertigo: the Lab tunes enemies sent in (out now and still to come)", tuned and c.run_speed == 7.5, [c.run_speed])
	# Shared shapes: enemies of a kind share their meshes and eye materials (built once),
	# but each has its own body material, so a hit flashes only the one you hit.
	var c2 = enc._make("charger", Vector3(64, 0, 30))
	enc.spawned.append(c2)
	await physics_frame
	var eyes := func(e) -> Array:
		return e.visual.get_children().filter(func(m): return m is MeshInstance3D and m.mesh is SphereMesh)
	var e1: Array = eyes.call(c)
	var e2: Array = eyes.call(c2)
	var same_meshes: bool = c.body_mesh.mesh == c2.body_mesh.mesh and e1.size() == 4 and e2.size() == 4 \
		and e1[0].mesh == e2[0].mesh and e1[0].material_override == e2[0].material_override
	var own_body: bool = c.body_mesh.material_override != c2.body_mesh.material_override
	c2.take_hit(1.0, c2.global_position + Vector3.UP * 0.5)
	var flash_alone: bool = c2._mat.albedo_color == Color.WHITE and c._mat.albedo_color != Color.WHITE
	var S = load("res://scripts/combat/shapes.gd")
	var cache_ok: bool = S.sphere(0.5) == S.sphere(0.5) and S.sphere(0.5) != S.sphere(0.6) and S.sphere(0.5) != S.sphere(0.5, 32) \
		and S.unshaded(Color.RED) == S.unshaded(Color.RED) and S.unshaded(Color.RED) != S.unshaded(Color.BLUE)
	_check("vertigo: enemies share meshes (built once), each flashes on its own; same size = same mesh, other size = other mesh",
		same_meshes and own_body and flash_alone and cache_ok, [same_meshes, own_body, flash_alone, cache_ok])
	var n0: int = enc.active()
	c.take_hit(10000.0, c.global_position + Vector3.UP * 0.5)
	for i in 400:   # (the kill's hit-pause slows game time for a moment)
		await physics_frame
		if not is_instance_valid(c):
			break
	_check("vertigo: a killed enemy is removed, not respawned", not is_instance_valid(c) and enc.active() <= n0 - 1, [enc.active(), n0])
	await _squad_checks(lab, enc)
	await _coin_checks(lab, enc)
	await _arcade_checks()
	lab.set_value("Encounters", "enabled", false)
	await _frames(3)
	_check("vertigo: Encounters off sends them all away", enc.spawned.is_empty() \
		and get_nodes_in_group("critters").all(func(x): return x.is_queued_for_deletion()), [enc.spawned.size()])
	# Online the host's game runs the enemies (they stay there); a friend's own ones leave (they see the host's copies).
	lab.set_value("Encounters", "enabled", null)
	for i in 30:
		await physics_frame
		if enc.active() > 0:
			break
	var back_on: int = enc.active()
	var net = root.get_node("Net")
	net.state = net.State.HOSTING   # (as if hosting; no real connection needed for this)
	await _frames(3)
	var host_keeps: bool = enc.active() > 0
	net.state = net.State.JOINED
	await _frames(3)
	var friend_none: bool = enc.spawned.is_empty() and get_nodes_in_group("critters").all(func(x): return x.is_queued_for_deletion() or x.puppet)
	net.state = net.State.OFFLINE
	_check("vertigo: online the host keeps its enemies, a friend's own leave (they see the host's)", back_on > 0 and host_keeps and friend_none, [back_on, host_keeps, enc.spawned.size()])
	lab.set_value("Encounters", "spawn_every", null)
	lab.set_value("Encounters", "max_active", null)
	# A trip: BONK's door, then the door back lands you at BONK's door in VERTIGO.
	var went: bool = await _door_enter("DoorBonk")
	var run_node = get_first_node_in_group("run")
	var in_bonk: bool = went and run_node.mode == 0 and run_node.trip
	await _frames(40)
	var back_door: Node = current_scene.find_child("DoorBack", true, false)
	var back_window: bool = back_door != null and back_door._pane.material_override is ShaderMaterial \
		and (back_door._pane.material_override as ShaderMaterial).get_shader_parameter("horizon_color") == load("res://resources/skies/hollow_city.tres").horizon_color
	var back_ok: bool = await _use_door(current_scene.find_child("DoorBack", true, false))
	await _frames(10)
	run_node = get_first_node_in_group("run")
	player = get_first_node_in_group("player")
	_check("vertigo: a door trip comes back to VERTIGO, out of the same door", in_bonk and back_ok and run_node.mode == 7 \
		and player.global_position.distance_to(current_scene.find_child("DoorBonk", true, false).exit_point()) < 1.0, [in_bonk, back_ok, run_node.mode, player.global_position])
	_check("vertigo: the door back is a window into VERTIGO's own sky (the Hollow City)", back_window)
	await _door_window_checks(lab)
	# Touching a door does nothing (doors take E). A gated door opens once the four tutorial bosses
	# are beaten (or the Lab knob): no door is gated now, so one is gated for the check.
	var bonk_door = current_scene.find_child("DoorBonk", true, false)
	bonk_door._armed = 0.0
	_put(player, bonk_door.global_position + Vector3.UP * 0.1)
	await _frames(5)
	var touch_stays: bool = get_first_node_in_group("run").mode == 7
	var pique_door = current_scene.find_child("DoorPique", true, false)
	pique_door.gated = true   # (no door is gated now; the gate itself still works if one ever is)
	Progress.beaten.clear()
	for b: String in ["BONK", "SPINDL", "MOLTO"]:
		Progress.beaten[b] = true
	var shut3: bool = pique_door.locked()
	Progress.beaten["GLOOP"] = true
	var open4: bool = not pique_door.locked()
	Progress.beaten.clear()
	lab.set_value("Lab", "doors_unlocked", true)
	var lab_open: bool = not pique_door.locked()
	lab.set_value("Lab", "doors_unlocked", null)
	var shut_again: bool = pique_door.locked()
	pique_door.gated = false
	_check("vertigo doors: touch does nothing; a gated door opens after BONK/SPINDL/MOLTO/GLOOP (not three), or by the Lab knob",
		touch_stays and shut3 and open4 and lab_open and shut_again and not pique_door.locked(), [touch_stays, shut3, open4, lab_open, shut_again])
	# Dying on a trip also takes you back, out of that door.
	await _door_enter("DoorBonk")
	player = get_first_node_in_group("player")
	var died_in_bonk: bool = get_first_node_in_group("run").mode == 0
	player.invulnerable = false
	player.take_hit(10000.0, Vector3.ZERO, "test")
	await _frames(int(get_first_node_in_group("run").back_after_death * 60.0) + 20)
	run_node = get_first_node_in_group("run")
	player = get_first_node_in_group("player")
	_check("vertigo doors: dying on a trip goes back to VERTIGO at that door", died_in_bonk and run_node.mode == 7 \
		and player.global_position.distance_to(current_scene.find_child("DoorBonk", true, false).exit_point()) < 1.5, [died_in_bonk, run_node.mode, player.global_position])
	player.invulnerable = true
	lab.set_value("Encounters", "enabled", null)
	Progress.clear_trip()
	lab.set_value("Lab", "play_mode", null)
	await _frames(8)


## VERTIGO's districts: the foundry's lava (burns, islands safe, never more
## than a few metres from a way out), the dig (floor 6 m down, out by ramp or updraft), the
## offices (every room reachable on foot, vents only by sliding, skylights to drop through),
## the alley (a clear line end to end), low cover, the water tower (blast jump yes, jump +
## grab no), every enemy spot sane, and the set pieces (placed, respawn, Lab switch, a calm
## spawn, turrets that shoot in range only).
## Squads: each one arrives whole (its kinds, round its spot, nobody falling), counts as all
## its members, one noticing you wakes them all, it's gone with its last member; the Lab switch.
func _squad_checks(lab, enc) -> void:
	var made := {}
	lab.set_value("Liquids", "hurts_enemies", false)   # (an enemy strolling over the foundry lava would burn and change the count)
	var n0: int = enc.active()
	for sq: String in enc.SQUADS:
		var def: Dictionary = enc.SQUADS[sq]
		var spots: Array = enc.points.filter(func(p): return p["slot"] == def["slot"] and p["pos"].distance_to(enc._player.global_position) < 60.0)   # (near: far idle ones are sent away)
		var at: Vector3 = spots[(sq.hash() & 0xffff) % spots.size()]["pos"]
		var s = enc._make_squad(sq, at)
		enc.spawned.append(s)
		made[sq] = [s, at]
	await _frames(90)
	var wrong := []
	var size_sum := 0
	for sq: String in made:
		var s = made[sq][0]
		var at: Vector3 = made[sq][1]
		var want: Array = enc.SQUADS[sq]["members"]
		size_sum += want.size()
		var kinds: Array = s.members.map(func(m): return m.get_script())
		var want_kinds: Array = want.map(func(k): return Foes.by_encounter_name(k).kind_script)
		kinds.sort_custom(func(a, b): return a.resource_path < b.resource_path)
		want_kinds.sort_custom(func(a, b): return a.resource_path < b.resource_path)
		var far: float = s.members.map(func(m): return m.global_position.distance_to(at)).max()   # (they move a little: chargers step, floaters drift)
		var low: float = s.members.map(func(m): return at.y - m.global_position.y).max()   # (dropped below the spot = fell off)
		if kinds != want_kinds or far > float(enc.SQUADS[sq]["spread"]) + 8.0 or low > 1.5:
			wrong.append([sq, at, kinds.size(), far, low])
	_check("squads: each arrives whole (its kinds, round its spot, nobody fell) and counts as all its members", wrong.is_empty()
		and enc.active() == n0 + size_sum and enc.size_of("escort") == 3 and enc.size_of("charger") == 1, [wrong, enc.active(), n0 + size_sum])
	lab.set_value("Liquids", "hurts_enemies", null)
	var esc = made["escort"][0]
	for m in esc.members:
		m.aggro = false
		m.forget_range = 999.0
	esc.members[0].aggro = true
	await _frames(2)
	var all_woke: bool = esc.members.all(func(m): return m.aggro)
	for m in esc.members:
		m.take_hit(100000.0, m.global_position + Vector3.UP * 0.5)
	for i in 400:
		await physics_frame
		if not is_instance_valid(esc):
			break
	_check("squads: one notices you, they all do; gone with its last member", all_woke and not is_instance_valid(esc), [all_woke, is_instance_valid(esc)])
	var plaza_ground: Dictionary = enc.points.filter(func(p): return p["slot"] == "ground" and p["district"] == "plaza")[0]
	var picked_on := {}
	for i in 300:
		picked_on[enc._pick(plaza_ground)] = true
	lab.set_value("Encounters", "squads", false)
	var picked_off := {}
	for i in 300:
		picked_off[enc._pick(plaza_ground)] = true
	lab.set_value("Encounters", "squads", null)
	var sent_on: bool = picked_on.keys().any(func(k): return enc.SQUADS.has(k))
	var sent_off: bool = picked_off.keys().any(func(k): return enc.SQUADS.has(k))
	_check("squads: the plaza sends some; Lab switch off = none (and described)", sent_on and not sent_off
		and lab.knob_doc("Encounters", "squads") != "", [picked_on.keys(), picked_off.keys()])
	for sq: String in made:
		if is_instance_valid(made[sq][0]):
			made[sq][0].queue_free()
	await _frames(2)


## Coins: the wallet (earn, spend, not enough), a kill pays its kind's coins (Lab knob), a
## friend's kill on the host pays nothing here, your kill on a friend's copy pays you; the
## HUD counter and the gold +N.
func _coin_checks(lab, enc) -> void:
	var w = root.get_node("Wallet")
	var fx = root.get_node("Fx")
	var net = root.get_node("Net")
	var start: int = w.coins
	var file_before: String = FileAccess.get_file_as_string(w.PATH) if FileAccess.file_exists(w.PATH) else "(none)"
	var seen := []
	var on_change := func(total: int, delta: int) -> void: seen.append([total, delta])
	w.changed.connect(on_change)
	w.earn(10)
	var broke: bool = not w.spend(start + 11)
	var paid: bool = w.spend(4)
	var wallet_ok: bool = w.coins == start + 6 and broke and paid and w.can_afford(start + 6) and not w.can_afford(start + 7) \
		and seen == [[start + 10, 10], [start + 6, -4]] and (FileAccess.get_file_as_string(w.PATH) if FileAccess.file_exists(w.PATH) else "(none)") == file_before
	_check("coins: the wallet earns, spends, refuses what you can't afford (nothing saved in test runs)", wallet_ok, [w.coins - start, broke, paid, seen])
	var kill := func(kind: String, pos: Vector3):
		var e = enc._make(kind, pos)
		enc.spawned.append(e)
		await physics_frame
		e.take_hit(100000.0, e.global_position + Vector3.UP * 0.5)
		await physics_frame
		return e
	var at := Vector3(14, 0, 14)
	var c0: int = w.coins
	var n0: int = fx._numbers.size()
	await kill.call("charger", at)
	var charger_paid: int = w.coins - c0
	var gold: bool = fx._numbers.slice(n0).any(func(n): return is_instance_valid(n["label"]) and n["label"].text == "+1")
	c0 = w.coins
	await kill.call("brute", at)
	var brute_paid: int = w.coins - c0
	lab.set_value("Chargers", "coins", 5)
	c0 = w.coins
	await kill.call("charger", at)
	var knob_paid: int = w.coins - c0
	lab.set_value("Chargers", "coins", null)
	# Online, host: a friend's hit killed it (their game pays them).
	c0 = w.coins
	var e = enc._make("charger", at)
	enc.spawned.append(e)
	await physics_frame
	net.friend_hitting = true
	e.take_hit(100000.0, e.global_position + Vector3.UP * 0.5)
	net.friend_hitting = false
	await physics_frame
	var friend_paid: int = w.coins - c0
	# Online, a friend's copy: your hit killed it, the host says it died: you're paid.
	var p = enc._make("charger", at)
	enc.spawned.append(p)
	await physics_frame
	p.puppet = true
	c0 = w.coins
	p.take_hit(100000.0, p.global_position + Vector3.UP * 0.5)   # (yours: it shows, the host does the real damage)
	p.net_apply(true, 0.0, 0.0)
	var puppet_paid: int = w.coins - c0
	p.queue_free()
	_check("coins: a kill pays its kind (charger 1, brute 4, Lab knob 5) with a gold +N; a friend's kill on the host pays you nothing; your kill on a friend's copy pays you",
		charger_paid == 1 and brute_paid == 4 and knob_paid == 5 and gold and friend_paid == 0 and puppet_paid == 1,
		[charger_paid, brute_paid, knob_paid, gold, friend_paid, puppet_paid])
	var hud = get_first_node_in_group("hud")
	await physics_frame
	var shown: bool = hud.coins_label.visible
	hud.coin_counter = false
	var hidden: bool = not hud.coins_label.visible
	hud.coin_counter = true
	_check("coins: the HUD shows them in gold under the kill counter, from the first coin (Lab switch hides it)",
		shown and hidden and hud.coins_label.visible and hud.coins_label.text == "coins: %d" % w.coins and hud.coins_label.position.y >= hud.kills_label.position.y
		and hud.get("coin_counter") == true, [hud.coins_label.visible, hud.coins_label.text, w.coins])
	w.changed.disconnect(on_change)
	w.coins = start
	await _hud_panel_checks()


## VERTIGO's haze: on its own copy of the environment (the shared one stays clear, so other
## levels have none), thicker low down, driven live by the Lab's Fog knobs.
func _vertigo_fog_checks() -> void:
	var look = root.get_node("Look")
	var lab = root.get_node("Lab")
	var env: Environment = look.fog_env()
	var we: WorldEnvironment = root.find_children("*", "WorldEnvironment", true, false)[0]
	var shared: Environment = load("res://assets/environment/arena_env.tres")
	_check("vertigo fog: on, on VERTIGO's own environment, the sky left clear; the shared one stays clear",
		env != null and we.environment == env and env.fog_enabled and is_equal_approx(env.fog_density, look.fog_density) \
		and is_equal_approx(env.fog_height_density, look.fog_low) and env.fog_sky_affect == 0.0 and env != shared and not shared.fog_enabled,
		[env, shared.fog_enabled])
	lab.set_value("Look", "fog_density", 0.012)
	var thick: float = env.fog_density
	lab.set_value("Look", "fog", false)
	var off: bool = not env.fog_enabled
	lab.set_value("Look", "fog_density", null)
	lab.set_value("Look", "fog", null)
	_check("vertigo fog: Lab knobs change it live; switch off clears it, back on returns (described)",
		is_equal_approx(thick, 0.012) and off and env.fog_enabled and is_equal_approx(env.fog_density, look.fog_density) \
		and lab.knob_doc("Look", "fog") != "" and lab.knob_doc("Look", "fog_low") != "", [thick, off])


func _vertigo_district_checks(lvl, enc) -> void:
	var player = get_first_node_in_group("player")
	var lab = root.get_node("Lab")
	var map: RID = lvl.nav_region.get_navigation_map()
	var space := root.get_world_3d().direct_space_state
	var ray := func(a: Vector3, b: Vector3) -> Dictionary:
		var q := PhysicsRayQueryParameters3D.create(a, b)
		q.collision_mask = 1
		return space.intersect_ray(q)
	var path_to := func(a: Vector3, b: Vector3) -> bool:   # walkable all the way (the path ends where you asked)
		var p: PackedVector3Array = NavigationServer3D.map_get_path(map, a, b, true)
		return p.size() > 1 and p[-1].distance_to(b) < 1.0 and p[0].distance_to(a) < 1.0

	# Foundry: the lava field check, then "never stranded": every spot in the lava is
	# within 8 m of a way out (a ledge you can jump + grab, 0.4-3.2 m up; the street; an
	# updraft; the sewer hole).
	await _lava_field_checks("vertigo foundry", lvl, Vector3(52, 0.05, 41), Vector3(30, 1.6, 85))
	var outs: Array[Vector3] = []
	for part in lvl.parts:
		var top: float = part["xf"].origin.y + part["size"].y * 0.5
		if top >= 0.4 and top <= 3.2 and part["xf"].basis.is_equal_approx(Basis()):
			var c: Vector3 = part["xf"].origin
			var s: Vector3 = part["size"]
			for fx in [-0.5, 0.0, 0.5]:
				for fz in [-0.5, 0.0, 0.5]:
					outs.append(Vector3(c.x + s.x * fx, 0, c.z + s.z * fz))
	for u in lvl.updrafts:
		outs.append(Vector3(u.global_position.x, 0, u.global_position.z))
	var worst := 0.0
	var worst_at := Vector3.ZERO
	var x := 25.0
	while x < 90.0:
		var z := 25.0
		while z < 88.0:
			var p := Vector3(x, 0, z)
			if lvl.in_lava(p):
				var d := minf(minf(p.x, p.z) - 24.0, 99.0)   # to the street at the foundry's edge
				for o: Vector3 in outs:
					d = minf(d, Vector2(o.x - p.x, o.z - p.z).length())
				if d > worst:
					worst = d
					worst_at = p
			z += 3.0
		x += 3.0
	_check("vertigo foundry: never stranded (every lava spot within 8 m of a ledge, the street or an updraft)", worst <= 8.0, [worst, worst_at])

	# PIQUE's crane stands in the lava: from the island by its mast a hop lands on its first
	# step; from the top step, jump then push forward and you're on the cab at the door.
	var hop := func(from: Vector3, yaw: float, forward_after: int) -> Vector3:
		_put(player, from + Vector3.UP * 0.1)
		player.rotation.y = yaw
		await _frames(6)
		if forward_after == 0:
			Input.action_press("move_forward")
			await _frames(2)
		Input.action_press("jump")
		await _frames(3)
		Input.action_release("jump")
		await _frames(maxi(forward_after - 3, 0))
		Input.action_press("move_forward")
		var left := false
		for f in 100:
			await physics_frame
			if not player.is_on_floor():
				left = true
			elif left:
				break
		Input.action_release("move_forward")
		await _frames(6)
		return player.global_position
	var step1: Vector3 = await hop.call(Vector3(63, 2.0, 59.5), atan2(-0.65, -0.76), 0)
	var cab: Vector3 = await hop.call(Vector3(67.5, 27.0, 63), atan2(1.0, 0.0), 10)
	_check("vertigo foundry: PIQUE's crane: the island by its mast hops onto the first step; the top step gets you onto the cab",
		absf(step1.y - 3.0) < 0.2 and absf(cab.y - 30.0) < 0.2 and absf(cab.x - 63.0) <= 4.0 and absf(cab.z - 63.0) <= 4.0, [step1, cab])

	# The dig: floor 6 m down; a walker gets out up the ramp, you get out on the updraft.
	var floor_hit: Dictionary = ray.call(Vector3(45, -2, 0), Vector3(45, -9, 0))
	var walk_out: bool = path_to.call(Vector3(31, -6, -10), Vector3(31, 0, -18.5))
	_put(player, Vector3(40, -5.9, 0))
	var top_y := -6.0
	for i in 120:
		await physics_frame
		top_y = maxf(top_y, player.global_position.y)
	_check("vertigo dig: floor 6 m down, walkers climb out by the ramp, the updraft carries you out", not floor_hit.is_empty() \
		and absf(floor_hit["position"].y + 6.0) < 0.05 and walk_out and top_y > 4.0, [floor_hit.get("position"), walk_out, top_y])

	# Offices: every room on foot from the plaza; a vent lets a slide through, not a walk;
	# a skylight lets you drop in, the roof round it holds you.
	var rooms_ok := true
	for c: Vector2 in VG_OFFICE_ROOMS:
		rooms_ok = rooms_ok and path_to.call(Vector3(-19, 0, 0), Vector3(c.x + 2.5, 0, c.y))
	var vent_low: bool = ray.call(Vector3(-72, 0.5, 6.5), Vector3(-68, 0.5, 6.5)).is_empty()
	var vent_high: bool = not ray.call(Vector3(-72, 1.5, 6.5), Vector3(-68, 1.5, 6.5)).is_empty()
	player.rotation.y = -PI * 0.5   # facing +x, at the A | B vent from the A side
	player.head.rotation.x = 0.0
	_put(player, Vector3(-73.5, 0.05, 6.5))
	Input.action_press("move_forward")
	for i in 50:
		await physics_frame
	var walked: float = player.global_position.x
	Input.action_press("slide")
	for i in 60:
		await physics_frame
		if player.global_position.x > -68.0:
			break
	var slid: float = player.global_position.x
	Input.action_release("slide")
	Input.action_release("move_forward")
	await _frames(10)
	var sky: Vector2 = VG_OFFICE_ROOMS[0]
	_put(player, Vector3(sky.x, VG_OFFICE_H + 2.0, sky.y))
	await _frames(50)
	var dropped: float = player.global_position.y
	_put(player, Vector3(sky.x + 4.0, VG_OFFICE_H + 1.0, sky.y))
	await _frames(40)
	var held: float = player.global_position.y
	_check("vertigo offices: every room reachable on foot; a vent: walk no, slide yes; drop through a skylight, the roof holds",
		rooms_ok and vent_low and vent_high and walked < -70.6 and slid > -68.0 and dropped < 0.5 and absf(held - VG_OFFICE_H - 0.5) < 0.2,
		[rooms_ok, vent_low, vent_high, walked, slid, dropped, held])

	# Alley: nothing on the middle line, end to end (a straight rail shot), and walkable.
	var clear: bool = ray.call(Vector3(-76, 1.0, VG_ALLEY_Z), Vector3(72, 1.0, VG_ALLEY_Z)).is_empty()
	_check("vertigo alley: 148 m straight with nothing in the way, walkable end to end, a perch and a balcony at the ends", clear \
		and path_to.call(Vector3(-70, 0, VG_ALLEY_Z), Vector3(70, 0, VG_ALLEY_Z)) and lvl.inside_solid(Vector3(-86.5, 8.5, VG_ALLEY_Z)) \
		and lvl.inside_solid(Vector3(86.5, 4.5, VG_ALLEY_Z)), [clear])

	# Low cover: 1.2 m blocks (crouch behind, hop over), ground on both sides.
	var covers: Array = lvl.parts.filter(func(p): return is_equal_approx(p["size"].y, 1.2) and absf(p["xf"].origin.y - 0.6) < 0.01)
	var cover_ok: bool = covers.size() >= 10
	for cv in covers:
		var o: Vector3 = cv["xf"].origin
		var s: Vector3 = cv["size"]
		var side := Vector3(0, 0, s.z * 0.5 + 1.0) if s.x > s.z else Vector3(s.x * 0.5 + 1.0, 0, 0)
		for sgn: float in [-1.0, 1.0]:
			var at: Vector3 = o + side * sgn
			cover_ok = cover_ok and not ray.call(at + Vector3.UP * 2.0, at + Vector3.DOWN * 1.0).is_empty() \
				and ray.call(at + Vector3.UP * 2.0, at + Vector3.DOWN * 1.0)["position"].y > -0.05
	_check("vertigo: low cover (1.2 m) round the plaza and streets, ground on both sides", cover_ok, covers.size())

	# Water tower: from the crate beside it, jump + double jump + grab can't reach its top;
	# with a blast jump in between (shotgun, looking down) you climb onto it.
	var gun = player.gun
	var tw: Vector3 = VG_TOWER
	var reach_top := func(blast: bool) -> float:
		_put(player, Vector3(tw.x + 6.0, 1.25, tw.z))
		player.rotation.y = PI * 0.5   # facing -x, the tower
		player.head.rotation.x = 0.0
		await _frames(15)
		gun.blast_jumps_left = gun.stats.blast_jumps_in_air
		Input.action_press("move_forward")
		Input.action_press("jump")
		for i in 3:   # held a moment: the player reads it in its own physics step
			await physics_frame
		Input.action_release("jump")
		# 0 taking off, 1 rising, 2 blasted (waiting to rise), 3 rising again, 4 double-jumped
		var stage := 0
		for i in 180:
			await physics_frame
			var vy: float = player.velocity.y
			match stage:
				0:
					if vy > 2.0:
						stage = 1
				1:
					if vy < 0.5:   # the top of the jump: blast, or straight to the double jump
						if blast:
							player.head.rotation.x = -1.45
							await physics_frame   # the camera rig copies the head's pitch once a frame; the gun aims with the camera
							gun.ammo = gun.stats.magazine_size
							gun._cooldown = 0.0
							gun.try_fire()
							player.head.rotation.x = 0.0
							stage = 2
						else:
							Input.action_press("jump")   # double jump, held (reaching for the ledge)
							stage = 4
				2:
					if vy > 2.0:
						stage = 3
				3:
					if vy < 0.5:
						Input.action_press("jump")
						stage = 4
				4:
					if player.is_on_floor():
						break
		Input.action_release("jump")
		Input.action_release("move_forward")
		await _frames(30)
		return player.global_position.y
	gun.player.arsenal.switch_to(1)
	await _frames(40)
	var no_blast: float = await reach_top.call(false)
	var with_blast: float = await reach_top.call(true)
	gun.player.arsenal.switch_to(0)
	_check("vertigo water tower: jump + double jump + grab falls short, a blast jump gets you on top", no_blast < VG_TOWER_TOP - 1.0 \
		and absf(with_blast - VG_TOWER_TOP) < 0.3, [no_blast, with_blast, VG_TOWER_TOP])

	# Every enemy spot: not inside anything, standing on something (ground and roof), not in
	# lava, in a district with a mix.
	var bad := []
	for sp: Dictionary in lvl.spawn_points:
		var p: Vector3 = sp["pos"]
		var under: Dictionary = ray.call(p + Vector3.UP * 0.5, p + Vector3.DOWN * 0.7)
		if lvl.inside_solid(p + Vector3.UP * 1.0, 0.3) or not enc.POOLS.has(sp["district"]) \
				or (sp["slot"] != "air" and (under.is_empty() or (sp["slot"] == "ground" and lvl.in_lava(p)))):
			bad.append(sp)
	_check("vertigo: every enemy spot clear, standing on something, out of the lava, in a district with a mix", bad.is_empty() \
		and lvl.spawn_points.any(func(s): return s["district"] == "pit") and lvl.spawn_points.any(func(s): return s["district"] == "alley")
		and lvl.spawn_points.any(func(s): return s["district"] == "offices"), [bad.size(), bad.slice(0, 3)])

	# Set pieces: all placed, kinds where they belong, away from the spawn's calm; they come
	# back after dying; the Lab switch takes them away and puts them back.
	lab.set_value("Encounters", "max_active", 0)   # nobody wanders in: only the set pieces
	lab.set_value("Encounters", "enabled", null)
	await _frames(5)
	var placed: bool = enc.fixed_out.size() == enc.fixed.size() and enc.fixed.size() >= 25
	var turrets: Array = enc.fixed_out.filter(func(e): return e.is_in_group("turrets"))
	var cons = current_scene.find_child("Consultant", true, false)
	var spawn_at: Vector3 = lvl.spawn
	var calm := true
	for f: Dictionary in enc.fixed:
		var d: float = minf(f["pos"].distance_to(cons.global_position), f["pos"].distance_to(spawn_at))
		calm = calm and d > cons.quiet_radius and (f["kind"] != "turret" or d > f["range"] + 10.0)
	var line: Array = enc.fixed_out.filter(func(e): return e.is_in_group("rushers") and absf(e.global_position.z - VG_ALLEY_Z) < 1.0 and e.global_position.x > 60.0)
	_check("vertigo set pieces: all placed (chargers lined up in the alley, 3 turrets), none near the spawn or the Consultant",
		placed and turrets.size() == 3 and line.size() == 4 and calm, [enc.fixed_out.size(), enc.fixed.size(), turrets.size(), line.size(), calm])
	# Door exits are calm: no set piece both sees a door's exit and has it in range (you often
	# come out with low health).
	var sp_space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var watched := []
	for e in enc.fixed_out:
		var r = e.max_range if e.is_in_group("turrets") else e.get("aggro_range")
		if r == null:   # not a hunter (it can't notice you from afar)
			continue
		var reach: float = r
		for d in get_nodes_in_group("portals"):
			var ex: Vector3 = d.exit_point() + Vector3.UP * 1.5
			var from: Vector3 = e.global_position + Vector3.UP * 1.0
			if from.distance_to(ex) < reach:
				var hit: Dictionary = sp_space.intersect_ray(PhysicsRayQueryParameters3D.create(from, ex, 1))
				if hit.is_empty():
					watched.append([e.name, d.title, roundf(from.distance_to(ex))])
	_check("vertigo set pieces: none sees a door's exit within its range", watched.is_empty(), watched)
	# At the spawn for a while, set pieces out: nothing reaches you.
	player.invulnerable = false
	player.health = player.max_health
	_put(player, spawn_at)
	await _frames(240)
	var spawn_calm: bool = player.health == player.max_health
	player.invulnerable = true
	# The odd spots (a sniper on the water tower, a brute on a sky platform...): after 4 s they're
	# still up there (nobody fell off; the floater drifts a little in its tower, the hunter pack
	# prowls its sewer tunnel).
	var odd_at: Array = lvl.get_node("SetPieces/Odd").get_children().map(func(n): return n.global_position)   # (the scene's Odd group)
	var odd: Array = enc.fixed.filter(func(f): return odd_at.any(func(p): return p.distance_to(f["pos"]) < 0.01))
	var strays := []
	for f: Dictionary in odd:
		var near := 999.0
		for e in enc.fixed_out:
			for m in (e.alive() if e.has_method("alive") else [e]):
				near = minf(near, m.global_position.distance_to(f["pos"]))
		if near > {"floater": 6.0, "hunters": 8.0}.get(f["kind"], 3.0):   # (the floater drifts; a hunter pack prowls its tunnel)
			strays.append([f["kind"], f["pos"], roundf(near)])
	_check("vertigo odd spots: ten set pieces in strange places, all still standing where they were put", odd.size() == 10 and strays.is_empty(),
		[odd.size(), strays])
	# A turret in range shoots (its shots can be parried), out of range it doesn't.
	var tur = turrets.filter(func(t): return t.global_position.is_equal_approx(Vector3(86, 1.5, 30)))[0]
	tur.fire_interval = 0.3
	tur.windup = 0.1
	var count_shots := func() -> int:   # its shots seen over a second (each is gone once it lands)
		var seen := {}
		tur._timer = 0.2
		for i in 60:
			await physics_frame
			for s in get_nodes_in_group("projectiles"):
				if s.get("source") == tur and s.has_method("parry"):
					seen[s] = true
		return seen.size()
	_clear("projectiles")
	_put(player, Vector3(86, 0.05, 18))
	var near_shots: int = await count_shots.call()
	_clear("projectiles")
	_put(player, Vector3(86, 0.05, -16.5))
	var far_shots: int = await count_shots.call()
	_check("vertigo turrets: in range they shoot (parryable), out of range they don't", near_shots > 0 and far_shots == 0,
		[near_shots, far_shots])
	# Respawn: a set-piece charger comes back at its spot.
	lab.set_value("Chargers", "respawn_time", 0.5)
	var ch = line[0]
	var home: Vector3 = ch.home
	ch.take_hit(10000.0, ch.global_position + Vector3.UP * 0.5)
	var died: bool = ch.health.is_dead
	for i in 300:
		await physics_frame
		if is_instance_valid(ch) and not ch.health.is_dead:
			break
	var back: bool = is_instance_valid(ch) and not ch.health.is_dead and ch.global_position.distance_to(home) < 2.0
	lab.set_value("Chargers", "respawn_time", null)
	lab.set_value("Encounters", "set_pieces", false)
	await _frames(3)
	var gone: bool = enc.fixed_out.is_empty() and get_nodes_in_group("turrets").is_empty()
	lab.set_value("Encounters", "set_pieces", null)
	await _frames(3)
	var again: bool = enc.fixed_out.size() == enc.fixed.size()
	_check("vertigo set pieces: the spawn stays calm; a killed one comes back at its spot; Lab switch off / on (and described)",
		spawn_calm and died and back and gone and again and lab.knob_doc("Encounters", "set_pieces") != "",
		[spawn_calm, player.health, died, back, gone, again])
	lab.set_value("Encounters", "enabled", false)
	lab.set_value("Encounters", "max_active", null)
	await _frames(3)


# Boss arenas: each boss mode builds its own arena (classic box gone, no practice props),
# the boss and player stand on its floor, and it has tall hook points. Off = the classic box again.
func _arena_checks() -> void:
	var lab = root.get_node("Lab")
	lab.set_value("Lab", "boss_arenas", null)
	var want := {2: "Ring", 3: "Caldera", 4: "Yard", 5: "Courtyard", 9: "Roost", 10: "Shoals", 11: "Stacks"}
	var bad := []
	for m: int in want:
		lab.set_value("Lab", "play_mode", m)
		await _frames(8)
		var main = current_scene
		var run_node = get_first_node_in_group("run")
		var level = main.get_node_or_null(want[m])
		var player = get_first_node_in_group("player")
		player.invulnerable = true
		await _frames(40)   # settled: everyone on the floor
		var boss = get_first_node_in_group("boss")
		var tall: int = level.hook_points.filter(func(h: Vector3) -> bool: return h.y >= 10.0).size() if level != null else 0
		var ok: bool = level != null and run_node.arena == want[m] and main.get_node_or_null("Arena") == null \
			and get_nodes_in_group("targets").is_empty() and boss != null and (absf(boss.global_position.y) < 0.6 or m == 10) \
			and player.is_on_floor() and player.global_position.y < 0.3 and tall >= (1 if m == 10 else 2)   # (THE SHOALS: its high hooks are the spire band and ARGOSY's own rings)
		if not ok:
			bad.append([m, run_node.arena, boss.global_position if boss else null, player.global_position, tall])
	_check("arenas: every boss gets its own (boss + player on its floor (ARGOSY flies), tall hook points)", bad.is_empty(), bad)
	lab.set_value("Lab", "boss_arenas", false)   # restarts into the classic box
	await _frames(8)
	_check("arenas: switch off = classic box", current_scene.get_node_or_null("Arena") != null and get_first_node_in_group("run").arena == "Classic")
	lab.set_value("Lab", "boss_arenas", null)
	lab.set_value("Lab", "play_mode", null)
	await _frames(8)


## The worlds' skies (Skies): VERTIGO gets the Hollow City's sky and light, the moon where the
## light comes from, a hand light on your weapon only; events come and go; the Lab and the
## setting change it live; online the host's seed and events win; leaving puts the plain
## environment and the sun back; the port gets the Night Port.
func _sky_checks() -> void:
	var lab = root.get_node("Lab")
	var skies = root.get_node("Skies")
	var settings = root.get_node("Settings")
	var shared: Environment = load("res://assets/environment/arena_env.tres")
	var main_scene: Node = load("res://scenes/main.tscn").instantiate()   # (the plain sun, before any world moves it)
	var sun_plain: DirectionalLight3D = main_scene.get_node("Sun")
	var sun0 := [sun_plain.light_energy, sun_plain.light_color, sun_plain.transform.basis]
	main_scene.free()
	# Every place has its world; places of one world share it.
	var M = load("res://scripts/game/modes.gd")
	var world := {}
	for m in M.LIST:
		world[m.key] = m.sky.resource_path.get_file().get_basename() if m.sky != null else ""
	_check("sky: every place has its world (VERTIGO the Hollow City; MOLTO and MURMUR the Furnace; ARGOSY the Drift; PIQUE the Wrong Place; SHRIKE the Night Port; the tutorial bosses, practice, the kit test fights and the weapon range the Proving Sky)",
		world == {"bonk": "proving_sky", "spindl": "proving_sky", "molto": "furnace", "gloop": "proving_sky", "pique": "wrong_place", "dromo": "proving_sky",
		"murmur": "furnace", "argosy": "drift", "shrike": "night_port", "dummy": "proving_sky", "gunner": "proving_sky", "range": "proving_sky", "vertigo": "hollow_city", "arena": "proving_sky"}, world)
	# The classic box (practice) gets its world too; taking the place away puts the plain sky and sun back.
	lab.set_value("Lab", "play_mode", 1)
	await _frames(8)
	var we: WorldEnvironment = root.find_children("*", "WorldEnvironment", true, false)[0]
	var sun: DirectionalLight3D = root.find_child("Sun", true, false)
	var box_world: String = skies.look.title if skies.look != null else ""
	var box_env: bool = we.environment != shared and we.environment.sky.sky_material is ShaderMaterial
	var box: Node = current_scene.get_node("Arena")
	current_scene.remove_child(box)
	var plain_back: bool = skies.look == null and we.environment == shared and is_equal_approx(sun.light_energy, sun0[0]) \
		and sun.light_color.is_equal_approx(sun0[1]) and sun.global_basis.is_equal_approx(sun0[2]) and _gone(root.get_viewport().get_camera_3d().get_node_or_null("HandLight"))
	current_scene.add_child(box)
	_check("sky: the practice box gets the Proving Sky; when a place goes, the plain environment, the sun and no hand light are back",
		box_world == "The Proving Sky" and box_env and plain_back, [box_world, box_env, plain_back, sun.light_energy, sun.light_color, sun0[1]])
	lab.set_value("Lab", "play_mode", 7)
	await _frames(12)
	we = root.find_children("*", "WorldEnvironment", true, false)[0]   # (a new mode: a new main scene)
	sun = root.find_child("Sun", true, false)
	var env: Environment = we.environment
	skies._tick(skies.fade_time + 0.1)   # (past the fade from wherever we were before)
	var hc = load("res://resources/skies/hollow_city.tres")
	var mat = env.sky.sky_material if env.sky != null else null
	var to_moon: Vector3 = sun.global_basis.z
	var up_deg := rad_to_deg(asin(clampf(to_moon.y, -1.0, 1.0)))
	_check("sky: VERTIGO gets the Hollow City's sky on its own environment; the sky doesn't light the world (fixed ambient), the moonlight is the look's, the moon high enough",
		skies.look == hc and env != shared and mat is ShaderMaterial and mat.shader.resource_path.ends_with("sky.gdshader") \
		and env.ambient_light_source == Environment.AMBIENT_SOURCE_COLOR and env.reflected_light_source == Environment.REFLECTION_SOURCE_DISABLED \
		and env.ambient_light_energy > 0.2 and sun.light_color.is_equal_approx(hc.moon_light_color) and up_deg > hc.moon_low - 0.5 and up_deg < hc.moon_high + 0.5 \
		and env.fog_light_color.is_equal_approx(hc.haze_color) and shared.sky.sky_material is ProceduralSkyMaterial,
		[skies.look, mat, env.ambient_light_source, up_deg, env.fog_light_color])
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	var hand: OmniLight3D = cam.get_node_or_null("HandLight")
	var gun_layers: Array = get_first_node_in_group("player").gun.view.find_children("*", "GeometryInstance3D", true, false).map(func(g) -> int: return g.layers)
	var friend = load("res://scripts/weapons/weapons.gd").def(0).make_friend_model()
	var friend_layers: Array = friend.find_children("*", "GeometryInstance3D", true, false).map(func(g) -> int: return g.layers)
	friend.free()
	var vl: int = load("res://scripts/weapons/models/weapon_model.gd").VIEW_LAYER
	_check("sky: the hand light sits on the camera and lights your own weapon only (it's on the view layer; a friend's model isn't)",
		hand != null and hand.light_cull_mask == vl and hand.light_energy > 0.0 and not gun_layers.is_empty() \
		and gun_layers.any(func(l: int) -> bool: return l & vl) and friend_layers.all(func(l: int) -> bool: return not (l & vl)),
		[hand, gun_layers.slice(0, 3), friend_layers.slice(0, 3)])
	# An event: fades in, changes the sky (the blood moon reddens it, its veins beat), then goes.
	var moon0: Color = mat.get_shader_parameter("moon_color")
	skies.start_event("blood_moon")
	skies._tick(10.0)
	var red: Color = mat.get_shader_parameter("moon_color")
	var beats := 0.0
	for i in 30:
		skies._age += 0.05
		skies._tick(0.0)
		beats = maxf(beats, float(mat.get_shader_parameter("pulse")))
	var during: String = skies.event
	skies._tick(200.0)
	skies._tick(0.0)
	_check("sky: the blood moon comes (the moon reddens, the veins beat), then goes by itself",
		during == "blood_moon" and red.g < moon0.g - 0.1 and beats > 0.3 and skies.event == "" \
		and (mat.get_shader_parameter("moon_color") as Color).is_equal_approx(moon0) and skies.event_count >= 1,
		[during, moon0, red, beats, skies.event])
	# Lightning flashes the sky and lights the world for a moment.
	var calm := env.ambient_light_energy   # (before: right after, the last strike may still be fading)
	skies.start_event("lightning")
	var flashed := 0.0
	var lit := 0.0
	for i in 120:
		skies._tick(1.0 / 30.0)
		flashed = maxf(flashed, float(mat.get_shader_parameter("flash")))
		lit = maxf(lit, env.ambient_light_energy)
	skies._moods.clear()
	skies._tick(0.0)
	_check("sky: lightning flashes the veins and lights the city for a moment", flashed > 0.5 and lit > calm * 1.3, [flashed, lit, calm])
	# The Lab and the setting.
	lab.set_value("Sky", "detail", 0)
	skies._tick(0.0)
	var plain_veins: float = mat.get_shader_parameter("veins")
	var plain_moon: float = mat.get_shader_parameter("moon")
	lab.set_value("Sky", "detail", null)
	skies._tick(0.0)
	var full_veins: float = mat.get_shader_parameter("veins")
	lab.set_value("Sky", "enabled", false)
	var off_ok: bool = env.sky == shared.sky and env.ambient_light_source == shared.ambient_light_source and hand.light_energy == 0.0
	lab.set_value("Sky", "enabled", null)
	skies._tick(0.0)
	settings.set_value("sky_detail", 1)
	var set_detail: int = skies.detail
	settings.reset()
	_check("sky: Lab knobs work live (detail plain: no veins, the moon stays; off: the old plain sky back, then on again); the setting picks the detail; every knob described",
		plain_veins == 0.0 and plain_moon > 0.0 and full_veins > 0.0 and off_ok and env.sky.sky_material == mat and set_detail == 1 \
		and lab._sections.has("Sky") and ["enabled", "detail", "tide", "events", "hand_light", "world_light"].all(func(k: String) -> bool: return lab.knob_doc("Sky", k) != ""),
		[plain_veins, plain_moon, full_veins, off_ok, set_detail])
	# Online: a joiner takes the host's seed (the moon moves there) and its event.
	var basis0: Basis = sun.global_basis
	skies.apply_sync([12345, "aurora_storm", 99])
	_check("sky: online, the host's sky decides: its seed (the moon moves) and its event",
		skies.visit_seed == 12345 and skies.event == "aurora_storm" and not sun.global_basis.is_equal_approx(basis0) \
		and skies.sync_state() == [12345, "aurora_storm", skies.event_count], [skies.visit_seed, skies.event])
	skies._moods.clear()
	skies._host_sync = []
	skies._tick(0.0)
	# Leaving puts it all back; the port has its own world.
	lab.set_value("Lab", "play_mode", 11)
	await _frames(8)
	we = root.find_children("*", "WorldEnvironment", true, false)[0]
	sun = root.find_child("Sun", true, false)
	var mid_fade: float = sun.light_energy   # (VERTIGO's sky turns into the port's over fade_time)
	skies._tick(skies.fade_time + 0.1)
	var np = load("res://resources/skies/night_port.tres")
	var port_env: Environment = we.environment
	_check("sky: the port gets the Night Port, fading in from VERTIGO's (then its dim cold moonlight, its blue ambient, its haze)",
		mid_fade > np.moon_light_energy + 0.05 and skies.look == np and port_env != shared and is_equal_approx(sun.light_energy, np.moon_light_energy) \
		and port_env.ambient_light_color.is_equal_approx(np.ambient_color) and port_env.fog_enabled, [skies.look, mid_fade, sun.light_energy])
	# A built arena gets its world from its mode: PIQUE's courtyard, the Wrong Place.
	lab.set_value("Lab", "play_mode", 5)
	await _frames(8)
	_check("sky: a boss arena gets its world from its mode (PIQUE: the Wrong Place, turning slowly)",
		skies.look != null and skies.look.title == "The Wrong Place" and skies.look.turn != 0.0 and current_scene.get_node_or_null("Courtyard") != null,
		[skies.look])
	var fought: Node = get_first_node_in_group("boss")
	await _fight_sky_checks(skies)
	lab.set_value("Lab", "play_mode", null)
	await _frames(4)
	_check("sky: leaving the fight lets its moods go (the next place starts clean, following its own boss)",
		not skies.has_mood("fight_cleared") and not skies.has_mood("fight_phase") and skies.fight.boss != fought and skies.fight.phase == 1 and not skies.fight.cleared,
		[skies._moods.map(func(m: Dictionary) -> String: return m["name"])])


## The sky follows the fight (in PIQUE's courtyard): phases, warnings, the kill, cleared, low health.
func _fight_sky_checks(skies: Node) -> void:
	var mat: ShaderMaterial = skies._mat
	var boss: Node = get_first_node_in_group("boss")
	var fight: Node = skies.fight
	await _frames(2)
	_check("sky fight: it follows the place's boss", boss != null and fight.boss == boss and fight.phase == 1 and not fight.cleared, [boss, fight.boss])
	if boss == null:
		return
	var glow0: float = mat.get_shader_parameter("horizon_glow")
	var top0: Color = mat.get_shader_parameter("top_color")
	boss.phase_changed.emit(2)
	skies._tick(2.0)
	var glow2: float = mat.get_shader_parameter("horizon_glow")
	var top2: Color = mat.get_shader_parameter("top_color")
	_check("sky fight: a new phase darkens the top and burns the horizon brighter, and stays",
		fight.phase == 2 and glow2 > glow0 * 1.3 and top2.v < top0.v * 0.8 and skies.has_mood("fight_phase"), [glow0, glow2, top0, top2])
	boss.phase_changed.emit(2)
	_check("sky fight: the same phase again changes nothing", fight.phase == 2)
	# A warning: the horizon floods the boss's colour, then drops.
	skies.flare(Color(1.0, 0.18, 0.04), 1.0)
	skies._tick(1.0)
	var flared: Color = mat.get_shader_parameter("horizon_color")
	skies._tick(3.0)
	_check("sky fight: a boss's warning floods the horizon its colour, then lets go",
		flared.is_equal_approx(Color(1.0, 0.18, 0.04)) and not skies.has_mood("flare"), [flared])
	skies.flares = false
	skies.flare(Color.RED, 1.0)
	var off_ok: bool = not skies.has_mood("flare")
	skies.flares = true
	skies.fight_sky = false
	skies.flare(Color.RED, 1.0)
	boss.phase_changed.emit(3)
	_check("sky fight: Lab 'flares' or 'fight_sky' off: no warnings, no phase change", off_ok and not skies.has_mood("flare") and fight.phase == 2)
	skies.fight_sky = true
	root.get_node("Net")._show_fx("sky", ["flare", Color(0.2, 0.9, 0.6), 1.0, 1.0, false])
	_check("sky fight: online, a friend's game shows the host's warning", skies.has_mood("flare"))
	skies._tick(4.0)
	# Lightning: the build, then one flash as it lands.
	skies.flare(Color(0.45, 0.6, 1.0), 0.5, 0.8, true)
	skies._tick(0.3)
	var before: float = skies._flash
	skies._tick(0.25)
	_check("sky fight: a lightning warning flashes the sky when it lands, not before", before == 0.0 and skies._flash > 0.5, [before, skies._flash])
	skies._tick(3.0)
	# The kill: the veins stop dead, then one pulse, then calm until you leave.
	boss.defeated.emit()
	skies._tick(0.1)
	var frozen: bool = skies.has_mood("fight_freeze") and fight.cleared and not skies.has_mood("fight_cleared")
	fight._process(skies.kill_freeze + 0.05)
	skies._tick(0.2)
	var pulse: float = mat.get_shader_parameter("pulse")
	skies._tick(8.0)
	var glow_c: float = mat.get_shader_parameter("horizon_glow")
	_check("sky fight: the kill holds the sky still, then lets go in a pulse, then stays calm (calmer than the fight)",
		frozen and pulse > 1.0 and skies.has_mood("fight_cleared") and not skies.has_mood("fight_phase") and not skies.has_mood("fight_exhale") and glow_c < glow2,
		[frozen, pulse, glow_c, glow2])
	boss.phase_changed.emit(3)
	_check("sky fight: once cleared, nothing more changes it", fight.phase == 2)
	# Low on health: the colour drains (yours only); full: none.
	var p: Node = get_first_node_in_group("player")
	var hp: float = p.health
	p.health = p.max_health * 0.05
	var low: float = fight.drain()
	skies._tick(0.05)
	var drained: float = mat.get_shader_parameter("drain")
	p.health = p.max_health * 0.9
	var high: float = fight.drain()
	p.health = hp
	_check("sky fight: low on health, the sky's colour drains; healthy, it doesn't", low > 0.4 and is_equal_approx(drained, low) and high == 0.0, [low, drained, high])


## Gone, or going at the end of this frame (queue_free).
func _gone(n: Node) -> bool:
	return n == null or n.is_queued_for_deletion()


## VERTIGO's boss doors are windows into the worlds behind them.
func _door_window_checks(lab: Node) -> void:
	var M = load("res://scripts/game/modes.gd")
	var wrong := []
	var doors := 0
	for m in M.LIST:
		var d: Node = current_scene.find_child("Door" + m.title.capitalize(), true, false)
		if d == null or not m.is_boss() or m.sky == null:
			continue
		doors += 1
		var mat = d._pane.material_override
		if not (mat is ShaderMaterial and mat.shader.resource_path.ends_with("sky_window.gdshader") \
				and mat.get_shader_parameter("top_color") == m.sky.top_color and mat.get_shader_parameter("noise") != null):
			wrong.append(m.key)
	_check("doors: every boss door in VERTIGO is a window into its own world's sky", doors >= 9 and wrong.is_empty(), [doors, wrong])
	var molto: Node = current_scene.find_child("DoorMolto", true, false)
	lab.set_value("Lab", "door_windows", false)
	var plain: bool = molto._pane.material_override is StandardMaterial3D
	lab.set_value("Lab", "door_windows", null)
	_check("doors: Lab door_windows off gives the plain glowing pane back; on, the window again", plain and molto._pane.material_override is ShaderMaterial)
	var W = load("res://scripts/fx/sky_window.gd")
	var furnace = load("res://resources/skies/furnace.tres")
	var angry = W.material(furnace, Vector3(0, 0.2, -1), Color.RED, false)
	var calm = W.material(furnace, Vector3(0, 0.2, -1), Color.RED, true)
	_check("doors: a beaten boss's window shows its world calm (slower, fewer veins, the moon brighter)",
		calm.get_shader_parameter("speed") < angry.get_shader_parameter("speed") and calm.get_shader_parameter("veins") < angry.get_shader_parameter("veins") \
		and calm.get_shader_parameter("moon_bright") > angry.get_shader_parameter("moon_bright"))
	var skies = root.get_node("Skies")
	skies.detail = 0
	var plain_detail = W.material(furnace, Vector3(0, 0.2, -1), Color.RED, false)
	await _frames(2)
	var door_plain: float = molto._pane.material_override.get_shader_parameter("veins")
	skies.detail = 2
	await _frames(2)
	var door_full: float = molto._pane.material_override.get_shader_parameter("veins")
	_check("doors: windows follow the sky detail setting, right away (plain: no veins, no stars)",
		plain_detail.get_shader_parameter("veins") == 0.0 and plain_detail.get_shader_parameter("stars") == 0.0 and door_plain == 0.0 and door_full > 0.0, [door_plain, door_full])


## Wait (real frames) until `ready_now` says so, at most `cap` frames; whether it did.
func _until(ready_now: Callable, cap := 400) -> bool:
	for i in cap:
		if ready_now.call():
			return true
		await process_frame
	return ready_now.call()


## Press a key the way a player does (through the window: the cabinet hands it to its game).
func _press(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame


## The arcade: THREE LEMONS on your coins. Idle it only looks (nobody's coins in it, playing by
## itself); E plays it on your real coins (a spin's bet leaves your wallet, coins from elsewhere
## meanwhile aren't overwritten); Esc / a pad's back button leaves; offline the world pauses,
## online it goes on and you can't be hurt; pulled away mid-game you're let go; test runs
## never write its save.
func _arcade_checks() -> void:
	var w = root.get_node("Wallet")
	var net = root.get_node("Net")
	var mu = root.get_node("Music")
	var me = get_first_node_in_group("player")
	var cabs := get_nodes_in_group("arcade_cabinets")
	var cab = cabs[0] if cabs.size() == 1 else null
	var enc = get_first_node_in_group("encounters")
	var arcade_rect: Rect2 = VG_ARCADE
	_check("arcade: one machine in VERTIGO's arcade by the spawn, its own quiet zone, its prompt, its sounds on its own bus",
		cab != null and arcade_rect.has_point(Vector2(cab.global_position.x, cab.global_position.z)) and enc._quiet(cab.global_position)
		and cab.interact_prompt().begins_with("play three lemons") and AudioServer.get_bus_index(cab._bus) > 0,
		[cabs.size(), cab.global_position if cab != null else null])
	if cab == null:
		return
	var save := "user://three_lemons_wallet.save"
	var save_before: String = FileAccess.get_file_as_string(save) if FileAccess.file_exists(save) else "(none)"
	var start: int = w.coins
	var idle = cab.game
	var players: Array = idle.find_children("*", "AudioStreamPlayer", true, false)
	_check("arcade: nobody playing, it only looks: no coins in it (its 'no money' notice hidden), playing by itself, every sound on the machine's bus",
		cab.wallet.read_only and int(idle.m.credits) == 0 and not idle.get("_over").visible and idle.get("_attract")
		and players.size() > 0 and players.all(func(p): return p.bus == cab._bus) and w.coins == start,
		[cab.wallet.read_only, idle.m.credits, idle.get("_attract"), players.size()])
	# Far off (the street): its game stops and its screen keeps its last picture (no cost).
	me.global_position = Vector3(0, 0.1, 82)
	await process_frame
	await process_frame
	var far_off: bool = idle.process_mode == Node.PROCESS_MODE_DISABLED and cab.viewport.render_target_update_mode != SubViewport.UPDATE_ALWAYS
	me.global_position = cab.global_position + cab.global_basis.z * 3.0 + Vector3.UP * 0.1
	await process_frame
	await process_frame
	var near_on: bool = idle.process_mode == Node.PROCESS_MODE_ALWAYS and cab.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS
	_check("arcade: from the street the machine stands still (its game costs nothing); inside the arcade its screen runs", far_off and near_on, [far_off, near_on])
	# Play it, offline.
	w.earn(50)
	me.global_position = cab.global_position + cab.global_basis.z * 1.6 + Vector3.UP * 0.1
	var hp: float = me.health
	cab.interact(me)
	var in_ok: bool = await _until(func(): return not cab._entering)
	var g = cab.game
	_check("arcade: E plays it: the screen fills yours, the world pauses, you can't be hurt, the music dips, a fresh game on your real coins",
		in_ok and cab.playing and paused and me.at_machine and mu._hush_want == 1.0 and cab._layer.visible and g != idle
		and not cab.wallet.read_only and int(g.m.credits) == w.coins and cab._view.size.is_equal_approx(cab._full_rect().size),
		[in_ok, paused, me.at_machine, g.m.credits, w.coins])
	var before: int = w.coins
	await _press(KEY_SPACE)
	var spun: bool = await _until(func(): return int(g.m.total_spins) >= 1 and not g.get("busy"), 900)
	w.earn(7)   # (a kill online pays you while you play: the machine mustn't overwrite it)
	await _press(KEY_SPACE)
	spun = spun and await _until(func(): return int(g.m.total_spins) >= 2 and not g.get("busy"), 900)
	var tries := 0
	while cab.wallet.lost < 1 and tries < 20:   # (free spins won in a row bet nothing: spin on until one is a real bet; 6 once ran out on a lucky streak)
		tries += 1
		await _press(KEY_SPACE)
		spun = spun and await _until(func(): return int(g.m.total_spins) >= 2 + tries and not g.get("busy"), 900)
	var drawing: bool = cab.viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS   # (a frozen screen with the game running under it: the bug a friend build shipped with)
	var books: bool = w.coins == before - cab.wallet.lost + cab.wallet.won + 7 and cab.wallet.lost >= 1   # (>= 1: a spin can win a free spin, which bets nothing)
	_check("arcade: a spin's bet leaves your wallet and wins come back (coins earned meanwhile are kept), the screen draws every frame; Esc and F1 don't reach the pause menu or the Lab",
		spun and books and drawing and not root.get_node("Pause").is_open and not root.get_node("Lab").is_open,
		[spun, drawing, before, w.coins, cab.wallet.lost, cab.wallet.won])
	await _press(KEY_F1)   # (the game's help, not the Lab)
	var lab_shut: bool = not root.get_node("Lab").is_open and g.get("_help").visible
	await _press(KEY_ESCAPE)   # closes the help
	await _press(KEY_ESCAPE)   # leaves
	var out_ok: bool = await _until(func(): return not cab.playing)
	_check("arcade: Esc leaves: back in the world (unpaused, hurtable, music up), the idle machine on the screen again; F1 was the game's help",
		lab_shut and out_ok and not paused and not me.at_machine and mu._hush_want == 0.0 and not cab._layer.visible
		and cab.wallet.read_only and cab.game != g and not root.get_node("Pause").is_open,
		[lab_shut, out_ok, paused, me.at_machine])
	# Online: the world goes on, you stand still and nothing hurts you; a pad's back button leaves.
	net.state = net.State.JOINED
	cab.interact(me)
	in_ok = await _until(func(): return not cab._entering)
	me.take_hit(25.0, Vector3.FORWARD, "test")
	var held: bool = not paused and me.process_mode == Node.PROCESS_MODE_DISABLED and me.health == hp
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_B
	var b_cancels: bool = pad.is_action("ui_cancel")
	for down in [true, false]:
		var b := InputEventJoypadButton.new()
		b.button_index = JOY_BUTTON_B
		b.pressed = down
		Input.parse_input_event(b)
		await process_frame
	out_ok = await _until(func(): return not cab.playing)
	var free_again: bool = me.process_mode == Node.PROCESS_MODE_INHERIT and not me.at_machine
	net.state = net.State.OFFLINE
	_check("arcade: online the world goes on, you wait at the machine and nothing hurts you; a pad's back button leaves",
		in_ok and held and b_cancels and out_ok and free_again, [in_ok, held, b_cancels, out_ok, free_again, me.health])
	# Pulled away mid-game (a scene change): you're let go, your coins as the game left them.
	var extra = load("res://scripts/arcade/arcade_cabinet.gd").new().setup(cab.game_path, "test machine", Color.WHITE)
	current_scene.add_child(extra)
	extra.global_position = me.global_position + Vector3(0, 0, -3)
	await process_frame
	extra.interact(me)
	await _until(func(): return not extra._entering)
	var bus: String = extra._bus
	extra.queue_free()
	await process_frame
	await process_frame
	_check("arcade: pulled away mid-game (the scene goes): unpaused, hurtable, music up, its sound bus gone; test runs never write its save",
		not paused and not me.at_machine and mu._hush_want == 0.0 and AudioServer.get_bus_index(bus) == -1
		and (FileAccess.get_file_as_string(save) if FileAccess.file_exists(save) else "(none)") == save_before,
		[paused, me.at_machine, AudioServer.get_bus_index(bus)])
	w.coins = start


## The HUD overhaul: parts that don't change fade, changes bring them back, "always show"
## (Lab or pause menu) keeps them, the crosshair ring follows its setting, kills say "kills".
func _hud_panel_checks() -> void:
	var hud: Node = null
	for n in get_nodes_in_group("hud"):
		if n.has_method("_draw_panel"):
			hud = n
	var Settings = root.get_node("Settings")
	var player = get_first_node_in_group("player")
	var was_always: bool = Settings.get_value("hud_always_show")
	var was_ring: bool = Settings.get_value("crosshair_ring")
	Settings.set_value("hud_always_show", false)
	hud.always_show = false
	hud._changed["weapon"] = hud._now() - 10.0
	var faded: float = hud.shown("weapon")
	hud._changed["weapon"] = hud._now()
	var back: float = hud.shown("weapon")
	hud._changed["weapon"] = hud._now() - hud.fade_after - 0.25
	var mid: float = hud.shown("weapon")
	# A real hit (the player's hurt signal) brings up the ring's health side.
	hud._changed["ring_health"] = hud._now() - 10.0
	var before_hit: float = hud.ring_alphas().x
	player.hurt.emit(1.0)
	var noted: bool = before_hit == 0.0 and hud.ring_alphas().x == 1.0
	# Paused, the fade waits (the HUD's clock is game time).
	var t0: float = hud._now()
	paused = true
	await create_timer(0.3, true).timeout
	paused = false
	var clock_waits: bool = hud._now() - t0 < 0.1
	hud._changed["weapon"] = hud._now() - 10.0
	Settings.set_value("hud_always_show", true)
	var always_setting: float = hud.shown("weapon")
	Settings.set_value("hud_always_show", false)
	hud.always_show = true
	var always_lab: float = hud.shown("weapon")
	hud.always_show = false
	Settings.set_value("crosshair_ring", false)
	var ring_off: bool = not hud.crosshair_ring_on()
	Settings.set_value("crosshair_ring", true)
	var ring_on: bool = hud.crosshair_ring_on()
	# The crosshair ring's sides: a dash shows only the dash dots, a hit only the health arc.
	player.health = player.max_health
	var long_ago: float = hud._now() - 10.0
	hud._changed["ring_health"] = long_ago
	hud._changed["ring_dash"] = long_ago
	await process_frame
	# Real events: a dash spent shows the dots (its refill doesn't), a heal shows the arc (regen doesn't).
	player.dash.charges = maxf(player.dash.charges - 1.0, 0.0)
	await process_frame
	await process_frame
	var dash_only: Vector2 = hud.ring_alphas()
	hud._changed["ring_dash"] = long_ago
	player.dash.charges = minf(player.dash.charges + 0.5, float(player.dash.max_charges()))
	await process_frame
	await process_frame
	var refill_quiet: bool = hud.ring_alphas().y == 0.0
	player.health = player.max_health * 0.8
	hud._changed["ring_health"] = long_ago
	player.healing.give(5.0, "regen")
	var regen_quiet: bool = hud.ring_alphas().x == 0.0
	player.healing.give(5.0, "flask")
	var health_only: Vector2 = hud.ring_alphas()
	hud._changed["ring_health"] = long_ago
	player.health = player.max_health
	player.health = player.max_health * 0.1
	var low_keeps: Vector2 = hud.ring_alphas()
	player.health = player.max_health
	var sides_ok: bool = refill_quiet and regen_quiet and dash_only == Vector2(0, 1) and health_only == Vector2(1, 0) and low_keeps.x > 0.5 and low_keeps.y == 0.0
	# The ring stays outside every weapon's spread circle (the sniper's hip-fire ring is ~50 px).
	var clear := true
	var radii := []
	var held_was: int = player.arsenal.weapon
	for w in player.arsenal.loadout():
		player.arsenal.switch_to(w)
		await _frames(40)
		var st: int = hud.crosshair_style()
		var sp: float = hud.spread_radius() + (7.0 if st == 1 else 0.0)
		radii.append([w, st, snappedf(sp, 0.1), snappedf(hud.ring_r(), 0.1)])
		if hud.ring_r() < hud.ring_radius or (st in [1, 2] and hud.ring_r() < sp + 8.0):
			clear = false
	player.arsenal.switch_to(held_was)
	await _frames(40)
	hud._kills = 3
	hud._update_kills()
	var kills_text: String = hud.kills_label.text
	hud._kills = 0
	hud._update_kills()
	Settings.set_value("hud_always_show", was_always)
	Settings.set_value("crosshair_ring", was_ring)
	_check("HUD: an unchanged part fades out (0), a change brings it back (1), half-faded in between; a hit brings up the ring's health side; pausing doesn't eat a fade; always show (pause menu or Lab) keeps it; the ring follows its setting, its sides show on their own (a dash / a hit or real heal; dash refills and regen don't bring them back), low health keeps the health side, it sits outside every weapon's spread circle; kills read \"kills: n\"",
		faded == 0.0 and back == 1.0 and mid > 0.0 and mid < 1.0 and noted and clock_waits and always_setting == 1.0 and always_lab == 1.0
		and ring_off and ring_on and kills_text == "kills: 3" and sides_ok and clear,
		[faded, back, mid, noted, clock_waits, always_setting, always_lab, ring_off, ring_on, kills_text, dash_only, health_only, low_keeps, radii])


## Systems plan #6 part one: level parts placed like in the editor (scenes/parts). A small level
## built from them: a boss door takes everything from its mode (an unknown key: sealed), enemy
## spots join the level's Encounters (a spot, a set piece that waits there), the cabinet's game
## is its own (and not a Lab knob), the Consultant stands where placed; no part keeps its
## editor-only look in the game.
func _level_part_checks() -> void:
	var lab = root.get_node("Lab")
	var lvl := Node3D.new()
	lvl.name = "PartsTest"
	var far := Vector3(0, 0, -400)   # (out of the way of the box)
	var door = load("res://scenes/parts/boss_door.tscn").instantiate()
	door.mode_key = "pique"
	door.position = far
	var bad_door = load("res://scenes/parts/boss_door.tscn").instantiate()
	bad_door.name = "BadDoor"
	bad_door.mode_key = "no_such_boss"
	bad_door.position = far + Vector3(6, 0, 0)
	var holder := Node3D.new()   # (a part placed deeper in the scene still counts)
	holder.position = far
	var spot = load("res://scenes/parts/enemy_spot.tscn").instantiate()
	spot.slot = "roof"
	spot.district = "alley"
	spot.position = Vector3(10, 0, 0)
	var piece = load("res://scenes/parts/enemy_spot.tscn").instantiate()
	piece.name = "SetPiece"
	piece.kind = "charger"
	piece.notice_range = 12.0
	piece.position = Vector3(-10, 0, 0)
	holder.add_child(spot)
	holder.add_child(piece)
	var cab = load("res://scenes/parts/arcade_cabinet.tscn").instantiate()
	cab.position = far + Vector3(0, 0, 8)
	var npc = load("res://scenes/parts/consultant.tscn").instantiate()
	npc.name = "PartsConsultant"
	npc.position = far + Vector3(4, 0, 8)
	for n: Node in [door, bad_door, holder, cab, npc]:
		lvl.add_child(n)
	var enc = load("res://scripts/game/encounters.gd").new()
	enc.max_active = 0   # (only the set piece: nothing sent in)
	lvl.add_child(enc)
	current_scene.add_child(lvl)
	await _frames(6)
	lab._bind_scene()   # (as a scene load does: the cabinet's section)
	var pique: ModeInfo = Modes.get_mode(Modes.id_for_key("pique"))
	var door_ok: bool = door.target_mode == pique.id and door.color == pique.door_color and door.gated == pique.door_gate \
		and door.title == "pique" and door.world == pique.sky and door.is_in_group("quiet_zones") and door.is_in_group("portals") and not door.sealed
	var bad_ok: bool = bad_door.sealed and not bad_door.is_in_group("portals")
	var pt := {}
	for p: Dictionary in enc.points:
		if (p["pos"] as Vector3).distance_to(far + Vector3(10, 0, 0)) < 0.01:
			pt = p
	var spot_ok: bool = pt.get("slot", "") == "roof" and pt.get("district", "") == "alley"
	var fx := {}
	for f: Dictionary in enc.fixed:
		if (f["pos"] as Vector3).distance_to(far + Vector3(-10, 0, 0)) < 0.01:
			fx = f
	var placed_ok := false
	for e in enc.fixed_out:
		if is_instance_valid(e) and e.global_position.distance_to(far + Vector3(-10, 0, 0)) < 3.0:
			placed_ok = true
	var piece_ok: bool = fx.get("kind", "") == "charger" and is_equal_approx(float(fx.get("range", 0.0)), 12.0) and placed_ok
	var cab_ok: bool = cab.game_path == "res://prototypes/three_lemons/three_lemons.tscn" and cab.title == "three lemons" \
		and cab.is_in_group("arcade_cabinets") and lab._prop_info("Arcade", "neon").is_empty() and lab._prop_info("Arcade", "game_path").is_empty() \
		and not lab._prop_info("Arcade", "live_distance").is_empty()
	# The door's own settings (key, target, colour, sign) stay its own; its tuning is in Lab > Doors.
	cab_ok = cab_ok and lab._prop_info("Doors", "mode_key").is_empty() and lab._prop_info("Doors", "target_mode").is_empty() \
		and lab._prop_info("Doors", "color").is_empty() and not lab._prop_info("Doors", "exit_distance").is_empty()
	# Door size: each door's width and height are its own; the Lab's size grows every door.
	lab.set_value("Doors", "size", 2.0)
	var doors_grow: bool = door.scale.is_equal_approx(Vector3.ONE * 2.0) and lab._prop_info("Doors", "width").is_empty() and lab._prop_info("Doors", "height").is_empty()
	lab.set_value("Doors", "size", null)
	cab_ok = cab_ok and doors_grow and door.scale.is_equal_approx(Vector3.ONE)
	var npc_ok: bool = npc.is_in_group("npcs") and npc.global_position.distance_to(far + Vector3(4, 0, 8)) < 0.01
	var editor_looks := 0
	for n: Node in [door, bad_door, spot, piece, cab, npc]:
		if n.get_node_or_null("EditorOnly") != null:
			editor_looks += 1
	_check("level parts: a boss door takes its mode (pique: target, colour, gate, sky, quiet zone; an unknown key is sealed); enemy spots join Encounters (a roof spot in the alley; a charger set piece that waits there, notices at 12 m)",
		door_ok and bad_ok and spot_ok and piece_ok, [door_ok, bad_ok, pt, fx, placed_ok])
	_check("level parts: the cabinet plays its own game (its game and colour aren't Lab knobs, its tuning is); the Consultant stands where placed; no editor-only look in the game",
		cab_ok and npc_ok and editor_looks == 0, [cab_ok, npc_ok, editor_looks])
	for i in 300:   # (its game loads on a thread: let it finish before the piece goes)
		if ResourceLoader.load_threaded_get_status(cab.game_path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			break
		await _frames(1)
	# The way back from a door trip finds its door even placed deep in the level's scene.
	var rn = get_first_node_in_group("run")
	var keep_ret: String = Progress.return_to
	Progress.return_to = String(door.name)
	var deep_ok: bool = rn != null and rn.return_door(lvl) == door
	var deep_door = load("res://scenes/parts/boss_door.tscn").instantiate()
	deep_door.name = "DeepDoor"
	deep_door.mode_key = "bonk"
	holder.add_child(deep_door)
	Progress.return_to = "DeepDoor"
	deep_ok = deep_ok and rn.return_door(lvl) == deep_door
	Progress.return_to = keep_ret
	_check("level parts: the way back from a door trip finds its door anywhere in the level (two levels deep too)", deep_ok)
	lvl.queue_free()
	await _frames(3)
	lab._bind_scene()


# Level pieces (docs/level_pieces.md): a level made only of pieces placed in the editor
# (scenes/levels/piece_test.tscn). In a Greybox level they become its geometry: solid where
# they should be, open where their holes are, merged looks, enemy paths baked from them.
func _piece_checks() -> void:
	var lvl = load("res://scenes/levels/piece_test.tscn").instantiate()
	var at := Vector3(0, 300, 0)   # (out of the way of the scene's own level)
	lvl.position = at
	root.add_child(lvl)
	await _frames(3)
	var space: PhysicsDirectSpaceState3D = lvl.get_world_3d().direct_space_state
	var down := func(x: float, z: float) -> float:   # height of what's under (x, z), level space; -99 = nothing
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(x, 20, z), at + Vector3(x, -20, z), 1))
		return (hit["position"].y - at.y) if not hit.is_empty() else -99.0
	var across := func(a: Vector3, b: Vector3) -> bool:   # something solid between a and b
		return not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + a, at + b, 1)).is_empty()
	var left: int = lvl.find_children("*", "Piece", true, false).filter(func(p: Node) -> bool: return not p.is_queued_for_deletion()).size()
	var taken: bool = lvl.pieces_taken == 15 and left == 0
	var floor_ok: bool = absf(down.call(0.0, 15.0)) < 0.01 and down.call(10.0, 10.0) == -99.0   # the floor; its hole
	var wall_ok: bool = not across.call(Vector3(0, 1, -5), Vector3(0, 1, -15)) and across.call(Vector3(5, 1, -5), Vector3(5, 1, -15)) \
		and across.call(Vector3(0, 4, -5), Vector3(0, 4, -15))   # the door goes through, the wall and above the door don't
	var ramp_ok: bool = absf(down.call(-12.0, 2.0) - 1.5) < 0.05   # half way up a 3 m ramp
	var stairs_ok: bool = absf(down.call(12.0, 3.5) - 1.5) < 0.01   # the third of six steps (0.5 m each)
	var turned_ok: bool = absf(down.call(6.0, -4.0) - 1.0) < 0.01 and absf(down.call(6.0 + 2.0, -4.0 - 2.0) - 1.0) < 0.01   # turned 45 degrees
	var post_ok: bool = absf(down.call(0.0, 0.0) - 8.0) < 0.01
	# Round ones: a pillar is round to stand on (its middle and 0.9 m out, not its "corner"), a
	# cone slopes, a ball, a hill (the top of a ball), a fence you can't walk through but can
	# jump, a tree (trunk and crown), an invisible box (solid, not drawn), a look-only box.
	var pillar_ok: bool = absf(down.call(-15.0, -15.0) - 3.0) < 0.01 and absf(down.call(-14.1, -15.0) - 3.0) < 0.01 and absf(down.call(-14.2, -14.2)) < 0.01
	var cone_ok: bool = absf(down.call(15.0, -15.0) - 2.0) < 0.05 and absf(down.call(16.0, -15.0) - 1.0) < 0.1
	var ball_ok: bool = absf(down.call(4.0, -15.0) - 2.0) < 0.01
	var hill_ok: bool = absf(down.call(-6.0, 15.0) - 2.0) < 0.02 and absf(down.call(-4.0, 15.0) - 1.583) < 0.1 and absf(down.call(-1.5, 15.0)) < 0.01
	var fence_ok: bool = across.call(Vector3(5, 0.5, 14), Vector3(5, 0.5, 16)) and not across.call(Vector3(5, 1.3, 14), Vector3(5, 1.3, 16))
	var tree_top: float = down.call(16.0, 16.0)
	var tree_ok: bool = across.call(Vector3(14, 1, 16), Vector3(18, 1, 16)) and absf(tree_top - (3.8 + 2.3 * 0.5 + 2.3 * 0.85)) < 0.02
	var ghost_ok: bool = absf(down.call(-6.0, -15.0) - 2.0) < 0.01 and absf(down.call(9.0, -15.0)) < 0.01
	var round_ok: bool = pillar_ok and cone_ok and ball_ok and hill_ok and fence_ok and tree_ok and ghost_ok
	var w: Node = lvl.get_node("Geometry")
	var meshes: int = w.find_children("*", "MeshInstance3D", false, false).size()
	var hook_drawn: bool = w.find_children("*", "MeshInstance3D", false, false).any(func(m: MeshInstance3D) -> bool: return m.material_override == load("res://assets/materials/hook.tres"))
	var surfaces := {}
	for m: MeshInstance3D in w.find_children("*", "MeshInstance3D", false, false):
		surfaces[m.material_override] = true
	var merged: bool = meshes > 0 and meshes <= surfaces.size() * 2 and hook_drawn and lvl.parts.size() >= 10   # (a mesh per surface per 48 m patch, not one per box; this level spans two patches)
	var leafy: bool = w.find_children("*", "MeshInstance3D", false, false).any(func(m: MeshInstance3D) -> bool: return m.material_override == load("res://assets/materials/leaves_1.tres") or m.material_override == load("res://assets/materials/leaves_2.tres") or m.material_override == load("res://assets/materials/leaves_3.tres") or m.material_override == load("res://assets/materials/leaves_4.tres"))   # (round looks merge too)
	var nav: bool = await _until(func(): return lvl.nav_ready, 600) and lvl.nav_region.navigation_mesh.get_polygon_count() > 0
	_check("level pieces: a level of pieces (floor with a hole, wall with a door, ramp, stairs, a turned box, a hook post, a pillar, a cone, a ball, a hill, a fence, a tree, an invisible box, a look-only box) is solid where it should be and open where it shouldn't; merged looks (fewer meshes than boxes, round ones too); enemy paths baked; the piece nodes are gone",
		taken and floor_ok and wall_ok and ramp_ok and stairs_ok and turned_ok and post_ok and round_ok and merged and leafy and nav,
		[taken, lvl.pieces_taken, left, floor_ok, wall_ok, ramp_ok, stairs_ok, turned_ok, post_ok, pillar_ok, cone_ok, ball_ok, hill_ok, fence_ok, tree_ok, tree_top, ghost_ok, meshes, hook_drawn, leafy, nav])
	lvl.queue_free()
	# A piece outside a level (an arena) builds its own solid body; the editor's drawing of a
	# piece has one box per box.
	var box = load("res://scripts/levels/pieces/box_piece.gd").new()   # (by path: pieces lean on the autoloads)
	box.size = Vector3(2, 2, 2)
	box.position = Vector3(0, 320, 0)
	root.add_child(box)
	await _frames(2)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 330, 0), Vector3(0, 310, 0), 1))
	var own: bool = not hit.is_empty() and absf(hit["position"].y - 322.0) < 0.01
	var wall = load("res://scripts/levels/pieces/wall_piece.gd").new()
	wall.openings = Array([Rect2(-1, 0, 2, 2)], TYPE_RECT2, "", null)
	root.add_child(wall)
	wall._redraw()
	var drum = load("res://scripts/levels/pieces/cylinder_piece.gd").new()
	drum.radius = 1.0
	drum.height = 2.0
	drum.position = Vector3(10, 320, 0)
	root.add_child(drum)
	var ghost = load("res://scripts/levels/pieces/box_piece.gd").new()
	ghost.drawn = false
	ghost.position = Vector3(20, 320, 0)
	root.add_child(ghost)
	await _frames(2)
	var drum_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(10.9, 330, 0), Vector3(10.9, 310, 0), 1))
	var drum_own: bool = not drum_hit.is_empty() and absf(drum_hit["position"].y - 322.0) < 0.01 and drum.get_node("Body").find_children("*", "MeshInstance3D", false, false).size() == 1
	var ghost_own: bool = ghost.get_node("Body").find_children("*", "MeshInstance3D", false, false).is_empty() and ghost.get_node("Body").find_children("*", "CollisionShape3D", false, false).size() == 1
	var tree = load("res://scripts/levels/pieces/tree_piece.gd").new()
	root.add_child(tree)
	tree._redraw()
	var tree_drawn: bool = tree._preview.get_child_count() == 6   # trunk, the crown's solid ball (pale), four clumps
	tree.queue_free()
	var grass = load("res://scripts/levels/decor/scatter.gd").new()   # (a patch of grass; a hole in it leaves part bare)
	grass.radius = 4.0
	grass.count = 400
	root.add_child(grass)
	var all_in: int = grass.placed
	var hole = load("res://scripts/levels/decor/scatter_hole.gd").new()
	hole.radius = 2.0
	grass.add_child(hole)
	grass._rebuild()
	var bare: bool = all_in == 400 and grass.placed < 340 and grass.placed > 250   # (a quarter of the area: about 100 left out)
	grass.queue_free()
	drum.queue_free()
	ghost.queue_free()
	var drawn: bool = wall._preview.get_child_count() == wall.boxes().size() and wall.boxes().size() == 3
	box.queue_free()
	wall.queue_free()
	_check("level pieces: one outside a level is solid by itself (round ones too; an invisible one is solid, not drawn); the editor draws each of its parts; grass leaves its holes bare", own and drawn and drum_own and ghost_own and tree_drawn and bare, [own, drawn, drum_own, ghost_own, tree_drawn, bare])
	# The movement ruler: its reach comes from the movement numbers in use (that it matches a real
	# jump: the movement section); the Lab's changes count (a higher jump = a higher mark); gone in
	# the game.
	var R = load("res://scripts/levels/pieces/movement_ruler.gd")
	var r: Dictionary = R.reach(R.numbers({}))
	var player = get_first_node_in_group("player")
	var higher: Dictionary = R.reach(R.numbers({"Player": {"jump_velocity": 11.0}}))
	var follows: bool = higher["jump_height"] > r["jump_height"] + 0.5 and higher["jump_distance"] > r["jump_distance"]
	var sane: bool = r["double_jump_height"] > r["jump_height"] and r["ledge_height"] > r["double_jump_height"] \
		and r["dash_jump_distance"] >= r["double_jump_distance"] and r["double_jump_distance"] > r["jump_distance"] and is_equal_approx(r["hook_range"], player.grapple.grapple_range)
	var ruler = R.new()
	root.add_child(ruler)
	await _frames(2)
	var gone: bool = not is_instance_valid(ruler) or ruler.is_queued_for_deletion()
	var shown = R.new()
	shown.show_in_game = true
	root.add_child(shown)
	await _frames(1)
	var draws: bool = shown._drawn != null and shown._drawn.get_child_count() >= 10
	shown.queue_free()
	_check("movement ruler: jump, double jump, highest ledge, distances and hook range make sense; Lab changes count; gone in the game unless asked",
		follows and sane and gone and draws, [follows, sane, gone, draws, r])
