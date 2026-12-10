extends "res://tests/smoke/net.gd"
## Smoke test, part: the fight kit (docs/boss_kit.md): the shared language between your side and
## the enemies built on the kit (HitInfo, hit tags, move flags, the threats the reader sees).
## (A chain: each part extends the one before; tests/smoke_test.gd runs them all.)
## Untyped on purpose, like the runner: naming a game class that uses an autoload breaks the compile.

const HIT_INFO := "res://scripts/kit/hit_info.gd"


func _kit_checks(player) -> void:
	await _kit_language_checks(player)
	await _kit_dodge_guard_checks(player)
	await _kit_strike_checks(player)
	await _kit_threat_checks(player)
	await _kit_fighter_data_checks()
	_kit_picker_checks()
	await _kit_fighter_checks(player)


# Old hits speak in names: the names' rules become flags and tags (the floor can't be dodged
# or blocked, a grab can't be blocked, a blade or fist is "melee"), so nothing old changes.
func _kit_language_checks(_player) -> void:
	var HI = load(HIT_INFO)
	var lava = HI.from_source(10.0, Vector3.ZERO, "lava")
	var grab = HI.from_source(10.0, Vector3.FORWARD, "shrike grab")
	var cut = HI.from_source(10.0, Vector3.FORWARD, "duelist lunge")
	var shot = HI.from_source(10.0, Vector3.FORWARD, "turret shot")
	var rows := [
		[lava.can_dodge(), lava.can_block(), lava.has("melee")],
		[grab.can_dodge(), grab.can_block(), grab.can_parry(), grab.has("melee")],
		[cut.can_dodge(), cut.can_block(), cut.can_parry(), cut.has("melee")],
		[shot.can_dodge(), shot.can_block(), shot.has("melee"), shot.posture == 10.0],
	]
	_check("kit language: an old named hit becomes flags and tags (lava: no dodge, no block; a grab: no block; a lunge: melee; a shot: plain)",
		rows == [[false, false, false], [true, false, false, true], [true, true, true, true], [true, true, false, true]], rows)


# Your way out of a hit reads the hit's flags: the perfect dodge slips anything dodgeable but not
# an undodgeable one; the untouchable start is its own switch (off: a hit past the perfect window
# lands); the guard stops what's blockable, never perfect-guards an unparryable one, and lets an
# unblockable one straight through.
func _kit_dodge_guard_checks(player) -> void:
	var HI = load(HIT_INFO)
	var fx = root.get_node("Fx")
	var dash = player.dash
	var hp0: float = player.max_health
	var took := func(h) -> float:
		player.health = hp0
		player.receive_hit(h)
		return hp0 - player.health
	# Perfect dodge window open.
	dash._since = 0.0
	var dodged: float = took.call(HI.make(20.0, Vector3.FORWARD, "test"))
	dash._since = 0.0
	var undodged: float = took.call(HI.make(20.0, Vector3.FORWARD, "test", HI.UNDODGEABLE))
	fx.clear()
	# Past the window: the untouchable start decides.
	var was_start: bool = dash.untouchable_start
	var was_souls: bool = player.souls_rules
	player.souls_rules = false
	dash.untouchable_start = false
	dash._since = 99.0
	dash._iframes = 0.0
	dash.charges = float(dash.max_charges())
	dash.start(Vector3.ZERO, Vector3.FORWARD)
	var iframes_off: float = dash._iframes
	dash._since = 99.0
	var late_off: float = took.call(HI.make(20.0, Vector3.FORWARD, "test"))
	dash.untouchable_start = true
	dash._iframes = 0.0
	dash.start(Vector3.ZERO, Vector3.FORWARD)
	var iframes_on: float = dash._iframes
	dash._since = 99.0
	var late_on: float = took.call(HI.make(20.0, Vector3.FORWARD, "test"))
	dash.untouchable_start = was_start
	player.souls_rules = was_souls
	dash.reset()
	dash._iframes = 0.0
	fx.clear()
	_check("kit dodge: the perfect dodge slips a dodgeable hit, never an undodgeable one; the untouchable start is its own switch (off by default)",
		dodged == 0.0 and undodged == 20.0 and not was_start and iframes_off == 0.0 and late_off == 20.0 and iframes_on > 0.0 and late_on == 0.0,
		[dodged, undodged, was_start, iframes_off, late_off, iframes_on, late_on])
	# The guard (facing the hit).
	var sword = player.sword
	var fwd: Vector3 = -player.camera.global_basis.z
	var toward_you := Vector3(-fwd.x, 0.0, -fwd.z).normalized()
	var guard := func(perfect: bool) -> void:
		sword.guarding = true
		sword._perfect_ok = perfect
		sword._guard_t = 0.0 if perfect else 99.0
		sword.meter = sword.guard_meter
	guard.call(true)
	var perfect_plain: float = took.call(HI.make(20.0, toward_you, "test"))
	guard.call(true)
	var perfect_unparry: float = took.call(HI.make(20.0, toward_you, "test", HI.UNPARRYABLE))
	guard.call(false)
	var unblockable: float = took.call(HI.make(20.0, toward_you, "test", HI.UNBLOCKABLE))
	sword.guarding = false
	sword.riposte_ready = false
	sword.meter = sword.guard_meter
	player.health = hp0
	fx.clear()
	var blocked_left: float = 20.0 * (1.0 - clampf(sword.guard_block, 0.0, 1.0))
	_check("kit guard: a perfect guard stops a parryable hit whole, only blocks an unparryable one, and an unblockable one goes straight through",
		perfect_plain == 0.0 and is_equal_approx(perfect_unparry, blocked_left) and unblockable == 20.0,
		[perfect_plain, perfect_unparry, blocked_left, unblockable])


# Your hits on an enemy built on the kit arrive as one HitInfo: the weapon's own tags and
# posture push (its WeaponDef), plus how it lands (a cut is melee, a slam a slam, an
# explosive's blast "explosive"). Something without receive_hit still gets the old take_hit.
func _kit_strike_checks(_player) -> void:
	var combat = load("res://scripts/combat/combat.gd")
	var weapons = load("res://scripts/weapons/weapons.gd")
	var stub_src := GDScript.new()
	stub_src.source_code = "extends Node3D\nvar got = null\nfunc receive_hit(h):\n\tgot = h\n\treturn load(\"res://scripts/combat/hit_result.gd\").new()\n"
	stub_src.reload()
	var stub := Node3D.new()
	stub.set_script(stub_src)
	root.add_child(stub)
	stub.global_position = Vector3(0, 1, -40)
	var old_src := GDScript.new()
	old_src.source_code = "extends Node3D\nvar took = -1.0\nfunc take_hit(a, _at):\n\ttook = a\n\treturn load(\"res://scripts/combat/hit_result.gd\").new()\n"
	old_src.reload()
	var old := Node3D.new()
	old.set_script(old_src)
	root.add_child(old)
	var at := stub.global_position
	var seen := {}
	for id: StringName in [&"rifle", &"sniper", &"sword"]:
		combat.arm(weapons.def(weapons.slot_of(id)))
		combat.strike(stub, &"punch" if id == &"sword" else &"hit", 10.0, at)
		combat.disarm()
		seen[id] = [Array(stub.got.tags), stub.got.posture]
	combat.strike(stub, &"slam", 10.0, at)
	seen["slam"] = Array(stub.got.tags)
	combat.source = &"explosive"
	combat.strike(stub, &"hit", 10.0, at)
	combat.source = &""
	seen["explosive"] = Array(stub.got.tags)
	var clean: bool = combat.hit_tags.is_empty() and combat.posture_mult == 1.0
	combat.strike(old, &"hit", 7.0, at)
	var old_took: float = old.took
	stub.free()
	old.free()
	var ok: bool = seen[&"rifle"] == [["bullet"], 10.0] and seen[&"sniper"] == [["bullet", "precise"], 15.0] \
		and seen[&"sword"][0] == ["melee", "blade"] and seen["slam"] == ["slam"] and seen["explosive"] == ["explosive"] \
		and clean and old_took == 7.0
	_check("kit strike: a hit on a kit enemy carries its weapon's tags and posture push and how it lands (cut: melee, slam, blast: explosive); old enemies still get take_hit",
		ok, [seen, clean, old_took])


# What you do, as the enemies see it: over one (ABOVE), healing near it (HEAL), and a one-off
# a weapon or ability announces where it happens (a BLAST) - no names anywhere.
func _kit_threat_checks(player) -> void:
	var reader = load("res://scripts/combat/threat_reader.gd").find(self)
	var tg = load("res://scenes/enemies/target.tscn").instantiate()
	root.add_child(tg)
	tg.global_position = Vector3(30, 0, -30)
	_put(player, Vector3(30, 9, -30))
	await _frames(2)
	var over: int = reader.read(tg)
	_put(player, Vector3(30, 1, -10))
	await _frames(2)
	var beside: int = reader.read(tg)
	reader.announce(reader.BLAST, tg.global_position + Vector3(1, 0, 0), 3.0, 0.5)
	await _frames(2)
	var blasted: int = reader.read(tg)
	# Drinking a heal in sight of it (and not when you aren't).
	var calm: int = reader.read(tg)
	var was_souls: bool = player.souls_rules
	player.souls_rules = true
	player.items.get_item(&"heal").charges = 1.0
	player.health = player.max_health * 0.5
	var drank: bool = player.items.use(&"use")
	await _frames(2)
	var healing: int = reader.read(tg)
	await _frames(120)   # (the drink ends)
	player.souls_rules = was_souls
	player.health = player.max_health
	tg.free()
	_check("kit threats: an enemy sees you over it (ABOVE, not when beside it), healing near it (HEAL, only while drinking) and a one-off announced at it (BLAST)",
		over & reader.ABOVE != 0 and beside & reader.ABOVE == 0 and blasted & reader.BLAST != 0 \
		and calm & reader.HEAL == 0 and drank and healing & reader.HEAL != 0,
		[reader.names_of(over), reader.names_of(beside), reader.names_of(blasted), reader.names_of(calm), drank, reader.names_of(healing)])


# Every fighter's data matches its scene: each move has its animation, the animation winds up
# (tell), every hit shape it switches on exists and has a hit, it gives you an opening
# (recover), and the wind-up has a sound you can fight by ear.
func _kit_fighter_data_checks() -> void:
	var bad := []
	var cmds = root.get_node("Lab").get_node_or_null("ConsoleCommands")
	var names: Array = load("res://scripts/lab/console_commands.gd").fighter_names()
	var sfx = root.get_node("Sfx")
	for n: String in names:
		var f = (load("res://scenes/kit/%s.tscn" % n) as PackedScene).instantiate()
		var anim: AnimationPlayer = f.get_node_or_null("Moves")
		var shapes := {}
		for s in f.find_children("*", "Area3D", true, false):
			if s.get_script() == load("res://scripts/kit/hit_shape.gd"):
				shapes[StringName(s.name)] = true
		if f.def == null or anim == null:
			bad.append([n, "needs a def and a Moves player"])
			f.free()
			continue
		for m in f.def.moves:
			if m == null or not anim.has_animation(m.id):
				bad.append([n, m.id if m != null else "null move", "no animation"])
				continue
			var a: Animation = anim.get_animation(m.id)
			var calls := {}
			var on_shapes := []
			for t in a.get_track_count():
				if a.track_get_type(t) != Animation.TYPE_METHOD:
					continue
				for k in a.track_get_key_count(t):
					var meth: StringName = a.method_track_get_name(t, k)
					calls[meth] = true
					if meth == &"strike_on":
						on_shapes.append(StringName(a.method_track_get_params(t, k)[0]))
			var hit_shapes: Array = m.hits.map(func(h) -> StringName: return h.shape)
			for s: StringName in on_shapes:
				if not shapes.has(s) or not hit_shapes.has(s):
					bad.append([n, m.id, "strike_on %s: no such HitShape or no hit for it" % s])
			if not calls.has(&"tell") or not calls.has(&"recover") or on_shapes.is_empty():
				bad.append([n, m.id, "needs tell, strike_on and recover", calls.keys()])
			if m.tell_sound == "" or not sfx.BANK.has(m.tell_sound):
				bad.append([n, m.id, "tell sound '%s' isn't a sound" % m.tell_sound])
			for fu: StringName in m.followups:
				if not f.def.moves.any(func(o) -> bool: return o != null and o.id == fu):
					bad.append([n, m.id, "follow-up %s isn't one of its moves" % fu])
		f.free()
	_check("kit fighters: every move has its animation, winds up (tell) with a sound, hits with shapes that exist, gives an opening (recover)",
		not names.is_empty() and bad.is_empty() and cmds != null, [names, bad])


# The picker: only moves allowed now (range, angle, situation, cooldown; weight 0 = only as a
# follow-up), by weight, and a range curve that's 0 somewhere keeps it out there.
func _kit_picker_checks() -> void:
	var MP = load("res://scripts/kit/move_picker.gd")
	var MD = load("res://scripts/kit/move_def.gd")
	var a = MD.new()
	a.id = &"a"
	a.max_range = 4.0
	a.weight = 1.0
	var b = MD.new()
	b.id = &"b"
	b.max_range = 4.0
	b.weight = 3.0
	var far = MD.new()
	far.id = &"far"
	far.min_range = 5.0
	far.max_range = 10.0
	var only_after = MD.new()
	only_after.id = &"after"
	only_after.weight = 0.0
	only_after.max_range = 99.0
	var moves: Array[MoveDef] = [a, b, far, only_after]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var count := {}
	for i in 2000:
		var m = MP.pick(moves, &"fight", 1, 2.0, 10.0, {}, rng)
		count[m.id] = int(count.get(m.id, 0)) + 1
	var share_b := float(count.get(&"b", 0)) / 2000.0
	var cooled = MP.pick(moves, &"fight", 1, 2.0, 10.0, {&"a": 0.5, &"b": 0.2}, rng)
	var behind = MP.pick(moves, &"fight", 1, 2.0, 120.0, {}, rng)
	var at_far = MP.pick(moves, &"fight", 1, 7.0, 10.0, {}, rng)
	var other_situation = MP.pick(moves, &"chase", 1, 2.0, 10.0, {}, rng)
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(1, 1))
	curve.bake()
	far.weight_by_range = curve
	var curve_low: float = MP.weight_at(far, 5.0)
	var curve_high: float = MP.weight_at(far, 10.0)
	_check("kit picker: by weight (1 vs 3), never one cooling down, out of its angle or range, in another situation, or weight 0; a range curve scales it",
		count.keys().size() == 2 and absf(share_b - 0.75) < 0.04 and cooled == null and behind == null \
		and at_far == far and other_situation == null and curve_low == 0.0 and curve_high == 1.0,
		[count, share_b, cooled, behind, at_far.id if at_far != null else null, other_situation, curve_low, curve_high])


# The test dummy for real: a move plays its animation, its wind-up comes first, its hit
# lands on you exactly once while the shape is on (not out of reach), a follow-up chains,
# its brain walks in and picks a move that fits the distance, your hits land as HitInfo
# (head hits crit), it dies and goes. Also the console brings one in, facing you.
func _kit_fighter_checks(player) -> void:
	var cmds = root.get_node("Lab").get_node("ConsoleCommands")
	var boss = get_first_node_in_group("boss")
	var boss_was = boss.active if boss != null else false
	if boss != null:
		boss.active = false
	var floor_box := _test_box(Vector3(300, -0.5, 300), Vector3(60, 1, 60))
	var inv: bool = player.invulnerable
	player.invulnerable = false
	player.rotation.y = 0.0   # facing -Z
	_put(player, Vector3(300, 1, 300))
	await _frames(3)
	var f = cmds.spawn_fighter("test_dummy")
	if f == null:
		_check("kit fighter: the console brings the test dummy in", false)
		return
	f.target = player
	_check("kit fighter: the console brings one in 7 m in front of you, facing you", f.global_position.distance_to(Vector3(300, 1.5, 293)) < 0.6 and f.angle_to_target() < 5.0,
		[f.global_position, f.angle_to_target()])
	f.brain_on = false
	await _frames(30)   # (it lands)
	# A swing in reach: wind-up first, then exactly one hit of 18.
	_put(player, Vector3(f.global_position.x, 1.0, f.global_position.z + 2.0))
	player.health = player.max_health
	var log := []
	var on_start := func(id: StringName) -> void: log.append(["start", id, f.stage])
	var on_end := func(id: StringName) -> void: log.append(["end", id])
	var on_struck := func(h) -> void: log.append(["struck", h.amount, Array(h.tags)])
	f.move_started.connect(on_start)
	f.move_ended.connect(on_end)
	f.struck.connect(on_struck)
	var sw = f.def.moves.filter(func(m) -> bool: return m.id == &"swipe")[0]
	var chance_was: float = sw.followup_chance
	sw.followup_chance = 0.0
	var started: bool = f.force_move(&"swipe")
	var tell_first: bool = f.stage == f.Stage.TELL
	await _frames(int(1.5 * 60))
	var lost: float = player.max_health - player.health
	_check("kit fighter: a move winds up first, then its hit lands on you exactly once (18), then it ends",
		started and tell_first and lost == 18.0 and log.size() == 3 and log[1][0] == "struck" and log[2] == ["end", &"swipe"] and f.move == null,
		[started, tell_first, lost, log])
	# Out of reach: the same swing misses.
	log.clear()
	_put(player, Vector3(f.global_position.x, 1.0, f.global_position.z + 6.0))
	player.health = player.max_health
	f.force_move(&"swipe")
	await _frames(int(1.5 * 60))
	_check("kit fighter: out of reach, the swing misses (its hit shape decides, not the distance)",
		player.health == player.max_health and not log.any(func(e) -> bool: return e[0] == "struck"), log)
	# A follow-up chains in at chain().
	log.clear()
	sw.followup_chance = 1.0
	_put(player, Vector3(f.global_position.x, 1.0, f.global_position.z + 2.0))
	player.health = player.max_health
	f.force_move(&"swipe")
	await _frames(int(2.6 * 60))
	sw.followup_chance = chance_was
	var starts: Array = log.filter(func(e) -> bool: return e[0] == "start").map(func(e) -> StringName: return e[1])
	var hits: int = log.filter(func(e) -> bool: return e[0] == "struck").size()
	_check("kit fighter: a follow-up chains in (swipe, then swipe_back), each hit landing once",
		starts == [&"swipe", &"swipe_back"] and hits == 2 and player.max_health - player.health == 32.0, [log, player.health])
	# The brain: you at 6 m in front, it picks the move that fits (the lunge, 3.5-8 m).
	log.clear()
	player.health = player.max_health
	player.invulnerable = true
	_put(player, Vector3(f.global_position.x, 1.0, f.global_position.z + 6.0))
	f.cooling.clear()
	f.brain_on = true
	f._rest = 0.0
	await _frames(20)
	var first_pick: Variant = log[0][1] if not log.is_empty() else null
	f.brain_on = false
	await _frames(int(2.0 * 60))
	_check("kit fighter: its brain picks a move that fits the distance (6 m: the lunge)", first_pick == &"lunge", log)
	# Too far for any move: it walks in (its Mover).
	_put(player, Vector3(f.global_position.x, 1.0, f.global_position.z + 16.0))
	await _frames(2)
	var far0: float = f._dist()
	f.brain_on = true
	f.cooling.clear()
	f._rest = 9.0   # (no move yet: only walking)
	await _frames(60)
	var far1: float = f._dist()
	f.brain_on = false
	await _frames(20)
	_check("kit fighter: too far for its moves, it walks toward you", far0 - far1 > 3.0, [far0, far1])
	player.invulnerable = false
	# Your hits: a HitInfo through Combat.strike; a head hit with a head bonus crits.
	var CB = load("res://scripts/combat/combat.gd")
	var hp0: float = f.health.health
	var body_r = CB.strike(f, &"hit", 10.0, f.global_position + Vector3.UP * 1.0)
	CB.head_mult = 2.0
	var head_r = CB.strike(f, &"hit", 10.0, f.global_position + Vector3.UP * 1.8)
	CB.head_mult = 1.0
	var took: float = hp0 - f.health.health
	_check("kit fighter: your hits land on it (body 10, head 10 x2 as a critical)",
		body_r.damage == 10.0 and not body_r.crit and head_r.damage == 20.0 and head_r.crit and took == 30.0,
		[body_r.damage, body_r.crit, head_r.damage, head_r.crit, took])
	# It dies and goes.
	var died := [false]
	f.died.connect(func() -> void: died[0] = true)
	var kill_r = CB.strike(f, &"hit", 9999.0, f.global_position + Vector3.UP)
	var dead_state: bool = f.situation == &"dead"
	var ref: WeakRef = weakref(f)
	await create_timer(f.corpse_time + 0.3).timeout
	_check("kit fighter: it dies (killed, dead, gone after its corpse time)", kill_r.killed and died[0] and dead_state and ref.get_ref() == null,
		[kill_r.killed, died[0], dead_state])
	await _hitstop_over()
	floor_box.queue_free()
	player.health = player.max_health
	player.invulnerable = inv
	player.velocity = Vector3.ZERO
	if boss != null:
		boss.active = boss_was
