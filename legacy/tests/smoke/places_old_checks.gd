# Old-content checks taken out of tests/smoke/places.gd on 2026-12-13 (the old enemies and
# bosses moved to legacy/). Kept for reference; they don't run.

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

# (from _coin_checks: kills paid coins)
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

# (from _vertigo_checks: encounters, shared meshes, door beams/plaza, online enemies)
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

# (from _vertigo_district_checks: set pieces, odd spots, turrets)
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
