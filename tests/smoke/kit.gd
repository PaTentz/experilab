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
