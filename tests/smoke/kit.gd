extends "res://tests/helpers/suite.gd"
## Fight kit (docs/boss_kit.md): the shared language between your side and
## the enemies built on the kit (HitInfo, hit tags, move flags, the threats the reader sees).

const HIT_INFO := "res://scripts/combat/hit_info.gd"


func sections() -> Array:
	return [
		section("ttk_a", "How long the weapons take to kill, fired for real (a third of them; tests/data/weapon_ttk.tres)", func() -> void: await _kit_weapon_ttk(_p(), 0, 3)),
		section("ttk_b", "The second third of the weapons", func() -> void: await _kit_weapon_ttk(_p(), 1, 3)),
		section("ttk_c", "The last third of the weapons", func() -> void: await _kit_weapon_ttk(_p(), 2, 3)),
		section("kit", "What every enemy is made of: hits, dodging and guarding them, moves, phases, arenas, its shots", func() -> void: await _kit_checks(_p())),
		section("restingparts", "What your shots hit on an enemy moves along only while somebody looks for it, and the first shot finds it; the kept lists are the ones worked out anew", func() -> void: await _kit_resting_checks(_p())),
		section("hits", "One description of a hit for everyone: push, lift, pull, how heavy", func() -> void: await _hit_move_checks(_p())),
		section("kitmode", "A fight from its mode file: its arena, the 3-2-1, dying, winning", func() -> void: await _kit_mode_checks()).on_main(),
	]


func _kit_checks(player) -> void:
	await _kit_language_checks(player)
	await _kit_dodge_guard_checks(player)
	await _kit_strike_checks(player)
	await _kit_threat_checks(player)
	_kit_fighter_data_checks()
	_kit_new_enemy_checks()
	_kit_list_checks()
	_kit_charge_checks()
	_kit_picker_checks()
	await _kit_fighter_checks(player)
	_kit_reflex_habit_checks()
	await _kit_body_checks(player)
	await _kit_feel_checks(player)
	await _kit_arena_checks(player)
	await _kit_ui_checks(player)
	await _boss_mark_checks(player)
	_one_mark_checks(player)
	await _kit_heal_checks(player)
	await _kit_phase_checks(player)
	await _kit_fixes_1212(player)
	await _kit_fixes_1212b(player)
	await _kit_indoor_checks(player)
	await _kit_shot_checks(player)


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
		sword.guard.up = true
		sword.guard._fresh = perfect
		sword.guard.time = 0.0 if perfect else 99.0
		sword.guard.meter = sword.st.guard_meter
	guard.call(true)
	var perfect_plain: float = took.call(HI.make(20.0, toward_you, "test"))
	guard.call(true)
	var perfect_unparry: float = took.call(HI.make(20.0, toward_you, "test", HI.UNPARRYABLE))
	guard.call(false)
	var unblockable: float = took.call(HI.make(20.0, toward_you, "test", HI.UNBLOCKABLE))
	sword.guard.up = false
	sword.guard.riposte_ready = false
	sword.guard.meter = sword.st.guard_meter
	player.health = hp0
	fx.clear()
	var blocked_left: float = 20.0 * (1.0 - clampf(sword.st.guard_block, 0.0, 1.0))
	_check("kit guard: a perfect guard stops a parryable hit whole, only blocks an unparryable one, and an unblockable one goes straight through",
		perfect_plain == 0.0 and is_equal_approx(perfect_unparry, blocked_left) and unblockable == 20.0,
		[perfect_plain, perfect_unparry, blocked_left, unblockable])


# Your hits on an enemy built on the kit arrive as one HitInfo: the weapon's own tags and
# posture push (its WeaponDef), plus how it lands (a cut is melee, a slam a slam, an
# explosive's blast "explosive"). Something without receive_hit still gets the old take_hit.
func _kit_strike_checks(_player) -> void:
	var combat = _combat()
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
		combat.strike(stub, &"punch" if id == &"sword" else &"hit", 5.0, at)   # (5 damage pushes posture 10: posture counts in your health)
		combat.disarm()
		seen[id] = [Array(stub.got.tags), stub.got.posture]
	combat.strike(stub, &"slam", 10.0, at)
	seen["slam"] = Array(stub.got.tags)
	combat.now.source = &"explosive"
	combat.strike(stub, &"hit", 10.0, at)
	combat.now.source = &""
	seen["explosive"] = Array(stub.got.tags)
	var clean: bool = combat.now.tags.is_empty() and combat.now.posture_mult == 1.0
	combat.strike(old, &"hit", 7.0, at)
	var old_took: float = old.took
	# A new kind of hit is a file, no code: a kick (melee, kick), that old enemies take as a punch.
	var kinds = load("res://scripts/combat/hit_kinds.gd")
	var kick = load("res://scripts/combat/hit_kind.gd").new()
	kick.id = &"kick"
	kick.tags = PackedStringArray(["melee", "kick"])
	kick.answers = PackedStringArray(["take_punch"])
	kinds.of(&"hit")   # (the files first)
	kinds._by_id[&"kick"] = kick
	combat.strike(stub, &"kick", 10.0, at)
	seen["kick"] = Array(stub.got.tags)
	var puncher_src := GDScript.new()
	puncher_src.source_code = "extends Node3D\nvar how = \"\"\nfunc take_hit(_a, _at):\n\thow = \"hit\"\n\treturn null\nfunc take_punch(_a, _at):\n\thow = \"punch\"\n\treturn null\n"
	puncher_src.reload()
	var puncher := Node3D.new()
	puncher.set_script(puncher_src)
	root.add_child(puncher)
	combat.strike(puncher, &"kick", 10.0, at)
	var kick_answered: String = puncher.how
	puncher.free()
	kinds._by_id.erase(&"kick")
	stub.free()
	old.free()
	var ok: bool = seen[&"rifle"] == [["bullet"], 10.0] and seen[&"sniper"] == [["bullet", "precise"], 15.0] \
		and seen[&"sword"][0] == ["melee", "blade"] and seen["slam"] == ["slam"] and seen["explosive"] == ["explosive"] \
		and clean and old_took == 7.0 and seen["kick"] == ["melee", "kick"] and kick_answered == "punch"
	_check("kit strike: a hit on a kit enemy carries its weapon's tags and posture push and how it lands (cut: melee, slam, blast: explosive); old enemies still get take_hit; a new kind of hit (a kick) is only a file",
		ok, [seen, clean, old_took, kick_answered])


# What you do, as the enemies see it: over one (ABOVE), healing near it (HEAL), and a one-off
# a weapon or ability announces where it happens (a BLAST) - no names anywhere.
func _kit_threat_checks(player) -> void:
	var reader = load("res://scripts/combat/threat_reader.gd").find(tree)
	var tg = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	root.add_child(tg)
	tg.add_to_group(reader.WATCHERS)   # (a stand-in for an enemy that reads you: only those are worked out)
	tg.global_position = Vector3(30, 0, -30)
	var quiet = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()   # (an enemy that doesn't read you, beside it)
	root.add_child(quiet)
	quiet.global_position = Vector3(30.5, 0, -30)
	_put(player, Vector3(30, 9, -30))
	await _frames(2)
	var over: int = reader.read(tg)
	var quiet_read: int = reader.read(quiet)
	quiet.free()
	_put(player, Vector3(30, 1, -10))
	await _frames(2)
	var beside: int = reader.read(tg)
	reader.announce(reader.BLAST, tg.global_position + Vector3(1, 0, 0), 3.0, 0.5)
	await _frames(2)
	var blasted: int = reader.read(tg)
	# A dash, a landing and a hook are each seen from as far as their own setting says (20 m away here), not from where a heal is.
	var heal_was: float = reader.heal_range
	reader.heal_range = 1.0
	var noticed := []
	for c: Array in [["dash_seen_range", reader.DASHED, func() -> void: player.dashed.emit()], ["land_seen_range", reader.LAND, func() -> void: player.landed.emit(8.0)], ["hook_seen_range", reader.HOOKED, func() -> void: player.did.emit(&"hooked")]]:
		var own: float = reader.get(c[0])
		for far: float in [own, 10.0]:
			reader.set(c[0], far)
			c[2].call()
			await _frames(2)
			noticed.append(reader.read(tg) & c[1] != 0)
			await _until(func() -> bool: return reader.read(tg) & c[1] == 0, 60)
		reader.set(c[0], own)
	reader.heal_range = heal_was
	_check("kit threats: an enemy 20 m away notices your dash, your landing and your hook, each only within its own distance", noticed == [true, false, true, false, true, false], noticed)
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
	_check("kit threats: an enemy sees you over it (ABOVE, not when beside it), healing near it (HEAL, only while drinking) and a one-off announced at it (BLAST); one that doesn't read you isn't worked out",
		over & reader.ABOVE != 0 and beside & reader.ABOVE == 0 and blasted & reader.BLAST != 0 \
		and calm & reader.HEAL == 0 and drank and healing & reader.HEAL != 0 and quiet_read == 0,
		[reader.names_of(quiet_read), reader.names_of(over), reader.names_of(beside), reader.names_of(blasted), reader.names_of(calm), drank, reader.names_of(healing)])


# Nothing is wrong with any enemy's scene or files, by the list the editor's yellow triangle and the game's errors read too
# (FighterCheck): the parts by their right names, each move's animation, wind-up, sound, hits that something switches on, its opening...
# Each scene has the node that shows it in Godot. Then that the list finds things: one mistake at a time in the enemy you copy from.
func _kit_fighter_data_checks() -> void:
	var FC = load("res://scripts/enemies/fighter/fighter_check.gd")
	var sounds: Dictionary = root.get_node("Sfx").bank
	const COPY_ME := "res://scenes/enemies/_template/new_enemy.tscn"
	var scenes: Array = load("res://scripts/lab/fight_commands.gd").fighter_names().map(func(n: String) -> String: return "res://scenes/enemies/%s.tscn" % n)
	var known: Array = load("res://scripts/lab/lab_enemy_tabs.gd").all_defs()
	var bad := []
	for path: String in scenes + [COPY_ME]:
		var f = (load(path) as PackedScene).instantiate()
		for line: String in FC.problems(f, sounds):
			bad.append([path.get_file(), line])
		if path != COPY_ME and not known.has(f.def):
			bad.append([path.get_file(), "its file isn't resources/enemies/NAME/NAME.tres: it has no place in the Lab until one is there"])
		if f.get_node_or_null("Check") == null or f.get_node("Check").get_script() != load("res://scripts/enemies/fighter/enemy_scene_check.gd") or f.get_node("Check").owner != f:
			bad.append([path.get_file(), "no Check node: Godot can't show what's wrong with it"])
		f.free()
	_check("kit fighters: nothing is wrong with any enemy's scene or files (FighterCheck), and each can show it in Godot (its Check node)",
		scenes.size() >= 17 and bad.is_empty() and root.get_node("Lab").console.fights != null, [scenes.size(), bad])
	# One mistake at a time in the enemy you copy from (the same ones are made in the editor: tests/editor_enemies.gd, in tests/editor_check.tscn).
	var Mistakes = load("res://tests/editor_enemies.gd")
	var ask := func(f: Node) -> PackedStringArray:
		var said: PackedStringArray = FC.problems(f, sounds)
		f.free()
		return said
	var missed := Array(Mistakes.missed(ask))
	var hums = Mistakes.own_copy(COPY_ME)   # (a sound's name: only the running game knows them)
	hums.def.moves[0].tell.named = "wnidup"
	if not Mistakes.named(ask.call(hums), "no sound called \"wnidup\""):
		missed.append("a sound there isn't")
	var after: PackedStringArray = ask.call((load(COPY_ME) as PackedScene).instantiate())
	_check("kit fighters: a mistake in an enemy's scene or files is named in words (%d of them tried, none left behind in the template)" % (Mistakes.mistakes().size() + 1),
		missed.is_empty() and after.is_empty(), [missed, after])


# The script that makes a new enemy out of the template: files of its own under its own name, that ask for nothing there isn't and nothing of the
# template's, and the place in KILLS its way to die goes to.
func _kit_new_enemy_checks() -> void:
	var Maker = load("res://scenes/enemies/_template/make_enemy.gd")
	var made: Dictionary = Maker.files("zz_try", "Zz \"Try\"")
	var bad := []
	for path: String in made:
		if FileAccess.file_exists(path) or not path.contains("zz_try") or made[path].contains("uid://") or made[path].contains("_template"):
			bad.append(path)
		for asked: RegExMatch in RegEx.create_from_string("path=\"(res://[^\"]+)\"").search_all(made[path]):
			if not made.has(asked.get_string(1)) and not FileAccess.file_exists(asked.get_string(1)):
				bad.append([path, asked.get_string(1)])
	var scene: String = made.get("res://scenes/enemies/%s.tscn" % "zz_try", "")
	var its: String = made.get("res://resources/enemies/%s/%s.tres" % ["zz_try", "zz_try"], "")
	var listed: Array = Array(_files_in("res://scripts", ".gd", 300)).filter(func(f: String) -> bool: return FileAccess.get_file_as_string(f).contains(Maker.LISTED))
	_check("kit fighters: a new enemy is made out of the template with files of its own (make_enemy.gd), and there's one list its death goes into",
		made.size() == 6 and bad.is_empty() and scene.contains("name=\"ZzTry\"") and its.contains("title = \"Zz \\\"Try\\\"\"") and listed.size() == 1, [made.keys(), bad, listed])


# Lists in the Inspector that repeat a list in a script, by hand: the same names in the same order (files keep a number, or the name).
# And no file of an enemy sets a list to null: it reads as "none", and Godot keeps the setting's own value.
func _kit_list_checks() -> void:
	var hint := func(r: Resource, prop: String) -> PackedStringArray:
		for p in r.get_property_list():
			if p["name"] == prop:
				return (p["hint_string"] as String).split(",")
		return PackedStringArray()
	var move = load("res://scripts/enemies/moves/move_def.gd").new()
	var kinds: Dictionary = load("res://scripts/enemies/arena/arena_spot.gd").Kind
	var spots: Array = kinds.keys().map(func(k: String) -> String: return "%s:%d" % [k.capitalize(), kinds[k]])
	var habits: Array = Array(hint.call(move, "habit")).slice(1)
	var threats: PackedStringArray = hint.call(load("res://scripts/enemies/reactions/reflex_def.gd").new(), "threats")
	var names: Dictionary = load("res://scripts/combat/threat_reader.gd").NAMES
	var off := range(threats.size()).filter(func(i: int) -> bool: return not threats[i].to_lower().contains(String(names.get(1 << i, "?")).left(3)))   # ("Shooting near it": shot)
	_check("kit lists: what the Inspector offers for a move's spot and habit, and for a reflex, is what the game knows, in the same order",
		Array(hint.call(move, "spot")) == ["None:-1"] + spots and habits == load("res://scripts/enemies/reactions/habits.gd").NAMES and threats.size() == names.size() and off.is_empty(),
		[hint.call(move, "spot"), spots, habits, threats, off])
	var set_to_null := RegEx.create_from_string("(?m)^\\w+ = null$")
	var nulls: Array = Array(_files_in("res://resources/enemies", ".tres", 100)).filter(func(f: String) -> bool: return set_to_null.search(FileAccess.get_file_as_string(f)) != null)
	_check("kit files: no enemy's file sets anything to null (it isn't \"none\": it's the setting's own value)", nulls.is_empty(), nulls)


# A move that runs at you faster than it walks is a charge (aimed at where it meets you). Its walking speed tuned in the Lab counts at once:
# it was only looked at the first time.
func _kit_charge_checks() -> void:
	var Mistakes = load("res://tests/editor_enemies.gd")
	var f = Mistakes.own_copy(Mistakes.TEMPLATE)
	f.find_parts()
	var m = f.def.moves[1]
	Mistakes.change_calls(f, m.id, &"stop", [[1.6, &"stop", []]])   # (it runs at 16 from 0.72 on: nearly a second)
	var told := []
	for walks: float in [20.0, 4.5, 20.0]:
		f.def.walk_speed = walks
		told.append(f.aim.charges_at(m))
	f.free()
	_check("kit fighters: running at you faster than it walks is a charge, whatever its walking speed is set to by now", told == [0.0, 16.0, 0.0], told)


# The picker: only moves allowed now (range, angle, situation, cooldown; weight 0 = only as a
# follow-up), by weight, and a range curve that's 0 somewhere keeps it out there.
func _kit_picker_checks() -> void:
	var MP = load("res://scripts/enemies/moves/move_picker.gd")
	var MD = load("res://scripts/enemies/moves/move_def.gd")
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
	var cmds = root.get_node("Lab").console.fights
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
	await _kit_until_idle(f)
	var lost: float = player.max_health - player.health
	_check("kit fighter: a move winds up first, then its hit lands on you exactly once (18), then it ends",
		started and tell_first and lost == 18.0 and log.size() == 3 and log[1][0] == "struck" and log[2] == ["end", &"swipe"] and f.move == null,
		[started, tell_first, lost, log])
	# Out of reach: the same swing misses.
	log.clear()
	_put(player, Vector3(f.global_position.x, 1.0, f.global_position.z + 6.0))
	player.health = player.max_health
	f.force_move(&"swipe")
	await _kit_until_idle(f)
	_check("kit fighter: out of reach, the swing misses (its hit shape decides, not the distance)",
		player.health == player.max_health and not log.any(func(e) -> bool: return e[0] == "struck"), log)
	# A follow-up chains in at chain().
	log.clear()
	sw.followup_chance = 1.0
	_put(player, Vector3(f.global_position.x, 1.0, f.global_position.z + 2.0))
	player.health = player.max_health
	f.force_move(&"swipe")
	await _kit_until_idle(f)
	sw.followup_chance = chance_was
	var starts: Array = log.filter(func(e) -> bool: return e[0] == "start").map(func(e) -> StringName: return e[1])
	var hits: int = log.filter(func(e) -> bool: return e[0] == "struck").size()
	_check("kit fighter: a follow-up chains in (swipe, then swipe_back), each hit landing once",
		starts == [&"swipe", &"swipe_back"] and hits == 2 and player.max_health - player.health == 32.0, [log, player.health])
	# You knock it out of the first in the very tick the second would come: it doesn't come.
	sw.followup_chance = 1.0
	f.force_move(&"swipe")
	await _frames(2)
	f.chain()
	f.flinch()
	await _frames(2)
	var stopped: Array = [f.situation, f.move != null]
	# The place is closed in that very tick (a retry): nothing starts any more.
	await _until(func() -> bool: return f.situation == &"idle", 120)
	f.force_move(&"swipe")
	await _frames(2)
	var place: Node = f.get_parent()
	log.clear()
	f.chain()
	place.remove_child(f)
	await _frames(1)
	var went_on: Array = log.duplicate()
	place.add_child(f)
	f.cancel_move()
	f.back_to_it()
	sw.followup_chance = chance_was
	await _until(func() -> bool: return f.situation == &"idle", 120)
	_check("kit fighter: made to flinch in the tick a follow-up would start, it flinches, and the follow-up doesn't come", stopped == [&"flinch", false], stopped)
	_check("kit fighter: taken out of the game in the tick a follow-up would start (a retry), it starts nothing", went_on.is_empty(), went_on)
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
	var far0: float = f.distance()
	f.brain_on = true
	f.cooling.clear()
	f._rest = 9.0   # (no move yet: only walking)
	await _frames(60)
	var far1: float = f.distance()
	f.brain_on = false
	await _frames(20)
	_check("kit fighter: too far for its moves, it walks toward you", far0 - far1 > 3.0, [far0, far1])
	player.invulnerable = false
	# Your hits: a HitInfo through Combat.strike; a head hit with a head bonus crits.
	var CB = _combat()
	var hp0: float = f.health.health
	var body_r = CB.strike(f, &"hit", 5.0, f.global_position + Vector3.UP * 1.0)
	CB.now.head_mult = 2.0
	var head_r = CB.strike(f, &"hit", 5.0, f.global_position + Vector3.UP * 1.8)
	CB.now.head_mult = 1.0
	var took: float = hp0 - f.health.health
	_check("kit fighter: your hits land on it (body 5, head 5 x2 as a critical)",
		body_r.damage == 5.0 and not body_r.crit and head_r.damage == 10.0 and head_r.crit and took == 15.0,
		[body_r.damage, body_r.crit, head_r.damage, head_r.crit, took])
	# It dies and goes.
	var died := [false]
	f.died.connect(func() -> void: died[0] = true)
	var kill_r = CB.strike(f, &"hit", 9999.0, f.global_position + Vector3.UP)
	var dead_state: bool = f.situation == &"dead"
	var ref: WeakRef = weakref(f)
	await create_timer(f.corpse_time + 0.9 + 0.3).timeout   # (its death animation, then the corpse time)
	_check("kit fighter: it dies (killed, dead, gone after its corpse time)", kill_r.killed and died[0] and dead_state and ref.get_ref() == null,
		[kill_r.killed, died[0], dead_state])
	await _hitstop_over()
	floor_box.queue_free()
	player.health = player.max_health
	player.invulnerable = inv
	player.velocity = Vector3.ZERO


# Reflexes like a person: nothing before its read time, then once per sighting (if the chance
# rolls), within its budget. Habits: what you keep doing becomes your habit; a move made
# for it weighs more when the fighter answers habits.
func _kit_reflex_habit_checks() -> void:
	var RX = load("res://scripts/enemies/reactions/reflexes.gd")
	var RD = load("res://scripts/enemies/reactions/reflex_def.gd")
	var rx = RX.new()
	var r = RD.new()
	r.threats = 16   # closing in
	r.move = &"backstep"
	r.read_time = 0.3
	r.chance = 1.0
	r.cooldown = 0.0
	rx.reflexes.append(r)
	rx.budget = 2
	rx.budget_time = 10.0
	var rng := RandomNumberGenerator.new()
	var got := []
	for i in 30:   # 0.5 s of you closing in
		got.append(rx.tick(16, 3.0, 1.0 / 60.0, rng) != null)
	var first: int = got.find(true)
	var fired_once: bool = got.count(true) == 1
	rx.tick(0, 3.0, 1.0 / 60.0, rng)   # (it stops)
	var again := []
	for i in 30:
		again.append(rx.tick(16, 3.0, 1.0 / 60.0, rng) != null)
	rx.tick(0, 3.0, 1.0 / 60.0, rng)
	var third := []
	for i in 30:
		third.append(rx.tick(16, 3.0, 1.0 / 60.0, rng) != null)
	r.chance = 0.0
	var rx2 = RX.new()
	rx2.reflexes.append(r)
	var never := []
	for i in 60:
		never.append(rx2.tick(16, 3.0, 1.0 / 60.0, rng) != null)
	rx.free()
	rx2.free()
	_check("kit reflexes: none before its read time, once per sighting, again next time, never past its budget; chance 0 never",
		first >= 17 and first <= 19 and fired_once and again.count(true) == 1 and third.count(true) == 0 and never.count(true) == 0,
		[first, got.count(true), again.count(true), third.count(true), never.count(true)])
	var HB = load("res://scripts/enemies/reactions/habits.gd")
	var h = HB.new()
	for i in 600:
		h.watch(2.0, 6.0, 1.0 / 60.0)   # close and moving, 10 s
	for i in 5:
		h.hit_by(PackedStringArray(["melee", "blade"]))
	var now: Dictionary = h.current()
	for i in 3600:
		h.watch(12.0, 0.0, 1.0 / 60.0)   # then far and still for a minute
	var later: Dictionary = h.current()
	var MP = load("res://scripts/enemies/moves/move_picker.gd")
	var slam = load("res://resources/enemies/test_dummy/slam.tres")
	var plain: float = MP.weight_at(slam, 1.0)
	var answered: float = MP.weight_at(slam, 1.0, {"close": true})
	_check("kit habits: close, moving and melee become your habits, then fade into far and still; a move made for your habit weighs more",
		now.has("close") and now.has("mobile") and now.has("melee") and later.has("far") and later.has("still") and not later.has("close") \
		and is_equal_approx(answered, plain * slam.habit_mult),
		[now.keys(), later.keys(), plain, answered])


# The body: where a hit lands picks the part (a head crits, a weak back takes double, an
# armoured arm takes less but cracks from explosives); shots find a part sticking out of the
# body; breaking the arm takes its moves away. Posture fills from hits (a parry harder),
# breaks it (it stops, takes more), and it gets back up. At half health the next phase:
# faster, opening with its slam, answering your habits.
func _kit_body_checks(player) -> void:
	var cmds = root.get_node("Lab").console.fights
	var CB = _combat()
	var floor_box := _test_box(Vector3(300, -0.5, 300), Vector3(60, 1, 60))
	var inv: bool = player.invulnerable
	player.invulnerable = true
	player.rotation.y = 0.0
	_put(player, Vector3(300, 1, 300))
	await _frames(3)
	var f = cmds.spawn_fighter("test_dummy")
	f.target = player
	f.brain_on = false
	f.get_node("Posture").max_posture = 9999.0   # (no break while the parts are tested)
	f.health.max_health = 4000.0   # (no phase change before its own check)
	f.health.health = 4000.0
	await _frames(30)
	var head: Vector3 = f.get_node("Body/Head").global_position
	var back: Vector3 = f.get_node("Body/Back").global_position
	var arm: Vector3 = f.get_node("Body/ArmPivot/ArmGuard").global_position
	var res := {}
	CB.now.head_mult = 2.0
	res["head"] = CB.strike(f, &"hit", 5.0, head)
	res["body_hm"] = CB.strike(f, &"hit", 5.0, f.global_position + Vector3.UP * 0.9)
	CB.now.head_mult = 1.0
	res["back"] = CB.strike(f, &"hit", 5.0, back)
	res["arm"] = CB.strike(f, &"hit", 5.0, arm)
	var dmg := {}
	for k: String in res:
		dmg[k] = [snappedf(res[k].damage, 0.01), res[k].crit, res[k].armored]
	var parts_ok: bool = dmg["head"] == [10.0, true, false] and dmg["body_hm"] == [5.0, false, false] \
		and dmg["back"] == [10.0, true, false] and dmg["arm"] == [2.0, false, true]
	# A shot finds the arm where it sticks out of the body.
	var tip: Vector3 = f.get_node("Body/ArmPivot/ArmGuard").to_global(Vector3(0, 0, -0.7))
	var q := PhysicsRayQueryParameters3D.create(tip + Vector3(3, 0, 0), tip - Vector3(3, 0, 0))
	q.collision_mask = Layers.SOLID | Layers.PARTS
	PartBox.asked()
	var ray: Dictionary = f.get_world_3d().direct_space_state.intersect_ray(q)
	var shot_finds: bool = not ray.is_empty() and ray["collider"].get("fighter") == f
	_check("kit body: a head hit crits (only on the head), the weak back takes double and shows as a critical, the armoured arm a third (armour marker), and shots find the arm outside the body",
		parts_ok and shot_finds, [dmg, ray.get("collider")])
	# Breaking the arm: explosives crack it (x3), it takes its moves.
	var broke := []
	f.part_broken.connect(func(p) -> void: broke.append(p.name))
	CB.now.source = &"explosive"
	var boom = CB.strike(f, &"hit", 15.0, arm)   # 15 x 0.4 x 3 = 18 (with the 2 before: 20 of 30)
	var boom2 = CB.strike(f, &"hit", 15.0, arm)  # 38: broken
	CB.now.source = &""
	var swipe_ok: bool = f.force_move(&"swipe")
	var slam_ok: bool = f.force_move(&"slam")
	f.cancel_move()
	var arm_hidden: bool = not f.get_node("Body/ArmPivot/Arm").visible
	var after_break = CB.strike(f, &"hit", 5.0, arm)
	_check("kit body: explosives crack the armoured arm (x3) until it breaks: its swipes and lunge are gone, the slam stays, the arm disappears, hits there land on the body",
		is_equal_approx(boom.damage, 18.0) and broke == [&"ArmGuard"] and not swipe_ok and slam_ok and arm_hidden and not after_break.armored,
		[boom.damage, boom2.damage, broke, swipe_ok, slam_ok, arm_hidden, after_break.damage])
	# Posture.
	var post = f.get_node("Posture")
	post.max_posture = 120.0
	post.value = 0.0
	var broke_p := [false]
	f.posture_broke.connect(func() -> void: broke_p[0] = true)
	f.force_move(&"slam")
	CB.strike(f, &"hit", 15.0, f.global_position + Vector3.UP * 0.9)   # (15 damage: 30 on its posture bar, counted in your health)
	var after_one: float = post.value
	CB.strike(f, &"parry", 15.0, f.global_position + Vector3.UP * 0.9)   # a parry pushes x3: 30 + 90 = full
	var broken_now: bool = broke_p[0] and f.situation == &"broken" and f.move == null
	var hit_broken = CB.strike(f, &"hit", 5.0, f.global_position + Vector3.UP * 0.9)
	var can_move: bool = f.force_move(&"slam")
	await create_timer(post.break_time + 0.3).timeout
	var back_up: bool = f.situation != &"broken" and not post.is_broken and post.value == 0.0
	_check("kit posture: hits fill it (a parry x3), full breaks it (its move stops, it can't act, it takes x1.5), then it gets back up",
		is_equal_approx(after_one, 30.0) and broken_now and is_equal_approx(hit_broken.damage, 7.5) and not can_move and back_up,
		[after_one, broken_now, hit_broken.damage, can_move, back_up, f.situation])
	# Phase 2 at half health.
	post.max_posture = 9999.0
	f.health.max_health = 200.0
	f.health.health = 200.0
	var started := []
	f.move_started.connect(func(id: StringName) -> void: started.append(id))
	var phases := []
	f.phase_changed.connect(func(p: int) -> void: phases.append(p))
	var to_half: float = f.health.health - f.health.max_health * 0.5 + 1.0
	CB.strike(f, &"hit", to_half - 20.0, f.global_position + Vector3.UP * 0.9)
	var still_one: bool = f.phase == 1
	CB.strike(f, &"hit", 20.0, f.global_position + Vector3.UP * 0.9)
	# (Its brain is off: the slam waits for the fight to run, then opens it.)
	var waited: bool = started.is_empty() and f._opening == &"slam"
	if f.target == null:
		f.target = player
	f.brain_on = true
	f._go(&"fight")
	await _frames(2)
	f.brain_on = false
	_check("kit phases: at half health phase 2 starts: faster (x1.25), opens with its slam once it fights (waits while its brain is off), answers your habits",
		still_one and phases == [2] and f.phase == 2 and f.speed == 1.25 and waited and started == [&"slam"] and f.answering \
		and is_equal_approx(f.get_node("Moves").speed_scale, 1.25),
		[still_one, phases, f.phase, f.speed, waited, started, f.answering])
	# A reflex through the real threat reader: you aim at it, it sidesteps.
	await _kit_until_idle(f)
	f.cancel_move()
	var side = f.get_node("Reflexes").reflexes[1]
	var chance_was: float = side.chance
	side.chance = 1.0
	var reflexed := []
	f.reflexed.connect(func(id: StringName) -> void: reflexed.append(id))
	_put(player, Vector3(f.global_position.x, 1.0, f.global_position.z + 6.0))
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	f.rotation.y = PI   # (facing you)
	f.cooling.clear()
	f._rest = 99.0   # (no attacks: only reflexes)
	f.brain_on = true
	f._go(&"fight")
	var reader = load("res://scripts/combat/threat_reader.gd").find(tree)
	var seen_bits := 0
	for i in 120:
		seen_bits |= reader.read(f)
		await physics_frame
		if not reflexed.is_empty():
			break
	f.brain_on = false
	side.chance = chance_was
	_check("kit reflexes: aiming at it (the threat reader), it sidesteps after its read time",
		reflexed == [&"sidestep"], [reflexed, reader.names_of(seen_bits)])
	# Its weak body part is a weak spot the reader sees you aim at (WEAK); its middle isn't.
	await _kit_until_idle(f)
	f.cancel_move()
	var ws: Array = f.get_weak_spot()
	var weak_bits := [0, 0]
	for k in 2:
		var at: Vector3 = ws[0] if k == 0 and not ws.is_empty() else f.global_position + Vector3.UP * 0.6
		var from: Vector3 = at + (at - f.global_position).slide(Vector3.UP).normalized() * 6.0 if k == 0 else f.global_position + Vector3(0, 0.05, 6.0)
		_put(player, Vector3(from.x, maxf(from.y - 1.6, f.global_position.y + 0.05), from.z))
		await _frames(2)
		_aim_at(player, at)
		for i in 60:
			weak_bits[k] |= reader.read(f)
			await physics_frame
	_check("kit threats: aiming at a fighter's weak body part is WEAK to the reader (its middle isn't)",
		not ws.is_empty() and weak_bits[0] & reader.WEAK and not (weak_bits[1] & reader.WEAK), [ws, reader.names_of(weak_bits[0]), reader.names_of(weak_bits[1])])
	f.queue_free()
	await _frames(2)
	await _hitstop_over()
	floor_box.queue_free()
	player.health = player.max_health
	player.invulnerable = inv
	player.velocity = Vector3.ZERO


# Sounds as data, and how a fight feels: a recipe of layers is synthesized once; hit-stop
# when its hit lands on you; a flash on its body when you hit it; a heavy blow makes it
# flinch out of a move (not a light one, not a hyper-armoured one); the finisher on a broken
# fighter (melee x3, ends the break); its entrance when it first sees you, with its fight
# music; its death animation before it goes, and the music back.
func _kit_feel_checks(player) -> void:
	var cmds = root.get_node("Lab").console.fights
	var CB = _combat()
	var sfx = root.get_node("Sfx")
	var music = root.get_node("Music")
	var fx = root.get_node("Fx")
	# Sounds.
	var slam = load("res://resources/enemies/test_dummy/slam.tres")
	sfx.play_def(slam.swing, Vector3.ZERO)
	var built: bool = sfx._def_streams.has(slam.swing.get_instance_id()) and sfx._def_streams[slam.swing.get_instance_id()].get_length() > 0.4
	var SD = load("res://scripts/audio/sound_def.gd")
	var file_def = SD.new()
	file_def.file = sfx._def_streams[slam.swing.get_instance_id()]
	sfx.play_def(file_def)
	var file_played: bool = sfx._pool2d.any(func(p) -> bool: return p.playing and p.stream == file_def.file)
	_check("kit sounds: a recipe of layers is synthesized (once) and plays; a file plays as it is",
		built and file_played and not sfx._def_streams.has(file_def.get_instance_id()), [built, file_played])
	var floor_box := _test_box(Vector3(300, -0.5, 300), Vector3(60, 1, 60))
	var inv: bool = player.invulnerable
	player.invulnerable = true
	player.rotation.y = 0.0
	_put(player, Vector3(300, 1, 300))
	await _frames(3)
	# Its entrance and its music: a fresh one, with a track and an entrance move of its own.
	var track_was = music.track
	var fight_track := AudioStreamWAV.new()
	var f = _spawn_fighter(Vector3(300, 0.5, 293), {"music": fight_track})
	f.get_node("Feel").entrance_move = &"slam"
	await _frames(20)
	var started := []
	f.move_started.connect(func(id: StringName) -> void: started.append(id))
	var noticed := [false]
	f.noticed.connect(func() -> void: noticed[0] = true)
	f.brain_on = true
	await _frames(3)
	var music_on: bool = music.track == fight_track
	var stood: Vector3 = f.global_position
	await _frames(20)   # (you're 7 m off, further than it fights from: free, it would be on its way)
	var strayed: float = f.global_position.distance_to(stood)
	_check("kit feel: when it first sees you, its entrance move (it stands for it, it doesn't walk meanwhile) and its own fight music",
		noticed[0] and started == [&"slam"] and f.move != null and strayed < 0.05 and music_on, [noticed[0], started, strayed, music_on])
	f.brain_on = false
	await _frames(int(2.2 * 60) - 20)
	f.cancel_move()
	# Hit-stop on you, the flash on it.
	f.get_node("Feel").hit_you(20.0)   # (heavy enough to freeze)
	var froze: bool = Engine.time_scale < 1.0
	await _hitstop_over()
	var torso: MeshInstance3D = f.get_node("Body/Torso")
	CB.strike(f, &"hit", 2.5, f.global_position + Vector3.UP * 0.9)
	var flashed: bool = torso.material_overlay != null
	await create_timer(0.3).timeout
	var flash_gone: bool = torso.material_overlay == null
	_check("kit feel: its hit on you freezes the game a moment; your hit flashes its body, then it fades",
		froze and flashed and flash_gone, [froze, flashed, flash_gone])
	# Flinches: a heavy blow stops its swipe; a light one doesn't; the hyper-armoured slam goes on.
	var fl := [0]
	f.flinched.connect(func() -> void: fl[0] += 1)
	f.force_move(&"swipe")
	CB.strike(f, &"hit", 5.0, f.global_position + Vector3.UP * 0.9)
	var light_kept: bool = f.move != null and f.move.id == &"swipe" and fl[0] == 0
	CB.strike(f, &"hit", 15.0, f.global_position + Vector3.UP * 0.9)
	var heavy_stopped: bool = f.move == null and f.situation == &"flinch" and fl[0] == 1
	await create_timer(0.7).timeout
	var back: bool = f.situation != &"flinch"
	f.force_move(&"slam")
	CB.strike(f, &"hit", 15.0, f.global_position + Vector3.UP * 0.9)
	var hyper_kept: bool = f.move != null and f.move.id == &"slam" and fl[0] == 1
	f.cancel_move()
	_check("kit feel: a heavy blow (poise) makes it flinch out of a move, then it's back; a light one doesn't; hyper armour goes on",
		light_kept and heavy_stopped and back and hyper_kept, [light_kept, heavy_stopped, back, hyper_kept, fl[0]])
	# The finisher.
	await _hitstop_over()
	var post = f.get_node("Posture")
	post.push(post.max_posture, PackedStringArray())
	var broken_before: bool = post.is_broken
	var fin := [false]
	f.finished.connect(func() -> void: fin[0] = true)
	var r = CB.strike(f, &"punch", 5.0, f.global_position + Vector3.UP * 0.9)
	_check("kit feel: a melee hit on a broken fighter is the finisher (x3) and gets it back up",
		broken_before and fin[0] and is_equal_approx(r.damage, 15.0) and not post.is_broken and f.situation != &"broken",
		[broken_before, fin[0], r.damage, post.is_broken, f.situation])
	await _hitstop_over()
	# Its death: the topple, then gone; the music back.
	CB.strike(f, &"hit", 99999.0, f.global_position + Vector3.UP * 0.9)
	await create_timer(0.45).timeout
	var body: Node3D = f.get_node("Body")
	var toppling: bool = body.visible and body.rotation.x > 0.3
	var music_back: bool = music.track == track_was
	var ref: WeakRef = weakref(f)
	await create_timer(0.9 + f.corpse_time).timeout
	_check("kit feel: it dies in its death animation (it topples), then bursts and goes; the place's music comes back",
		toppling and music_back and ref.get_ref() == null, [toppling, music_back, ref.get_ref() == null])
	await _hitstop_over()
	floor_box.queue_free()
	player.health = player.max_health
	player.invulnerable = inv


# Wait until the fighter's move (and any follow-up) is over, hit-stops included (they run on
# real time and slow the game), at most `limit` physics frames.
func _kit_until_idle(f, limit := 600) -> void:
	for i in limit:
		await physics_frame
		if f.move == null and Engine.time_scale >= 1.0 and i > 3:
			await _frames(2)
			if f.move == null:
				return


# The arena kit: an arena scene brings its fighters in at its spawn spots and puts you at its
# start; its spots are listed and picked (nearest, farthest, not one another fighter holds);
# a move that needs a perch leaps onto one (and is never picked without one); a breakable
# piece breaks from your hits; a fighter's phase fires the arena's event (the ledge falls,
# its orb spot goes out). Every arena has a start and a spawn spot per fighter.
func _kit_arena_checks(player) -> void:
	var cmds = root.get_node("Lab").console.fights
	var CB = _combat()
	var MP = load("res://scripts/enemies/moves/move_picker.gd")
	var AS = load("res://scripts/enemies/arena/arena_spot.gd")
	var inv: bool = player.invulnerable
	player.invulnerable = true
	var pos0: Vector3 = player.global_position
	# Every arena: a start, and a spawn spot for each of its fighters.
	var bad := []
	for n: String in cmds.arena_names():
		var a0 = (load("res://scenes/enemies/arenas/%s.tscn" % n) as PackedScene).instantiate()
		var kinds := {}
		for s in a0.find_children("*", "Marker3D", true, false):
			if s.get_script() == AS:
				kinds[s.kind] = int(kinds.get(s.kind, 0)) + 1
		var at_once: int = a0.fighters.size()   # (in waves: the biggest wave, and the waves bring every one of them)
		if not a0.waves.is_empty():
			at_once = Array(a0.waves).max()
			if Array(a0.waves).reduce(func(x, y): return x + y) != a0.fighters.size():
				bad.append([n, "its waves don't add up to its fighters"])
		if int(kinds.get(AS.Kind.START, 0)) < 1 or int(kinds.get(AS.Kind.SPAWN, 0)) < at_once:
			bad.append([n, kinds])
		a0.free()
	var a = cmds.build_arena("test_arena")
	await _frames(30)
	var fighters: Array = a.find_children("*", "CharacterBody3D", true, false).filter(func(n) -> bool: return n.is_in_group("fighters"))
	var f = fighters[0] if not fighters.is_empty() else null
	var start: Vector3 = a.spots(AS.Kind.START)[0].global_position
	var built: bool = f != null and f.arena == a and player.global_position.distance_to(start) < 1.0 \
		and f.global_position.distance_to(a.spots(AS.Kind.SPAWN)[0].global_position) < 1.0
	_check("kit arena: every arena has a start and a spawn spot per fighter; it brings its fighter in at its spawn and puts you at its start",
		bad.is_empty() and built, [bad, built, player.global_position - start])
	if f == null:
		return
	f.brain_on = false
	f.target = player
	# Spots.
	var from: Vector3 = a.to_global(Vector3(-6, 0, -6))
	var near = a.pick_spot(AS.Kind.PERCH, from, "nearest")
	var far = a.pick_spot(AS.Kind.PERCH, from, "farthest")
	_check("kit arena: spots by kind, nearest and farthest",
		a.spots(AS.Kind.PERCH).size() == 2 and near.name == "PerchL" and far.name == "PerchR", [near.name, far.name])
	# A spot that comes with a piece mid-fight is listed; gone with it, it isn't.
	var extra = AS.new()
	extra.kind = AS.Kind.PERCH
	var holder := Node3D.new()
	holder.add_child(extra)
	a.add_child(holder)
	var three: int = a.spots(AS.Kind.PERCH).size()
	holder.free()
	var two: int = a.spots(AS.Kind.PERCH).size()
	_check("kit arena: a spot added or taken away mid-fight is listed or not (it tells its arena)", three == 3 and two == 2, [three, two])
	# The leap: onto the nearest perch, holding it; never picked without a perch free.
	var leap_def = f.def.moves.filter(func(m) -> bool: return m.id == &"leap")[0]
	var no_arena_pick: bool = MP.allowed(leap_def, &"fight", 1, 10.0, 0.0, {}, {}, {})
	var leapt: bool = f.force_move(&"leap")
	await _kit_until_idle(f)
	await _frames(10)
	var perch = f.spot
	var on_perch: bool = perch != null and f.global_position.distance_to(perch.global_position) < 0.6 and perch.taken_by == f
	var other = a.pick_spot(AS.Kind.PERCH, perch.global_position, "nearest", null) if perch != null else null
	_check("kit arena: a move that needs a perch leaps onto the nearest and holds it (others get the other one); never picked with no perch free",
		leapt and on_perch and other != null and other != perch and not no_arena_pick,
		[leapt, on_perch, perch.name if perch != null else null, other.name if other != null else null, no_arena_pick, f.global_position - (perch.global_position if perch != null else Vector3.ZERO)])
	# A breakable piece.
	var cover = a.get_node("Cover")
	var r1 = CB.strike(cover, &"hit", 50.0, cover.global_position)
	var standing: bool = cover.visible and not cover.is_broken
	CB.strike(cover, &"hit", 50.0, cover.global_position)
	await _frames(2)
	var gone: bool = cover.is_broken and not cover.visible and cover.get_node("Shape").disabled
	_check("kit arena: breakable cover takes your hits, then breaks (gone, no collision)", r1.damage == 50.0 and standing and gone, [standing, gone])
	# Phase 2 fires the arena's event.
	var ledge = a.get_node("Ledge")
	var ledge_y: float = ledge.global_position.y
	f.health.health = f.health.max_health * 0.5 + 0.5
	CB.strike(f, &"hit", 2.5, f.global_position + Vector3.UP * 0.9)
	var fired: bool = a.fired("floor_falls")
	await create_timer(1.9).timeout
	var fell: bool = ledge.global_position.y < ledge_y - 5.0 and not ledge.visible and not a.get_node("LedgeOrb").active
	_check("kit arena: its fighter's phase 2 fires the arena's event: the ledge falls and its orb spot goes out",
		f.phase == 2 and fired and fell, [f.phase, fired, fell, ledge.global_position.y])
	await _hitstop_over()
	cmds._clear_arenas()
	_put(player, pos0)
	player.invulnerable = inv


# What a fight shows (the UI talk, 2026-12-11): the boss bar is the arena's boss once it's
# fighting, the part you took stays light for its delay then drains; it glows gold while broken
# (and stops after); a move you can't block flashes its body; a breakable part cracks before
# it breaks (and a hit flash goes back to the cracks); the ring's attack marks: one from behind, none in view, red for the
# One Mark Per Side: the same mark, only its colour changes; the most urgent colour; a second one only for another side.
func _one_mark_checks(player) -> void:
	var Ring = load("res://scripts/ui/hud/threat_ring.gd")
	var C = load("res://scripts/combat/attack_colors.gd").LOOK
	var r = Ring.new()
	r.player = player
	var back := Vector3.BACK
	var side := Vector3.RIGHT
	var item := func(kind: String, dir: Vector3, danger: bool, attack: bool) -> Object:
		var m = Ring.Mark.new()
		m.kind = {"boss": Ring.Kind.BOSS, "attack": Ring.Kind.ATTACK, "shot": Ring.Kind.SHOT}[kind]
		m.dir = dir.normalized()
		m.wide = 60.0 if kind == "boss" else 34.0
		m.thick = 6.0
		m.col = C.boss if not attack else C.only_dodge if danger else C.parry
		m.danger = danger
		m.attack = attack
		m.shown = 1.0
		return m
	var look := func(items: Array) -> Array:
		r.marks.clear()
		for i in items.size():
			r.marks[i] = items[i]
		return r.one_marks().map(func(s) -> Array: return [s.col, s.dir])
	var alone: Array = look.call([item.call("boss", back, false, false)])
	var with_cut: Array = look.call([item.call("shot", back + side * 0.3, false, true), item.call("boss", back, false, false)])
	var red_wins: Array = look.call([item.call("boss", back, false, true), item.call("shot", back, true, true)])
	var two: Array = look.call([item.call("boss", back, false, false), item.call("attack", side, true, true)])
	r.hit_time = 0.6
	r.cracks.append(Ring.Crack.new(back, 0.6, 10.0))
	var hit: Array = look.call([item.call("boss", back, false, false)])
	r.cracks[0].flash.joined = false
	var hit_under_red: Array = look.call([item.call("boss", back, true, true)])
	# Boss Mark Opacity for the boss alone, Attack Mark Opacity once an attack from that side is there.
	r.boss_opacity = 0.3
	r.warn_opacity = 0.9
	r.cracks.clear()
	var ops := func(items: Array) -> Array:
		look.call(items)
		return r.one_marks().map(func(s) -> float: return snappedf(s.opacity, 0.01))
	var op_alone: Array = ops.call([item.call("boss", back, false, false)])
	var op_red: Array = ops.call([item.call("boss", back, false, false), item.call("attack", back, true, true)])
	var op_two: Array = ops.call([item.call("boss", back, false, false), item.call("attack", side, false, true)])
	var needs: Dictionary = r.lab_needs()
	var as_made = Ring.new()
	var off_as_made: bool = not as_made.hit_cracks and as_made.one_mark
	as_made.free()
	r.free()
	var same := func(got: Array, want: Array) -> bool:
		return got.size() == want.size() and range(got.size()).all(func(i: int) -> bool: return (got[i][0] as Color).is_equal_approx(want[i][0]) and (got[i][1] as Vector3).is_equal_approx(want[i][1]))
	_check("threat ring: one mark per side: the boss alone is purple; its cut from the same side turns that same mark white; red beats white; another side gets its own mark",
		same.call(alone, [[C.boss, back]]) and same.call(with_cut, [[C.parry, back]]) and same.call(red_wins, [[C.only_dodge, back]]) and same.call(two, [[C.boss, back], [C.only_dodge, side]]), [alone, with_cut, red_wins, two])
	_check("threat ring: the boss's mark alone goes by Boss Mark Opacity, a side with an attack by Attack Mark Opacity; the glow's settings show only with it on",
		op_alone == [0.3] and op_red == [0.9] and op_two == [0.3, 0.9] and needs["glow_width"] == {"glow": [true]} and needs["boss_opacity"] == {"boss_mark": [true]}, [op_alone, op_red, op_two])
	_check("threat ring: where you got hit from (off unless turned on): the mark flashes yellow, never over red", same.call(hit, [[C.hit, back]]) and same.call(hit_under_red, [[C.only_dodge, back]]) and off_as_made, [hit, hit_under_red, off_as_made])


# The boss's mark on the ring (ThreatRing): whoever has the big health bar has it (a mini-boss outside an arena too), the same for
# all; it goes by which side it's on, wider the closer it is, all round right over you, gone while you see it.
func _boss_mark_checks(player) -> void:
	root.get_node("Lab").console.fights._clear_arenas()
	await _frames(2)
	var ring = get_first_node_in_group("hud").threat_ring
	var back: Vector3 = player.global_basis.z
	var right: Vector3 = player.global_basis.x
	var was_look: float = player.head.rotation.x
	var f = _spawn_fighter(player.global_position + back * 8.0 + Vector3.UP * 0.2, {"tier": load("res://scripts/enemies/fighter/fighter_def.gd").Tier.MINI_BOSS, "max_health": 5000.0})
	f.target = player
	f.notice()
	f.brain_on = false
	var got := {}
	for row: Array in [["behind", back * 8.0, 0.0], ["behind, you look up", back * 8.0, 0.9], ["behind, you look down", back * 8.0, -0.9], ["right", right * 8.0, 0.0], ["left", right * -8.0, 0.0],
			["behind, far", back * 28.0, 0.0], ["behind, near", back * 2.5, 0.0], ["over you", back * 0.4 + Vector3.UP * 9.0, 0.0], ["in front", back * -8.0, 0.0]]:
		player.head.rotation.x = row[2]
		for i in 14:
			f.global_position = player.global_position + row[1]
			f.velocity = Vector3.ZERO
			await physics_frame
			await process_frame
		var m = ring.marks.get("boss")
		got[row[0]] = [] if m == null else [roundi(absf(rad_to_deg(ring.angle_of(m.dir)))) * (1 if ring.angle_of(m.dir) >= 0.0 or absf(ring.angle_of(m.dir)) > 3.0 else -1), roundi(m.wide), m.col == load("res://scripts/combat/attack_colors.gd").LOOK.boss, m.shown > 0.99]
	player.head.rotation.x = was_look
	f.queue_free()
	await _frames(20)
	var gone: bool = ring.marks.is_empty()
	_check("threat ring: the boss's mark: down = behind you (however you look up or down), right and left as they are, purple, gone while you see it",
		[got["behind"], got["behind, you look up"], got["behind, you look down"]].all(func(g: Array) -> bool: return g.size() == 4 and absi(g[0] - 180) < 8 and g[2] and g[3])
		and got["right"].size() == 4 and absi(got["right"][0] - 90) < 8 and got["left"].size() == 4 and absi(got["left"][0] + 90) < 8 and got["in front"] == [] and gone, [got, gone])
	_check("threat ring: the closer the boss, the wider its mark; right over you it's the whole circle",
		got["behind, near"][1] > got["behind"][1] + 20 and got["behind"][1] > got["behind, far"][1] + 20 and got["behind, far"][1] < 30 and got["over you"].size() == 4 and got["over you"][1] == 360, got)


# unblockable slam, none with the setting off; dying: the death screen's try, what killed
# you, frozen, then a retry brings a fresh arena with you at its start (tries kept); beating
# it is a win with its tries.
func _kit_ui_checks(player) -> void:
	var cmds = root.get_node("Lab").console.fights
	var CB = _combat()
	var ui = get_first_node_in_group("fight_ui")
	var settings = root.get_node("Settings")
	var inv: bool = player.invulnerable
	player.invulnerable = true
	var pos0: Vector3 = player.global_position
	var a = cmds.build_arena("test_arena")
	await _frames(20)
	var f = a.main_fighter()
	if ui == null or f == null:
		_check("kit ui: the fight UI is in the game and the test arena has its fighter", false, [ui, f])
		return
	f.brain_on = false
	f.target = player
	# The boss bar and its chip.
	f.situation = &"idle"   # (it may have seen you already from its spawn)
	var focus := func(): return load("res://scripts/enemies/fighter/fighters.gd").boss_in_focus(player, a)
	var before = focus.call()
	f.notice()
	await _frames(3)
	var after = focus.call()
	CB.strike(f, &"hit", 30.0, f.global_position + Vector3.UP * 0.9)
	await _frames(3)
	var b = ui.bar_of(f)
	var light_left: bool = b.chip > b.left + 0.05
	# The bar is its scene (boss_bar.tscn), filled in: its name, the red part as far as its health.
	var bar_scene: bool = ui.bar.visible and ui.bar.get_node("%Title").text == f.title.to_upper() \
		and is_equal_approx(ui.bar.get_node("%Fill").anchor_right, b.left) and ui.bar.size.x > 100.0
	# At the bottom as it comes; Boss Bar At Top puts it at the top, whole on the screen with its name, and each place has its own distance.
	var lab = root.get_node("Lab")
	var at := {}
	for row: Array in [["bottom", false, null], ["top", true, null], ["top, lower", true, 90.0]]:
		lab.set_value("Fight UI", "bar_at_top", row[1])
		lab.set_value("Fight UI", "bar_top", row[2])
		await _frames(2)
		at[row[0]] = [ui.bar.position.y, ui.bar.get_node("%Title").get_global_rect().position.y, absf(ui.bar.position.x + ui.bar.size.x * 0.5 - ui.size.x * 0.5) < 1.0, ui.bar.visible]
	lab.set_value("Fight UI", "bar_at_top", null)
	lab.set_value("Fight UI", "bar_top", null)
	var needs: Dictionary = ui.lab_needs()
	_check("kit ui: the boss bar at the bottom as it comes; Boss Bar At Top moves it to the top middle, its name on the screen too; each place's distance shows only there",
		not ui.bar_at_top and is_equal_approx(at["bottom"][0], ui.size.y - ui.bar_bottom) and is_equal_approx(at["top"][0], ui.bar_top) and is_equal_approx(at["top, lower"][0], 90.0)
		and at.values().all(func(v: Array) -> bool: return v[1] >= 0.0 and v[2] and v[3])
		and needs["bar_bottom"].get("bar_at_top") == [false] and needs["bar_top"].get("bar_at_top") == [true], at)
	# With one kind of bars off its settings go; what both kinds share stays until both are off.
	var shows := func(boss: bool, small: bool) -> Array:
		lab.set_value("Fight UI", "boss_bar", boss)
		lab.set_value("Fight UI", "small_bars", small)
		return ["bar_width", "small_bar_time", "chip_delay", "small_bar_width"].map(func(s: String) -> bool: return lab.needs_met("Fight UI", s))
	var bars_show := [shows.call(true, true), shows.call(false, true), shows.call(true, false), shows.call(false, false)]
	lab.set_value("Fight UI", "boss_bar", null)
	lab.set_value("Fight UI", "small_bars", null)
	_check("kit ui: in the Lab a bar's settings show only with it on, the lost health's with either (they're for both)",
		bars_show == [[true, true, true, true], [false, true, true, true], [true, false, true, true], [false, false, false, true]] and lab.path_of("Fight UI", "Both bars") == "Enemies  ›  Health bars  ›  Normal enemies and bosses",
		[bars_show, lab.path_of("Fight UI", "Both bars")])
	await create_timer(ui.chip_delay + 1.0).timeout
	b = ui.bar_of(f)
	var drained: bool = is_equal_approx(b.chip, b.left)
	_check("kit ui: the boss bar is the arena's boss once it fights; the part you took stays light, then drains",
		before == null and after == f and light_left and drained and bar_scene, [before, after, light_left, drained, bar_scene, b.chip, b.left])
	f.cancel_move()
	await _kit_until_idle(f)
	# The finisher glow.
	f.posture.push(f.posture.max_posture * 2.0, PackedStringArray(["parry"]))
	await _frames(3)
	var glow_on: bool = f.feel.glowing()
	f.posture.end_break()
	await _frames(3)
	var glow_off: bool = not f.feel.glowing()
	_check("kit ui: broken, it glows for your finisher; back up, the glow stops", glow_on and glow_off, [glow_on, glow_off])
	await _kit_until_idle(f)
	# The danger flash on a move you can't block.
	f.force_move(&"slam")
	await _frames(2)
	var mesh = f.feel._meshes[0]
	var red: Color = f.feel._burn_mat.albedo_color
	var flashed: bool = mesh.material_overlay == f.feel._burn_mat and red.r > 0.9 and red.g < 0.1 and red.b < 0.1 and red.a > 0.3
	f.feel.hit_it(5.0, Vector3.FORWARD)   # (you hit it meanwhile: your flash, then it burns on)
	await create_timer(f.feel.flash_time + 0.1).timeout
	flashed = flashed and f.feel.burning() and mesh.material_overlay == f.feel._burn_mat
	f.cancel_move()
	await _kit_until_idle(f)
	await _frames(5)
	flashed = flashed and not f.feel.burning() and mesh.material_overlay != f.feel._burn_mat
	f.force_move(&"swipe")
	await _frames(2)
	var plain_no_flash: bool = mesh.material_overlay != f.feel._burn_mat
	f.cancel_move()
	await _kit_until_idle(f)
	_check("kit ui: a move you can't block makes its body burn red until it's over, also after you hit it (a plain one doesn't)", flashed and plain_no_flash, [flashed, plain_no_flash])
	# Cracks before a part breaks.
	var arm = f.get_node("Body/ArmPivot/ArmGuard") if f.has_node("Body/ArmPivot/ArmGuard") else f.find_children("ArmGuard", "", true, false)[0]
	var arm_mesh = arm._crack_meshes()[0] if not arm._crack_meshes().is_empty() else null
	var whole: bool = arm.crack_amount() == 0.0
	arm.wear(arm.break_health * 0.75, PackedStringArray(["explosive"]))
	var cracked: bool = arm.crack_amount() > 0.0 and arm_mesh != null and arm_mesh.material_overlay is ShaderMaterial
	f.feel.hit_it(5.0, Vector3.FORWARD)
	await create_timer(f.feel.flash_time + 0.15).timeout
	var back_to_cracks: bool = arm_mesh != null and arm_mesh.material_overlay is ShaderMaterial
	_check("kit ui: a breakable part shows cracks once it's close to breaking (a hit flash goes back to them)",
		whole and cracked and back_to_cracks, [whole, cracked, back_to_cracks])
	# A part that drops it as it breaks, and grows back.
	var could: Dictionary = f.blocked.duplicate()
	arm.drops_it = 0.4
	arm.grows_back = 0.6
	arm.wear(arm.break_health, PackedStringArray(["explosive"]))
	var fell: bool = arm.is_broken and f.is_down()
	var up_again: bool = await _until(func() -> bool: return not arm.is_broken and not f.is_down(), 300)
	arm.drops_it = 0.0
	arm.grows_back = 0.0
	f.blocked = could
	_check("kit body: a part with Broken Down Time drops it as it breaks; with Regrow Time it's whole again after", fell and up_again and arm.crack_amount() == 0.0, [fell, up_again, arm.crack_amount()])
	# Warnings.
	f.cancel_move()
	await _kit_until_idle(f)
	var fwd: Vector3 = -player.camera.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	f.global_position = player.global_position - fwd * 2.5
	f.velocity = Vector3.ZERO
	await _frames(2)
	f.force_move(&"swipe")
	await _frames(3)
	var ring = get_first_node_in_group("hud").threat_ring
	var told := func() -> Array: return ring.marks.values().filter(func(m) -> bool: return m.want and m.attack)
	var behind_w: Array = told.call()
	var from_behind: bool = behind_w.size() == 1 and absf(ring.angle_of(behind_w[0].dir)) > 2.7 and not behind_w[0].danger and behind_w[0].col.s < 0.1
	settings.set_value("attack_warnings", false)
	await _frames(2)
	var off_none: bool = told.call().is_empty()
	settings.set_value("attack_warnings", true)
	await _frames(2)
	# It turns into view while winding up: no mark.
	player.rotation.y += PI
	await _frames(3)
	var in_view_none: bool = told.call().is_empty()
	f.cancel_move()
	await _kit_until_idle(f)
	player.rotation.y -= PI
	await _frames(2)
	f.global_position = player.global_position - fwd * 2.5
	await _frames(2)
	f.force_move(&"slam")
	await _frames(3)
	var slam_w: Array = told.call()
	var red_w: bool = slam_w.size() == 1 and slam_w[0].danger and slam_w[0].col.g < 0.1
	f.cancel_move()
	await _kit_until_idle(f)
	_check("threat ring: attacks: a white mark from behind, none with the setting off, none once in view, red for a hit you can't parry",
		from_behind and off_none and in_view_none and red_w, [behind_w.size(), from_behind, off_none, in_view_none, red_w])
	# Dying: the death screen, then a retry.
	var tries0: int = int(a.record()["tries"])
	var r0: Dictionary = a.record().duplicate(true)
	a.time = 10.0
	a._cleared(1)   # (as if you got past phase 1 at 10 s)
	a.time = 14.0
	player.invulnerable = false
	player.health = 5.0
	var h = load(HIT_INFO).make(50.0, fwd, "test dummy lunge", 0, PackedStringArray(["melee"]))
	f.cancel_move()
	f.move = f._by_id[&"lunge"]
	f.stage = 2
	a._on_struck(h)
	player.receive_hit(h)
	f.move = null
	f.stage = 0
	await _frames(2)
	var died_ok: bool = a.lost and int(a.record()["tries"]) == tries0 + 1 and a.killed_by == "lunge" \
		and player.process_mode == Node.PROCESS_MODE_DISABLED and not a.can_retry() and told.call().is_empty()
	# What the record keeps of it, and what the death screen makes of that: each phase's counts and times, the time line.
	var r1: Dictionary = a.record()
	var n_of := func(r: Dictionary, what: String, key: String) -> int: return int((r.get(what, {}) as Dictionary).get(key, 0))
	var kept: Array = [n_of.call(r1, "cleared", "1") - n_of.call(r0, "cleared", "1"), n_of.call(r1, "died", "2") - n_of.call(r0, "died", "2"),
		n_of.call(r1, "died", "1") - n_of.call(r0, "died", "1"), n_of.call(r1, "killed_by", "lunge") - n_of.call(r0, "killed_by", "lunge"),
		snappedf(float(r1.get("total_time", 0.0)) - float(r0.get("total_time", 0.0)), 0.1), a.splits.get("1", -1.0), a.phase_reached]
	var rows: Array = ui.end_screen.phase_rows(a, f, r1)
	var row_ok: bool = rows.size() == 2 and rows[0]["hi"] == 1.0 and rows[0]["time"] == "0:10.00" and rows[0]["counts"] == "cleared %d" % n_of.call(r1, "cleared", "1") \
		and rows[1]["lo"] == 0.0 and rows[1]["hi"] == rows[0]["lo"] and rows[1]["time"] == "" and rows[1]["died"] == "  ·  died %d" % n_of.call(r1, "died", "2")
	var tl: String = ui.end_screen.times_line(a, r1)
	var words_ok: bool = tl.begins_with("this try 0:14.00") and tl.contains("all tries ") and ui.end_screen.ordinal(2) == "2nd" and ui.end_screen.ordinal(3) == "3rd" and ui.end_screen.ordinal(11) == "11th" \
		and ui.end_screen.ordinal(21) == "21st" and ui.end_screen.ordinal(112) == "112th" and ui.end_screen.long_time(3800.0) == "1:03:20" and ui.end_screen.long_time(725.0) == "12:05"
	_check("kit ui: the record keeps each phase you got past (and its time), the phase you died in, what killed you, the time; the death screen shows them under each phase of its bar and in a time line",
		kept == [1, 0, 1, 1, 14.0, 10.0, 1] and row_ok and words_ok, [kept, rows, tl])
	var lunges: int = n_of.call(r1, "killed_by", "lunge")
	await create_timer(a.retry_delay + 0.1).timeout
	var can: bool = a.can_retry()
	await _frames(1)
	var es = ui.end_screen
	var end_scene: bool = es.visible and es.get_node("%Title").text == "TRY %d" % (tries0 + 1) \
		and es.get_node("%KilledBy").text == "Killed by: lunge" + ((" (%s time)" % ui.end_screen.ordinal(lunges)) if lunges >= 2 else "") and es.get_node("%PhaseCounts").visible \
		and es.get_node("%Hint").text.contains("try again") and es.get_node("%Progress").visible and not ui.bar.visible
	var fresh = a.retry()
	await _frames(10)
	var start: Vector3 = fresh.spots(0)[0].global_position if fresh != null else Vector3.ZERO
	var retried: bool = fresh != null and fresh != a and not fresh.lost \
		and player.process_mode != Node.PROCESS_MODE_DISABLED and player.health == player.max_health \
		and player.global_position.distance_to(start) < 1.0 and int(fresh.record()["tries"]) == tries0 + 1 \
		and fresh.main_fighter() != null and fresh.main_fighter().health.health == fresh.main_fighter().health.max_health
	_check("kit ui: dying in an arena: the death screen (try, what killed you, frozen, a breath before retry), then a retry: fresh arena, you at its start, whole, tries kept",
		died_ok and can and retried and end_scene, [died_ok, a.killed_by if is_instance_valid(a) else "", can, retried, end_scene])
	# Two of them swinging at the same moment: what got you is the move of the one whose hit it was.
	var fm = fresh.main_fighter()
	var second = load("res://scenes/enemies/test_dummy.tscn").instantiate()
	fresh.add_child(second)
	await _frames(2)
	var swings: Array = [[fm, &"lunge"], [second, &"swipe"]]
	for s: Array in swings:
		s[0].cancel_move()
		s[0].move = s[0]._by_id[s[1]]
		s[0].stage = 2
	var whose := []
	for s: Array in swings:
		var one = load(HIT_INFO).make(10.0, fwd, "test dummy", 0, PackedStringArray(["melee"]))
		one.by = s[0]
		fresh._on_struck(one)
		whose.append(fresh.killed_by)
	for s: Array in swings:
		s[0].move = null
		s[0].stage = 0
	var both_in: int = fresh.all_fighters().size()
	second.queue_free()
	await _frames(2)
	_check("kit ui: with two of them swinging at once, what hit you is the move of the one whose blow it was", both_in == 2 and whose == ["lunge", "swipe"], [both_in, whose])
	# Finished off by something else (a saw) after its hit: that's what killed you.
	player.invulnerable = false
	player.health = 30.0
	var h2 = load(HIT_INFO).make(10.0, fwd, "test dummy lunge", 0, PackedStringArray(["melee"]))
	fm.move = fm._by_id[&"lunge"]
	fm.stage = 2
	fresh._on_struck(h2)
	player.receive_hit(h2)
	fm.move = null
	fm.stage = 0
	var saw = load(HIT_INFO).make(50.0, fwd, "saw", 0, PackedStringArray())
	saw.kind = &"hazard"
	player.receive_hit(saw)
	await _frames(2)
	var by_saw: String = fresh.killed_by
	await create_timer(fresh.retry_delay + 0.1).timeout
	fresh = fresh.retry()
	await _frames(10)
	_check("kit ui: hit by it, then finished off by a saw: the death screen says the saw killed you (a try like any other)", by_saw == "saw" and fresh != null, by_saw)
	player.invulnerable = true
	# Beating it.
	var g = fresh.main_fighter()
	g.health.health = 0.5
	CB.strike(g, &"hit", 500.0, g.global_position + Vector3.UP * 0.9)
	await _frames(3)
	var won: bool = fresh.won and fresh.record()["won"] and int(fresh.record()["tries"]) == tries0 + 3
	_check("kit ui: beating it is a win, with its tries counted", won, [fresh.won, fresh.record()])
	await create_timer(1.6).timeout
	await _hitstop_over()
	var in_it: bool = player.fight != null
	cmds._clear_arenas()
	await _frames(2)
	player.invulnerable = false
	player.global_position += Vector3(3, 0, 0)
	var back := [false]
	player.respawned.connect(func() -> void: back[0] = true, CONNECT_ONE_SHOT)
	player.take_hit(player.max_health * 5.0, Vector3.FORWARD, "test")
	await _frames(2)
	var reborn: bool = player.health >= player.max_health and player.global_position.distance_to(player.respawn_point().origin) < 1.5
	player.invulnerable = true
	_check("kit ui: out of the arena, dying respawns you again (killed: whole, back at the start)", in_it and player.fight == null and back[0] and reborn, [in_it, player.fight, back[0], reborn])
	_put(player, pos0)
	player.invulnerable = inv


# Healing switches (step 7): the game as before by default (only parry heals on); rally: a
# hit leaves a lighter part, hitting back wins some back, it fades after its hold; hard
# damage: part of a hit closes off the top of your bar (no heal goes past it, not even a
# flask), then it opens again; parry heals off: a parry gives nothing; finisher heals: your
# finisher on a broken kit fighter gives health back.
func _kit_heal_checks(player) -> void:
	var heal = player.healing
	var H = load("res://scripts/player/healing.gd")
	var fresh = H.new()
	var defaults: bool = fresh.rally and fresh.parry_heals and not fresh.finisher_heals and not fresh.hard_damage
	fresh.free()
	var keep := [heal.rally, heal.parry_heals, heal.finisher_heals, heal.hard_damage]
	var inv: bool = player.invulnerable
	var hp0: float = player.health
	player.invulnerable = false
	var hit := func(n: float) -> void:
		player.receive_hit(load(HIT_INFO).make(n, Vector3.FORWARD, "test", 0, PackedStringArray()))
	# Rally (alone: what a hit gives at any time comes after it).
	heal.hits_heal = false
	heal.clear()
	if player.style != null:
		player.style.reset()   # (no style rank: it would multiply the heals, docs/style_meter.md, "Ranks")
	heal.rally = true
	heal.hard_damage = false
	player.health = player.max_health
	hit.call(30.0)
	var lighter: float = heal.rally_amount
	var r = HitResult.new()
	r.damage = 10.0
	player.hit_confirmed.emit(r)
	var won: float = player.health - (player.max_health - 30.0)
	await create_timer(heal.rally_hold + heal.rally_fade + 0.3).timeout
	var faded: bool = heal.rally_amount == 0.0
	r.damage = 10.0
	var hp_before: float = player.health
	player.hit_confirmed.emit(r)
	var nothing_after: bool = player.health == hp_before
	_check("kit heal: rally: a hit leaves a lighter part, hitting back wins some back (a pistol shot, 10, wins back 10), then it fades",
		is_equal_approx(lighter, 30.0) and is_equal_approx(won, 10.0) and faded and nothing_after, [lighter, won, faded, nothing_after])
	# Every hit heals: with nothing left to win back, half of that; a hit that wins back the last bit gives the rest of itself at that rate; a scratch, cover: nothing.
	heal.hits_heal = true
	var gives := func(dmg: float, lighter_now: float, more := {}) -> float:
		heal.clear()
		heal.rally_amount = lighter_now
		player.health = 50.0
		var h = HitResult.new()
		h.damage = dmg
		for k: String in more:
			h.set(k, more[k])
		player.hit_confirmed.emit(h)
		return snappedf(player.health - 50.0, 0.01)
	var any := [gives.call(10.0, 0.0), gives.call(30.0, 0.0), gives.call(10.0, 30.0), gives.call(10.0, 4.0), gives.call(10.0, 0.0, {scratch = true}), gives.call(10.0, 0.0, {prop = true}),
		gives.call(10.0, 0.0, {heals = 25.0}), gives.call(90.0, 0.0, {heals = 25.0})]
	heal.rally = false
	any.append(gives.call(10.0, 30.0))
	heal.hits_heal = false
	any.append(gives.call(10.0, 0.0))
	_check("kit heal: every hit heals: 5 for a running cut at any time, 15 for one three times as hard; the rally's 10 first, then the rest of the hit; a scratch or cover nothing; a deep cut at least its own 25; without the rally still 5; switched off nothing",
		any == [5.0, 15.0, 10.0, 7.0, 0.0, 0.0, 25.0, 45.0, 5.0, 0.0], any)
	# ...and only from the speed you set (the user, 2026-12-22: "at speed 10 there is no heal, only from 11 and above").
	heal.hits_heal = true
	heal.rally = true
	var was_v: Vector3 = player.velocity
	var at_speed := func(v: Vector3, dmg: float, lighter_now: float, more := {}) -> float:
		player.velocity = v
		return gives.call(dmg, lighter_now, more)   # (it forgets your speed first: clear())
	heal.hits_heal_from_speed = 11.0
	var fast := [at_speed.call(Vector3(10, 0, 0), 10.0, 0.0), at_speed.call(Vector3(0, 0, 11), 10.0, 0.0), at_speed.call(Vector3(10, 25, 0), 10.0, 0.0), at_speed.call(Vector3(10, 0, 0), 10.0, 30.0),
		at_speed.call(Vector3(10, 0, 0), 10.0, 0.0, {heals = 25.0})]
	fast.append(at_speed.call(Vector3(0, -30, 0), 10.0, 0.0))
	heal.hits_heal_full_speed = 31.0
	fast.append_array([at_speed.call(Vector3(21, 0, 0), 10.0, 0.0), at_speed.call(Vector3(40, 0, 0), 10.0, 0.0)])
	heal.hits_heal_full_speed = 0.0
	heal.rally_from_speed = 20.0
	fast.append_array([at_speed.call(Vector3(15, 0, 0), 10.0, 30.0), at_speed.call(Vector3(20, 0, 0), 10.0, 30.0)])
	heal.rally_from_speed = 0.0
	_check("kit heal: from the speed you set: at 10 nothing, at 11 it heals; going up and down counts too (a jump, a dive); the rally and a deep cut's own heal as before; the full heal at its own speed, half of it halfway; the rally from its own speed",
		fast == [0.0, 5.0, 5.0, 10.0, 25.0, 5.0, 2.5, 5.0, 5.0, 10.0], fast)
	# Your fastest of the last moment counts: dash, slow down, hit.
	heal.clear()
	player.velocity = Vector3(30, 0, 0)
	heal._physics_process(0.016)
	player.velocity = Vector3.ZERO
	heal._physics_process(0.3)
	var just_after: float = heal.heal_speed()
	for i in 60:
		heal._physics_process(0.016)
	_check("kit heal: the speed it asks for is your fastest of the last 0.35 s, then it's your speed now", just_after == 30.0 and heal.heal_speed() == 0.0, [just_after, heal.heal_speed()])
	var memory: float = heal.heal_speed_memory
	var at_once := []
	for remembers: float in [0.0, 0.35]:   # (60 m/s, then 10: right after with 0; after its time with more, not sinking slowly)
		heal.heal_speed_memory = remembers
		heal.clear()
		player.velocity = Vector3(60, 0, 0)
		heal._physics_process(0.016)
		player.velocity = Vector3(10, 0, 0)
		if remembers > 0.0:
			heal._physics_process(0.3)
			at_once.append(heal.heal_speed())
		heal._physics_process(0.1)
		at_once.append(heal.heal_speed())
	heal.heal_speed_memory = memory
	player.velocity = Vector3.ZERO
	heal.clear()
	_check("kit heal: Heal Speed Memory 0 = your speed right now; with more, your speed now as soon as that time is over", at_once == [10.0, 60.0, 10.0], at_once)
	# The numbers on screen say that same speed.
	var lab = root.get_node("Lab")
	var was_open: bool = lab.is_open
	lab.is_open = true   # (its numbers are written with it open too)
	player.velocity = Vector3(30, -40, 0)
	lab.panel._stats_in = 0.0
	lab.panel._show_stats(0.0)
	_check("speed: the number in the corner is your real speed, up and down too", "speed 50.0" in lab.panel._window_stats.text, [lab.panel._window_stats.text])
	lab.is_open = was_open
	player.velocity = was_v
	heal.hits_heal_from_speed = 0.0
	heal.hits_heal = false
	# Hard damage.
	heal.rally = false
	heal.clear()
	heal.hard_damage = true
	player.health = player.max_health
	hit.call(40.0)
	var closed: float = heal.hard
	var flask: float = heal.give(100.0, "flask")
	var capped: bool = is_equal_approx(player.health, player.max_health - 20.0)
	await create_timer(heal.hard_hold + 0.6).timeout
	var opening: bool = heal.hard < 20.0 and heal.hard > 0.0
	_check("kit heal: hard damage: half a hit closes off the top of your bar, no heal goes past it (a flask either), then it opens again",
		is_equal_approx(closed, 20.0) and is_equal_approx(flask, 20.0) and capped and opening, [closed, flask, capped, heal.hard])
	heal.hard_damage = false
	heal.clear()
	# Parry heals.
	player.health = 50.0
	heal.parry_heals = false
	var off: float = heal.give(10.0, "parry")
	heal.parry_heals = true
	var on: float = heal.give(10.0, "parry")
	_check("kit heal: parry heals switched off give nothing; on, they heal", off == 0.0 and on == 10.0, [off, on])
	# Finisher heals.
	heal.finisher_heals = true
	var f = _spawn_fighter(player.global_position + Vector3(0, 0, -6))
	await _frames(3)
	f.target = player
	f.posture.push(f.posture.max_posture * 2.0, PackedStringArray(["parry"]))
	player.health = 40.0
	var CB = _combat()
	CB.arm(null)
	CB.strike(f, &"punch", 10.0, f.global_position + Vector3.UP * 0.9)
	var got: float = player.health - 40.0
	f.queue_free()
	await _hitstop_over()
	_check("kit heal: finisher heals: your finisher on a broken fighter gives health back", is_equal_approx(got, heal.finisher_heal), [got])
	heal.rally = keep[0]
	heal.parry_heals = keep[1]
	heal.finisher_heals = keep[2]
	heal.hard_damage = keep[3]
	heal.hits_heal = true
	heal.clear()
	player.health = hp0
	player.invulnerable = inv
	_check("kit heal: by default rally and parry heals are on, finisher heals and hard damage off (regen is off since 2026-12-14)", defaults, [defaults])


# Skip to a phase (practice): a fighter goes straight to phase 2 (its health mark, its opening
# move, the arena's event); an arena's practice phase starts every try there, retries too;
# phase 1 turns it off.
func _kit_phase_checks(player) -> void:
	var cmds = root.get_node("Lab").console.fights
	var FA = load("res://scripts/enemies/arena/fight_arena.gd")
	var inv: bool = player.invulnerable
	player.invulnerable = true
	var pos0: Vector3 = player.global_position
	var a = cmds.build_arena("test_arena")
	await _frames(10)
	var f = a.main_fighter()
	f.brain_on = false
	f.cancel_move()   # (it may be mid-move after 10 frames of fighting)
	var went: int = f.skip_to_phase(2)
	var at_mark: bool = f.health.health <= f.def.phases[0].at_health * f.health.max_health + 0.01
	var queued: bool = f.move == null and f._opening == f.def.phases[0].opening_move   # (brain off, as in the 3-2-1: it waits)
	f.target = player
	f.brain_on = true
	f._go(&"fight")
	await _frames(2)
	f.brain_on = false
	var opened: bool = queued and f.move != null and f.move.id == f.def.phases[0].opening_move
	var event: bool = a.fired("floor_falls")
	_check("kit phase: a fighter goes straight to phase 2 (its health mark, its opening move once the fight starts, the arena's event)",
		went == 2 and f.phase == 2 and at_mark and opened and event, [went, at_mark, queued, opened, event])
	cmds.cmd_arena("phase", "2")
	var b = cmds.build_arena("test_arena")
	await _frames(10)
	var g = b.main_fighter()
	var starts_there: bool = g.phase == 2
	g.brain_on = false
	var rec: Dictionary = b.record().duplicate()
	b._on_player_died()
	var not_recorded: bool = b.record() == rec   # (a practice run skipped ahead: no try, no best)
	var c = b.retry()
	await _frames(10)
	var retry_there: bool = c.main_fighter().phase == 2
	cmds.cmd_arena("phase", "1")
	var d = c.retry()
	await _frames(10)
	var off: bool = d.main_fighter().phase == 1 and FA.practice_phase == 1
	FA.practice_phase = 3
	d.leave()
	await _frames(4)
	var left_resets: bool = FA.practice_phase == 1
	_check("kit phase: practice phase 2: every try starts there (a retry too), isn't saved as a try or a best; phase 1 or leaving turns it off",
		starts_there and retry_there and off and not_recorded and left_resets, [starts_there, retry_there, off, not_recorded, left_resets])
	await _kit_review_checks(player, cmds)
	await _hitstop_over()
	cmds._clear_arenas()
	await _frames(2)
	_put(player, pos0)
	player.invulnerable = inv


# The weapon test (section "ttk"): every weapon fires for real (holding the trigger: its fire rate, reloads,
# charge, bolt; the sword: attack spammed) at a reference enemy, body hits, you standing
# still; how long it takes to kill must sit inside the weapon's range in
# tests/data/weapon_ttk.tres. A weapon without a range fails too (give it one).
func _kit_weapon_ttk(player, part := 0, parts := 1) -> void:
	var targets = load("res://tests/data/weapon_ttk.tres")
	var fx = root.get_node("Fx")
	var hs0: bool = fx.hitstop_enabled
	fx.hitstop_enabled = false   # (its own section: hit-stop freezes don't count toward the time anyway, so none are spent)
	var W = load("res://scripts/weapons/weapons.gd")
	var gun = player.gun
	var w0: int = gun.player.arsenal.weapon
	var inv: bool = player.invulnerable
	player.invulnerable = true
	var pos0: Vector3 = player.global_position
	var times := {}
	var bad := []
	var n := -1
	for slot: int in W.ordered():
		if not gun.player.arsenal.loadout().has(slot):
			continue   # (not in your loadout: not tested)
		n += 1
		if n % parts != part:
			continue   # (another part's: its own section, alongside)
		var d = W.def(slot)
		var blade: bool = not gun.works(d)   # (another handler works it: the sword, a swung weapon)
		var swung: bool = player.swinger.works(d)   # (the hammer, the whip: its left-mouse swings, clicked again and again)
		await _hold_weapon(player, slot)
		if not blade:
			gun.ammo = gun.stats.magazine_size
			gun.perfect_buff = 0.0
		_put(player, pos0)
		await _frames(30)   # (settled: standing still is steadiest)
		var f = load("res://scripts/enemies/fighter/fighter.gd").new()
		var fd = load("res://scripts/enemies/fighter/fighter_def.gd").new()
		fd.max_health = targets.enemy_health
		fd.head_height = 99.0   # (no head hits: body damage)
		f.def = fd
		f.brain_on = false
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.5
		cap.height = 2.0
		cs.shape = cap
		cs.position = Vector3.UP
		f.add_child(cs)
		root.add_child(f)
		var fwd: Vector3 = -player.global_basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		f.global_position = player.global_position + fwd * float(targets.distances.get(d.id, targets.sword_distance if blade else targets.gun_distance))
		await _frames(2)
		_aim_at(player, f.global_position + Vector3.UP * 1.0)
		await _frames(2)
		var frames := 0
		var t := 0.0   # game time: hit-stop freezes don't count (headless runs faster than real time)
		gun.trigger_held = not blade
		while frames < 60 * 60 and not f.health.is_dead:
			if swung and d.action(&"fire").trigger == 3:   # (a hold trigger, the chainsaw: held down; it overheats and cools as it would)
				player.swinger.held_by_code[&"fire"] = true
			elif swung:
				player.swinger.held_by_code[&"fire"] = not player.swinger.held_by_code.get(&"fire", false)
			elif blade:
				if not player.sword.swinging():   # (attack spammed: each slash as soon as the last ends)
					player.sword.slash()
			elif gun.stats.charge_time > 0.0:
				gun.trigger_held = not (gun.charging and gun.charge >= 1.0)   # (let go at a full charge)
			elif gun.shot_action().trigger == 0:   # (one shot per click: click again every other frame)
				gun.trigger_held = not gun.trigger_held
			await physics_frame
			frames += 1
			t += 1.0 / 60.0 * Engine.time_scale
		player.swinger.held_by_code.clear()
		gun.trigger_held = false
		if gun.player.arsenal.weapon != slot:
			bad.append([d.id, "not in hand"])
		times[d.id] = snappedf(t, 0.01)
		var rng: Variant = targets.ranges.get(d.id)
		if rng == null or t < rng.x or t > rng.y:
			bad.append([d.id, snappedf(t, 0.01), rng])
		if is_instance_valid(f):
			f.queue_free()
		await _hitstop_over()
	await _hold_weapon(player, w0)
	_put(player, pos0)
	player.invulnerable = inv
	fx.hitstop_enabled = hs0
	_check("kit weapons (part %d of %d): every weapon kills the reference enemy (%d health) within its range (tests/data/weapon_ttk.tres)" % [part + 1, parts, int(targets.enemy_health)],
		bad.is_empty() and not times.is_empty(), [times, bad])


## From the 2026-12-11 review: falling off an arena is a death the arena sees (not a quiet
## respawn that leaves it running); cover doesn't feed the rally heal; the flask won't
## start at the hard-damage cap.
func _kit_review_checks(player, cmds) -> void:
	var a = cmds.build_arena("test_arena")
	await _frames(10)
	a.main_fighter().brain_on = false
	var inv: bool = player.invulnerable
	player.invulnerable = false
	player.global_position = Vector3(player.global_position.x, player.kill_plane_y - 5.0, player.global_position.z)
	await _frames(3)
	var fell_lost: bool = a.lost and player.health <= 0.0 and player.process_mode == Node.PROCESS_MODE_DISABLED
	cmds._clear_arenas()
	await _frames(3)
	player.respawn()
	await _frames(3)
	var respawns_after: bool = player.fight == null and player.health > 0.0
	player.global_position = Vector3(player.global_position.x, player.kill_plane_y - 5.0, player.global_position.z)
	await _frames(3)
	var outside_respawns: bool = player.global_position.y > player.kill_plane_y and player.health > 0.0
	_check("kit review: falling off an arena is a death it sees (the death screen, frozen); outside a fight a fall still just respawns you",
		fell_lost and respawns_after and outside_respawns, [fell_lost, respawns_after, outside_respawns, player.health])
	player.invulnerable = inv
	# Rally: a hit on cover (a prop) wins nothing back; a hit on a foe does.
	var heal = player.healing
	var rally_was: bool = heal.rally
	heal.rally = true
	player.health = player.max_health * 0.5
	heal.rally_amount = 20.0
	var prop_hit := HitResult.new()
	prop_hit.damage = 50.0
	prop_hit.prop = true
	var h0: float = player.health
	heal._on_dealt(prop_hit)
	var prop_nothing: bool = is_equal_approx(player.health, h0)
	var foe_hit := HitResult.new()
	foe_hit.damage = 50.0
	heal._on_dealt(foe_hit)
	var foe_heals: bool = player.health > h0
	heal.rally = rally_was
	heal.rally_amount = 0.0
	var b = cmds.build_arena("test_arena")
	await _frames(4)
	var piece_flags := false
	for n in b.find_children("*", "", true, false):
		if n.has_method("receive_hit") and n.get("breakable") == true:
			var hi = HitInfo.new()
			hi.amount = 1.0
			piece_flags = n.receive_hit(hi).prop
			break
	cmds._clear_arenas()
	await _frames(2)
	_check("kit review: rally wins health back from hitting a foe, not from shooting cover (ArenaPiece hits say prop)",
		prop_nothing and foe_heals and piece_flags, [prop_nothing, foe_heals, piece_flags])
	# The flask: at the hard-damage cap there's nothing to drink for.
	var flask = null
	if player.items != null:
		flask = player.items.get_item(&"heal")
	if flask != null:
		var hd_was: bool = heal.hard_damage
		heal.hard_damage = true
		heal.hard = 30.0
		player.health = player.max_health - 30.0
		var at_cap_no: bool = not flask._ready_to_use()
		heal.hard = 10.0
		var below_cap_yes: bool = flask._ready_to_use() or player.is_dashing()
		heal.hard = 0.0
		heal.hard_damage = hd_was
		player.health = player.max_health
		_check("kit review: the heal flask won't start at the hard-damage cap (no charge spent for nothing), below it it will",
			at_cap_no and below_cap_yes, [at_cap_no, below_cap_yes])
	else:
		_check("kit review: found the heal flask item", false, player.items)
	player.health = player.max_health


## Systems plan #5: a Fight Kit fight is a real mode (the test dummy, mode 12). The run builds
## its arena instead of the classic box, 3-2-1 with its fighters still, then they fight;
## dying is the fight UI's death screen (the run's old screens stay out), a retry is straight
## back in (no 3-2-1), a win marks it beaten; "leave" asks the run; its codex page and death
## line come from its FighterDef.
func _kit_mode_checks() -> void:
	var lab = root.get_node("Lab")
	var mode_was: int = lab.effective_play_mode()
	await _switch_mode(12, 20)
	var run = get_first_node_in_group("run")
	var player = get_first_node_in_group("player")
	var main = current_scene
	if run == null or player == null or run.fight == null:
		_check("kit mode: the dummy mode builds its arena", false, [run, player, run.fight if run != null else null])
		lab.set_value("Lab", "play_mode", mode_was)
		await _frames(15)
		return
	var a = run.fight
	var f = a.main_fighter()
	var built: bool = a.is_inside_tree() and main.get_node_or_null("Arena") == null and a.run_owned \
		and f != null and f.def == Modes.get_mode(12).fighter and run.boss_label() == "TEST DUMMY"
	var start: Vector3 = a.spots(ArenaSpot.Kind.START)[0].global_position
	var at_start: bool = player.global_position.distance_to(start) < 1.5
	var warm: bool = run.state == run.State.WARMUP and not f.brain_on
	_check("kit mode: the dummy mode builds its arena (not the practice place), you at its start, its fighter is the boss, standing still through the 3-2-1",
		built and at_start and warm, [built, at_start, run.state, f.brain_on])
	run.warmup_left = 0.01
	await _frames(4)
	var fighting: bool = run.state == run.State.FIGHT and f.brain_on
	# Recordings and the codex know the kit boss: its damage counts, the pause codex opens on it.
	var tel = root.get_node("Telemetry")
	var tel_run_was = tel._run if is_instance_valid(tel._run) else null   # (an earlier section's run may be gone)
	tel._run = run   # (recording is off in tests: hook it as a real game does when the fight starts; no file written)
	tel._on_run_state(2)
	var dmg0: float = _stat("boss_dmg")
	f.health.take_damage(50.0, f.global_position)
	await _frames(1)
	var recorded: bool = _stat("boss_dmg") >= dmg0 + 49.0 and tel._kit == f
	var codex_on: bool = root.get_node("Codex")._current_boss() == "TEST DUMMY"
	tel._run = tel_run_was
	tel._kit = null
	_check("kit mode: its recording counts damage on the kit boss from the first hit; the pause codex opens on its page", recorded and codex_on,
		[recorded, tel._run_stats.get("boss_dmg", 0.0), codex_on])
	# Dying: the arena's death screen; the run notes the loss but its old screen stays out.
	player.invulnerable = false
	player.take_hit(100000.0, player.global_position + Vector3.FORWARD)
	await _frames(3)
	var lost: bool = a.lost and run.state == run.State.LOST and player.process_mode == Node.PROCESS_MODE_DISABLED
	var ui = main.find_child("Countdown", true, false)
	var old_mouse_kept: bool = ui == null or not ("_freed_mouse" in ui)   # (the run's own overlay is only the 3-2-1 now: no end screen to free the mouse)
	_check("kit mode: once the 3-2-1 is over it fights; dying is the arena's death screen (the run notes the loss, its own end screen stays out)",
		fighting and lost and old_mouse_kept, [fighting, a.lost, run.state, old_mouse_kept])
	# The Lab has the kit fight, built from its files: the fighter gets a tab named after it with
	# its stats, feel, posture, movement, each move and hit, each body part (own numbers each),
	# the arena its own tab; all fight changes. Its "brain on" switch is no knob (the 3-2-1).
	var T: String = f.def.title
	var m0 = f.def.moves[0]
	var kit_secs: bool = lab.has_section(T) and lab.has_section(T + ": stats") and lab.has_section(T + ": posture") \
		and not lab.setting_info(T + ": movement", "accel").is_empty() and lab.has_section("%s: move %s" % [T, m0.id]) \
		and (m0.hits.is_empty() or not lab.setting_info("%s: move %s hit 1" % [T, m0.id], "damage").is_empty()) \
		and lab.has_section(T + ": part Head") and lab.has_section("Arena") and lab.path_of(T + ": posture", "") == "Enemies  ›  %s  ›  Posture" % T \
		and lab._fight_sections.has(T + ": posture") and lab.setting_info(T, "brain_on").is_empty() and not lab.setting_info(T, "size").is_empty() and lab.setting_info(T, "corpse_time").is_empty()
	# A body part keeps its own numbers: the head changed, the other parts not.
	var head = f.parts.filter(func(p): return p.name == "Head")[0]
	var others: Array = f.parts.filter(func(p): return p.name != "Head").map(func(p): return p.damage_mult)
	lab.set_value(T + ": part Head", "damage_mult", 7.0)
	var parts_own: bool = is_equal_approx(head.damage_mult, 7.0) and f.parts.filter(func(p): return p.name != "Head").map(func(p): return p.damage_mult) == others
	lab.set_value(T + ": part Head", "damage_mult", null)
	# Size: its body grows with it.
	var body_scale: Vector3 = f.get_node("Body").scale
	lab.set_value(T, "size", 2.0)
	var grows: bool = f.get_node("Body").scale.is_equal_approx(body_scale * 2.0)
	lab.set_value(T, "size", null)
	grows = grows and f.get_node("Body").scale.is_equal_approx(body_scale)
	lab.set_value(T + ": posture", "max_posture", 222.0)
	var live_now: bool = is_equal_approx(f.posture.max_posture, 222.0) and lab.tweaked().has(T + ": posture")
	# Retry: a fresh arena, straight back in (no 3-2-1), the run follows it.
	var b = a.retry()
	await _frames(4)
	var g = b.main_fighter() if b != null else null
	var kept_on_retry: bool = g != null and g.posture != null and is_equal_approx(g.posture.max_posture, 222.0)
	lab.set_value(T + ": posture", "max_posture", null)
	var lab_back: bool = g != null and not is_equal_approx(g.posture.max_posture, 222.0) and not lab.tweaked().has(T + ": posture")
	_check("kit mode: the Lab has the kit fight from its files (a tab named after the fighter: stats, feel, posture, movement, each move and hit, each body part; the arena's tab; fight changes; no brain switch); a part keeps its own numbers; size grows its body; a number works now and on the fresh fighter after a retry; clearing puts the scene's back",
		kit_secs and parts_own and grows and live_now and kept_on_retry and lab_back, [kit_secs, parts_own, grows, live_now, kept_on_retry, lab_back])
	var retried: bool = b != null and run.fight == b and run.state == run.State.FIGHT and g != null and g.brain_on \
		and player.process_mode != Node.PROCESS_MODE_DISABLED and player.health > 0.0
	_check("kit mode: a retry is straight back in: a fresh arena, fighting at once (no 3-2-1), the run follows it",
		retried, [b, run.fight == b, run.state, g.brain_on if g != null else null])
	# A win: beaten, the run says won.
	player.invulnerable = true
	g.health.take_damage(g.health.max_health * 10.0, g.global_position)
	await _frames(4)
	var won: bool = b.won and run.state == run.State.WON and Progress.beaten.has("TEST DUMMY")
	_check("kit mode: killing its boss wins the run and marks it beaten", won, [b.won, run.state, Progress.beaten])
	var said: String = lab.console.beaten_line()
	_check("console: progress names what you have beaten", said.begins_with("Beaten: ") and said.contains("TEST DUMMY"), said)
	# Leave: the run decides (a door trip: back to the hub), the arena doesn't respawn you.
	var asked := [false]
	b.left.connect(func() -> void: asked[0] = true)
	var trip_was: bool = run.trip
	run.trip = false
	b.left.disconnect(run.leave)   # (the run would reload the scene: here just see it asks)
	var pos: Vector3 = player.global_position
	b.leave()
	await _frames(2)
	var leave_ok: bool = asked[0] and player.global_position.distance_to(pos) < 0.5
	run.trip = trip_was
	# Its codex page and death line come from its own files.
	var page: Dictionary = load("res://scripts/ui/codex_data.gd").kit_boss("TEST DUMMY", Modes.get_mode(12).fighter)
	var info_ok: bool = Modes.get_mode(12).fighter.death_title == "YOU GOT DUMMIED" and page["body"].contains("lunge") \
		and page["body"].contains("dash aside") and page["body"].contains("At half health")
	_check("kit mode: \"leave\" asks the run (not a respawn at the level's start); its codex page and death line come from its FighterDef and moves",
		leave_ok and info_ok, [asked[0], info_ok])
	Progress.beaten.erase("TEST DUMMY")
	# Records last between sessions: saved, then read back fresh (a throwaway file, not yours).
	var FR = load("res://scripts/enemies/arena/fight_records.gd")
	var keep_recs: Dictionary = FR.all.duplicate(true)
	FR.path = "user://test_fight_records.json"
	FR.all = {"res://x.tscn": {"tries": 7, "best": 0.5, "best_phase": 2, "won": true, "best_time": 61.5, "wins": 2, "cleared": {"1": 5}, "best_split": {"1": 31.5}}}
	FR.save()
	FR.all = {}
	FR.loaded = false
	FR.read()
	var saved_ok: bool = int(FR.all.get("res://x.tscn", {}).get("tries", 0)) == 7 and is_equal_approx(float(FR.all["res://x.tscn"]["best_time"]), 61.5) \
		and int(FR.all["res://x.tscn"]["wins"]) == 2 and int(FR.all["res://x.tscn"]["cleared"]["1"]) == 5 and is_equal_approx(float(FR.all["res://x.tscn"]["best_split"]["1"]), 31.5)
	DirAccess.remove_absolute(FR.path)
	FR.path = FR.PATH
	FR.all = keep_recs
	_check("kit mode: tries and bests are saved and read back in a later session", saved_ok, FR.all)
	var old_key: String = "res://scenes/" + "kit/arenas/blade_arena.tscn"
	_check("kit mode: a fight keeps its record wherever its scene is moved to (the name in the file is the old path, for good)",
		FR.key_of("res://scenes/" + "anywhere/blade_arena.tscn") == old_key and is_same(run.fight.record(), FR.of(FR.key_of(run.fight.scene_file_path))), [FR.key_of("res://scenes/" + "anywhere/blade_arena.tscn"), run.fight])
	# A best counts on your own tuning when it's MAIN's; a number off MAIN, or a setting back at the script's own where MAIN has
	# one, doesn't (a MAIN in a throwaway folder, not yours).
	var lab_m = root.get_node("Lab")
	var keep := [lab_m.preset_folder, lab_m._use_files, lab_m._base, lab_m._overrides, lab_m._meant]
	DirAccess.make_dir_recursive_absolute("user://test_presets")
	var own_run: float = lab_m.own_value("Player", "run_speed")
	var own_dash: float = lab_m.own_value("Dash", "dash_speed")   # (MAIN may hold the script's own number: then it's MAIN's with and without a saved one)
	SafeFile.write_text("user://test_presets/MAIN.json", JSON.stringify({"Player": {"run_speed": 15.0}, "Dash": {"dash_speed": own_dash}, "Lab": {"enemy_attackers": 5}}))
	lab_m.preset_folder = "user://test_presets"
	lab_m._use_files = true
	lab_m._base = {}
	lab_m._read_main()
	var on_main := {}
	for row: Array in [["as MAIN", {"Player": {"run_speed": 15.0}}], ["faster", {"Player": {"run_speed": 18.0}}], ["script's own", {}]]:
		lab_m._overrides = row[1]
		lab_m.set_value("Lab", "enemy_attackers", 5)   # (a whole number, MAIN's own: the file has it as 5.0)
		on_main[row[0]] = lab_m.tweaked()
	lab_m._overrides = {"Player": {"run_speed": 15.0}}
	lab_m.set_value("Lab", "enemy_attackers", 5)
	lab_m.set_value("Dash", "dash_speed", own_dash + 5.0)
	on_main["dash changed"] = lab_m.tweaked()
	lab_m.set_value("Dash", "dash_speed", own_dash)
	on_main["dash put back"] = lab_m.tweaked()
	lab_m._overrides = {}
	lab_m.set_value("Lab", "enemy_attackers", null)
	lab_m._overrides = {}
	lab_m.start_from({"Player": {"run_speed": 15.0}})   # (an exported game: it starts from MAIN, any change counts)
	on_main["exe, as it starts"] = lab_m.tweaked()
	lab_m._overrides = {"Player": {"run_speed": 18.0}}
	on_main["exe, changed"] = lab_m.tweaked()
	lab_m._overrides = {"Player": {"run_speed": own_run}}
	on_main["exe, script's own"] = lab_m.tweaked()
	lab_m.preset_folder = keep[0]
	lab_m._use_files = keep[1]
	lab_m._base = keep[2]
	lab_m._overrides = keep[3]
	lab_m._meant = keep[4]
	DirAccess.remove_absolute("user://test_presets/MAIN.json")
	_check("kit mode: a best counts when your fight settings are MAIN's (from Godot or in an exe); off MAIN it doesn't",
		on_main == {"as MAIN": [], "faster": ["Player"], "script's own": ["Player"], "dash changed": ["Dash"], "dash put back": [],
			"exe, as it starts": [], "exe, changed": ["Player"], "exe, script's own": ["Player"]} and own_run != 15.0, on_main)
	# Reset tab on the Testing tab, in the middle of a fight: its settings go back, you stay in the fight.
	lab.open()
	var titles := range(lab.panel.tabs.get_tab_count()).map(func(i: int) -> String: return lab.panel.tabs.get_tab_title(i))
	var tab_was: int = lab.panel.tabs.current_tab
	lab.panel.tabs.current_tab = titles.find("Testing")
	lab.set_value("Debug", "show_shots", true)
	var in_fight: int = run.get_instance_id()
	var reset_there: bool = lab.panel.shown_entries().has("Lab") and lab.panel.shown_entries().has("Debug")
	(lab.panel.get_node("%ResetTab") as Button).pressed.emit()
	lab.reset_section("Lab")   # (the console's: reset lab)
	lab.panel.tabs.current_tab = tab_was
	lab.close()
	await _frames(12)
	var stayed: bool = _flow().mode == 12 and lab.effective_play_mode() == 12 and is_instance_id_valid(in_fight)
	_check("lab: Reset tab on the Testing tab, in a fight: its settings are back, you're still in the same fight", reset_there and not lab.is_changed("Debug", "show_shots") and stayed,
		[reset_there, stayed, _flow().mode])
	if not stayed:
		lab.set_value("Lab", "play_mode", mode_was)
		await _frames(20)
		return
	# The door route, for real: from VERTIGO through a door into the kit fight (no door
	# in there), "leave" takes you back to VERTIGO.
	await _switch_mode(7, 20)
	var hub_run = get_first_node_in_group("run")
	var door: Node = _open_test_door("Sealed1", "dummy") if hub_run != null else null   # (the test dummy has no door: a sealed frame opened for the test)
	if hub_run == null or door == null:
		_check("kit mode: a door trip from VERTIGO", false, [hub_run, door])
	else:
		hub_run._on_door(12, door)
		await _frames(25)
		var trun = get_first_node_in_group("run")
		var back: Node3D = null
		for d in get_nodes_in_group("portals"):
			if d.name == "DoorBack":
				back = d
		var no_back := back == null   # (off for now: Lab door_back_in_fights)
		var tripped: bool = trun != null and trun.trip and trun.fight != null and trun.mode == 12
		if tripped:
			trun.fight.leave()
		await _frames(25)
		var home: bool = _flow().mode == 7 and get_first_node_in_group("run") != null and get_first_node_in_group("run").mode == 7
		_check("kit mode: a door trip from VERTIGO lands in the kit fight, with no door in there; \"leave\" takes you back to VERTIGO",
			tripped and no_back and home, [tripped, no_back, home])
	lab.set_value("Lab", "play_mode", mode_was)
	await _frames(20)


# The review's fixes (2026-12-12): a bomb of yours warns enemies' reflexes (LOB while it
# flies over them, BLAST in its last moments); size grows the capsule hits land on; one Lab
# knob for every kit enemy's damage (a fight change); a kit enemy outside a fight gets its Lab
# tabs; the codex's weapon text comes from the weapon files.
func _kit_fixes_1212(player) -> void:
	var reader = load("res://scripts/combat/threat_reader.gd").find(tree)
	var lab = root.get_node("Lab")
	var tg = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	root.add_child(tg)
	tg.add_to_group(reader.WATCHERS)   # (a stand-in for an enemy that reads you)
	tg.global_position = Vector3(30, 0, -30)
	_put(player, Vector3(30, 1, -10))
	var bdef = load("res://resources/weapons/bomb_launcher/bomb_launcher_weapon.tres")
	var hang = bdef.actions[0].shot.duplicate()   # (one that hangs over it: barely moving, a 1 s fuse)
	hang.gravity = 0.01
	hang.speed = 0.5
	hang.life = 1.0
	var gr = load("res://scripts/projectiles/shot.gd").fire_yours(hang, player, bdef, tg.global_position + Vector3(0, 2.5, 0), Vector3.UP)
	await _frames(3)
	var lob: int = reader.read(tg)
	await _frames(30)
	var blast: int = reader.read(tg)
	if is_instance_valid(gr):
		gr.free()
	tg.free()
	var warn_ok: bool = lob & reader.LOB != 0 and lob & reader.BLAST == 0 and blast & reader.BLAST != 0
	# Size: the capsule your hits land on grows with it.
	var f = _spawn_fighter(Vector3(40, 0, -40))
	await _frames(3)
	var cap1: Array = f.get_hit_capsule()
	f.size = 2.0
	var cap2: Array = f.get_hit_capsule()
	var size_ok: bool = absf(float(cap2[2]) - float(cap1[2]) * 2.0) < 0.01 \
		and absf((cap2[1] - cap2[0]).length() - (cap1[1] - cap1[0]).length() * 2.0) < 0.05
	# Its Lab tabs (it isn't in a fight).
	var ftitle: String = f.def.title
	var tabs_ok: bool = lab.has_section(ftitle)
	f.queue_free()
	await _frames(3)
	tabs_ok = tabs_ok and not lab.has_section(ftitle)   # (gone with it)
	# Every kit enemy's damage, at once.
	lab.set_value("Lab", "enemy_damage", 2.0)
	var dmg_on: bool = is_equal_approx(load("res://scripts/enemies/fighter/fighter.gd").damage_scale, 2.0) and lab.tweaked().has("Lab")
	lab.set_value("Lab", "enemy_damage", null)
	var dmg_off: bool = is_equal_approx(load("res://scripts/enemies/fighter/fighter.gd").damage_scale, 1.0) and not lab.tweaked().has("Lab")
	_check("kit: a bomb of yours warns enemies (LOB flying over, BLAST about to go off); size grows the hit capsule; a loose kit enemy gets Lab tabs; Lab enemy_damage scales every kit hit (a fight change)",
		warn_ok and size_ok and tabs_ok and dmg_on and dmg_off, [lob, blast, cap1[2], cap2[2], tabs_ok, dmg_on, dmg_off])
	# The codex reads the weapon files: the Guns page has each carried gun's line with its key,
	# the sword its own page, the key list what you carry.
	var CD = load("res://scripts/ui/codex_data.gd")
	var guns := ""
	var sword := ""
	for e: Dictionary in CD.entries():
		if e["title"] == "Guns":
			guns = e["body"]
		elif e["title"] == "Sword":
			sword = e["body"]
	var keys := ""
	for e: Dictionary in CD.entries():
		if e["title"] == "Controls":
			keys = e["body"]
	var old_names: Array[String] = []   # (the old bosses, in legacy/ since 2026-12-13: no page talks about them)
	for e: Dictionary in CD.entries():
		for boss: String in ["BONK", "SPINDL", "MOLTO", "GLOOP", "PIQUE", "DROMO", "MURMUR", "ARGOSY", "SHRIKE"]:
			if String(e["body"]).contains(boss) or String(e["title"]).contains(boss):
				old_names.append("%s: %s" % [e["title"], boss])
	_check("codex: no page talks about the retired bosses", old_names.is_empty(), old_names)
	_check("codex: weapon text comes from each weapon's file (key numbers filled in); only weapons you carry",
		guns.contains("Assault rifle[/b] (3)") and guns.contains("Sniper[/b] (5)") and not guns.contains("Rail[/b]") \
		and sword.begins_with("Key 1 ") and keys.contains("sword / pistol / assault rifle / shotgun / sniper"), [guns.left(80), sword.left(20)])


# Second review (2026-12-12): two kinds with the same title get their own Lab tabs; a phase's
# removed move is gone as a follow-up or reflex too; an empty phase slot is skipped; a twitch
# comes back to how the body was posed; a piercing shot skips every box of a fighter; level
# hazards aren't the fights' throwaway "hazards"; the Lab drops changes of a section not in the
# scene; a charge is dropped when the hands lock.
func _kit_fixes_1212b(player) -> void:
	var lab = root.get_node("Lab")
	var scene = load("res://scenes/enemies/test_dummy.tscn")
	var f1 = scene.instantiate()
	f1.brain_on = false
	var f2 = scene.instantiate()
	f2.brain_on = false
	var d2 = f1.def.duplicate()   # (another kind, same title)
	var p_rm = load("res://scripts/enemies/moves/phase_def.gd").new()
	p_rm.at_health = 0.9
	p_rm.remove_moves.append(f1.def.moves[0].id)
	d2.phases = Array([null, p_rm], TYPE_OBJECT, &"Resource", load("res://scripts/enemies/moves/phase_def.gd"))   # (its own list: the shared file's stays as it is)
	f2.def = d2
	root.add_child(f1)
	root.add_child(f2)
	f1.global_position = Vector3(50, 0, -50)
	f2.global_position = Vector3(56, 0, -50)
	await _frames(3)
	var t: String = f1.def.title
	var own := 0
	for s: String in lab.section_titles():
		if s.begins_with(t + " (") and not s.contains(":"):
			own += 1
	var tabs_ok: bool = own == 2 and not lab.has_section(t)
	# The empty slot is skipped: at 80% it's in phase 3 (the remover), the move gone everywhere.
	var gone_id: StringName = f1.def.moves[0].id
	f2.health.health = f2.health.max_health * 0.8
	f2._check_phase()
	var phase_ok: bool = f2.phase == 3 and not f2._by_id.has(gone_id) and not f2.force_move(gone_id) \
		and not f2.moves.any(func(m) -> bool: return m.id == gone_id)
	# A twitch leans from the body's pose and comes back to it.
	var body: Node3D = f1.get_node("Body")
	body.rotation = Vector3(0, 0.7, 0)
	f1.feel._do_twitch(Vector3(1, 0, 0))
	await _frames(2)
	var leaned: bool = not body.rotation.is_equal_approx(Vector3(0, 0.7, 0))
	await create_timer(0.4).timeout
	var twitch_ok: bool = leaned and body.rotation.distance_to(Vector3(0, 0.7, 0)) < 0.01
	# A piercing shot: its body and every part's box are skipped together.
	var skips: Array = f1.shot_skips()
	var skip_ok: bool = skips.has(f1.get_rid()) and skips.size() == 1 + f1.parts.filter(func(bp) -> bool: return bp.box_rid().is_valid()).size()
	f1.queue_free()
	f2.queue_free()
	await _frames(3)
	# Level hazards stay when a fight ends (it clears the group "hazards").
	var group_ok: bool = load("res://scripts/levels/hazards/hazard.gd").GROUP != "hazards"
	# Lab: a section that isn't in this scene can still be reset.
	lab._overrides["Not here"] = {"x": 1}
	lab.reset_section("Not here")
	var reset_ok: bool = not lab._overrides.has("Not here")
	# Hands locked mid-charge: the charge is dropped, not fired when they're back.
	var gun = player.gun
	gun.charging = true
	gun.charge = 0.8
	var pm = gun.process_mode
	gun.process_mode = Node.PROCESS_MODE_DISABLED
	var charge_ok: bool = not gun.charging and gun.charge == 0.0
	gun.process_mode = pm
	_check("kit review 2: same-title kinds get their own Lab tabs; an empty phase slot is skipped and a removed move is gone everywhere; a twitch comes back to the pose; a pierce skips all of a fighter; level hazards survive a fight's end; the Lab resets a section not in the scene; a charge drops when the hands lock",
		tabs_ok and phase_ok and twitch_ok and skip_ok and group_ok and reset_ok and charge_ok,
		[own, phase_ok, f2.phase if is_instance_valid(f2) else -1, leaned, twitch_ok, skip_ok, group_ok, reset_ok, charge_ok])


# Indoors (tests/levels/indoor_test.tscn): a leap lowers its arc under a ceiling, a spot
# behind a wall can't be leapt to, out in the open the arc stays as asked; a fighter doesn't
# notice you through a wall (only when it sees you, or hears you close by).
func _kit_indoor_checks(player) -> void:
	var at := Vector3(0, 1100, 0)
	var lvl = load("res://tests/levels/indoor_test.tscn").instantiate()
	lvl.position = at
	root.add_child(lvl)
	var f = _spawn_fighter(at + Vector3(15, 0, 0))   # (in the side room)
	_put(player, at + Vector3(8, 0.1, -7))       # (in the hall, behind the wall beside its doorway)
	await _frames(4)
	var leaps = load("res://scripts/enemies/fighter/fighter_leaps.gd")
	var under: float = leaps.leap_height(f, at + Vector3(-6, 0, 4), at + Vector3(6, 0, 4), 6.0)   # (hall: roof at 6 m)
	var blocked: float = leaps.leap_height(f, at + Vector3(0, 0, 0), at + Vector3(0, 0, -14), 3.0)   # (through the north wall)
	var open: float = leaps.leap_height(f, at + Vector3(-6, 0, 16), at + Vector3(6, 0, 16), 3.0)   # (outside)
	var leap_ok: bool = under >= 0.0 and under < 6.0 and is_equal_approx(blocked, -1.0) and is_equal_approx(open, 3.0)
	# Sight: it can't see you through the wall; it waits; then you step into its doorway's line.
	var hidden: bool = not f.sees(player)
	f.target = player
	f.brain_on = true
	await create_timer(0.6).timeout
	var stayed: bool = f.situation == &"idle"
	_put(player, at + Vector3(4, 0.1, 0))   # (in line with the doorway, in sight)
	await create_timer(0.5).timeout
	var noticed: bool = f.situation != &"idle"
	f.brain_on = false
	f.queue_free()
	lvl.queue_free()
	await _frames(3)
	_check("kit indoors: a leap lowers its arc under a roof, can't go through a wall, stays as asked outside; a fighter doesn't notice you through a wall, only once it sees you",
		leap_ok and hidden and stayed and noticed, [under, blocked, open, hidden, stayed, noticed])


# Projectiles (docs/projectiles.md): the shapes a volley makes, every way a shot can fly, what
# it does when it lands (on you, through a wall, parried back, a blast, a split, fire left
# behind), rain with its marks, a volley cut short, and the gunner dummy firing from its move.
func _kit_shot_checks(player) -> void:
	var KS = load("res://scripts/projectiles/shot.gd")
	var VO = load("res://scripts/projectiles/volley.gd")
	var HI = load(HIT_INFO)
	var shot := func(n: String) -> Resource: return load("res://resources/enemies/shots/%s.tres" % n)
	var vol := func(n: String) -> Resource: return load("res://resources/enemies/volleys/%s.tres" % n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# 1. Shapes (aim forward = -Z).
	var f := Vector3.FORWARD
	var r := Vector3.RIGHT
	var u := Vector3.UP
	var fan: Array = VO.shape_of(vol.call("fan3"), f, r, u, rng)
	var fan_ok: bool = fan.size() == 3 and absf(rad_to_deg((fan[0][1] as Vector3).angle_to(fan[2][1])) - 30.0) < 0.5 \
		and (fan[1][1] as Vector3).is_equal_approx(f)
	var ring: Array = VO.shape_of(vol.call("ring"), f, r, u, rng)
	var sum := Vector3.ZERO
	for s in ring:
		sum += s[1]
	var ring_ok: bool = ring.size() == 16 and sum.length() < 0.01 and ring.all(func(s) -> bool: return absf((s[1] as Vector3).y) < 0.001)
	var sph: Array = VO.shape_of(vol.call("sphere"), f, r, u, rng)
	var ups := sph.filter(func(s) -> bool: return (s[1] as Vector3).y > 0.5).size()
	var downs := sph.filter(func(s) -> bool: return (s[1] as Vector3).y < -0.5).size()
	var sph_ok: bool = sph.size() == 48 and ups > 5 and ups == downs
	var wall: Array = VO.shape_of(vol.call("wall"), f, r, u, rng)   # 11 x 3, one gap two columns wide
	var line: Array = VO.shape_of(vol.call("line"), f, r, u, rng)
	var hoop: Array = VO.shape_of(vol.call("hoop"), f, r, u, rng)
	var hoop_ok: bool = hoop.size() == 16 and hoop.all(func(s) -> bool: return absf((s[0] as Vector3).length() - 2.5) < 0.01 and (s[1] as Vector3) == f)
	var line_ok: bool = line.size() == 7 and is_equal_approx((line[0][0] as Vector3).x, -4.5) and is_equal_approx((line[6][0] as Vector3).x, 4.5)
	var cone: Array = VO.shape_of(vol.call("shotgun"), f, r, u, rng)
	var cone_ok: bool = cone.size() == 12 and cone.all(func(s) -> bool: return rad_to_deg((s[1] as Vector3).angle_to(f)) <= 11.01)
	var gap_v = vol.call("ring").duplicate()
	gap_v.gaps = 1
	gap_v.gap_width = 3
	var gapped: Array = VO.shape_of(gap_v, f, r, u, rng)
	_check("projectiles: a volley's shapes: a fan's spread, a flat even ring, a sphere every way, a wall with a gap, a line, a hoop, a cone, a ring with a gap",
		fan_ok and ring_ok and sph_ok and wall.size() == 27 and line_ok and hoop_ok and cone_ok and gapped.size() == 13,
		[fan_ok, ring_ok, sph_ok, wall.size(), line_ok, hoop_ok, cone_ok, gapped.size()])

	# 2. How it flies (high in empty air, away from you).
	_put(player, Vector3(0, 2000, 900))
	var at := Vector3(0, 1500, 0)
	var holder := Node3D.new()
	root.add_child(holder)
	var make := func(d: Resource, pos: Vector3, vel: Vector3, tgt = null):
		var k = KS.new()
		k.def = d
		k.spawn_at = pos
		k.velocity = vel
		k.target = tgt
		holder.add_child(k)
		return k
	var straight = make.call(shot.call("orb"), at, Vector3(0, 0, -12))
	var speeding = make.call(shot.call("rocket_orb"), at + Vector3(5, 0, 0), Vector3(0, 0, -3))
	var lob = make.call(shot.call("rock"), at + Vector3(10, 0, 0), Vector3(0, 0, -17))
	var curving = make.call(shot.call("curver"), at + Vector3(15, 0, 0), Vector3(0, 0, -9))
	var bait := Node3D.new()   # (a target off to the side: homing and waiting shots turn to it)
	holder.add_child(bait)
	bait.global_position = at + Vector3(40, -0.9, 0)
	var homing = make.call(shot.call("wisp"), at + Vector3(20, 0, 0), Vector3(0, 0, -8), bait)
	var waiting = make.call(shot.call("stop_go"), at + Vector3(25, 0, 0), Vector3(0, 0, -9), bait)
	var weaving = make.call(shot.call("weaver"), at + Vector3(30, 0, 0), Vector3(0, 0, -10))
	var t0 := Time.get_ticks_msec()
	await _frames(30)   # half a second
	var gone: float = straight.global_position.distance_to(at)
	var straight_ok: bool = absf(gone - 6.0) < 0.5 and absf(straight.global_position.x - at.x) < 0.01
	var speed_ok: bool = speeding.velocity.length() > 12.0
	var fell: float = at.y - lob.global_position.y
	var lob_ok: bool = fell > 1.5 and lob.velocity.y < -8.0
	var curve_ok: bool = absf(curving.velocity.x) > 2.0
	var home_ok: bool = homing.velocity.x > 2.0
	var wait_pos: Vector3 = waiting.global_position
	await _frames(12)   # 0.7 s: it hangs still
	var hung: bool = waiting.global_position.distance_to(wait_pos) < 0.05 and waiting.velocity.length() < 0.01
	await _frames(30)   # then it goes at the bait, at its new speed
	var went: bool = waiting.velocity.x > 15.0
	var weave_ok: bool = absf(weaving.global_position.x - (at.x + 30.0)) > 0.3
	_check("projectiles: flight: straight at its speed, speeding up, a lob falls, a curve turns, homing turns to its target, a waiting shot hangs then goes at its target, a weave sways",
		straight_ok and speed_ok and lob_ok and curve_ok and home_ok and hung and went and weave_ok,
		[gone, speeding.velocity.length(), fell, curving.velocity, homing.velocity, hung, waiting.velocity, weaving.global_position.x - at.x - 30.0])
	for c in holder.get_children():
		c.queue_free()
	await _frames(2)

	# 3. Bounce: off a wall and back; a plain one ends on the wall.
	var wall_box: StaticBody3D = _test_box(at + Vector3(0, 0, -4), Vector3(6, 6, 0.4))
	await _frames(2)
	var bouncer = make.call(shot.call("bouncer"), at + Vector3(-1, 0, 0), Vector3(0, 0, -16))
	var ender = make.call(shot.call("orb"), at + Vector3(1, 0, 0), Vector3(0, 0, -16))
	await _frames(25)
	var bounced: bool = is_instance_valid(bouncer) and bouncer.velocity.z > 10.0 and bouncer.global_position.z > at.z - 3.5
	var ended: bool = not is_instance_valid(ender)
	_check("projectiles: a bouncing shot comes back off a wall; a plain one ends on it", bounced and ended,
		[bouncer.velocity if is_instance_valid(bouncer) else "gone", ended])
	for c in holder.get_children():
		c.queue_free()

	# 4. On you: its damage (the enemy damage scale), flags reach your side; behind a wall you're safe.
	var floor_box: StaticBody3D = _test_box(at + Vector3(0, -1, 0), Vector3(40, 1, 40))
	_put(player, at + Vector3(0, -0.5, 4))
	await _frames(3)
	player.last_hurt_source = ""
	player.health = player.max_health
	var got := []
	var on_hit := func(h) -> void: got.append(h)
	var orb = make.call(shot.call("orb"), at + Vector3(0, 0.4, 10), Vector3(0, 0, -12))
	await _frames(40)
	var lost: float = player.max_health - player.health
	var hit_ok: bool = is_equal_approx(lost, 10.0 * load("res://scripts/enemies/fighter/fighter.gd").damage_scale) and not is_instance_valid(orb) \
		and player.last_hurt_source != ""   # (it says what it was: recordings, "what got you")
	player.health = player.max_health
	_put(player, at + Vector3(0, -0.5, -5.5))   # (behind the wall)
	await _frames(3)
	var blocked = make.call(shot.call("bolt"), at + Vector3(0, 0.4, 3), Vector3(0, 0, -30))
	await _frames(20)
	var safe: bool = player.health == player.max_health and not is_instance_valid(blocked)
	var heavy = make.call(shot.call("heavy"), at + Vector3(30, 0, 0), Vector3.ZERO)
	var orb2 = make.call(shot.call("orb"), at + Vector3(32, 0, 0), Vector3.ZERO)
	var drop = make.call(shot.call("drop"), at + Vector3(34, 0, 0), Vector3.ZERO)
	var flags_ok: bool = not heavy.parryable() and heavy.blockable() and orb2.parryable() and orb2.blockable() and not drop.blockable() and not drop.parryable()
	for c in holder.get_children():
		c.queue_free()
	_check("projectiles: a shot that reaches you takes its damage; a wall between keeps you safe; its flags say if it can be blocked or parried",
		hit_ok and safe and flags_ok, [lost, safe, flags_ok])

	# 5. Parried back: it hurts the enemy that fired it.
	var fd = _spawn_fighter(at + Vector3(12, -0.5, -12), {}, "res://scenes/enemies/gunner_dummy.tscn")   # (clear of the wall)
	_put(player, at + Vector3(0, -0.5, 4))
	await _frames(3)
	var hp_f: float = fd.health.health
	var back = make.call(shot.call("orb"), at + Vector3(12, 0.6, 0), Vector3(0, 0, 12))
	back.shooter = fd
	await _frames(1)
	var marked := [0]
	var on_mark := func(_r) -> void: marked[0] += 1
	player.hit_confirmed.connect(on_mark)
	back.parry(Vector3(0, 0, -1), 1.5, 2.0, player)
	await _frames(50)
	await _hitstop_over()
	player.hit_confirmed.disconnect(on_mark)
	var parried_ok: bool = fd.health.health < hp_f and marked[0] >= 1
	_check("projectiles: a parried kit shot flies back and hurts its enemy; the hit marker is the parrier's", parried_ok, [hp_f, fd.health.health, marked[0]])

	# 6. When it ends: a blast (walls stop it), a split into a new volley, fire left on the floor.
	player.health = player.max_health
	_put(player, at + Vector3(0, -0.5, 1.5))
	await _frames(3)
	var rock = make.call(shot.call("rock"), at + Vector3(0, 1.0, 0), Vector3(0, -10, 0))
	await _frames(15)
	var blast_lost: float = player.max_health - player.health
	player.health = player.max_health
	_put(player, at + Vector3(0, -0.5, -5.5))   # (behind the wall from the next blast)
	await _frames(3)
	var rock2 = make.call(shot.call("rock"), at + Vector3(0, 1.0, -2.0), Vector3(0, -10, 0))
	await _frames(15)
	var walled: bool = player.health == player.max_health
	_put(player, at + Vector3(0, -0.5, 14))
	await _frames(2)
	var before: int = _shots().size()
	var burst = make.call(shot.call("burst"), at + Vector3(10, 1, 6), Vector3(0, 0, 1))
	await _frames(90)   # 1.3 s of life, then it bursts in the air
	var pellets: int = _shots().filter(func(k) -> bool: return k.def.label == "pellet").size()
	var flask = make.call(shot.call("fire_flask"), at + Vector3(-10, 1, 6), Vector3(0, -6, 0))
	await _frames(20)
	var left: Array = get_nodes_in_group("projectiles_left")
	var fire_ok: bool = left.size() == 1 and absf((left[0] as Node3D).global_position.y - (at.y - 0.5)) < 0.1
	_check("projectiles: a rock's blast hurts you near it but not past a wall; a bursting orb splits into its ring; a fire flask leaves fire where it lands",
		blast_lost > 0.0 and walled and pellets == 10 and fire_ok, [blast_lost, walled, pellets, left.size()])
	VO.clear_all(tree)
	for c in holder.get_children():
		c.queue_free()
	await _frames(2)
	# What one of yours splits into starts at your shot's speed (here x2); an enemy's at Enemy Shot Speed (here x0.5).
	KS.speed_scale = 0.5
	var start_speeds := func(yours: bool) -> Array:   # (each piece just made, times its file's speed)
		return _shots().filter(func(k) -> bool: return k.yours == yours and k.depth == 1 and not k.ended).map(
			func(k) -> float: return snappedf(k.velocity.length() / k.def.speed, 0.01))
	var theirs = make.call(shot.call("burst"), at + Vector3(10, 1, 6), Vector3(0, 0, 1))
	theirs.end(theirs.global_position, Vector3.ZERO, false)
	var their_pieces: Array = start_speeds.call(false)
	var my_burst = KS.fire_yours(shot.call("burst"), player, null, at + Vector3(10, 1, 6), Vector3(0, 0, 1), null, null, 2.0)
	var my_side: Dictionary = my_burst.side()
	my_burst.end(my_burst.global_position, Vector3.ZERO, false)
	var my_pieces: Array = start_speeds.call(true)
	var drops_now = vol.call("rain_on_you").duplicate()
	drops_now.warn_time = 0.0
	drops_now.repeats = 1
	VO.start(drops_now, player, null, null, null, at + Vector3(10, 0, 6), Vector3.FORWARD, holder, 1, my_side)
	var my_drops: Array = start_speeds.call(true).slice(my_pieces.size())
	KS.speed_scale = 1.0
	_check("projectiles: what your own shot splits into starts at your shot's speed (a ring, drops from above), an enemy's at Enemy Shot Speed",
		their_pieces.size() == 10 and their_pieces.all(func(k: float) -> bool: return k == 0.5) and my_pieces.size() == 10 and my_pieces.all(func(k: float) -> bool: return k == 2.0)
		and my_drops.size() == 5 and my_drops.all(func(k: float) -> bool: return k == 2.0), [their_pieces, my_pieces, my_drops])
	VO.clear_all(tree)
	for k in _shots():
		k.queue_free()
	await _frames(2)

	# 7. Volleys: repeats that turn (a spiral), cut short when its enemy flinches; rain marks first.
	fd.target = player
	var sp = VO.start(vol.call("spiral"), fd, null, player, null, at + Vector3(0, 1, -10), Vector3.BACK, holder)
	await _frames(14)   # 0.23 s: three bursts of five
	var spiral_n: int = _shots().size()
	var dirs: Array = _shots().map(func(k) -> Vector3: return k.velocity.normalized())
	fd.flinched.emit()
	await _frames(20)
	var after_cut: int = _shots().size()
	var cut_ok: bool = not is_instance_valid(sp) and after_cut == spiral_n
	VO.clear_all(tree)
	await _frames(2)
	var rain = VO.start(vol.call("rain_on_you"), fd, null, player, null, at, Vector3.FORWARD, holder)
	await _frames(3)
	var marks: int = get_nodes_in_group("volley_marks").size()
	var drops_early: int = _shots().size()
	await create_timer(1.0, true, false, true).timeout
	var drops: Array = _shots()
	var from_above: bool = drops.size() >= 5 and drops.all(func(k) -> bool: return k.velocity.y < -10.0 and k.global_position.y > at.y + 2.0)
	_check("projectiles: a spiral fires turning bursts and stops when its enemy flinches; rain shows its marks first, then drops fall from above",
		spiral_n == 15 and cut_ok and marks == 5 and drops_early == 0 and from_above, [spiral_n, cut_ok, marks, drops_early, drops.size()])
	VO.clear_all(tree)
	await _frames(2)

	# 8. The gunner dummy: a move fires its ring from its muzzle; the move's flags count its shot's.
	fd.global_position = at + Vector3(0, -0.5, -8)
	await _frames(2)
	fd.force_move(&"ring")
	await create_timer(0.8, true, false, true).timeout
	var ring_shots: Array = _shots()
	var muzzle: Vector3 = fd.get_node("Body/Muzzle").global_position
	var from_muzzle: bool = ring_shots.size() == 16 and ring_shots.all(func(k) -> bool: return k.shooter == fd)
	fd.cancel_move()
	fd.force_move(&"heavy")
	var heavy_flags: int = fd.move_flags()
	fd.cancel_move()
	VO.clear_all(tree)
	await _frames(2)
	# Every pattern file has a shot; every gunner move has its animation with a shoot() in it.
	var data_ok := true
	for pattern in _files_in("res://resources/enemies/volleys", ".tres", 20):
		if load(pattern).shot == null:
			data_ok = false
	var anims = fd.get_node("Moves")
	for m in fd.def.moves:
		var a = anims.get_animation(m.id) if anims.has_animation(m.id) else null
		if a == null or m.volleys.is_empty():
			data_ok = false
	_check("projectiles: the gunner dummy's ring move fires 16 shots of its own; its heavy move counts as unparryable; every pattern has a shot and every move its animation",
		from_muzzle and heavy_flags & HI.UNPARRYABLE != 0 and data_ok, [ring_shots.size(), muzzle, heavy_flags, data_ok])

	# A pattern that fires another with it: a ring of 18 and a leading bolt at once.
	VO.start(vol.call("ring_and_aimed"), null, null, player, null, at, Vector3.FORWARD, holder)
	await _frames(1)
	var both: int = _shots().size()
	VO.clear_all(tree)
	await _frames(2)
	_check("projectiles: a pattern fires the patterns it lists with it", both == 19, both)

	# 10. Fixes from the second look: a dash goes through a shot (it flies on); a parried rock's
	# blast hurts the enemy, not you; a waiting shot parried while it hangs still flies back; shots
	# wear down breakable cover; a muzzle through a wall fires nothing; a move that needs to see
	# you isn't picked while a wall hides you.
	var dash = player.dash
	_put(player, at + Vector3(0, -0.5, 4))
	await _frames(3)
	player.health = player.max_health
	var thru = make.call(shot.call("orb"), at + Vector3(0, 0.4, 8), Vector3(0, 0, -12))
	for i in 90:   # (until it's past you: a perfect dodge freezes the game for a moment, the shot too)
		dash._since = 0.0   # (held in its perfect window while the shot arrives)
		await physics_frame
		if not is_instance_valid(thru) or thru.global_position.z < at.z + 3.0:
			break
	await _hitstop_over()
	var dodge_ok: bool = player.health == player.max_health and is_instance_valid(thru) and thru.global_position.z < at.z + 3.0
	var dodge_seen: Array = [player.health, is_instance_valid(thru), snappedf(thru.global_position.z - at.z, 0.1) if is_instance_valid(thru) else 0.0]
	if is_instance_valid(thru):
		thru.queue_free()
	fd.global_position = at + Vector3(12, -0.5, -12)
	fd.health.health = fd.health.max_health
	player.health = player.max_health
	_put(player, at + Vector3(12, -0.5, -9))   # (close to it: an enemy's blast would reach you)
	await _frames(3)
	var prock = make.call(shot.call("rock"), at + Vector3(12, 0.6, -7.5), Vector3.ZERO)
	prock.def = prock.def.duplicate()
	prock.def.gravity = 0.0
	await _frames(1)
	prock.parry(Vector3(0, 0, -1), 1.0, 1.0, player)
	await _frames(30)
	await _hitstop_over()
	var prock_ok: bool = fd.health.health < fd.health.max_health and player.health == player.max_health
	var hang = make.call(shot.call("stop_go"), at + Vector3(-12, 0.6, 0), Vector3(0, 0, -9))
	await _frames(36)   # (0.6 s: hanging still)
	var hung_still: bool = hang.velocity.length() < 0.01
	hang.parry(Vector3(0, 0, -1), 1.5, 1.0, player)
	await _frames(3)
	var hang_ok: bool = hung_still and hang.velocity.length() > 8.0 and hang.velocity.z < 0.0
	hang.queue_free()
	await _hitstop_over()
	var piece = load("res://scripts/enemies/arena/arena_piece.gd").new()
	var pcol := CollisionShape3D.new()
	var pbox := BoxShape3D.new()
	pbox.size = Vector3(3, 2, 0.5)
	pcol.shape = pbox
	piece.add_child(pcol)
	piece.breakable = true
	piece.max_health = 12.5   # (enemy shots count in your health: on it, divided by 2 like on enemies)
	root.add_child(piece)
	piece.global_position = at + Vector3(-20, 0.5, -3)
	await _frames(2)
	for k in 3:
		make.call(shot.call("orb"), at + Vector3(-20, 0.5, 1.0 + k), Vector3(0, 0, -12))
	await _frames(40)
	var cover_ok: bool = piece.is_broken
	piece.queue_free()
	# (its muzzle sticks out 0.95 m in front; the shot count right as it fires, open, then walled)
	fd.rotation = Vector3.ZERO
	var fired_n := [-1]
	var count_now := func(_v) -> void: fired_n[0] = _shots().filter(func(k) -> bool: return not k.is_queued_for_deletion()).size()
	fd.shot_fired.connect(count_now)
	_put(player, at + Vector3(12, -0.5, -22))   # (in front of it: it faces you, its muzzle toward the wall)
	fd.target = player
	VO.clear_all(tree)
	await _frames(2)
	fd.force_move(&"aimed")
	await create_timer(0.8, true, false, true).timeout
	var open_n: int = fired_n[0]
	fd.cancel_move()
	VO.clear_all(tree)
	var side_wall: StaticBody3D = _test_box(fd.global_position + Vector3(0, 1.75, -0.75), Vector3(4, 1.5, 0.2))   # (between its chest and its muzzle)
	await _frames(3)
	fired_n[0] = -1
	fd.force_move(&"aimed")
	await create_timer(0.8, true, false, true).timeout
	var muzzle_ok: bool = open_n == 1 and fired_n[0] == 0
	fd.cancel_move()
	fd.shot_fired.disconnect(count_now)
	side_wall.global_position = at + Vector3(12, 1, -6.0)   # (now between it and you)
	_put(player, at + Vector3(12, -0.5, -2))
	fd.target = player
	await _frames(3)
	var hidden_bl: Dictionary = fd.blocked_now()
	side_wall.queue_free()
	await _frames(2)
	var open_bl: Dictionary = fd.blocked_now()
	var sight_ok: bool = hidden_bl.has(&"ring") and not hidden_bl.has(&"rain_on_you") and not open_bl.has(&"ring")
	VO.clear_all(tree)
	await _frames(2)
	_check("projectiles: a dash goes through a shot; a parried rock blasts its enemy, not you; a hanging shot parried flies back; shots break cover; a muzzle through a wall fires nothing; sight-only moves wait while a wall hides you",
		dodge_ok and prock_ok and hang_ok and cover_ok and muzzle_ok and sight_ok, [dodge_ok, dodge_seen, prock_ok, hang_ok, cover_ok, open_n, fired_n[0], sight_ok])

	fd.queue_free()
	# 9. Too many at once: the cap holds.
	var was_cap: int = KS.max_alive
	KS.max_alive = 20
	VO.start(vol.call("sphere"), null, null, null, null, at, Vector3.FORWARD, holder)
	await _frames(2)
	var capped: int = _shots().size()
	# (full of theirs: yours still fly, and don't count)
	var mine = KS.fire_yours(load("res://resources/weapons/rifle/grenade_shot.tres"), player, null, at + Vector3.UP * 3.0, Vector3.UP)
	var mine_flies: bool = mine != null and KS.alive == 20
	if mine != null:
		mine.queue_free()
	KS.max_alive = was_cap
	VO.clear_all(tree)
	await _frames(2)
	# Bursts come as often as `every` says: 30 gaps of 0.11 s take 3.3 s (they took 3.5: each gap
	# rounded up to a whole tick).
	var beat = vol.call("fan3").duplicate()
	beat.also = []
	beat.every = 0.11
	beat.repeats = 31
	var pace = VO.start(beat, null, null, null, null, at, Vector3.UP, holder)
	var ticks := 0
	while is_instance_valid(pace) and ticks < 400:
		await physics_frame
		ticks += 1
	_check("projectiles: the enemies' cap leaves yours alone; a volley's bursts come as often as its file says", mine_flies and absf(ticks - 198) <= 2, [mine_flies, ticks])
	VO.clear_all(tree)
	wall_box.queue_free()
	floor_box.queue_free()
	holder.queue_free()
	await _frames(3)
	player.health = player.max_health
	_check("projectiles: no more than the cap fly at once", capped == 20, capped)
	# Its look is its body file (ShotDef.body): the mesh shared from the file, sized by the file's
	# size x its width, pointing along its flight if the file says so; a new body file needs no code.
	var bd = load("res://resources/weapons/bomb_launcher/bomb_launcher_weapon.tres")
	var odd = load("res://scripts/projectiles/shot_body.gd").new()
	odd.mesh = PrismMesh.new()
	odd.size = Vector3(1, 2, 3)
	odd.along_flight = true
	var sd = bd.actions[0].shot.duplicate()
	sd.body = odd
	sd.look = null
	sd.gravity = 0.0
	var ks = KS.fire_yours(sd, player, bd, player.global_position + Vector3(0, 3, 0), Vector3.RIGHT)
	await _frames(2)
	var bodied: bool = ks._ball.mesh == odd.mesh and ks._ball.scale.is_equal_approx(odd.size * sd.radius * 2.0) \
		and absf((-ks._ball.global_basis.z.normalized()).dot(ks.velocity.normalized())) > 0.99
	var bolt_file: bool = shot.call("bolt").body_now().resource_path.ends_with("bolt.tres") and shot.call("orb").body_now().resource_path.ends_with("ball.tres")
	var info := [ks._ball.mesh == odd.mesh, ks._ball.scale, bolt_file]
	ks.queue_free()
	_check("projectiles: a shot looks like its body file (mesh, size x its width, along its flight); the bolt shot uses the bolt file, the orb the ball", bodied and bolt_file, info)


# One hit description for everyone (HitPayload, weapons_plan 14f A + H): enemy swings and
# projectiles are the same shape; a hit's push / lift / pull moves you and kit enemies (less
# the heavier, not at all when too heavy, never by a condition ticking); a shove rides on top of
# the enemy's own movement, stops at a wall without sending it walking back; your projectile
# pushes along its flight.
func _hit_move_checks(player) -> void:
	var HP = load("res://scripts/combat/hit_payload.gd")
	var FI = load("res://scripts/enemies/fighter/fighter.gd")
	var lunge = load("res://resources/enemies/test_dummy/lunge.tres").hits[0]   # (the move's hit)
	var heavy = load("res://resources/enemies/shots/heavy.tres")
	var hd = load("res://scripts/enemies/moves/hit_def.gd").new()
	var sd = load("res://scripts/projectiles/shot_def.gd").new()
	var shape_ok: bool = lunge.get_script().get_base_script() == HP and heavy.get_script().get_base_script() == HP and is_equal_approx(lunge.push, 4.0) and is_equal_approx(heavy.push, 8.0) \
		and is_equal_approx(hd.damage, 10.0) and hd.tags == PackedStringArray(["melee"]) and is_equal_approx(sd.damage, 10.0) and sd.tags == PackedStringArray(["shot"])
	_check("one hit shape: enemy swings (HitDef) and projectiles (ShotDef) are both HitPayloads; old files kept their numbers (knockback is now push)",
		shape_ok, [lunge.get_script().get_base_script() == HP, lunge.push, heavy.push, hd.damage, sd.tags])
	var at := Vector3(600, 0, 600)
	var made: Array = [_test_box(at + Vector3(0, -0.5, 0), Vector3(80, 1, 80))]
	# You: the hit's own push and lift on top of the usual flinch.
	_put(player, at + Vector3(-20, 0.1, 0))
	await _frames(3)
	var pay = HP.new()
	pay.damage = 2.0
	var hp0: float = player.health
	player.velocity = Vector3.ZERO
	player.receive_hit(pay.info(2.0, Vector3(1, 0, 0), "test"))
	var v0: Vector3 = player.velocity
	pay.push = 6.0
	pay.lift = 3.0
	player.velocity = Vector3.ZERO
	player.receive_hit(pay.info(2.0, Vector3(1, 0, 0), "test"))
	var dv: Vector3 = player.velocity - v0
	player.health = hp0
	var you_ok: bool = dv.distance_to(Vector3(6, 3, 0)) < 0.01
	# A kit enemy: shoved, thrown up, pulled; less when heavier; not when too heavy or a condition ticks.
	var f = _spawn_fighter(at)
	await _frames(8)
	var start: Vector3 = f.global_position
	pay.lift = 0.0
	pay.push = 8.0
	var r = f.receive_hit(pay.info(1.0, Vector3(1, 0, 0), "test"))
	var moved_ok: bool = r.moved.distance_to(Vector3(8, 0, 0)) < 0.01 and not r.too_heavy
	await create_timer(1.0).timeout
	var slid: float = f.global_position.x - start.x
	var own_ok: bool = absf(f.velocity.x) < 0.3   # (its own speed untouched: it doesn't keep going or walk back)
	f.global_position = at
	await _frames(4)
	pay.push = 0.0
	pay.pull = 8.0
	f.receive_hit(pay.info(1.0, Vector3(1, 0, 0), "test"))
	await create_timer(1.0).timeout
	var pulled: float = at.x - f.global_position.x
	f.global_position = at
	await _frames(4)
	pay.pull = 0.0
	pay.lift = 9.0
	f.receive_hit(pay.info(1.0, Vector3(1, 0, 0), "test"))
	var top := 0.0
	for i in 40:
		await physics_frame
		top = maxf(top, f.global_position.y - at.y)
	await create_timer(0.6).timeout
	var landed_ok: bool = f.is_on_floor()
	pay.lift = 0.0
	pay.push = 8.0
	f.def.weight = 2.0
	var r2 = f.receive_hit(pay.info(1.0, Vector3(1, 0, 0), "test"))
	f.def.weight = 1.0
	f.push.stop()
	FI.too_heavy = 0.9
	var r3 = f.receive_hit(pay.info(1.0, Vector3(1, 0, 0), "test"))
	FI.too_heavy = 3.0
	var soft = pay.info(1.0, Vector3(1, 0, 0), "burning")
	soft.soft = true
	var r4 = f.receive_hit(soft)
	FI.moved_scale = 0.0
	var r5 = f.receive_hit(pay.info(1.0, Vector3(1, 0, 0), "test"))
	FI.moved_scale = 1.0
	var weight_ok: bool = r2.moved.distance_to(Vector3(4, 0, 0)) < 0.01 and r3.too_heavy and r3.moved == Vector3.ZERO \
		and r4.moved == Vector3.ZERO and r5.moved == Vector3.ZERO and not r5.too_heavy and not f.push.moves_it()
	f.health.health = f.health.max_health
	# A wall: the shove stops there and the enemy doesn't walk back from it.
	made.append(_test_box(at + Vector3(4, 1.5, 0), Vector3(0.6, 3, 10)))
	f.global_position = at
	await _frames(4)
	pay.push = 25.0
	f.receive_hit(pay.info(1.0, Vector3(1, 0, 0), "test"))
	await create_timer(0.8).timeout
	var x1: float = f.global_position.x
	await create_timer(0.5).timeout
	var wall_ok: bool = x1 < at.x + 3.8 and absf(f.global_position.x - x1) < 0.05 and absf(f.velocity.x) < 0.3
	made.pop_back().queue_free()
	# Your projectile: pushes along its flight.
	f.global_position = at
	f.health.health = f.health.max_health
	await _frames(4)
	var shot_def = load("res://resources/enemies/shots/bolt.tres").duplicate()
	shot_def.push = 10.0
	shot_def.damage = 1.0
	var from_pt: Vector3 = at + Vector3(0, 1.0, -6)
	_put(player, at + Vector3(0, 0.1, -8))
	load("res://scripts/projectiles/shot.gd").fire_yours(shot_def, player, load("res://resources/weapons/test_launcher/test_launcher_weapon.tres"), from_pt, (f.global_position + Vector3(0, 1.0, 0) - from_pt).normalized())
	await create_timer(1.2).timeout
	var shot_push: float = f.global_position.z - at.z
	f.queue_free()
	for m in made:
		m.queue_free()
	await _frames(2)
	_check("hits that move: a hit's push and lift move you (on top of the flinch); a kit enemy is shoved, pulled, thrown up and lands, keeps its own speed",
		you_ok and moved_ok and slid > 1.2 and own_ok and pulled > 1.2 and top > 1.0 and landed_ok, [dv, r.moved, slid, f.velocity.x if is_instance_valid(f) else 0.0, pulled, top, landed_ok])
	_check("hits that move: twice the weight half as far; too heavy (Lab enemy_too_heavy) doesn't move and says so; a condition ticking and Lab enemy_moved_by_hits 0 don't move it",
		weight_ok, [r2.moved, r3.too_heavy, r4.moved, r5.moved])
	_check("hits that move: a shove into a wall stops there, and the enemy doesn't walk back from it; your projectile pushes along its flight",
		wall_ok and shot_push > 1.0, [x1, wall_ok, shot_push])


# With the sword nobody looks for the parts your shots hit (PartBox): they stay where they are while the enemy moves. The first shot has them where
# its parts are now, and from then on they go along.
func _kit_resting_checks(player) -> void:
	var at := Vector3(300, 0, 360)
	var floor_box := _test_box(at + Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	var inv: bool = player.invulnerable
	player.invulnerable = true
	_put(player, at + Vector3(0, 1, 20))
	await _hold_weapon(player, Weapons.slot_of(&"sword"))
	PartBox._until = 0
	await _frames(3)
	var rests: bool = not PartBox._go_along
	var f = _spawn_fighter(at, {"hits_on_parts": true})
	f.health.max_health = 4000.0
	f.health.health = 4000.0
	await _frames(20)
	f.global_position += Vector3(8, 0, 0)
	await _frames(5)
	var finds := func(mask: int) -> bool:
		var tip: Vector3 = f.get_node("Body/ArmPivot/ArmGuard").to_global(Vector3(0, 0, -0.7))
		var q := PhysicsRayQueryParameters3D.create(tip + Vector3(3, 0, 0), tip - Vector3(3, 0, 0), mask)
		return not f.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	var body_in_the_way: bool = finds.call(Layers.SOLID)
	var before: bool = finds.call(Layers.PARTS)
	var had: float = f.health.health
	var tip_now: Vector3 = f.get_node("Body/ArmPivot/ArmGuard").to_global(Vector3(0, 0, -0.7))
	_fire_bullet(player, tip_now + Vector3(3, 0, 0), Vector3.LEFT, 20.0)
	var hurt: float = had - f.health.health
	_check("resting parts: with the sword in hand an enemy's parts for your shots don't move along; the first bullet finds the arm where it is now",
		rests and not body_in_the_way and not before and hurt > 0.0, [rests, body_in_the_way, before, hurt])
	f.global_position += Vector3(-5, 0, 3)
	await _frames(3)
	var goes_along: bool = PartBox._go_along and finds.call(Layers.PARTS)
	PartBox._until = Engine.get_physics_frames()
	await _frames(3)
	var rests_again: bool = not PartBox._go_along
	f.global_position += Vector3(0, 0, -6)
	await _frames(3)
	var left_behind: bool = not finds.call(Layers.PARTS)
	await _hold_weapon(player, Weapons.slot_of(&"pistol"))
	await _frames(2)
	_check("resting parts: once somebody shoots they go along, a while after the last shot they rest again, and a gun in your hands is enough to have them along",
		goes_along and rests_again and left_behind and PartBox._go_along and finds.call(Layers.PARTS),
		[goes_along, rests_again, left_behind, PartBox._go_along])
	# The kept lists.
	var anew := []
	for p in f.parts:
		for c in p.get_children():
			if c is CollisionShape3D and c.shape != null and not c.disabled and not p.is_broken:
				anew.append(ShapeMath.capsule_of(c, f.def.part_reach))
	f.body._capsules_at = Vector2i(-1, -1)   # (someone may have asked earlier this tick, before it moved)
	var kept: Array = f.get_hit_capsules()
	var part = f.parts[0]
	var had_shapes: int = part.shapes().size()
	var more := CollisionShape3D.new()
	more.shape = SphereShape3D.new()
	part.add_child(more)
	var one_more: int = part.shapes().size()
	await _frames(2)
	var with_it: int = f.get_hit_capsules().size()
	part.remove_child(more)
	more.free()
	var gone_again: int = part.shapes().size()
	await _frames(2)
	_check("kept lists: where your hits land is what its parts' shapes say, and a shape that comes or goes counts at once",
		anew.size() > 1 and kept == anew and one_more == had_shapes + 1 and with_it == anew.size() + 1 and gone_again == had_shapes,
		[anew.size(), kept.size(), had_shapes, one_more, with_it, gone_again])
	# A string of pieces: each hangs from its point, as long as the bit it covers.
	var rig := FleshRig.new()
	var pieces: Array[Node3D] = [Node3D.new(), Node3D.new(), Node3D.new()]
	var line := PackedVector3Array([Vector3(0, 2, 0), Vector3(0.3, 1.2, 0.1), Vector3(0.2, 0.5, 0.6), Vector3(0.9, 0.1, 0.4)])
	rig.string_along(pieces, line, 0.5, Vector3.RIGHT)
	var hangs := true
	for i in 3:
		var one := Node3D.new()
		rig._hang(one, line[i], line[i + 1], Vector3.RIGHT)
		one.basis = one.basis * Basis.from_scale(Vector3(1.0, line[i].distance_to(line[i + 1]) / 0.5, 1.0))
		hangs = hangs and one.transform.is_equal_approx(pieces[i].transform)
		one.free()
		pieces[i].free()
	rig.string_along([] as Array[Node3D], PackedVector3Array(), 1.0)
	rig.free()
	_check("a string of flesh: every piece hangs from its own point and is as long as the bit it covers", hangs)
	f.queue_free()
	floor_box.queue_free()
	player.invulnerable = inv
	_test_gun(player)
	await _frames(3)
