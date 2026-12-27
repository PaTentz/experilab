extends "res://tests/helpers/suite.gd"
## Online: the link, shared fights, boss looks, friends' stand-ins, downs.


func sections() -> Array:
	return [
		section("down", "Online: down, and a friend gets you up", func() -> void: await _net_down_checks()),
		section("gaps", "Online: what enemies can read off a friend", func() -> void: await _friend_gap_checks()),
		section("fightnet", "Online: going into a fight together, one health bar for both", func() -> void: await _net_fight_checks()),
		section("watchboss", "Online: a friend opened the Blade's door: you watch their fight, and he doesn't know you're there", func() -> void: await _watch_boss_checks()).on_main(),
		section("net", "Online: addresses, names, a friend's smooth movement", func() -> void: await _net_checks()),
		section("party", "Online: parties, invites, who may hurt whom", func() -> void: await _net_party_checks()),
		section("ask", "Online: the yes / no box", func() -> void: await _net_ask_checks()),
		section("players", "Online: the list of players", func() -> void: await _online_players_checks()),
		section("junk", "Online: broken messages from a friend's game never break yours", func() -> void: await _net_junk_checks(_p())),
		section("moveflags", "What a move shows to friends and on the HUD", func() -> void: _move_flags_checks(_p(), _hud())),
		section("score", "Online: who gets the kill", func() -> void: await _net_score_checks()),
		section("death", "Online: dying in the hub and coming back", func() -> void: await _net_death_checks()),
		section("pvpdamage", "Online: weapon damage between players", func() -> void: await _pvp_damage_checks()),
		section("friendrope", "Online: the rope between friends", func() -> void: await _friend_rope_checks()),
		section("samelooks", "Online: a friend sees what you see", func() -> void: await _same_looks_checks()),
		section("friendbody", "Online: a friend is the hunter, and holds every weapon as it's meant to be held", func() -> void: await _friend_body_checks()),
		section("friendmoves", "Online: a friend slams, flies on the hook, climbs, is hit and guards as he does it, out of what their game tells", func() -> void: await _friend_moves_checks(_p())),
		section("killmoment", "The moment a boss dies: the view turns, the HUD fades", func() -> void: await _kill_moment_checks()),
	]


## Online pieces that don't need two games (tests/run_net.sh runs two real ones): the
## address Join understands, names, starting offline, and the smoothing of a friend's figure.
func _net_checks() -> void:
	var net = root.get_node("Net")
	var N = load("res://scripts/autoload/net.gd")   # loaded, not named: it uses autoloads (see top)
	var cases := {"something.ply.gg:12345": ["something.ply.gg", 12345], "1.2.3.4": ["1.2.3.4", N.PORT],
		"::1": ["::1", N.PORT], "[::1]:999": ["::1", 999], "  host.example:80 ": ["host.example", 80], "": []}
	var wrong := []
	for text: String in cases:
		if N.parse_address(text) != cases[text]:
			wrong.append([text, N.parse_address(text)])
	_check("net: Join reads host:port, a bare host (default port), IPv6 with and without a port", wrong.is_empty(), wrong)
	_check("net: names are cleaned (blank = Player, at most 16 letters)", N.clean_name("   ") == "Player" \
		and N.clean_name("A Very Long Name Indeed Yes").length() == 16 and N.my_name() != "", N.my_name())
	_check("net: the game starts offline", net.state == net.State.OFFLINE and not net.online() and not net.link.is_open())
	# A friend's figure is drawn a little behind, sliding between their positions by their own clock.
	var T = load("res://scripts/net/net_tracks.gd")
	var tr = T.new()
	tr.delay = 0.1
	var now: float = T.now()
	tr.file(2, 2, [now - 0.2, Vector3.ZERO, 0.0, 0.0, 0, false])
	tr.file(2, 2, [now, Vector3(4, 0, 0), 1.0, 0.0, 0, false])
	var mid: Array = tr.sample(2, 2)
	tr.file(2, 2, [now - 0.1, Vector3(-50, 0, 0), 0.0, 0.0, 0, false])   # late and out of order: ignored
	var after_late: Array = tr.sample(2, 2)
	_check("net: a friend is drawn 0.1 s behind, halfway between their last two positions; a late old one is ignored",
		mid.size() == 6 and absf((mid[1] as Vector3).x - 2.0) < 0.25 and absf((after_late[1] as Vector3).x - 2.0) < 0.25, [mid, after_late])
	var tp = T.new()
	tp.delay = 0.0
	var t0: float = T.now()
	tp.file(3, 3, [t0 - 0.5, Vector3.ZERO, 0.0, 0.0, 0, false])
	tp.file(3, 3, [t0 - 0.4, Vector3(1, 0, 0), 0.0, 0.0, 0, false])   # 10 m/s, then nothing for 0.4 s
	tp._offsets[3] = 0.0   # (their clock is known to match ours: those frames are 0.4 s late now)
	var ahead: Array = tp.sample(3, 3)
	tp.file(3, 3, [t0 - 0.3, Vector3(40, 0, 0), 0.0, 0.0, 0, false])   # a teleport (boss door, respawn)
	var jumped: Array = tp.sample(3, 3)
	_check("net: late frames: a friend keeps going only briefly (0.15 s), and a teleport jumps instead of sliding",
		absf((ahead[1] as Vector3).x - 2.5) < 0.2 and (jumped[1] as Vector3).x == 40.0, [ahead[1], jumped[1]])
	var Frame = _frame()
	var RP = load("res://scripts/net/remote_player.gd")
	var bytes: PackedByteArray = Frame.pack(7, Vector3(1.5, -2, 300), 4.0, -0.5, RP.F_LOW | RP.F_FLOOR, RP.G_CHARGE | RP.G_SAFE, 2, null, 1, 0.5, 0.4)
	var back: Array = Frame.unpack(bytes)
	var roped: PackedByteArray = Frame.pack(7, Vector3.ZERO, 0.0, 0.0, 0, 0, 0, Vector3(5, 6, 7), 1)
	var back_rope: Array = Frame.unpack(roped)
	var junk: Array = Frame.unpack(PackedByteArray([1, 2, 3]))
	var bad_item: Array = Frame.unpack(Frame.pack(7, Vector3.ZERO, 0.0, 0.0, 0, 0, 0, null, 99))
	_check("net: your player's update (where, look, pose, weapon, rope end, item in use, health, reload) reads back the same on the other side; junk is refused",
		bytes.size() == 33 and back.size() == 12 and absf(float(back[11]) - 0.4) < 0.005 and float(back_rope[11]) == -1.0 and absf(float(back[10]) - 0.5) < 0.005 and is_equal_approx(float(back_rope[10]), 1.0) and back[4] == 7 and (back[1] as Vector3).is_equal_approx(Vector3(1.5, -2, 300)) \
		and absf(float(back[2]) - 4.0) < 0.001 and absf(float(back[3]) + 0.5) < 0.01 and back[5] == RP.F_LOW | RP.F_FLOOR \
		and back[6] == RP.G_CHARGE | RP.G_SAFE and back[7] == 2 and back[8] == null and back[9] == 1 and roped.size() == 45 and back_rope[8] == Vector3(5, 6, 7) and back_rope[9] == 1 \
		and back_rope[5] & RP.F_ROPE and junk.is_empty() and bad_item.is_empty(), [bytes.size(), back, back_rope])
	var pl = root.get_tree().get_first_node_in_group("player")
	var was_sliding: bool = pl.sliding
	pl.sliding = true
	var pf: Array = Frame.flags_of(pl)
	pl.sliding = was_sliding
	_check("net: your slide goes out in your update (as a slide, and low)", pf[0] & RP.F_SLIDE and pf[0] & RP.F_LOW, pf)
	# The two-game test (tests/run_net.sh): its players compile, and say every number it reads off them.
	var said: String = load("res://tests/net/net_bots.gd").report() + " " + load("res://tests/net/waves_bots.gd").SAYS
	var not_said := []
	var asked := 0
	for line: String in FileAccess.get_file_as_string("res://tests/run_net.sh").split("\n"):
		for m: RegExMatch in RegEx.create_from_string("\\b([a-z_]+=)(?!\\$)").search_all(line if line.contains("grep -") and not line.contains("SCRIPT ERROR") else ""):
			asked += 1
			if not said.contains(m.get_string(1)):
				not_said.append(m.get_string(1))
	_check("net: the two-game test's players say every number it looks for", asked > 40 and said.begins_with("state=OFFLINE names=") and not_said.is_empty(), [asked, said, not_said])
	# The fake bad connection keeps reliable messages in order, even with jitter.
	var link = load("res://scripts/net/net_link.gd").new()
	link.lag_ms = 150
	link.jitter_ms = 60
	for i in 30:
		link._queue(1, [i], true)
	var times: Array = link._inbox.map(func(e: Array) -> int: return int(e[0]))
	var sorted_times := times.duplicate()
	sorted_times.sort()
	_check("net: fake lag delays messages, and reliable ones keep their order under jitter", times == sorted_times \
		and int(times[0]) >= Time.get_ticks_msec() + 50, times.slice(0, 4))
	link.free()
	# A friend's body: hidden until their first frame; holds what they hold; crouches; slides.
	var r = RP.new()
	r.setup("Friend", 2)
	root.add_child(r)
	var hidden_first: bool = not r.visible
	var stand := [0.0, Vector3(3, 0, 4), 1.0, 0.2, 0, RP.F_FLOOR, 0, 1, null]
	r.place(stand)
	var shown: Array = r._weapons.map(func(w: Node3D) -> bool: return w.visible)
	_check("net: a friend appears at their first position, holding what they hold (a shotgun: only the shotgun)",
		hidden_first and r.visible and r.global_position == Vector3(3, 0, 4) and r.shown_name == "Friend" \
		and r.is_in_group("remote_players") and shown == range(load("res://scripts/weapons/weapons.gd").count()).map(func(i: int) -> bool: return i == 1) \
		and r.muzzle().distance_to(r.global_position + Vector3.UP * 1.3) < 1.0, [shown, r.muzzle()])
	for i in 40:
		r._process(0.016)
	var nameless: bool = not r._tag.visible
	var downed := stand.duplicate()
	downed[6] = RP.G_DOWN
	r.place(downed)
	r._process(0.016)
	var says_down: bool = r._tag.visible and r._tag.text == "DOWN"
	r.place(stand)
	r._process(0.016)
	_check("net: no name floats over a friend; only while they are down does DOWN show over them (no name)",
		nameless and says_down and not r._tag.visible, [nameless, says_down])
	var hips_up: float = r.body._pelvis.origin.y
	var crouched := stand.duplicate()
	crouched[5] = RP.F_FLOOR | RP.F_LOW
	r.place(crouched)
	for i in 40:
		r._process(0.016)
	var hips_low: float = r.body._pelvis.origin.y
	var sliding := stand.duplicate()
	sliding[5] = RP.F_FLOOR | RP.F_LOW | RP.F_SLIDE
	r.place(sliding)
	for i in 40:
		r._process(0.016)
	_check("net: a friend's body crouches (hips down) and leans back in a slide, like they do",
		hips_up - hips_low > 0.2 and r.body._chest.basis.y.z > 0.3, [hips_up, hips_low, r.body._chest.basis.y.z])
	var roping := stand.duplicate()
	roping[5] = RP.F_ROPE
	roping[8] = Vector3(3, 20, -10)
	r.place(roping)
	r._process(0.016)
	_check("net: a friend's grapple rope runs from the launcher in their hand to where their hook is", r._rope.visible \
		and absf(r._rope.global_basis.y.length() - r.body.rope_from().distance_to(Vector3(3, 20, -10))) < 0.05 \
		and r.body.rope_from().distance_to(r.body.hand_at(1)) < 0.35, [r.body.rope_from(), r.body.hand_at(1)])
	# Friendly fire: their hitbox is on the friends' layer (guns see it, nothing walks into it).
	var aloft := stand.duplicate()
	aloft[1] = Vector3(3, 300, 4)
	r.place(aloft)
	var q := PhysicsRayQueryParameters3D.create(Vector3(3, 301, 10), Vector3(3, 301, -2))   # (up in the air: nothing else in the way)
	q.collision_mask = Layers.SOLID | Layers.FRIEND
	await root.get_tree().physics_frame
	var ray_on: Dictionary = r.get_world_3d().direct_space_state.intersect_ray(q)
	var layer_on: int = r._hitbox.collision_layer
	r.set_hittable(false)
	await root.get_tree().physics_frame
	var ray_off: Dictionary = r.get_world_3d().direct_space_state.intersect_ray(q)
	var off_hit = r.take_hit(10.0, Vector3(3, 1, 4))
	_check("net: friendly fire on: your bullets find a friend; off: they pass through and nothing lands",
		ray_on.get("collider") != null and (ray_on.get("collider") as Object).get_script() == load("res://scripts/net/remote_hitbox.gd") and layer_on == Layers.FRIEND and r._hitbox.collision_layer == 0 \
		and ray_off.is_empty() and off_hit.damage == 0.0 and not r.is_in_group("hittable") \
		and r._hitbox.collision_mask == 0, [ray_on.get("collider"), ray_off])
	# Everyone sees the same reload: a friend reloading shows their gun's own reload (the rifle's
	# magazine out), turned in their hand round the grip like yours turns, and back at rest after.
	var rifle_slot: int = load("res://scripts/weapons/weapons.gd").slot_of(&"rifle")
	r.place([0.0, Vector3(3, 300, 4), 1.0, 0.0, 0, 0, 0, rifle_slot, null, 0, 1.0, 0.15])
	await root.get_tree().process_frame
	await root.get_tree().process_frame
	var rm: WeaponModel = r._held()
	var mag := rm.get_node("Mag") as Node3D
	var fresh: Node3D = load("res://scenes/weapons/models/rifle_hands.tscn").instantiate()
	var mag_rest: Vector3 = fresh.get_node("Mag").position
	fresh.free()
	var grip_world: Vector3 = (rm.get_node("Grip") as Node3D).global_position
	var dropped: bool = mag.position.y < mag_rest.y - 0.1
	var turned: bool = not rm.transform.basis.is_equal_approx(rm._hand_rest.basis)
	r.place([0.0, Vector3(3, 300, 4), 1.0, 0.0, 0, 0, 0, rifle_slot, null, 0, 1.0, -1.0])
	await root.get_tree().process_frame
	await root.get_tree().process_frame
	var settled: bool = mag.position.is_equal_approx(mag_rest) and rm.transform.is_equal_approx(rm._hand_rest)
	_check("net: everyone sees the same reload: a friend's gun plays its own reload (rifle magazine out), turned in their hand, back at rest after",
		rm.get_parent() != null and dropped and turned and settled and r.reload_k == -1.0, [dropped, turned, settled, grip_world])
	# Your head hit on a friend: the damage that landed comes back with "head hit", and its
	# number on them is critical (a body hit's isn't).
	var fxn = root.get_node("Fx")
	fxn.clear()
	var had_remote: Variant = net.remotes.get(r.peer_id)
	net.remotes[r.peer_id] = r
	net.state = net.State.JOINED
	net._on_received(1, [net.Msg.HIT_TAKEN, net.my_id(), r.peer_id, 30.0, "sniper", true])
	for i in 8:   # (a later shot: past the moment hits add up into one number, ~0.13 s of frames)
		await root.get_tree().process_frame
	net._on_received(1, [net.Msg.HIT_TAKEN, net.my_id(), r.peer_id, 12.0, "rifle", false])
	var pvp_numbers: Array = fxn.numbers.shown.map(func(n) -> String: return n.label.text)
	net.state = net.State.OFFLINE
	if had_remote == null:
		net.remotes.erase(r.peer_id)
	else:
		net.remotes[r.peer_id] = had_remote
	fxn.clear()
	_check("net: your head hit on a friend shows its whole damage as a critical number; a body hit a plain one",
		pvp_numbers == ["30!", "12"], pvp_numbers)
	# The host's two switches: friendly fire, and friendly fire in boss fights.
	var was_rules: Array = net._rules
	net.state = net.State.JOINED
	var verdicts := []
	for rules: Array in [[true, true], [true, false], [false, true]]:
		net._rules = rules
		verdicts.append(net.friendly_fire_here())
	var fight_was: Dictionary = net.fights.fight
	net.fights.fight = {id = 1, mode = _flow().mode}   # (in a boss fight together, here)
	for rules: Array in [[true, true], [true, false]]:
		net._rules = rules
		verdicts.append(net.friendly_fire_here())
	net.fights.fight = fight_was
	net.state = net.State.OFFLINE
	net._rules = was_rules
	var boss_off: bool = not net.friendly_fire_bosses and not net.friendly_fire_party and net.friendly_fire   # (the defaults: PvP on, off in boss fights and inside a party)
	_check("net: the host's switches: friendly fire on/off, and on/off in boss fights; by default on, off in boss fights and parties", verdicts == [true, true, false, true, false] and boss_off, [verdicts, boss_off])
	# A friend's move plays on their body (a sword cut), and is counted as shown.
	net.remotes[2] = r
	var shown_before: int = net.moves.shown
	var armed := stand.duplicate()
	armed[7] = 3   # (the sword in hand)
	r.place(armed)
	net.moves.show(2, "held", ["sword", "swing", 1, 1.0, "", Vector3.ZERO])
	net.remotes.erase(2)
	_check("net: a friend's sword cut plays on their body", r._state.act == "swing" and r._state.swing.step == 1 and net.moves.shown == shown_before + 1)
	# On the host, enemies chase friends through a stand-in at their figure.
	r.global_position = Vector3(600, 300, 600)
	var stand_in = load("res://scripts/net/friend_target.gd").new()
	stand_in.friend = r
	r.add_child(stand_in)
	var P = load("res://scripts/player/players.gd")
	var count_with: int = P.targets().size()
	var listed: bool = P.targets().has(stand_in) and P.nearest_target(Vector3(600, 300, 603)) == stand_in and stand_in.collision_layer == 4
	stand_in.free()
	_check("net: on the host, enemies find a friend (their stand-in is a target, the nearest one there); it goes with them",
		listed and P.targets().size() == count_with - 1)
	r.queue_free()


func _net_fight_checks() -> void:
	var lab = root.get_node("Lab")
	var net = root.get_node("Net")
	var fights = net.fights
	await _switch_mode(7, 12)
	# A hub start, then a fight's door: the next scene stays that fight (the Lab once put the hub
	# back, the value it first saw, and the game bounced into VERTIGO again).
	var lab_orig: Dictionary = lab._own[lab.get_instance_id()]
	var orig_was: Variant = lab_orig.get("play_mode")
	lab_orig["play_mode"] = 7
	lab.choose_mode(12)
	await _frames(30)
	var stays: bool = _flow().mode == 12 and lab.play_mode == 12 and lab.effective_play_mode() == 12
	lab_orig["play_mode"] = orig_was
	_check("a hub start then a fight's door: the game stays in that fight (no bounce back to the hub)", stays, [_flow().mode, lab.play_mode])
	# The door invite, on the host: friends in the same hub are asked; yes = in, no = not; the
	# countdown waits until all have answered; a late answer does nothing.
	var names_was: Dictionary = net.names.duplicate()
	net.state = net.State.HOSTING
	var me: int = net._my_id()
	net.names = {me: "Me", 5: "Pal", 6: "Bud", 7: "Far", 8: "Other"}
	net.peer_place = {5: 7, 6: 7, 7: 1, 8: 7}   # Far is in the practice arena: not asked
	net.party.party_of = {me: 1, 5: 1, 6: 1, 7: 1, 8: 2}   # Other is in the hub but in another party: not asked (only your party is)
	fights.reset()
	fights.open(12, "DoorDummy", 7)
	var id: int = int(fights.fight.get("id", 0))
	var reg: Dictionary = fights._reg.get(id, {})
	var asked: bool = id > 0 and (reg.get("invited", []) as Array) == [5, 6] and fights.waiting()
	fights.take(5, ["answer", id, true])
	var still_waits: bool = fights.waiting() and (reg.roster as Array) == [me, 5]
	fights.take(6, ["answer", id, false])
	fights.take(7, ["answer", id, true])   # (never asked)
	var settled: bool = not fights.waiting() and (reg.roster as Array) == [me, 5] and bool(reg.closed)
	fights.take(6, ["answer", id, true])   # too late
	var late_no: bool = (reg.roster as Array) == [me, 5]
	# Nobody answers: the time runs out, the countdown goes on.
	fights.open(12, "DoorDummy", 7)
	var id2: int = int(fights.fight.get("id", 0))
	var old_gone: bool = not fights._reg.has(id) and id2 != id
	fights._reg[id2].until = 0
	fights.tick()
	var timed_out: bool = not fights.waiting() and (fights._reg[id2].roster as Array) == [me]
	# Another fight asks the same friends.
	fights.open(13, "DoorGunner", 7)
	var id3: int = int(fights.fight.get("id", 0))
	var alone: bool = (fights._reg[id3].invited as Array) == [5, 6] and fights.waiting()
	# Both of you go through that same door: it's one fight, the first one's. Another door: a fight of their own.
	fights.take(5, ["open", 13, "DoorGunner", 7, true])
	var same_door: bool = fights._reg.size() == 1 and (fights._reg[id3].roster as Array) == [me, 5]
	fights.take(6, ["open", 12, "DoorDummy", 7, true])
	var other_door: bool = fights._reg.size() == 2 and (fights._reg[id3].roster as Array) == [me, 5]
	_check("door (host): a friend who goes through your door too while they're being asked is in your fight, not in one of their own; another door is another fight", same_door and other_door, [same_door, other_door, fights._reg])
	fights.peer_left(6)
	# The leader's game closes: the fight is gone.
	fights.peer_left(me)
	var cleared: bool = fights._reg.is_empty()
	_check("door invite (host): your party in the hub is asked (not another party, not someone elsewhere), yes goes in, no stays, a late or stray answer does nothing; no answer = no; every fight asks",
		asked and still_waits and settled and late_no and old_gone and timed_out and alone and cleared,
		[asked, still_waits, settled, late_no, old_gone, timed_out, alone, cleared])
	# A friend's screen: the invite shows, and no answer in time is a no.
	net.state = net.State.JOINED
	fights.reset()
	fights.take(1, ["invite", 9, "Pal", 12, "DoorDummy", 0, 10.0, 5])
	var shown: bool = net.ask._panel.visible and net.ask._text.text.contains("Pal") and net.ask._text.text.contains("TEST DUMMY")
	fights.invite.until = 0
	fights.tick()
	var hidden: bool = fights.invite.is_empty() and not net.ask._panel.visible
	net.state = net.State.OFFLINE
	net.names = names_was
	net.party.reset()
	net.peer_place = {}
	fights.reset()
	_check("door invite (friend): it shows who and which boss; no answer in time hides it (= no)", shown and hidden, [shown, hidden])
	await _mode_back(10)   # (back to the default place: the next checks start from there)

func _net_down_checks() -> void:
	var net = root.get_node("Net")
	# (No fight together runs on the Fight Kit yet, and a kit arena takes your death itself: the
	# practice box stands in, put into a fight state, the way the old bosses' fights were.)
	await _switch_mode(1, 15)
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	if run == null or player == null:
		_check("down: the practice box is here", false)
		return
	var was: Array = [net.state, net.names.duplicate()]
	net.state = net.State.HOSTING
	var me: int = net._my_id()
	net.names = {me: "Me", 5: "Pal"}
	net.fights.fight = {id = 1, mode = 1, leader = me, roster = [me, 5], closed = true, hub = 7, door = "Sealed1", entered = true}
	player.fight = run   # (as a fight does: no respawning in it)
	run.start_warmup()
	run.start_fight()
	player.invulnerable = false
	var pal: Array = [player.global_position + Vector3(20, 0, 0), 0]   # where the friend is, their flags2
	await _down_feed(net, pal, 20)
	var r = net.remotes.get(5)
	var seen: bool = r != null and is_instance_valid(r) and r.visible
	# You die with your friend up: down. The fight goes on, the boss goes after them.
	player.take_hit(9999.0, Vector3.FORWARD, "test")
	await _down_feed(net, pal, 3)
	var stand_in = null
	if r != null:
		for c in r.get_children():
			if c.has_method("is_down"):
				stand_in = c
	var went_down: bool = net.down.down and run.state == run.State.FIGHT and player.crawling and player.gun.process_mode == Node.PROCESS_MODE_DISABLED \
		and (_frame().flags_of(player)[1] & 16) != 0
	var players_s = load("res://scripts/player/players.gd")
	var left_be: bool = stand_in != null and players_s.nearest_target(player.global_position) == stand_in
	# Down, you crawl: slowly, eyes low (no shooting: the hands are off).
	await _down_feed(net, pal, 45)   # (the hit that put you down has stopped shoving you)
	var crawl_from: Vector3 = player.global_position
	Input.action_press("move_forward")
	await _down_feed(net, pal, 60)
	Input.action_release("move_forward")
	var crawled_m: float = Vector2(player.global_position.x - crawl_from.x, player.global_position.z - crawl_from.z).length()
	var crawled: bool = net.down.down and crawled_m > 0.4 and crawled_m < player.crawl_speed * 1.2 and player.head.position.y < player.eye_slide and not player.gun.view.visible
	# In third person he lies there and crawls, he isn't dead; what to do is said in the middle of the screen.
	var third = root.find_child("ThirdPerson", true, false)
	third.third_person = true
	await _down_feed(net, pal, 30)
	var lies: bool = third.on and third.body._state.lying and not third.body._state.dead and not third.body._state.crawls and third.body.him.head_at().y < player.global_position.y + 0.7
	Input.action_press("move_forward")
	await _down_feed(net, pal, 30)
	var pulls: bool = third.body._state.crawls and third.body._state.lying
	Input.action_release("move_forward")
	var text: Rect2 = net.down._label.get_global_rect()
	var middle: float = net.down._label.get_viewport_rect().size.x * 0.5
	var in_the_middle: bool = net.down._label.visible and net.down._label.text.contains("Crawl") and absf(text.get_center().x - middle) < 1.0
	# They stand by you for a few seconds: back up, with some health.
	pal[0] = player.global_position + Vector3(1.2, 0, 0)
	await _down_feed(net, pal, 230)
	var back: bool = not net.down.down and not player.crawling and player.gun.process_mode == Node.PROCESS_MODE_INHERIT and player.gun.view.visible \
		and is_equal_approx(player.health, player.max_health * 0.4) and net.down.revives >= 1
	_check_all("down, in third person: he lies there and crawls, and stands again once a friend has brought you back", {"lies": lies, "crawls": pulls, "up": not third.body._state.lying \
		and not third.body._state.dead and third.body.him.head_at().y > player.global_position.y + 1.2, "the text is in the middle": in_the_middle})
	third.third_person = false
	# Now they're down, next to you: your screen shows you bringing them back.
	pal[1] = 16
	await _down_feed(net, pal, 150)
	var helping: bool = float(net.down.helping.get(5, 0.0)) > 0.2 and net.down._label.text.contains("Bringing Pal back")
	# Down and moving, their figure crawls: the arms reach ahead, the weapon lies on the floor in their hand.
	var fig = net.remotes.get(5)
	var reach_max := 0.0
	for i in 40:
		pal[0] += Vector3(0.02, 0, 0)
		await _down_feed(net, pal, 1)
		reach_max = maxf(reach_max, absf((fig.body.hand_at(0) - fig.body.hand_at(1)).dot(fig.body.global_basis.z)))
	var fig_crawls: bool = fig.body.held.visible and fig.body.held.global_position.y < fig.global_position.y + 0.35 and fig.body.head_at().y < fig.global_position.y + 0.7 and reach_max > 0.15
	helping = helping and fig_crawls
	# They get up and walk off; you go down; then they go down too: lost, for both.
	pal[1] = 0
	pal[0] = player.global_position + Vector3(20, 0, 0)
	await _down_feed(net, pal, 60)
	player.invulnerable = false
	player.take_hit(9999.0, Vector3.FORWARD, "test")
	await _down_feed(net, pal, 5)
	var down_again: bool = net.down.down and run.state == run.State.FIGHT
	third.third_person = true
	await _down_feed(net, pal, 30)
	var lay: bool = third.on and third.body._state.lying
	pal[1] = 16
	await _down_feed(net, pal, 80)   # (NetDown.ALL_DOWN, and you see them a moment late)
	# In third person he stays where he lies: he doesn't get up on his knees to die again.
	var highest := 0.0
	for i in 40:
		await _down_feed(net, pal, 1)
		highest = maxf(highest, third.body.him.head_at().y - player.global_position.y)
	_check("all down, lost, in third person: he stays lying there", lay and run.state == run.State.LOST and not player.crawling and third.body._state.lying and highest < 0.7,
		[lay, run.state, player.crawling, third.body._state.lying, highest])
	_check("...and nothing tells you to bring your friend back any more", not net.down._label.visible and net.remotes.has(5) and net.down.is_down(net.remotes.get(5)), [net.down._label.text])
	var lost: bool = run.state == run.State.LOST and net.down.lost_together >= 1 and not player.crawling and player.process_mode == Node.PROCESS_MODE_DISABLED   # (lost: no more crawling)
	# Win while down: you won too, and you're up.
	pal[1] = 0
	player.process_mode = Node.PROCESS_MODE_INHERIT   # (another try: whole again)
	player.health = player.max_health
	await _down_feed(net, pal, 20)
	_check("...and stands again for the next try", not third.body._state.lying and not third.body._state.dead and third.body.him.head_at().y > player.global_position.y + 1.2,
		[third.body._state.lying, third.body._state.dead, third.body.him.head_at().y - player.global_position.y])
	third.third_person = false
	run.start_fight()
	player.health = 0.0
	net.down.down = true
	run._on_fight_won()
	var won_up: bool = run.state == run.State.WON and not net.down.down and not player.crawling and player.health >= player.max_health
	_check("down (online, a fight together): die with a friend up = down (the fight goes on, enemies go for them), you crawl slowly, eyes low; they stand by you = back up at 40%%; your screen shows you bringing them back; all down = lost; win while down = up",
		seen and went_down and left_be and crawled and back and helping and down_again and lost and won_up,
		[seen, went_down, left_be, crawled, crawled_m, back, helping, down_again, lost, won_up, player.health])
	await create_timer(net.down.SAFE_AFTER).timeout   # (you just got up: nothing can hurt you for a moment, the next checks want you as you were)
	net._drop_remote(5)
	net.fights.reset()
	net.down.down = false
	net.down.helping.clear()
	net.down._label.visible = false
	net.state = was[0]
	net.names = was[1]
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.health = player.max_health
	await _mode_back(15)


## The friend's updates, one a frame: where they are, their flags2 (16 = down).
func _down_feed(net, pal: Array, n: int) -> void:
	for i in n:
		net.tracks.file(5, 5, [net.tracks.now(), pal[0], 0.0, 0.0, net.place(), 4, pal[1], 0, null])
		await physics_frame


## A friend (their figure and stand-in, as the fight's runner has them), flags set by hand.
func _fake_friend(at: Vector3, flags2 := 0) -> Array:
	var r = load("res://scripts/net/remote_player.gd").new()
	r.setup("Pal", 5)
	current_scene.add_child(r)
	r.global_position = at
	r.flags2 = flags2
	var t = load("res://scripts/net/friend_target.gd").new()
	t.friend = r
	r.add_child(t)
	return [r, t]


## Online, what enemies can read off a friend: their heal goes out in their updates. (What the
## old bosses did with it, and with a friend's slam or ride, is in legacy/tests/smoke/.)
func _friend_gap_checks() -> void:
	var net = root.get_node("Net")
	# Your heal goes out in your updates.
	await _switch_mode(1, 15)
	var player = get_first_node_in_group("player")
	player.souls_rules = true
	player.items.get_item(&"heal").charges = 1.0
	player.health = player.max_health * 0.5
	var idle_item: int = _frame().unpack(_frame().of(player, 0))[9]
	var drinking: bool = player.items.use(&"use") and idle_item == 0 \
		and _frame().unpack(_frame().of(player, 0))[9] == player.items.KINDS.find(load("res://scripts/items/heal_flask.gd")) + 1
	await _frames(90)
	player.souls_rules = false
	player.health = player.max_health
	_check("online: your heal (drinking it) goes out in your updates", drinking)
	await _mode_back(8)


## Online, the rope between friends. Your hook catches a friend (friendly fire off too); what it
## does follows what they and you are doing (catch / yank / drag move THEM, anchor / tow move
## you). On their game: your rope pulls them in; jumping breaks free; your dash flings them.
## (Their side is played here too: the same game is told "a friend's rope has you".)
func _friend_rope_checks() -> void:
	var net = root.get_node("Net")
	var player = get_first_node_in_group("player")
	var g = player.grapple
	var hold0: bool = g.hold_to_hang
	g.hold_to_hang = false
	var smooth0: float = net.smoothing
	net.smoothing = 0.0   # (friends are drawn behind in real time; headless runs faster than that)
	var was: Array = [net.state, net.names.duplicate()]
	net.state = net.State.HOSTING
	var me: int = net._my_id()
	net.names = {me: "Me", 5: "Pal"}
	var ground := _test_box(Vector3(700, -0.5, 0), Vector3(80, 1, 80))
	_put(player, Vector3(700, 0.05, 0))
	var pal := {pos = Vector3(700, 3.0, -12), flags = 0, flags2 = 0, rope = null, vel = Vector3.ZERO}
	await _rope_feed(net, pal, 20)
	var r = net.remotes.get(5)
	if r == null or not r.visible:
		_check("friend rope: the friend is shown", false)
		net.smoothing = smooth0
		net.state = was[0]
		net.names = was[1]
		return
	r.set_hittable(false)   # (friendly fire off: the hook still catches them)
	# In the air: you CATCH them. The rope moves them, not you; it lets go when they've reached you.
	_aim_at(player, r.global_position + Vector3.UP * 0.9)
	await _rope_feed(net, pal, 2)
	var aim_seen: bool = _is_rope_body(g.aiming.find().get("collider"))
	g._cd = 0.0
	g.fire()
	await _rope_until(net, pal, func() -> bool: return g.state == g.HOOKED, 40)
	var caught: bool = g.friend_mode == "catch" and g.hauling() and g.hooked_friend() == r
	var p0: Vector3 = player.global_position
	await _rope_feed(net, pal, 20)
	var stayed: bool = player.global_position.distance_to(p0) < 0.3 and g.state == g.HOOKED
	pal.pos = player.global_position + Vector3(0, 0.5, -1.2)   # (they arrive)
	await _rope_feed(net, pal, 15)
	var let_go: bool = g.state != g.HOOKED and g.friend_mode == ""
	_check("friend rope: your hook catches a friend in the air (friendly fire off): it pulls them, you stay put; it lets go once they're with you",
		aim_seen and caught and stayed and let_go, [aim_seen, caught, g.friend_mode, stayed, let_go, player.global_position.distance_to(p0)])
	# What the rope does, by what they're doing (and you).
	var modes := []
	for c: Array in [[4, 0, Vector3.ZERO], [4, 16, Vector3.ZERO], [4, 0, Vector3(11, 0, 0)], [2 | 4, 0, Vector3(4, 0, 0)]]:
		pal.pos = Vector3(700, 0.05, -12)
		pal.flags = c[0]
		pal.flags2 = c[1]
		pal.vel = c[2]
		await _rope_feed(net, pal, 20)
		modes.append(g.friend_mode_for(r, ""))
	pal.vel = Vector3.ZERO
	pal.flags = 4
	pal.flags2 = 0
	pal.pos = Vector3(700, 0.05, -12)
	await _rope_feed(net, pal, 20)
	var mid_pull: String = g.friend_mode_for(r, "yank")   # (a yanked friend in the air is still coming)
	pal.flags = 0
	await _rope_feed(net, pal, 2)
	var still_pull: String = g.friend_mode_for(r, "yank")
	_check("friend rope: both standing = yank; they're down = drag; running fast = tow; sliding = tow; a pull stays a pull",
		modes == ["yank", "drag", "tow", "tow"] and mid_pull == "yank" and still_pull == "yank", [modes, mid_pull, still_pull])
	# You in the air, them standing: they're your ANCHOR - you zip to them and stop beside them.
	pal.flags = 4
	_put(player, Vector3(700, 6.0, 0))
	await _rope_feed(net, pal, 2)
	_aim_at(player, r.global_position + Vector3.UP * 0.9)
	await _rope_feed(net, pal, 2)
	g._cd = 0.0
	g.fire()
	await _rope_until(net, pal, func() -> bool: return g.state == g.HOOKED, 40)
	var anchored: bool = g.friend_mode == "anchor" and not g.hauling()
	await _rope_until(net, pal, func() -> bool: return g.state != g.HOOKED, 120)
	var beside: float = Vector2(player.global_position.x - r.global_position.x, player.global_position.z - r.global_position.z).length()
	var slow: float = player.velocity.length()
	_check("friend rope: you in the air, them standing = your anchor: you zip to them and stop beside them",
		anchored and beside < 3.5 and slow < 12.0, [anchored, beside, slow])
	# Them running fast: they TOW you (you trail behind them on the rope, it doesn't reel you in).
	_put(player, Vector3(700, 0.05, 0))
	pal.pos = Vector3(700, 0.05, -12)
	pal.vel = Vector3(10, 0, 0)
	await _rope_feed(net, pal, 20)
	_aim_at(player, r.global_position + Vector3.UP * 0.9 + Vector3(0.3, 0, 0))
	await _rope_feed(net, pal, 2)
	g._cd = 0.0
	g.fire()
	await _rope_until(net, pal, func() -> bool: return g.state == g.HOOKED, 40)
	var towed: bool = g.friend_mode == "tow" and g.towing() and not g.hauling()
	await _rope_feed(net, pal, 40)
	var trailing: bool = g.state == g.HOOKED and g.friend_mode == "tow" and g.tow_quality() > 0.4 and player.velocity.x > 7.0
	g.release(true)
	pal.vel = Vector3.ZERO
	_check("friend rope: a friend running fast tows you: you trail behind them, the tow builds up",
		towed and trailing, [towed, trailing, g.friend_mode, g.tow_quality(), player.velocity])
	await _rope_feed(net, pal, 30)
	# Their rope on YOU (their game told yours): pulled toward them; jump = free.
	_put(player, Vector3(700, 0.05, 0))
	pal.pos = Vector3(700, 0.05, -14)
	pal.rope = player.global_position + Vector3.UP
	await _rope_feed(net, pal, 10)
	net.rope.on_event(5, ["pull", me, "yank", 16.0, 5.0, 6.0, 1.8, 3.0])
	await _rope_feed(net, pal, 2)
	var hopped: bool = player.velocity.y > 2.0 and net.rope.pulls_you()
	var d0: float = player.global_position.distance_to(r.global_position)
	await _rope_feed(net, pal, 25)
	var came: float = d0 - player.global_position.distance_to(r.global_position)
	var cue: bool = net.rope._label.visible and net.rope._label.text.contains("Pal")
	Input.action_press("jump")
	await _rope_feed(net, pal, 2)
	Input.action_release("jump")
	var freed: bool = not net.rope.pulls_you() and net.rope.broke_free >= 1
	_check("friend rope: a friend's yank hops you off your feet and pulls you to them (you see who has you); jump = free",
		hopped and came > 3.0 and cue and freed, [hopped, came, cue, freed])
	# Paused online while a friend has you on a rope (your session 2026-12-13, 896 s): your body is held
	# out of the physics world, so the rope doesn't drag it (that threw "space is null" each frame).
	_put(player, Vector3(700, 0.05, 0))
	pal.rope = player.global_position + Vector3.UP
	net.rope.on_event(5, ["pull", me, "catch", 16.0, 5.0, 6.0, 1.8, 3.0])
	net.hold_player(true)
	var held_at: Vector3 = player.global_position
	var roped: bool = net.rope.pulls_you()
	await _rope_feed(net, pal, 10)
	var held_still: bool = roped and player.global_position.distance_to(held_at) < 0.01 and player.process_mode == Node.PROCESS_MODE_DISABLED
	net.hold_player(false)
	net.rope._clear()
	_check("friend rope: paused online with a friend's rope on you, you stay held (no drag on a parked body)", held_still, [roped, player.global_position - held_at, player.process_mode])
	# No rope in their updates for a while (lost, or they left it): it lets go by itself.
	await _rope_feed(net, pal, 30)
	pal.rope = null
	net.rope.on_event(5, ["pull", me, "catch", 16.0, 5.0, 6.0, 1.8, 3.0])
	await _rope_feed(net, pal, 60)
	var timed_out: bool = not net.rope.pulls_you()
	# Their dash flings you.
	_put(player, Vector3(700, 0.05, 0))
	await _rope_feed(net, pal, 5)
	net.rope.on_event(5, ["fling", me, Vector3(0, 6, -20)])
	await _rope_feed(net, pal, 1)
	var thrown: bool = net.rope.flung >= 1 and player.velocity.z < -15.0
	# Junk in a rope event: nothing happens.
	net.rope.on_event(5, ["pull", me, "catch", "fast", 5.0, 6.0, 1.8, 3.0])
	net.rope.on_event(5, ["fling", me, "up"])
	var junk_ok: bool = not net.rope.pulls_you()
	_check("friend rope: no rope in their updates = it lets go; their dash flings you; junk events do nothing", timed_out and thrown and junk_ok, [timed_out, thrown, junk_ok])
	# Your dash while they hang on your rope: thrown. Their jump (their game says "cut"): your rope lets go.
	await _frames(60)
	_put(player, Vector3(700, 0.05, 0))
	pal.flags = 0
	pal.pos = Vector3(700, 3.0, -12)
	await _rope_feed(net, pal, 10)
	var cut_ok := []
	for how: String in ["dash", "cut"]:
		_aim_at(player, r.global_position + Vector3.UP * 0.9)
		await _rope_feed(net, pal, 2)
		g._cd = 0.0
		player.dash.charges = float(player.dash.max_charges())
		g.fire()
		await _rope_until(net, pal, func() -> bool: return g.state == g.HOOKED, 40)
		var held: bool = g.hauling()
		var flings0: int = g.flings
		if how == "dash":
			Input.action_press("dash")
			await _rope_feed(net, pal, 2)
			Input.action_release("dash")
			cut_ok.append(held and g.flings == flings0 + 1 and g.state != g.HOOKED and not player.is_dashing())
		else:
			net.rope.on_event(5, ["cut", me])
			cut_ok.append(held and g.state != g.HOOKED)
		await _rope_feed(net, pal, 30)
	# Hooking friends off: the hook goes through them.
	g.friend_hook = false
	_aim_at(player, r.global_position + Vector3.UP * 0.9)
	await _rope_feed(net, pal, 2)
	var through: bool = not (_is_rope_body(g.aiming.find().get("collider")))
	g.friend_hook = true
	_check("friend rope: your dash throws a friend off your rope; their breaking free lets go of yours; hooking friends off = the hook goes through them",
		cut_ok == [true, true] and through, [cut_ok, through])
	# The session ends while they have you on their rope, and while you were down: nothing of it stays on screen, or in the next game.
	pal.rope = player.global_position + Vector3.UP
	net.rope.on_event(5, ["pull", me, "catch", 16.0, 5.0, 6.0, 1.8, 3.0])
	await _rope_feed(net, pal, 2)
	net.down.down = true
	net.down.helping = {5: 0.5}
	net.down._label.visible = true
	var on_rope: bool = net.rope.hauler == 5 and net.rope._label.visible
	net.leave()
	_check("friend rope: the session ends while a friend has you on their rope: the line on screen goes, and so does being down",
		on_rope and net.rope.hauler == 0 and not net.rope._label.visible and not net.down.down and net.down.helping.is_empty() and not net.down._label.visible,
		[on_rope, net.rope.hauler, net.rope._label.visible, net.down.down, net.down.helping, net.down._label.visible])
	net.smoothing = smooth0
	net.state = was[0]
	net.names = was[1]
	g.hold_to_hang = hold0
	g.release()
	ground.queue_free()
	await _frames(5)


## The friend's updates, one a physics frame: pal = {pos, flags, flags2, rope, vel} (vel moves pos).
func _rope_feed(net, pal: Dictionary, n: int) -> void:
	for i in n:
		pal.pos += pal.vel / float(Engine.physics_ticks_per_second)
		net.tracks.file(5, 5, [net.tracks.now(), pal.pos, 0.0, 0.0, net.place(), (pal.flags | 64) if pal.rope != null else pal.flags, pal.flags2, 0, pal.rope])
		await physics_frame


func _rope_until(net, pal: Dictionary, done: Callable, most: int) -> void:
	for i in most:
		if done.call():
			return
		await _rope_feed(net, pal, 1)


func _is_rope_body(c) -> bool:
	return c is Object and is_instance_valid(c) and (c as Object).get_script() == load("res://scripts/net/friend_rope_body.gd")


## A boss kill's moment (a fighter whose feel has kill_moment on): your view turns to it through
## the slow motion, the HUD fades away and comes back after. The test dummy, its moment switched on.
func _kill_moment_checks() -> void:
	var km = root.get_node("Fx").kill_moment
	var hold0: float = km.hold_time
	km.hold_time = 0.6   # (shorter here, same moment; tests run it on frames, Fx.frame_clock)
	await _switch_mode(12, 15)
	await _countdown_over()
	await _frames(2)
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	var b = run.fight.main_fighter() if run != null and run.fight != null else null
	var hud = get_first_node_in_group("hud")
	if player == null or b == null or b.feel == null or hud == null:
		_check("kill moment: the dummy's fight, its feel and the HUD are here", false, [run, player, b, hud])
		km.hold_time = hold0
		return
	b.feel.kill_moment = true   # (this one's own copy: the dummy's death moment, on for the check)
	player.invulnerable = true
	var mid: Vector3 = b.global_position + Vector3.UP * 1.2
	_aim_at(player, player.head.global_position * 2.0 - mid)   # (looking away from it)
	await _frames(3)
	var away: float = rad_to_deg((-player.camera.global_basis.z).angle_to(mid - player.camera.global_position))
	b.take_hit(999999.0, mid)
	var started: bool = km.active()
	await _frames(27)   # (0.45 s of the moment's 0.6)
	var hidden: Array = [snappedf(hud.modulate.a, 0.01), km.active()]
	for i in 180:   # (the HUD fades back on its own frames)
		if not (km.active() or km.shown() < 1.0 or hud.modulate.a < 1.0):
			break
		await physics_frame
	var toward: float = rad_to_deg((-player.camera.global_basis.z).angle_to(mid - player.camera.global_position))
	var back: float = snappedf(hud.modulate.a, 0.01)
	km.hold_time = hold0
	_check("kill moment: the boss dies, your view swings round to it (from behind you), the HUD fades away and comes back after",
		started and away > 120.0 and toward < 15.0 and hidden[0] < 0.1 and hidden[1] and back == 1.0, [started, roundi(away), roundi(toward), hidden, back])
	# A restart in the middle of one ends it (it went on in the new fight: no HUD, your view pulled round to where the old boss died).
	km.play(null, mid)
	await _frames(20)
	var going: Array = [km.active(), snappedf(km.shown(), 0.01)]
	root.get_node("Fx").clear()
	_check("kill moment: a restart in the middle of it ends it", going == [true, 0.0] and not km.active() and km.shown() == 1.0, [going, km.active(), km.shown()])
	player.invulnerable = false
	await _mode_back(15)


## Everything looks the same for everyone: a friend holds the very gun model you do (and the
## same sword), their rope and hook look like yours, and what their game shows of their
## moves is what yours shows of your own (shots' sparks and bullet holes, their arrows and bombs
## flying, the heal burst, slide sparks, the sword's arc).
## In third person your friends see you look at what's under your crosshair (off to the side of him), in first person the way you look.
func _look_from_behind_checks(player) -> void:
	var third = root.find_child("ThirdPerson", true, false)
	var wall := _test_box(player.global_position - player.global_basis.z * 3.0, Vector3(8, 8, 0.4))
	wall.rotation.y = player.rotation.y
	await _frames(4)
	var off := func() -> float:   # (degrees between the way they see you look and the spot under the crosshair)
		var said: Array = _frame().unpack(_frame().of(player, 0))
		var way := Basis.from_euler(Vector3(said[3], said[2], 0.0)) * Vector3.FORWARD
		var at: Vector3 = third.view.aims_at if third.on else player.camera.global_position - player.camera.global_basis.z * 3.0
		return rad_to_deg(way.angle_to(at - player.camera.global_position))
	var first: float = off.call()
	third.third_person = true
	await _frames(20)
	var behind: float = off.call()
	var turned: float = rad_to_deg(absf(angle_difference(player.rotation.y, player.camera.global_rotation.y)))
	third.third_person = false
	await _frames(2)
	_check("same looks: friends see you look at what's under your crosshair, from behind him too (where that's %.0f degrees off the way the camera looks)" % turned, first < 0.5 and behind < 0.5 and turned > 3.0, [first, behind, turned])
	wall.queue_free()
	await _frames(2)


func _same_looks_checks() -> void:
	var net = root.get_node("Net")
	var fx = root.get_node("Fx")
	var W = load("res://scripts/weapons/weapons.gd")
	var G = load("res://scripts/abilities/grapple/grapple.gd")
	var player = get_first_node_in_group("player")
	# The models.
	var bad := []
	for i in W.count():
		var d = W.def(i)
		var fm = d.make_friend_model(W.def(0).hands_model)
		root.add_child(fm)
		var geo: Array = fm.find_children("*", "GeometryInstance3D", true, false).filter(func(g) -> bool: return g.name != "Trail")
		if geo.is_empty() or not geo.all(func(g) -> bool: return g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON):
			bad.append([d.id, "no shadow"])
		if fm.muzzle() == fm:   # (swung weapons too: where their effects start)
			bad.append([d.id, "no muzzle"])
		if d.kind == 1:
			var mine: Array = player.sword.view.pivot.find_children("*", "GeometryInstance3D", true, false).map(func(n) -> String: return String(n.name).rstrip("0123456789"))
			var theirs: Array = geo.map(func(n) -> String: return String(n.name).rstrip("0123456789"))
			mine.sort()
			theirs.sort()
			if mine != theirs:
				bad.append([d.id, "sword parts differ", mine.size(), theirs.size()])
		elif fm.scene_file_path != d.hands_model.resource_path or not fm.scale.is_equal_approx(_built_scale(d) * d.friend_scale):
			bad.append([d.id, "not your model", fm.scene_file_path])
		fm.queue_free()
	_check("same looks: a friend holds the very model you hold, for every weapon (the sword: the same parts), sized to them and casting a shadow",
		bad.is_empty(), bad)
	await _look_from_behind_checks(player)
	# A friend here, in front of a wall.
	var smooth0: float = net.smoothing
	net.smoothing = 0.0
	var was: Array = [net.state, net.names.duplicate()]
	net.state = net.State.HOSTING
	net.names = {net._my_id(): "Me", 5: "Pal"}
	var ground := _test_box(Vector3(900, -0.5, 0), Vector3(40, 1, 40))
	var wall := _test_box(Vector3(900, 2, -10), Vector3(12, 4, 1))   # face at z -9.5
	_put(player, Vector3(905, 0.05, 6))
	var pal := {pos = Vector3(900, 0.05, 0), flags = 4, flags2 = 0, rope = Vector3(900, 2, -9.5), vel = Vector3.ZERO}
	await _rope_feed(net, pal, 15)
	var r = net.remotes.get(5)
	if r == null or not r.visible:
		_check("same looks: the friend is shown", false)
		net.smoothing = smooth0
		net.state = was[0]
		net.names = was[1]
		return
	# Their body is the hunter's scene; his lights, eyes and lining are copies in their colour; the files stay as they are.
	var EMBER = load("res://assets/materials/player/ember.tres")
	root.get_node("Lab").set_value("Comic look", "comic_look", false)   # (drawn, he's the same for everybody)
	var lit := 0
	for m: MeshInstance3D in r.body.figure.find_children("*", "MeshInstance3D", true, false):
		for i in m.get_surface_override_material_count():
			var over = m.get_surface_override_material(i)
			lit += 1 if over is StandardMaterial3D and over.emission == r.colour else 0
	var body_ok: bool = r.body.scene_file_path == ThirdPersonBody.FIGURE.resource_path and lit >= 3 and EMBER.emission.r > 0.9 and EMBER.emission.g < 0.3
	_check("same looks: a friend's body is the hunter, his lights and eyes in their colour; the files stay red",
		body_ok, [r.body.scene_file_path, lit, EMBER.emission])
	root.get_node("Lab").set_value("Comic look", "comic_look", null)
	# Their rope: your rope's colour, your hook at its end.
	var rope_ok: bool = r._rope.visible and r._rope.material_override == player.grapple.old_rope.MATERIAL \
		and r._hook.visible and r._hook.mesh == player.grapple.old_rope.ball.mesh and r._hook.material_override == player.grapple.old_rope.ball.material_override and r._hook.global_position.is_equal_approx(pal.rope)
	pal.rope = null
	await _rope_feed(net, pal, 3)
	var rope_off: bool = not r._rope.visible and not r._hook.visible
	# Their shot hits the wall: a spark and a bullet hole, as yours makes; one into nothing: no mark.
	net.moves.show(5, "shot", [0, PackedVector3Array([Vector3(900, 1.5, -9.5), Vector3(900, 30, -80)]), 0.0, PackedByteArray([1, 0]), false])
	var holes: int = fx.shots.holes.filter(func(m) -> bool: return is_instance_valid(m) and (m.global_position.distance_to(Vector3(900, 1.5, -9.5)) < 0.1 or m.global_position.distance_to(Vector3(900, 30, -80)) < 1.0)).size()
	# Their heal: the burst yours makes.
	var fx0: int = fx.world().get_child_count()
	net.moves.show(5, "item", ["heal", "healed"])
	var burst: bool = fx.world().get_child_count() > fx0
	_check("same looks: a friend's rope and hook look like yours; their shot leaves a spark and a hole on the wall (one into the sky leaves none); their heal bursts",
		rope_ok and rope_off and holes == 1 and burst, [rope_ok, rope_off, holes, burst])
	# A friend's ring of 20 shots copied here: lit only up to the cap every shot shares (a light
	# each was costly), and the lights come back to the cap when they're gone.
	var P = load("res://scripts/projectiles/projectile.gd")
	var lit0: int = P._lit
	var lit_copies: Array = []
	for i in 20:
		net.foes._copy([0, 90000 + i, net.place(), Vector3(900 + i, 40, -9), Vector3.ZERO, 0.3])
		lit_copies.append(net.foes.shots.get(90000 + i))
	var lights := 0
	for c in lit_copies:
		if c != null and c.get("_light") != null:
			lights += 1
	var at_cap: int = P._lit
	var all_made: bool = lit_copies.all(func(c) -> bool: return c != null)
	for c in lit_copies:
		if c != null:
			c.free()
	_check("same looks: a friend's copied shots light things only up to the cap all shots share (%d), and give it back when gone" % P.MAX_LIGHTS,
		all_made and lights == P.MAX_LIGHTS - lit0 and at_cap == P.MAX_LIGHTS and P._lit == lit0, [lit0, lights, at_cap, P._lit])
	# Their punch and hook: moves like any other (Ability), so they come as "ability" events and
	# play on their copy here (the jab, the sounds); your own go out the same single way.
	var ab0: int = net.moves.abilities_shown
	net.moves.show(5, "ability", ["fist", "punch"])
	net.moves.show(5, "ability", ["grapple", "hook_fire"])
	net.moves.show(5, "ability", ["grapple", "hook_hit"])
	net.moves.show(5, "ability", ["no_such_move", "punch"])   # (no move has that id: nothing plays)
	var pl = get_first_node_in_group("player")
	var one_way: bool = pl != null and pl.abilities.all().has(pl.fist) and pl.abilities.all().has(pl.grapple) \
		and not pl.event_sources().has(pl.fist) and not pl.event_sources().has(pl.grapple)
	_check("same moves: a friend's punch and hook play here as moves; yours go out one way only (as moves, not weapons too)",
		net.moves.abilities_shown == ab0 + 3 and one_way, [net.moves.abilities_shown - ab0, one_way])
	# Their projectile (a weapon of theirs, the test launcher): the same file flies here, a copy that
	# hurts nobody (their game does the hitting); a file from outside resources/ is ignored.
	var me = get_first_node_in_group("player")
	var my_hp: float = me.health if me != null else 0.0
	var from_r: Vector3 = r.global_position + Vector3.UP * 1.5
	net.moves.show(5, "your_shot", ["res://resources/enemies/shots/bolt.tres", from_r, Vector3(0, 0, -20), 1.0])
	net.moves.show(5, "your_shot", ["res://scripts/projectiles/shot.gd", from_r, Vector3(0, 0, -20), 1.0])
	var copies: Array = get_nodes_in_group("shots").filter(func(n) -> bool: return n.cosmetic and n.yours)
	var c0: Vector3 = copies[0].global_position if copies.size() == 1 else Vector3.ZERO
	await _rope_feed(net, pal, 6)
	var copy_flew: bool = copies.size() == 1 and is_instance_valid(copies[0]) and copies[0].global_position.z < c0.z - 1.0 \
		and copies[0].on_your_side() and copies[0].def.resource_path.ends_with("bolt.tres")
	for n in copies:
		if is_instance_valid(n):
			n.queue_free()
	_check("same looks: a friend's projectile flies here as a copy of the same file that hurts nobody (their game does the hitting); a file from outside resources/ is ignored",
		copy_flew and (me == null or me.health == my_hp), [copies.size(), copy_flew])
	# One of yours is told to them as your move, and not a second time as an enemy's (they saw a pink ball beside it).
	var fired := []
	for mine: bool in [true, false]:
		var s = load("res://scripts/projectiles/shot.gd").new()
		s.def = load("res://resources/enemies/shots/bolt.tres")
		s.yours = mine
		net.foes._on_node_added(s)
		fired.append(net.foes._new.has(s))
		net.foes._new.erase(s)
		s.free()
	_check("same looks: a projectile of yours goes to your friends once, as yours; an enemy's goes as an enemy's", fired == [false, true], fired)
	# Sliding fast: sparks. Their sword swinging: the arc.
	pal.flags = 4 | 2
	pal.vel = Vector3(9, 0, 0)
	await _rope_feed(net, pal, 10)
	var sparks: bool = r._sparks.emitting
	pal.vel = Vector3.ZERO
	pal.flags = 4
	await _rope_feed(net, pal, 5)
	var sparks_off: bool = not r._sparks.emitting
	var blade: int = -1
	for i in W.count():
		if W.def(i).kind == 1:
			blade = i
	var arc := false
	var arc_fades := false
	var arc_off := INF
	if blade >= 0:
		net.tracks.file(5, 5, [net.tracks.now(), pal.pos, 0.0, 0.0, net.place(), 4, 0, blade, null])
		await _frames(2)
		r.act("swing")
		var of_it: Array = r._arcs._arcs.filter(func(a) -> bool: return a.node.visible)
		arc = r._arcs.drawn == 1 and of_it.size() == 1
		if arc:   # (it lies round their eyes, no further off than a cut goes)
			arc_off = (of_it[0].node.global_transform * of_it[0].mesh.get_aabb()).get_center().distance_to(r.eye())
		for i in 60:
			await process_frame
		arc_fades = r._arcs._arcs.all(func(a) -> bool: return not a.node.visible)
	_check("same looks: a friend sliding fast throws your slide sparks (stopping: none); their sword swing leaves the arc yours leaves in third person, where they are, and it goes away",
		sparks and sparks_off and arc and arc_off < player.sword.st.reach and arc_fades, [sparks, sparks_off, arc, arc_off, arc_fades])
	# Their dash leaves shapes of them behind, in their colour.
	pal.flags = 4 | RemotePlayer.F_DASH
	pal.vel = Vector3(-30, 0, 0)
	await _rope_feed(net, pal, 12)
	var left: int = r._left_behind.left
	var theirs: bool = r._left_behind._skin.get_shader_parameter(&"hot") == r.colour
	pal.flags = 4
	pal.vel = Vector3.ZERO
	await _rope_feed(net, pal, 40)
	var had_ghosts: int = r._left_behind._ghosts.size()
	var one_ghost = r._left_behind._ghosts[0].node if had_ghosts > 0 else null
	var coats := [0, 0]   # the paint on the coats in those shapes: all, and in their colour
	for g in r._left_behind._ghosts:
		var coat: Array = r._left_behind._coat_of(r.body)
		for i in coat.size():
			for s in coat[i].get_surface_override_material_count():
				coats[0] += int(coat[i].get_surface_override_material(s) != null)
				coats[1] += int(coat[i].get_surface_override_material(s) != null and g.parts[g.parts.size() - 1 - coat.size() + i].get_surface_override_material(s) == coat[i].get_surface_override_material(s))
	_check("same looks: the coats in the shapes a friend's dash leaves are in their colour too (seen with the comic look off)", coats[0] >= 4 and coats[1] == coats[0], coats)
	r.colour = Color.PINK
	r._paint()
	await _frames(2)
	_check("same looks: a friend's colour changes: the shapes their next dash leaves are made anew, coat and all", had_ghosts > 0 and r._left_behind._ghosts.is_empty() and not is_instance_valid(one_ghost), had_ghosts)
	_check_all("same looks: a friend's dash leaves shapes of them behind in their colour, and they go away", {"some": left >= 2, "their colour": theirs, "gone": r._left_behind._ghosts.all(func(g) -> bool: return not g.node.visible)}, {"left": left})
	await _friend_seen_checks(net, r, pal)
	root.get_node("Lab").set_value("Comic look", "comic_look", false)   # (he takes his coloured materials with him while the drawing still covers them. With no graphics card Godot looks for them once more, and says "material is null"; with one it knows)
	await _frames(2)
	net._drop_remote(5)
	await _frames(2)
	root.get_node("Lab").set_value("Comic look", "comic_look", null)
	net.smoothing = smooth0
	net.state = was[0]
	net.names = was[1]
	ground.queue_free()
	wall.queue_free()
	await _frames(3)


## What only shows in how a friend's place changes: he brakes, lands as hard as he came down at the end, falls to the floor when killed in the air; and your
## shots find his head wherever he has it.
func _friend_seen_checks(net, r, pal: Dictionary) -> void:
	var him = r.body
	var home: Vector3 = pal.pos
	# Out of a run he stops: he brakes. (Slowly: he doesn't.)
	pal.flags = 4
	var braked := {}
	for sudden: bool in [true, false]:
		pal.vel = Vector3(-12, 0, 0)
		await _rope_feed(net, pal, 30)
		var runs: bool = him._braked > 0.3
		if not sudden:
			for i in 40:
				pal.vel = Vector3(-12.0 + 0.3 * i, 0, 0)
				await _rope_feed(net, pal, 1)
		pal.vel = Vector3.ZERO
		await _rope_feed(net, pal, 12)
		braked[sudden] = runs and him._braked < 0.25
		await _rope_feed(net, pal, 30)
	_check("friend's moves: stopping dead out of a run he brakes, slowing down he doesn't", braked[true] and not braked[false], braked)
	# He comes down hard, or something catches him first.
	var hard := {}
	for caught: bool in [false, true]:
		pal.flags = 0
		pal.pos = home + Vector3.UP * 8.0
		pal.vel = Vector3.ZERO
		await _rope_feed(net, pal, 4)
		pal.vel = Vector3(0, -22, 0)
		await _rope_feed(net, pal, 14 if caught else 21)
		if caught:
			pal.vel = Vector3(0, -2, 0)
			await _rope_feed(net, pal, 25)
		pal.vel = Vector3.ZERO
		pal.flags = 4
		await _rope_feed(net, pal, 2)
		hard[caught] = him._landed_hard if him._landed < 0.2 else -1.0
		await _rope_feed(net, pal, 20)
	_check("friend's moves: he lands as hard as he came down at the end, not as fast as he once fell", hard[false] > 0.6 and hard[true] >= 0.0 and hard[true] < 0.1, hard)
	# Killed in the air: he falls to the floor.
	pal.flags = 0
	pal.pos = home + Vector3.UP * 5.0
	pal.flags2 = RemotePlayer.G_DEAD
	await _rope_feed(net, pal, 3)
	var high: float = him.head_at().y - home.y
	await _rope_feed(net, pal, 80)
	var low: float = him.head_at().y - home.y
	pal.flags2 = 0
	pal.pos = home
	pal.flags = 4
	await _rope_feed(net, pal, 20)
	_check("friend's moves: killed in the air he falls to the floor, and stands where he is when he's back", high > 4.0 and low < 1.3 and low > -0.3 and him.position.y == 0.0, [high, low, him.position.y])
	# Your shots find his head: from behind as he runs, and along a wall, where it's outside his capsule.
	r.set_hittable(true)
	var found := {}
	for way: String in ["stands", "runs", "wall"]:
		pal.flags = RemotePlayer.F_WALLRUN if way == "wall" else 4
		pal.vel = Vector3.ZERO if way == "stands" else Vector3(0, 0, -12)
		await _rope_feed(net, pal, 30)
		await physics_frame
		var at: Vector3 = him.head_at()
		var from: Vector3 = Vector3(at.x, at.y, at.z + 10.0)
		var hit: Dictionary = root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 0, -20), Layers.FRIEND))
		found[way] = not hit.is_empty() and hit.collider == r._hitbox and r.is_head(hit.position)
		found[way + ", metres beside"] = absf(at.x - r.global_position.x)
		var chest: Vector3 = Vector3(r.global_position.x, r.global_position.y + 1.0, at.z + 0.4)
		found[way + ": the chest isn't"] = not r.is_head(chest)
	pal.vel = Vector3.ZERO
	pal.flags = 4
	_check("friend's moves: a shot from behind at his head is a head hit, standing, running and along a wall", found.values().all(func(v) -> bool: return v is float or v) and found["wall, metres beside"] > 0.4, found)


## Parties (NetParty), on the host: invites, answers, joining through a partner, leaving, a game
## closing; who may hurt whom; and a friend's screen: the invite shows, the host's list is taken.
func _net_party_checks() -> void:
	var net = root.get_node("Net")
	var party = net.party
	var names_was: Dictionary = net.names.duplicate()
	var party_fire_was: bool = net.friendly_fire_party
	net.state = net.State.HOSTING
	var me: int = net._my_id()
	net.names = {me: "Me", 5: "Pal", 6: "Bud", 7: "Far"}
	party.reset()
	# You invite Pal, Pal says yes: a party of two. A stray answer (Bud was never asked) does nothing.
	party.invite(5)
	var waiting: bool = party._pending.has("%d>5" % me) and not party.in_party()
	party.take(6, ["answer", me, true])
	party.take(5, ["answer", me, true])
	var paired: bool = party.same(me, 5) and party.partner(5) and not party.partner(6) and party.in_party() \
		and party.partners() == [5] and not party.same(me, 6)
	# Your partner's box (top left) is the partner box scene, named and in the party colour.
	party._show_partners()
	var pbox: Control = party._boxes.get_child(0) if party._boxes.get_child_count() > 0 else null
	var box_ok: bool = party._ui.scene_file_path == "res://scenes/ui/net/party_hud.tscn" and pbox != null and pbox.visible \
		and pbox.scene_file_path == "res://scenes/ui/net/partner_box.tscn" and (pbox.get_node("Name") as Label).text.begins_with("Pal") \
		and (pbox.get_node("Name") as Label).get_theme_color("font_color") == party.MARK_COLOUR
	_check("party: a partner's box is the partner box scene, their name in the party colour", box_ok,
		[party._ui.scene_file_path, pbox.scene_file_path if pbox else null, (pbox.get_node("Name") as Label).text if pbox else null])
	# Partners can't hurt each other (unless the host's party switch is on); anyone else can be hurt.
	net.friendly_fire_party = false
	var safe: bool = not party.can_hit(5) and party.can_hit(6) and party.can_hit(7)
	net.friendly_fire_party = true
	var switch: bool = party.can_hit(5)
	net.friendly_fire_party = false
	# Pal invites Bud, Bud says yes: Bud is in the same party (Pal's, which is yours).
	party.take(5, ["invite", 6])
	party.take(6, ["answer", 5, true])
	var three: bool = party.partners() == [5, 6]
	# An answer after the time ran out does nothing; inviting a partner again does nothing.
	party.take(me, ["invite", 7])
	party._pending["%d>7" % me] = 0
	party.take(7, ["answer", me, true])
	party.invite(5)
	var late: bool = not party.same(me, 7) and not party._pending.has("%d>5" % me)
	# Bud leaves; then Pal's game closes: a party of one is no party.
	party.take(6, ["leave"])
	var two_left: bool = party.partners() == [5] and not party.party_of.has(6)
	party.peer_left(5)
	var gone: bool = not party.in_party() and party.party_of.is_empty()
	# No answer = no: an invite on someone's screen runs out by itself.
	party.take(me, ["invite", 7])
	var ran_out: bool = party._pending.has("%d>7" % me)
	party._pending["%d>7" % me] = 0
	party.tick(0.016)
	ran_out = ran_out and not party._pending.has("%d>7" % me)
	_check("party (host): an invite, a yes = a party; a stray, late or repeated answer does nothing; partners invite others in; leaving and a closed game shrink it; one left = no party; no answer runs out",
		waiting and paired and three and late and two_left and gone and ran_out, [waiting, paired, three, late, two_left, gone, ran_out])
	_check("party: partners can't hurt each other (the host's Lab switch can allow it), everyone else can be hurt", safe and switch, [safe, switch])
	# A friend's screen: the invite shows who asks; the host's list says who's in your party.
	net.state = net.State.JOINED
	party.reset()
	net.ask.clear()
	party.take(1, ["asked", 5, "Pal"])
	var asked: bool = net.ask.showing("party5") and net.ask._text.text.contains("Pal") and net.ask._panel.visible
	net.ask.answer(false)
	var my: int = net.my_id()
	var joins_before: int = party.joins
	party.take(1, ["roster", {my: 4, 5: 4, 6: 9}, {5: 80}])
	var listed: bool = party.partner(5) and not party.partner(6) and int(party.ping_of.get(5, 0)) == 80 and party.joins == joins_before + 1
	party.take(1, ["news", "Pal joined your party."])
	var news: bool = party._news.visible and party.told == "Pal joined your party."
	net.state = net.State.OFFLINE
	net.names = names_was
	net.friendly_fire_party = party_fire_was
	party.reset()
	net.ask.clear()
	_check("party (friend): the invite shows who asks (Y / N), the host's list says who your partners are and their ping, party news shows",
		asked and listed and news and not net.ask._panel.visible, [asked, listed, news])


## Kills (NetScore), on the host: the last player to land a hit within the window gets the kill,
## the others an assist; an old hit or no hit = a death with no killer; the table says who took
## out whom with what; the feed shows it; weapons are named by the hit's kind. A friend's screen
## takes the host's table. Online, Tab opens on the scoreboard; offline, on the Codex.
func _net_score_checks() -> void:
	var net = root.get_node("Net")
	var score = net.score
	var codex = root.get_node("Codex")
	var names_was: Dictionary = net.names.duplicate()
	net.state = net.State.HOSTING
	var me: int = net._my_id()
	net.names = {me: "Me", 5: "Pal", 6: "Bud", 7: "Far"}
	score.reset()
	# Pal hits Bud, then Far, then Pal again: Pal's kill (the last), Far's assist; Pal's own two hits count once.
	score.landed(5, 6, 30.0, "rifle")
	score.landed(7, 6, 30.0, "shotgun")
	score.landed(5, 6, 50.0, "sword")
	score.take(6, ["died", "Pal (sword)"])
	var named: bool = score.kills(5) == 1 and score.deaths(6) == 1 and score.assists(7) == 1 and score.assists(5) == 0 \
		and score.kills(7) == 0 and score.last_weapon == "sword" and score.last_feed.contains("Pal") and score.last_feed.contains("Bud")
	# A hit older than the window: no killer (a death all the same). No hits at all: the same.
	score.landed(6, 7, 40.0, "rifle")
	(score._recent[7] as Array)[0][1] = Time.get_ticks_msec() - int(score.KILL_WINDOW * 1000.0) - 100
	score._died(7, "lava")
	var stale: bool = score.deaths(7) == 1 and score.kills(6) == 0 and score.last_feed.contains("died") and score.last_feed.contains("lava")
	score._died(me, "charger")
	var alone: bool = score.deaths(me) == 1 and score.kills(5) == 1
	# Your own hit on yourself isn't a kill; a hit from someone who left gives nobody the kill.
	score.landed(6, 6, 90.0, "explosive")
	score.landed(9, 6, 90.0, "rifle")
	score._died(6, "explosive")
	var no_credit: bool = score.kills(6) == 0 and score.deaths(6) == 2 and not score.table.has(9)
	# The table: Pal is first; his story says whom, how often, with what.
	var first: bool = score.ranked()[0] == 5
	var story: String = score.details(5)
	var told: bool = story.contains("1 kill,") and story.contains("Bud x1") and story.contains("sword x1")
	var victim_story: bool = score.details(6).contains("Taken out by:  Pal x1")
	_check("kills (host): the last player to hit within %d s gets the kill, others an assist; old or no hits = a death with no killer; no kill for hurting yourself or for someone gone" % int(score.KILL_WINDOW),
		named and stale and alone and no_credit, [named, stale, alone, no_credit, score.table])
	_check("kills: best first; each player's story says whom they took out, who took them out, with what", first and told and victim_story, [first, story])
	var feed_shown: bool = score._feed.get_child_count() >= 3 and score.feed_lines >= 3
	# The weapon named on a hit: what's in hand, or the hit's kind; a projectile names its weapon.
	var pl = root.get_tree().get_first_node_in_group("player")
	var weapon_was: int = int(pl.arsenal.weapon)
	var W = load("res://scripts/weapons/weapons.gd")
	pl.arsenal.weapon = W.slot_of(&"rifle")
	var C = _combat()
	var names_seen: Array = []
	for kind: StringName in [&"hit", &"punch", &"slam", &"hook", &"parry"]:
		C.now.kind = kind
		names_seen.append(score.weapon_name())
	C.now.kind = &"hit"   # (a bomb you fired earlier: its weapon, whatever you hold now)
	C.now.weapon = W.def(W.slot_of(&"bomb_launcher"))
	names_seen.append(score.weapon_name())
	C.now.weapon = null
	for src: StringName in [&"punch", &"hook punch"]:   # (a punch says what it is)
		C.now.kind = &"punch"
		C.now.source = src
		names_seen.append(score.weapon_name())
	C.now.source = &""
	pl.arsenal.weapon = W.slot_of(&"sword")   # sword in hand: a cut and the sword's strike are the sword; a punch is still a punch
	for kind: StringName in [&"punch", &"hook"]:
		C.now.kind = kind
		names_seen.append(score.weapon_name())
	C.now.kind = &"punch"
	C.now.source = &"punch"
	names_seen.append(score.weapon_name())
	C.now.source = &""
	C.now.kind = &""
	pl.arsenal.weapon = weapon_was
	var weapons_ok: bool = names_seen == ["assault rifle", "punch", "slam", "punch", "parried shot", "bomb launcher", "punch", "hook punch", "sword", "sword", "punch"]
	_check("kills: the weapon is named (gun in hand, slam, parried shot, a bomb fired earlier, a punch or hook punch whatever you hold, the sword's cuts and strikes), and the kill feed shows each kill", weapons_ok and feed_shown, [names_seen, feed_shown])
	# Online, Tab shows the scoreboard over the game (nothing paused, everyone listed); Tab again
	# hides it; the pause menu opening hides it too. Tab never opens the Codex.
	var screen = score.screen
	var tab := InputEventKey.new()
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	screen._input(tab)
	codex._input(tab)
	await _frames(2)
	var row0: Node = screen.board._rows.get_child(0) if screen.board.row_count() > 0 else null
	_check("scoreboard: the screen and the board are their scenes, each player a score row scene",
		screen.scene_file_path == "res://scenes/ui/net/score_screen.tscn" and screen.board.scene_file_path == "res://scenes/ui/net/scoreboard.tscn" \
		and row0 != null and row0.scene_file_path == "res://scenes/ui/net/score_row.tscn" and row0.get_node("%Cols/Name").text != "Name", [screen.scene_file_path, row0.scene_file_path if row0 else null])
	var board_first: bool = screen.is_open and screen._panel.visible and screen.board.row_count() == 4 and not net.holding() and not paused \
		and not codex.is_open and (screen._panel.get_theme_stylebox("panel") as StyleBoxFlat).bg_color.a < 0.8
	screen._input(tab)
	var flips: bool = not screen.is_open and not screen._panel.visible
	screen._input(tab)
	var pause = root.get_node("Pause")
	pause.set_open(true)
	await _frames(2)
	flips = flips and not screen.is_open
	pause.set_open(false)
	await _frames(1)
	# A friend's screen: the host's table is taken as it is.
	net.state = net.State.JOINED
	var t: Dictionary = score.table.duplicate(true)
	score.reset()
	score.take(1, ["table", t])
	score.take(1, ["kill", 5, 6, "rifle", [7], ""])
	var friend_ok: bool = score.kills(5) == 1 and score.deaths(6) == 2 and score.feed_lines >= 4
	score.take(5, ["died", "x"])   # (only the host referees)
	friend_ok = friend_ok and score.deaths(5) == 0
	net.state = net.State.OFFLINE
	screen._input(tab)   # offline, Tab does nothing (the Codex is in the pause menu)
	codex._input(tab)
	await _frames(2)
	var offline_codex: bool = not screen.is_open and not codex.is_open
	net.names = names_was
	score.reset()
	_check("scoreboard: online Tab shows it over the game (see-through, nothing paused, everyone listed), Tab or the pause menu hides it; Tab never opens the Codex, offline Tab does nothing; a friend takes the host's table, only the host referees",
		board_first and flips and offline_codex and friend_ok, [board_first, flips, offline_codex, friend_ok])


## Dying online in the hub (NetDeath): down a few seconds, the screen names who did it and the
## view turns to them, back at a safe spot away from them, protected until you shoot; the others
## see you lying there, then blinking, and can't hit you meanwhile. The killer's kill marker and
## "You took out NAME". A player's hit marks the side it came from.
func _net_death_checks() -> void:
	var net = root.get_node("Net")
	var lab = root.get_node("Lab")
	var death = net.death
	var hud = root.get_tree().get_first_node_in_group("hud")
	var pl = root.get_tree().get_first_node_in_group("player")
	var ND = load("res://scripts/net/net_death.gd")
	var RP = load("res://scripts/net/remote_player.gd")
	# The spot: far enough from the killer first, then the farthest from any threat.
	var spots: Array[Vector3] = [Vector3(0, 0, 0), Vector3(10, 0, 0), Vector3(80, 0, 0), Vector3(-80, 0, 0)]
	var threats: Array[Vector3] = [Vector3(5, 0, 0), Vector3(-75, 0, 0)]
	var picks := {}
	for i in 20:
		picks[ND.choose(spots, threats, Vector3(5, 0, 0))] = true
	var far_pick: bool = picks.keys() == [Vector3(80, 0, 0)]
	var none_far: Vector3 = ND.choose([Vector3(1, 0, 0), Vector3(2, 0, 0)] as Array[Vector3], [] as Array[Vector3], Vector3.ZERO)
	_check("respawn spot: away from the one who took you out (30 m+), then the farthest from players and enemies; nowhere far = still somewhere",
		far_pick and none_far.x > 0.0, [picks.keys(), none_far])
	# A level with two spots; the killer stands by one of them.
	var names_was: Dictionary = net.names.duplicate()
	var rules_was: Array = net._rules.duplicate()
	var delay_was: float = net.respawn_delay
	var safe_was: float = net.spawn_protection
	net.state = net.State.HOSTING
	var me: int = net._my_id()
	net.names = {me: "Me", 5: "Pal"}
	net._rules = [true, true, false]
	lab.set_value("Online", "respawn_delay", 1.0)
	lab.set_value("Online", "spawn_protection", 2.0)
	var knobs: bool = is_equal_approx(net.respawn_delay, 1.0) and is_equal_approx(net.spawn_protection, 2.0)
	var level_src := GDScript.new()
	level_src.source_code = "extends Node\nfunc respawn_spots() -> Array[Vector3]:\n\treturn [Vector3(60, 0.5, 60), Vector3(-60, 0.5, -60)]\n"
	level_src.reload()
	var level := Node.new()
	level.set_script(level_src)
	var other_levels: Array = root.get_tree().get_nodes_in_group("respawn_spots")   # (only ours counts here)
	for l: Node in other_levels:
		l.remove_from_group("respawn_spots")
	level.add_to_group("respawn_spots")
	current_scene.add_child(level)
	var pal = _fake_friend(Vector3(58, 0.5, 58))[0]
	net.remotes[5] = pal
	pal.visible = true
	var at_was: Vector3 = pl.global_position
	var invulnerable_was: bool = pl.invulnerable
	pl.invulnerable = false
	var cam_was: Transform3D = pl.camera.transform
	pl.health = 0.0
	pl.grapple.state = pl.grapple.HOOKED   # (hanging on your hook, and on Pal's rope, when it happens)
	net.rope.hauler = 5
	death.die(pl, "Pal (rifle)")
	var let_go: bool = pl.grapple.state != pl.grapple.HOOKED and net.rope.hauler == 0
	death.killed_by(5, "rifle")
	var down_now: bool = let_go and death.dead and pl.process_mode == Node.PROCESS_MODE_DISABLED and death._title.text == "Pal took you out" \
		and death._sub.text == "rifle" and death._shade.visible and (_frame().flags_of(pl)[1] & RP.G_DEAD) != 0
	for i in 30:
		death.tick(0.02)
	var fell: bool = pl.camera.transform.origin.y < cam_was.origin.y - 0.8 and death.looked >= 1
	for i in 30:
		death.tick(0.02)
	var back: bool = not death.dead and pl.health == pl.max_health and pl.process_mode == Node.PROCESS_MODE_INHERIT \
		and pl.global_position.distance_to(Vector3(-60, 0.6, -60)) < 0.5 and not death._shade.visible and pl.camera.transform.is_equal_approx(cam_was)
	var safe: bool = death.protected() and pl.is_spared() and (_frame().flags_of(pl)[1] & RP.G_SAFE) != 0
	pl.gun.tell_used(pl.arsenal.def(), &"fire")   # shooting ends it (what every shot tells the holder: used)
	var ended: bool = not death.protected() and not pl.is_spared() and (_frame().flags_of(pl)[1] & RP.G_SAFE) == 0
	# A friend's game goes by the host's times (sent with the friendly fire switches); junk is refused.
	net.state = net.State.JOINED
	var rules_before: Array = net._rules.duplicate()
	net._on_received(1, [net.Msg.RULES, true, false, false, 6.0, 1.5])
	var hosts_times: bool = is_equal_approx(net.respawn_delay_here(), 6.0) and is_equal_approx(net.spawn_protection_here(), 1.5)
	net._on_received(1, [net.Msg.RULES, true, false, false, "x", 1.5])
	net._on_received(7, [net.Msg.RULES, true, false, false, 9.0, 0.0])   # (not the host)
	hosts_times = hosts_times and is_equal_approx(net.respawn_delay_here(), 6.0)
	net._rules = rules_before
	net.state = net.State.HOSTING
	hosts_times = hosts_times and is_equal_approx(net.respawn_delay_here(), 1.0)   # (the host goes by its own Lab)
	_check("dying online: your hook and anyone's rope on you let go; down (can't move), the screen names who and with what, the view drops and turns to them; back after the delay (the host's Lab counts for everyone) at the spot away from them, full health",
		knobs and down_now and fell and back and hosts_times, [knobs, down_now, fell, back, hosts_times, pl.global_position, death.last_spot])
	_check("spawn protection: on when you come back (the others are told), and your first shot ends it", safe and ended, [safe, ended])
	net.remotes.erase(5)   # (Net's frame would drop a friend with no updates: keep this one to ourselves from here)
	# The others' view of you: lying there, then blinking; neither can be hit.
	pal.flags2 = RP.G_DEAD
	var dead_off: bool = pal.out_of_it()
	await _frames(60)
	var lying: bool = pal.body.head_at().y < pal.global_position.y + 1.0 and not pal._tag.visible   # (on his knees, folded over)
	pal.flags2 = RP.G_SAFE
	var blinks := {}
	for i in 12:   # (real time: a blink is 0.24 s)
		await root.get_tree().create_timer(0.03).timeout
		await _frames(1)
		blinks[pal.body.visible] = true
	var safe_off: bool = pal.out_of_it() and blinks.size() == 2
	pal.flags2 = 0
	var hittable_again: bool = not pal.out_of_it()
	_check("a dead player lies there (no DOWN tag), a protected one blinks; neither can be hit; then they can", dead_off and lying and safe_off and hittable_again,
		[dead_off, lying, safe_off, hittable_again])
	# The killer: the kill marker and sound (not counted as popped), and "You took out Pal".
	var popped_was: int = hud.counters.kills
	var took_was: int = death.took_out
	death.you_took_out(5)
	var marker: bool = hud.hit_marker.last.killed and hud.hit_marker.flash.left > 0.0 and hud.counters.kills == popped_was and death._pop.visible and death._pop.text == "You took out Pal" and death.took_out == took_was + 1
	# A player's hit marks the side it came from (the damage marker points at them).
	pl.global_position = Vector3(0, 0.5, 0)
	var cracks_were: bool = hud.threat_ring.hit_cracks
	hud.threat_ring.hit_cracks = true
	var marks_was: int = hud.threat_ring.cracks.size()
	pl.invulnerable = false
	var boss_ff_was: bool = net.friendly_fire_bosses
	net.friendly_fire_bosses = true   # (this scene has a boss in it: let the hit land)
	net._take_friend_hit(5, 5.0, Vector3(0, 0.5, 0) - Vector3(30, 0.5, 0), "rifle")
	var side: bool = pl.last_hurt_from.is_equal_approx(Vector3(1, 0, 0)) and hud.threat_ring.cracks.size() >= mini(marks_was + 1, 6)
	hud.threat_ring.hit_cracks = cracks_were
	net.friendly_fire_bosses = boss_ff_was
	_check("the killer gets the kill marker (not counted as popped) and \"You took out NAME\"; a player's hit marks the side it came from",
		marker and side, [marker, side, pl.last_hurt_from])
	# A player's hook punch that lands staggers you: hands off, no moving (a small shove, then
	# a stop), the view reels, for hook_stagger_player s, then you're back; a plain punch doesn't.
	# The others see stars on you (G_STAGGER). Your punch on a player your rope is on (or just
	# was) is a hook punch, once.
	pl.health = pl.max_health
	net.friendly_fire_bosses = true
	net._take_friend_hit(5, 5.0, Vector3(0, 0.5, 0) - Vector3(30, 0.5, 0), "punch")
	var plain_no: bool = pl.stagger_left == 0.0
	net._take_friend_hit(5, 15.0, Vector3(0, 0.5, 0) - Vector3(30, 0.5, 0), "hook punch")
	var reels: bool = absf(pl.stagger_left - pl.grapple.hook_stagger_player) < 0.05 and pl.gun.process_mode == Node.PROCESS_MODE_DISABLED
	var flagged: bool = int(_frame().flags_of(pl)[1]) & RP.G_STAGGER != 0
	pl.velocity = Vector3.ZERO   # (the punches' shove aside: does walking move you?)
	var at0: Vector3 = pl.global_position
	Input.action_press("move_forward")
	await _frames(20)
	var rolled: bool = absf(pl.head.rotation.z) > 0.0
	var moved: float = Vector2(pl.global_position.x - at0.x, pl.global_position.z - at0.z).length()
	Input.action_release("move_forward")
	await _frames(30)
	var came_round: bool = pl.stagger_left == 0.0 and pl.gun.process_mode == Node.PROCESS_MODE_INHERIT
	net.friendly_fire_bosses = boss_ff_was
	pal.flags2 = RP.G_STAGGER
	await _frames(3)
	var stars: bool = pal._stars != null and pal._stars.visible
	pal.flags2 = 0
	await _frames(2)
	var stars_off: bool = not pal._stars.visible
	var g = pl.grapple
	g._punch_pal = pal
	g._punch_t = 0.3
	var counts: bool = g.hook_punch_ready(pal)
	g.consume_hook_punch()
	var once: bool = not g.hook_punch_ready(pal)
	_check("a player's hook punch staggers you (hands off, you stop, the view reels, then back); a plain punch doesn't; the others see stars on you; your punch on a player your rope is on is a hook punch, once",
		plain_no and reels and flagged and rolled and moved < 0.05 and came_round and stars and stars_off and counts and once,
		[plain_no, reels, flagged, rolled, moved, came_round, stars, stars_off, counts, once])
	pal.queue_free()
	level.queue_free()
	for l: Node in other_levels:
		l.add_to_group("respawn_spots")
	pl.invulnerable = invulnerable_was
	death.reset()
	pl.health = pl.max_health
	pl.global_position = at_was
	lab.set_value("Online", "respawn_delay", delay_was)
	lab.set_value("Online", "spawn_protection", safe_was)
	net._rules = rules_was
	net.names = names_was
	net.state = net.State.OFFLINE


## Weapon damage is tuned for fights between players: the numbers meet their targets (perfect
## aim, 100 health), head hits take the weapon's own head bonus (players and enemies alike),
## and online the host's fight numbers count on a friend's game (held, never saved, gone on leaving).
func _pvp_damage_checks() -> void:
	var pl = root.get_tree().get_first_node_in_group("player")
	var gun = pl.gun
	var W = load("res://scripts/weapons/weapons.gd")
	var C = _combat()
	var T = load("res://scripts/combat/time_to_kill.gd")
	var hp: float = pl.max_health / C.your_health_per_damage   # (a player's health in your hits: a hit on a player counts in health)
	var rifle = gun.stats_of(W.slot_of(&"rifle"))
	var shotgun = gun.stats_of(W.slot_of(&"shotgun"))
	var rail = gun.stats_of(W.slot_of(&"rail"))
	# The targets: rifle faster to the head than the body; shotgun never one shot to the body
	# (point blank included) but a point-blank head blast is; rail: a full charge to the head
	# kills, to the body it doesn't; a hook punch doesn't one-shot.
	var rifle_n: int = T.hits(rifle.damage, hp)
	var rifle_s: float = T.seconds(rifle_n, 1.0 / rifle.fire_rate)
	var rifle_head_s: float = T.seconds(T.hits(rifle.damage * rifle.head_mult, hp), 1.0 / rifle.fire_rate)
	var blast: float = shotgun.damage * shotgun.pellets
	var shotgun_ok: bool = blast * shotgun.close_mult < hp and blast * shotgun.close_mult * shotgun.head_mult >= hp and blast >= hp * 0.5
	var rail_ok: bool = rail.damage < hp and rail.damage * rail.head_mult >= hp
	var sword = pl.sword
	var hook: float = pl.fist.damage * pl.grapple.hook_punch_mult
	var targets: bool = rifle_head_s < rifle_s and shotgun_ok and rail_ok and hook < hp
	var readouts: bool = rifle.lab_readout().contains("hits") and sword.st.lab_readout().contains("slashes") and pl.fist.lab_readout().contains("hook punch")
	_check("pvp damage: rifle %.2f s body / %.2f s head; shotgun 2 to the body (point blank too), 1 to the head point blank; rail: a full charge kills to the head only; a hook punch doesn't one-shot; the Lab shows each one's time to kill" % [rifle_s, rifle_head_s],
		targets and readouts, [rifle_s, rifle_head_s, shotgun_ok, rail_ok, hook, readouts])
	# Head hits: the weapon's bonus, on a player (their helmet, wherever their pose puts it) and an enemy.
	var net = root.get_node("Net")
	var state_was = net.state
	var ff_was: bool = net.friendly_fire
	net.state = net.State.HOSTING
	net.friendly_fire = true
	var pal: Array = _fake_friend(pl.global_position + Vector3(0, 0, -6))
	var r = pal[0]
	net.remotes.erase(5)   # (Net's drawing would free it)
	await _frames(2)
	var helmet: Vector3 = r.body.head_at()
	var head_at: Vector3 = Vector3(helmet.x, helmet.y, helmet.z + 0.4)   # (on the hit capsule's skin)
	var belly_at: Vector3 = r.global_position + Vector3(0, 0.9, 0.4)
	C.now.head_mult = rifle.head_mult
	var head_hit = r.take_hit(rifle.damage, head_at)
	var body_hit = r.take_hit(rifle.damage, belly_at)
	C.now.head_mult = 1.0
	var no_bonus = r.take_hit(rifle.damage, head_at)   # (a sword cut, a slam: no head bonus)
	var on_players: bool = head_hit.crit and is_equal_approx(head_hit.damage, rifle.damage * C.your_health_per_damage * rifle.head_mult) \
		and not body_hit.crit and is_equal_approx(body_hit.damage, rifle.damage * C.your_health_per_damage) and not no_bonus.crit and is_equal_approx(no_bonus.damage, rifle.damage * C.your_health_per_damage)
	# Their guard: a block, a perfect guard and a break play here (sound and sparks); junk doesn't.
	net.remotes[5] = r
	r.visible = true
	var seen0: int = net.blocks_seen
	for ev: Array in [["block", ["shot"]], ["block", ["perfect"]], ["guard_break", []], ["block", ["nonsense"]], ["block", [7]]]:
		net.moves.show(5, "held", ["sword", ev[0]] + ev[1])
	var guard_shown: bool = net.blocks_seen - seen0 == 3
	net.remotes.erase(5)
	_check("pvp damage: a friend's guard blocking, perfect guards and breaking play on your screen (sound and sparks), so you know you hit a guard",
		guard_shown, net.blocks_seen - seen0)
	r.queue_free()
	var dm = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	current_scene.add_child(dm)
	dm.global_position = pl.global_position + Vector3(4, 0, -4)
	await _frames(2)
	var top: Vector3 = dm.global_position + Vector3.UP * (dm.visual.position.y + dm.head_height + 0.1)
	C.now.head_mult = rail.head_mult
	var e_head = dm.take_hit(5.0, top)
	C.now.head_mult = 1.0
	var e_flat = dm.take_hit(5.0, top)
	var on_enemies: bool = e_head.crit and is_equal_approx(e_head.damage, 5.0 * rail.head_mult) and not e_flat.crit and is_equal_approx(e_flat.damage, 5.0)
	dm.queue_free()
	_check("pvp damage: a head hit takes the weapon's head bonus, on a player (their helmet) and on an enemy; a body hit or a weapon without one doesn't",
		on_players and on_enemies, [head_hit.crit, head_hit.damage, body_hit.crit, no_bonus.crit, e_head.crit, e_head.damage, e_flat.crit])
	# The host's fight numbers on a friend's game: held over their own, never saved, gone on leaving.
	var lab = root.get_node("Lab")
	var mine: Dictionary = net.tuning.values()
	var has_all: bool = mine.has("Assault rifle/damage") and mine.has("Sword/damage") and mine.has("Melee/damage") and mine.has("Player/max_health") \
		and not mine.keys().any(func(k: String) -> bool: return k.begins_with("Targets/") or k.begins_with("Boss/"))
	net.state = net.State.JOINED
	lab.set_value("Assault rifle", "damage", 99.0)   # (their own tweak)
	net.tuning.take(1, [net.Msg.TUNING, {"Assault rifle/damage": 12.0, "Sword/damage": 30.0, "Assault rifle/crosshair": 2, "Targets/max_health": 1.0, "Assault rifle/head_mult": "x"}])
	var held: bool = is_equal_approx(rifle.damage, 12.0) and is_equal_approx(sword.st.damage, 30.0) and lab.held("Assault rifle", "damage") \
		and not lab.held("Assault rifle", "crosshair") and not lab.held("Assault rifle", "head_mult") and float(lab._overrides["Assault rifle"]["damage"]) == 99.0
	lab.set_value("Assault rifle", "damage", 50.0)   # (tweaking it while in their game: theirs still counts)
	var theirs_win: bool = is_equal_approx(rifle.damage, 12.0)
	net.tuning.take(7, [net.Msg.TUNING, {"Assault rifle/damage": 500.0}])   # (not the host)
	theirs_win = theirs_win and is_equal_approx(rifle.damage, 12.0)
	net.tuning.reset()   # (leaving)
	var mine_again: bool = is_equal_approx(rifle.damage, 50.0) and not lab.held("Assault rifle", "damage")
	lab.set_value("Assault rifle", "damage", null)
	var defaults_back: bool = is_equal_approx(rifle.damage, float(mine["Assault rifle/damage"])) and is_equal_approx(sword.st.damage, float(mine["Sword/damage"]))
	net.state = state_was
	net.friendly_fire = ff_was
	_check("pvp damage: online the host's fight numbers count on a friend's game (held over their own tweaks, never saved; only fight knobs, only from the host); leaving gives theirs back",
		has_all and held and theirs_win and mine_again and defaults_back, [has_all, held, theirs_win, mine_again, defaults_back])


## The scale a weapon's model is built at in your hands (in case a model is scaled).
func _built_scale(d) -> Vector3:
	var m: Node3D = d.hands_model.instantiate()
	var s := m.scale
	m.free()
	return s


## The yes / no box (NetAsk: party invites, door invites): one at a time, the next waits its
## turn; the same key replaces the old one (not answered); Y says yes, N no; no answer = no.
func _net_ask_checks() -> void:
	var ask = root.get_node("Net").ask
	ask.clear()
	var got := {}
	ask.ask("a", "first", 5.0, func(y: bool) -> void: got["a"] = y)
	ask.ask("b", "second", 5.0, func(y: bool) -> void: got["b"] = y)
	var waits: bool = ask.showing("a") and not ask.showing("b") and ask._text.text == "first"
	ask.ask("a", "first again", 5.0, func(y: bool) -> void: got["a2"] = y)   # (the old "a" goes, unanswered; the new one waits behind "b")
	var replaced: bool = ask.showing("b") and not got.has("a")
	for key: Key in [KEY_Y, KEY_N]:
		for down: bool in [true, false]:
			var e := InputEventKey.new()
			e.physical_keycode = key
			e.pressed = down
			Input.parse_input_event(e)
			await process_frame
	var keys: bool = got.get("b") == true and got.get("a2") == false and not got.has("a")
	ask.ask("c", "quick", 0.1, func(y: bool) -> void: got["c"] = y)
	var shown_c: bool = ask.showing("c")
	await _frames(15)   # (a quarter second: its tenth ran out)
	var timed_out: bool = got.get("c") == false and ask.shown_key() == "" and not ask._panel.visible
	# The box is its scene; its keys are the input map's: rebind yes to J and the box says J, and J answers yes.
	var yes_was := InputMap.action_get_events("ask_yes")
	InputMap.action_erase_events("ask_yes")
	var j := InputEventKey.new()
	j.physical_keycode = KEY_J
	InputMap.action_add_event("ask_yes", j)
	ask.ask("d", "rebound", 5.0, func(y: bool) -> void: got["d"] = y)
	var says_j: bool = (ask._ui.get_node("%Yes") as Label).text.begins_with("J ")
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_J
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame
	InputMap.action_erase_events("ask_yes")
	for ev in yes_was:
		InputMap.action_add_event("ask_yes", ev)
	_check("ask box: it is its scene; its keys come from the input map (rebound yes = J: it says J, J answers yes)",
		ask._ui.scene_file_path == "res://scenes/ui/net/ask_box.tscn" and says_j and got.get("d") == true, [ask._ui.scene_file_path, (ask._ui.get_node("%Yes") as Label).text, got.get("d")])
	ask.clear()
	_check("ask box: one at a time (the next waits), the same key replaces the old one unanswered, Y = yes, N = no, no answer in time = no",
		waits and replaced and keys and shown_c and timed_out, [waits, replaced, keys, shown_c, timed_out, got])


## Esc > PLAYERS (OnlinePlayers): one row per player (name, party, ping, K/D/A); the rows are
## rebuilt only when something changes; its menu invites (a yes: "your party" on both rows),
## then offers Leave instead, which ends it; Show stats opens a player's story.
func _online_players_checks() -> void:
	var net = root.get_node("Net")
	var party = net.party
	var names_was: Dictionary = net.names.duplicate()
	var state_was = net.state
	net.state = net.State.HOSTING
	var me: int = net._my_id()
	net.names = {me: "Me", 5: "Pal", 6: "Bud"}
	party.reset()
	var page = load("res://scenes/ui/net/online_players.tscn").instantiate()
	root.add_child(page)
	page.refresh()
	var rows: bool = page.row_count() == 3 and page._rows.get_children().all(func(b) -> bool: return b.scene_file_path == "res://scenes/ui/net/player_row.tscn")
	var first: Array = page._rows.get_children()
	page._refresh_left = 0.0
	page.refresh()
	var kept: bool = page._rows.get_children() == first   # (nothing changed: not rebuilt)
	var party_of := func(id: int) -> String:
		for b in page._rows.get_children():
			if b.name == "Player%d" % id and not b.is_queued_for_deletion():
				return b.get_child(0).get_child(1).text
		return "?"
	page.open_menu(5, Vector2.ZERO)
	var offers_invite: bool = page._menu.get_item_index(1) >= 0 and page._menu.get_item_index(2) < 0
	page._menu.hide()
	page._on_menu(1)
	var invited: bool = party._pending.has("%d>5" % me)
	party.take(5, ["answer", me, true])
	page.refresh()
	await process_frame
	var together: bool = party_of.call(5) == "your party" and party_of.call(me) == "your party" and party_of.call(6) == "" and page.row_count() == 3
	page.open_menu(5, Vector2.ZERO)
	var offers_leave: bool = page._menu.get_item_index(2) >= 0 and page._menu.get_item_index(1) < 0
	page._menu.hide()
	page._on_menu(2)
	await process_frame
	var left: bool = not party.in_party() and party_of.call(5) == ""
	page._on_menu(3)   # (Show stats: about the player the menu was last opened for, Pal)
	var stats: bool = page.details.visible
	page.queue_free()
	party.reset()
	net.names = names_was
	net.state = state_was
	_check("players page: a row per player, rebuilt only on a change; its menu invites (a yes: \"your party\" on both rows), then offers Leave, which ends it; Show stats opens their story",
		rows and kept and offers_invite and invited and together and offers_leave and left and stats, [rows, kept, offers_invite, invited, together, offers_leave, left, stats])


## Junk from a friend's game (a bad build, a cheat, a packet cut short) never breaks yours:
## every message kind, and every sub-kind the online parts read (found in their source, so new
## ones are covered by themselves), fed broken payloads as the host and as a joiner. Any script
## error fails the run (the runner counts them); here: still in the same place, the player whole.
func _net_junk_checks(player: Node) -> void:
	var net = root.get_node("Net")
	var scene := root.get_tree().current_scene
	var kinds := {}   # every "kind": a match in the online code reads
	var rx := RegEx.create_from_string("^\\t+((?:\"[a-z_0-9]+\"(?:, )?)+):")
	var files := ["res://scripts/autoload/net.gd"]
	for f: String in DirAccess.get_files_at("res://scripts/net"):
		if f.ends_with(".gd"):
			files.append("res://scripts/net/" + f)
	for path: String in files:
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			var hit := rx.search(line)
			if hit != null:
				for s: String in hit.get_string(1).split(", "):
					kinds[s.trim_prefix("\"").trim_suffix("\"")] = true
	var junk: Array = [null, 0, -1, 7, 99999, 1.5, NAN, INF, "", "x", true, Vector3.ZERO, Vector3(INF, 0, 0), [], [1, "a"], {}, {"a/b": 1}, PackedByteArray([1, 2, 3])]
	var tails: Array = [[]]
	for j in junk:
		tails.append([j, j, j, j, j, j, j, j])
	tails.append(junk.duplicate())
	var me: int = net._my_id()
	var sent := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7   # (the same junk every run)
	var pool: Array = junk + [3, 12, 250, "a", "door", false, Vector3.ONE, 0.25, [5], [Vector3.ZERO]]
	for as_host: bool in [true, false]:
		for k in net.Msg.size():
			var payloads: Array = []
			for t: Array in tails:
				payloads.append([k] + t)
				payloads.append([k, t])
			for s: String in kinds:   # (and random mixes: deeper shapes, where only some entries are wrong)
				for r in 6:
					var t: Array = []
					for i in rng.randi_range(1, 9):
						t.append(pool[rng.randi() % pool.size()])
					payloads.append([k, s] + t)
					payloads.append([k, [s] + t])
					payloads.append([k, rng.randi_range(0, 20), s, t])
			for s: String in kinds:
				for t: Array in [tails[0], tails[3], tails[10], tails[tails.size() - 1]]:
					payloads.append([k, s] + t)
					payloads.append([k, [s] + t])
					payloads.append([k, 0, s, t])
					payloads.append([k, 0, [s] + t])
			for m: Array in payloads:
				net.state = net.State.HOSTING if as_host else net.State.JOINED
				net.names = {me: "Me", 5: "Pal"} if as_host else {1: "Host", me: "Me"}
				net._on_received(5 if as_host else 1, m)
				sent += 1
		await process_frame
	net.leave()
	for id in net.foes.shots.keys():
		if is_instance_valid(net.foes.shots[id]):
			net.foes.shots[id].queue_free()
	net.foes.shots.clear()
	await _frames(2)
	var still_here: bool = root.get_tree().current_scene == scene and is_instance_valid(player) and player.health > 0.0
	_check("net: junk never breaks a game (%d messages: every kind x %d sub-kinds the online code reads, broken payloads, as host and as joiner)" % [sent, kinds.size()],
		still_here and kinds.size() > 30 and sent > 10000, [still_here, kinds.size(), sent])


## Moves say their own flags (Ability.state_flags / net_flags / charges_readout): a dash shows to
## friends (the dash flag in your update) and on your HUD panel (its pips redraw when one is spent).
func _move_flags_checks(player, hud) -> void:
	var net = root.get_node("Net")
	var RP = load("res://scripts/net/remote_player.gd")
	var dash = player.dash
	var keep: float = dash.charges
	dash.charges = float(dash.max_charges())
	var panel_full: Array = hud.panel._state()
	var still: bool = int(_frame().flags_of(player)[0]) & RP.F_DASH == 0
	dash._timer = 0.2   # (mid-dash)
	var dashing: bool = int(_frame().flags_of(player)[0]) & RP.F_DASH != 0
	dash._timer = 0.0
	dash.charges = maxf(dash.charges - 1.0, 0.0)
	var redraws: bool = hud.panel._state() != panel_full
	dash.charges = keep
	_check("moves say their own flags: a dash is in your update to friends while it lasts; a spent charge redraws the HUD panel's pips",
		still and dashing and redraws, [still, dashing, redraws])


## The hunter as friends see him (ThirdPersonFigure), without the online part: every weapon in every pose. His hands are on it,
## his wrists bend no further than wrists do, a gun points where he looks.
func _friend_body_checks() -> void:
	var RP = load("res://scripts/net/remote_player.gd")
	var W = load("res://scripts/weapons/weapons.gd")
	var body = ThirdPersonBody.FIGURE.instantiate()
	root.add_child(body)
	body.fresh()
	body.global_position = Vector3(1500, 300, 0)
	var poses := {
		"standing": {}, "running": {velocity = Vector3(0, 0, -15)}, "running sideways": {velocity = Vector3(12, 0, 0)}, "running back": {velocity = Vector3(0, 0, 9)},
		"aiming": {aim = 1.0}, "looking up": {pitch = 0.9}, "looking down": {pitch = -0.9}, "crouched": {low = true},
		"sliding": {low = true, sliding = true, velocity = Vector3(0, 0, -14)}, "in the air": {on_floor = false, velocity = Vector3(0, 5, -8)},
		"on a wall": {on_floor = false, wall = 1.0, velocity = Vector3(0, 0, -13)}, "dashing": {dash = 1.0, velocity = Vector3(0, 0, -25)},
		"on the rope": {on_floor = false, rope = Vector3(1497, 307, -9)}, "guarding": {guard = true}, "drinking": {drinking = true}, "climbing": {on_floor = false, mantle = true},
		"slamming": {on_floor = false, slamming = true, velocity = Vector3(0, -40, 0)}, "pulled by the hook": {on_floor = false, pulled = true, rope = Vector3(1497, 307, -9), velocity = Vector3(0, 6, -20)},
		"lying": {lying = true}, "crawling": {lying = true, crawls = true, crawl = 1.2}}
	var through := []
	var bent := []
	var off := []
	var astray := []
	var tried := 0
	var guard_tip := Vector3.ZERO
	var rest_tip := Vector3.ZERO
	var blade = null
	for slot in range(-1, W.count()):
		var d = W.def(slot) if slot >= 0 else null
		var m = d.make_friend_model(null) if d != null else null
		if m != null:
			body.held.add_child(m)
		body.hold(d, m)
		for pose: String in poses:
			var s := ThirdPersonFigure.Doing.new()
			for key: String in poses[pose]:
				s.set(key, poses[pose][key])
			for i in 40:
				body.stand(s, 0.02)
				if m != null:
					m.show_state(0.02, 0.0, false)
				body.reach(0.02)
			tried += 1
			var name: String = "%s, %s" % [d.id if d != null else &"nothing", pose]
			if maxf(body.bend_over[0], body.bend_over[1]) > 9.0:
				bent.append([name, body.bend_over.duplicate()])
			if maxf(body.falls_short[0], body.falls_short[1]) > 0.01:
				off.append([name, "short", body.falls_short.duplicate()])
			for i in 2:
				var deep: float = body.arm_in_body(i, body.bones.get_bone_pose_position(4 + i * 2), body.bones.get_bone_pose_position(5 + i * 2), body.hands[i].position)
				if deep > (0.08 if s.sliding else 0.03):   # (leaning back in a slide his elbow is against his side, under his coat)
					through.append([name, "left" if i == 1 else "right", deep])
			if m == null:
				continue
			for i in 2:   # (where the hand closes, against where the weapon says it's held)
				var at = m.friend_hand(i == 1)
				if i == 1 and (at == null or not at.is_visible_in_tree() or body._hand_for[1] != &"held"):
					continue
				for hand: Node3D in body.hands[i].get_children():
					if hand.visible and (hand.get_node("Grip") as Node3D).global_position.distance_to(at.global_position) > 0.015:
						off.append([name, "left" if i == 1 else "right", (hand.get_node("Grip") as Node3D).global_position.distance_to(at.global_position)])
			if d.carry_now().aims and not s.lying:
				var look := Basis(Vector3.RIGHT, s.pitch) * Vector3.FORWARD
				var turned := rad_to_deg((m.global_basis.orthonormalized() * Vector3.FORWARD).angle_to(look))
				if turned > 3.0:
					astray.append([name, turned])
			elif d.blade != null:
				blade = d
				if pose == "standing":
					rest_tip = body.figure.global_transform.affine_inverse() * m.muzzle().global_position
				elif pose == "guarding":
					guard_tip = body.figure.global_transform.affine_inverse() * m.muzzle().global_position
		if m != null and not (d.blade != null):
			m.free()
	_check("friend's body: with every weapon, in every pose, his hands are on it (%d poses)" % tried, off.is_empty() and tried >= 20 * W.count(), off)
	_check("friend's body: no arm goes through his chest, whatever he holds and does", through.is_empty(), through)
	var coat = body.tails.get_surface_override_material(0)
	var yours = body.tails.mesh.surface_get_material(0)
	var beats: Array = _shader_text("res://assets/shaders/player_coat.gdshader").split("\n")
	beats = beats.filter(func(l: String) -> bool: return l.contains("TIME"))
	var one_pace := RegEx.create_from_string("^[^*]*TIME \\* [0-9.]+ - [^T]*$")   # (TIME times the wind: his coat jumped whenever he sped up or slowed down)
	_check("friend's body: his coat beats at one pace, however hard the wind is", beats.size() > 0 and beats.all(func(l: String) -> bool: return one_pace.search(l.get_slice("//", 0)) != null), beats)
	_check("friend's body: the inside of his coat gives light in his colour; your own coat's file has none",
		coat.get_shader_parameter(&"inside_light") > 0.0 and coat.get_shader_parameter(&"light") == body.colour and yours.get_shader_parameter(&"inside_light") == null, [coat.get_shader_parameter(&"inside_light")])
	_check("friend's body: his wrists never bend further than wrists do", bent.is_empty(), bent)
	_check("friend's body: a gun always points where he looks", astray.is_empty(), astray)
	_check("friend's body: you see him guard: the blade comes up in front of him, from behind him at rest",
		blade != null and rest_tip.z > 0.3 and guard_tip.z < -0.2 and guard_tip.y > 1.2, [rest_tip, guard_tip])
	# His cuts: the same path as yours, his arm along with it.
	var worst := 0.0
	var bent_long := 0
	var short := 0.0
	var sum := 0.0
	var frames := 0
	var swept := []
	body.hold(blade, body.held.get_children().filter(func(n) -> bool: return n is Node3D and not n.is_queued_for_deletion())[0])
	for cut: Array in [[0, ""], [1, ""], [2, ""], [0, "sweep"], [0, "dash"]]:
		var s := ThirdPersonFigure.Doing.new()
		for i in 60:
			body.stand(s, 0.02)
			body.reach(0.02)
		s.begins("swing", body.slash(cut[0], cut[1]))
		body.cut_starts()
		var from: Vector3 = body.held.transform.basis.y
		var most := 0.0
		var bent_for := 0
		while s.act_t < s.act_length:
			s.act_t += 1.0 / 60.0
			body.stand(s, 1.0 / 60.0)
			body.reach(1.0 / 60.0)
			bent_for += int(body.bend_over[0] > 20.0)
			bent_long = maxi(bent_long, bent_for)
			most = maxf(most, from.angle_to(body.held.transform.basis.y))
			worst = maxf(worst, body.bend_over[0])
			sum += body.bend_over[0]
			short = maxf(short, body.falls_short[0])
			frames += 1
		swept.append(rad_to_deg(most))
	_check("friend's body: in a cut the blade goes right round, his arm follows it and his wrist stays a wrist (but for 3 frames at its fastest)",
		swept.min() > 70.0 and bent_long <= 3 and worst < 65.0 and sum / frames < 5.0 and short < 0.05, [swept, bent_long, worst, sum / frames, short])
	body.queue_free()
	# Eight players: eight colours, the same whoever asks, none of them red.
	var ids := [1, 7, 13, 19, 25, 1000003, 88, 31]
	var other_way := ids.duplicate()
	other_way.reverse()
	var colours := {}
	var same := true
	var red := []
	for id: int in ids:
		var c: Color = RP.colour_of(id, ids)
		same = same and c == RP.colour_of(id, other_way)
		colours[c] = true
		if c.h < 0.06 or c.h > 0.94:
			red.append(c)
	_check("friend's body: eight players get eight different colours, the same on every screen, none of them red",
		colours.size() == 8 and same and red.is_empty(), [colours.size(), same, red])
	await _frames(2)


## What your game says goes in here instead of out to anybody.
class Said extends NetLink:
	var said := []

	func send(_to: int, message: Array, _reliable := true) -> void:
		said.append(message)


const BESIDE := Vector3(30, 0, 0)   ## where the friend of _friend_moves_checks is, from you


## You and a friend who does what you do: all your game tells of you is read as if it were theirs, their place 30 m beside yours. So whatever you do has to
## get through both ends to be seen on him.
func _friend_moves_checks(p) -> void:
	var net = root.get_node("Net")
	var smooth0: float = net.smoothing
	net.smoothing = 0.0
	var was: Array = [net.state, net.names.duplicate(), net.link]
	var said := Said.new()
	root.add_child(said)
	net.link = said
	net.state = net.State.HOSTING
	net.names = {net._my_id(): "Me", 5: "Pal"}
	_test_box(Vector3(915, -0.5, 0), Vector3(90, 1, 60))
	_test_box(Vector3(915, 0.7, -14), Vector3(90, 1.4, 4))   # a ledge: its top at 1.4, its near side at z -12
	_test_box(Vector3(915, 16, 24), Vector3(90, 12, 2))   # a wall up high, for the hook
	p.invulnerable = false
	p.health = p.max_health
	p.arsenal.set_weapon(load("res://scripts/weapons/weapons.gd").slot_of(&"sword"))
	var sw = p.sword
	var kept := [sw.st.plunge, p.double_jump.double_jump, p.mantle.mantle_enabled, p.mantle.mantle_from_ground, sw.force_guard, p.grapple.hold_to_hang, p.invulnerable]
	sw.st.plunge = true
	p.double_jump.double_jump = true
	p.mantle.mantle_enabled = true
	p.mantle.mantle_from_ground = true
	p.grapple.hold_to_hang = false
	var spot := Vector3(885, 0.1, 5)
	_put(p, spot)
	p.rotation.y = 0.0
	p.head.rotation.x = 0.0
	await _as_you_do(net, said, p, 40)
	var r = net.remotes.get(5)
	if r == null or not r.visible or not r._held() is SwordModel:
		_check("friend's moves: the friend is there, with a sword", false, r)
	else:
		var him = r.body
		var s = r._state
		# Slam, and the sword's dive.
		for dives: bool in [false, true]:
			_put(p, spot + Vector3.UP * 14.0)
			await _as_you_do(net, said, p, 4)
			p.head.rotation.x = -1.35 if dives else 0.0
			if dives:
				await _as_you_do(net, said, p, 1)
				sw.slash()
			else:
				Input.action_press("slide")
			var seen := {"slams": false, "dives": false, "cuts": false, "down": 1.0, "lands": 9.0}
			for i in 90:
				await _as_you_do(net, said, p, 1)
				if i == 60:   # (down by then: she slams as long as it is held)
					Input.action_release("slide")
				seen.slams = seen.slams or s.slamming
				seen.dives = seen.dives or s.dives
				seen.cuts = seen.cuts or (s.act == "swing" and s.act_t < s.act_length)
				if s.slamming:
					seen.down = minf(seen.down, him.held.global_basis.y.normalized().y)
				seen.lands = minf(seen.lands, him._slammed)
			p.head.rotation.x = 0.0
			_check_all("friend's moves: %s" % ("the sword's dive: he comes down blade first, no cut" if dives else "he slams, and lands as from a slam"),
				{"he slams": seen.slams, "blade first": seen.dives == dives and (not dives or seen.down < -0.8), "no cut": not seen.cuts, "he landed from it": seen.lands < 0.05}, seen)
		# Jumping again in the air.
		_put(p, spot)
		await _as_you_do(net, said, p, 30)
		var flips: int = him.flips
		for i in 2:
			Input.action_press("jump")
			await _as_you_do(net, said, p, 3)
			Input.action_release("jump")
			await _as_you_do(net, said, p, 10)
		_check("friend's moves: a double jump turns him over once", him.flips == flips + 1, him.flips - flips)
		# Up a ledge.
		_put(p, Vector3(885, 0.1, -9.0))
		await _as_you_do(net, said, p, 25)
		Input.action_press("move_forward")
		var up := {"climbs": false, "how far": 0.0, "hand": INF, "turned": 9.0}
		for i in 100:
			await _as_you_do(net, said, p, 1)
			if s.mantle:
				up.climbs = true
				up["how far"] = maxf(up["how far"], s.climb)
				up.turned = minf(up.turned, absf(angle_difference(r.turned.yaw, 0.0)))
				if him._hand_for[1] == &"edge":
					var hand: Vector3 = him.hand_at(1)
					up.hand = minf(up.hand, absf(hand.y - 1.4) + absf(hand.z + 12.0) + him.falls_short[1])
			elif up.climbs:
				break
		Input.action_release("move_forward")
		_check_all("friend's moves: he climbs a ledge with his hand on its edge", {"he climbs": up.climbs, "all of it": up["how far"] > 0.8, "his hand is on it": up.hand < 0.2, "facing it": up.turned < 0.3}, up)
		# The hook takes him along.
		_put(p, spot)
		p.rotation.y = PI
		p.head.rotation.x = 0.55
		await _as_you_do(net, said, p, int(p.grapple.cooldown * 60.0) + 12)
		p.grapple.fire()
		var hooked := {"it pulls you": false, "it pulls him": false, "his chain": false}
		for i in 60:
			await _as_you_do(net, said, p, 1)
			hooked["it pulls you"] = hooked["it pulls you"] or p.grapple.carries_you()
			hooked["it pulls him"] = hooked["it pulls him"] or (s.pulled and him._pulls > 0.05)
			hooked["his chain"] = hooked["his chain"] or (s.rope is Vector3 and r._rope.visible)
		p.grapple.release()
		_check_all("friend's moves: the hook takes him along", hooked, {})
		# A hit from in front: it throws him back.
		_put(p, spot)
		p.rotation.y = 0.0
		p.head.rotation.x = 0.0
		await _as_you_do(net, said, p, 70)
		var head: float = him.head_at().z - r.global_position.z
		p.health = p.max_health
		p.take_hit(20.0, Vector3(0, 0, 1), "test")   # (pushed toward +z: it came from in front)
		await _as_you_do(net, said, p, 2)
		var thrown: float = him.head_at().z - r.global_position.z - head
		_check_all("friend's moves: a hit throws him the way it went", {"it went through him": him._reeled < 0.3, "that way": thrown > 0.04}, {"metres his head went": thrown, "seconds ago": him._reeled})
		await _hitstop_over()
		# His guard: a hit on it, a perfect one, and it breaks.
		sw.guard.reset()
		sw.force_guard = true
		await _as_you_do(net, said, p, int(sw.st.guard_perfect_window * 60.0) + 12)
		var up_now: bool = s.guard and s.blade == null
		p.health = p.max_health
		p.take_hit(20.0, Vector3(0, 0, 1), "test")
		await _as_you_do(net, said, p, 2)
		var rides: bool = s.blade != null and s.guard
		var far: float = s.blade.hand.distance_to(sw.view.action_pose().hand) if s.blade != null and sw.view.action_pose() != null else INF
		await _hitstop_over()
		await _as_you_do(net, said, p, 60)
		var over: bool = s.blade == null and s.guard
		sw.force_guard = false
		await _as_you_do(net, said, p, int(sw.st.guard_rearm * 60.0) + 6)
		sw.force_guard = true
		await _as_you_do(net, said, p, 2)
		p.take_hit(20.0, Vector3(0, 0, 1), "test")
		await _as_you_do(net, said, p, 2)
		var perfect: bool = him._parried < 0.3
		await _hitstop_over()
		await _as_you_do(net, said, p, int(sw.st.guard_perfect_window * 60.0) + 30)
		sw.guard.meter = 5.0
		p.health = p.max_health
		p.take_hit(40.0, Vector3(0, 0, 1), "test")
		await _as_you_do(net, said, p, 2)
		var broke: bool = s.broken > 0.9 and sw.guard.broken()
		await _hitstop_over()
		await _as_you_do(net, said, p, int(sw.st.guard_break_time * 60.0) + 20)
		_check_all("friend's moves: his guard: a hit moves his blade as yours, a perfect one, and it breaks and is whole again", {"it is up": up_now, "a hit moves the blade": rides, "as yours": far < 0.08,
			"it comes back": over, "perfect": perfect, "it breaks": broke, "it's whole again": s.broken == 0.0}, {"metres from yours": far})
		sw.force_guard = false
		await _friend_late_checks(net, said, p, r, smooth0)
		# Messages that make no sense do nothing.
		var before := [him.flips, s.edge, him._reeled]
		for bad: Array in [["hurt", [Vector3(NAN, 0, 0), 5.0]], ["hurt", [Vector3.ZERO, INF]], ["hurt", [1]], ["climb", [Transform3D(Basis(), Vector3(INF, 0, 0)), 1.0]], ["climb", []],
				["climb", [Transform3D(Basis(), Vector3.ONE * 3e38), 1.0]], ["climb", [Transform3D(Basis() * 1e30, r.global_position), 1.0]], ["jump", []], ["jump", ["x"]],
				["held", ["sword", "knock", Vector3.ZERO, false, PackedFloat32Array([0.0, 0.1]), PackedVector3Array([Vector3.ZERO, Vector3.ONE, Vector3.ONE * 3e38, Vector3.ZERO, Vector3.ONE, Vector3.ONE * 3e38]), true]],
				["held", ["sword", "knock"]], ["held", ["sword", "knock", Vector3.ZERO, true, PackedFloat32Array([0.0, NAN]), PackedVector3Array([Vector3.ZERO, Vector3.UP, Vector3.ZERO, Vector3.ZERO, Vector3.UP, Vector3.ZERO]), true]],
				["held", ["sword", "knock", Vector3.ZERO, true, PackedFloat32Array([0.0, 0.1]), PackedVector3Array([Vector3.ZERO]), true]], ["held", ["sword", "guard_break", NAN]]]:
			net.moves.show(5, bad[0], bad[1])
		_check("friend's moves: messages that make no sense do nothing", him.flips == before[0] and s.edge == before[1] and him._reeled == before[2] and r._knock == null and r._broken_left == 0.0, bad_now(r))
	Input.action_release("move_forward")
	p.health = p.max_health
	sw.st.plunge = kept[0]
	p.double_jump.double_jump = kept[1]
	p.mantle.mantle_enabled = kept[2]
	p.mantle.mantle_from_ground = kept[3]
	sw.force_guard = kept[4]
	p.grapple.hold_to_hang = kept[5]
	p.invulnerable = kept[6]
	net.link = was[2]
	said.free()
	net.state = was[0]
	net.names = was[1]
	net.smoothing = smooth0
	await _frames(3)


## What they do is here a moment before the picture it belongs to (Net.smoothing): he still does each move whole.
func _friend_late_checks(net, said, p, r, late: float) -> void:
	var him = r.body
	var s = r._state
	var sw = p.sword
	net.smoothing = late
	var spot: Vector3 = Vector3(885, 0.1, 5)
	_put(p, spot)
	sw.guard.reset()
	# A cut out of a raised guard, and one right after a perfect guard.
	var cut := {}
	for perfect: bool in [false, true]:
		await _as_you_do(net, said, p, int(sw.st.guard_rearm * 60.0) + 40)
		sw.force_guard = true
		await _as_you_do(net, said, p, 3 if perfect else int(sw.st.guard_perfect_window * 60.0) + 30)
		if perfect:
			p.health = p.max_health
			p.take_hit(20.0, Vector3(0, 0, 1), "test")
			await _as_you_do(net, said, p, 4)
		var was_up: bool = s.guard
		var knocked: bool = r._knock != null
		sw.force_guard = false
		sw.slash()
		var frames := 0
		var in_the_way := 0
		var arcs: int = r._arcs.drawn
		for i in 40:
			await _as_you_do(net, said, p, 1)
			if s.act == "swing" and s.act_t < s.act_length:
				frames += 1
				if s.guard or s.blade != null:
					in_the_way += 1
		cut[perfect] = {"his guard was up": was_up, "knocked": knocked, "frames": frames, "of": s.act_length * 60.0, "covered": in_the_way, "arcs": r._arcs.drawn - arcs}
		await _hitstop_over()
	_check("friend's moves: a cut out of his guard, and right after a perfect one, is seen whole",
		cut.values().all(func(c) -> bool: return c["his guard was up"] and c.frames >= c.of - 3.0 and c.covered == 0 and c.arcs == 1) and cut[true].knocked, cut)
	# His guard breaks: his blade isn't still held up; and with a gun out nothing is left of it.
	await _as_you_do(net, said, p, int(sw.st.guard_rearm * 60.0) + 40)
	sw.force_guard = true
	await _as_you_do(net, said, p, int(sw.st.guard_perfect_window * 60.0) + 30)
	sw.guard.meter = 5.0
	p.health = p.max_health
	p.take_hit(40.0, Vector3(0, 0, 1), "test")
	await _as_you_do(net, said, p, 2)
	var open: bool = s.broken > 0.9 and not s.guard
	sw.force_guard = false
	var had: int = p.arsenal.weapon
	p.arsenal.set_weapon(0)
	await _as_you_do(net, said, p, int(late * 60.0) + 6)
	var gone: bool = s.broken == 0.0 and s.blade == null and not s.guard and r.weapon == 0
	p.arsenal.set_weapon(had)
	await _hitstop_over()
	await _as_you_do(net, said, p, int(sw.st.guard_break_time * 60.0) + 20)
	_check("friend's moves: a broken guard is open at once, and changing to a gun ends it", open and gone, [open, gone])
	# Off a wall he turns over, though he doesn't run along it; and jumping again right as a dash ends.
	var runs_too: bool = p.wallrun.wallrun_enabled
	p.wallrun.wallrun_enabled = false
	_put(p, Vector3(885, 15.0, 22.4))
	await _as_you_do(net, said, p, 8)
	var flips: int = him.flips
	Input.action_press("jump")
	await _as_you_do(net, said, p, 3)
	Input.action_release("jump")
	var off_it: float = -p.velocity.z
	await _as_you_do(net, said, p, 12)
	p.wallrun.wallrun_enabled = runs_too
	_check("friend's moves: kicking off a wall turns him over once", him.flips == flips + 1 and off_it > 2.0, [him.flips - flips, off_it])
	_put(p, spot + Vector3.UP * 8.0)
	await _as_you_do(net, said, p, 10)
	Input.action_press("dash")
	await _as_you_do(net, said, p, 2)
	Input.action_release("dash")
	var dashed: bool = p.is_dashing()
	for i in 30:
		await _as_you_do(net, said, p, 1)
		if not p.is_dashing():
			break
	flips = him.flips
	net.moves.show(5, "air_jump", [])
	await _as_you_do(net, said, p, 1)
	var waits: bool = him.flips == flips
	await _as_you_do(net, said, p, 16)
	_check("friend's moves: jumping again as a dash ends turns him over, once the dash has been seen", dashed and waits and him.flips == flips + 1, [dashed, waits, him.flips - flips])
	net.smoothing = 0.0
	_put(p, spot)
	await _as_you_do(net, said, p, 40)


func bad_now(r) -> Array:
	return [r._knock, r._broken_left]


## So many frames of the game, the friend (peer 5) told all that yours says.
func _as_you_do(net, said, p, n: int) -> void:
	for i in n:
		var f: Array = _frame().unpack(_frame().of(p, net.place()))
		f[0] = net.tracks.now()
		f[1] += BESIDE
		if f[8] is Vector3:
			f[8] += BESIDE
		net.tracks.file(5, 5, f)
		var told: Array = said.said.duplicate()
		said.said.clear()
		for m: Array in told:
			if m[0] == net.Msg.EVENT:
				var args: Array = bytes_to_var(var_to_bytes(m[2]))   # (as it comes out at the other end)
				if m[1] == "climb":
					args[0] = Transform3D((args[0] as Transform3D).basis, (args[0] as Transform3D).origin + BESIDE)
				net.moves.show(5, m[1], args)
		await physics_frame


## A friend fights the Blade and you watch (NetWatch, WatchedFighter): what their game tells of him is made up here. Then the other side:
## you fight him and a friend watches. (Two real games do the same in tests/run_net.sh.)
func _watch_boss_checks() -> void:
	var net = root.get_node("Net")
	var W = load("res://scripts/net/net_watch.gd")
	var was := [net.state, net.names.duplicate(), net.fights.fight]
	net.state = net.State.HOSTING
	var me: int = net._my_id()
	net.names = {me: "Me", 5: "Pal"}
	net.fights.fight = {id = 1, mode = 29, leader = 5, roster = [5, me], closed = true, hub = _flow().mode, door = "", entered = false}
	var player = await _switch_mode(29, 20)
	var run = get_first_node_in_group("run")
	var he = run.fight.main_fighter() if run != null and run.fight != null else null
	if he == null or not run.fight.watched:
		_check("watching a friend's Blade: you're in the arena, as one who watches", false, [run, he])
		net.fights.fight = was[2]
		net.state = was[0]
		net.names = was[1]
		return
	var tries: int = int(run.fight.record()["tries"])
	var first_arena = run.fight
	var start: Vector3 = run.fight.spots(ArenaSpot.Kind.START)[0].global_position
	var beside: float = Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
	var names: PackedStringArray = W.names_of(he)
	_check("watching: you come in beside your friend, not inside them", absf(beside - run.fight.BESIDE) < 0.2, beside)
	_check("watching: he's a copy that isn't among your enemies, no fight of yours starts, and nothing here hurts you",
		he.get_script() == load("res://scripts/net/watched_fighter.gd") and not he.is_in_group("enemies") and he.collision_layer == 0
		and run.state == run.State.SANDBOX and player.fight == null and player.is_spared(), [he.is_in_group("enemies"), run.state, player.fight])
	# Where he is, what he does, what he has left: as in their game.
	var f := {at = Vector3(6, 0, 4), yaw = 1.0, health = 0.9, try = 1, phase = 1, shows = -1, swing = 0, does = &"fight", bits = 0, open = 0.0, time = -1.0}
	await _boss_feed(net, he, f, 25)
	var there: bool = he.global_position.distance_to(f.at) < 0.05 and absf(he.rotation.y - 1.0) < 0.02 and absf(he.health.health - he.health.max_health * 0.9) < 1.0 and he.situation == &"fight"
	var after: Node = he.target
	_check("watching: he stands where he stands there, with what he has left, and he's after your friend, not you",
		there and after != null and after == net.remotes.get(5), [he.global_position, he.rotation.y, he.health.health, he.situation, after])
	# A swing of his: the same animation, as far as it is there.
	f.shows = names.find("tall")
	f.swing = 1
	f.bits = W.MOVING | (1 << W.STAGE_BIT)
	f.does = &"move"
	f.time = 0.0
	await _boss_feed(net, he, f, 30, 1.0 / Engine.physics_ticks_per_second)
	var swings: bool = he.move != null and he.move.id == &"tall" and he._anim.assigned_animation == "tall" and he.stage != he.Stage.NONE
	var into: float = he._anim.current_animation_position if he._anim.is_playing() else -1.0
	_check("watching: he makes the same swing at the same moment", swings and into > 0.15 and into <= float(f.time) + 0.01, [he.move, he._anim.assigned_animation, into, f.time])
	# A cut he sends right through you: it flies here too, and does nothing to you.
	player.global_position = Vector3(0, 0.1, 6)
	player.velocity = Vector3.ZERO
	player.invulnerable = false
	player.health = player.max_health
	var cut_file := ""
	for path: String in he._things:
		var v = he._things[path]
		if v is VolleyDef and v.shot != null and v.shot.draws <= 0.0 and v.shot.speed > 5.0:
			cut_file = path
			break
	var clock: float = net.tracks.now()
	var shown: int = net.watch.cuts_shown
	net.watch.take(5, [net.Msg.BOSS_DID, net.place(), [clock, 1, "cut", 1, cut_file, Vector3(0, 1.1, -4), Vector3(0, 0, 40), Vector3(0, 0, 1), 1.0, 0.0]])
	var flew := 0.0
	var hostile := false
	var P = load("res://scripts/projectiles/projectile.gd")
	for i in 40:
		await _boss_feed(net, he, f, 1)
		for s in get_nodes_in_group("shots"):
			if s.only_shown:
				flew = maxf(flew, s.global_position.z + 4.0)
				hostile = hostile or P.hostile(root.get_tree(), player.global_position, 100.0).has(s)
	_check("watching: his cut flies here too, through you: no harm, nothing to parry", cut_file != "" and net.watch.cuts_shown == shown + 1 and flew > 11.0 and not hostile and player.health == player.max_health,
		[cut_file, net.watch.cuts_shown - shown, flew, hostile, player.health])
	# What you do to him: nothing.
	var had: float = he.health.health
	var hits := [0]
	var count := func(_r) -> void: hits[0] += 1
	player.hit_confirmed.connect(count)
	player.global_position = he.global_position + Vector3(0, 0.1, 2.0)
	_aim_at(player, he.global_position + Vector3.UP * 1.2)
	await _boss_feed(net, he, f, 3)
	for i in 6:
		_aim_at(player, he.global_position + Vector3.UP * 1.2)
		player.gun.try_fire()
		await _boss_feed(net, he, f, 8)
	he.receive_hit(load("res://scripts/combat/hit_info.gd").make(500.0, Vector3.FORWARD, "test"))
	player.hit_confirmed.disconnect(count)
	await _boss_feed(net, he, f, 5)
	_check("watching: your shots and hits do nothing to him", hits[0] == 0 and absf(he.health.health - had) < 0.5, [hits, he.health.health, had])
	# Broken news of him never breaks your game.
	var junk: Array = [null, -1, 99999, 1.5, NAN, INF, "x", true, Vector3.ZERO, Vector3(INF, 0, 0), Vector3.ONE * 1e20, [], [1, "a"], {}, cut_file]
	var fed := 0
	var good := [1, cut_file, Vector3.ZERO, Vector3(0, 0, 9), Vector3(0, 0, 1), 1.0, 0.0]
	for x: Variant in junk:
		net.watch.take(5, [net.Msg.BOSS, net.place(), x])
		net.watch.take(5, [net.Msg.BOSS_DID, net.place(), x])
		for i in W.SIZE:
			if i in [W.CLOCK, W.TRY, W.PHASE]:   # (those say what he is to be: checked further down)
				continue
			var a := _boss_frame(net, f)
			a[i] = x
			net.watch.take(5, [net.Msg.BOSS, net.place(), a])
			await process_frame
			fed += 1
		for what: String in ["clash", "hook", "cut", "flies", "back", "gone", "blades", "wall", "look", "x"]:
			for i in 8:
				var a: Array = good.duplicate()
				a[i % 7] = x
				net.watch.take(5, [net.Msg.BOSS_DID, net.place(), [net.tracks.now(), 1, what] + (a if i < 7 else [x, x, x, x, x])])
				fed += 1
		for a: Array in [[1, x], [1, [x]], [1, [[x, x, x, x, x]]], [1, [[1.0, 1.0, x, 1.0, 1.0]]]]:
			net.watch.take(5, [net.Msg.BOSS_DID, net.place(), [net.tracks.now(), 1, "wall"] + a])
		net.watch.take(5, [net.Msg.BOSS_DID, net.place(), [net.tracks.now(), 1, "blades", String(he.def.moves[0].resource_path), "x", [[x, x, x]]]])
		await _boss_feed(net, he, f, 2)
	await _boss_feed(net, he, f, 30)
	_check("watching: broken news of him (%d kinds) never breaks your game: he's back where he should be" % fed, he.global_position.distance_to(f.at) < 0.05 and not he.health.is_dead, he.global_position)
	# Phase 2: the hall around you becomes the fall.
	f.phase = 2
	f.health = 0.6
	f.shows = -1
	f.time = -1.0
	f.bits = 0
	f.does = &"fight"
	await _boss_feed(net, he, f, 25)
	_check("watching: his second phase takes you along into the fall", he.phase == 2 and run.fight.place == 2 and run.fight == first_arena, [he.phase, run.fight.place])
	# They died and try again: the arena starts over, you stay.
	var stood := Vector3(-5, 0.1, 5)
	player.global_position = stood
	f.merge({try = 2, phase = 1, health = 1.0, at = Vector3(0, 0, -16)}, true)
	await _boss_feed(net, he, f, 30)
	he = run.fight.main_fighter()
	_check("watching: they try again: he's whole again in the hall, and you're where you were", run.fight != first_arena and run.fight.watched and run.fight.place == 1 and he.phase == 1 and is_equal_approx(he.health.health, he.health.max_health)
		and player.global_position.distance_to(stood) < 1.0 and player.is_spared() and run.state == run.State.SANDBOX, [run.fight.place, he.phase, he.health.health, player.global_position])
	# They beat him.
	net.watch.take(5, [net.Msg.BOSS_DID, net.place(), [net.tracks.now(), 2, "died", Vector3(0, 0, -1), he.global_position + Vector3.UP, Vector3.ZERO, false, []]])
	f.health = 0.0
	f.does = &"dead"
	await _boss_feed(net, he, f, 20)
	_check("watching: he dies here too; that's no win of yours and no try in your records", he.health.is_dead and not run.fight.won and run.state == run.State.SANDBOX and int(run.fight.record()["tries"]) == tries,
		[he.health.is_dead, run.fight.won, run.state, run.fight.record()["tries"], tries])
	# You start again after that: he's gone there, so he's gone here.
	_flow().restart()
	await _boss_feed(net, he, f, 30)
	run = get_first_node_in_group("run")
	_check("watching: you restart after he's dead: he doesn't stand there again", run.fight.watched and run.fight.main_fighter() == null, run.fight.main_fighter())
	# News that a hiccup on the line held up: what flies is as far by now as it is there. And a practice of yours isn't theirs.
	var A = load("res://scripts/enemies/arena/fight_arena.gd")
	A.practice_phase = 3
	net.fights.fight.id = 9   # (the next fight of theirs)
	net.watch.reset()
	_flow().restart()
	f.merge({try = 1, phase = 1, health = 1.0, does = &"fight", at = Vector3(0, 0, -16)}, true)
	await _boss_feed(net, he, f, 25)
	A.practice_phase = 1
	run = get_first_node_in_group("run")
	he = run.fight.main_fighter()
	_check("watching: a phase you practise isn't your friend's fight", he != null and he.phase == 1 and run.fight.place == 1, [he, run.fight.place])
	net.watch.take(5, [net.Msg.BOSS_DID, net.place(), [net.watch.he_now()[W.CLOCK] - 0.3, 1, "cut", 77, cut_file, Vector3(0, 1.1, -14), Vector3(0, 0, 20), Vector3(0, 0, 1), 1.0, 0.0]])
	net.watch.tick()
	var late_cut = net.watch._copies.get(77)
	_check("watching: a cut that comes late is as far as it is there", late_cut != null and late_cut.global_position.z > -8.6 and late_cut.global_position.z < -6.0, late_cut.global_position if late_cut != null else null)
	# The other way round: you opened the door.
	net.fights.fight = {id = 2, mode = 1, leader = me, roster = [me, 5], closed = true, hub = _flow().mode, door = "", entered = false}
	await _switch_mode(1, 10)
	net.fights.fight = {id = 3, mode = 29, leader = me, roster = [me, 5], closed = true, hub = 1, door = "", entered = false}
	player = await _switch_mode(29, 20)
	run = get_first_node_in_group("run")
	run.start_fight()
	he = run.fight.main_fighter()
	he.notice()
	var sent: int = net.watch.frames_sent
	var pal := [Vector3(3, 0, 18), 0]
	for i in 40:
		net.watch._next_send = 0   # (it sends by the real clock, and a test runs faster than that)
		await _down_feed(net, pal, 1)
	var P2 = load("res://scripts/player/players.gd")
	var told: Array = net.watch.frame_of(he)
	_check("you fight, a friend watches: he's the real one and yours alone (your friend is no target of his), and their game hears how he is",
		not run.fight.watched and he.get_script() == load("res://scripts/enemies/fighter/fighter.gd") and he.target == player and P2.targets().size() == 1 and not player.is_spared()
		and net.watch.frames_sent > sent + 3 and W._reads(told) and (told[W.AT] as Vector3).distance_to(he.global_position) < 1.0, [run.fight.watched, he.target, P2.targets().size(), net.watch.frames_sent - sent, told])
	player.invulnerable = false
	player.take_hit(99999.0, Vector3.FORWARD, "test")
	await _down_feed(net, pal, 5)
	_check("you fight, a friend watches: you die, and you're dead (nobody goes down), so you can try again", not net.down.down and run.state == run.State.LOST, [net.down.down, run.state])
	var bosses_too: bool = net.friendly_fire_bosses
	net.friendly_fire_bosses = true
	_check("one fights, the rest watch: nobody hurts each other in there, whatever the host's switches say", not net.friendly_fire_here())
	net.friendly_fire_bosses = bosses_too
	# You went through that door a moment after your friend: you're in there for a fight of your own, and then the host says it's theirs.
	net.fights.fight = {id = 0, mode = 29, leader = me, roster = [me], closed = false, hub = 7, door = "", entered = true}
	net.fights._pulled(4, 29, "", 7, 5, [5, me])
	await _frames(20)
	run = get_first_node_in_group("run")
	_check("you both went through the door: the first one fights, you watch", int(net.fights.fight.id) == 4 and run.fight != null and run.fight.watched, [net.fights.fight, run.fight])
	# They leave while you're still on your way in: back to the city, not into a fight alone.
	net.fights.fight = {id = 5, mode = 30, leader = 5, roster = [5, me], closed = true, hub = 29, door = "", entered = false}
	_flow().play(30)
	net.fights._fight_over()
	await _frames(30)
	_check("your friend leaves while you're still on your way in to watch: you're back in the city", _flow().mode == 7 and net.fights.fight.is_empty(), [_flow().mode, net.fights.fight])
	net.fights.fight = {}
	net._drop_remote(5)
	net.tracks.forget(5)
	net.state = was[0]
	net.names = was[1]
	net.fights.fight = was[2]
	await _mode_back()


func _boss_frame(net, f: Dictionary) -> Array:
	return [net.tracks.now(), f.at, f.yaw, f.health, f.try, f.phase, f.shows, f.swing, load("res://scripts/enemies/fighter/fighter.gd").SITUATIONS.find(f.does), f.bits, f.open, f.time]


## `n` steps of a friend (peer 5) who fights him over there, and him as `f` says. `plays`: how much further his animation is each step.
func _boss_feed(net, _he, f: Dictionary, n: int, plays := 0.0) -> void:
	for i in n:
		net.tracks.file(5, 5, [net.tracks.now(), Vector3(0, 0, 8), 0.0, 0.0, net.place(), 4, 0, 0, null])
		net.watch.take(5, [net.Msg.BOSS, net.place(), _boss_frame(net, f)])
		if plays > 0.0:
			f.time += plays
		await physics_frame
