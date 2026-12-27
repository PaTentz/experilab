extends "res://tests/helpers/fight_suite.gd"
## Two weapons at once, one in each hand (Arsenal.two_weapons; docs/weapons.md "Two weapons at once"), and what they do
## together: the cut bullet.

const AT := Vector3(0, 300, 1500)
const LEFT := -1
const RIGHT := 1


func sections() -> Array:
	return [
		section("twohands", "Two weapons at once: which goes with which, a mouse button for each hand, the guard's own keys, swapping hands", func() -> void: await _two_hands_checks(_p())),
		section("twobehind", "Two weapons at once, seen from behind: which hand holds what, a shot from either hand, in a slash and from behind the guard, the hook, the flask, one weapon again", func() -> void: await _behind_checks()).on_main(),
		section("twobehindswap", "Two weapons at once, seen from behind: swapping hands nothing of her jumps, and what a dash and a cut leave behind is on the right side", func() -> void: await _behind_swap_checks()).on_main(),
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
	player.style.reset()
	await _shoot_and(player, first, 6, true, first)
	var named: Array = player.style.feed.filter(func(e: Dictionary) -> bool: return String(e["text"]).ends_with("CUT BULLET")).map(func(e: Dictionary) -> int: return e["count"])
	var whole: Array = hits.filter(func(h: Dictionary) -> bool: return h.what != &"half")
	var halves: Array = hits.filter(func(h: Dictionary) -> bool: return h.what == &"half")
	_check_all("cut bullet: shoot, then cut: the bullet hits as ever, and both halves hit too, each like the whole one, along your cut", {
		"cut": cuts[0] == 1, "one shot": whole.size() == 1, "two halves": halves.size() == 2,
		"as hard": halves.all(func(h: Dictionary) -> bool: return is_equal_approx(h.damage, whole[0].damage)), "along the cut": halves.all(func(h: Dictionary) -> bool: return h.cut != null and h.cut.by_bullet),
		"where you aim, though the slash turns the view": halves.all(func(h: Dictionary) -> bool: return absf(h.at.x - whole[0].at.x) < 0.1)}, {"hits": hits})

	# They go where you look as you cut, not where you shot.
	_check("cut bullet: the style meter names it, once for both halves (CUT BULLET)", named == [1], player.style.feed)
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


# ---------------------------------------------------------------- the same from behind (third person): Keres holds both

const BEHIND := 40                 ## resources/modes/third_person.tres: its own small place, always from behind
const OPEN := Vector3(0, 0.1, 40)  ## room all round in that place
const HOOK_AT := Vector3(0, 0.1, 14)   ## (something overhead to hook there)
const SHARP := 3                   ## pictures for every one a test has: 180 a second
const KEYS: Array[String] = ["move_forward", "move_back", "move_left", "move_right", "jump", "dash", "fire", "aim", "guard", "grapple"]


func _behind_checks() -> void:
	var third = await _from_behind()
	var p = _p()
	var her = third.body.him
	_check("both weapons from behind: (you play Keres)", her is KeresFigure, her)
	var alone := await _stands(p, third)
	await _own_arm_checks(p, third)
	await _ready_again(p)
	for side: int in [LEFT, RIGHT]:
		await _sword_in(p, side)
		await _in_hands_checks(p, third, side)
		await _shot_from_behind_checks(p, third, side)
		await _hook_and_flask_checks(p, third, side)
	await _gun_beside_checks(p, third)
	await _broken_off_checks(p, third)
	await _alike_checks(p, third)
	await _other_gun_checks(p, third)
	await _dies_checks(p, third)
	# One weapon again: nothing of it is left.
	_two(false)
	p.arsenal.switch_to(_slot(&"sword"))
	await _ready_again(p)
	var again := await _stands(p, third)
	var off := _apart(alone, again)
	var others: Array = her.find_children("Other", "MeshInstance3D", true, false)
	_check_all("both weapons from behind: turned off, she holds one as before: in her right hand, the other one empty", {
		"not turned round": not her.mirrored and her.bones.transform == Transform3D.IDENTITY and _inside_out(her).is_empty(), "no gun": her._too == null and not her.held_too.visible and third.body._gun() == null,
		"her own hands": others.size() >= 6 and others.all(func(m: MeshInstance3D) -> bool: return not m.visible and (m.get_parent() as MeshInstance3D).layers == m.layers), "she stands the same": off < 0.05}, {"furthest off (m)": off, "hands": others.size()})
	p.arsenal.main_side = LEFT
	await _mode_back()


## Into the place that is always seen from behind, one weapon in her hand: the sword. Returns the ThirdPerson.
func _from_behind():
	await _switch_mode(BEHIND)
	var third = root.find_child("ThirdPerson", true, false)
	await _until(func() -> bool: return third != null and third.on, 60)
	var p = _p()
	p.buttons.always_read = true
	p.arsenal.main_side = LEFT
	p.arsenal.set_weapon(_slot(&"sword"))
	return third


func _sword_in(p, side: int) -> void:
	if p.arsenal.hand_of(p.sword) != side:
		p.arsenal.swap_hands()
	await _ready_again(p)


func _loaded(p) -> void:
	await _ready_again(p)
	p.gun.ammo = p.gun.stats.magazine_size
	await _until(func() -> bool: return not p.gun.reloading, 200)


## The button of the hand that holds it.
func _button_of(p, handler) -> String:
	return "aim" if p.arsenal.hand_of(handler) == RIGHT else "fire"


## She stands at `at`, long enough to be still; then where her parts are (_parts).
func _stands(p, third, at := OPEN) -> Dictionary:
	for k in KEYS:
		Input.action_release(k)
	_put(p, at)
	p.rotation.y = 0.0
	p.head.rotation.x = 0.0
	third.body.fresh()
	third.body.him._clock = 0.0   # (she breathes, and left alone she looks about)
	third.body._state.busy = 0.0
	await _frames(60)
	return _parts(third.body)


## Where that arm ends (RIGHT, LEFT: really that one, as you see her), in the world.
func _wrist(bones: Skeleton3D, side: int) -> Vector3:
	return bones.global_transform * bones.get_bone_global_pose(5 if side == RIGHT else 7) * Vector3(0.0, -BodyArm.FORE, 0.0)


func _tip(her) -> Vector3:
	return her.held.global_transform * Vector3(0.0, SwordModel.LENGTH, 0.0)


## All of her that's drawn, by name -> where it is as she faces it (metres; +x is to her right, -z ahead).
func _parts(body) -> Dictionary:
	var her = body.him
	var to := Transform3D(Basis(Vector3.UP, body.facing), body.global_position).affine_inverse()
	var out := {"tip": to * _tip(her), "handle": to * her.held.global_position, "wrist_r": to * _wrist(her.bones, RIGHT), "wrist_l": to * _wrist(her.bones, LEFT)}
	for b in her.bones.get_bone_count():
		out[String(her.bones.get_bone_name(b))] = to * (her.bones.global_transform * her.bones.get_bone_global_pose(b).origin)
	if her._too != null and her.held_too.visible:
		out["grip"] = to * her._too.friend_hand(false).global_position
		out["muzzle"] = to * her._too.muzzle().global_position
	return out


## How far apart the two are that differ most; `mirrored`: `b` is looked at in a mirror.
func _apart(a: Dictionary, b: Dictionary, mirrored := false) -> float:
	var most := 0.0
	for what: String in a:
		var its := what
		if mirrored and what.ends_with("_r"):
			its = what.trim_suffix("_r") + "_l"
		elif mirrored and what.ends_with("_l"):
			its = what.trim_suffix("_l") + "_r"
		most = maxf(most, (a[what] as Vector3).distance_to((b[its] as Vector3) * (Vector3(-1.0, 1.0, 1.0) if mirrored else Vector3.ONE)))
	return most


## Pieces of her that are drawn as in a mirror: what's painted on them would be the wrong way round.
func _inside_out(her) -> Array:
	var pieces: Array = her.bones.get_children() + [her._too]
	for hand: Node3D in her.hands:
		pieces.append_array(hand.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.layers != 0))
	return pieces.filter(func(n: Variant) -> bool: return n is Node3D and n.is_visible_in_tree() and n.global_basis.determinant() < 0.0)


## The meshes of hands that are drawn at the end of that arm, by their files ("hand_gun_l").
func _hands_drawn(her, side: int) -> Array:
	var out := []
	for hand: Node3D in her.hands:
		for m: MeshInstance3D in hand.find_children("*", "MeshInstance3D", true, false):
			if m.is_visible_in_tree() and m.layers != 0 and m.global_position.distance_to(_wrist(her.bones, side)) < 0.08:
				out.append(m.mesh.resource_path.get_file().get_basename())
	return out


func _in_hands_checks(p, third, side: int) -> void:
	var her = third.body.him
	var now := await _stands(p, third)
	var its: Vector3 = now["wrist_l" if side == LEFT else "wrist_r"]
	var guns: Vector3 = now["wrist_r" if side == LEFT else "wrist_l"]
	var of := {LEFT: _hands_drawn(her, LEFT), RIGHT: _hands_drawn(her, RIGHT)}
	var head: Vector3 = -(her.bones.global_transform * her.bones.get_bone_global_pose(3)).basis.z.normalized()
	_check_all("both weapons from behind: the sword in her %s hand, the gun in the other, as in your own view" % ["left" if side == LEFT else "right"], {
		"as you have them": p.arsenal.hand_of(p.sword) == side and signf(p.sword.view.along_blade(0.0).x) == side, "both seen": her.held.is_visible_in_tree() and her._too != null and her._too.is_visible_in_tree(),
		"the sword": now.handle.distance_to(its) < 0.14 and signf(now.handle.x) == side, "the gun": now.has("grip") and now.grip.distance_to(guns) < 0.14 and signf(now.grip.x) == -side,
		"a right side and a left one": ["wrist", "upper", "fore", "thigh", "shin", "foot"].all(func(part: String) -> bool: return now[part + "_r"].x > now[part + "_l"].x + 0.1),
		"a right hand and a left one": of[RIGHT].size() == 1 and String(of[RIGHT][0]).ends_with("_r") and of[LEFT].size() == 1 and String(of[LEFT][0]).ends_with("_l"),
		"closed on the gun": of[-side] == ["hand_gun_l" if side == RIGHT else "hand_gun_r"], "nothing as in a mirror": _inside_out(her).is_empty(), "she looks ahead": head.dot(-p.global_basis.z) > 0.8,
		"the gun hangs": her._gun_up == 0.0 and now.has("muzzle") and now.muzzle.y < now.grip.y - 0.1}, {"parts": now, "hands": of, "as in a mirror": _inside_out(her)})


## A shot has the gun up at the crosshair in its very picture, whichever way she runs, and the flash and the streak are at its barrel. In a slash and from behind the guard, too: those go on.
func _shot_from_behind_checks(p, third, side: int) -> void:
	var her = third.body.him
	var hand := "right" if side == LEFT else "left"
	var shoot := _button_of(p, p.gun)
	var off := func() -> Vector2:   # (degrees the gun points beside the crosshair, and over it)
		var to: Vector3 = (third.view.aims_at - her._too.muzzle().global_position).normalized()
		var way: Vector3 = -her.held_too.global_basis.z.normalized()
		return Vector2(rad_to_deg(Vector2(way.x, way.z).angle_to(Vector2(to.x, to.z))), rad_to_deg(asin(way.y) - asin(to.y)))
	var shots := {}
	for go: String in ["", "move_forward", "move_left", "move_right", "move_back"]:
		await _loaded(p)
		await _stands(p, third)
		if go != "":
			Input.action_press(go)
		await _frames(35)
		var s := {"was": her._gun_up, "high": -9.0, "leaves": 180.0}
		var leaves := func(_from: Vector3, _to: Vector3, _enemy: bool, _wall: bool) -> void:
			s.high = p.gun.view.muzzle_at().y
			s.leaves = off.call().length()
		p.gun.shot.connect(leaves, CONNECT_ONE_SHOT)
		Input.action_press(shoot)
		s.flash = await _until(func() -> bool: return third.body._flash.visible, 30)
		Input.action_release(shoot)
		var first: Vector2 = off.call()
		s["at once"] = [snappedf(first.x, 0.1), snappedf(first.y, 0.1), her._gun_up]
		s.barrel = maxf(third.body._flash.global_position.distance_to(her._too.muzzle().global_position), p.gun.view.muzzle_at().distance_to(her._too.muzzle().global_position))
		s.then = 0.0
		s.turning = 0.0   # (she was running another way: she turns round to it as she shoots)
		for i in 30:
			await _frames(1)
			s.turning = maxf(s.turning, absf(off.call().x))
			if i >= 24:
				s.then = maxf(s.then, off.call().length())
		s.first_high = absf(s.high - p.gun.view.muzzle_at().y)   # (its kick is over)
		await _frames(16)   # (0.8 s after it, on her way back to running)
		s.still = her._gun_up
		p.gun.shot.connect(leaves, CONNECT_ONE_SHOT)
		s.leaves_then = -1.0
		var first_left: float = s.leaves
		Input.action_press(shoot)
		await _until(func() -> bool: return third.body._flash.visible, 30)
		Input.action_release(shoot)
		s.leaves_then = s.leaves
		s.leaves = first_left
		s.again = absf(off.call().x)
		s.high = s.first_high
		await _frames(100)
		s.down = her._gun_up
		shots[go if go != "" else "standing"] = s
	var all := shots.values()
	_check_all("both weapons from behind: a shot out of her %s hand has the gun up at the crosshair in its very picture, whichever way she runs, then it goes down again" % hand, {
		"it hung": all.all(func(s: Dictionary) -> bool: return s.was == 0.0 and s.flash), "up at once": all.all(func(s: Dictionary) -> bool: return s["at once"][2] == 1.0 and absf(s["at once"][0]) < 8.0 and s["at once"][1] > -4.0),
		"the bullet left from there": all.all(func(s: Dictionary) -> bool: return s.high < 0.15 and s.leaves < 3.0), "on it as she turns round to it": all.all(func(s: Dictionary) -> bool: return s.turning < 8.0),
		"flash and streak at its barrel": all.all(func(s: Dictionary) -> bool: return s.barrel < 0.02), "then at it": all.all(func(s: Dictionary) -> bool: return s.then < 4.0), "the next one too": all.all(func(s: Dictionary) -> bool: return s.leaves_then < 8.0 and s.leaves_then != s.leaves and s.again < 8.0), "down again": all.all(func(s: Dictionary) -> bool: return s.down == 0.0)}, shots)

	var lab = root.get_node("Lab")
	lab.set_value("Cut bullet", "on", false)   # (it freezes the game for a blink)
	var paths := []
	for shot: bool in [false, true]:
		await _loaded(p)
		await _stands(p, third)
		var path := {"tip": [], "t": [], "up": 0, "step": -1}
		var slash := _button_of(p, p.sword)
		Input.action_press(slash)
		for f in 34:
			if f == 2:
				Input.action_release(slash)
			if shot and f == 5:
				Input.action_press(shoot)
			if f == 8:
				Input.action_release(shoot)
			await _frames(1)
			if third.body._state.act == "swing" and third.body._state.act_t < third.body._state.act_length:
				path.tip.append(_parts(third.body).tip)
				path.t.append(third.body._state.act_t)
			path.step = maxi(path.step, p.sword.swing.step)
			path.up = maxi(path.up, int(her._gun_up == 1.0))
		paths.append(path)
	lab.set_value("Cut bullet", "on", null)
	var far := 0.0
	for i in mini(mini(paths[0].tip.size(), paths[1].tip.size()), 18):   # (the cut and the end of its swing. After it her chest turns to the crosshair with the gun)
		far = maxf(far, (paths[0].tip[i] as Vector3).distance_to(paths[1].tip[i]))
	_check_all("both weapons from behind: a shot in the middle of a slash (gun in her %s hand): the gun goes up and the slash goes on as without it" % hand, {
		"she slashed": paths[0].tip.size() > 18 and paths[1].tip.size() > 18, "the same slash": paths[0].step == paths[1].step, "she shot": paths[0].up == 0 and paths[1].up == 1,
		"it went on": paths[0].t == paths[1].t, "the blade goes the same way": far < 0.05}, {"furthest off its way (m)": far, "pictures": paths.map(func(w: Dictionary) -> int: return w.tip.size()), "steps": paths.map(func(w: Dictionary) -> int: return w.step)})

	await _loaded(p)
	var g := {"guards": 0, "up": 0, "shots": 0}
	Input.action_press("guard")
	await _frames(14)
	g.shots = await _shots_of(p.gun, func() -> void:
		await _click(shoot)
		for i in 10:
			await _frames(1)
			g.guards += int(third.body._state.guard and her._guard > 0.9)
			g.up += int(her._gun_up == 1.0))
	Input.action_release("guard")
	_check("both weapons from behind: she shoots with her %s hand from behind her guard" % hand, g.shots == 1 and g.guards == 10 and g.up == 10, g)
	await _ready_again(p)


## The hook's chain comes out of the hand with the gun, and that hand drinks: the gun is away for that long.
func _hook_and_flask_checks(p, third, side: int) -> void:
	var her = third.body.him
	await _stands(p, third, HOOK_AT)
	p.head.rotation.x = 1.35
	await _frames(20)
	var h := {"out": 0, "off": 0.0, "launcher": 0, "gun": 0}
	Input.action_press("grapple")
	for f in 40:
		await _frames(1)
		var gear = p.grapple.gear
		if third.body._state.rope is Vector3 and gear != null and gear.chain.visible:
			h.out += 1
			h.off = maxf(h.off, ((gear.chain.material_override as ShaderMaterial).get_shader_parameter("from") as Vector3).distance_to(_wrist(her.bones, -side)))
			h.launcher += int(her.launcher.is_visible_in_tree())
			h.gun += int(her._too.is_visible_in_tree())
	Input.action_release("grapple")
	p.head.rotation.x = 0.0
	await _until(func() -> bool: return p.is_on_floor() and not p.grapple.is_busy(), 200)
	_check_all("both weapons from behind: the hook's chain comes from the wrist of her %s hand, the gun stays in it" % ["right" if side == LEFT else "left"], {"thrown": h.out > 8, "from there": h.off < 0.12, "no launcher": h.launcher == 0, "the gun": h.gun == h.out}, h)

	await _stands(p, third)
	var d := {"drinks": 0, "gun": 0, "sword": 0}
	p.souls_rules = true
	p.health = 20.0
	d.used = p.items.use(&"use")
	for f in 40:
		await _frames(1)
		if third.body._state.drinking:
			d.drinks += 1
			d.gun += int(her._too.is_visible_in_tree())
			d.sword += int(her.held.is_visible_in_tree())
	await _until(func() -> bool: return p.items.busy() == null, 120)
	await _frames(20)
	p.souls_rules = false
	p.health = p.max_health
	_check_all("both weapons from behind: she drinks with the hand the gun is in: it's away till she has drunk", {"she drinks": d.used and d.drinks > 20, "gun away": d.gun == 0, "sword there": d.sword == d.drinks, "back": her._too.is_visible_in_tree()}, d)

	# Both at once.
	await _stands(p, third, HOOK_AT)
	p.head.rotation.x = 1.35
	p.souls_rules = true
	p.health = 20.0
	p.items.refill_all()
	var b := {"both": 0, "launcher": 0, "after": 0}
	Input.action_press("grapple")
	await _until(func() -> bool: return third.body._state.rope is Vector3, 60)
	b.used = p.items.use(&"use")
	for f in 90:
		await _frames(1)
		b.both += int(third.body._state.drinking and third.body._state.rope is Vector3)
		b.launcher += int(her.launcher.is_visible_in_tree())
		b.after += int(not third.body._state.drinking and her._too.is_visible_in_tree())
	Input.action_release("grapple")
	p.head.rotation.x = 0.0
	p.souls_rules = false
	p.health = p.max_health
	await _until(func() -> bool: return p.is_on_floor() and not p.grapple.is_busy(), 200)
	_check_all("both weapons from behind: drinking on the hook leaves no launcher behind", {"both at once": b.used and b.both > 10, "then the gun is back": b.after > 10, "no launcher": b.launcher == 0}, b)


## What her gun does while her blade spins her, or while she runs another way: a slash that turns her right round, a bullet tossed up, and what flies under the crosshair.
func _gun_beside_checks(p, third) -> void:
	var her = third.body.him
	var lab = root.get_node("Lab")
	await _sword_in(p, LEFT)
	await _loaded(p)
	await _stands(p, third)
	# The big slash of a combo, right after a shot: the arm with the gun doesn't sweep through her or stick out behind her.
	var s := {"up": 0.0, "spins": 0, "out behind": 0.0}
	var slash := _button_of(p, p.sword)
	for i in 40:
		if third.body._state.act == "swing" and third.body._state.swing != null and third.body._state.swing.is_big():
			break
		await _click(slash)
		await _frames(3)
	var shoot := _button_of(p, p.gun)
	Input.action_press(shoot)
	await _frames(2)
	Input.action_release(shoot)
	for f in 60:
		await _frames(1)
		var turned := clampf(her._flip_t / her._flip_len, 0.0, 1.0) if her.flipping() else 0.0
		if her.flipping():
			s.up = maxf(s.up, her._gun_up)
			if turned > 0.25 and turned < 0.75:
				s.spins += 1
				var arm: Vector3 = (her._chest_in.basis * ((her._hand_at[1] as Transform3D).origin - her._shoulder(1))).normalized()
				s["out behind"] = maxf(s["out behind"], arm.z if arm.y > -0.5 else 0.0)
	_check_all("both weapons from behind: a slash spins her right round with the gun just shot: it's down by her side for the turn", {"she shot": s.up > 0.5, "she spins": s.spins > 4, "not out behind her": s["out behind"] < 0.35}, s)

	# A bullet tossed up as she runs towards you: she stays turned to it.
	lab.set_value("Pistol", "right_mouse", 1)
	await _loaded(p)
	await _stands(p, third)
	Input.action_press("move_back")
	await _frames(35)
	var before := get_nodes_in_group("shots").size()
	await _click("second_ability")
	var t := {"tossed": get_nodes_in_group("shots").size() - before, "beside it": 0.0}
	await _frames(8)
	for f in 20:
		await _frames(1)
		var way: Vector3 = -her.held_too.global_basis.z
		var to: Vector3 = third.view.aims_at - her._too.muzzle().global_position
		t["beside it"] = maxf(t["beside it"], rad_to_deg(absf(Vector2(way.x, way.z).angle_to(Vector2(to.x, to.z)))))
	t.up = her._gun_up
	Input.action_release("move_back")
	_check_all("both weapons from behind: tossing a bullet as she runs the other way she turns round to it and stays turned", {"tossed": t.tossed == 1, "up": t.up == 1.0, "on the crosshair": t["beside it"] < 8.0}, t)
	# And with that bullet under the crosshair, that's what a shot goes at.
	await _stands(p, third)
	await _loaded(p)
	await _click("second_ability")
	await _frames(12)
	var mine: Array = get_nodes_in_group("shots").filter(func(n: Node) -> bool: return n is Shot and not n.ended)
	var there := INF
	if not mine.is_empty():
		var view = third.view
		var ahead: Vector3 = -view.global_basis.z
		mine[-1].global_position = view.global_position + ahead * (maxf((p.camera.global_position - view.global_position).dot(ahead), 0.0) + 4.0)
		view.turn_his_eyes()
		there = view.aims_at.distance_to(mine[-1].global_position)
	_check("both weapons from behind: something of yours that flies under the crosshair can be shot", there < 0.01, [mine.size(), there])
	lab.set_value("Pistol", "right_mouse", null)

	# Close up to a wall, looking up, running along it: the gun points up as it goes off.
	await _loaded(p)
	await _stands(p, third)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(40.0, 8.0, 0.5)
	wall.add_child(shape)
	root.add_child(wall)
	wall.global_position = OPEN + Vector3(0.0, 4.0, -0.95)
	p.head.rotation.x = 0.25   # (this way, the camera coming after her, what's under the crosshair is right beside her)
	Input.action_press("move_right")
	await _frames(30)
	var w := {"runs aside": absf(third.body._state.look), "up": -90.0, "crosshair": 0.0, "far": 0.0}
	p.gun.shot.connect(func(_a: Vector3, _b: Vector3, _c: bool, _d: bool) -> void:
		w.up = rad_to_deg(asin(-her.held_too.global_basis.z.normalized().y))
		var to: Vector3 = third.view.aims_at - her._too.muzzle().global_position
		w.far = to.length()
		w.crosshair = rad_to_deg(asin(to.normalized().y)), CONNECT_ONE_SHOT)
	await _click(shoot)
	await _frames(4)
	Input.action_release("move_right")
	p.head.rotation.x = 0.0
	wall.queue_free()
	_check_all("both weapons from behind: right up at a wall, running along it, a shot up at it leaves a gun that points up", {"she ran aside": w["runs aside"] > 0.8, "near": w.far < 2.5, "up": w.up > 20.0}, w)

	# A bow is held by its grip.
	lab.set_value("Fire bow", "in_loadout", true)
	p.arsenal.switch_to(_slot(&"fire_bow"))
	await _ready_again(p)
	await _stands(p, third)
	var bow := {"held": third.body._too_slot == _slot(&"fire_bow"), "off its grip": INF}
	if bow.held:
		var hand: Vector3 = her.figure.global_transform * (her._hand_at[1] as Transform3D).origin
		bow["off its grip"] = hand.distance_to(her._too.friend_hand(true).global_position)
		bow["off its string"] = hand.distance_to(her._too.friend_hand(false).global_position)
	_check("both weapons from behind: she holds a bow by its grip, not by the string", bow.held and bow["off its grip"] < 0.03 and bow["off its string"] > 0.05, bow)
	p.arsenal.switch_to(_slot(&"pistol"))
	lab.set_value("Fire bow", "in_loadout", null)
	await _ready_again(p)


## Something else comes in between: a spin out of a cut broken off by a dash, a shot the moment the bottle is away, and which way a shell flies.
func _broken_off_checks(p, third) -> void:
	var her = third.body.him
	await _sword_in(p, LEFT)
	await _loaded(p)
	await _stands(p, third)
	var shoot := _button_of(p, p.gun)
	var slash := _button_of(p, p.sword)
	for i in 40:
		await _click(slash)
		await _frames(3)
		if third.body._state.act == "swing" and third.body._state.swing.is_big() and third.body._state.act_t < third.body._state.act_length:
			break
	await _click(shoot, 2)
	await _until(func() -> bool: return her.flipping() and her._flip_t / her._flip_len > 0.25, 60)
	var s := {"spins": her.flipping(), "up": her._gun_up, "still turned": 0, "arm out": -1.0, "across her": -1.0}
	Input.action_press("dash")
	for f in 12:
		await _frames(1)
		var arm: Vector3 = (her._chest_in.basis * ((her._hand_at[1] as Transform3D).origin - her._shoulder(1))).normalized()
		s["across her"] = maxf(s["across her"], arm.x)   # (-1: straight out on its own side, over 0: across her belly)
		if not her.flipping() and rad_to_deg(her._flip_rest.angle_to(Quaternion.IDENTITY)) > 40.0:
			s["still turned"] += 1
			s["arm out"] = maxf(s["arm out"], arm.x)
	Input.action_release("dash")
	_check_all("both weapons from behind: a dash breaks off her spin with the gun just shot: that arm stays out till she has turned back, it doesn't go across her", {
		"she spun, the gun up": s.spins and s.up == 1.0, "broken off": s["still turned"] > 1, "out": s["arm out"] < -0.8, "not across her": s["across her"] < 0.0}, s)
	await _ready_again(p)

	# (two ticks a picture: the first one puts the bottle away, the next one shoots)
	await _loaded(p)
	await _stands(p, third)
	p.souls_rules = true
	p.health = 20.0
	p.items.refill_all()
	var d := {"used": p.items.use(&"use"), "away": false, "shot": false, "up": 0.0, "beside it": 180.0}
	await _until(func() -> bool: return third.body._state.drinking and not her.held_too.visible, 60)
	var ticks := Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = 120
	p.gun.shot.connect(func(_a: Vector3, _b: Vector3, _c: bool, _d: bool) -> void:
		d.up = her._gun_up
		var to: Vector3 = (third.view.aims_at - her._too.muzzle().global_position).normalized()
		d["beside it"] = rad_to_deg((-her.held_too.global_basis.z.normalized()).angle_to(to)), CONNECT_ONE_SHOT)
	for tick in 300:
		await physics_frame
		if p.items.busy() == null:
			d.away = not her.held_too.visible
			d.shot = p.gun.try_fire()
			break
	Engine.physics_ticks_per_second = ticks
	p.souls_rules = false
	p.health = p.max_health
	_check_all("both weapons from behind: a shot the moment the bottle is away, no picture in between, leaves the raised gun", {"the gun was still away": d.used and d.away, "she shot": d.shot, "up, on the crosshair": d.up == 1.0 and d["beside it"] < 8.0}, d)
	await _ready_again(p)

	p.arsenal.switch_to(_slot(&"shotgun"))
	var shells: Array = root.get_node("Fx").shots.casings
	var flew := {}
	for side: int in [LEFT, RIGHT]:
		await _sword_in(p, side)
		await _loaded(p)
		await _stands(p, third)
		var last = shells.back() if not shells.is_empty() else null
		await _click(_button_of(p, p.gun))
		if not shells.is_empty() and not is_same(shells.back(), last):
			flew["gun right" if side == LEFT else "gun left"] = (shells.back().linear_velocity as Vector3).dot(her.held_too.global_basis.x)   # (m/s to the side its port is on)
	_check("both weapons from behind: a shell flies out of the side its port is on, whichever hand the gun is in", flew.size() == 2 and flew.values().all(func(v: float) -> bool: return v > 1.0), flew)
	p.arsenal.switch_to(_slot(&"pistol"))
	await _ready_again(p)


## The first time she has a weapon in each hand you get one arm more of your own: it isn't in the picture from behind, not even with the game stopped (the Lab).
func _own_arm_checks(p, third) -> void:
	var looks = p.looks
	if looks.left_weapon_arm != null:
		looks.left_weapon_arm.get_parent().free()
		looks.left_weapon_arm = null
	await _frames(3)
	var seen := func() -> Array:
		if looks.left_weapon_arm == null:
			return ["no arm"]
		return looks.left_weapon_arm.find_children("*", "VisualInstance3D", true, false).filter(func(v: VisualInstance3D) -> bool: return v.is_visible_in_tree() and (v.layers & third.view.cull_mask) != 0).map(func(v: Node) -> String: return v.name)
	paused = true
	_two(true)
	await _frames(4)
	var stopped: Array = seen.call()
	paused = false
	await _frames(4)
	_check("both weapons from behind: switched on with the game stopped, your own left arm isn't in the picture", stopped.is_empty() and (seen.call() as Array).is_empty(), {"stopped": stopped, "going on": seen.call()})


## With the sword in her left hand she does all of it as in a mirror.
func _alike_checks(p, third) -> void:
	var seen := {}
	for side: int in [LEFT, RIGHT]:
		await _sword_in(p, side)
		var poses := {"standing": await _stands(p, third)}
		Input.action_press("guard")
		await _frames(30)
		poses.guard = _parts(third.body)
		poses.guards = third.body._state.guard
		poses["blade goes"] = [signf(poses.guard.tip.x - poses.guard.handle.x), signf(p.sword.view.along_blade(1.0).x - p.sword.view.along_blade(0.0).x)]
		Input.action_release("guard")
		await _ready_again(p)
		await _stands(p, third)
		var slash := _button_of(p, p.sword)
		Input.action_press(slash)
		for f in 22:
			await _frames(1)
			if f in [3, 6, 9, 14, 20]:
				poses["slash %d" % f] = _parts(third.body)
		Input.action_release(slash)
		poses.step = p.sword.swing.step
		await _ready_again(p)
		seen[side] = poses
	var off := {}
	for pose: String in seen[LEFT]:
		if seen[LEFT][pose] is Dictionary:
			off[pose] = snappedf(_apart(seen[LEFT][pose], seen[RIGHT][pose], true), 0.001)
	_check_all("both weapons from behind: standing, in the guard and in a slash she is the same with the sword in her left hand, the other way round", {
		"she guarded": seen[LEFT].guards and seen[RIGHT].guards, "the same slash": seen[LEFT].step == seen[RIGHT].step, "the other way round": off.size() == 7 and off.values().max() < 0.06,
		"the blade lies as in your own view": seen[LEFT]["blade goes"][0] == seen[LEFT]["blade goes"][1] and seen[RIGHT]["blade goes"][0] == seen[RIGHT]["blade goes"][1]}, {"off (m)": off, "blade": [seen[LEFT]["blade goes"], seen[RIGHT]["blade goes"]]})


## Another gun: only its hand goes down for it. Swapping hands: both go down.
func _other_gun_checks(p, third) -> void:
	var her = third.body.him
	var ars = p.arsenal
	await _sword_in(p, LEFT)
	var was := await _stands(p, third)
	var goes := func() -> Dictionary:
		var s := {"sword down": 0.0, "gun down": 0.0, "handle": 0.0, "gun goes": 0.0}
		while ars.swapping:
			await _frames(1)
			var now := _parts(third.body)
			s["sword down"] = maxf(s["sword down"], third.body._state.changing)
			s["gun down"] = maxf(s["gun down"], third.body._state.changing_too)
			s.handle = maxf(s.handle, now.handle.distance_to(was.handle))
			s["gun goes"] = maxf(s["gun goes"], now.wrist_r.distance_to(was.wrist_r))
		return s
	ars.switch_to(_slot(&"rifle"))
	var gun: Dictionary = await goes.call()
	await _ready_again(p)
	var shown: Array = her.held_too.get_children().filter(func(m: Node) -> bool: return m is WeaponModel and m.is_visible_in_tree())
	_check_all("both weapons from behind: another gun: only that hand goes down for it, the sword stays up", {"gun": gun["gun down"] > 0.5 and gun["gun goes"] > 0.04, "sword": gun["sword down"] == 0.0 and gun.handle < 0.06,
		"it's the rifle": third.body._too_slot == _slot(&"rifle") and shown == [her._too] and _parts(third.body).grip.x > 0.0}, {"moves": gun, "shown": shown})
	ars.switch_to(_slot(&"pistol"))
	await _ready_again(p)
	was = await _stands(p, third)
	ars.swap_hands()
	var both: Dictionary = await goes.call()
	await _sword_in(p, LEFT)
	_check("both weapons from behind: swapping hands both go down", both["sword down"] > 0.5 and both["gun down"] > 0.5, both)


func _dies_checks(p, third) -> void:
	var her = third.body.him
	for side: int in [LEFT, RIGHT]:
		await _sword_in(p, side)
		await _stands(p, third)
		p.health = 0.0
		await _frames(40)
		var now := _parts(third.body)
		var dead: bool = third.body._state.dead
		var off := maxf(now.handle.distance_to(now["wrist_l" if side == LEFT else "wrist_r"]), now.grip.distance_to(now["wrist_r" if side == LEFT else "wrist_l"]) if now.has("grip") else INF)
		p.health = p.max_health
		var up := await _stands(p, third)
		_check_all("both weapons from behind: killed (sword %s) she still has each in its hand, and up again too" % ["left" if side == LEFT else "right"], {"she was dead": dead, "in her hands": off < 0.16,
			"up again": not third.body._state.dead and up.has("grip") and signf(up.handle.x) == side and signf(up.grip.x) == -side, "nothing as in a mirror": _inside_out(her).is_empty()}, {"off (m)": off})


# ---------------------------------------------------------------- ...swapping hands, and what she leaves behind

func _behind_swap_checks() -> void:
	var third = await _from_behind()
	var p = _p()
	var alone := await _one_cut(p, third)
	_two(true)
	await _ready_again(p)
	await _swap_jump_checks(p, third)
	for side: int in [LEFT, RIGHT]:
		await _sword_in(p, side)
		await _left_behind_checks(p, third, side, alone)
	_two(false)
	await _frames(20)
	p.arsenal.main_side = LEFT
	await _mode_back()


## Where her joints are in this picture, and the ends of her arms, from the floor under her.
func _joints(body) -> Dictionary:
	var out := {}
	var bones: Skeleton3D = body.him.bones
	for b in bones.get_bone_count():
		out[String(bones.get_bone_name(b))] = (bones.global_transform * bones.get_bone_global_pose(b)).origin - body.global_position
	out.wrist_r = _wrist(bones, RIGHT) - body.global_position
	out.wrist_l = _wrist(bones, LEFT) - body.global_position
	out.looks = bones.global_transform * bones.get_bone_global_pose(3) * Vector3(0.0, 0.0, -0.2) - body.global_position   # (her head turns, too)
	return out


## 180 pictures a second, as they play. The picture in which the weapons change hands (she's turned round left for right in it) is like the ones round it: nothing of her jumps.
func _swap_jump_checks(p, third) -> void:
	var her = third.body.him
	var seen := {}
	for what: String in ["standing", "running", "running aside", "in a slash", "in the air", "guarding", "a shot ago"]:
		for side: int in [LEFT, RIGHT]:
			await _sword_in(p, side)
			await _stands(p, third)
			var key: String = {"running": "move_forward", "running aside": "move_left", "in a slash": _button_of(p, p.sword), "in the air": "jump", "guarding": "guard", "a shot ago": _button_of(p, p.gun)}.get(what, "")
			Engine.time_scale = 1.0 / SHARP
			if key != "":
				Input.action_press(key)
			var fast := 0.0   # (how far a piece of her goes in a picture of the slash itself)
			var was := _joints(third.body)
			for i in {"running": 40, "running aside": 40, "in a slash": 5, "in the air": 14, "guarding": 20, "a shot ago": 4}.get(what, 1) * SHARP:
				await _frames(1)
				var now := _joints(third.body)
				for joint: String in now:
					fast = maxf(fast, now[joint].distance_to(was[joint])) if what == "in a slash" else 0.0
				was = now
			var s := {"usual": snappedf(fast, 0.001), "flip": -1.0, "piece": "", "so": {"running": her._steps > 0.9, "running aside": her._steps > 0.9, "in a slash": third.body._cutting(), "in the air": not p.is_on_floor(), "guarding": third.body._state.guard, "a shot ago": her._gun_up == 1.0}.get(what, true)}
			var turned: bool = her.mirrored
			p.arsenal.swap_hands()
			for i in 24 * SHARP:
				await _frames(1)
				var now := _joints(third.body)
				var most := 0.0
				var piece := ""
				for joint: String in now:
					if now[joint].distance_to(was[joint]) > most:
						most = now[joint].distance_to(was[joint])
						piece = joint
				if her.mirrored != turned:
					turned = her.mirrored
					s.flip = snappedf(most, 0.001)
					s.over = third.body._state.act_t >= third.body._state.act_length
					s.piece = piece
				else:
					s.usual = maxf(s.usual, snappedf(most, 0.001))
				was = now
			Engine.time_scale = 1.0
			if key != "":
				Input.action_release(key)
			await _until(func() -> bool: return p.is_on_floor(), 120)
			seen["%s, sword %s" % [what, "left" if side == LEFT else "right"]] = s
	var all := seen.values()
	_check_all("both weapons from behind: she's turned round left for right as the weapons change hands, and nothing of her jumps in that picture", {
		"she did it": all.all(func(s: Dictionary) -> bool: return s.so), "turned round": all.all(func(s: Dictionary) -> bool: return s.flip >= 0.0), "no jump": all.all(func(s: Dictionary) -> bool: return s.flip < maxf(s.usual * 1.5, 0.03)),
		"a slash is over, as yours is": all.all(func(s: Dictionary) -> bool: return s.over)}, seen)


## The shapes a dash leaves have the sword in the hand she has it in, and a cut's arc lies where the blade goes.
func _left_behind_checks(p, third, side: int, alone: Dictionary) -> void:
	var body = third.body
	var her = body.him
	var hand := "left" if side == LEFT else "right"
	await _stands(p, third)
	p.dash.charges = maxf(p.dash.charges, 1.0)
	var g := {"shapes": 0, "blade off (m)": 0.0, "other hand": INF, "as in a mirror": 0}
	Input.action_press("move_forward")
	await _frames(6)
	Input.action_press("dash")
	for i in 16:
		await _frames(1)
		for shape in body.left_behind._ghosts:
			if shape.node.visible and shape.blade.visible:
				g.shapes += 1
				g["blade off (m)"] = maxf(g["blade off (m)"], shape.blade.global_position.distance_to(_wrist(shape.bones, side)))
				g["other hand"] = minf(g["other hand"], shape.blade.global_position.distance_to(_wrist(shape.bones, -side)))
				g["as in a mirror"] += int(shape.bones.global_basis.determinant() < 0.0)
	Input.action_release("dash")
	Input.action_release("move_forward")
	await _frames(40)
	_check("both weapons from behind: the shapes a dash leaves have the sword in their %s hand" % hand, g.shapes > 3 and g["blade off (m)"] < 0.16 and g["other hand"] > 0.25 and g["as in a mirror"] == 0, g)

	var a := await _one_cut(p, third)
	_check_all("both weapons from behind: a cut from her %s hand: its arc lies where the blade goes, and it hits the way it's drawn, as with the sword alone" % hand, {
		"she cut": a.pictures > 4 and a.goes > 40.0, "on its arc": a["off (degrees)"] < alone["off (degrees)"] + 2.0, "from the side she has it on": signf(a.from) == signf(alone.from) * side and a.from != 0.0,
		"the way it hits": signf(a.across) == signf(alone.across) * side and signf(a.hits) == signf(alone.hits) * side}, {"it": a, "the sword alone": alone})


## One slash: how far the tip is off the arc, how far round it goes (degrees), and as you see it (below 0: left) where it starts, the way it goes across and the way it hits.
func _one_cut(p, third) -> Dictionary:
	var body = third.body
	await _ready_again(p)
	await _stands(p, third)
	var a := {"pictures": 0, "off (degrees)": 0.0, "goes": 0.0, "from": 0.0, "across": 0.0, "hits": 0.0}
	var from := Vector3.ZERO
	var before: int = body.arcs.drawn
	var slash := _button_of(p, p.sword)
	Engine.time_scale = 1.0 / SHARP
	Input.action_press(slash)
	for i in 30 * SHARP:
		await _frames(1)
		var cut: SwordSwing = body._state.swing
		if body._state.act != "swing" or cut == null or body._state.act_t < cut.cuts_from() or body._state.act_t > cut.cuts_till() or body.arcs.drawn == before:
			continue
		var newest = body.arcs._arcs.reduce(func(x, y): return x if x.time < y.time else y)
		var eye := Vector3(0.0, p.head.position.y, 0.0)
		var tip: Vector3 = (newest.node.global_transform.affine_inverse() * _tip(body.him) - eye).normalized()
		var least := 180.0
		var points: PackedVector3Array = newest.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for n in range(1, points.size(), 2):
			least = minf(least, rad_to_deg(tip.angle_to(points[n] - eye)))
		if a.pictures == 0:
			from = tip
			a.from = points[1].x
			a.across = points[points.size() - 1].x - points[1].x
			a.hits = p.sword.cut_plane().side.x
		a.pictures += 1
		a["off (degrees)"] = maxf(a["off (degrees)"], least)
		a.goes = rad_to_deg(tip.angle_to(from))
	Engine.time_scale = 1.0
	Input.action_release(slash)
	await _ready_again(p)
	return a
