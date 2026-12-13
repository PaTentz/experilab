extends "res://tests/smoke/bosses_b.gd"
## Smoke test, part: Online: the link, shared fights, boss looks, friends' stand-ins, downs.
## (A chain: each part extends the one before; tests/smoke_test.gd runs them all.)
## Untyped on purpose, like the runner: naming a game class that uses an autoload breaks the compile.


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
	var N2 = load("res://scripts/autoload/net.gd")
	var RP = load("res://scripts/net/remote_player.gd")
	var bytes: PackedByteArray = N2.pack_state(7, Vector3(1.5, -2, 300), 4.0, -0.5, RP.F_LOW | RP.F_FLOOR, RP.G_CHARGE | RP.G_SAFE, 2, null, 1, 0.5, 0.4)
	var back: Array = N2.unpack_state(bytes)
	var roped: PackedByteArray = N2.pack_state(7, Vector3.ZERO, 0.0, 0.0, 0, 0, 0, Vector3(5, 6, 7), 1)
	var back_rope: Array = N2.unpack_state(roped)
	var junk: Array = N2.unpack_state(PackedByteArray([1, 2, 3]))
	var bad_item: Array = N2.unpack_state(N2.pack_state(7, Vector3.ZERO, 0.0, 0.0, 0, 0, 0, null, 99))
	_check("net: your player's update (where, look, pose, weapon, rope end, item in use, health, reload) reads back the same on the other side; junk is refused",
		bytes.size() == 33 and back.size() == 12 and absf(float(back[11]) - 0.4) < 0.005 and float(back_rope[11]) == -1.0 and absf(float(back[10]) - 0.5) < 0.005 and is_equal_approx(float(back_rope[10]), 1.0) and back[4] == 7 and (back[1] as Vector3).is_equal_approx(Vector3(1.5, -2, 300)) \
		and absf(float(back[2]) - 4.0) < 0.001 and absf(float(back[3]) + 0.5) < 0.01 and back[5] == RP.F_LOW | RP.F_FLOOR \
		and back[6] == RP.G_CHARGE | RP.G_SAFE and back[7] == 2 and back[8] == null and back[9] == 1 and roped.size() == 45 and back_rope[8] == Vector3(5, 6, 7) and back_rope[9] == 1 \
		and back_rope[5] & RP.F_ROPE and junk.is_empty() and bad_item.is_empty(), [bytes.size(), back, back_rope])
	var pl = root.get_tree().get_first_node_in_group("player")
	var was_sliding: bool = pl.sliding
	pl.sliding = true
	var pf: Array = N2.player_flags(pl)
	pl.sliding = was_sliding
	_check("net: your slide goes out in your update (as a slide, and low)", pf[0] & RP.F_SLIDE and pf[0] & RP.F_LOW, pf)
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
	var hips_up: float = r._hips.position.y
	var crouched := stand.duplicate()
	crouched[5] = RP.F_FLOOR | RP.F_LOW
	r.place(crouched)
	for i in 40:
		r._process(0.016)
	var hips_low: float = r._hips.position.y
	var sliding := stand.duplicate()
	sliding[5] = RP.F_FLOOR | RP.F_LOW | RP.F_SLIDE
	r.place(sliding)
	for i in 40:
		r._process(0.016)
	_check("net: a friend's body crouches (hips down) and leans back in a slide, like they do",
		hips_up - hips_low > 0.2 and r._torso.rotation.x > 0.3, [hips_up, hips_low, r._torso.rotation.x])
	var roping := stand.duplicate()
	roping[5] = RP.F_ROPE
	roping[8] = Vector3(3, 20, -10)
	r.place(roping)
	r._process(0.016)
	_check("net: a friend's grapple rope runs from their wrist to where their hook is", r._rope.visible \
		and absf(r._rope.global_basis.y.length() - r._wrist.global_position.distance_to(Vector3(3, 20, -10))) < 0.05)
	# Friendly fire: their hitbox is on the friends' layer (guns see it, nothing walks into it).
	var aloft := stand.duplicate()
	aloft[1] = Vector3(3, 300, 4)
	r.place(aloft)
	var q := PhysicsRayQueryParameters3D.create(Vector3(3, 301, 10), Vector3(3, 301, -2))   # (up in the air: nothing else in the way)
	q.collision_mask = 1 | RP.FRIEND_LAYER
	await root.get_tree().physics_frame
	var ray_on: Dictionary = r.get_world_3d().direct_space_state.intersect_ray(q)
	var layer_on: int = r._hitbox.collision_layer
	r.set_hittable(false)
	await root.get_tree().physics_frame
	var ray_off: Dictionary = r.get_world_3d().direct_space_state.intersect_ray(q)
	var off_hit = r.take_hit(10.0, Vector3(3, 1, 4))
	_check("net: friendly fire on: your bullets find a friend; off: they pass through and nothing lands",
		ray_on.get("collider") != null and (ray_on.get("collider") as Object).get_script() == load("res://scripts/net/remote_hitbox.gd") and layer_on == RP.FRIEND_LAYER and r._hitbox.collision_layer == 0 \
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
	OS.delay_msec(100)   # (a later shot: past the moment hits add up into one number, in real time)
	net._on_received(1, [net.Msg.HIT_TAKEN, net.my_id(), r.peer_id, 12.0, "rifle", false])
	var pvp_numbers: Array = fxn._numbers.map(func(n: Dictionary) -> String: return (n["label"] as Label).text)
	net.state = net.State.OFFLINE
	if had_remote == null:
		net.remotes.erase(r.peer_id)
	else:
		net.remotes[r.peer_id] = had_remote
	fxn.clear()
	_check("net: your head hit on a friend shows its whole damage as a critical number; a body hit a plain one",
		pvp_numbers == ["30!", "12"], pvp_numbers)
	# The host's two switches: friendly fire, and friendly fire in boss fights.
	var bosses: Array = root.get_tree().get_nodes_in_group("boss")   # (the test scene has one: out of the group for this)
	for b: Node in bosses:
		b.remove_from_group("boss")
	var was_rules: Array = net._rules
	net.state = net.State.JOINED
	var verdicts := []
	for rules: Array in [[true, true], [true, false], [false, true]]:
		net._rules = rules
		verdicts.append(net.friendly_fire_here())
	var boss := Node.new()
	boss.add_to_group("boss")
	root.add_child(boss)
	for rules: Array in [[true, true], [true, false]]:
		net._rules = rules
		verdicts.append(net.friendly_fire_here())
	boss.free()
	net.state = net.State.OFFLINE
	net._rules = was_rules
	for b: Node in bosses:
		b.add_to_group("boss")
	var boss_off: bool = not net.friendly_fire_bosses and not net.friendly_fire_party and net.friendly_fire   # (the defaults: PvP on, off in boss fights and inside a party)
	_check("net: the host's switches: friendly fire on/off, and on/off in boss fights; by default on, off in boss fights and parties", verdicts == [true, true, false, true, false] and boss_off, [verdicts, boss_off])
	# A friend's move plays on their body (a sword cut), and is counted as shown.
	net.remotes[2] = r
	var shown_before: int = net.events_shown
	net._show_event(2, "swing", [1, 1.0])
	net.remotes.erase(2)
	_check("net: a friend's sword cut plays on their body", r._act == "swing" and r._swing_step == 1 and net.events_shown == shown_before + 1)
	# Step C: the host's game runs the enemies; friends see copies. A snapshot reads back the same.
	var lab_mode: int = root.get_node("Lab").scene_mode
	var real = load("res://scripts/enemies/foes/rusher.gd").new()
	real.respawns = false
	real.position = Vector3(500, 300, 500)
	root.add_child(real)
	real.set_physics_process(false)
	real.net_id = 77
	real.health.health = real.health.max_health * 0.5
	var snap_bytes: PackedByteArray = N.pack_foes(lab_mode, [real])
	var snap: Dictionary = N.unpack_foes(snap_bytes)
	var f0: Array = snap.foes[0] if snap.has("foes") and not (snap.foes as Array).is_empty() else []
	_check("net: the host's enemies read back the same on a friend's side (who, what, where, how hurt); junk is refused",
		not f0.is_empty() and int(snap.mode) == lab_mode and int(f0[0]) == 77 and Foes.def(int(f0[1])).id == &"rusher" \
		and (f0[2] as Vector3).distance_to(real.position) < 0.01 and absf(float(f0[5]) - 0.5) < 0.01 \
		and N.unpack_foes(snap_bytes.slice(0, snap_bytes.size() - 3)).is_empty(), f0)
	# A friend gets a copy that doesn't think or move by itself; your hit shows on it at once; it goes with the host's.
	net.state = net.State.JOINED
	net._clear_foes()   # (an earlier hosting check numbered real enemies: one may be 77 already)
	net._take_foes(snap_bytes)
	var copy = net.foes.get(77)
	var copy_ok: bool = copy != null and is_instance_valid(copy) and copy.puppet and not copy.respawns and copy.kind == "rusher"
	var stood := Vector3.ZERO
	var hit_shown := false
	if copy_ok:
		stood = copy.global_position
		copy._physics_process(0.5)
		var before: float = copy.health.health
		net.state = net.State.OFFLINE   # (the hit would go to the host: no host here)
		copy.take_hit(5.0, copy.global_position + Vector3.UP)
		hit_shown = copy.health.health < before
		copy.net_apply(true, 0.0, 0.0)
		net.state = net.State.JOINED
	var died_shown: bool = copy_ok and copy.health.is_dead
	net._take_foes(N.pack_foes(lab_mode, []))
	var gone: bool = net.foes.is_empty() and (not is_instance_valid(copy) or copy.is_queued_for_deletion())
	net.state = net.State.OFFLINE
	_check("net: a friend sees a copy of the host's enemy: it stands still on its own, shows your hit, dies when the host's does, goes with it",
		copy_ok and copy.global_position == stood and hit_shown and died_shown and gone, [copy_ok, hit_shown, died_shown, gone])
	real.free()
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
	lab.set_value("Lab", "play_mode", 7)
	await _frames(12)
	# A hub start, then BONK's door: the next scene stays BONK (the Lab once put the hub back,
	# the value it first saw, and the game bounced into VERTIGO again).
	var lab_orig: Dictionary = lab._orig[lab.get_instance_id()]
	var orig_was: Variant = lab_orig.get("play_mode")
	lab_orig["play_mode"] = 7
	lab.choose_mode(0)
	await _frames(30)
	var stays: bool = lab.scene_mode == 0 and lab.play_mode == 0 and lab.effective_play_mode() == 0
	lab_orig["play_mode"] = orig_was
	_check("a hub start then BONK's door: the game stays in BONK (no bounce back to the hub)", stays, [lab.scene_mode, lab.play_mode])
	# The door invite, on the host: friends in the same hub are asked; yes = in, no = not; the
	# countdown waits until all have answered; a late answer does nothing.
	var names_was: Dictionary = net.names.duplicate()
	net.state = net.State.HOSTING
	var me: int = net._my_id()
	net.names = {me: "Me", 5: "Pal", 6: "Bud", 7: "Far", 8: "Other"}
	net.peer_place = {5: 7, 6: 7, 7: 1, 8: 7}   # Far is in the practice arena: not asked
	net.party.party_of = {me: 1, 5: 1, 6: 1, 7: 1, 8: 2}   # Other is in the hub but in another party: not asked (only your party is)
	fights.reset()
	fights.open(0, "DoorBonk", 7)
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
	fights.open(0, "DoorBonk", 7)
	var id2: int = int(fights.fight.get("id", 0))
	var old_gone: bool = not fights._reg.has(id) and id2 != id
	fights._reg[id2].until = 0
	fights.tick()
	var timed_out: bool = not fights.waiting() and (fights._reg[id2].roster as Array) == [me]
	# Every boss is shared now (one boss system): SPINDL asks the same friends.
	fights.open(2, "DoorSpindl", 7)
	var id3: int = int(fights.fight.get("id", 0))
	var alone: bool = (fights._reg[id3].invited as Array) == [5, 6] and fights.waiting()
	# The leader's game closes: the fight is gone.
	fights.peer_left(me)
	var cleared: bool = fights._reg.is_empty()
	_check("door invite (host): your party in the hub is asked (not another party, not someone elsewhere), yes goes in, no stays, a late or stray answer does nothing; no answer = no; every boss asks (SPINDL too)",
		asked and still_waits and settled and late_no and old_gone and timed_out and alone and cleared,
		[asked, still_waits, settled, late_no, old_gone, timed_out, alone, cleared])
	# A friend's screen: the invite shows, and no answer in time is a no.
	net.state = net.State.JOINED
	fights.reset()
	fights.take(1, ["invite", 9, "Pal", 0, "DoorBonk", 0, 10.0, 5])
	var shown: bool = net.ask._panel.visible and net.ask._text.text.contains("Pal") and net.ask._text.text.contains("BONK")
	fights.invite.until = 0
	fights.tick()
	var hidden: bool = fights.invite.is_empty() and not net.ask._panel.visible
	net.state = net.State.OFFLINE
	net.names = names_was
	net.party.reset()
	net.peer_place = {}
	fights.reset()
	_check("door invite (friend): it shows who and which boss; no answer in time hides it (= no)", shown and hidden, [shown, hidden])
	# The boss: a friend's copy stands, faces, bleeds and changes colour like the runner's; a hit on the copy doesn't count there.
	var b = get_first_node_in_group("boss")
	if b == null:
		_check("fight together: BONK is here", false)
		return
	b.active = false
	var spot: Vector3 = b.global_position + Vector3(3, 0, 2)
	var hp_was: float = b.health.health
	b.global_position = spot
	b.rotation.y = 1.2
	b.health.health = b.health.max_health * 0.4
	var s: PackedFloat32Array = b.net_state()
	var frame: Array = [0.0, Vector3(s[0], s[1], s[2]), s[3], 0.0]
	for i in range(4, s.size()):
		frame.append(s[i])
	b.global_position = spot + Vector3(9, 0, 9)
	b.rotation.y = 0.0
	b.health.health = b.health.max_health
	b.net_copy = true
	b.net_apply(frame)
	var copied: bool = b.global_position.distance_to(spot) < 0.01 and absf(b.rotation.y - 1.2) < 0.01 \
		and absf(b.health.health - b.health.max_health * 0.4) < 1.0 and s.size() >= b.NET_BASE
	b.take_hit(50.0, b.global_position + Vector3.UP)
	var not_counted: bool = absf(b.health.health - b.health.max_health * 0.4) < 1.0
	b.net_copy = false
	b.health.health = hp_was
	_check("fight together: a friend's BONK is where the runner's is (facing, health, look); their hit on it isn't counted on the copy",
		copied and not_counted, [copied, not_counted])
	# The shockwave hits friends too (their stand-ins); a copied ring hurts nobody.
	var gd := GDScript.new()
	gd.source_code = "extends Node3D\nvar velocity := Vector3.ZERO\nvar hits := 0\nfunc take_hit(_a: float, _d: Vector3, _w := \"\") -> void:\n\thits += 1\n"
	gd.reload()
	var dummy: Node3D = gd.new()
	current_scene.add_child(dummy)
	dummy.global_position = Vector3(40, 0.2, 40)
	var players_s = load("res://scripts/player/players.gd")
	players_s.add_stand_in(dummy)
	var player = get_first_node_in_group("player")
	if player != null:
		player.global_position = Vector3(-40, 1, -40)
	for cosmetic: bool in [true, false]:
		var ring = load("res://scripts/enemies/shock_ring.gd").new()
		ring.cosmetic = cosmetic
		ring.speed = 30.0
		ring.max_radius = 8.0
		current_scene.add_child(ring)
		ring.global_position = Vector3(36, 0, 40)
		await _frames(30)
	var ring_hits: int = dummy.hits
	players_s.remove_stand_in(dummy)
	dummy.queue_free()
	_check("fight together: the boss's shockwave hits a friend standing in it once; a copied ring hits nobody", ring_hits == 1, ring_hits)


## Every boss, online: a copy fed only what goes over the wire (NetLook + net_state) looks
## like the real one, part for part, through all its attacks. No code per boss: a new boss
## is checked the moment it's added to this list.
func _boss_look_checks() -> void:
	var lab = root.get_node("Lab")
	var look_s = load("res://scripts/net/net_look.gd")
	for mode: int in [0, 2, 3, 4, 5, 8, 9, 10, 11]:
		lab.set_value("Lab", "play_mode", mode)
		await _frames(15)
		var b = get_first_node_in_group("boss")
		var player = get_first_node_in_group("player")
		if b == null or player == null:
			_check("online look: boss of mode %d is here" % mode, false)
			continue
		player.invulnerable = true
		b.look = look_s.new(b, false)
		b.look.start()
		var c = load(b.scene_file_path).instantiate()
		c.position = b.position
		b.get_parent().add_child(c)
		c.net_copy = true
		c.collision_layer = 0
		c.collision_mask = 0
		c.look = look_s.new(c, true)
		c.look.start()
		_look_sync(b, c)   # (its things, like GLOOP's first blob, are sent: the copy may not have made them)
		var same_start: bool = b.look.nodes.size() == c.look.nodes.size() and b.look.nodes.size() > 3
		b.active = true
		var made := 0
		var attacks: Array = b.attack_names()
		for a: StringName in attacks:
			if not is_instance_valid(b) or b.health.is_dead:
				break
			b.force_attack(a)
			for i in 45:
				made += _look_sync(b, c)
				await physics_frame
		if mode == 0 and is_instance_valid(b):   # parts made mid-fight are built on the copy too, and go with the runner's
			var own_part := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.7, 0.3, 1.9)
			own_part.mesh = box
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.2, 0.9, 0.4)
			own_part.material_override = mat
			b.add_child(own_part)
			own_part.position = Vector3(0, 3, 0)
			b.look.begin()   # (as if in its update)
			var loose := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = 0.9
			loose.mesh = ball
			current_scene.add_child(loose)
			loose.global_position = b.global_position + Vector3(4, 1, 0)
			b.look.end()
			var stray := MeshInstance3D.new()   # not in its update: not its
			current_scene.add_child(stray)
			var sent: int = _look_sync(b, c)
			var id_a: int = b.look._ids.get(own_part.get_instance_id(), 0)
			var id_b: int = b.look._ids.get(loose.get_instance_id(), 0)
			var ca = c.look.nodes[id_a] if id_a > 0 and id_a < c.look.nodes.size() else null
			var cb = c.look.nodes[id_b] if id_b > 0 and id_b < c.look.nodes.size() else null
			var built: bool = sent == 2 and ca != null and cb != null and ca.get_parent() == c and (ca.mesh as BoxMesh).size == box.size \
				and (ca.material_override as StandardMaterial3D).albedo_color.is_equal_approx(mat.albedo_color) and is_equal_approx((cb.mesh as SphereMesh).radius, 0.9) \
				and cb.global_position.distance_to(loose.global_position) < 0.01 and not b.look._ids.has(stray.get_instance_id())
			var had_b: bool = cb != null
			loose.queue_free()
			stray.queue_free()
			await physics_frame
			_look_sync(b, c)
			await physics_frame
			var dropped: bool = had_b and not is_instance_valid(cb)
			own_part.queue_free()
			_check("online look: a part a boss makes mid-fight (its own, or put in the scene in its update) is built on the copy and goes with the runner's; others' aren't taken",
				built and dropped, [sent, ca != null, had_b, dropped])
		if mode == 4 and is_instance_valid(b):   # a hit on a copied blob: not taken there; the runner's blob takes it
			var pid := -1
			for id: int in c.look.props:
				if is_instance_valid(c.look.nodes[id]) and id < b.look.nodes.size() and is_instance_valid(b.look.nodes[id]):
					pid = id
					break
			var routed := false
			var info: Array = [pid]
			if pid > 0:
				var cblob = c.look.nodes[pid]
				var rblob = b.look.nodes[pid]
				var chp: float = cblob.hp
				var rhp: float = rblob.hp
				load("res://scripts/combat/combat.gd").strike(cblob, &"hit", 5.0, cblob.global_position)
				var copy_kept: bool = cblob.hp == chp and rblob.hp == rhp
				var net = root.get_node("Net")
				var was: Array = [net.state, net.names.duplicate()]
				net.state = net.State.HOSTING
				net.names = {net._my_id(): "Me", 5: "Pal"}
				net._on_received(5, [net.Msg.PROP_HIT, net.place(), "boss", pid, "hit", 5.0, rblob.global_position, 0, "rifle"])
				var taken: bool = rblob.hp < rhp - 4.0 and cblob.hp == chp
				net.state = was[0]
				net.names = was[1]
				routed = copy_kept and taken
				info = [pid, copy_kept, taken, rhp, rblob.hp]
			_check("online: a friend's hit on a copy of a boss's thing (GLOOP's blob) isn't taken there; the runner's takes it", routed, info)
		if mode == 3 and is_instance_valid(b):   # MOLTO's lava: heated tiles show the same on the copy
			var lava_id := -1
			for id: int in b.look.props:
				if is_instance_valid(b.look.nodes[id]) and b.look.nodes[id].has_method("net_show"):
					lava_id = id
			var same := false
			var lit := 0
			if lava_id > 0 and is_instance_valid(c.look.nodes[lava_id]):
				var lava = b.look.nodes[lava_id]
				lava.heat([Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1)], 0.3, 5.0)
				lava.heat([Vector2i(5, 5), Vector2i(6, 5)], 5.0, 5.0)   # (still warning)
				lava.mark_safe([Vector2i(9, 9)], 5.0)
				for i in 30:
					_look_sync(b, c)
					await physics_frame
				var va: Array = _shown(lava)
				var vb: Array = _shown(c.look.nodes[lava_id])
				same = va == vb
				for k in range(0, va.size(), 2):
					if va[k]:
						lit += 1
				lava.cool_all()
				for i in 5:   # (it redraws in its own update)
					_look_sync(b, c)
					await physics_frame
			_check("online: MOLTO's lava heats, warns and marks safe tiles the same on a friend's copy", same and lit >= 9, [lava_id, same, lit])
		# Settle: the runner stops, everything goes once more, the copy catches up.
		if is_instance_valid(b):
			b.set_physics_process(false)
			b.active = false
			for id: int in b.look.props:   # its things run by themselves: they stop too
				var pn = b.look.nodes[id]
				if pn != null and is_instance_valid(pn):
					pn.process_mode = Node.PROCESS_MODE_DISABLED
			var full_props: Array = b.look.pack_props(true)
			var full: PackedFloat32Array = b.look.pack(true)
			_look_sync(b, c)
			c.look.take(full)
			c.look.take_props(full_props)
		await _frames(40)
		var compared := 0
		var props_seen := 0
		var shown_things := 0
		var bad: Array = []
		if is_instance_valid(b):
			for id in range(1, b.look.nodes.size()):
				var rn = b.look.nodes[id]
				if rn == null or not is_instance_valid(rn):
					continue
				var cn = c.look.nodes[id] if id < c.look.nodes.size() else null
				if cn == null or not is_instance_valid(cn):
					if id >= c.look.nodes.size() or b.look.specs.has(id):
						bad.append("missing %s" % rn.name)
					continue
				compared += 1
				var e := _look_diff(look_s._read(rn), look_s._read(cn))
				if e != "":
					bad.append("%s %s" % [rn.name, e])
				if b.look.props.has(id):   # one of its things (a blob, a drone): its own parts too
					props_seen += 1
					if not c.look.props.has(id):
						bad.append("not a thing on the copy: %s" % rn.name)
						continue
					if rn.has_method("net_show"):   # it shows itself (MOLTO's lava): what's shown must match
						var va: Array = _shown(rn)
						var vb: Array = _shown(cn)
						if va != vb:
							bad.append("%s shows %d, its copy %d" % [rn.name, va.count(true), vb.count(true)])
						shown_things += 1
					var rl = b.look.props[id]
					var cl = c.look.props[id]
					if rl.nodes.size() != cl.nodes.size():
						bad.append("%s has %d parts, its copy %d" % [rn.name, rl.nodes.size(), cl.nodes.size()])
					for j in range(1, mini(rl.nodes.size(), cl.nodes.size())):
						if rl.nodes[j] != null and cl.nodes[j] != null and is_instance_valid(rl.nodes[j]) and is_instance_valid(cl.nodes[j]):
							var ej := _look_diff(look_s._read(rl.nodes[j]), look_s._read(cl.nodes[j]))
							if ej != "":
								bad.append("%s/%s %s" % [rn.name, rl.nodes[j].name, ej])
		var hurt_none: bool = player.health >= player.max_health
		_check("online look: %s's copy matches it part for part after all its attacks (%d attacks, %d parts, %d of them its own things (%d drawn by themselves), %d made mid-fight)" % [b.boss_name if is_instance_valid(b) else "?", attacks.size(), compared, props_seen, shown_things, made],
			same_start and compared > 2 and bad.is_empty() and hurt_none, [same_start, b.look.nodes.size() if is_instance_valid(b) else -1, c.look.nodes.size(), bad.slice(0, 6), hurt_none])
		player.invulnerable = false
		c.queue_free()
		if is_instance_valid(b):
			b.set_physics_process(true)
		await _frames(2)


## Which of its pieces are showing, and with what material kind (in tree order).
func _shown(n: Node) -> Array:
	var out: Array = []
	for c: Node in n.find_children("*", "GeometryInstance3D", true, false):
		out.append(c.visible)
		var m = c.material_override
		out.append(m.get_class() if m != null else "")
	return out


## Where two parts' numbers differ ("" = the same): [index] runner/copy.
func _look_diff(x: PackedFloat32Array, y: PackedFloat32Array) -> String:
	for k in mini(x.size(), y.size()):
		var d := absf(x[k] - y[k])
		if k >= 3 and k <= 5:
			d = absf(angle_difference(x[k], y[k]))
		if d > 0.05:
			return "[%d] %.2f/%.2f" % [k, x[k], y[k]]
	return ""


## One update over the "wire": the runner's parts made/gone, what changed, where it is.
func _look_sync(b, c) -> int:
	var parts: Array = b.look.flush_new()
	for p: Array in parts:
		c.look.make(p[0], p[1])
	for id: int in b.look.gone_parts:
		c.look.drop(id)
	b.look.gone_parts.clear()
	c.look.take(b.look.pack())
	c.look.take_props(b.look.pack_props())
	var s: PackedFloat32Array = b.net_state()
	var frame: Array = [0.0, Vector3(s[0], s[1], s[2]), s[3], 0.0]
	for i in range(4, s.size()):
		frame.append(s[i])
	c.net_apply(frame)
	return parts.size()


## Every boss, online on the runner's game: a friend (their stand-in) is all it has to fight.
## It aims at them and lands hits through all its attacks, and nothing it asks a player is
## missing from the stand-in. No code per boss: a new boss is checked once it's on this list.
func _boss_friend_checks() -> void:
	var lab = root.get_node("Lab")
	var gd := GDScript.new()
	gd.source_code = "extends \"res://scripts/net/friend_target.gd\"\nvar hits := 0\nvar shoves := 0\nfunc take_hit(_a: float, _d: Vector3, _s := \"\") -> void:\n\thits += 1\nfunc take_hit_and_launch(_a: float, _d: Vector3, _s: String, _l: Vector3) -> void:\n\thits += 1\nfunc launch(_v: Vector3) -> void:\n\tshoves += 1\n"
	gd.reload()
	var rules_bad: Array = []
	var rules_on := 0
	for mode: int in [0, 2, 3, 4, 5, 8, 9, 10, 11]:
		lab.set_value("Lab", "play_mode", mode)
		await _frames(15)
		var b = get_first_node_in_group("boss")
		var player = get_first_node_in_group("player")
		if b == null or player == null:
			_check("friend fights: boss of mode %d is here" % mode, false)
			continue
		var ground: float = player.global_position.y
		player.global_position = Vector3(400, ground + 40.0, 400)   # far off, out of it
		player.invulnerable = true
		var hp_was: float = player.health
		var t = gd.new()
		current_scene.add_child(t)
		var near: Vector3 = b.global_position
		t.global_position = Vector3(near.x + 7.0, ground, near.z + 5.0)
		await _frames(2)
		var picks_friend: bool = b._player() == t
		player.souls_rules = false
		player.items.get_item(&"heal").charges = 0.0
		b.net_copy = true   # (a friend's copy: the rules still come on for its own player)
		b.active = true
		var rules_want: bool = b.get("souls_rules_fight") == true
		if player.souls_rules != rules_want or (rules_want and int(player.items.get_item(&"heal").charges) != player.items.get_item(&"heal").charges_max):
			rules_bad.append(b.boss_name)
		elif rules_want:
			rules_on += 1
		b.net_copy = false
		player.souls_rules = false
		var attacks: Array = b.attack_names()
		for a: StringName in attacks:
			if not is_instance_valid(b) or b.health.is_dead:
				break
			b.force_attack(a)
			for i in 90:
				await physics_frame
				if is_instance_valid(t) and is_instance_valid(b) and t.global_position.distance_to(b.global_position) > 40.0:
					t.global_position = Vector3(b.global_position.x + 7.0, ground, b.global_position.z + 5.0)   # (it moves: keep the friend in reach)
		var got: int = t.hits + t.shoves
		var name_: String = b.boss_name if is_instance_valid(b) else "?"
		_check("friend fights: %s goes after a friend's stand-in and lands hits on them through its %d attacks (you're far off and untouched)" % [name_, attacks.size()],
			picks_friend and got > 0 and player.health >= hp_was, [picks_friend, t.hits, t.shoves, player.health, hp_was])
		player.invulnerable = false
		t.queue_free()
		await _frames(2)
	_check("fight rules: a boss with its own rules (Souls: heals, no regen) turns them on for this game's player when the fight starts, a friend's copy too; the others don't (%d with rules)" % rules_on,
		rules_bad.is_empty() and rules_on >= 4, [rules_on, rules_bad])


## Online, a fight together (NetDown): die with a friend up = down, not out; the friend
## standing by you brings you back; everyone down = lost for all; win while down = up.
## The friend is fed through the real wire path (their updates, their figure, their stand-in).
func _net_down_checks() -> void:
	var lab = root.get_node("Lab")
	var net = root.get_node("Net")
	lab.set_value("Lab", "play_mode", 0)
	await _frames(15)
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	var b = get_first_node_in_group("boss")
	if run == null or player == null or b == null:
		_check("down: BONK's fight is here", false)
		return
	var was: Array = [net.state, net.names.duplicate()]
	net.state = net.State.HOSTING
	var me: int = net._my_id()
	net.names = {me: "Me", 5: "Pal"}
	net.fights.fight = {id = 1, mode = 0, leader = me, roster = [me, 5], closed = true, hub = 7, door = "DoorBonk", entered = true}
	run.start_warmup()   # (as a fight does: no respawning in it)
	run.start_fight()
	b.active = false   # (it stands still: this is about you two)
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
		and (net.player_flags(player)[1] & 16) != 0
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
	# They stand by you for a few seconds: back up, with some health.
	pal[0] = player.global_position + Vector3(1.2, 0, 0)
	await _down_feed(net, pal, 230)
	var back: bool = not net.down.down and not player.crawling and player.gun.process_mode == Node.PROCESS_MODE_INHERIT and player.gun.view.visible \
		and is_equal_approx(player.health, player.max_health * 0.4) and net.down.revives >= 1
	# Now they're down, next to you: your screen shows you bringing them back.
	pal[1] = 16
	await _down_feed(net, pal, 150)
	var helping: bool = float(net.down.helping.get(5, 0.0)) > 0.2 and net.down._label.text.contains("Bringing Pal back")
	# Down and moving, their figure crawls: no weapon, the arms reach ahead.
	var fig = net.remotes.get(5)
	var reach_max := 0.0
	for i in 40:
		pal[0] += Vector3(0.02, 0, 0)
		await _down_feed(net, pal, 1)
		reach_max = maxf(reach_max, absf(fig._arm_r[0].rotation.x - fig._arm_l[0].rotation.x))
	var fig_crawls: bool = not fig._grip.visible and fig._arm_r[0].rotation.x > 2.0 and reach_max > 0.2
	helping = helping and fig_crawls
	# They get up and walk off; you go down; then they go down too: lost, for both.
	pal[1] = 0
	pal[0] = player.global_position + Vector3(20, 0, 0)
	await _down_feed(net, pal, 60)
	player.invulnerable = false
	player.take_hit(9999.0, Vector3.FORWARD, "test")
	await _down_feed(net, pal, 5)
	var down_again: bool = net.down.down and run.state == run.State.FIGHT
	pal[1] = 16
	await _down_feed(net, pal, 40)
	var lost: bool = run.state == run.State.LOST and net.down.lost_together >= 1 and not player.crawling and player.process_mode == Node.PROCESS_MODE_DISABLED   # (lost: no more crawling)
	# Win while down: you won too, and you're up.
	pal[1] = 0
	run.start_fight()
	player.health = 0.0
	net.down.down = true
	run._on_boss_defeated()
	var won_up: bool = run.state == run.State.WON and not net.down.down and not player.crawling and player.health >= player.max_health
	_check("down (online, a fight together): die with a friend up = down (the fight goes on, bosses go for them), you crawl slowly, eyes low; they stand by you = back up at 40%%; your screen shows you bringing them back; all down = lost; win while down = up",
		seen and went_down and left_be and crawled and back and helping and down_again and lost and won_up,
		[seen, went_down, left_be, crawled, crawled_m, back, helping, down_again, lost, won_up, player.health])
	net._drop_remote(5)
	net.fights.reset()
	net.down.down = false
	net.down.helping.clear()
	net.down._label.visible = false
	net.state = was[0]
	net.names = was[1]
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.health = player.max_health
	lab.set_value("Lab", "play_mode", 0)
	await _frames(15)


## The friend's updates, one a frame: where they are, their flags2 (16 = down).
func _down_feed(net, pal: Array, n: int) -> void:
	for i in n:
		net.tracks.file(5, 5, [Time.get_ticks_usec() / 1000000.0, pal[0], 0.0, 0.0, net.place(), 4, pal[1], 0, null])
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


## Online, what bosses read off a friend: their heals (DUELIST punishes them), their slams
## (SHRIKE hears them), riding ARGOSY (it knows, deals with them, and their slam seals a vent).
func _friend_gap_checks() -> void:
	var lab = root.get_node("Lab")
	var net = root.get_node("Net")
	# Your heal goes out in your updates.
	lab.set_value("Lab", "play_mode", 5)
	await _frames(15)
	var player = get_first_node_in_group("player")
	player.souls_rules = true
	player.items.get_item(&"heal").charges = 1.0
	player.health = player.max_health * 0.5
	var idle_item: int = net.unpack_state(net.state_of(player, 0))[9]
	var drinking: bool = player.items.use(&"use") and idle_item == 0 \
		and net.unpack_state(net.state_of(player, 0))[9] == player.items.KINDS.find(load("res://scripts/items/heal_flask.gd")) + 1
	await _frames(90)
	player.souls_rules = false
	player.health = player.max_health
	var ground: float = player.global_position.y
	# DUELIST: a friend drinking in front of it gets punished (fast), one who isn't doesn't (yet).
	var punished := []
	for heal: bool in [false, true]:
		lab.set_value("Lab", "play_mode", 5)
		await _frames(15)
		var b = get_first_node_in_group("boss")
		player = get_first_node_in_group("player")
		player.global_position = Vector3(400, ground + 40.0, 400)
		player.invulnerable = true
		var f := _fake_friend(Vector3(b.global_position.x + 6.0, ground, b.global_position.z))
		if heal:   # (their update said: using item 1, the heal flask)
			f[0].using_item = load("res://scripts/items/items.gd").id_of_number(1)
		await _frames(2)
		b.active = true
		b.force_attack(&"recover")
		b._recover_len = 5.0   # (a long rest: only a punished heal ends it inside the window)
		var hit_it := false
		for i in 40:
			await physics_frame
			if b.state_name() in [&"daggers", &"lunge"]:
				hit_it = true
				break
		punished.append(hit_it)
		player.invulnerable = false
		f[0].queue_free()
		await _frames(2)
	_check("online: a friend drinking a heal shows in your updates, and DUELIST punishes them for it (one not drinking isn't)",
		drinking and punished == [false, true], [drinking, punished])
	# SHRIKE: hears a friend's slam (their stand-in joined after it started listening).
	lab.set_value("Lab", "play_mode", 11)
	await _frames(15)
	var s = get_first_node_in_group("boss")
	player = get_first_node_in_group("player")
	player.global_position = Vector3(400, ground + 40.0, 400)
	player.invulnerable = true
	var sf := _fake_friend(s.global_position + Vector3(8.0, 0.0, 0.0))
	s.active = true
	await _frames(3)
	var heard0: int = s.heard
	sf[1].act("slam")
	var heard_slam: bool = s.heard > heard0
	_check("online: SHRIKE hears a friend's slam", heard_slam, [heard0, s.heard])
	player.invulnerable = false
	sf[0].queue_free()
	# ARGOSY: a friend standing on its back rides it; while they do, it deals with them; their
	# slam on an open vent seals it (a shot doesn't).
	lab.set_value("Lab", "play_mode", 10)
	await _frames(15)
	var a = get_first_node_in_group("boss")
	player = get_first_node_in_group("player")
	player.global_position = a.global_position + Vector3(30.0, -a.global_position.y + ground, 0.0)   # on the ground, nearer than the rider? no matter
	player.invulnerable = true
	var on_back: Vector3 = a.global_transform * (Vector3(0.0, a.DECK_Y + 0.2, 0.0) * a.size)
	var af := _fake_friend(on_back, 64)
	a.active = true
	var rides := false
	for i in 20:
		af[0].global_position = a.global_transform * (Vector3(0.0, a.DECK_Y + 0.2, 0.0) * a.size)
		await physics_frame
		if a.riding:
			rides = true
	var deals: bool = a._player() == af[1]
	a.faltered = false
	a.stunned = false
	a.vents_open.assign([true, true, false])
	a.vents_sealed.assign([false, false, false])
	var vent_at := func(k: int) -> Vector3: return a.global_transform * (Vector3(0.0, a.DECK_Y, a.VENT_Z[k]) * a.size)
	var combat_s = load("res://scripts/combat/combat.gd")
	a.hit_by = af[1]   # (as the runner takes a friend's hit)
	combat_s.strike(a, &"hit", 20.0, vent_at.call(1))
	combat_s.strike(a, &"slam", 20.0, vent_at.call(0))
	a.hit_by = null
	var sealed: bool = a.vents_sealed[0] and not a.vents_sealed[1]
	_check("online: a friend on ARGOSY's back rides it, it deals with them while they do, and their slam (not a shot) seals an open vent",
		rides and deals and sealed, [rides, deals, a.vents_sealed])
	player.invulnerable = false
	af[0].queue_free()
	a.active = false
	await _frames(2)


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
	var aim_seen: bool = _is_rope_body(g._find_target().get("collider"))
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
	net.set_paused(true)
	var held_at: Vector3 = player.global_position
	var roped: bool = net.rope.pulls_you()
	await _rope_feed(net, pal, 10)
	var held_still: bool = roped and player.global_position.distance_to(held_at) < 0.01 and player.process_mode == Node.PROCESS_MODE_DISABLED
	net.set_paused(false)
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
	var through: bool = not (_is_rope_body(g._find_target().get("collider")))
	g.friend_hook = true
	_check("friend rope: your dash throws a friend off your rope; their breaking free lets go of yours; hooking friends off = the hook goes through them",
		cut_ok == [true, true] and through, [cut_ok, through])
	net._drop_remote(5)
	net.rope._clear()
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
		net.tracks.file(5, 5, [Time.get_ticks_usec() / 1000000.0, pal.pos, 0.0, 0.0, net.place(), (pal.flags | 64) if pal.rope != null else pal.flags, pal.flags2, 0, pal.rope])
		await physics_frame


func _rope_until(net, pal: Dictionary, done: Callable, most: int) -> void:
	for i in most:
		if done.call():
			return
		await _rope_feed(net, pal, 1)


func _is_rope_body(c) -> bool:
	return c is Object and is_instance_valid(c) and (c as Object).get_script() == load("res://scripts/net/friend_rope_body.gd")


## A boss kill's moment: your view turns to the boss through the slow motion, the HUD and the
## end screen fade away and come back after, you can't skip past it; online, everyone sees
## who landed the last hit (a friend's hit names them, yours says "you").
func _kill_moment_checks() -> void:
	var lab = root.get_node("Lab")
	var net = root.get_node("Net")
	var km = root.get_node("Fx").kill_moment
	var hold0: float = km.hold_time
	km.hold_time = 0.6   # (real time: shorter here, same moment)
	var looks := []
	var hidden := []
	var back := []
	var names := []
	for online: bool in [false, true]:
		if online:   # (a fresh BONK: same place, reloaded)
			var old = get_first_node_in_group("run")
			old.restart()
			for i in 400:
				if get_first_node_in_group("run") != old and get_first_node_in_group("run") != null:
					break
				await physics_frame
			await _frames(15)
		else:
			lab.set_value("Lab", "play_mode", 0)
			await _frames(15)
		var run = get_first_node_in_group("run")
		var player = get_first_node_in_group("player")
		var b = get_first_node_in_group("boss")
		var hud = get_first_node_in_group("hud")
		var ui = _run_ui()
		if run == null or player == null or b == null or hud == null or ui == null:
			_check("kill moment: BONK's fight, the HUD and the end screen are here", false, [run, player, b, hud, ui])
			km.hold_time = hold0
			return
		var was: Array = [net.state, net.names.duplicate()]
		var f := []
		if online:
			net.state = net.State.HOSTING
			var me: int = net._my_id()
			net.names = {me: "Me", 5: "Pal"}
			net.fights.fight = {id = 1, mode = 0, leader = me, roster = [me, 5], closed = true, hub = 7, door = "DoorBonk", entered = true}
			f = _fake_friend(b.global_position + Vector3(6, 0, 0))
		run.start_warmup()
		run.start_fight()
		b.active = false
		player.invulnerable = true
		var mid: Vector3 = b.global_position + Vector3.UP * 2.0
		_aim_at(player, player.head.global_position * 2.0 - mid)   # (looking away from it)
		await _frames(3)
		var away: float = rad_to_deg((-player.camera.global_basis.z).angle_to(mid - player.camera.global_position))
		if online:
			b.hit_by = f[1]   # (the last hit is the friend's, as Net applies it)
		b.take_hit(999999.0, mid)
		b.hit_by = null
		var started: bool = km.active() and run.state == run.State.WON
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 450:
			await physics_frame
		hidden.append([snappedf(hud.modulate.a, 0.01), snappedf(ui.modulate.a, 0.01), km.active()])
		while (km.active() or km.shown() < 1.0 or hud.modulate.a < 1.0 or ui.modulate.a < 1.0) and Time.get_ticks_msec() - t0 < 3000:   # (the HUD and the end screen fade back on their own frames)
			await physics_frame
		var toward: float = rad_to_deg((-player.camera.global_basis.z).angle_to(mid - player.camera.global_position))
		looks.append([started, roundi(away), roundi(toward)])
		back.append([snappedf(hud.modulate.a, 0.01), snappedf(ui.modulate.a, 0.01)])
		names.append(km.finished_by)
		if online:
			net.show_finisher(net._my_id())   # (your own last hit)
			names.append(km.finished_by)
			f[0].queue_free()
			net.fights.reset()
			net.state = was[0]
			net.names = was[1]
		player.invulnerable = false
	km.hold_time = hold0
	_check("kill moment: the boss dies, your view swings round to it (from behind you), the HUD and the end screen fade away and come back after",
		looks.all(func(l: Array) -> bool: return l[0] and l[1] > 120 and l[2] < 15) \
			and hidden.all(func(h: Array) -> bool: return h[0] < 0.1 and h[1] < 0.1 and h[2]) and back == [[1.0, 1.0], [1.0, 1.0]],
		[looks, hidden, back])
	_check("kill moment: online, everyone's told who finished it (a friend's last hit names them, yours says you); alone it says nothing",
		names == ["", "Pal", "you"], names)
	lab.set_value("Lab", "play_mode", 0)
	await _frames(15)


func _run_ui() -> Node:
	for n in root.find_children("*", "Control", true, false):
		if n.get_script() != null and String(n.get_script().resource_path).ends_with("run_ui.gd"):
			return n
	return null


## Everything looks the same for everyone: a friend holds the very gun model you do (and the
## same sword), their rope and hook look like yours, and what their game shows of their
## moves is what yours shows of your own (shots' sparks and bullet holes, their arrows and bombs
## flying, the heal burst, slide sparks, the sword's arc).
func _same_looks_checks() -> void:
	var net = root.get_node("Net")
	var fx = root.get_node("Fx")
	var W = load("res://scripts/weapons/weapons.gd")
	var G = load("res://scripts/player/grapple.gd")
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
			var mine: Array = player.sword._pivot.get_children().map(func(n) -> String: return String(n.name).rstrip("0123456789"))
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
	# Their rope: your rope's colour, your hook at its end.
	var rope_ok: bool = r._rope.visible and r._rope.material_override.albedo_color == G.ROPE_COLOR \
		and r._hook.visible and r._hook.material_override.albedo_color == G.HOOK_COLOR and r._hook.global_position.is_equal_approx(pal.rope)
	pal.rope = null
	await _rope_feed(net, pal, 3)
	var rope_off: bool = not r._rope.visible and not r._hook.visible
	# Their shot hits the wall: a spark and a bullet hole, as yours makes; one into nothing: no mark.
	net._show_event(5, "shot", [0, PackedVector3Array([Vector3(900, 1.5, -9.5), Vector3(900, 30, -80)]), 0.0, PackedByteArray([1, 0]), false])
	var holes: int = fx._decals.filter(func(m) -> bool: return is_instance_valid(m) and (m.global_position.distance_to(Vector3(900, 1.5, -9.5)) < 0.1 or m.global_position.distance_to(Vector3(900, 30, -80)) < 1.0)).size()
	# Their heal: the burst yours makes.
	var fx0: int = fx._root.get_child_count()
	net._show_event(5, "item", ["heal", "healed"])
	var burst: bool = fx._root.get_child_count() > fx0
	_check("same looks: a friend's rope and hook look like yours; their shot leaves a spark and a hole on the wall (one into the sky leaves none); their heal bursts",
		rope_ok and rope_off and holes == 1 and burst, [rope_ok, rope_off, holes, burst])
	# Their projectile (a weapon of theirs, the test launcher): the same file flies here, a copy that
	# hurts nobody (their game does the hitting); a file from outside resources/ is ignored.
	var me = get_first_node_in_group("player")
	var my_hp: float = me.health if me != null else 0.0
	var from_r: Vector3 = r.global_position + Vector3.UP * 1.5
	net._show_event(5, "your_shot", ["res://resources/kit/shots/bolt.tres", from_r, Vector3(0, 0, -20), 1.0])
	net._show_event(5, "your_shot", ["res://scripts/kit/kit_shot.gd", from_r, Vector3(0, 0, -20), 1.0])
	var copies: Array = get_nodes_in_group("kit_shots").filter(func(n) -> bool: return n.cosmetic and n.yours)
	var c0: Vector3 = copies[0].global_position if copies.size() == 1 else Vector3.ZERO
	await _rope_feed(net, pal, 6)
	var copy_flew: bool = copies.size() == 1 and is_instance_valid(copies[0]) and copies[0].global_position.z < c0.z - 1.0 \
		and copies[0].on_your_side() and copies[0].def.resource_path.ends_with("bolt.tres")
	for n in copies:
		if is_instance_valid(n):
			n.queue_free()
	_check("same looks: a friend's projectile flies here as a copy of the same file that hurts nobody (their game does the hitting); a file from outside resources/ is ignored",
		copy_flew and (me == null or me.health == my_hp), [copies.size(), copy_flew])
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
	if blade >= 0:
		net.tracks.file(5, 5, [Time.get_ticks_usec() / 1000000.0, pal.pos, 0.0, 0.0, net.place(), 4, 0, blade, null])
		await _frames(2)
		r.act("swing")
		for i in 6:
			await process_frame
		arc = r._held()._trail_pts.size() >= 2
	_check("same looks: a friend sliding fast throws your slide sparks (stopping: none); their sword swing leaves your sword's arc",
		sparks and sparks_off and arc, [sparks, sparks_off, arc])
	net._drop_remote(5)
	net.smoothing = smooth0
	net.state = was[0]
	net.names = was[1]
	ground.queue_free()
	wall.queue_free()
	await _frames(3)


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
	var C = load("res://scripts/combat/combat.gd")
	var names_seen: Array = []
	for kind: StringName in [&"hit", &"punch", &"slam", &"hook", &"parry"]:
		C.striking = kind
		names_seen.append(score.weapon_name())
	C.striking = &"hit"   # (a bomb you fired earlier: its weapon, whatever you hold now)
	C.weapon = W.def(W.slot_of(&"bomb_launcher"))
	names_seen.append(score.weapon_name())
	C.weapon = null
	for src: StringName in [&"punch", &"hook punch"]:   # (a punch says what it is)
		C.striking = &"punch"
		C.source = src
		names_seen.append(score.weapon_name())
	C.source = &""
	pl.arsenal.weapon = W.slot_of(&"sword")   # sword in hand: a cut and the sword's strike are the sword; a punch is still a punch
	for kind: StringName in [&"punch", &"hook"]:
		C.striking = kind
		names_seen.append(score.weapon_name())
	C.striking = &"punch"
	C.source = &"punch"
	names_seen.append(score.weapon_name())
	C.source = &""
	C.striking = &""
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
	var board_first: bool = screen.is_open and screen._panel.visible and screen.board.row_count() == 4 and not net.is_paused() \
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
		and death._sub.text == "rifle" and death._shade.visible and (net.player_flags(pl)[1] & RP.G_DEAD) != 0
	for i in 30:
		death.tick(0.02)
	var fell: bool = pl.camera.transform.origin.y < cam_was.origin.y - 0.8 and death.looked >= 1
	for i in 30:
		death.tick(0.02)
	var back: bool = not death.dead and pl.health == pl.max_health and pl.process_mode == Node.PROCESS_MODE_INHERIT \
		and pl.global_position.distance_to(Vector3(-60, 0.6, -60)) < 0.5 and not death._shade.visible and pl.camera.transform.is_equal_approx(cam_was)
	var safe: bool = death.protected() and pl.invulnerable and (net.player_flags(pl)[1] & RP.G_SAFE) != 0
	pl.gun.fired.emit()   # shooting ends it
	var ended: bool = not death.protected() and not pl.invulnerable and (net.player_flags(pl)[1] & RP.G_SAFE) == 0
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
	await _frames(20)
	var lying: bool = pal._down > 0.8 and not pal._tag.visible
	pal.flags2 = RP.G_SAFE
	var blinks := {}
	for i in 12:   # (real time: a blink is 0.24 s)
		await root.get_tree().create_timer(0.03).timeout
		await _frames(1)
		blinks[pal._root.visible] = true
	var safe_off: bool = pal.out_of_it() and blinks.size() == 2
	pal.flags2 = 0
	var hittable_again: bool = not pal.out_of_it()
	_check("a dead player lies there (no DOWN tag), a protected one blinks; neither can be hit; then they can", dead_off and lying and safe_off and hittable_again,
		[dead_off, lying, safe_off, hittable_again])
	# The killer: the kill marker and sound (not counted as popped), and "You took out Pal".
	var popped_was: int = hud._kills
	var took_was: int = death.took_out
	death.you_took_out(5)
	var marker: bool = hud._kill and hud._kills == popped_was and death._pop.visible and death._pop.text == "You took out Pal" and death.took_out == took_was + 1
	# A player's hit marks the side it came from (the damage marker points at them).
	pl.global_position = Vector3(0, 0.5, 0)
	var marks_was: int = hud._dmg_marks.size()
	pl.invulnerable = false
	var boss_ff_was: bool = net.friendly_fire_bosses
	net.friendly_fire_bosses = true   # (this scene has a boss in it: let the hit land)
	net._take_friend_hit(5, 5.0, Vector3(0, 0.5, 0) - Vector3(30, 0.5, 0), "rifle")
	var side: bool = pl.last_hurt_from.is_equal_approx(Vector3(1, 0, 0)) and hud._dmg_marks.size() >= mini(marks_was + 1, 6)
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
	var flagged: bool = int(net.player_flags(pl)[1]) & RP.G_STAGGER != 0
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
	var C = load("res://scripts/combat/combat.gd")
	var T = load("res://scripts/combat/time_to_kill.gd")
	var hp: float = pl.max_health
	var rifle = gun.stats_of(W.slot_of(&"rifle"))
	var shotgun = gun.stats_of(W.slot_of(&"shotgun"))
	var rail = gun.stats_of(W.slot_of(&"rail"))
	# The targets: rifle ~1 s on the body, faster to the head; shotgun never one shot to the body
	# (point blank included) but a point-blank head blast is; rail: a full charge to the head
	# kills, to the body it doesn't; a running sword combo kills; a hook punch doesn't one-shot.
	var rifle_n: int = T.hits(rifle.damage, hp)
	var rifle_s: float = T.seconds(rifle_n, 1.0 / rifle.fire_rate)
	var rifle_head_s: float = T.seconds(T.hits(rifle.damage * rifle.head_mult, hp), 1.0 / rifle.fire_rate)
	var blast: float = shotgun.damage * shotgun.pellets
	var shotgun_ok: bool = blast * shotgun.close_mult < hp and blast * shotgun.close_mult * shotgun.head_mult >= hp and blast >= hp * 0.5
	var rail_ok: bool = rail.damage < hp and rail.damage * rail.head_mult >= hp
	var sword = pl.sword
	var combo: float = sword.cut_damage(1.0, 1.0) * (sword.combo_hits - 1) + sword.cut_damage(1.0, sword.finisher_mult)
	var sword_ok: bool = combo >= hp and sword.cut_damage(1.0, 1.0) * (sword.combo_hits - 1) < hp
	var hook: float = pl.melee.damage * pl.grapple.hook_punch_mult
	var targets: bool = rifle_s >= 0.7 and rifle_s <= 1.2 and rifle_head_s < rifle_s and shotgun_ok and rail_ok and sword_ok and hook < hp
	var readouts: bool = rifle.lab_readout().contains("hits") and sword.lab_readout().contains("slashes") and pl.melee.lab_readout().contains("hook punch")
	_check("pvp damage: rifle %.2f s body / %.2f s head; shotgun 2 to the body (point blank too), 1 to the head point blank; rail: a full charge kills to the head only; a running sword combo kills; a hook punch doesn't one-shot; the Lab shows each one's time to kill" % [rifle_s, rifle_head_s],
		targets and readouts, [rifle_s, rifle_head_s, shotgun_ok, rail_ok, sword_ok, hook, readouts])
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
	var helmet: Vector3 = r._head.global_transform * Vector3(0, 0.12, 0)
	var head_at: Vector3 = Vector3(helmet.x, helmet.y, helmet.z + 0.4)   # (on the hit capsule's skin)
	var belly_at: Vector3 = r.global_position + Vector3(0, 0.9, 0.4)
	C.head_mult = rifle.head_mult
	var head_hit = r.take_hit(rifle.damage, head_at)
	var body_hit = r.take_hit(rifle.damage, belly_at)
	C.head_mult = 1.0
	var no_bonus = r.take_hit(rifle.damage, head_at)   # (a sword cut, a slam: no head bonus)
	var on_players: bool = head_hit.crit and is_equal_approx(head_hit.damage, rifle.damage * rifle.head_mult) \
		and not body_hit.crit and is_equal_approx(body_hit.damage, rifle.damage) and not no_bonus.crit and is_equal_approx(no_bonus.damage, rifle.damage)
	# Their guard: a block, a perfect guard and a break play here (sound and sparks); junk doesn't.
	net.remotes[5] = r
	r.visible = true
	var seen0: int = net.blocks_seen
	for ev: Array in [["block", ["shot"]], ["block", ["perfect"]], ["guard_break", []], ["block", ["nonsense"]], ["block", [7]]]:
		net._show_event(5, ev[0], ev[1])
	var guard_shown: bool = net.blocks_seen - seen0 == 3
	net.remotes.erase(5)
	_check("pvp damage: a friend's guard blocking, perfect guards and breaking play on your screen (sound and sparks), so you know you hit a guard",
		guard_shown, net.blocks_seen - seen0)
	r.queue_free()
	var dm = load("res://scenes/enemies/target.tscn").instantiate()
	current_scene.add_child(dm)
	dm.global_position = pl.global_position + Vector3(4, 0, -4)
	await _frames(2)
	var top: Vector3 = dm.global_position + Vector3.UP * (dm.visual.position.y + dm.head_height + 0.1)
	C.head_mult = rail.head_mult
	var e_head = dm.take_hit(5.0, top)
	C.head_mult = 1.0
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
	var held: bool = is_equal_approx(rifle.damage, 12.0) and is_equal_approx(sword.damage, 30.0) and lab.held("Assault rifle", "damage") \
		and not lab.held("Assault rifle", "crosshair") and not lab.held("Assault rifle", "head_mult") and float(lab._overrides["Assault rifle"]["damage"]) == 99.0
	lab.set_value("Assault rifle", "damage", 50.0)   # (tweaking it while in their game: theirs still counts)
	var theirs_win: bool = is_equal_approx(rifle.damage, 12.0)
	net.tuning.take(7, [net.Msg.TUNING, {"Assault rifle/damage": 500.0}])   # (not the host)
	theirs_win = theirs_win and is_equal_approx(rifle.damage, 12.0)
	net.tuning.reset()   # (leaving)
	var mine_again: bool = is_equal_approx(rifle.damage, 50.0) and not lab.held("Assault rifle", "damage")
	lab.set_value("Assault rifle", "damage", null)
	var defaults_back: bool = is_equal_approx(rifle.damage, float(mine["Assault rifle/damage"])) and is_equal_approx(sword.damage, float(mine["Sword/damage"]))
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
