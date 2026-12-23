extends "res://tests/helpers/suite.gd"
## Conditions and reactions (docs/conditions.md): meters, tiers, what each
## condition does to a kit enemy and to you, reactions between them, clouds, the rules that keep
## them in check, the data, the Lab, the codex and the online look.

const COND := "res://scripts/conditions/conditions.gd"


func sections() -> Array:
	return [
		section("conditions", "Burning, frozen, wet and the others: filling up, what each does, what two do together", func() -> void: await _condition_checks(_p())),
	]


func _condition_checks(player) -> void:
	var CO = load(COND)
	var lab = root.get_node("Lab")
	var book = load(BOOK)
	var c := func(id: String): return book.find(StringName(id))
	var base := Vector3(600, 800, 600)
	var floor_box := _test_box(base + Vector3(0, -0.5, 0), Vector3(80, 1, 80))
	_put(player, base + Vector3(0, 0.1, 30))
	var spawned: Array = []
	var dummy := func(pos: Vector3, tier := 0):
		var f = _spawn_fighter(base + pos, {"tier": tier, "max_health": 5000.0})
		spawned.append(f)
		return f
	await _frames(2)

	# 1. Meters: a tier's size, resistance, build-up, drain.
	var n = dummy.call(Vector3(0, 0, 0), 0)
	var b = dummy.call(Vector3(4, 0, 0), 3)
	var im = dummy.call(Vector3(8, 0, 0), 0)
	im.def.condition_resist = im.def.condition_resist.duplicate()
	im.def.condition_resist[c.call("burning")] = 0.0
	await _frames(3)
	var burning = c.call("burning")
	var m_normal: float = n.conditions.meter_for(burning)
	var m_boss: float = b.conditions.meter_for(burning)
	n.conditions.build(burning, 30.0)
	var not_yet: bool = not n.conditions.has(burning) and n.conditions.filled(burning) > 0.7
	await _frames(30)   # half a second: 15 drains away
	var drained: float = n.conditions.filled(burning)
	n.conditions.build(burning, 30.0)   # 15 + 30 = 45 > 40
	var started: bool = n.conditions.has(burning)
	im.conditions.build(burning, 1000.0)
	var immune: bool = not im.conditions.has(burning)
	b.conditions.build(burning, 200.0)
	var boss_not_yet: bool = not b.conditions.has(burning)
	_check("conditions: a meter's size follows the tier (normal 40, boss 250 for burning); build-up fills it, it drains back, full starts it; immune never starts",
		absf(m_normal - 40.0) < 0.01 and absf(m_boss - 250.0) < 0.01 and not_yet and absf(drained - 15.0 / 40.0) < 0.06 and started and immune and boss_not_yet,
		[m_normal, m_boss, not_yet, drained, started, immune, boss_not_yet])

	# 2. Burning hurts over time (8 a second on a normal enemy, in your health: 4 on it), soft: no flinch.
	var hp0: float = n.health.health
	var flinched := false   # (watched every frame: a flinch is over long before the end)
	for i in 62:
		await physics_frame
		flinched = flinched or n.situation == &"flinch"
	var lost: float = hp0 - n.health.health
	var b_hp0: float = b.health.health
	b.conditions.apply(burning)
	await _frames(62)
	var b_lost: float = b_hp0 - b.health.health
	_check("conditions: burning hurts 8 a second (4 on an enemy: its health counts in your hits' scale) on a normal enemy, half that on a boss (tier strength), and doesn't make it flinch",
		lost > 3.5 and lost < 4.75 and b_lost > 1.5 and b_lost < 2.5 and not flinched, [lost, b_lost, flinched])
	n.conditions.clear()
	b.conditions.clear()
	await _burn_owner_check(player, n, burning)

	# 3. Chilled slows; built again it freezes: it stops, its posture holds, it comes back.
	var chilled = c.call("chilled")
	var frozen = c.call("frozen")
	n.conditions.apply(chilled)
	var slow: float = n.pace()
	n.conditions.build(chilled, 1000.0)
	await _frames(2)
	var froze: bool = n.conditions.has(frozen) and not n.conditions.has(chilled) and n.situation == &"held" and not n.conditions.acting()
	n.posture.push(40.0, PackedStringArray())
	var pv0: float = n.posture.value
	await _frames(60)
	var held_posture: bool = is_equal_approx(n.posture.value, pv0) and pv0 > 0.0
	n.conditions.active[frozen].left = 0.05
	await _frames(6)
	var back: bool = not n.conditions.has(frozen) and n.situation == &"idle" and n.conditions.acting()
	_check("conditions: chilled slows (x0.7), built up again it freezes: held, posture doesn't drain, then it moves again",
		absf(slow - 0.7) < 0.01 and froze and held_posture and back, [slow, froze, pv0, n.posture.value, back, n.situation])

	# 4. Reactions with hits: frozen + a slam shatters (x2.5); marked + precise is a critical.
	var CB = _combat()
	n = dummy.call(Vector3(-4, 0, 0), 0)   # (fresh: no posture pushed yet)
	await _frames(3)
	var at: Vector3 = n.global_position + Vector3.UP
	var plain = CB.strike(n, &"hit", 1.0, at)
	n.conditions.apply(frozen)
	var smash = CB.strike(n, &"slam", 1.0, at)
	var shattered: bool = not n.conditions.has(frozen)
	await _hitstop_over()
	n.posture.end_break()   # (the shatter broke its posture: the next hit compares clean)
	n.posture.value = 0.0
	n.conditions.apply(c.call("marked"))
	CB.now.tags = PackedStringArray(["bullet", "precise"])
	var crit = CB.strike(n, &"hit", 1.0, at)
	CB.now.tags = PackedStringArray()
	_check("reactions: a slam on something frozen shatters it (2.5 times the damage, frozen ends); a precise hit on something marked is a critical (x1.75)",
		absf(smash.damage - plain.damage * 2.5) < 0.1 and shattered and absf(crit.damage - plain.damage * 1.75) < 0.1 and crit.crit and not n.conditions.has(c.call("marked")),
		[plain.damage, smash.damage, shattered, crit.damage, crit.crit])
	n.conditions.clear()
	await _frames(2)

	# 5. Chain shock: shock on something wet jumps to the wet ones in reach, not the dry ones,
	# and stops after 3 jumps.
	var wet = c.call("wet")
	var shocked = c.call("shocked")
	var line: Array = []
	for i in 5:
		line.append(dummy.call(Vector3(-30 + i * 6, 0, -20), 0))
	var dry = dummy.call(Vector3(-30, 0, -15), 0)
	await _frames(3)
	for e in line:
		e.conditions.apply(wet)
	line[0].conditions.apply(shocked)
	var got := line.map(func(e) -> bool: return e.conditions.has(shocked))
	_check("reactions: chain shock jumps along the wet ones (3 jumps at most), never to a dry one next to it",
		got == [true, true, true, true, false] and not dry.conditions.has(shocked), [got, dry.conditions.has(shocked)])

	# 6. Steam: water on fire puts it out in a cloud that blocks an enemy's sight.
	var steam_d = dummy.call(Vector3(20, 0, 0), 0)
	_put(player, base + Vector3(20, 0.1, 12))
	await _frames(3)
	var saw: bool = steam_d.sees(player)
	steam_d.conditions.apply(burning)
	steam_d.conditions.apply(wet)
	await _frames(2)
	var put_out: bool = not steam_d.conditions.has(burning) and steam_d.conditions.has(wet)
	var clouds: Array = get_nodes_in_group("condition_clouds")
	var cloud_ok: bool = clouds.size() == 1 and clouds[0].blocks_sight
	if cloud_ok:   # (move it between them)
		clouds[0].global_position = base + Vector3(20, 0, 6)
	await _frames(2)
	var blind: bool = not steam_d.sees(player)
	load("res://scripts/projectiles/volley.gd").clear_all(tree)
	await _frames(2)
	var sees_again: bool = steam_d.sees(player)
	_check("reactions: wet on burning puts it out in steam; enemies can't see through the steam; the end of a fight clears it",
		saw and put_out and cloud_ok and blind and sees_again, [saw, put_out, clouds.size(), blind, sees_again])

	# 7. Flare: fire on oil hurts, ends the oil, burns those close and leaves the ground burning.
	var oiled = c.call("oiled")
	var fl = dummy.call(Vector3(30, 0, 0), 0)
	var near_d = dummy.call(Vector3(32, 0, 0), 0)
	await _frames(3)
	fl.conditions.apply(oiled)
	var fl_hp: float = fl.health.health
	fl.conditions.apply(burning)
	await _frames(2)
	var flare_hurt: float = fl_hp - fl.health.health
	var ground: Array = get_nodes_in_group("condition_clouds").filter(func(x) -> bool: return x.gives == burning)
	await _hitstop_over()   # (the flare's big hit stops time a moment)
	near_d.conditions.clear()
	await _frames(40)   # (the burning ground builds burning on it)
	_check("reactions: a flare (fire on oil) hurts (45 of your health: 2.25 on an enemy), ends the oil, sets those close burning, and the burning ground it leaves keeps setting them alight",
		flare_hurt >= 2.2 and not fl.conditions.has(oiled) and ground.size() == 1 and near_d.conditions.has(burning), [flare_hurt, fl.conditions.has(oiled), ground.size(), near_d.conditions.has(burning)])
	load("res://scripts/projectiles/volley.gd").clear_all(tree)

	# 8. Flash freeze and thaw.
	var ff = dummy.call(Vector3(-10, 0, 10), 0)
	await _frames(3)
	ff.conditions.apply(wet)
	ff.conditions.apply(chilled)
	var flash: bool = ff.conditions.has(frozen) and not ff.conditions.has(wet) and not ff.conditions.has(chilled)
	ff.conditions.apply(burning)
	var thaw: bool = not ff.conditions.has(frozen) and not ff.conditions.has(burning) and ff.conditions.has(wet)
	_check("reactions: cold on wet freezes at once; fire on ice thaws it (wet, not burning)", flash and thaw, [flash, thaw])
	load("res://scripts/projectiles/volley.gd").clear_all(tree)

	# 9. Control wears off: each freeze makes the next meter bigger; after 3 in a row, a rest.
	var ctl = dummy.call(Vector3(-20, 0, 10), 0)
	await _frames(3)
	var m1: float = ctl.conditions.meter_for(frozen)
	ctl.conditions.apply(frozen)
	var m2: float = ctl.conditions.meter_for(frozen)
	ctl.conditions.remove(frozen)
	ctl.conditions.apply(frozen)
	ctl.conditions.remove(frozen)
	ctl.conditions.apply(frozen)   # the third: the rest starts
	ctl.conditions.remove(frozen)
	ctl.conditions.apply(frozen)
	var resting: bool = not ctl.conditions.has(frozen)
	ctl.conditions.apply(burning)   # (not control: still lands)
	var others: bool = ctl.conditions.has(burning)
	ctl.conditions.clear()
	ctl.conditions.control.rest_until = root.get_node("Fx").now() + 0.2   # (the rest, cut short: over in 0.2 s of game time)
	ctl.conditions.apply(frozen)
	var still_resting: bool = not ctl.conditions.has(frozen)
	await _frames(20)
	ctl.conditions.apply(frozen)
	var lands_again: bool = ctl.conditions.has(frozen)
	_check("conditions: control wears off (each freeze grows the next meter by 75%; after 3 in a row none lands until the rest is over, then it does), other conditions still land",
		absf(m2 - m1 * 1.75) < 0.01 and resting and others and still_resting and lands_again, [m1, m2, resting, others, still_resting, lands_again])
	# Long enough without one and its meter is as it was; frozen again while it's frozen, it isn't frozen for longer.
	var grown: float = ctl.conditions.meter_for(frozen)
	ctl.conditions.control._last -= CO.control_window + 1.0
	var as_it_was: float = ctl.conditions.meter_for(frozen)
	await _frames(30)
	var froze_left: float = ctl.conditions.left(frozen)
	ctl.conditions.apply(frozen)
	_check("conditions: 20 s after the last control condition its meter is as it was; one that's frozen can't be kept frozen by more of it",
		grown > m1 * 1.5 and absf(as_it_was - m1) < 0.01 and froze_left > 0.5 and froze_left < frozen.duration - 0.3 and ctl.conditions.left(frozen) == froze_left, [m1, grown, as_it_was, froze_left, ctl.conditions.left(frozen)])
	# Lasts its full time on a boss, but isn't stronger there for that.
	var long_one = burning.duplicate()
	long_one.full_time_on_all = true
	b.conditions.clear()
	b.conditions.apply(burning)
	var short_time: float = b.conditions.left(burning)
	b.conditions.apply(long_one)
	var strong: float = b.conditions.active[long_one].strength if b.conditions.has(long_one) else -1.0
	_check("conditions: Full Time On All makes it last its whole time on a boss, no stronger", is_equal_approx(b.conditions.left(long_one), burning.duration) and short_time < burning.duration * 0.6 and is_equal_approx(strong, b.conditions.strength()) and strong < 0.6,
		[b.conditions.left(long_one), short_time, strong])
	b.conditions.clear()
	# Five wet ones in a heap: the shock jumps between them all, and its damage reaches each of them once.
	var heap: Array = []
	for i in 5:
		heap.append(dummy.call(Vector3(30 + (i % 3) * 1.5, 0, -30 + (i / 3) * 1.5), 0))
	await _frames(3)
	for e in heap:
		e.conditions.apply(wet)
	var went_off := [0]
	for e in heap:
		e.conditions.reacted.connect(func(_r) -> void: went_off[0] += 1)
	var had: Array = heap.map(func(e) -> float: return e.health.health)
	heap[0].conditions.apply(shocked)
	var cost: Array = range(5).map(func(i: int) -> float: return snappedf(had[i] - heap[i].health.health, 0.01))
	_check("reactions: in a crowd of wet ones a chain shock hurts each once from the jump (and once from its own shock), the one it began on only from its own",
		went_off[0] == 5 and cost[0] > 0.0 and cost.slice(1).all(func(d: float) -> bool: return is_equal_approx(d, cost[0] * 2.0)), [went_off, cost])
	for e in heap:
		e.conditions.clear()
	# In the Lab a reaction has only what can do something in it, and says what ends by its name.
	var in_it := func(title: String, prop: String) -> bool: return not lab.setting_info("Reaction: " + title, prop).is_empty()
	_check("reactions in the Lab: a hit's multiplier only on one a hit sets off, a second condition to end only on one that has a second",
		in_it.call("Shatter", "hit_mult") and not in_it.call("Shatter", "removes_meets") and not in_it.call("Chain shock", "hit_mult") and in_it.call("Chain shock", "removes_meets") and lab.knob_doc("Reaction: Chain shock", "removes_has").contains("Wet ends"),
		lab.knob_doc("Reaction: Chain shock", "removes_has"))
	ctl.conditions.clear()

	# 10. Launched: thrown up, held, back when it lands. Shocked cuts a wind-up.
	var ln = dummy.call(Vector3(-30, 0, 30), 0)
	await _frames(10)
	ln.conditions.apply(c.call("launched"))
	await _frames(2)
	var up: bool = ln.velocity.y > 3.0 and ln.situation == &"held"
	for i in 120:
		await physics_frame
		if not ln.conditions.has(c.call("launched")):
			break
	await _frames(2)   # (it stands up the tick after)
	var landed: bool = not ln.conditions.has(c.call("launched")) and ln.situation == &"idle"
	var sh = dummy.call(Vector3(-36, 0, 30), 0)
	await _frames(3)
	sh.brain_on = true
	sh.target = player
	sh.force_move(sh.def.moves[0].id)
	await _frames(2)
	var winding: bool = sh.move != null and sh.stage == 1
	sh.conditions.apply(shocked)
	var cut: bool = sh.move == null and sh.situation == &"flinch"
	sh.brain_on = false
	_check("conditions: launched throws it up and holds it until it lands; shocked cuts a wind-up (a flinch)",
		up and landed and winding and cut, [up, landed, ln.situation, winding, cut, sh.situation])

	# 11. On you: burning hurts softly (0.6 strength: ~4.8 a second, no shove), frozen stops you
	# moving and shooting, a heal is blocked by blocks_heal, a respawn clears everything.
	_put(player, base + Vector3(0, 0.1, 30))
	player.health = player.max_health
	await _frames(5)
	player.conditions.apply(burning)
	var vy0: float = player.velocity.y
	await _frames(62)
	var p_lost: float = player.max_health - player.health
	var no_shove: bool = absf(player.velocity.y - vy0) < 0.5 and player.is_on_floor()
	player.conditions.clear()   # (burning + frozen would thaw it)
	player.conditions.apply(frozen)
	var stuck: bool = player.conditions.speed_mult() == 0.0 and not player.can_fire()
	player.conditions.clear()
	var heal_block = burning.duplicate()
	heal_block.id = &"test_no_heal"
	heal_block.blocks_heal = true
	heal_block.damage_per_s = 0.0
	player.health = 50.0
	player.conditions.apply(heal_block)
	var got_heal: float = player.healing.give(20.0, "flask")
	player.conditions.apply(burning)
	player.respawn(player.global_transform)
	var cleared: bool = player.conditions.active.is_empty()
	_check("conditions on you: burning ~4.8 a second, no shove; frozen: you can't move or shoot; blocks_heal stops a heal; a respawn clears them",
		p_lost > 4.0 and p_lost < 6.0 and no_shove and stuck and got_heal == 0.0 and cleared, [p_lost, no_shove, stuck, got_heal, cleared])

	# 12. What builds them: an enemy's shot (fire bolt: 70, two start it), a fire hazard, the
	# water and lava files, the Lab's test on your hits.
	var KS = load("res://scripts/projectiles/shot.gd")
	var fd = dummy.call(Vector3(0, 0, 20), 3)
	_put(player, base + Vector3(0, 0.1, 30))
	player.health = player.max_health
	await _frames(3)
	var bolt = load("res://resources/enemies/shots/fire_bolt.tres")
	for i in 2:
		var k = KS.new()
		k.def = bolt
		k.shooter = fd
		k.spawn_at = base + Vector3(0, 0.9, 26)
		k.velocity = Vector3(0, 0, 16)
		root.add_child(k)
		await _frames(25)
	var shot_burn: bool = player.conditions.has(burning)
	player.conditions.clear()
	var fire = load("res://scenes/level_kit/hazards/fire.tscn").instantiate()
	var gives_ok: bool = fire.gives == burning   # (its file gives burning)
	fire.by = n   # (its shooter's: what burns you counts as theirs)
	fire.gives_amount = 150.0   # (one touch is enough here: a hurt shoves you off its middle)
	root.add_child(fire)
	fire.global_position = player.global_position
	await _frames(30)
	var hazard_burn: bool = player.conditions.has(burning) and player.conditions.started_by(burning) == n
	fire.queue_free()
	player.conditions.clear()
	player.health = player.max_health
	var water = load("res://resources/liquids/water.tres")
	var lava = load("res://resources/liquids/lava.tres")
	lab.set_value("Conditions", "test_condition", 1)
	var th = CB.hit_info(&"hit", 5.0, Vector3.ZERO)
	var test_ok: bool = th.build.has(burning) and th.by == player
	lab.set_value("Conditions", "test_condition", null)
	var off_ok: bool = CB.hit_info(&"hit", 5.0, Vector3.ZERO).build.is_empty()
	# (an old enemy hit with a build-up: nothing happens, no error)
	var old = load("res://scenes/level_kit/gameplay/target.tscn").instantiate()
	root.add_child(old)
	old.global_position = base + Vector3(10, 0, 30)
	await _frames(2)
	lab.set_value("Conditions", "test_condition", 1)
	CB.strike(old, &"hit", 5.0, old.global_position)
	lab.set_value("Conditions", "test_condition", null)
	# (the test's list is the book, in its order)
	var listed := ""
	for p in lab.condition_tuning.get_property_list():
		if p["name"] == "test_condition":
			listed = p["hint_string"]
	var in_book: Array = ["None"] + book.conditions.map(func(d) -> String: return String(d.id).capitalize())
	_check("conditions: the Lab's test lists every condition of the book, in its order", listed == ",".join(in_book) and in_book.size() > 10, listed)
	old.queue_free()
	_check("conditions come from: an enemy's fire bolt (two start burning), a fire hazard, water (wet) and lava (burning) files, the Lab's test on your hits (off: nothing)",
		shot_burn and hazard_burn and gives_ok and water.gives == wet and lava.gives == burning and test_ok and off_ok, [shot_burn, hazard_burn, test_ok, off_ok])

	# 13. Death clears; the data holds together; the Lab, the codex and the online look read it.
	n.conditions.apply(burning)
	n.health.take_damage(99999.0, n.global_position, false)
	await _frames(2)
	var dead_clear: bool = n.conditions.active.is_empty()
	var ids := {}
	var slots := {}
	var data_ok := true
	var bad: Array = []
	var sfx_bank: Dictionary = root.get_node("Sfx").bank   # (every sound by name: resources/sounds/bank.tres)
	for d in book.conditions:
		if d == null or d.id == &"" or ids.has(d.id) or d.title == "" or d.about == "" \
				or (d.start_sound != "" and not sfx_bank.has(d.start_sound)) or (d.net_slot >= 0 and slots.has(d.net_slot)):
			data_ok = false
			bad.append(d.id if d != null else "null")
		ids[d.id] = true
		if d.net_slot >= 0:
			slots[d.net_slot] = true
	for r in book.reactions:
		if r == null or r.id == &"" or ids.has(r.id) or r.about == "" or not book.conditions.has(r.has) \
				or (r.meets != null and not book.conditions.has(r.meets)) or (r.meets == null and r.hit_tags.is_empty()) \
				or (r.sound != "" and not sfx_bank.has(r.sound)):
			data_ok = false
			bad.append(r.id if r != null else "null")
		ids[r.id] = true
	var CD = load("res://scripts/ui/codex_data.gd")
	var page: String = CD.conditions_text()
	var codex_ok: bool = book.conditions.all(func(d) -> bool: return page.contains(d.label())) and book.reactions.all(func(r) -> bool: return page.contains(r.label()))
	var lab_ok: bool = lab.has_section("Conditions") and lab.has_section("Condition: Burning") and lab.has_section("Reaction: Shatter")
	lab.set_value("Conditions", "on_you", 1.0)
	var knob_ok: bool = is_equal_approx(CO.on_you, 1.0)
	lab.set_value("Conditions", "on_you", null)
	knob_ok = knob_ok and is_equal_approx(CO.on_you, 0.6)
	player.conditions.apply(burning)
	player.conditions.apply(wet)   # (steam: burning ends)
	player.conditions.apply(burning)
	var bits: int = player.conditions.net_bits()
	var LK = load("res://scripts/conditions/condition_look.gd")
	var look = LK.new()
	root.add_child(look)
	look.show_bits(bits)
	var look_ok: bool = look._bits.size() == 2 and look._badges.filter(func(x) -> bool: return x.visible).size() == 2
	look.queue_free()
	# Looks are scenes: what drifts off a body is its condition's drift scene (tinted, sized to the
	# body; a new scene needs no code), and a cloud shows its scene's own Look child.
	var odd = burning.duplicate()
	var sparkle := CPUParticles3D.new()
	sparkle.name = "Sparkle"
	sparkle.amount = 3
	var ps := PackedScene.new()
	ps.pack(sparkle)
	sparkle.free()
	odd.drift = ps
	var look2 = LK.new()
	look2.radius = 0.7
	root.add_child(look2)
	var one := Array([odd], TYPE_OBJECT, &"Resource", load("res://scripts/conditions/condition_def.gd"))
	look2.show_list(one)
	var drifted = look2._bits.get(odd)
	var drift_ok: bool = drifted != null and drifted.name == "Sparkle" and drifted.amount == 3 and drifted.color == odd.color \
		and is_equal_approx(drifted.emission_box_extents.x, 0.7) and drifted.emitting
	look2.queue_free()
	var steam = load("res://scenes/conditions/steam_cloud.tscn").instantiate()
	root.add_child(steam)
	var cloud_look: bool = steam._parts != null and steam._parts == steam.get_node("Look")
	steam.queue_free()
	_check("conditions: what drifts off a body is its drift scene (any scene, tinted, sized to the body); a cloud's look is its scene's Look child",
		drift_ok and cloud_look, [drifted.name if drifted != null else null, drift_ok, cloud_look])
	player.conditions.clear()
	load("res://scripts/projectiles/volley.gd").clear_all(tree)
	_check("conditions: death clears them; the book's ids, slots, sounds and scenes hold together; codex page, Lab tabs and knobs; friends see yours online (bits -> the same look)",
		dead_clear and data_ok and codex_ok and lab_ok and knob_ok and bits != 0 and look_ok, [dead_clear, bad, codex_ok, lab_ok, knob_ok, bits, look_ok])

	for f in spawned:
		if is_instance_valid(f):
			f.queue_free()
	floor_box.queue_free()
	player.health = player.max_health
	await _frames(3)


## Burning counts as whoever started the one that burns now: yours, and once yours is over, not yours any more (a lava's
## burn on it afterwards gives you no style points).
func _burn_owner_check(player, f, burning) -> void:
	var owners: Array = []
	var seen := func(hit, _r) -> void:
		if hit.kind == &"condition":
			owners.append(hit.by)
	f.hit_taken.connect(seen)
	f.conditions.apply(burning, player)
	await _frames(40)
	var yours: bool = owners.size() > 0 and owners.all(func(o) -> bool: return o == player)
	f.conditions.clear()
	owners.clear()
	f.conditions.apply(burning)   # (nobody's: lava)
	await _frames(40)
	var nobodys: bool = owners.size() > 0 and owners.all(func(o) -> bool: return o == null)
	f.hit_taken.disconnect(seen)
	f.conditions.clear()
	_check("conditions: burning counts as whoever started the one that burns now (yours, then a lava's: nobody's)", yours and nobodys, [yours, nobodys, owners])
