extends "res://tests/helpers/suite.gd"
## Weapon framework (docs/weapons.md): who works each weapon (handlers),
## the questions every weapon answers, the buttons handed to what you hold, effect files on
## hits, your own projectiles (heads, your state when fired, walls, splits, what they leave,
## enemies seeing them coming, credit), the Lab's test launcher, and the signals recordings use.

const WDEF := "res://scripts/weapons/weapon_def.gd"
const WEFFECT := "res://scripts/weapons/weapon_effect.gd"
const KSHOT := "res://scripts/projectiles/shot.gd"
const TEST_DEF := "res://resources/weapons/test_launcher/test_launcher_weapon.tres"


func sections() -> Array:
	return [
		section("framework", "What every weapon answers, the buttons it gets, your own projectiles", func() -> void: await _framework_checks(_p())),
		section("jobs", "What each gun is for: Rattled and the others", func() -> void: await _jobs_checks(_p())),
		section("carrying", "What you carry, switching, the weapon you had before", func() -> void: await _carrying_checks(_p())),
		section("holder", "The hands: every weapon's own magazine, numbers, events and actions; the range; the bow, the bombs, the swung weapons", func() -> void:
			var p = _p()
			await _holder_checks(p)
			await _own_numbers_checks(p)
			await _weapon_event_checks(p)
			await _aim_answer_checks(p)
			await _action_checks(p)
			await _range_checks(p)
			await _launcher_checks(p)
			await _swung_checks(p)
			await _step8_checks(p)),
		section("ammo", "Spare magazines, pickups, one pool for every gun", func() -> void: await _ammo_checks(_p())),
		section("endless", "Endless Ammo: nothing runs out and nothing counts bullets", func() -> void: await _endless(_p(), _hud())),
		section("riflelook", "The AR's moving parts and its heat", func() -> void: await _rifle_look(_p())),
		section("heat", "The AR overheats at the 50th bullet, and Burn Out", func() -> void: await _heat_checks(_p())),
		section("charged", "The hand cannon's charged beam", func() -> void: await _charged_checks(_p())),
		section("pullback", "Run Pullback: how far running pulls the gun back", func() -> void: _pullback_checks()),
	]


## Something that takes hits but isn't on the fight kit (a crate, an old target): what it got.
class Taker extends StaticBody3D:
	var got := -1.0
	var credit := ""
	var info = null   ## the HitInfo, when it came in the shared language
	func take_hit(amount: float, _at: Vector3):
		got = amount
		credit = load("res://scripts/net/net_score.gd").weapon_name()
		return load("res://scripts/combat/hit_result.gd").new()


class KitTaker extends Taker:
	func receive_hit(h):
		info = h
		got = h.amount
		var r = load("res://scripts/combat/hit_result.gd").new()
		r.damage = h.amount
		r.crit = h.crit
		return r


func _framework_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var WD = load(WDEF)
	var PS = load(PSTATE)
	var CB = _combat()
	var gun = player.gun
	var sw = player.sword
	var lau = player.test_launcher
	var rifle: int = W.slot_of(&"rifle")
	var sword: int = W.slot_of(&"sword")
	var base := Vector3(-600, 800, -600)
	var floor_box := _test_box(base + Vector3(0, -0.5, 0), Vector3(120, 1, 120))
	var made: Array = [floor_box]
	_put(player, base + Vector3(0, 0.1, -10))
	player.health = player.max_health
	player.conditions.clear()
	await _hold_weapon(player, rifle)

	# 1. Handlers: the gun, the sword and the swinger (the hammer, the whip) work their weapons; what's in your hands has one; the
	# test launcher works nothing you carry.
	var h_ok: bool = player.handlers.size() == 3 and player.handlers[0] == gun and player.handlers[1] == sw and player.handlers[2] == player.swinger \
		and player.handler_of(W.def(rifle)) == gun and player.handler_of(W.def(sword)) == sw and player.handler_of(W.def(W.slot_of(&"hammer"))) == player.swinger \
		and player.held_handler() == gun and gun.in_hand() and not sw.in_hand() and lau != null and not player.handlers.has(lau)
	var every := true
	for i in W.count():
		every = every and player.handler_of(W.def(i)) != null and not lau.works(W.def(i))
	await _hold_weapon(player, sword)
	var swapped_ok: bool = player.held_handler() == sw and sw.in_hand() and not gun.in_hand()
	_check("weapons: the Gun, the Sword and the Swinger are the handlers; every weapon has one; what's in your hands follows the swap; the test launcher works none",
		h_ok and every and swapped_ok, [h_ok, every, swapped_ok])

	# 2. Every weapon answers the questions (no "is it the blade?" left): guns ranged, aim, their
	# own crosshair and aim help from their stats; the sword close, guard, blade arcs, no aim help.
	var hud = get_first_node_in_group("hud")
	var q_bad := []
	for i in W.count():
		var d = W.def(i)
		var s = gun.stats_of(i)
		if d.kind == WD.Kind.GUN:
			if d.is_melee() or d.word_on(1) == "" or (d.word_on(1) == "aim") != (d.action(&"aim") != null) or d.action(&"fire") == null or d.crosshair_style(s) != s.crosshair or d.assist_power(s) != s.aim_assist or d.codex_own_page:
				q_bad.append(d.id)
		elif d.kind == WD.Kind.SWUNG:   # (the hammer, the whip: melee, a word on each button, their own crosshair, no aim help)
			if not d.is_melee() or d.word_on(0) == "" or d.word_on(1) == "" or d.word_on(1) == "aim" or d.crosshair_style(null) != d.crosshair or d.crosshair < 0 \
					or d.assist_power(null) != 0.0 or d.melee == null or d.reach <= 0.0:
				q_bad.append(d.id)
		elif not d.is_melee() or d.word_on(1) != "guard" or d.crosshair_style(s) != 3 or d.assist_power(s) != 0.0 or not d.codex_own_page \
				or d.word_on(0) != "slash" or d.carry_now().aims:
			q_bad.append(d.id)
	var hud_sword: int = hud.crosshair.style() if hud != null else -9
	var hud_word: String = hud.key_hints._alt_word(W.def(sword)) if hud != null else ""
	await _hold_weapon(player, rifle)
	var hud_rifle: int = hud.crosshair.style() if hud != null else -9
	var q_ok: bool = q_bad.is_empty() and hud_sword == (3 if hud.crosshair.weapon_crosshairs else -1) \
		and hud_rifle == (gun.stats.crosshair if hud.crosshair.weapon_crosshairs else -1) and hud_word == "guard"
	_check("weapons: every weapon says how it's fought, what right mouse does, its crosshair and aim help (guns: from their stats); the HUD asks it",
		q_ok, [q_bad, hud_sword, hud_rifle, hud_word])

	# 3. Buttons go to whoever works what you hold. Fire held: the gun's ask says yes, the
	# sword's no (and the other way round with the sword out). The gun stands down with the sword
	# out: its trigger held does nothing, the rifle keeps its magazine. Right mouse: the test
	# launcher takes it while it's on (the gun doesn't aim), then the gun aims again. (Headless
	# runs can't capture the mouse, so real clicks never fire here: the trigger is held in code.)
	var used: Array = []
	var on_used := func(wd, _a) -> void: used.append(wd.id)
	player.arsenal.used.connect(on_used)
	await _hitstop_over()
	Input.action_press("fire")
	await _frames(2)
	var mine_gun: bool = player.buttons.held(gun, &"fire") and not player.buttons.held(sw, &"slash") and not player.buttons.held(lau, &"fire")
	Input.action_release("fire")
	gun.ammo = gun.stats.magazine_size
	gun.reloading = false
	var ammo0: int = gun.ammo
	gun.trigger_held = true
	await _frames(3)
	gun.trigger_held = false
	var rifle_fired: bool = gun.ammo < ammo0 and used.has(&"rifle") and not used.has(&"sword")
	await _hold_weapon(player, sword)
	var mag: int = gun.player.arsenal.instance(rifle).ammo
	used.clear()
	Input.action_press("fire")
	await _frames(2)
	var mine_sword: bool = player.buttons.held(sw, &"slash") and not player.buttons.held(gun, &"fire")
	Input.action_release("fire")
	gun.trigger_held = true
	await _frames(10)
	gun.trigger_held = false
	var stood_down: bool = gun.player.arsenal.instance(rifle).ammo == mag and not used.has(&"rifle")
	sw.slash()
	await _frames(2)
	var slashed: bool = used == [&"sword"]
	await _hold_weapon(player, rifle)
	root.get_node("Lab").set_value("Loadout", "aim_needs_scope", false)   # (the rifle aims, to see who gets right mouse)
	root.get_node("Lab").set_value("Assault rifle", "right_mouse", 2)
	lau.on = true
	Input.action_press("aim")
	await _frames(20)
	var launcher_took: bool = gun.aim_amount < 0.01 and player.buttons.held(lau, &"fire") and not player.buttons.held(gun, &"aim") \
		and (hud == null or hud.key_hints._alt_word(gun.def()) == "test launcher")
	lau.on = false
	await _frames(20)
	var aims_again: bool = gun.aim_amount > 0.5 and player.buttons.held(gun, &"aim")
	Input.action_release("aim")
	root.get_node("Lab").set_value("Loadout", "aim_needs_scope", null)
	root.get_node("Lab").set_value("Assault rifle", "right_mouse", null)
	await _frames(15)
	player.arsenal.used.disconnect(on_used)
	_check("weapons: the buttons go to what you hold (the gun's or the sword's, never both); with the sword out the gun stands down (its magazine stays); the launcher takes right mouse while on",
		mine_gun and rifle_fired and mine_sword and stood_down and slashed and launcher_took and aims_again,
		[mine_gun, rifle_fired, mine_sword, stood_down, slashed, launcher_took, aims_again])

	# 4. Effect files: "x2 damage, counts as fire, builds burning, a critical - while in the air"
	# applies by what you were doing when the hit left you; an effect for cuts leaves shots alone.
	# Every target gets the damage (an old one too); kit enemies get the rest.
	var burning = load(BOOK).find(&"burning")
	var e = load(WEFFECT).new()
	e.title = "air shot"
	e.when = load(SCHECK).new()
	e.when.all_of = PS.AIR
	e.damage_mult = 2.0
	e.add_tags = PackedStringArray(["fire"])
	e.builds[burning] = 30.0
	e.crit = true
	var cuts = load(WEFFECT).new()
	cuts.on.append(load("res://resources/hit_kinds/punch.tres"))   # (cuts and punches)
	cuts.damage_mult = 5.0
	var d = WD.new()
	d.id = &"effect_test"
	d.title = "effect test"
	d.hit_tags = PackedStringArray(["bullet"])
	d.effects.append(e)
	d.effects.append(cuts)
	var kt = KitTaker.new()
	var old_t = Taker.new()
	for t in [kt, old_t]:
		var col := CollisionShape3D.new()
		col.shape = BoxShape3D.new()
		t.add_child(col)
		root.add_child(t)
		made.append(t)
	CB.arm(d)
	CB.now.moves = PS.AIR
	CB.strike(kt, &"hit", 10.0, base)
	var air_info = kt.info
	CB.strike(old_t, &"hit", 10.0, base)
	var old_air: float = old_t.got
	CB.now.moves = PS.GROUND
	CB.strike(kt, &"hit", 10.0, base)
	var ground_info = kt.info
	CB.strike(kt, &"punch", 10.0, base)
	var punch_got: float = kt.got
	CB.now.moves = -1
	CB.disarm()
	var e_ok: bool = air_info != null and is_equal_approx(air_info.amount, 20.0) and air_info.has("fire") and air_info.has("bullet") \
		and float(air_info.build.get(burning, 0.0)) == 30.0 and air_info.crit and is_equal_approx(old_air, 20.0) \
		and ground_info != null and is_equal_approx(ground_info.amount, 10.0) and not ground_info.has("fire") and not ground_info.crit \
		and is_equal_approx(punch_got, 50.0) and CB.now.weapon == null and CB.now.tags.is_empty() and CB.now.builds.is_empty()
	var words: String = e.describe()
	var w_ok: bool = words.contains("x2 damage") and words.contains("builds burning 30") and words.contains("while in the air") \
		and cuts.describe().contains("cuts and punches")
	_check("weapons: an effect file changes its weapon's hits when its 'when' holds (by what you did as it left you): damage on every target, tags, conditions and a critical on kit enemies; one for cuts leaves shots alone; it says itself in plain words",
		e_ok and w_ok, [e_ok, words, cuts.describe(), punch_got, old_air])

	# 5. Your projectiles (the test launcher: a bolt, 8 damage, head bonus x1.5): a head hit is a
	# critical (the same ray as a gun's), the body isn't; it flies through you; a wall stops it;
	# the hitmarker, the launcher's credit and your "hit" moment are yours.
	var dm = _spawn_fighter(base, {"max_health": 5000.0})
	made.append(dm)
	await _frames(3)
	var marks: Array = []
	var on_hit := func(r) -> void: marks.append(r)
	player.hit_confirmed.connect(on_hit)
	var landed: Array = []
	var on_landed := func(wd, _a, r) -> void: landed.append([wd.id, r.damage])
	player.arsenal.landed.connect(on_landed)
	var tdef = load(TEST_DEF)
	lau.shot = 0   # bolt
	lau.speed_mult = 2.0
	lau.damage_mult = 1.0
	lau.head_mult = 1.5
	var head: Vector3 = dm.get_node("Body/Head").global_position
	_aim_at(player, head)
	await _frames(2)
	var tel = _tel()
	var t_landed0: float = _stat("landed_test_launcher")
	var t_dmg0: float = _stat("dmg_test_launcher")
	var t_used0: float = _stat("used_test_launcher")
	var hp0: float = dm.health.health
	var k = lau.fire()
	var yours_ok: bool = k != null and k.yours and k.on_your_side() and k.by_player == player and k.weapon == tdef
	for i in 40:
		if not marks.is_empty():
			break
		await physics_frame
	var head_r = marks[0] if not marks.is_empty() else null
	var head_ok: bool = head_r != null and head_r.crit and absf(head_r.damage - 6.0) < 0.001 and absf(hp0 - dm.health.health - 6.0) < 0.01 \
		and landed.size() == 1 and landed[0][0] == &"test_launcher" and player.state.since(&"hit") < 0.5
	marks.clear()
	_aim_at(player, base + Vector3(0, 1.0, 0))
	await _frames(2)
	lau.fire()
	for i in 40:
		if not marks.is_empty():
			break
		await physics_frame
	var body_ok: bool = not marks.is_empty() and not marks[0].crit and absf(marks[0].damage - 4.0) < 0.001
	# Recordings count it under the weapon that fired it (the launcher counts its own uses too).
	var rec_ok: bool = tel._player == player and _stat("landed_test_launcher") == t_landed0 + 2.0 \
		and absf(_stat("dmg_test_launcher") - t_dmg0 - 10.0) < 0.02 and _stat("used_test_launcher") == t_used0 + 2.0
	# From behind you, straight through you: you're not hurt, the dummy is.
	marks.clear()
	var hp_me: float = player.health
	var behind: Vector3 = player.global_position + Vector3(0, 1.0, -2.0)
	load(KSHOT).fire_yours(load(lau.SHOTS[0]), player, tdef, behind, (base + Vector3(0, 1.0, 0) - behind).normalized(), lau, null, 1.0, _combat().on_enemy(1.0))   # (an enemy's file: its damage counts in your health)
	for i in 40:
		if not marks.is_empty():
			break
		await physics_frame
	var through_ok: bool = not marks.is_empty() and player.health == hp_me
	# A wall between: nothing hit.
	var wall := _test_box(base + Vector3(0, 1.5, -5), Vector3(6, 3, 0.4))
	made.append(wall)
	await _frames(2)
	marks.clear()
	lau.fire()
	await _frames(30)
	var wall_ok: bool = marks.is_empty()
	wall.queue_free()
	made.erase(wall)
	await _frames(2)
	_check("your projectiles: yours and on your side; a head hit is a critical (x1.5, the gun's ray), the body isn't; through you unharmed; a wall stops it; the hitmarker, the launcher's credit and your 'hit' moment are yours; recordings count it under the launcher",
		yours_ok and head_ok and body_ok and through_ok and wall_ok and rec_ok, [yours_ok, head_ok, body_ok, through_ok, wall_ok, rec_ok, head_r.damage if head_r != null else -1.0, landed])

	# 6. What you were doing when you fired counts, not when it lands: an effect "x3 in the air" on
	# the launcher's file; fired from the air, you're back on the ground when it lands.
	var air3 = load(WEFFECT).new()
	air3.when = load(SCHECK).new()
	air3.when.all_of = PS.AIR
	air3.damage_mult = 3.0
	tdef.effects.append(air3)
	_put(player, base + Vector3(0, 6.0, -10))
	await _frames(3)
	var was_air: bool = player.state.is_on(PS.AIR)
	_aim_at(player, base + Vector3(0, 1.0, 0))
	await _frames(1)
	marks.clear()
	lau.fire()
	_put(player, base + Vector3(0, 0.1, -10))
	for i in 40:
		if not marks.is_empty():
			break
		await physics_frame
	var ground_at_hit: bool = player.state.is_on(PS.GROUND)
	var air_dmg: float = marks[0].damage if not marks.is_empty() else -1.0
	await _frames(3)
	_aim_at(player, base + Vector3(0, 1.0, 0))
	await _frames(2)
	marks.clear()
	lau.fire()
	for i in 40:
		if not marks.is_empty():
			break
		await physics_frame
	var ground_dmg: float = marks[0].damage if not marks.is_empty() else -1.0
	tdef.effects.clear()
	_check("your projectiles: what you were doing when you fired it counts (an 'x3 in the air' effect: fired in the air, landing after you're down = x3; fired on the ground = x1)",
		was_air and ground_at_hit and absf(air_dmg - 12.0) < 0.001 and absf(ground_dmg - 4.0) < 0.001, [was_air, ground_at_hit, air_dmg, ground_dmg])

	# 6b. The rest of you counts from then too: an effect "x3 while wet" on the launcher. Fired wet
	# and dried before it lands = x3; fired dry and soaked before it lands = x1.
	var wet = load(BOOK).find(&"wet")
	var wet3 = load(WEFFECT).new()
	wet3.when = load(SCHECK).new()
	wet3.when.has_condition = wet
	wet3.damage_mult = 3.0
	tdef.effects.append(wet3)
	var wet_shot := func(wet_at_fire: bool) -> float:
		player.conditions.clear()
		if wet_at_fire:
			player.conditions.apply(wet)
		_aim_at(player, base + Vector3(0, 1.0, 0))
		await _frames(2)
		marks.clear()
		lau.fire()
		await _frames(1)
		if wet_at_fire:
			player.conditions.clear()
		else:
			player.conditions.apply(wet)
		for i in 40:
			if not marks.is_empty():
				break
			await physics_frame
		return marks[0].damage if not marks.is_empty() else -1.0
	await _frames(25)
	var wet_then: float = await wet_shot.call(true)
	var dry_then: float = await wet_shot.call(false)
	player.conditions.clear()
	tdef.effects.clear()
	_check("your projectiles: all of you when you fired it counts, conditions too (an 'x3 while wet' effect: fired wet, dry when it lands = x3; fired dry, wet when it lands = x1)",
		absf(wet_then - 12.0) < 0.001 and absf(dry_then - 4.0) < 0.001, [wet_then, dry_then])


	# 7. Enemies see it coming (the threat reader's SHOT) before it lands.
	var reader = player.threat
	var saw := false
	_aim_at(player, base + Vector3(0, 1.0, 0))
	await _frames(25)   # (the last flashes fade)
	marks.clear()
	lau.speed_mult = 0.5
	lau.fire()
	for i in 60:
		await physics_frame
		if reader.read(dm) & 8 and marks.is_empty():
			saw = true
		if not marks.is_empty():
			break
	lau.speed_mult = 2.0
	_check("your projectiles: an enemy it's flying at sees it coming (the threat reader's SHOT) before it lands", saw and not marks.is_empty(), [saw, marks.size()])

	# 8. Its split is yours too; what it leaves never hurts you; credit names the weapon that fired it.
	lau.shot = 2   # the bursting orb: splits in the air
	_aim_at(player, base + Vector3(0, 30.0, -40))
	await _frames(2)
	lau.fire()
	var split_ok := false
	for i in 120:
		await physics_frame
		var kids: Array = get_nodes_in_group("shots").filter(func(n) -> bool: return n.depth >= 1)
		if not kids.is_empty():
			split_ok = kids.all(func(n) -> bool: return n.yours and n.by_player == player and n.weapon == tdef)
			break
	for n in get_nodes_in_group("shots"):
		n.queue_free()
	lau.shot = 6   # the fire flask: leaves fire
	_aim_at(player, player.global_position + Vector3(0, -1.2, 2.5))
	await _frames(2)
	var hp1: float = player.health
	lau.fire()
	var patch = null
	for i in 90:
		await physics_frame
		var left: Array = get_nodes_in_group("projectiles_left")
		if not left.is_empty():
			patch = left[0]
			break
	if patch != null:
		_put(player, patch.global_position + Vector3(0, 0.1, 0))
		await _frames(40)
	var leave_ok: bool = patch != null and patch.spare == player and patch.by == player and player.health == hp1 and not player.conditions.has(burning)
	if patch != null:
		patch.queue_free()
	var credit_box = Taker.new()
	var col2 := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2, 2, 2)
	col2.shape = bs
	credit_box.add_child(col2)
	root.add_child(credit_box)
	made.append(credit_box)
	credit_box.global_position = base + Vector3(10, 1.0, -10)
	_put(player, base + Vector3(0, 0.1, -10))
	lau.shot = 0
	await _frames(2)
	_aim_at(player, credit_box.global_position)
	await _frames(2)
	await _hold_weapon(player, sword)   # (holding the sword: the credit is still the launcher's)
	_aim_at(player, credit_box.global_position)
	await _frames(2)
	lau.fire()
	for i in 40:
		if credit_box.got >= 0.0:
			break
		await physics_frame
	var credit_ok: bool = absf(credit_box.got - 4.0) < 0.001 and credit_box.credit == "test launcher"
	_check("your projectiles: a split is yours too; the fire it leaves doesn't hurt you; a target that isn't on the kit is hit by the same ray and the credit is the weapon that fired it, not the one you hold",
		split_ok and leave_ok and credit_ok, [split_ok, leave_ok, patch != null, credit_box.got, credit_box.credit])
	_strike_copy_check()

	# 9. Punches, slams and parried shots with a weapon in your hands: they keep their own tags and
	# credit, and the weapon adds only the effects that tick their kind. On the rifle: "x3 on
	# slams" and an unticked "x2" (its own shots only). A slam: x3; a punch: x1; a shot: x2.
	_put(player, base + Vector3(0, 0.1, -10))
	await _hold_weapon(player, rifle)
	var rdef = W.def(rifle)
	var slam3 = load(WEFFECT).new()
	slam3.title = "slam boost"
	slam3.on.append(load("res://resources/hit_kinds/slam.tres"))
	slam3.damage_mult = 3.0
	var own2 = load(WEFFECT).new()
	own2.damage_mult = 2.0
	rdef.effects.append(slam3)
	rdef.effects.append(own2)
	tel._bind()
	var fx0: float = _stat("effect_slam_boost")
	CB.strike_bare(kt, &"slam", 10.0, base)
	var slam_info = kt.info
	var slam_credit = CB.now.weapon
	CB.strike_bare(kt, &"punch", 10.0, base)
	var punch_info = kt.info
	CB.arm(rdef)
	CB.strike(kt, &"hit", 10.0, base)
	CB.disarm()
	var shot_info = kt.info
	var codex_line: String = load("res://scripts/ui/codex_data.gd").weapon_text(rdef, rifle)
	rdef.effects.erase(slam3)
	rdef.effects.erase(own2)
	var bare_ok: bool = slam_info != null and is_equal_approx(slam_info.amount, 30.0) and not slam_info.has("bullet") and slam_credit == null \
		and punch_info != null and is_equal_approx(punch_info.amount, 10.0) and shot_info != null and is_equal_approx(shot_info.amount, 20.0) and shot_info.has("bullet")
	var shown_ok: bool = codex_line.contains("Slam Boost: x3 damage (slams)") and codex_line.contains("x2 damage") \
		and _stat("effect_slam_boost") == fx0 + 1.0
	_check("weapons: a punch, slam or parried shot keeps its own tags and credit, and the weapon in your hands adds only the effects that tick its kind (slam x3: yes; its own-shots x2: not on a punch, yes on a shot); the codex lists them; recordings count each",
		bare_ok and shown_ok, [bare_ok, shown_ok, slam_info.amount if slam_info != null else -1.0, punch_info.amount if punch_info != null else -1.0, codex_line.right(80)])

	# 10. The HUD's weapon part comes from the handler in your hands: the rifle's ammo and, while
	# reloading, the reload bar with its gold zone in place of the name; the sword's speed damage.
	var lab = root.get_node("Lab")
	var gro: Dictionary = gun.readout(rdef, hud)
	gun.ammo = gun.stats.magazine_size
	var full_ro: Dictionary = gun.readout(rdef, hud)
	gun.ammo = 3
	gun.start_reload()
	await _frames(2)
	var rel_ro: Dictionary = gun.readout(rdef, hud)
	await _hold_weapon(player, sword)
	var sro: Dictionary = sw.readout(W.def(sword), hud)
	var held_is_sword: bool = player.held_handler() == sw
	await _hold_weapon(player, rifle)
	var ro_ok: bool = not full_ro.get("show", true) and full_ro.get("counts", false) and String(full_ro.get("big", "")) == str(gun.stats.magazine_size) \
		and gro.has("sub") and (not gun.reloading or (rel_ro.get("show", false) and String(rel_ro.get("label", "")).begins_with("reload") and rel_ro.has("marker"))) \
		and String(sro.get("big", "")).begins_with("x") and held_is_sword and (not sw.player.momentum.speed_damage or sro.has("ticks"))
	var reload_seen: bool = rel_ro.has("label")
	gun.ammo = gun.stats.magazine_size
	gun.reloading = false
	# 11. The test launcher's switch is for now only: turned on in the Lab, it isn't saved.
	lab.set_value("Test launcher", "on", true)
	var on_now: bool = lau.on
	var saved: bool = (lab._overrides.get("Test launcher", {}) as Dictionary).has("on")
	lab.set_value("Test launcher", "on", null)
	_check("weapons: the HUD's weapon part is what the handler in your hands reports (the rifle: ammo, the reload bar with its gold zone; the sword: its speed damage); the test launcher's switch is never saved",
		ro_ok and reload_seen and on_now and not saved and not lau.on, [ro_ok, reload_seen, full_ro, rel_ro.get("label", ""), sro.get("big", ""), on_now, saved])

	player.hit_confirmed.disconnect(on_hit)
	player.arsenal.landed.disconnect(on_landed)
	lau.on = false
	lau.shot = 0
	for n in get_nodes_in_group("shots") + get_nodes_in_group("projectiles_left"):
		n.queue_free()
	for n in made:
		if is_instance_valid(n):
			n.queue_free()
	player.conditions.clear()
	player.health = player.max_health
	await _hold_weapon(player, rifle)
	await _frames(3)


# ---------------------------------------------------------------- the base four's jobs (phase 5)

func _jobs_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var CB = _combat()
	var book = load(BOOK)
	var rattled = book.find(&"rattled")
	var gun = player.gun
	var rifle: int = W.slot_of(&"rifle")
	var shotgun: int = W.slot_of(&"shotgun")
	var sniper: int = W.slot_of(&"sniper")
	var base := Vector3(-900, 800, -600)
	var made: Array = [_test_box(base + Vector3(0, -0.5, 0), Vector3(120, 1, 120))]
	_put(player, base + Vector3(0, 0.1, -10))
	player.health = player.max_health
	var dummy := func(pos: Vector3, tier := 0):
		var f = _spawn_fighter(base + pos, {"tier": tier, "max_health": 50000.0})
		made.append(f)
		return f
	var tel = _tel()
	var cuts0: float = _stat("windup_cuts")
	var rat0: float = _stat("enemy_rattled")
	var clr0: float = _stat("shots_cleared")
	var n = dummy.call(Vector3(0, 0, 0), 0)
	var boss = dummy.call(Vector3(6, 0, 0), 3)
	await _frames(3)
	var rdef = W.def(rifle)
	var rifle_hit := func(f, times: int) -> void:
		for i in times:
			CB.arm(rdef)
			CB.strike(f, &"hit", 1.0, Combat_center(f))
			CB.disarm()

	# 1. The rifle rattles (Rattled, built by each of its hits): on a normal enemy 5 hits start it
	# (meter 40, 9 a hit), a boss's meter is 250. The ring over it fills while it builds.
	rifle_hit.call(n, 2)
	var ring_on: bool = n.conditions.look != null and n.conditions.look._rings.has(rattled) \
		and n.conditions.look._rings[rattled].global_position.distance_to(n.over_head()) < 0.1   # (beside its small health bar)
	var not_yet: bool = not n.conditions.has(rattled)
	rifle_hit.call(n, 3)
	var started: bool = n.conditions.has(rattled)
	await _frames(1)
	var ring_gone: bool = not n.conditions.look._rings.has(rattled)
	rifle_hit.call(boss, 5)
	var boss_not: bool = not boss.conditions.has(rattled) and absf(boss.conditions.meter_for(rattled) - 250.0) < 0.01
	_check("rifle job: each hit rattles (Rattled); 5 steady hits start it on a normal enemy, a boss needs 250; a ring over it fills while it builds and goes when it starts",
		ring_on and not_yet and started and ring_gone and boss_not, [ring_on, not_yet, started, ring_gone, boss_not])

	# 2. Rattled with nothing winding up waits: the next wind-up it starts is cut (it flinches)
	# and Rattled ends. A move that can't be stopped (hyper armour) isn't cut; it keeps waiting.
	var waited: bool = n.situation != &"move" and n.conditions.has(rattled)
	n.force_move(&"swipe")
	for i in 30:
		await physics_frame
		if n.situation == &"flinch":
			break
	var cut_next: bool = n.situation == &"flinch" and not n.conditions.has(rattled)
	await _frames(90)
	var n2 = dummy.call(Vector3(-6, 0, 0), 0)
	await _frames(3)
	rifle_hit.call(n2, 5)
	n2.force_move(&"slam")
	await _frames(20)
	var armoured: bool = n2.situation == &"move" and n2.conditions.has(rattled)
	# Winding up as it fills (a fresh one: each rattle in a row needs a longer stream): cut on the spot.
	var n3 = dummy.call(Vector3(-12, 0, 0), 0)
	await _frames(3)
	n3.force_move(&"swipe")
	for i in 30:
		await physics_frame
		if n3.stage == 1:   # (Stage.TELL)
			break
	var in_tell: bool = n3.stage == 1
	rifle_hit.call(n3, 5)
	await _frames(2)
	var cut_now: bool = n3.situation == &"flinch" and not n3.conditions.has(rattled)
	# Rattled again right after: the meter has grown (the shared rule for stun-like conditions).
	var grown: bool = n3.conditions.meter_for(rattled) > 40.0 + 0.01
	var counted: bool = _stat("windup_cuts") - cuts0 >= 2.0 and _stat("enemy_rattled") - rat0 >= 3.0
	_check("rifle job: Rattled cuts the wind-up it's in, or waits and cuts the next one it starts (then ends); a move with hyper armour isn't cut; the next rattle in a row takes a longer stream",
		waited and cut_next and armoured and in_tell and cut_now and grown and counted, [waited, cut_next, armoured, in_tell, cut_now, grown, counted, n3.situation])

	# 3. Real rifle fire builds it (the gun's ray carries its WeaponDef's build-up).
	n.conditions.clear()
	await _hold_weapon(player, rifle)
	_aim_at(player, n.global_position + Vector3.UP * 1.1)
	await _frames(2)
	gun.ammo = gun.stats.magazine_size
	gun.trigger_held = true
	var built := false
	for i in 40:
		await physics_frame
		if n.conditions.filled(rattled) > 0.0 or n.conditions.has(rattled):
			built = true
			break
	gun.trigger_held = false
	_check("rifle job: its real shots build Rattled", built)

	# 4. The shotgun pops enemy shots in front (7 m, 30°): one in front goes; one off to the
	# side, one past 7 m, one behind a wall, one that can't be blocked and one of yours stay.
	for f in [n, n2, boss]:
		f.global_position += Vector3(0, 0, 40)
	await _hold_weapon(player, shotgun)
	_put(player, base + Vector3(0, 0.1, -10))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _frames(3)
	var eye: Vector3 = player.camera.global_position
	var fwd: Vector3 = -player.camera.global_basis.z
	var bolt = load("res://resources/enemies/shots/bolt.tres").duplicate()
	bolt.speed = 0.5
	bolt.life = 20.0
	var heavy = bolt.duplicate()
	heavy.flags = 2   # (can't be blocked)
	var spawn := func(def_, at: Vector3, yours := false):
		var k = load(KSHOT).new()
		k.def = def_
		k.spawn_at = at
		k.velocity = Vector3.ZERO
		k.yours = yours
		root.add_child(k)
		return k
	var front = spawn.call(bolt, eye + fwd * 5.0)
	var side = spawn.call(bolt, eye + fwd * 2.0 + player.camera.global_basis.x * 4.0)
	var far = spawn.call(bolt, eye + fwd * 9.0)
	var walled = spawn.call(bolt, eye + fwd * 6.0 + Vector3.UP * 0.5)
	var unblock = spawn.call(heavy, eye + fwd * 4.0 + Vector3.UP * -0.4)
	var mine = spawn.call(bolt, eye + fwd * 3.0, true)
	var wall := _test_box(eye + fwd * 5.6 + Vector3.UP * 0.5, Vector3(1.0, 0.4, 0.2))
	made.append(wall)
	await _frames(2)
	var popped: int = _gun_bullets().clear_shots(gun, eye, fwd)
	await _frames(1)
	var pop_ok: bool = popped == 1 and not is_instance_valid(front) and is_instance_valid(side) and is_instance_valid(far) \
		and is_instance_valid(walled) and is_instance_valid(unblock) and is_instance_valid(mine) and player.state.since(&"shots_cleared") < 0.2
	# And its real blast does it.
	var front2 = spawn.call(bolt, eye + fwd * 3.5 + Vector3.UP * -0.3)
	gun.ammo = gun.stats.magazine_size
	gun.reloading = false
	await _hitstop_over()
	gun.trigger_held = true
	await _frames(3)
	gun.trigger_held = false
	await _frames(1)
	var real_pop: bool = not is_instance_valid(front2) and _stat("shots_cleared") - clr0 >= 2.0
	var rifle_none: bool = W.def(rifle).stats.clear_shots_range == 0.0 and W.def(sniper).stats.clear_shots_range == 0.0
	for k in [side, far, walled, unblock, mine]:
		if is_instance_valid(k):
			k.queue_free()
	_check("shotgun job: its blast pops enemy shots in front (within 7 m and its cone); not ones off to the side, further, behind a wall, that can't be blocked, or yours; the other guns don't",
		pop_ok and real_pop and rifle_none, [popped, pop_ok, real_pop, rifle_none])

	# 5. The sniper: x1.5 on a weak spot (the dummy's back: x2 already = x3), x2 and a critical
	# on an opening (flinching, held); a plain body hit is plain. Other guns get none of it.
	for f in [n, n2, boss]:
		f.global_position -= Vector3(0, 0, 40)
	await _frames(2)
	var sdef = W.def(sniper)
	var hit_with := func(d, f, at: Vector3) -> Array:
		var h0: float = f.health.health
		CB.arm(d)
		var r = CB.strike(f, &"hit", 10.0, at)
		CB.disarm()
		return [h0 - f.health.health, r.crit]
	# (a fresh dummy for each: a sniper hit pushes posture hard enough to make one flinch)
	var fresh := func(prep := ""):
		var f = dummy.call(Vector3(randf_range(-30, 30), 0, randf_range(10, 30)), 0)
		await _frames(3)
		if prep == "flinch":
			f.flinch()
		elif prep == "frozen":
			f.conditions.apply(book.find(&"frozen"))
			await _frames(1)
		return f
	var back_of := func(f) -> Vector3: return f.get_node("Body/Back").global_position
	var body_of := func(f) -> Vector3: return f.global_position + Vector3(0, 0.6, -0.3)
	var f1 = await fresh.call()
	var weak: Array = hit_with.call(sdef, f1, back_of.call(f1))
	var f2 = await fresh.call()
	var weak_rifle: Array = hit_with.call(rdef, f2, back_of.call(f2))
	var f3 = await fresh.call()
	var plain: Array = hit_with.call(sdef, f3, body_of.call(f3))
	var f4 = await fresh.call("flinch")
	var open: Array = hit_with.call(sdef, f4, body_of.call(f4))
	var f5 = await fresh.call("flinch")
	var open_rifle: Array = hit_with.call(rdef, f5, body_of.call(f5))
	var f6 = await fresh.call("frozen")
	var held_open: Array = hit_with.call(sdef, f6, body_of.call(f6))
	var codex: String = load("res://scripts/ui/codex_data.gd").weapon_text(sdef, sniper)
	var s_ok: bool = absf(weak[0] - 30.0) < 0.01 and absf(weak_rifle[0] - 20.0) < 0.01 and absf(plain[0] - 10.0) < 0.01 and not plain[1] \
		and absf(open[0] - 20.0) < 0.01 and open[1] and absf(open_rifle[0] - 10.0) < 0.01 and held_open[1] \
		and codex.contains("Weak Spot: x1.5 damage on a weak spot") and codex.contains("Opening: x2 damage, critical hits on an opening")
	_check("sniper job: x1.5 on a weak spot, x2 and a critical on an opening (flinching, held); a plain hit is plain; the rifle gets none of it; the codex lists both",
		s_ok, [weak, weak_rifle, plain, open, open_rifle, held_open, codex.right(120)])

	# 6. The build-up ring is a Lab switch.
	var f7 = await fresh.call()
	Conditions_show(false)
	rifle_hit.call(f7, 2)
	var hidden: bool = f7.conditions.look._rings.is_empty()
	Conditions_show(true)
	rifle_hit.call(f7, 1)
	var shown: bool = not f7.conditions.look._rings.is_empty()
	_check("build-up ring: the Lab switch hides it", hidden and shown, [hidden, shown])

	for k in get_nodes_in_group("shots"):
		k.queue_free()
	for m in made:
		if is_instance_valid(m):
			m.queue_free()
	await _hold_weapon(player, rifle)
	await _frames(3)


func Conditions_show(on: bool) -> void:
	load("res://scripts/conditions/conditions.gd").show_meters = on


# ---------------------------------------------------------------- carrying and switching (phase 6)

func _key_event(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)


func _carrying_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var lo = player.loadout
	var gun = player.gun
	var tel = _tel()
	var sword: int = W.slot_of(&"sword")
	var rifle: int = W.slot_of(&"rifle")
	var shotgun: int = W.slot_of(&"shotgun")
	var sniper: int = W.slot_of(&"sniper")
	var keep_slots: Array = lo.slot_ids()
	var roster_first: Array = W.ROSTER.default_loadout.map(func(d) -> StringName: return d.id)
	_check("loadout: a new player carries what the roster says (its default_loadout)", not roster_first.is_empty() and keep_slots == roster_first, [keep_slots, roster_first])
	_put(player, Vector3(-900, 800, -600))
	var floor_box := _test_box(Vector3(-900, 799.5, -600), Vector3(60, 1, 60))
	await _hold_weapon(player, rifle)

	# 1. A loadout: only what's in its slots, keys 1, 2, 3... are the slots (an empty one does
	# nothing), holding something you no longer carry puts the first one up, and a weapon put in
	# another slot trades places with what's there.
	lo.carry = 1
	lo.slot_count = 4
	for i in 4:
		lo.set_slot(i, [&"shotgun", &"", &"sniper", &"sword"][i])
	await _frames(20)
	var carried_ok: bool = gun.player.arsenal.loadout() == [shotgun, sniper, sword] and lo.weapon_on_key(1) == shotgun and lo.weapon_on_key(2) == -1 \
		and lo.weapon_on_key(3) == sniper and lo.weapon_on_key(4) == sword and lo.weapon_on_key(5) == -1 and gun.player.arsenal.coming() == shotgun
	var keys_ok: bool = gun.player.arsenal.key_of(sniper) == 3 and gun.player.arsenal.key_of(rifle) == 0 \
		and load("res://scripts/ui/codex_data.gd").weapon_text(W.def(sniper), sniper).contains("3)") and load("res://scripts/ui/codex_data.gd")._weapon_keys_row().contains("1 / 3 / 4")
	await _hitstop_over()
	var sw0: float = _stat("switch_key")
	_key_event(KEY_3, true)
	await _frames(2)
	_key_event(KEY_3, false)
	for i in 60:
		if gun.player.arsenal.weapon == sniper and not gun.player.arsenal.swapping:
			break
		await physics_frame
	var key_switch: bool = gun.player.arsenal.weapon == sniper and _stat("switch_key") - sw0 == 1.0
	_key_event(KEY_2, true)   # (an empty slot)
	await _frames(2)
	_key_event(KEY_2, false)
	await _frames(20)
	var empty_key: bool = gun.player.arsenal.weapon == sniper and not gun.player.arsenal.swapping
	lo.set_slot(0, &"sniper")   # (sniper was in slot 3: shotgun goes there)
	var traded: bool = lo.slot_ids() == [&"sniper", &"", &"shotgun", &"sword"]
	_check("loadout: only what's in its slots; keys 1, 2, 3 are the slots (an empty one does nothing; the codex says them); what you no longer carry is put away; a weapon put in another slot trades places",
		carried_ok and keys_ok and key_switch and empty_key and traded, [carried_ok, keys_ok, key_switch, empty_key, traded, gun.player.arsenal.loadout()])

	# 2. The mouse wheel steps through what you carry (Lab switch); the number keys too.
	var wheel := func(down: bool) -> void:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		e.pressed = true
		Input.parse_input_event(e)
	var sc0: float = _stat("switch_scroll")
	wheel.call(true)   # sniper -> shotgun (slot order: sniper, shotgun, sword)
	await _frames(25)
	var scrolled: bool = gun.player.arsenal.coming() == shotgun and _stat("switch_scroll") - sc0 == 1.0
	lo.scroll_cycles = false
	wheel.call(true)
	await _frames(25)
	var scroll_off: bool = gun.player.arsenal.coming() == shotgun
	lo.scroll_cycles = true
	lo.number_keys = false
	_key_event(KEY_1, true)
	await _frames(2)
	_key_event(KEY_1, false)
	await _frames(25)
	var keys_off: bool = gun.player.arsenal.coming() == shotgun
	lo.number_keys = true
	_check("switching: the mouse wheel steps through what you carry, in slot order; the wheel and the number keys each have a Lab switch",
		scrolled and scroll_off and keys_off, [scrolled, scroll_off, keys_off])

	# 3. The ring (hold B): the mouse picks, letting go switches; let
	# go without moving and nothing changes. Hands locked: it closes without switching.
	for i in 4:
		lo.set_slot(i, [&"sword", &"rifle", &"shotgun", &"sniper"][i])
	await _hold_weapon(player, sword)
	var rd0: float = _stat("switch_radial")
	_key_event(KEY_B, true)
	await _frames(2)
	var opened: bool = lo.radial_open
	var mm := InputEventMouseMotion.new()
	mm.relative = Vector2(120, 0)   # (right: the second of four, the rifle)
	Input.parse_input_event(mm)
	await _frames(2)
	var picked: int = lo.radial_pick
	_key_event(KEY_B, false)
	for i in 60:
		if gun.player.arsenal.weapon == rifle and not gun.player.arsenal.swapping:
			break
		await physics_frame
	var ring_switch: bool = gun.player.arsenal.weapon == rifle and not lo.radial_open and _stat("switch_radial") - rd0 == 1.0
	_key_event(KEY_B, true)
	await _frames(2)
	_key_event(KEY_B, false)
	await _frames(20)
	var no_move: bool = gun.player.arsenal.coming() == rifle and not lo.radial_open
	_key_event(KEY_B, true)
	await _frames(2)
	player.controls_locked = true
	player.sync_hands()
	await _frames(3)
	var locked_closes: bool = not lo.radial_open and gun.player.arsenal.coming() == rifle
	player.controls_locked = false
	player.sync_hands()
	_key_event(KEY_B, false)
	await _frames(3)
	_check("ring (hold B): opens, the mouse picks, letting go switches; no move = no change; hands locked closes it",
		opened and picked == rifle and ring_switch and no_move and locked_closes, [opened, picked, ring_switch, no_move, locked_closes])

	# 4. Carrying nothing: no gun or blade (the gun stands down, nothing works it), the punch is
	# still there; a weapon back in a slot and it's in your hands.
	for i in 4:
		lo.set_slot(i, &"")
	await _frames(3)
	var bare_ok: bool = gun.player.arsenal.bare() and player.held_handler() == null and gun.process_mode == Node.PROCESS_MODE_DISABLED \
		and not gun.view.visible and player.fist.process_mode != Node.PROCESS_MODE_DISABLED
	# Friends see your hands empty (the update sends "nothing"; their copy of you shows no weapon);
	# a punch borrows no weapon's effects (there's none in your hands).
	var sent: Array = _frame().unpack(_frame().of(player, 0))
	var r = load("res://scripts/net/remote_player.gd").new()
	r.setup("Pal", 5)
	current_scene.add_child(r)
	r.place(sent)
	var friends_see: bool = not sent.is_empty() and int(sent[7]) == _frame().NO_WEAPON and r.weapon == -1 and r._held() == null
	r.queue_free()
	var no_borrow: bool = gun.def() == null and _combat()._held_def() == null
	bare_ok = bare_ok and friends_see and no_borrow
	lo.set_slot(0, &"shotgun")
	await _frames(5)
	var back_ok: bool = not gun.player.arsenal.bare() and gun.player.arsenal.coming() == shotgun and gun.process_mode != Node.PROCESS_MODE_DISABLED and player.held_handler() == gun
	_check("carrying nothing: no gun or blade in your hands (the punch stays, borrowing no weapon's effects; friends online see your hands empty); put one in a slot and it's yours again",
		bare_ok and back_ok, [bare_ok, back_ok])

	# 5. Items set in your loadout: only the one you picked of each kind (none = none). (The heal
	# flask, a Souls-rules item: the throwables belt has nothing since the explosive went.)
	var souls_was: bool = player.souls_rules
	player.souls_rules = true
	lo.items = 1
	lo.set_item(&"use", &"heal")
	var one: bool = player.items.belt(&"use").size() == 1 and player.items.belt(&"use")[0].id == &"heal"
	lo.set_item(&"use", &"")
	var none: bool = player.items.belt(&"use").is_empty()
	lo.cycle_item(&"use")
	var cycled: bool = lo.consumable == &"heal"
	lo.items = 0
	var all_back: bool = player.items.belt(&"use").size() >= 1
	player.souls_rules = souls_was
	_check("items set in your loadout: only the one you picked of each kind, none = none; cycling the page goes round", one and none and cycled and all_back, [one, none, cycled, all_back])

	# 6. Where you can change it: anywhere; outside fights (an enemy after you = no); only at a
	# rack (its E opens the page and allows it until the menu closes); a fight's death screen
	# always (and its L opens the page).
	var dm = _spawn_fighter(player.global_position + Vector3(8, 0, 0))
	await _frames(3)
	lo.change_where = 0
	var anywhere: bool = lo.can_change()
	lo.change_where = 1
	var calm: bool = lo.can_change()
	dm.situation = &"chase"
	var fighting_no: bool = not lo.can_change() and lo.why_not() != ""
	dm.situation = &"idle"
	lo.change_where = 2
	var rack_no: bool = not lo.can_change()
	var rack = load("res://scenes/level_kit/gameplay/loadout_rack.tscn").instantiate()
	root.add_child(rack)
	rack.interact(player)
	await process_frame
	var pause = root.get_node("Pause")
	var rack_yes: bool = pause.is_open and lo.at_rack and lo.can_change() and pause.loadout.carry_part.visible and pause.loadout.slots[0].visible and not pause.loadout.slots[0].disabled
	lo.carry = 0   # (carrying everything, items set: the page says so and the items get the focus: the first one shown, the heal flask while no throwable exists)
	lo.items = 1
	pause.loadout.refresh()
	var all_page: bool = pause.loadout.why.visible and pause.loadout.why.text.contains("every weapon") and pause.loadout.first() == pause.loadout.use_button and not pause.loadout.throw_button.visible
	lo.items = 0
	lo.carry = 1
	rack_yes = rack_yes and all_page
	pause.set_open(false)
	var rack_ends: bool = not lo.at_rack and not lo.can_change()
	var fa = load("res://scripts/enemies/arena/fight_arena.gd").new()
	root.add_child(fa)
	fa.lost = true
	var l_key := InputEventKey.new()
	l_key.physical_keycode = KEY_L
	l_key.pressed = true
	var death_ok: bool = lo.can_change() and fa.loadout_key(l_key)
	lo.change_on_retry = false
	var death_off: bool = not lo.can_change() and not fa.loadout_key(l_key)
	lo.change_on_retry = true
	var end_screen = load("res://scripts/ui/fight_end.gd").new()
	var offers: Array = [end_screen._again_keys(player).contains("change loadout")]
	lo.carry = 0   # (carrying everything: nothing to change)
	offers.append_array([end_screen._again_keys(player).contains("change loadout"), fa.loadout_key(l_key)])
	lo.carry = 1
	end_screen.free()
	_check("the death screen offers changing your loadout only when there's something to change: not while you carry everything, L does nothing then", offers == [true, false, false], offers)
	fa.queue_free()
	rack.queue_free()
	dm.queue_free()
	lo.change_where = 1
	_check("changing it: anywhere / outside fights (an enemy after you: no) / only at a rack (E there opens the page, the menu closing ends it); a fight's death screen allows it, L there opens it (Lab switch)",
		anywhere and calm and fighting_no and rack_no and rack_yes and rack_ends and death_ok and death_off, [anywhere, calm, fighting_no, rack_no, rack_yes, rack_ends, death_ok, death_off])

	for i in 4:
		lo.set_slot(i, keep_slots[i] if i < keep_slots.size() else &"")
	lo.carry = 0
	await _hold_weapon(player, rifle)
	floor_box.queue_free()


func _ammo_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var am = player.ammo
	var gun = player.gun
	var tel = _tel()
	var rifle: int = W.slot_of(&"rifle")
	var shotgun: int = W.slot_of(&"shotgun")
	var mag_r: int = gun.stats_of(rifle).magazine_size
	var mag_s: int = gun.stats_of(shotgun).magazine_size
	_put(player, Vector3(-900, 800, -600))
	var floor_box := _test_box(Vector3(-900, 799.5, -600), Vector3(60, 1, 60))
	await _hold_weapon(player, rifle)
	var wait_reload := func() -> void:
		for i in 400:
			if not gun.reloading:
				break
			await physics_frame

	# 1. Magazines only (as before): reloads never run out, nothing extra on the HUD.
	var plain: bool = am.mode == 0 and am.rounds(rifle) == -1 and gun.readout(gun.def(), null).sub == " / %d" % mag_r

	# 2. Own reserve: a reload takes from that gun's spare magazines, the HUD shows what's left;
	# with none left a reload doesn't start (a dry click, counted).
	am.reserve_mags = 1.0
	am.mode = 1
	gun.ammo = 0
	gun.start_reload()
	await wait_reload.call()
	var took: bool = gun.ammo == mag_r and am.rounds(rifle) == 0 and am.rounds(shotgun) == mag_s
	gun.ammo = 3
	var dry0: float = _stat("ammo_dry_rifle")
	gun.magazine.dry_ms = -10000
	gun.start_reload()
	var dry: bool = not gun.reloading and gun.ammo == 3 and _stat("ammo_dry_rifle") - dry0 == 1.0
	gun.ammo = 0
	var ro: Dictionary = gun.readout(gun.def(), null)
	var hud_ok: bool = ro.get("label", "") == "no ammo" and ro.get("sub", "") == " / 0"
	_check("own reserve: a reload takes from that gun's spare magazines (the others keep theirs); none left: no reload, a dry click (counted), the HUD says no ammo",
		plain and took and dry and hud_ok, [plain, took, dry, hud_ok, am.rounds(rifle), am.rounds(shotgun)])

	# 3. A pickup tops up the emptiest gun first; kit enemies you kill drop one, you walk over
	# it and it's yours; full ammo: it waits on the ground.
	gun.ammo = mag_r
	am._reserve[shotgun] = 0.5
	var p0: float = _stat("ammo_pickups")
	am.give(0.5)   # (half a magazine: all to the rifle, the emptiest)
	var lowest: bool = is_equal_approx(am._reserve[rifle], 0.5) and is_equal_approx(am._reserve[shotgun], 0.5) and _stat("ammo_pickups") - p0 == 1.0
	var dm = _spawn_fighter(player.global_position + Vector3(10, 0, 0), {"max_health": 5.0})
	await _frames(3)
	_combat().strike(dm, &"hit", 50.0, dm.global_position + Vector3.UP)
	await _frames(3)
	var drops: Array = get_nodes_in_group("ammo_pickups")
	var dropped: bool = drops.size() == 1
	_put(player, drops[0].global_position if dropped else player.global_position)
	for i in 60:
		if get_nodes_in_group("ammo_pickups").is_empty():
			break
		await physics_frame
	var collected: bool = dropped and get_nodes_in_group("ammo_pickups").is_empty() and am._reserve[rifle] > 0.5
	am.refill_all()
	var placed = load("res://scenes/level_kit/gameplay/ammo_pickup.tscn").instantiate()
	root.add_child(placed)
	placed.global_position = player.global_position + Vector3(0.3, 0.3, 0)
	await _frames(10)
	var waits_full: bool = is_instance_valid(placed) and placed.visible
	placed.queue_free()
	_check("pickups: one tops up the emptiest gun first; kit enemies you kill drop one, walk over it and it's yours; with full ammo it waits",
		lowest and dropped and collected and waits_full, [lowest, dropped, collected, waits_full])

	# 4. Shared pool: every gun reloads from one pool, so the rifle's reload leaves less for the
	# shotgun. Background reloads (hot swap) take from it too. A respawn fills everything.
	am.pool_mags = 1.0
	am.mode = 2
	gun.ammo = 0
	gun.start_reload()
	await wait_reload.call()
	var pooled: bool = gun.ammo == mag_r and am.rounds(shotgun) == 0 and am.rounds(rifle) == 0
	am.pool = 0.5
	gun.ammo = 0
	await _hold_weapon(player, shotgun)   # (the empty rifle reloads in the background)
	for i in 300:
		if gun.player.arsenal.instance(rifle).bg_reload <= 0.0:
			break
		await physics_frame
	var bg_ok: bool = gun.player.arsenal.instance(rifle).ammo == int(mag_r * 0.5) and am.pool < 0.01
	player.respawn(player.global_transform)
	var refilled: bool = is_equal_approx(am.pool, 1.0) and gun.player.arsenal.instance(rifle).ammo == mag_r
	_check("shared pool: one pool for every gun (a rifle reload leaves less for the shotgun), background reloads draw from it too; a respawn fills it all",
		pooled and bg_ok and refilled, [pooled, bg_ok, refilled, gun.player.arsenal.instance(rifle).ammo])

	am.mode = 0
	am.reserve_mags = 4.0
	am.pool_mags = 12.0
	await _hold_weapon(player, rifle)
	floor_box.queue_free()


# The holder (Arsenal, weapons_plan 14g step 2): the Gun holds no slots any more; every handler
# hears your hands change; each weapon keeps its own magazine through switches; every weapon's
# view drops out for a switch (the sword's used to stay up: it read a pose nothing set).
func _holder_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var ars = player.arsenal
	var gun = player.gun
	var rifle: int = W.slot_of(&"rifle")
	var shotgun: int = W.slot_of(&"shotgun")
	var sword: int = W.slot_of(&"sword")
	_put(player, Vector3(0, 0.1, 0))
	ars.set_weapon(rifle)
	await _frames(2)
	gun.refill_magazines()   # (earlier checks used them: each keeps its own magazine, as it should)
	var own_ok: bool = not ("weapon" in gun) and ars.instance(rifle).def == W.def(rifle) \
		and gun.stats == ars.stats_of(rifle)
	gun.ammo = 5
	ars.set_weapon(shotgun)
	var shot_full: bool = gun.ammo == ars.stats_of(shotgun).magazine_size and gun.stats == ars.stats_of(shotgun)
	ars.set_weapon(sword)
	var stood_down: bool = gun.stats == ars.stats_of(shotgun) and ars.held_stats() == null and player.held_handler() == player.sword
	ars.set_weapon(rifle)
	var kept_mag: bool = gun.ammo == 5 and ars.instance(rifle).ammo == 5
	gun.refill_magazines()
	_check("holder: the Arsenal holds your weapons (the Gun has no slots); the Gun follows your hands, each gun keeps its own magazine through switches",
		own_ok and shot_full and stood_down and kept_mag, [own_ok, shot_full, stood_down, kept_mag])
	# The sword drops out of view for a switch, like a gun.
	ars.set_weapon(sword)
	await _frames(20)
	var rest_y: float = player.sword.view.pivot.position.y
	ars.switch_to(rifle)
	var low := 0.0
	for i in int(ars.swap_time * 60.0 * 0.45):
		await physics_frame
		await process_frame
		low = maxf(low, rest_y - player.sword.view.pivot.position.y)
	for i in int(ars.swap_time * 60.0) + 4:
		await physics_frame
	_check("holder: a switch drops the sword out of view too (the holder's swap pose), then the next weapon is in your hands",
		low > 0.1 and ars.weapon == rifle and not ars.swapping, [low, ars.weapon])


# Each gun's numbers are your own copy (weapons_plan 14f F): the Lab edits it, the gun in your
# hands and its model read it, and the weapon's file stays as it is (friends, the codex read it).
func _own_numbers_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var ars = player.arsenal
	var gun = player.gun
	var lab = root.get_node("Lab")
	var rifle: int = W.slot_of(&"rifle")
	ars.set_weapon(rifle)
	await _frames(1)
	var file_dmg: float = W.def(rifle).stats.damage
	var own = ars.stats_of(rifle)
	lab.set_value(W.def(rifle).lab_section, "damage", file_dmg + 7.0)
	var copied: bool = own != W.def(rifle).stats and gun.stats == own and gun.stats_of(rifle) == own
	var edited: bool = is_equal_approx(own.damage, file_dmg + 7.0) and is_equal_approx(W.def(rifle).stats.damage, file_dmg)
	var model_ok: bool = gun.view._shown != null and gun.view._shown.stats == own
	lab.set_value(W.def(rifle).lab_section, "damage", null)
	var back: bool = is_equal_approx(own.damage, file_dmg)
	_check("holder: each gun's numbers are your own copy (the Lab edits it and the gun in your hands reads it; the file stays as it is)",
		copied and edited and model_ok and back, [copied, edited, model_ok, back, file_dmg])


# The holder's weapon events (weapons_plan 14f G): every weapon tells used / landed the same way
# (with which action); every hit of yours comes once through player.hit_confirmed (a gun's too),
# so your state counts it once and a gun kill readies the hook like any other kill.
func _weapon_event_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var ars = player.arsenal
	var gun = player.gun
	var rifle: int = W.slot_of(&"rifle")
	var made: Array = []
	_put(player, Vector3(0, 0.1, 0))
	ars.set_weapon(rifle)
	gun.refill_magazines()
	var dummies: Array = []
	for hp in [5000.0, 0.05]:   # (the second dies to one rifle bullet: 0.2)
		var dm = _spawn_fighter(Vector3(0, 0, -6), {"max_health": hp})
		dm.visible = false
		made.append(dm)
		dummies.append(dm)
	dummies[1].global_position = Vector3(0, -40, -6)   # (the second waits out of the way)
	await _frames(3)
	var used: Array = []
	var landed: Array = []
	var marks: Array = []
	var on_used := func(d, a) -> void: used.append([d.id, a])
	var on_landed := func(d, a, r) -> void: landed.append([d.id, a, r.weapon == d])
	var on_mark := func(r) -> void: marks.append(r)
	ars.used.connect(on_used)
	ars.landed.connect(on_landed)
	player.hit_confirmed.connect(on_mark)
	var hits0: int = player.state.hits_since_switch
	await _hitstop_over()
	for attempt in 4:   # (a tap: one bullet; again if it went wide)
		_aim_at(player, dummies[0].global_position + Vector3.UP * 1.0)
		await _frames(2)
		gun._cooldown = 0.0
		gun.trigger_held = true
		await _frames(1)
		gun.trigger_held = false
		await _frames(4)
		if not landed.is_empty():
			break
	var gun_ok: bool = used.has([&"rifle", &"fire"]) and landed.size() == 1 and landed[0] == [&"rifle", &"fire", true] \
		and marks.size() == 1 and player.state.hits_since_switch == hits0 + 1
	# A gun kill readies the hook (any kill does).
	dummies[0].global_position = Vector3(0, -80, -6)
	dummies[1].global_position = Vector3(0, 0, -6)
	await _frames(3)
	await _hitstop_over()
	for attempt in 4:
		player.grapple._cd = 5.0
		_aim_at(player, dummies[1].global_position + Vector3.UP * 1.0)
		await _frames(2)
		gun._cooldown = 0.0
		gun.trigger_held = true
		await _frames(1)
		gun.trigger_held = false
		await _frames(4)
		if marks.size() >= 2:
			break
	var killed: bool = marks.size() == 2 and marks[1].killed
	var hook_ready: bool = player.grapple._cd <= 0.0
	# The sword tells the same events.
	used.clear()
	ars.set_weapon(W.slot_of(&"sword"))
	await _frames(2)
	await _hitstop_over()
	player.sword.slash()
	await _frames(2)
	var sword_ok: bool = used.size() >= 1 and used[0][0] == &"sword" and used[0][1] == &"slash"
	ars.used.disconnect(on_used)
	ars.landed.disconnect(on_landed)
	player.hit_confirmed.disconnect(on_mark)
	for m in made:
		m.queue_free()
	ars.set_weapon(rifle)
	gun.refill_magazines()
	await _frames(20)
	_check("holder: every weapon tells the holder's events (used, landed, with its action); each hit of yours comes once (a gun's too: your state counts it once, a gun kill readies the hook)",
		gun_ok and killed and hook_ready and sword_ok, [gun_ok, used, landed, marks.size(), killed, hook_ready, sword_ok])


# What a weapon does to your view and speed comes from each weapon's own answer (aiming down
# sights, a raised guard); nobody outside reads the gun's numbers while you hold something else.
func _aim_answer_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var ars = player.arsenal
	var gun = player.gun
	var sniper: int = W.slot_of(&"sniper")
	ars.set_weapon(sniper)
	await _frames(2)
	gun.aim_amount = 1.0   # (fully aimed: what holding right mouse leads to)
	var aimed_fov: float = player.aim_fov_mult()
	var aimed_ok: bool = is_equal_approx(aimed_fov, ars.held_stats().ads_zoom) and player.scoped() \
		and is_equal_approx(player.max_ground_speed(), player.run_speed * ars.held_stats().ads_move_mult)
	ars.set_weapon(W.slot_of(&"sword"))
	await _frames(1)
	var fading: float = player.aim_fov_mult()   # (put away mid-aim: it fades, no jump)
	await _frames(40)
	var faded: bool = is_equal_approx(player.aim_fov_mult(), 1.0) and not player.scoped()
	var hud = get_first_node_in_group("hud")
	var sword_cross: bool = hud == null or hud.crosshair.style() == W.def(W.slot_of(&"sword")).crosshair_style(null)
	player.sword.guard.up = true
	var guard_slow: bool = is_equal_approx(player.max_ground_speed(), player.run_speed * player.sword.st.guard_move_mult)
	player.sword.guard.up = false
	ars.set_weapon(W.slot_of(&"rifle"))
	await _frames(2)
	_check("holder: aiming and guarding are each weapon's own answer (view, speed, scope); put away mid-aim, the zoom fades out; nothing reads gun numbers off the sword",
		aimed_ok and fading < 1.0 and fading > aimed_fov - 0.001 and faded and sword_cross and guard_slow and ars.held_stats() != null,
		[aimed_ok, aimed_fov, fading, faded, sword_cross, guard_slow])


# Weapons are their actions (weapons_plan 14f B, D; docs/weapons.md "Actions"): each file lists
# them (button, word, trigger, delivery, cost) and the game does what they say: how the trigger
# fires, whether it costs a magazine (and R reloads), what right mouse does, the key list's words.
func _action_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var WA = load("res://scripts/weapons/weapon_action.gd")
	var ars = player.arsenal
	var gun = player.gun
	var hud = get_first_node_in_group("hud")
	var rifle: int = W.slot_of(&"rifle")
	var rd = W.def(rifle)
	var kept: Array = rd.actions.duplicate()
	ars.set_weapon(rifle)
	gun.refill_magazines()
	await _frames(2)
	await _hitstop_over()
	# Press trigger: held, it fires once.
	var press = rd.actions[0].duplicate()
	press.trigger = WA.Trigger.PRESS
	var free = rd.actions[0].duplicate()
	free.cost = WA.Cost.NONE
	rd.actions.assign([press, kept[1]])
	var shots := [0]
	var on_fired := func() -> void: shots[0] += 1
	gun.fired.connect(on_fired)
	gun.trigger_held = true
	await _frames(30)
	gun.trigger_held = false
	await _frames(10)
	var once: bool = shots[0] == 1
	# Hold repeats (the file as it is): held, it keeps firing.
	rd.actions.assign(kept)
	shots[0] = 0
	gun.trigger_held = true
	await _frames(30)
	gun.trigger_held = false
	await _frames(10)
	var repeats: bool = shots[0] >= 3
	# No cost: no magazine, no "R reload" on the key list.
	gun.refill_magazines()
	rd.actions.assign([free, kept[1]])
	var mag0: int = gun.ammo
	gun.trigger_held = true
	await _frames(20)
	gun.trigger_held = false
	await _frames(5)
	var free_ok: bool = not gun.has_magazine() and not player.ammo.uses(rifle)
	var no_mag_spent: bool = gun.ammo >= mag0
	# No action on right mouse: it says nothing and doesn't aim.
	rd.actions.assign([kept[0]])
	var no_alt: bool = (hud == null or hud.key_hints._alt_word(rd) == "") and not player.buttons.held(gun, &"aim")
	rd.actions.assign(kept)
	gun.fired.disconnect(on_fired)
	# The rail charges because its shot's trigger is Charge.
	var rail = W.def(W.slot_of(&"rail"))
	var charge_ok: bool = rail.action(&"fire").trigger == WA.Trigger.CHARGE and rd.action(&"fire").trigger == WA.Trigger.HOLD_REPEATS
	gun.refill_magazines()
	await _frames(20)
	_check("actions: every weapon is its actions (a file each: button, word, trigger, delivery, cost); the trigger says how it fires (press: once; hold: repeats), the cost whether it spends a magazine, right mouse does what its action says",
		once and repeats and free_ok and no_mag_spent and no_alt and charge_ok,
		[once, repeats, free_ok, no_mag_spent, no_alt, charge_ok])


## The weapon test range (scenes/levels/weapon_range.tscn, docs/weapons.md "The test range"):
## targets that never fight back and never go down, each showing what your hits did.
func _range_checks(player) -> void:
	var C = _combat()   # (loaded: it uses autoloads, and tests compile before them)
	var at := Vector3(300, 700, 0)   # (out of the way of the scene's own level)
	var lvl = load("res://scenes/levels/weapon_range.tscn").instantiate()
	lvl.position = at
	root.add_child(lvl)
	await _frames(3)
	var targets: Array = lvl.find_children("*", "RangeTarget", true, false)
	var lanes: Array = lvl.get_node("Lanes").get_children()
	var still := true
	for t in targets:
		still = still and t.dummy != null and not t.dummy.brain_on
	_check("range: the level has its targets (6 distance lanes, a group of 4, heavy, light, 2 in water), all still (no fighting back)",
		targets.size() == 14 and lanes.size() == 6 and still and Modes.id_for_key("range") == 14, [targets.size(), lanes.size(), still])

	# Hits: each one shows; enough of them say how long they took to take out a player's health;
	# the target never goes down.
	var t0 = lvl.get_node("Lanes/At10")
	var d0 = t0.dummy
	var hits := 0
	for i in 30:
		var h = C.hit_info(&"hit", 40.0, C.center(d0))
		h.tags = PackedStringArray(["bullet"])
		d0.receive_hit(h)
		hits += 1
		await physics_frame
	var n: Dictionary = t0.numbers()
	_check("range: a target shows each hit (damage, what it was), its damage per second, how long your hits took to take out 100, and never goes down",
		n.last.contains("bullet") and n.dps > 0.0 and n.took >= 0.0 and n.took < 1.0 and not d0.health.is_dead and d0.health.health > d0.health.max_health * 0.5 \
		and t0._text.text.contains("dps") and t0._text.text.contains("takes out"), [n, d0.health.is_dead])

	# A real shot: your rifle at the 25 m lane's target, from 10 m; its line shows the bullet.
	var t1 = lvl.get_node("Lanes/At25")
	var W = load("res://scripts/weapons/weapons.gd")
	player.arsenal.set_weapon(W.slot_of(&"rifle"))
	player.gun.refill_magazines()
	_put(player, t1.global_position + Vector3(0, 0.1, 10))
	await _hitstop_over()
	for attempt in 4:
		_aim_at(player, t1.dummy.global_position + Vector3.UP * 1.0)
		await _frames(2)
		player.gun._cooldown = 0.0
		player.gun.trigger_held = true
		await _frames(1)
		player.gun.trigger_held = false
		await _frames(4)
		if t1.numbers().last != "":
			break
	_check("range: your rifle's shot lands on a target and its line says what the hit was (a bullet)", t1.numbers().last.contains("bullet"), t1.numbers())

	# Weight: a push moves the light one, not the heavy one (it says so).
	var heavy = lvl.get_node("Heavy")
	var light = lvl.get_node("Light")
	for t in [heavy, light]:
		var p = C.hit_info(&"hit", 5.0, C.center(t.dummy))
		p.push = 8.0
		p.from_dir = Vector3(0, 0, -1)
		t.dummy.receive_hit(p)
	await _frames(2)
	_check("range: the heavy target is too heavy to move (its line says so), the light one is pushed",
		heavy.numbers().last.contains("too heavy") and light.numbers().last.contains("moved"), [heavy.numbers().last, light.numbers().last])

	# Water: the targets standing in it get wet, and the readout lists it.
	var wa = lvl.get_node("InWaterA")
	var wet := false
	for i in 120:
		await physics_frame
		if wa.dummy.conditions.has_id(&"wet"):
			wet = true
			break
	await _frames(2)
	_check("range: targets in the water get wet, and their readout shows it", wet and wa._text.text.to_lower().contains("wet"), [wet, wa._text.text])

	# Quiet for a while: it starts over and goes back to its spot.
	t0.rest_after = 0.05
	light.rest_after = 0.05
	for i in 30:
		await physics_frame
	_check("range: after a quiet moment a target starts over (numbers cleared) and goes back to its spot",
		t0.numbers().last == "" and t0.numbers().took < 0.0 and light.dummy.global_position.distance_to(light.global_position) < 0.35,
		[t0.numbers(), light.dummy.global_position.distance_to(light.global_position)])
	lvl.queue_free()
	await _frames(2)


## The fire bow and the bomb launcher (weapons_plan 14g step 6, docs/weapons.md "Arcing shots"):
## guns whose shot action flies a shot file. A bow's draw sets how fast and hard the arrow goes;
## the arrow sets what it hits burning and leaves fire; a bomb hops off walls, losing speed; your
## own blast throws you (free); one click, one bomb; the landing ring sits where the arc lands
## and walks out as you draw.
func _launcher_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var ars = player.arsenal
	var gun = player.gun
	var bow: int = W.slot_of(&"fire_bow")
	var bomb: int = W.slot_of(&"bomb_launcher")
	var at := Vector3(600, 0, 600)
	var floor_box := _test_box(at + Vector3(0, -0.5, -20), Vector3(60, 1, 80))
	var shots := func() -> Array: return get_nodes_in_group("shots").filter(func(k) -> bool: return k.yours and not k.cosmetic)
	_put(player, at)
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _hold_weapon(player, bow)
	gun.refill_magazines()
	await _frames(3)
	# The draw: a tap lobs it slow and weak, a full draw sends it fast and hard; each costs an arrow.
	var loosed := func(hold_frames: int) -> Array:
		gun._cooldown = 0.0
		var before: Array = shots.call()
		gun.trigger_held = true
		for i in hold_frames:
			await physics_frame
		var drawn: float = gun.charge
		gun.trigger_held = false
		await _frames(2)
		var made: Array = shots.call().filter(func(k) -> bool: return not before.has(k))
		return [drawn, made[0].velocity.length() if made.size() == 1 else -1.0, made[0].damage if made.size() == 1 else -1.0, made.size()]
	var ammo0: int = gun.ammo
	var tap: Array = await loosed.call(3)
	await _frames(int(60.0 / gun.stats.fire_rate) + 2)
	var full: Array = await loosed.call(int(gun.stats.charge_time * 60.0) + 6)
	var arrow_file = W.def(bow).action(&"fire").shot
	_check("bow: hold to draw, let go to loose: a tap lobs it slow and weak, a full draw fast and hard (the gun's damage); each costs an arrow",
		tap[3] == 1 and full[3] == 1 and full[0] >= 1.0 and tap[0] < 0.3 and full[1] > tap[1] * 1.8 and absf(full[1] - arrow_file.speed) < 2.0 \
		and absf(full[2] - gun.stats.damage) < 0.5 and tap[2] < full[2] * 0.6 and gun.ammo == ammo0 - 2, [tap, full, gun.ammo, ammo0])
	for k in shots.call():
		k.queue_free()
	await _frames(2)
	# A full draw on an enemy: it lands (the bow's weapon event), sets it burning, leaves fire.
	var dm = _spawn_fighter(at + Vector3(0, 0, -12), {"max_health": 100000.0})
	await _frames(3)
	var landed := []
	var on_landed := func(d, a, _r) -> void: landed.append([d.id, a])
	ars.landed.connect(on_landed)
	var fires0: int = get_nodes_in_group("projectiles_left").size()
	for attempt in 3:
		_aim_at(player, dm.global_position + Vector3.UP * 1.3)
		await _frames(2)
		await loosed.call(int(gun.stats.charge_time * 60.0) + 6)
		for i in 40:
			await physics_frame
			if not landed.is_empty():
				break
		if not landed.is_empty():
			break
	await _frames(3)
	ars.landed.disconnect(on_landed)
	var burning: bool = dm.conditions.has_id(&"burning") or float(dm.conditions.meters.get(load("res://resources/conditions/burning.tres"), 0.0)) > 0.0
	_check("bow: an arrow on an enemy lands as the bow's hit, sets it burning and leaves fire on the floor",
		landed.has([&"fire_bow", &"fire"]) and burning and get_nodes_in_group("projectiles_left").size() > fires0, [landed, burning])
	dm.queue_free()
	for n in get_nodes_in_group("projectiles_left"):
		n.queue_free()
	# The landing ring: on the floor ahead while you hold the bow, nearer while a tap is drawn than
	# for a full draw; none with the rifle (its shot doesn't drop).
	player.rotation.y = 0.0
	player.head.rotation.x = deg_to_rad(-5.0)   # (a little down: both arcs land on the test floor)
	await _frames(3)
	var lm = player.landing_marker
	var full_at: Vector3 = lm.landing
	var full_shown: bool = lm.shown and absf(full_at.y - at.y) < 0.2 and full_at.z < at.z - 10.0
	gun._cooldown = 0.0
	gun.trigger_held = true
	await _frames(4)
	var drawing: bool = gun.charging and gun.charge < 0.4
	var tap_at: Vector3 = lm.landing
	gun.trigger_held = false
	await _frames(3)
	for k in shots.call():
		k.queue_free()
	# A full draw comes down where the ring stood; up against a wall, the ring is on this side of it.
	await _frames(2)
	gun.refill_magazines()
	gun._cooldown = 0.0
	gun.trigger_held = true
	await _frames(int(gun.stats.charge_time * 60.0) + 6)
	var ring_at: Vector3 = lm.landing
	gun.trigger_held = false
	await _frames(1)
	var arrows: Array = shots.call()
	var arrow_at := Vector3.INF
	for i in 240:
		if arrows.size() != 1 or not is_instance_valid(arrows[0]) or arrows[0].is_queued_for_deletion():
			break
		arrow_at = arrows[0].global_position
		await physics_frame
	for k in shots.call():
		k.queue_free()
	var near_wall := _test_box(player.camera.global_position + Vector3(0, 0, -0.7), Vector3(6, 6, 0.4))   # (its face is 0.5 m from your eyes, an arrow starts 0.6 m ahead)
	await _frames(3)
	var on_wall: bool = lm.shown and absf(lm.landing.z - (player.camera.global_position.z - 0.5)) < 0.05
	var wall_at: Vector3 = lm.landing
	near_wall.queue_free()
	await _frames(2)
	_check("landing ring: a full draw's arrow comes down in it; right up against a wall it's on the wall, not behind it",
		ring_at.z < at.z - 10.0 and arrow_at.distance_to(ring_at) < 2.0 and on_wall, [ring_at, arrow_at, on_wall, wall_at, player.camera.global_position])
	await _hold_weapon(player, W.slot_of(&"rifle"))
	await _frames(2)
	_check("landing ring: where the arc lands, on the floor ahead; a tap's lands nearer than a full draw's; none for a gun whose shot doesn't drop",
		full_shown and drawing and tap_at.z > full_at.z + 3.0 and not lm.shown and not lm.visible, [full_shown, drawing, full_at, tap_at, lm.shown])
	# A bomb: one click, one bomb (holding doesn't repeat); off a wall it hops back, slower.
	await _hold_weapon(player, bomb)
	gun.refill_magazines()
	var wall := _test_box(at + Vector3(0, 1.5, -6), Vector3(10, 3, 0.4))
	player.head.rotation.x = 0.0
	await _frames(2)
	var before: Array = shots.call()
	var fired := [0]
	var on_used := func(d, _a) -> void:
		if d.id == &"bomb_launcher":
			fired[0] += 1
	ars.used.connect(on_used)
	gun._cooldown = 0.0
	gun.trigger_held = true
	await _frames(2)
	var bombs: Array = shots.call().filter(func(k) -> bool: return not before.has(k))
	var b0: float = bombs[0].velocity.length() if bombs.size() == 1 else 0.0
	var hopped := false
	var slower := false
	for i in 30:
		await physics_frame
		if bombs.size() == 1 and is_instance_valid(bombs[0]) and bombs[0]._bounced > 0:
			hopped = true
			slower = bombs[0].velocity.length() < b0 * 0.8 and bombs[0].velocity.z > 0.0
			break
	await _frames(int(60.0 / gun.stats.fire_rate) * 2)   # (still holding: no second bomb)
	gun.trigger_held = false
	ars.used.disconnect(on_used)
	_check("bombs: one click, one bomb (holding the trigger doesn't repeat); off a wall it hops back, slower",
		bombs.size() == 1 and fired[0] == 1 and hopped and slower, [bombs.size(), fired[0], hopped, slower])
	wall.queue_free()
	for k in shots.call():
		k.queue_free()
	# Your own blast at your feet (an arrow: a bomb would hop away first): it throws you up (a
	# blast jump) and doesn't hurt you.
	_put(player, at)
	await _frames(10)
	await _hitstop_over()
	var jump_h: float = player.jump_velocity * player.jump_velocity / (2.0 * player.gravity)
	var hp: float = player.health
	var y0: float = player.global_position.y
	var adef = W.def(bow)
	var blasts := []
	var on_blast := func(p: Vector3) -> void: blasts.append(p)
	player.own_blasted.connect(on_blast)
	load("res://scripts/projectiles/shot.gd").fire_yours(adef.action(&"fire").shot, player, adef, player.global_position + Vector3(0, 0.6, 0), Vector3.DOWN)
	var top := y0
	for i in 60:
		await physics_frame
		top = maxf(top, player.global_position.y)
	player.own_blasted.disconnect(on_blast)
	_check("blasts: your own blast at your feet (an arrow) throws you up (a blast jump), free: no damage", blasts.size() == 1 and top - y0 > 2.0 * jump_h and player.health == hp,
		[blasts.size(), top - y0, jump_h, player.health, hp])
	await _hold_weapon(player, W.slot_of(&"rifle"))
	gun.refill_magazines()
	floor_box.queue_free()
	player.respawn()
	await _frames(5)


## Swung weapons (the hammer, the whip; the Swinger, docs/weapons.md "Swung weapons"): clicks play
## the combo in order and start over after a pause; each swing lands once on what it hits; a held
## right mouse charges the uppercut, which launches, and a click right after it is the overhead,
## which spikes what's in the air; the whip's lash builds a shock, its pull brings a light enemy
## in and takes you to a heavy one; friends online are told each swing and play it.
func _swung_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var sw = player.swinger
	var hammer: int = W.slot_of(&"hammer")
	var whip: int = W.slot_of(&"plasma_whip")
	var at := Vector3(-600, 0, 600)
	var floor_box := _test_box(at + Vector3(0, -0.5, -10), Vector3(40, 1, 40))
	var inv: bool = player.invulnerable
	player.invulnerable = true
	_put(player, at)
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _hold_weapon(player, hammer)
	await _frames(3)
	var named := {}   # (what every swing that landed below said it was: weapon/action)
	var dummy := func(dist: float, weight := 1.0):
		var dm = _spawn_fighter(at + Vector3(0, 0, -dist), {"max_health": 100000.0, "weight": weight, "tier": 0})   # (tier 0, a normal enemy: the test dummy is boss-tier, its meters 2.5 times as big)
		dm.hit_taken.connect(func(h, _r) -> void:
			if h.kind == &"punch":
				named["%s/%s" % [h.weapon.id if h.weapon != null else &"", h.action]] = true)
		return dm
	var tap := func(id: StringName) -> void:
		sw.held_by_code[id] = true
		await physics_frame
		sw.held_by_code[id] = false
		await physics_frame
	var until := func(cond: Callable, cap := 400) -> bool:
		for i in cap:
			if cond.call():
				return true
			await physics_frame
		return false
	var seen := []
	var on_swung := func(_slot: int, id: StringName) -> void:   # (swings only: not "charge" or back to rest)
		if id != &"" and id != &"charge":
			seen.append(id)
	sw.swung.connect(on_swung)
	# The combo: three clicks (each during the swing before) play side, back, overhead; each lands
	# once on the dummy; after a pause the next click starts over.
	var dm = dummy.call(1.8)
	await _frames(3)
	var hits0: int = sw.hits_landed
	await tap.call(&"fire")
	await until.call(func() -> bool: return sw.stage >= sw.Stage.STRIKE)
	await tap.call(&"fire")
	await until.call(func() -> bool: return sw.swing != null and sw.swing.id == &"hammer_swing_b")
	await tap.call(&"fire")
	await until.call(func() -> bool: return sw.swing == null)
	await until.call(func() -> bool: return sw._combo_t <= 0.0)
	await _hitstop_over()
	await tap.call(&"fire")
	await until.call(func() -> bool: return sw.swing == null)
	var combo_hits: int = sw.hits_landed - hits0
	_check("hammer: clicks play its combo in order (side, back, overhead), each swing lands once; after a pause it starts over",
		seen == [&"hammer_swing_a", &"hammer_swing_b", &"hammer_overhead", &"hammer_swing_a"] and combo_hits == 4, [seen, combo_hits])
	# Charge: hold right mouse to wind up (you slow down), let go: the uppercut launches it; a click
	# right after is the overhead, which spikes it (in the air: slam).
	seen.clear()
	dm.queue_free()
	await _hitstop_over()
	dm = dummy.call(1.8)
	await _frames(3)
	var reacted := []
	dm.conditions.reacted.connect(func(r) -> void: reacted.append(r.id))
	sw.held_by_code[&"uppercut"] = true
	await _frames(int(player.arsenal.def().melee.charge_time * 60.0) + 6)
	var wound: bool = sw.charging and sw.charge >= 1.0 and sw.move_mult() < 1.0 and sw.swing == null
	sw.held_by_code[&"uppercut"] = false
	await until.call(func() -> bool: return dm.conditions.has_id(&"launched"), 60)
	var launched: bool = dm.conditions.has_id(&"launched")
	await tap.call(&"fire")
	await until.call(func() -> bool: return not reacted.is_empty() or sw.swing == null, 120)
	await until.call(func() -> bool: return sw.swing == null)
	_check("hammer: hold right mouse to wind up (slower on your feet), let go: the uppercut launches; a click right after is the overhead, spiking it",
		wound and launched and seen == [&"hammer_uppercut", &"hammer_overhead"] and reacted.has(&"spike"), [wound, launched, seen, reacted])
	dm.queue_free()
	# A quick tap of right mouse: a weaker uppercut (charge_min of the damage).
	await _hitstop_over()
	_put(player, at)   # (the uppercut and overhead stepped you forward: back to the start, facing the dummy's spot)
	player.rotation.y = 0.0
	dm = dummy.call(1.8)
	await _frames(3)
	await until.call(func() -> bool: return sw.swing == null and not sw.charging and player.can_fire())   # (free to swing: a busy run could tap mid-hitstop)
	var h0: float = dm.health.health
	seen.clear()
	var tap_hits0: int = sw.hits_landed
	await tap.call(&"uppercut")
	await until.call(func() -> bool: return sw.swing == null)
	var tap_dmg: float = h0 - dm.health.health
	var full_dmg: float = 40.0 * player.swinger.held().damage_mult
	_check("hammer: a tapped uppercut hits for less than a charged one", tap_dmg > 0.0 and tap_dmg < full_dmg * 0.6, [tap_dmg, full_dmg, seen, sw.hits_landed - tap_hits0, dm.global_position - player.global_position, Engine.get_frames_per_second()])
	dm.queue_free()
	# The whip: lashes build a shock (a few in a row jolt it); 8 m away is in reach.
	await _hold_weapon(player, whip)
	await _hitstop_over()
	dm = dummy.call(7.0)
	await _frames(3)
	for i in 6:
		await tap.call(&"fire")
		await until.call(func() -> bool: return sw.swing == null or sw._chained, 60)
	await until.call(func() -> bool: return sw.swing == null)
	var shocked: bool = dm.conditions.has_id(&"shocked")
	_check("whip: lashes reach 7 m and build a shock: a few in a row jolt it", shocked and sw.hits_landed > hits0, [shocked])
	dm.queue_free()
	# Its pull: a light enemy comes to you; a heavy one doesn't, it takes you to it.
	await _frames(int(1.3 * 60.0))
	dm = dummy.call(6.0, 0.3)   # (light: a pull throws it hardest)
	dm.global_position.x += 0.8   # (a little to the side: nothing of yours stops it, only the pull)
	var d_start: Vector3 = dm.global_position
	await _frames(3)
	await tap.call(&"pull")
	var came: bool = await until.call(func() -> bool: return dm.global_position.distance_to(player.global_position) < 4.5, 90)
	await until.call(func() -> bool: return sw.swing == null)
	await _frames(60)   # (settled: a pull stops it in front of you, never past)
	var in_front: bool = dm.global_position.z < player.global_position.z - 0.8 and d_start.distance_to(dm.global_position) < 6.0
	dm.queue_free()
	_put(player, at)
	await _frames(3)
	var heavy = dummy.call(6.0, 50.0)
	await _frames(3)
	var p0: Vector3 = player.global_position
	await tap.call(&"pull")
	var went: bool = await until.call(func() -> bool: return player.velocity.z < -8.0, 60)
	await until.call(func() -> bool: return sw.swing == null)
	var heavy_still: bool = heavy.global_position.distance_to(at + Vector3(0, 0, -6)) < 0.5
	_check("whip: its pull brings an enemy to you (stopping in front, never past); a heavy one stays, and you are pulled to it",
		came and in_front and went and heavy_still and player.global_position.z < p0.z - 1.0, [came, in_front, went, heavy_still, player.global_position - p0, d_start - at, Engine.get_frames_per_second()])
	heavy.queue_free()
	var net = root.get_node("Net")
	_put(player, at)   # (the heavy pull flew you to it: back to the start)
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _frames(3)
	# The real buttons: with the hammer, left mouse is its swing and right mouse its uppercut (the gun
	# doesn't aim); with the whip, right mouse is its pull. (Headless can't capture the mouse, so
	# this asks the routing; a windowed run clicked for real.)
	await _hold_weapon(player, hammer)
	Input.action_press("aim")
	await _frames(2)
	var rmb_h: bool = player.buttons.held(sw, &"uppercut") and not player.buttons.held(player.gun, &"aim") and not player.buttons.aiming()
	Input.action_release("aim")
	Input.action_press("fire")
	await _frames(2)
	var lmb_h: bool = player.buttons.held(sw, &"fire") and not player.buttons.held(player.gun, &"fire") and not player.buttons.held(player.sword, &"slash")
	Input.action_release("fire")
	await _hold_weapon(player, whip)
	Input.action_press("aim")
	await _frames(2)
	var rmb_w: bool = player.buttons.held(sw, &"pull") and not player.buttons.held(sw, &"uppercut")
	Input.action_release("aim")
	await _frames(2)
	# The Lab: each has its own section editing your copy of its numbers (damage counts at once).
	var lab = root.get_node("Lab")
	var lab_ok: bool = lab.has_section("Hammer") and lab.has_section("Plasma whip") \
		and (lab.find_section("Hammer").objects as Array).has(sw.stats_of(hammer)) and (lab.find_section("Plasma whip").objects as Array).has(sw.stats_of(whip))
	dm = dummy.call(6.0)
	await _frames(3)
	var hw0: float = dm.health.health
	sw.stats_of(whip).damage_mult = 2.0
	await tap.call(&"fire")
	await until.call(func() -> bool: return sw.swing == null)
	sw.stats_of(whip).damage_mult = 1.0
	var doubled: bool = absf((hw0 - dm.health.health) - 14.0) < 0.02
	_check("swung weapons: left mouse swings, right mouse is their second move (the gun doesn't aim); each has a Lab section editing your copy (whip damage x2: 14 a lash)",
		rmb_h and lmb_h and rmb_w and lab_ok and doubled, [rmb_h, lmb_h, rmb_w, lab_ok, hw0 - dm.health.health])
	# A wall between: the lash doesn't reach through it.
	var wall := _test_box(at + Vector3(0, 1.5, -3.0), Vector3(6, 3, 0.4))
	await _frames(3)
	var eye_z: float = player.camera.global_position.z
	var hb0: int = sw.hits_landed
	await tap.call(&"fire")
	await until.call(func() -> bool: return sw.swing == null)
	var walled: bool = sw.hits_landed == hb0
	_check("swung weapons: a wall between stops the lash (no hit through it)", walled and eye_z > at.z - 1.0, [sw.hits_landed - hb0, eye_z - at.z])
	wall.queue_free()
	dm.queue_free()
	# Switching away mid-swing ends it (no hit lands after, you move at full speed); switching away
	# while winding up drops the charge (letting go later swings nothing).
	await _hold_weapon(player, hammer)
	await _hitstop_over()
	dm = dummy.call(1.8)
	await _frames(3)
	var hs0: int = sw.hits_landed
	await tap.call(&"fire")
	player.arsenal.switch_to(W.slot_of(&"rifle"))
	await _frames(int(player.arsenal.swap_time * 60.0) + 30)
	var cut_off: bool = sw.swing == null and sw.hits_landed == hs0 and sw.move_mult() == 1.0 and sw._live.is_empty()
	await _hold_weapon(player, hammer)
	sw.held_by_code[&"uppercut"] = true
	await _frames(20)
	var was_charging: bool = sw.charging
	player.arsenal.switch_to(W.slot_of(&"rifle"))
	await _frames(int(player.arsenal.swap_time * 60.0) + 4)
	sw.held_by_code[&"uppercut"] = false
	await _frames(4)
	var dropped: bool = was_charging and not sw.charging and sw.swing == null and sw.hits_landed == hs0
	dm.queue_free()
	var words: Array = named.keys()
	words.sort()
	_check("swung weapons: every swing that lands says its weapon and which of its actions it was (what the style meter wears out, what rip it out looks for)",
		words == ["hammer/fire", "hammer/uppercut", "plasma_whip/fire", "plasma_whip/pull"], words)
	# Carrying: its Lab switch off takes it out of your weapons.
	sw.stats_of(hammer).in_loadout = false
	var out_of_hands: bool = not player.arsenal.weapons_on().has(hammer)
	sw.stats_of(hammer).in_loadout = true
	var back_in: bool = player.arsenal.weapons_on().has(hammer)
	# Online: a swing ends your spawn protection, as a shot or a sword cut does (any weapon's
	# action: the holder's `used`, which every swing tells).
	var ends_safe: bool = net.death._attack_signals(player).any(func(l) -> bool: return l[0] == player.arsenal.used)
	_check("swung weapons: switching away mid-swing ends it (no late hit, full speed), mid-wind-up drops the charge; the Lab switch takes it out of your weapons; a swing ends spawn protection online",
		cut_off and dropped and out_of_hands and back_in and ends_safe, [cut_off, dropped, out_of_hands, back_in, ends_safe])
	# Friends: each swing goes out (the swinger's net_event "move": slot, swing id; Net sends it as
	# "held"); a friend's "move" plays on the model in their copy's hand (the swinger's show_remote).
	if net.moves._player != player:   # (online it binds as you join; offline the test binds it: sending stays off)
		net.moves.bind()
	var sent := []
	var on_net := func(kind: String, args: Array) -> void: sent.append([kind, args])
	sw.net_event.connect(on_net)
	sw.swung.emit(2, &"whip_lash")
	sw.net_event.disconnect(on_net)
	var third = root.find_child("ThirdPerson", true, false)   # (his body in third person listens too)
	var heard: int = sw.net_event.get_connections().filter(func(c: Dictionary) -> bool: return third == null or (c["callable"] as Callable).get_object() != third.body).size()   # (NetMoves once, or friends would get every swing twice)
	var bound: bool = heard == 1 and sent == [["move", [2, "whip_lash"]]]
	var RP = load("res://scripts/net/remote_player.gd")
	var r = RP.new()
	root.add_child(r)
	r.global_position = at + Vector3(3, 0, 0)
	r.visible = true
	await _frames(2)
	r.weapon = whip
	net.remotes[5] = r
	net.moves.show(5, "held", ["swinger", "move", hammer, "hammer_swing_a"])   # (not what they hold: ignored, their body doesn't swing)
	var wrong_ignored: bool = r.get("_act") != "swing"
	net.moves.show(5, "held", ["swinger", "move", whip, "whip_lash"])
	net.moves.show(5, "held", ["swinger", "move", "x", 3])                     # (junk: ignored)
	net.remotes.erase(5)
	var m = r._held()
	var playing: bool = m != null and m.moves() != null and m.moves().current_animation == &"whip_lash"
	_check("whip: Net hears every swing; a friend's swing plays on the whip in their copy's hand (only what they hold, junk ignored)",
		bound and wrong_ignored and r.moves_seen == 1 and playing, [heard, sent, wrong_ignored, r.moves_seen, playing, m])
	r.queue_free()
	sw.swung.disconnect(on_swung)
	sw.held_by_code.clear()
	player.invulnerable = inv
	floor_box.queue_free()
	await _hold_weapon(player, W.slot_of(&"rifle"))


# The chainsaw (hold to keep going, heat) and the boomerang (a shot that comes back, through what
# it hits) (weapons_plan 14g step 8).
func _step8_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var sw = player.swinger
	var gun = player.gun
	var saw: int = W.slot_of(&"chainsaw")
	var boom: int = W.slot_of(&"boomerang")
	var at := Vector3(-700, 0, 700)
	var floor_box := _test_box(at + Vector3(0, -0.5, -10), Vector3(40, 1, 40))
	var inv: bool = player.invulnerable
	player.invulnerable = true
	_put(player, at)
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	var dummy := func(pos: Vector3):
		var dm = _spawn_fighter(pos, {"max_health": 100000.0, "tier": 0})
		return dm
	var until := func(cond: Callable, cap := 400) -> bool:
		for i in cap:
			if cond.call():
				return true
			await physics_frame
		return false
	var tap := func(id: StringName) -> void:
		sw.held_by_code[id] = true
		await physics_frame
		sw.held_by_code[id] = false
		await physics_frame
	await _hold_weapon(player, saw)
	await _frames(3)
	var st = sw.stats_of(saw)
	var model = sw._shown
	var pivot: Node3D = model.get_node("Pivot")
	var rest_pos: Vector3 = pivot.position
	# Held: it runs, hitting again every tenth of a second, rattling it, heating, you slower.
	var dm = dummy.call(at + Vector3(0, 0, -1.6))
	await _frames(3)
	var rattled_def = load("res://resources/conditions/rattled.tres")
	var h0: float = dm.health.health
	var n0: int = sw.hits_landed
	sw.held_by_code[&"fire"] = true
	await _frames(60)
	var running: bool = sw.swing != null and sw._holding != null and sw.move_mult() < 1.0
	var hits_1s: int = sw.hits_landed - n0
	var dmg_1s: float = h0 - dm.health.health
	var rattle: float = float(dm.conditions.meters.get(rattled_def, 0.0)) if not dm.conditions.has_id(&"rattled") else 999.0   # (how full its Rattled meter is)
	var heat_1s: float = sw.heat_of(saw)
	sw.held_by_code[&"fire"] = false
	await _frames(3)
	var stopped: bool = sw.swing == null and sw._live.is_empty() and sw.move_mult() == 1.0 and pivot.position.is_equal_approx(rest_pos)
	_check("chainsaw: held, it runs: hits again every 0.1 s (about 10 a second, 4 each), rattles, heats, slows you; let go, it stops and rests",
		running and hits_1s >= 9 and hits_1s <= 11 and absf(dmg_1s - hits_1s * 4.0) < 0.05 and rattle > 0.0 and absf(heat_1s - st.heat_per_s) < 0.05 and stopped,
		[running, hits_1s, dmg_1s, rattle, heat_1s, stopped])
	# Kept on, it rattles a normal enemy into Rattled within a few seconds.
	sw.held_by_code[&"fire"] = true
	var got_rattled: bool = await until.call(func() -> bool: return dm.conditions.has_id(&"rattled"), 60 * 4)
	# Kept on further: it overheats and stops; still held, it doesn't start again until cooled right down.
	var hot: bool = await until.call(func() -> bool: return sw.overheated(saw), 60 * 15)   # (frames, not game time: a posture break slows time for a moment)
	await _frames(2)
	var stops_hot: bool = sw.swing == null and sw._holding == null
	var label_hot: String = sw.readout(W.def(saw), null).get("label", "")
	await _frames(30)
	var stays_off: bool = sw.swing == null and sw.overheated(saw)
	var back_on: bool = await until.call(func() -> bool: return sw.swing != null, 60 * 4)
	var cooled: bool = sw.heat_of(saw) < 0.05
	sw.held_by_code[&"fire"] = false
	await _frames(3)
	_check("chainsaw: kept on, it rattles a normal enemy; then overheats and stops (the readout says so); held, it waits until cooled right down, then runs again",
		got_rattled and hot and stops_hot and label_hot == "overheated" and stays_off and back_on and cooled, [got_rattled, hot, stops_hot, label_hot, stays_off, back_on, cooled])
	# The rip (right mouse): one big hit, heating it in one go; ignored while it runs or overheated.
	await _hitstop_over()
	await _frames(int(1.0 / st.cool_per_s * 60.0) + 10)
	var hr0: float = dm.health.health
	var heat0: float = sw.heat_of(saw)
	await tap.call(&"rip")
	var rip_heat: float = sw.heat_of(saw) - heat0   # (right as it starts: it cools while the rip plays)
	await until.call(func() -> bool: return sw.swing == null)
	var rip_dmg: float = hr0 - dm.health.health
	sw.held_by_code[&"fire"] = true
	await _frames(10)
	await tap.call(&"rip")
	var rip_while_cut: bool = sw.swing != null and sw.swing.id == &"chainsaw_cut" and sw._queued == null   # (dropped, not saved for later)
	sw.held_by_code[&"fire"] = false
	await _frames(3)
	sw._heat[saw] = 1.0
	sw._overheated[saw] = true
	await tap.call(&"rip")
	var rip_hot: bool = sw.swing == null
	sw._heat[saw] = 0.0
	sw._overheated.erase(saw)
	_check("chainsaw: right mouse rips: one hit of 15, a third of its heat at once; not while it runs, not overheated",
		absf(rip_dmg - 15.0) < 0.02 and rip_heat > 0.25 and rip_heat <= 0.3 and rip_while_cut and rip_hot, [rip_dmg, rip_heat, rip_while_cut, rip_hot])
	# Switching away mid-cut ends it: no hit after, no heat after.
	sw.held_by_code[&"fire"] = true
	await _frames(10)
	var hs: float = sw.heat_of(saw)
	player.arsenal.switch_to(W.slot_of(&"rifle"))
	await physics_frame
	var ns0: int = sw.hits_landed
	await _frames(int(player.arsenal.swap_time * 60.0) + 24)
	var switched_off: bool = sw.swing == null and sw._holding == null and sw.hits_landed == ns0 and sw.heat_of(saw) < hs
	sw.held_by_code[&"fire"] = false
	_check("chainsaw: switching away while it runs stops it: no hit after, it cools", switched_off, [sw.swing, sw._holding, sw.hits_landed - ns0, hs, sw.heat_of(saw)])
	dm.queue_free()
	# Friends: its cut plays (looping) on their model, "" puts it back to rest; a wind-up doesn't swing their arm.
	var net = root.get_node("Net")
	var RP = load("res://scripts/net/remote_player.gd")
	var r = RP.new()
	root.add_child(r)
	r.global_position = at + Vector3(3, 0, 0)
	r.visible = true
	await _frames(2)
	r.weapon = saw
	net.remotes[6] = r
	net.moves.show(6, "held", ["swinger", "move", saw, "chainsaw_cut"])
	await _frames(20)
	var fm = r._held()
	var f_loop: bool = fm != null and fm.moves().current_animation == &"chainsaw_cut" and fm.moves().is_playing()
	net.moves.show(6, "held", ["swinger", "move", saw, ""])
	await _frames(2)
	var f_rest: bool = fm != null and not fm.moves().is_playing() and (fm.get_node("Pivot") as Node3D).position.is_equal_approx(rest_pos)
	r.set("_act", "")
	net.moves.show(6, "held", ["swinger", "move", saw, "charge"])
	var f_no_arm: bool = r.get("_act") != "swing"
	_check("chainsaw: a friend's cut runs on the saw in their hand until they let go (back to rest); a wind-up doesn't swing their arm",
		f_loop and f_rest and f_no_arm, [f_loop, f_rest, f_no_arm])
	# The boomerang: thrown, it goes out ~15 m, turns, comes back and is caught; it goes through what
	# it hits: two in a line each take a hit going out and one coming back. Out, your hand is empty
	# and it can't be thrown again; caught, it can.
	_put(player, at)
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _hold_weapon(player, boom)
	await _frames(3)
	var a1 = dummy.call(at + Vector3(0, 0, -5))
	var a2 = dummy.call(at + Vector3(0, 0, -9))
	await _frames(3)
	_aim_at(player, at + Vector3(0, 1.1, -12))
	await _frames(2)
	var hits := {a1: [], a2: []}   # (each hit on it: out or back; parts can multiply damage, so hits are counted)
	a1.hit_taken.connect(func(_h, _r) -> void: hits[a1].append(gun.thrown().coming_back if gun.thrown() != null else null))
	a2.hit_taken.connect(func(_h, _r) -> void: hits[a2].append(gun.thrown().coming_back if gun.thrown() != null else null))
	var ends := []   # (how it ended: caught, and how far from your eyes)
	var watch_end := func(k) -> void:
		k.tree_exiting.connect(func() -> void: ends.append([k.caught, k.global_position.distance_to(player.camera.global_position)]))
	gun.trigger_held = true
	await physics_frame
	gun.trigger_held = false
	await _frames(2)
	var ks = gun.thrown()
	if ks != null:
		watch_end.call(ks)
	var hand_empty: bool = ks != null and not gun.view._shown.get_node("Thrown").visible
	var far := 0.0
	var start: Vector3 = player.camera.global_position
	var second_blocked := true
	for i in 60 * 4:
		if not is_instance_valid(ks) or ks.is_queued_for_deletion():
			break
		far = maxf(far, start.distance_to(ks.global_position))
		if i == 20:
			gun.trigger_held = true
		if i == 21:
			gun.trigger_held = false
			second_blocked = gun.thrown() == ks and root.get_tree().get_nodes_in_group("shots").filter(func(k) -> bool: return k.yours).size() == 1
		await physics_frame
	var caught_ok: bool = ends.size() == 1 and ends[0][0] and ends[0][1] < 2.5
	await _frames(3)
	var hand_back: bool = gun.view._shown.get_node("Thrown").visible and gun.thrown() == null
	var dA: Array = hits[a1]
	var dB: Array = hits[a2]
	_check("boomerang: thrown, it flies ~15 m, comes back and is caught; through both in a line, each hit once going out and once coming back; out, your hand is empty and it can't be thrown again",
		far > 12.0 and far < 20.0 and caught_ok and dA == [false, true] and dB == [false, true] and hand_empty and hand_back and second_blocked,
		[far, ends, dA, dB, hand_empty, hand_back, second_blocked])
	a1.queue_free()
	a2.queue_free()
	await _frames(2)
	# Called back (right mouse): it turns round at once; a wall in the way turns it back too.
	gun.trigger_held = true
	await physics_frame
	gun.trigger_held = false
	await _frames(8)
	ks = gun.thrown()
	var out_d: float = start.distance_to(ks.global_position) if ks != null else -1.0
	var recalled: bool = gun.recall()
	var turned: bool = ks != null and ks.coming_back
	await until.call(func() -> bool: return gun.thrown() == null, 240)
	var back_quick: bool = gun.thrown() == null and out_d < 8.0
	var wall := _test_box(at + Vector3(0, 1.5, -4.0), Vector3(6, 3, 0.4))
	await _frames(3)
	gun.trigger_held = true
	await physics_frame
	gun.trigger_held = false
	await until.call(func() -> bool: return gun.thrown() != null, 60)   # (a quick catch can still be in its throw cooldown: the click waits for it)
	ks = gun.thrown()
	ends.clear()
	if ks != null:
		watch_end.call(ks)
	var wall_far := 0.0
	var wall_turn := false
	for i in 60 * 3:
		if not is_instance_valid(ks) or ks.is_queued_for_deletion():
			break
		wall_far = maxf(wall_far, start.distance_to(ks.global_position))
		wall_turn = wall_turn or ks.coming_back
		await physics_frame
	await _frames(2)
	var wall_caught: bool = ends.size() == 1 and ends[0][0] and ends[0][1] < 2.5
	wall.queue_free()
	# Right mouse with the boomerang is its call-back (the gun doesn't aim).
	Input.action_press("aim")
	await _frames(2)
	var rmb: bool = player.buttons.held(gun, &"recall") and not player.buttons.aiming()
	Input.action_release("aim")
	_check("boomerang: right mouse calls it back (it turns at once, back sooner); a wall turns it back too, and it's still caught",
		recalled and turned and back_quick and wall_turn and wall_far < 4.5 and wall_caught and rmb, [recalled, turned, back_quick, out_d, wall_turn, wall_far, wall_caught, rmb])
	# Friends: their throw flies here back to their figure (their hand empty meanwhile); their call-back turns it.
	r.weapon = boom
	var sd = load("res://resources/weapons/boomerang/boomerang_shot.tres")
	net.moves.show(6, "your_shot", [sd.resource_path, r.global_position + Vector3.UP * 1.4, Vector3(0, 0, -26), 1.0])
	await _frames(3)
	var copy = r.thrown
	var f_out: bool = copy != null and is_instance_valid(copy) and copy.cosmetic
	var f_end := []
	if f_out:
		copy.tree_exiting.connect(func() -> void: f_end.append([copy.caught, copy.global_position.distance_to(r.global_position + Vector3.UP * 1.2)]))
	await _frames(2)
	var hm = r._held()
	var f_empty: bool = hm != null and hm.get_node_or_null("Thrown") != null and not hm.get_node("Thrown").visible
	net.moves.show(6, "recall", [])
	var f_turn: bool = f_out and copy.coming_back
	await until.call(func() -> bool: return not f_end.is_empty(), 240)   # (not the copy itself: a lambda holding it errors once it's freed)
	await _frames(2)
	var f_caught: bool = f_end.size() == 1 and f_end[0][0] and f_end[0][1] < 2.5
	await _frames(2)
	var f_back: bool = hm != null and hm.get_node("Thrown").visible
	net.remotes.erase(6)
	r.queue_free()
	_check("boomerang: a friend's throw flies here, their hand empty until it's back; their call-back turns it, it returns to them",
		f_out and f_empty and f_turn and f_caught and f_back, [f_out, f_empty, f_turn, f_end, f_back])
	sw.held_by_code.clear()
	player.invulnerable = inv
	floor_box.queue_free()
	await _hold_weapon(player, W.slot_of(&"rifle"))


## Endless Ammo (Ammo.endless): no gun runs out or reloads, and nothing on screen counts bullets; off again: magazines.
func _endless(player, hud) -> void:
	var lab = root.get_node("Lab")
	var W = load("res://scripts/weapons/weapons.gd")
	var codex = load("res://scripts/ui/codex_data.gd")
	var gun = player.gun
	var says := func() -> bool: return gun.stats.lab_readout().contains("reload") or codex.style_book_text().contains("reload")
	await _hold_weapon(player, W.slot_of(&"rifle"))
	gun.ammo = 4
	gun.start_reload()
	await _frames(3)
	var was: Array = [gun.reloading, gun.has_magazine(), not gun.readout(gun.def(), hud).is_empty(), gun.reloads(), says.call()]
	lab.set_value("Ammo", "endless", true)
	await _frames(2)
	var stopped: bool = not gun.reloading
	var bad := []
	for id: StringName in [&"rifle", &"pistol", &"shotgun", &"sniper"]:
		var slot: int = W.slot_of(id)
		if slot < 0:
			bad.append([id, "no such gun"])
			continue
		await _hold_weapon(player, slot)
		var need: int = gun.stats.magazine_size + 3   # (more than it would hold)
		var fired := 0
		for i in need:
			gun._cooldown = 0.0
			if gun.try_fire():
				fired += 1
			await _frames(1)
		gun.press_reload()
		if fired < need or gun.reloading or gun.has_magazine() or not gun.readout(gun.def(), hud).is_empty() or gun.reloads():
			bad.append([id, fired, need, gun.reloading, gun.has_magazine()])
	_check("ammo: Endless Ammo on, four guns shoot past their magazines, R does nothing, and no count, no reload bar and no word about reloading is on screen",
		was == [true, true, true, true, true] and stopped and bad.is_empty() and not says.call(), [was, stopped, bad, says.call()])
	lab.set_value("Ammo", "endless", false)
	await _hold_weapon(player, W.slot_of(&"rifle"))
	gun._cooldown = 0.0
	var full: int = gun.ammo
	gun.try_fire()
	_check("ammo: off again, the magazine is full and a shot costs a bullet", full == gun.stats.magazine_size and gun.ammo == full - 1 and not gun.readout(gun.def(), hud).is_empty(), [full, gun.ammo])
	gun.refill_magazines()


## The AR, a war engine (2026-12-17): its pale heads pump in turn with the bullets, its prongs flick, it throws out its
## own shell; its heat is the gun's: the pipes go red hot, the screen counts the bullets left before it overheats, and
## it cools once you stop. With the grenade picked for right mouse, its tube's lights say when the next one is ready.
func _rifle_look(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var lab = root.get_node("Lab")
	lab.set_value("Ammo", "endless", true)
	var gun = player.gun
	await _hold_weapon(player, W.slot_of(&"rifle"))
	await _frames(5)
	var m = gun.view._shown
	await _until(func() -> bool: return gun.heat() <= 0.0 and not gun.overheated_now(), 600)   # (still hot from the tests before it)
	await _frames(2)
	var dim: float = m._embers.get_instance_shader_parameter(&"life")
	var shut: float = m.get_node("Claw1/Bone").rotation.x
	var cold: Array = [gun.heat(), m._screen.get_instance_shader_parameter(&"number")]
	var rests: Array = m._heads.map(func(h) -> Vector3: return h.position)
	var shots := [0]
	var count := func() -> void: shots[0] += 1
	gun.fired.connect(count)
	gun.trigger_held = true
	var flick := 0.0
	var pumped := [0.0, 0.0, 0.0, 0.0]
	for i in 100:
		await physics_frame
		flick = maxf(flick, m.get_node("Claw1/Bone").rotation.x)
		for k in m._heads.size():
			pumped[k] = maxf(pumped[k], m._heads[k].position.distance_to(rests[k]))
	gun.trigger_held = false
	gun.fired.disconnect(count)
	await _frames(1)
	var burning: float = m._embers.get_instance_shader_parameter(&"life")
	var shells: Array = root.get_node("Fx").shots.casings.filter(func(c) -> bool: return is_instance_valid(c))
	var own: bool = not shells.is_empty() and m.casing != null and shells.back().get_child(0).mesh == m.casing
	_check("the AR's look: its fire smouldering at rest (calm_embers 0.4), burning up as you fire, all four heads pump, its prongs flick open with the shots, and it throws out its own shell",
		m._heads.size() == 4 and dim < 0.5 and burning > dim + 0.15 and own and shut == 0.0 and flick > 0.2 and pumped.all(func(p: float) -> bool: return p > 0.02), [dim, burning, own, shut, flick, pumped])
	var hot: Array = [gun.heat(), m.heat, m.get_node("Pipes").get_instance_shader_parameter(&"inner_light"), m._screen.get_instance_shader_parameter(&"number"), shots[0]]
	await _until(func() -> bool: return gun.heat() <= 0.0, 400)
	await _frames(3)
	var after: Array = [gun.heat(), m._screen.get_instance_shader_parameter(&"number")]
	lab.set_value("Assault rifle", "right_mouse", 1)   # (the grenade)
	gun.try_second()
	await _frames(3)
	var out: float = m.get_node("Ready").get_instance_shader_parameter(&"life")
	for i in int(gun.stats.second_rest * 60.0) + 5:
		await physics_frame
	await _frames(2)
	var back: float = m.get_node("Ready").get_instance_shader_parameter(&"life")
	lab.set_value("Assault rifle", "right_mouse", null)
	_check("the AR's look: its heat is the gun's: the pipes go red hot, the screen counts the bullets left before it overheats (50 cold), it cools once you stop; its tube's lights say when the next grenade is ready",
		cold == [0.0, 50.0] and hot[0] > 0.3 and is_equal_approx(hot[0], hot[1]) and hot[2] > 0.4 and hot[3] == float(50 - hot[4]) and after == [0.0, 50.0] and out == 0.0 and back == 1.0, [cold, hot, after, out, back])
	# An Eject marker in a gun's scene: its shells fly from there; none, from the one place every gun shares.
	var port := Marker3D.new()
	port.name = "Eject"
	port.position = Vector3(0.0, 0.5, 0.0)
	var from_at := []
	for marked: bool in [false, true]:
		if marked:
			m.add_child(port)
		await _until(func() -> bool: return gun._cooldown <= 0.0, 60)
		var went: bool = gun.try_fire()
		var place: Node3D = port if marked else gun.view.eject
		from_at.append([went, root.get_node("Fx").shots.casings.back().global_position.distance_to(place.global_position)])
	var apart: float = port.global_position.distance_to(gun.view.eject.global_position)
	port.free()
	_check("a gun's shells fly from its scene's Eject marker, or from the place every gun shares when it has none",
		apart > 0.2 and from_at.all(func(e: Array) -> bool: return e[0] and e[1] < 0.01), [apart, from_at])
	lab.set_value("Ammo", "endless", null)


## The AR overheats (the user's idea, 2026-12-17: "the AR should overheat gradually, until 50 bullets"): the 50th bullet
## in a row overheats it, it can't fire for overheat_stop and is cold after; it cools by itself soon after you stop.
## Right mouse: Burn Out pours the heat out, faster, with burning bullets, for as long as the heat lasts.
func _heat_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var lab = root.get_node("Lab")
	lab.set_value("Ammo", "endless", true)
	var gun = player.gun
	var at := Vector3(-900, 600, 900)
	_test_box(at + Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	_put(player, at + Vector3(0, 0.1, 0))
	await _hold_weapon(player, W.slot_of(&"rifle"))
	await _until(func() -> bool: return gun.heat() <= 0.0 and not gun.overheated_now(), 600)
	var s = gun.stats
	var shots := [0]
	var count := func() -> void: shots[0] += 1
	gun.fired.connect(count)
	# 1. Held down: it overheats on the 50th bullet and stops.
	var hot := []
	gun.overheated.connect(func() -> void: hot.append(shots[0] + 1), CONNECT_ONE_SHOT)   # (during the 50th, before it is counted)
	gun.trigger_held = true
	await _until(func() -> bool: return gun.overheated_now(), 400)
	var at_stop: int = shots[0]
	await _frames(int(s.overheat_stop * 60.0 * 0.5))
	var none_while: bool = shots[0] == at_stop and gun.overheated_now()
	gun.trigger_held = false
	await _until(func() -> bool: return not gun.overheated_now(), 200)
	var cold_after: float = gun.heat()
	_check("AR heat: the 50th bullet in a row overheats it; it can't fire for a moment and is cold after",
		s.heat_shots == 50 and hot == [50] and at_stop == 50 and none_while and cold_after == 0.0, [s.heat_shots, hot, at_stop, none_while, cold_after])
	# 2. 20 bullets, then it waits a little and cools by itself.
	shots[0] = 0
	gun.trigger_held = true
	await _until(func() -> bool: return shots[0] >= 20, 200)
	gun.trigger_held = false
	var warm: float = gun.heat()
	await _frames(int(s.heat_cools_after * 60.0) - 6)
	var still: float = gun.heat()
	await _frames(int((s.heat_cools_after + s.heat_cool_time) * 60.0) + 10)
	_check("AR heat: 20 bullets = 40%; it waits Cools After, then cools to cold", absf(warm - 0.4) < 0.001 and still == warm and gun.heat() == 0.0, [warm, still, gun.heat()])
	# 3. Burn Out: cold, it does nothing; warm, it fires by itself, burn_rate times as fast, burning, till it's cold.
	var f = _spawn_fighter(at + Vector3(0, 0, -10), {"max_health": 100000.0})
	await _frames(3)
	player.head.rotation.x = 0.0
	player.look_at(f.global_position + Vector3.UP * 1.0, Vector3.UP)
	await _frames(2)
	var nothing: bool = not gun.try_second() and not gun.burning_out()
	shots[0] = 0
	gun.trigger_held = true
	await _until(func() -> bool: return shots[0] >= 30, 200)
	gun.trigger_held = false
	await _frames(2)
	var heat0: float = gun.heat()
	shots[0] = 0
	var started: bool = gun.try_second()
	var frames := 0
	while gun.burning_out() and frames < 300:
		await physics_frame
		frames += 1
	var want: float = s.burn_time * heat0 * s.fire_rate * s.burn_rate
	var burned: bool = f.conditions.has(load("res://resources/conditions/burning.tres")) or f.conditions.filled(load("res://resources/conditions/burning.tres")) > 0.0
	_check("AR Burn Out: nothing when it's cold; warm (60%), it fires by itself 3 times as fast for 60% of Burn Out Time, sets them burning, and it's cold after",
		nothing and started and absf(frames / 60.0 - s.burn_time * heat0) < 0.05 and absf(shots[0] - want) <= 2.0 and burned and gun.heat() == 0.0, [nothing, started, frames, s.burn_time * heat0 * 60.0, shots[0], want, burned, gun.heat()])
	gun.fired.disconnect(count)
	f.queue_free()
	lab.set_value("Ammo", "endless", null)


## The hand cannon's right mouse (the user's idea, 2026-12-17, after ULTRAKILL's Piercer): hold to charge, let go at
## full charge and a beam goes through enemies (charged_pierce after the first), each hit charged_damage times a shot.
## Let go sooner: nothing fires. Then it rests; left mouse works meanwhile.
func _charged_checks(player) -> void:
	var W = load("res://scripts/weapons/weapons.gd")
	var gun = player.gun
	var at := Vector3(-900, 600, 1000)
	_test_box(at + Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	_put(player, at + Vector3(0, 0.1, 0))
	await _hold_weapon(player, W.slot_of(&"pistol"))
	var s = gun.stats
	var fs := []
	for i in 5:   # (five in a row, one behind the other)
		fs.append(_spawn_fighter(at + Vector3(0, 0, -6.0 - i * 2.5), {"max_health": 100000.0}))
	await _frames(3)
	player.look_at(fs[0].global_position + Vector3.UP * 0.9, Vector3.UP)
	player.head.rotation.x = 0.0
	await _frames(2)
	var a = gun.second_shot()
	var lost := func() -> Array: return fs.map(func(f) -> float: return snappedf(100000.0 - f.health.health, 0.01))
	# Let go early: nothing.
	for i in int(s.charged_time * 60.0 * 0.5):
		gun.tick_second_charge(1.0 / 60.0, a, true)
		await physics_frame
	var half: float = gun.second_charge
	gun.tick_second_charge(1.0 / 60.0, a, false)
	await _frames(2)
	var early: Array = lost.call()
	# Held to the end: the beam.
	for i in int(s.charged_time * 60.0) + 2:
		gun.tick_second_charge(1.0 / 60.0, a, true)
		await physics_frame
	var full: float = gun.second_charge
	gun.tick_second_charge(1.0 / 60.0, a, false)
	await _frames(2)
	var hit: Array = lost.call()
	var each: float = s.damage * s.charged_damage
	var resting: bool = gun.second_rested() < 0.1
	gun.trigger_held = true   # (left mouse still works)
	await _frames(3)
	gun.trigger_held = false
	var plain: Array = lost.call()
	_check("hand cannon charged shot: let go at half charge and nothing fires; at full it goes through 4 in a row (charged_pierce 3), the 5th is spared, each hit 3 times a shot; then it rests and left mouse still shoots",
		a != null and a.id == &"charged" and absf(half - 0.5) < 0.06 and early == [0.0, 0.0, 0.0, 0.0, 0.0] and full == 1.0 and s.charged_pierce == 3
		and hit.slice(0, 4).all(func(d: float) -> bool: return d >= each - 0.01) and hit[4] == 0.0 and resting and plain[0] > hit[0], [half, early, full, hit, each, resting, plain])
	for f in fs:
		f.queue_free()


## Run Pullback (the user, 2026-12-17: "i like the left right swaying, but i d want the front and the back in separate
## settings, so that i can tweak the back one, and the weapon won't hide that much while running forward"): running
## forward pulls the gun back by Run Pullback alone (at 0 it stays put), as far as Run Pullback Limit, strafing still by Movement Sway; and
## tuning Movement Sway alone never moves Run Pullback, not at the next start either.
func _pullback_checks() -> void:
	var HM = load("res://scripts/weapons/held_motion.gd")
	var lab = root.get_node("Lab")
	var run := Vector3(0, 0, -15.0)
	var side := Vector3(15.0, 0, 0)
	var none: Vector3 = HM.sway_target(Vector2.ZERO, run, 1.0, 3.0, 1.0, 0.0)[0]
	var some: Vector3 = HM.sway_target(Vector2.ZERO, run, 1.0, 3.0, 1.0, 1.0)[0]
	var far: Vector3 = HM.sway_target(Vector2.ZERO, run * 3.0, 1.0, 3.0, 1.0, 3.0, 0.2)[0]
	var limited: Vector3 = HM.sway_target(Vector2.ZERO, run * 3.0, 1.0, 3.0, 1.0, 3.0, 0.09)[0]
	var strafe0: Vector3 = HM.sway_target(Vector2.ZERO, side, 1.0, 3.0, 1.0, 0.0)[0]
	var strafe3: Vector3 = HM.sway_target(Vector2.ZERO, side, 1.0, 3.0, 1.0, 3.0)[0]
	var flick := Vector2(9.0, 0.0)   # (far past what the limit lets through)
	var swings: Array = [1.0, 2.0].map(func(most: float) -> Array: return HM.sway_target(flick, side * 3.0, 3.0, 3.0, 1.0, 0.0, 0.09, most))
	_check("Sway Limit: 1 is the 8 cm and 0.3 radians it always was, 2 is twice that",
		is_equal_approx(absf(swings[0][0].x), 0.08) and is_equal_approx(absf(swings[1][0].x), 0.16) and is_equal_approx(absf(swings[0][1].y), 0.3) and absf(swings[1][1].y) > 0.35, swings)
	var sword: Vector3 = HM.sway_target(Vector2.ZERO, run, 1.0, 3.0)[0]   # (the sword: Movement Sway for all of it, as before)
	lab.set_value("Gun motion", "move_lean", 3.0)
	var next_start: Dictionary = TuningMigrations.carry_over(lab._overrides.duplicate(true)).get("Gun motion", {})
	var view = get_first_node_in_group("player").gun.view
	var live := [view.move_lean, view.run_pullback]
	lab.set_value("Gun motion", "move_lean", null)
	_check("Run Pullback: running forward pulls the gun back by it alone (0: not at all), as far as Run Pullback Limit; strafing by Movement Sway, which saves and changes nothing but itself, at the next start too",
		none == Vector3.ZERO and some.z > 0.03 and is_equal_approx(far.z, 0.2) and is_equal_approx(limited.z, 0.09) and strafe0 == strafe3 and strafe0.x < -0.05 and is_equal_approx(sword.z, 0.09)
		and next_start == {"move_lean": 3.0} and live == [3.0, 1.0], [none, some, far, strafe0, strafe3, sword, next_start, live])


## An effect changes a copy of the hit (Strike.copy): it takes along every variable a Strike has, and changing the
## copy's lists leaves the hit itself alone. Every variable gets a value of its own here, so a new one is tested too.
func _strike_copy_check() -> void:
	var strike: Script = load("res://scripts/combat/strike.gd")
	var made := {TYPE_BOOL: true, TYPE_INT: 7, TYPE_FLOAT: 7.5, TYPE_STRING_NAME: &"x", TYPE_STRING: "x", TYPE_VECTOR3: Vector3(1, 2, 3)}
	var objects := {"weapon": "res://scripts/weapons/weapon_def.gd", "back_then": "", "cut": "res://scripts/combat/blade_cut.gd", "hit_sparks": "res://scripts/fx/looks/hit_spark_look.gd"}
	var s = strike.new()
	var plain = strike.new()
	var missed := []
	var vars := []
	for p: Dictionary in strike.get_script_property_list():
		if not int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			continue
		var v: String = p["name"]
		vars.append(v)
		if v == "tags":
			s.tags = PackedStringArray(["a"])
		elif v == "builds":
			s.builds = {1: 2.0}
		elif objects.has(v):
			s.set(v, load(objects[v]).new() if objects[v] != "" else RefCounted.new())
		else:
			s.set(v, made.get(p["type"]))
		if s.get(v) == plain.get(v):
			missed.append(v)   # (this check can't tell whether it was copied: give it a value above)
	var c = s.copy()
	var lost := vars.filter(func(v: String) -> bool: return c.get(v) != s.get(v))
	c.tag("b")
	c.builds[3] = 4.0
	_check("a hit's copy (what a weapon effect changes) has everything the hit has, and changing it leaves the hit alone",
		vars.size() > 15 and missed.is_empty() and lost.is_empty() and s.tags == PackedStringArray(["a"]) and s.builds.size() == 1, [vars.size(), missed, lost, s.tags, s.builds])
