extends "res://tests/smoke/your_state.gd"
## Smoke test, part: the weapon framework (docs/weapons.md): who works each weapon (handlers),
## the questions every weapon answers, the buttons handed to what you hold, effect files on
## hits, your own projectiles (heads, your state when fired, walls, splits, what they leave,
## enemies seeing them coming, credit), the Lab's test launcher, and the signals recordings use.
## (A chain: each part extends the one before; tests/smoke_test.gd runs them all.)

const WDEF := "res://scripts/weapons/weapon_def.gd"
const WEFFECT := "res://scripts/weapons/weapon_effect.gd"
const KSHOT := "res://scripts/kit/kit_shot.gd"
const TEST_DEF := "res://resources/weapons/test_launcher_def.tres"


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
	var lau = player.launcher
	var rifle: int = W.slot_of(&"rifle")
	var sword: int = W.slot_of(&"sword")
	var base := Vector3(-600, 800, -600)
	var floor_box := _test_box(base + Vector3(0, -0.5, 0), Vector3(120, 1, 120))
	var made: Array = [floor_box]
	_put(player, base + Vector3(0, 0.1, -10))
	player.health = player.max_health
	player.conditions.clear()
	await _hold_weapon(player, rifle)

	# 1. Handlers: the gun and the sword work their weapons; what's in your hands has one; the
	# test launcher works nothing you carry.
	var h_ok: bool = player.handlers.size() == 2 and player.handlers[0] == gun and player.handlers[1] == sw \
		and player.handler_of(W.def(rifle)) == gun and player.handler_of(W.def(sword)) == sw \
		and player.held_handler() == gun and gun.in_hand() and not sw.in_hand() and lau != null and not player.handlers.has(lau)
	var every := true
	for i in W.count():
		every = every and player.handler_of(W.def(i)) != null and not lau.works(W.def(i))
	await _hold_weapon(player, sword)
	var swapped_ok: bool = player.held_handler() == sw and sw.in_hand() and not gun.in_hand()
	_check("weapons: the Gun and the Sword are the handlers; every weapon has one; what's in your hands follows the swap; the test launcher works none",
		h_ok and every and swapped_ok, [h_ok, every, swapped_ok])

	# 2. Every weapon answers the questions (no "is it the blade?" left): guns ranged, aim, their
	# own crosshair and aim help from their stats; the sword close, guard, blade arcs, no aim help.
	var hud = get_first_node_in_group("hud")
	var q_bad := []
	for i in W.count():
		var d = W.def(i)
		var s = gun.stats_of(i)
		if d.kind == WD.Kind.GUN:
			if d.is_close() or d.alt_use != WD.ALT_AIM or d.crosshair_style(s) != s.crosshair or d.assist_power(s) != s.aim_assist or d.codex_own_page:
				q_bad.append(d.id)
		elif not d.is_close() or d.alt_use != WD.ALT_GUARD or d.crosshair_style(s) != 3 or d.assist_power(s) != 0.0 or not d.codex_own_page \
				or d.fire_word != "slash" or d.friend_hold != 1:
			q_bad.append(d.id)
	var hud_sword: int = hud.crosshair_style() if hud != null else -9
	var hud_word: String = hud._alt_word(W.def(sword)) if hud != null else ""
	await _hold_weapon(player, rifle)
	var hud_rifle: int = hud.crosshair_style() if hud != null else -9
	var q_ok: bool = q_bad.is_empty() and hud_sword == (3 if hud.weapon_crosshairs else -1) \
		and hud_rifle == (gun.stats.crosshair if hud.weapon_crosshairs else -1) and hud_word == "guard"
	_check("weapons: every weapon says how it's fought, what right mouse does, its crosshair and aim help (guns: from their stats); the HUD asks it",
		q_ok, [q_bad, hud_sword, hud_rifle, hud_word])

	# 3. Buttons go to whoever works what you hold. Fire held: the gun's ask says yes, the
	# sword's no (and the other way round with the sword out). The gun stands down with the sword
	# out: its trigger held does nothing, the rifle keeps its magazine. Right mouse: the test
	# launcher takes it while it's on (the gun doesn't aim), then the gun aims again. (Headless
	# runs can't capture the mouse, so real clicks never fire here: the trigger is held in code.)
	var used: Array = []
	var on_used := func(wd) -> void: used.append(wd.id)
	gun.weapon_used.connect(on_used)
	sw.weapon_used.connect(on_used)
	await _hitstop_over()
	Input.action_press("fire")
	await _frames(2)
	var mine_gun: bool = player.buttons.fire_held(gun) and not player.buttons.fire_held(sw) and not player.buttons.fire_held(lau)
	Input.action_release("fire")
	gun.ammo = gun.stats.magazine_size
	gun.reloading = false
	var ammo0: int = gun.ammo
	gun.trigger_held = true
	await _frames(3)
	gun.trigger_held = false
	var rifle_fired: bool = gun.ammo < ammo0 and used.has(&"rifle") and not used.has(&"sword")
	await _hold_weapon(player, sword)
	var mag: int = gun._ammo_of[rifle]
	used.clear()
	Input.action_press("fire")
	await _frames(2)
	var mine_sword: bool = player.buttons.fire_held(sw) and not player.buttons.fire_held(gun)
	Input.action_release("fire")
	gun.trigger_held = true
	await _frames(10)
	gun.trigger_held = false
	var stood_down: bool = gun._ammo_of[rifle] == mag and not used.has(&"rifle")
	sw.slash()
	await _frames(2)
	var slashed: bool = used == [&"sword"]
	await _hold_weapon(player, rifle)
	lau.on = true
	Input.action_press("aim")
	await _frames(20)
	var launcher_took: bool = gun.aim_amount < 0.01 and player.buttons.alt_held(lau) and not player.buttons.alt_held(gun) \
		and (hud == null or hud._alt_word(gun.def()) == "test launcher")
	lau.on = false
	await _frames(20)
	var aims_again: bool = gun.aim_amount > 0.5 and player.buttons.alt_held(gun)
	Input.action_release("aim")
	await _frames(15)
	gun.weapon_used.disconnect(on_used)
	sw.weapon_used.disconnect(on_used)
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
	cuts.on = 2   # (cuts and punches)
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
	CB.moves = PS.AIR
	CB.strike(kt, &"hit", 10.0, base)
	var air_info = kt.info
	CB.strike(old_t, &"hit", 10.0, base)
	var old_air: float = old_t.got
	CB.moves = PS.GROUND
	CB.strike(kt, &"hit", 10.0, base)
	var ground_info = kt.info
	CB.strike(kt, &"punch", 10.0, base)
	var punch_got: float = kt.got
	CB.moves = -1
	CB.disarm()
	var e_ok: bool = air_info != null and is_equal_approx(air_info.amount, 20.0) and air_info.has("fire") and air_info.has("bullet") \
		and float(air_info.build.get(burning, 0.0)) == 30.0 and air_info.crit and is_equal_approx(old_air, 20.0) \
		and ground_info != null and is_equal_approx(ground_info.amount, 10.0) and not ground_info.has("fire") and not ground_info.crit \
		and is_equal_approx(punch_got, 50.0) and CB.weapon == null and CB.hit_tags.is_empty() and CB.builds.is_empty()
	var words: String = e.describe()
	var w_ok: bool = words.contains("x2 damage") and words.contains("builds burning 30") and words.contains("while in the air") \
		and cuts.describe().contains("cuts and punches")
	_check("weapons: an effect file changes its weapon's hits when its 'when' holds (by what you did as it left you): damage on every target, tags, conditions and a critical on kit enemies; one for cuts leaves shots alone; it says itself in plain words",
		e_ok and w_ok, [e_ok, words, cuts.describe(), punch_got, old_air])

	# 5. Your projectiles (the test launcher: a bolt, 8 damage, head bonus x1.5): a head hit is a
	# critical (the same ray as a gun's), the body isn't; it flies through you; a wall stops it;
	# the hitmarker, the launcher's credit and your "hit" moment are yours.
	var dm = load("res://scenes/kit/test_dummy.tscn").instantiate()
	dm.def = dm.def.duplicate()
	dm.def.max_health = 5000.0
	dm.brain_on = false
	root.add_child(dm)
	dm.global_position = base
	made.append(dm)
	await _frames(3)
	var marks: Array = []
	var on_hit := func(r) -> void: marks.append(r)
	player.hit_confirmed.connect(on_hit)
	var landed: Array = []
	var on_landed := func(wd, r) -> void: landed.append([wd.id, r.damage])
	lau.weapon_landed.connect(on_landed)
	var tdef = load(TEST_DEF)
	lau.shot = 0   # bolt
	lau.speed_mult = 2.0
	lau.damage_mult = 1.0
	lau.head_mult = 1.5
	var head: Vector3 = dm.get_node("Body/Head").global_position
	_aim_at(player, head)
	await _frames(2)
	var tel = root.get_node("Telemetry")
	tel._bind()   # (recording is off in tests: hook it to you as a real game does; no file written)
	var t_landed0: float = float(tel._run_stats.get("landed_test_launcher", 0.0))
	var t_dmg0: float = float(tel._run_stats.get("dmg_test_launcher", 0.0))
	var t_used0: float = float(tel._run_stats.get("used_test_launcher", 0.0))
	var hp0: float = dm.health.health
	var k = lau.fire()
	var yours_ok: bool = k != null and k.yours and k.on_your_side() and k.by_player == player and k.weapon == tdef
	for i in 40:
		if not marks.is_empty():
			break
		await physics_frame
	var head_r = marks[0] if not marks.is_empty() else null
	var head_ok: bool = head_r != null and head_r.crit and absf(head_r.damage - 12.0) < 0.01 and absf(hp0 - dm.health.health - 12.0) < 0.01 \
		and landed.size() == 1 and landed[0][0] == &"test_launcher" and player.state.since(&"hit") < 0.5
	marks.clear()
	_aim_at(player, base + Vector3(0, 1.0, 0))
	await _frames(2)
	lau.fire()
	for i in 40:
		if not marks.is_empty():
			break
		await physics_frame
	var body_ok: bool = not marks.is_empty() and not marks[0].crit and absf(marks[0].damage - 8.0) < 0.01
	# Recordings count it under the weapon that fired it (the launcher counts its own uses too).
	var rec_ok: bool = tel._player == player and float(tel._run_stats.get("landed_test_launcher", 0.0)) == t_landed0 + 2.0 \
		and absf(float(tel._run_stats.get("dmg_test_launcher", 0.0)) - t_dmg0 - 20.0) < 0.01 and float(tel._run_stats.get("used_test_launcher", 0.0)) == t_used0 + 2.0
	# From behind you, straight through you: you're not hurt, the dummy is.
	marks.clear()
	var hp_me: float = player.health
	var behind: Vector3 = player.global_position + Vector3(0, 1.0, -2.0)
	load(KSHOT).fire_yours(load(lau.SHOTS[0]), player, tdef, behind, (base + Vector3(0, 1.0, 0) - behind).normalized(), lau)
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
		was_air and ground_at_hit and absf(air_dmg - 24.0) < 0.01 and absf(ground_dmg - 8.0) < 0.01, [was_air, ground_at_hit, air_dmg, ground_dmg])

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
		absf(wet_then - 24.0) < 0.01 and absf(dry_then - 8.0) < 0.01, [wet_then, dry_then])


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
		var kids: Array = get_nodes_in_group("kit_shots").filter(func(n) -> bool: return n.depth >= 1)
		if not kids.is_empty():
			split_ok = kids.all(func(n) -> bool: return n.yours and n.by_player == player and n.weapon == tdef)
			break
	for n in get_nodes_in_group("kit_shots"):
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
	var credit_ok: bool = absf(credit_box.got - 8.0) < 0.01 and credit_box.credit == "test launcher"
	_check("your projectiles: a split is yours too; the fire it leaves doesn't hurt you; a target that isn't on the kit is hit by the same ray and the credit is the weapon that fired it, not the one you hold",
		split_ok and leave_ok and credit_ok, [split_ok, leave_ok, patch != null, credit_box.got, credit_box.credit])

	# 9. Punches, slams and parried shots with a weapon in your hands: they keep their own tags and
	# credit, and the weapon adds only the effects that tick their kind. On the rifle: "x3 on
	# slams" and an unticked "x2" (its own shots only). A slam: x3; a punch: x1; a shot: x2.
	_put(player, base + Vector3(0, 0.1, -10))
	await _hold_weapon(player, rifle)
	var rdef = W.def(rifle)
	var slam3 = load(WEFFECT).new()
	slam3.title = "slam boost"
	slam3.on = 8   # (slams)
	slam3.damage_mult = 3.0
	var own2 = load(WEFFECT).new()
	own2.damage_mult = 2.0
	rdef.effects.append(slam3)
	rdef.effects.append(own2)
	tel._bind()
	var fx0: float = float(tel._run_stats.get("effect_slam_boost", 0.0))
	CB.strike_bare(kt, &"slam", 10.0, base)
	var slam_info = kt.info
	var slam_credit = CB.weapon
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
		and float(tel._run_stats.get("effect_slam_boost", 0.0)) == fx0 + 1.0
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
		and String(sro.get("big", "")).begins_with("x") and held_is_sword and (not sw.momentum or sro.has("ticks"))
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
	lau.weapon_landed.disconnect(on_landed)
	lau.on = false
	lau.shot = 0
	for n in get_nodes_in_group("kit_shots") + get_nodes_in_group("projectiles_left"):
		n.queue_free()
	for n in made:
		if is_instance_valid(n):
			n.queue_free()
	player.conditions.clear()
	player.health = player.max_health
	await _hold_weapon(player, rifle)
	await _frames(3)
