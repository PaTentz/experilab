extends "res://tests/helpers/suite.gd"
## Your state (docs/your_state.md): the flags follow your body, their edges and
## the moments are timed, a respawn forgets them, a StateCheck file answers and says itself in
## plain words, your hits carry what you were doing, the guns read it, the Lab shows it.


func sections() -> Array:
	return [
		section("state", "What you are doing right now (your state), and what reads it", func() -> void: await _state_checks(_p())),
	]


func _state_checks(player) -> void:
	var PS = load(PSTATE)
	var st = player.state
	var gun = player.gun
	var base := Vector3(-600, 800, 600)
	var floor_box := _test_box(base + Vector3(0, -0.5, 0), Vector3(120, 1, 120))
	_put(player, base + Vector3(0, 0.1, 0))
	player.health = player.max_health
	player.conditions.clear()
	await _frames(2)   # (is_on_floor() still says where you were before the move)
	for i in 60:   # (the floor box is made this frame: you drop onto it first)
		if player.is_on_floor():
			break
		await physics_frame
	await _frames(6)

	# 1. Standing on the floor: on the ground, standing still; nothing of the air.
	var still_ok: bool = st.is_on(PS.GROUND | PS.STILL) and not st.any(PS.AIR | PS.MOVING | PS.FALLING | PS.SLIDING) \
		and st.air_time == 0.0 and st.ground_time > 0.0 and st.still_time > 0.0 and st.health == 1.0
	# Lifted 30 m: in the air, falling, then falling fast (9 m/s); landing marks it and turns the ground on.
	_put(player, base + Vector3(0, 30, 0))
	await _frames(3)
	var air_ok: bool = st.is_on(PS.AIR | PS.FALLING) and not st.any(PS.GROUND | PS.STILL) and st.air_time > 0.0 and st.ground_time == 0.0
	var fast_seen := false
	var fall_at_fast := 0.0
	for i in 180:
		await physics_frame
		if st.is_on(PS.FALLING_FAST) and not fast_seen:
			fast_seen = true
			fall_at_fast = st.fall_speed
		if st.is_on(PS.GROUND):
			break
	await _frames(1)   # (the player handles a landing at the start of its next step: "landed" comes then)
	var landed_ok: bool = st.is_on(PS.GROUND) and st.since(&"landed") < 0.01 and st.since_on(PS.GROUND) < 0.03 \
		and st.since_off(PS.AIR) < 0.03 and st.land_speed > 30.0 and st.fall_speed == 0.0
	_check("your state: on the floor = on the ground + standing still; lifted = in the air + falling, falling fast past 9 m/s; landing marks it, how hard, and times the edges",
		still_ok and air_ok and fast_seen and fall_at_fast >= st.fast_fall and landed_ok,
		[still_ok, air_ok, fast_seen, fall_at_fast, landed_ok, st.land_speed])

	# 2. Moving, faster than you run, crouched, sliding: the body's own flags.
	await _frames(10)
	player.velocity = Vector3(0, 0, -6)
	await _frames(1)
	var moving_ok: bool = st.is_on(PS.MOVING) and not st.any(PS.STILL | PS.FAST)
	player.velocity = Vector3(0, 0, -(player.run_speed + st.fast_margin + 4.0))
	await _frames(1)
	var fast_ok: bool = st.is_on(PS.FAST)
	_put(player, base + Vector3(0, 0.1, 0))
	await _frames(6)
	Input.action_press("slide")
	await _frames(4)
	var crouch_ok: bool = st.is_on(PS.CROUCHED) and not st.any(PS.SLIDING)
	Input.action_release("slide")
	await _frames(20)
	var stood: bool = not st.any(PS.CROUCHED)
	player.velocity = Vector3(0, 0, -16)
	Input.action_press("slide")
	await _frames(3)
	var slide_ok: bool = st.is_on(PS.SLIDING) and not st.any(PS.CROUCHED | PS.STILL) and st.since_on(PS.SLIDING) < 0.1
	Input.action_release("slide")
	await _frames(20)
	_check("your state: moving, faster than you run (your run speed + its margin), crouched (slow + the slide key), sliding (fast + the key; not crouched, timed from its start)",
		moving_ok and fast_ok and crouch_ok and stood and slide_ok, [moving_ok, fast_ok, crouch_ok, stood, slide_ok])

	# 3. Moments: a jump, a dash (and the dashing flag), switching weapons, hits since; a crate's
	# hit doesn't count, a kill does; low health; a respawn forgets it all.
	_put(player, base + Vector3(0, 0.1, 0))
	await _frames(6)
	await _tap_jump()
	var jumped_ok: bool = st.within(&"jumped", 0.1) and st.since(&"dashed") >= PS.NEVER
	await _frames(40)
	player.dash.charges = float(player.dash.max_charges())
	player.dash.start(Vector3.ZERO, Vector3.ZERO)
	await _frames(1)
	var dash_ok: bool = st.within(&"dashed", 0.05) and st.is_on(PS.DASHING)
	await _frames(30)
	var from_w: int = gun.player.arsenal.weapon
	var to_w := -1
	for w in gun.player.arsenal.loadout():
		if w != from_w:
			to_w = w
			break
	gun.player.arsenal.switch_to(to_w)
	for i in 120:
		if not gun.player.arsenal.swapping:
			break
		await physics_frame
	var switched_ok: bool = st.weapon == to_w and st.last_weapon == from_w and st.within(&"switched", 0.5) and st.hits_since_switch == 0   # (marked when the new one comes up, half-way)
	var hit_before: float = st.since(&"hit")
	var crate = load("res://scripts/combat/hit_result.gd").new()
	crate.damage = 5.0
	crate.prop = true
	player.hit_confirmed.emit(crate)
	var crate_ignored: bool = st.hits_since_switch == 0 and st.since(&"hit") >= hit_before
	var kill = load("res://scripts/combat/hit_result.gd").new()
	kill.damage = 30.0
	kill.killed = true
	player.hit_confirmed.emit(kill)
	var hit_ok: bool = st.hits_since_switch == 1 and st.within(&"hit", 0.05) and st.within(&"killed", 0.05)
	player.health = player.max_health * 0.25
	await _frames(1)
	var low_ok: bool = st.is_on(PS.LOW_HEALTH) and absf(st.health - 0.25) < 0.01   # (regen may add a little)
	var low_lab = root.get_node("Lab")
	low_lab.set_value("HUD", "low_health_at", 0.1)   # (one Low Health Threshold for the edge, the ring and this)
	await _frames(1)
	low_ok = low_ok and st.health > 0.1 and not st.is_on(PS.LOW_HEALTH) and low_lab.setting_info("Your state", "low_health_at").is_empty()
	low_lab.set_value("HUD", "low_health_at", null)
	await _frames(1)
	low_ok = low_ok and st.is_on(PS.LOW_HEALTH)
	player.health = player.max_health
	gun.player.arsenal.switch_to(from_w)
	for i in 120:
		if not gun.player.arsenal.swapping:
			break
		await physics_frame
	player.respawn(Transform3D(Basis(), base + Vector3(0, 0.1, 0)))
	await _frames(2)
	var forgot: bool = st.since(&"jumped") >= PS.NEVER and st.since(&"killed") >= PS.NEVER and st.hits_since_switch == 0 \
		and st.since_on(PS.SLIDING) >= PS.NEVER and st.is_on(PS.GROUND)
	_check("your state: a jump and a dash are marked (dashing while it lasts); switching weapons marks it, remembers the one before, counts hits since; a crate doesn't count, a kill does; low health under the HUD's Low Health Threshold; a respawn forgets it all",
		jumped_ok and dash_ok and switched_ok and crate_ignored and hit_ok and low_ok and forgot,
		[jumped_ok, dash_ok, switched_ok, crate_ignored, hit_ok, low_ok, forgot])

	# 4. A StateCheck file: empty = always; flags all / any / none; a moment within; the first hit
	# after switching; speed; health; a condition on you; each in plain words.
	var SC = load(SCHECK)
	var empty = SC.new()
	var in_air = SC.new()
	in_air.all_of = PS.AIR
	var swap = SC.new()
	swap.moment = "switched"
	swap.within = 0.5
	swap.first_hits = 1
	var mixed = SC.new()
	mixed.any_of = PS.SLIDING | PS.WALLRUN
	mixed.none_of = PS.DASHING
	mixed.min_speed = 12.0
	var hurt_burn = SC.new()
	hurt_burn.health_below = 0.3
	hurt_burn.has_condition = load("res://resources/conditions/burning.tres")
	var on_floor_now: bool = empty.test(st) and not in_air.test(st)
	player.velocity.y = 6.0
	player.global_position.y += 0.5
	await _frames(2)
	var air_now: bool = in_air.test(st)
	_put(player, base + Vector3(0, 0.1, 0))
	await _frames(4)
	var to2 := -1
	for w in gun.player.arsenal.loadout():
		if w != gun.player.arsenal.weapon:
			to2 = w
			break
	gun.player.arsenal.switch_to(to2)
	for i in 120:
		if not gun.player.arsenal.swapping:
			break
		await physics_frame
	var swap_now: bool = swap.test(st)
	player.hit_confirmed.emit(kill)
	var swap_used: bool = not swap.test(st)
	st.hits_since_switch = 0
	await _frames(40)
	var swap_late: bool = not swap.test(st)
	var mixed_no: bool = not mixed.test(st)
	player.health = player.max_health * 0.2
	await _frames(1)
	var hb_no: bool = not hurt_burn.test(st)
	player.conditions.apply(hurt_burn.has_condition)
	var hb_yes: bool = hurt_burn.test(st)
	player.conditions.clear()
	player.health = player.max_health
	gun.player.arsenal.switch_to(from_w)
	for i in 120:
		if not gun.player.arsenal.swapping:
			break
		await physics_frame
	var words := [empty.describe(), in_air.describe(), swap.describe(), mixed.describe(), hurt_burn.describe()]
	var words_ok: bool = words[0] == "always" and words[1] == "while in the air" \
		and words[2] == "within 0.5 s of switching weapons, the first hit after switching" \
		and words[3] == "while sliding or wall-running, not while dashing, going at least 12 m/s" \
		and words[4] == "at 30% health or less, while burning"
	_check("state check: empty = always; in the air only in the air; the swap combo right after switching, not after a hit or 0.5 s; any-of / none-of / speed; health + a condition on you; each in plain words",
		on_floor_now and air_now and swap_now and swap_used and swap_late and mixed_no and hb_no and hb_yes and words_ok,
		[on_floor_now, air_now, swap_now, swap_used, swap_late, mixed_no, hb_no, hb_yes, words])

	# 5. Your hits carry what you were doing (a bomb: when fired); the guns' standing-still
	# bonus follows the state's still_speed; the file's flag list matches the state's; the Lab.
	player.velocity.y = 6.0
	player.global_position.y += 0.5
	await _frames(2)
	var Combat_ = _combat()
	var h_air = Combat_.hit_info(&"hit", 10.0, player.global_position)
	Combat_.now.moves = PS.SLIDING
	var h_fixed = Combat_.hit_info(&"hit", 10.0, player.global_position)
	Combat_.now.moves = -1
	var hits_ok: bool = h_air.moves & PS.AIR != 0 and h_fixed.moves == PS.SLIDING
	var bdef = load("res://resources/weapons/bomb_launcher/bomb_launcher_weapon.tres")
	var g = load("res://scripts/projectiles/shot.gd").fire_yours(bdef.action(&"fire").shot, player, bdef, player.global_position + Vector3(0, 30, 0), Vector3.UP)
	var thrown_ok: bool = g != null and g.moves & PS.AIR != 0
	if g != null:
		g.queue_free()
	_put(player, base + Vector3(0, 0.1, 0))
	var keep: float = st.still_speed
	st.still_speed = 0.0   # (nothing counts as still)
	await _frames(40)
	var no_still: float = gun.spread.settled
	st.still_speed = keep
	await _frames(40)
	var settled: float = gun.spread.settled
	var hint := ""
	var picks := ""   # (the file editor's list of moments)
	for p: Dictionary in SC.new().get_property_list():
		if p["name"] == "all_of":
			hint = p["hint_string"]
		elif p["name"] == "moment":
			picks = p["hint_string"]
	var hint_names: PackedStringArray = []
	for part in hint.split(","):
		hint_names.append(part.get_slice(":", 0).to_lower())
	var list_ok: bool = hint_names == PS.TITLES and PS.TITLES.size() <= 30
	var known: Array = PS.MOMENTS.keys().map(func(k: StringName) -> String: return String(k))
	var offered := Array(picks.split(","))
	known.sort()
	offered.sort()
	var moments_ok: bool = offered == known
	var lab = root.get_node("Lab")
	var lab_ok: bool = lab.has_section("Your state")
	st.show_state = true
	await _frames(2)
	var box_ok: bool = st._box != null and st._box.text.begins_with("NOW:  on the ground")
	st.show_state = false
	await _frames(1)
	var box_gone: bool = st._box == null
	_check("your state: your hits carry it (fixed for a bomb when fired); the guns' standing-still bonus follows its still_speed; the file's flag and moment lists = the state's; its Lab section and on-screen box",
		hits_ok and thrown_ok and no_still == 0.0 and settled > 0.3 and list_ok and moments_ok and lab_ok and box_ok and box_gone,
		[hits_ok, thrown_ok, no_still, settled, list_ok, moments_ok, hint_names.size(), lab_ok, box_ok, box_gone])

	floor_box.queue_free()
	_put(player, Vector3(0, 1, 0))
	await _frames(2)
