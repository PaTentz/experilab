extends "res://tests/helpers/fight_suite.gd"
## Two weapons at once, one in each hand (Arsenal.two_weapons; docs/weapons.md "Two weapons at once"), and what they do
## together: the cut bullet.

const AT := Vector3(0, 300, 1500)
const LEFT := -1
const RIGHT := 1


func sections() -> Array:
	return [
		section("twohands", "Two weapons at once: which goes with which, a mouse button for each hand, the guard's own keys, swapping hands", func() -> void: await _two_hands_checks(_p())),
		section("cutbullet", "Your blade cuts your own bullet in two: when, where the halves go, what they do", func() -> void: await _cut_bullet_checks(_p())),
	]


func _slot(id: StringName) -> int:
	return Weapons.slot_of(id)


func _two(on: bool) -> void:
	root.get_node("Lab").set_value("Switching", "two_weapons", true if on else null)


## Hold `action` for a few ticks, then let go.
func _click(action: String, ticks := 3) -> void:
	Input.action_press(action)
	await _frames(ticks)
	Input.action_release(action)


## The sword at rest and the gun ready again.
func _ready_again(player) -> void:
	await _hitstop_over()
	await _until(func() -> bool: return not player.sword.swinging() and not player.sword.guard.up and not player.arsenal.swapping and player.gun.inst.cooldown <= 0.0, 180)
	await _frames(20)


func _floor(player) -> void:
	player.buttons.always_read = true   # (no window here: the mouse is never the game's)
	_test_box(AT + Vector3(0, -0.5, -20), Vector3(80, 1, 120))
	await _frames(2)
	_put(player, AT + Vector3(0, 0.05, 0))
	player.rotation.y = 0.0
	player.head.rotation.x = 0.0
	await _frames(20)


# ---------------------------------------------------------------- one in each hand

func _two_hands_checks(player) -> void:
	var ars = player.arsenal
	var gun = player.gun
	var sword = player.sword
	var blade := _slot(&"sword")
	var pistol := _slot(&"pistol")
	var rifle := _slot(&"rifle")
	await _floor(player)

	_check_all("two weapons: off unless you turn it on: one weapon, on the mouse as always", {
		"off": not ars.two_weapons, "one": not ars.paired() and ars.other == -1, "the gun": gun.in_hand() and not sword.in_hand(),
		"left click": player.buttons._input_for(gun, &"fire") == "fire", "right click": player.buttons._input_for(gun, gun.second_shot().id) == "aim"})

	_two(true)
	await _frames(12)
	await process_frame
	var tip: Vector3 = player.camera.global_transform.affine_inverse() * (sword.view.pivot.global_transform * Vector3(0, sword.view.model.length, 0))
	var barrel: Vector3 = player.camera.global_transform.affine_inverse() * gun.view.muzzle.global_position
	_check_all("two weapons: turned on with the pistol in your hand, the sword comes into the other one: sword left, pistol right, both drawn there", {
		"both": ars.paired() and ars.weapon == blade and ars.other == pistol and sword.in_hand() and gun.in_hand() and gun.def().id == &"pistol",
		"sides": ars.hand_of(sword) == LEFT and ars.hand_of(gun) == RIGHT, "seen": sword.view.pivot.is_visible_in_tree() and gun.view.is_visible_in_tree(),
		"drawn there": sword.view.pivot.global_position.x < player.camera.global_position.x and barrel.x > 0.0,
		"the edge it reckons with": tip.distance_to(sword.view.along_blade(1.0)) < 0.05}, {"tip": tip, "reckoned": sword.view.along_blade(1.0), "barrel": barrel})
	var body = player.get_node("Body")
	_check("two weapons: an arm holds each", body.weapon_arm.visible and body.left_weapon_arm != null and body.left_weapon_arm.visible, [body.weapon_arm.visible, body.left_weapon_arm])

	await _click_checks(player, ars, gun, sword)
	await _guard_checks(player, gun, sword)
	await _swap_checks(player, ars, gun, sword)
	await _pairing_checks(player, ars, gun, sword, [blade, pistol, rifle])
	await _picking_checks(player, ars, [blade, pistol, rifle])
	_two(false)
	await _frames(20)
	_check_all("two weapons: turned off, you hold one again", {"one": not ars.paired() and player.hands().size() == 1, "its buttons": player.buttons._input_for(player.held_handler(), &"fire") == "fire" or ars.weapon == blade})


func _shots_of(gun, what: Callable) -> int:
	var n := [0]
	var count := func() -> void: n[0] += 1
	gun.fired.connect(count)
	await what.call()
	gun.fired.disconnect(count)
	return n[0]


func _click_checks(player, ars, gun, sword) -> void:
	await _ready_again(player)
	var slashed := [false]
	var by_left := await _shots_of(gun, func() -> void:
		await _click("fire")
		slashed[0] = sword.swinging())
	await _ready_again(player)
	var stood := [false]
	var by_right := await _shots_of(gun, func() -> void:
		await _click("aim")
		stood[0] = not sword.swinging() and not sword.guard.up)
	_check("two weapons: left click is the left hand (it slashes, no shot), right click the right one (it shoots, no slash, no guard)",
		slashed[0] and by_left == 0 and stood[0] and by_right == 1, [slashed, by_left, stood, by_right])
	await _ready_again(player)
	var at_once := [false]
	var both := await _shots_of(gun, func() -> void:
		Input.action_press("fire")
		await _frames(2)
		at_once[0] = sword.swinging()
		await _click("aim")
		at_once[0] = at_once[0] and sword.swinging()
		Input.action_release("fire"))
	_check("two weapons: you shoot in the middle of a slash, and it goes on", at_once[0] and both == 1, [at_once, both])
	await _ready_again(player)
	Input.action_press("second_ability")
	await _frames(12)
	var charges: bool = gun.second_charging or gun.charging or gun.last_shot.second
	Input.action_release("second_ability")
	_check("two weapons: the gun's other shot is on its own key", charges, [gun.second_charging, gun.second_shot().id])
	await _ready_again(player)


func _guard_checks(player, gun, sword) -> void:
	var punches := [0]
	var count := func() -> void: punches[0] += 1
	player.fist.punched.connect(count)
	var up := {}
	for by: InputEvent in InputMap.action_get_events("guard"):
		var e: InputEvent = by.duplicate()
		e.set("pressed", true)
		Input.parse_input_event(e)
		await _frames(4)
		up[e.as_text()] = sword.guard.up
		e = e.duplicate()
		e.set("pressed", false)
		Input.parse_input_event(e)
		await _frames(12)
	var buttons := InputMap.action_get_events("guard").map(func(e: InputEvent) -> int: return e.physical_keycode if e is InputEventKey else (e as InputEventMouseButton).button_index)
	_check("two weapons: F and both buttons at the side of the mouse guard, each of them, and F doesn't punch meanwhile",
		buttons == [KEY_F, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2] and up.size() == 3 and up.values().all(func(on: bool) -> bool: return on) and punches[0] == 0, [up, punches])
	player.fist.punched.disconnect(count)
	await _ready_again(player)
	Input.action_press("guard")
	await _frames(6)
	var shots := await _shots_of(gun, func() -> void: await _click("aim"))
	var held: bool = sword.guard.up
	Input.action_release("guard")
	_check("two weapons: you shoot from behind your guard", held and shots == 1, [held, shots])
	await _ready_again(player)


func _swap_checks(player, ars, gun, sword) -> void:
	await _click("fire", 2)
	ars.swap_hands()
	await _frames(2)
	var both: bool = ars.changing(sword) and ars.changing(gun)
	await _until(func() -> bool: return not ars.swapping, 60)
	var stopped: bool = both and not sword.swinging()
	await _frames(15)
	await process_frame
	var eye: Transform3D = player.camera.global_transform.affine_inverse()
	var tip: Vector3 = eye * (sword.view.pivot.global_transform * Vector3(0, sword.view.model.length, 0))
	_check_all("two weapons: swapped, both go down and come up in the other hand", {
		"stopped": stopped, "sides": ars.hand_of(sword) == RIGHT and ars.hand_of(gun) == LEFT, "same two": ars.weapon == _slot(&"sword") and ars.other == _slot(&"pistol"),
		"drawn there": (eye * sword.view.pivot.global_position).x > 0.0 and (eye * gun.view.muzzle.global_position).x < 0.0, "the edge it reckons with": tip.distance_to(sword.view.along_blade(1.0)) < 0.05},
		{"sword": eye * sword.view.pivot.global_position, "gun": eye * gun.view.muzzle.global_position, "tip": tip, "reckoned": sword.view.along_blade(1.0)})
	await _ready_again(player)
	var slashed := [false]
	var shots := await _shots_of(gun, func() -> void:
		await _click("fire")
		slashed[0] = sword.swinging())
	await _ready_again(player)
	var cut := [false]
	var none := await _shots_of(gun, func() -> void:
		await _click("aim")
		cut[0] = sword.swinging())
	_check("two weapons: after that left click shoots and right click slashes", shots == 1 and not slashed[0] and cut[0] and none == 0, [shots, slashed, cut, none])
	await _ready_again(player)
	ars.swap_hands()
	await _ready_again(player)
	_check("two weapons: once more, and they're back", ars.hand_of(sword) == LEFT, ars.main_side)

	# A click while they change hands belongs to one of them: the one that comes up there.
	var once := await _shots_of(gun, func() -> void:
		ars.swap_hands()
		await _frames(1)
		await _click("aim", 2)
		await _until(func() -> bool: return not ars.swapping, 60)
		await _frames(6)
		cut[0] = sword.swinging())
	_check("two weapons: a click while they change hands is for the weapon that comes up there, not for both", once == 0 and cut[0] and ars.hand_of(sword) == RIGHT, [once, cut, ars.main_side])
	await _ready_again(player)
	var b := InputEventKey.new()
	b.physical_keycode = KEY_B
	b.keycode = KEY_B
	b.ctrl_pressed = true
	b.pressed = true
	player.loadout._input(b)
	await _ready_again(player)
	_check("two weapons: B works while you hold Ctrl (sliding)", ars.hand_of(sword) == LEFT, ars.main_side)


## What goes with what.
func _pairing_checks(player, ars, gun, sword, slots: Array) -> void:
	var rifle: int = slots[2]
	await _click("fire", 2)
	ars.switch_to(rifle)
	await _frames(2)
	var goes_on: bool = sword.swinging() and ars.changing(gun) and not ars.changing(sword)
	await _ready_again(player)
	_check_all("two weapons: another gun comes into the gun's hand only: your slash goes on", {
		"goes on": goes_on, "the rifle": ars.weapon == slots[0] and ars.other == rifle and gun.def().id == &"rifle" and gun.inst.slot == rifle})
	var hammer := _slot(&"hammer")
	if ars.loadout().has(hammer):
		ars.switch_to(hammer)
		await _ready_again(player)
		var alone: bool = not ars.paired() and ars.weapon == hammer and not gun.in_hand() and not sword.in_hand()
		ars.switch_to(slots[0])
		await _ready_again(player)
		_check("two weapons: a hammer takes both hands; picking the sword after it brings the last gun back too", alone and ars.weapon == slots[0] and ars.other == rifle, [alone, ars.weapon, ars.other])
	else:
		_check("two weapons: (the hammer is carried in the tests)", false, ars.loadout())
	ars.switch_to(rifle)
	await _ready_again(player)
	var lab = root.get_node("Lab")
	lab.set_value("Sword", "enabled", false)
	await _ready_again(player)
	var gun_only: Array = [ars.paired(), ars.weapon, gun.in_hand(), ars.hand_of(gun)]
	lab.set_value("Sword", "enabled", null)
	await _ready_again(player)
	_check("two weapons: without a blade you hold that gun alone; the blade back, it's in your other hand again",
		gun_only == [false, rifle, true, 0] and ars.paired() and ars.weapon == slots[0] and ars.other == rifle, [gun_only, ars.weapon, ars.other])

	# Through a door, or a restart: you leave, and the next place's hands start from what is remembered. The Lab turns the rifle on last.
	ars._exit_tree()
	lab.set_value("Assault rifle", "in_loadout", false)
	ars.weapon = _slot(ars.left_with)
	ars.other = -1
	ars._brought = ars.weapon
	ars._last_of[WeaponDef.Kind.GUN] = rifle
	ars.loadout_changed()
	var before: int = ars.other
	lab.set_value("Assault rifle", "in_loadout", null)
	await _frames(2)
	_check("two weapons: the gun you left with comes along to the next place, even when it's turned on a moment after you're there",
		before == slots[1] and ars.weapon == slots[0] and ars.other == rifle, [before, ars.weapon, ars.other])
	ars.switch_to(slots[1])
	await _ready_again(player)


## Scrolling and the ring only offer what isn't in your hands.
func _picking_checks(player, ars, slots: Array) -> void:
	var lo = player.loadout
	var seen: Array[int] = []
	for i in 4:
		lo._scroll(1)
		var now: Array = [ars.coming(), ars.other_to]
		await _ready_again(player)
		if now == [slots[0], slots[1]] and i == 0:
			break
		seen.append(ars.other if ars.paired() else ars.weapon)
	var doubles := 0
	for i in range(1, seen.size()):
		doubles += int(seen[i] == seen[i - 1])
	_check("two weapons: scrolling always brings something new", seen.size() == 4 and doubles == 0, seen)
	var owned: Array = ars.loadout()
	var guns: Array = owned.filter(func(s: int) -> bool: return Weapons.def(s).kind == WeaponDef.Kind.GUN)
	ars.switch_to(guns[0])
	await _ready_again(player)
	lo._scroll(1)
	await _frames(1)
	lo._scroll(1)
	await _ready_again(player)
	_check("two weapons: two quick notches of the wheel are two guns on", ars.weapon == slots[0] and ars.other == owned[owned.find(guns[0]) + 2], [guns, owned, ars.weapon, ars.other])
	if ars.loadout().has(_slot(&"hammer")):
		ars.switch_to(_slot(&"hammer"))
		await _ready_again(player)
		lo._scroll(1)
		await _ready_again(player)
		var last: int = _slot(&"hammer")
		var next: Array = owned.slice(owned.find(last) + 1) + owned.slice(0, owned.find(last))
		next.erase(slots[0])
		_check("two weapons: scrolling on from a hammer brings the next weapon, not the last gun again", ars.coming() == next[0] or ars.other == next[0], [owned, next, ars.weapon, ars.other])
	ars.switch_to(slots[1])
	await _ready_again(player)
	var hud = get_first_node_in_group("hud")
	hud._changed.erase("weapon")
	await process_frame
	ars.switch_to(slots[2] if ars.other != slots[2] else slots[1])
	await process_frame
	await process_frame
	_check("two weapons: another gun beside your sword shows its name on the screen", hud._changed.has("weapon"), hud._changed)
	ars.switch_to(slots[1])
	await _ready_again(player)
	var hints: String = get_first_node_in_group("hud").key_hints._two_weapon_keys()
	_check_all("two weapons: the ring is on its own button, and the key list says each hand's", {"button": lo.radial_action() == &"weapon_radial_two",
		"hints": hints.begins_with("LMB slash · RMB shoot · F guard · R ") and hints.ends_with("B swap hands")}, {"hints": hints})


# ---------------------------------------------------------------- the cut bullet

func _cut_bullet_checks(player) -> void:
	var lab = root.get_node("Lab")
	var ars = player.arsenal
	var gun = player.gun
	await _floor(player)
	_two(true)
	await _ready_again(player)
	var first = _spawn_fighter(AT + Vector3(0, 0, -14))
	var second = _spawn_fighter(AT + Vector3(9, 0, -14))
	for f in [first, second]:
		f.health.max_health = 1.0e5
		f.health.health = 1.0e5
	await _frames(10)
	var hits := []
	for f in [first, second]:
		f.hit_taken.connect(func(h: HitInfo, _r: HitResult) -> void: hits.append({who = f, what = h.action, damage = h.amount, cut = h.cut, at = h.at}))
	var cuts := [0]
	player.did.connect(func(what: StringName) -> void: cuts[0] += int(what == &"bullet_cut"))

	# Shoot, then cut.
	await _shoot_and(player, first, 6, true, first)
	var whole: Array = hits.filter(func(h: Dictionary) -> bool: return h.what != &"half")
	var halves: Array = hits.filter(func(h: Dictionary) -> bool: return h.what == &"half")
	_check_all("cut bullet: shoot, then cut: the bullet hits as ever, and both halves hit too, each like the whole one, along your cut", {
		"cut": cuts[0] == 1, "one shot": whole.size() == 1, "two halves": halves.size() == 2,
		"as hard": halves.all(func(h: Dictionary) -> bool: return is_equal_approx(h.damage, whole[0].damage)), "along the cut": halves.all(func(h: Dictionary) -> bool: return h.cut != null and h.cut.by_bullet),
		"where you aim, though the slash turns the view": halves.all(func(h: Dictionary) -> bool: return absf(h.at.x - whole[0].at.x) < 0.06)}, {"hits": hits})

	# They go where you look as you cut, not where you shot.
	hits.clear()
	await _shoot_and(player, first, 6, true, second)
	_check("cut bullet: the halves fly where you look when you cut", hits.size() == 3 and hits[0].who == first and hits[1].who == second and hits[2].who == second, hits)

	# Both clicked at once, and too late.
	hits.clear()
	cuts[0] = 0
	await _shoot_and(player, first, 0, true, first)
	var at_once: Array = [cuts[0], hits.size()]
	hits.clear()
	cuts[0] = 0
	await _shoot_and(player, first, ceili(player.cut_bullet.hang_time * 60.0) + 6, true, first)
	_check("cut bullet: both buttons at once works too; once the line is gone there's nothing to cut", at_once == [1, 3] and cuts[0] == 0 and hits.size() == 1, [at_once, cuts, hits])

	# Three bullets in one slash: all three are cut, and the screen shakes once.
	hits.clear()
	cuts[0] = 0
	await _ready_again(player)
	player.head.rotation.x = deg_to_rad(60.0)   # (nobody there: the slash and the halves shake nothing)
	await _frames(20)
	await _click("aim")
	for i in 2:
		player.cut_bullet._hanging.append({shot = gun.last_shot, left = 0.3, lines = []})
	player.camera._trauma = 0.0
	var most := [0.0]
	Input.action_press("fire")
	for i in 20:
		await _frames(1)
		most[0] = maxf(most[0], player.camera._trauma)
	Input.action_release("fire")
	_check("cut bullet: three bullets in one slash are all cut, but it shakes and freezes once", cuts[0] == 3 and most[0] > 0.0 and most[0] < player.cut_bullet.cut_shake * player.camera.shake_multiplier * 2.0, [cuts, most])
	player.head.rotation.x = 0.0

	# Its settings.
	hits.clear()
	lab.set_value("Cut bullet", "half_damage", 0.5)
	await _shoot_and(player, first, 4, true, first)
	lab.set_value("Cut bullet", "half_damage", null)
	var softer: bool = hits.size() == 3 and is_equal_approx(hits[1].damage, hits[0].damage * 0.5)
	hits.clear()
	lab.set_value("Cut bullet", "on", false)
	await _shoot_and(player, first, 4, true, first)
	lab.set_value("Cut bullet", "on", null)
	_check("cut bullet: half as hard when you set it so, and nothing with it off", softer and hits.size() == 1, [softer, hits])

	# With the hands the other way round.
	ars.swap_hands()
	await _ready_again(player)
	hits.clear()
	await _shoot_and(player, first, 6, true, first)
	_check("cut bullet: the same with the gun in your left hand", hits.size() == 3 and ars.hand_of(gun) == LEFT, hits)
	ars.swap_hands()
	await _ready_again(player)

	# Who a half kills falls apart along the cut.
	hits.clear()
	var died_by := []
	first.died.connect(func() -> void: died_by.append(first.death.cut))
	first.health.health = 1.0
	await _shoot_and(player, second, 6, true, first)   # (the bullet itself goes elsewhere)
	_check("cut bullet: a half that kills cuts him apart", hits.size() >= 2 and hits[0].who == second and hits[1].who == first and died_by.size() == 1 and died_by[0] != null, [died_by, hits])
	_two(false)
	await _frames(20)
	cuts[0] = 0
	await _hold_weapon(player, _slot(&"pistol"))
	_aim_at(player, _combat().center(second))
	await _click("fire")
	await _frames(30)
	_check("cut bullet: holding one weapon there's nothing hanging in the air", cuts[0] == 0 and player.cut_bullet._hanging.is_empty())



## One shot at `at`, `ticks` later a slash (if `cut`) while looking at `then`; all of it over when it returns.
func _shoot_and(player, at, ticks: int, cut: bool, then) -> void:
	await _ready_again(player)
	var ars = player.arsenal
	var shoot: String = "aim" if ars.hand_of(player.gun) == RIGHT else "fire"
	var slash: String = "fire" if shoot == "aim" else "aim"
	_aim_at(player, _combat().center(at))
	await _frames(3)
	Input.action_press(shoot)
	if ticks > 0:
		await _frames(2)
		Input.action_release(shoot)
		_aim_at(player, _combat().center(then))
		await _frames(maxi(ticks - 2, 1))
	if cut:
		Input.action_press(slash)
	await _frames(3)
	Input.action_release(slash)
	Input.action_release(shoot)
	await _hitstop_over()
	await _frames(20)
