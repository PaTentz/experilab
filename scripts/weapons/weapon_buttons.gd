class_name WeaponButtons
extends RefCounted
## Your weapon buttons, handed to whoever works what's in your hands (Player.buttons). A handler
## asks about one of its weapon's actions (held(self, &"fire"), pressed(self, &"guard")): the
## weapon's file says which button that action is on (WeaponAction.button), so moving an action
## to another button is data. One that doesn't work what you hold gets nothing, so two handlers
## never both answer the same click. The Lab's test launcher, while on, takes right mouse.
## Reload (R) goes to what you hold.
## Holding two weapons (Arsenal.two_weapons) each hand has a mouse button of its own, whatever is in it, and what was on
## right mouse goes to a key: GUARD (a blade's), SECOND (a gun's other shot, its aiming).
## Clicks only count while the game has the mouse (live()); each handler asks that for what it
## starts (aiming a gun doesn't need it).

const GUARD := "guard"            ## (F, the mouse's side buttons)
const SECOND := "second_ability"  ## (R)

var player: Player
var always_read := false   ## (tests: clicks count without a window, where the mouse can't be captured)


func _init(p: Player) -> void:
	player = p


## Who gets right mouse: the test launcher while it's on, else what you hold.
func alt_taker() -> Node:
	if player == null:
		return null
	return player.test_launcher if player.test_launcher != null and player.test_launcher.on else player.held_handler()


func _mine(h: Node) -> bool:
	return h is WeaponHandler and (h as WeaponHandler).in_hand()


## The button of `h`'s action `action_id` is down (false: not its weapon in your hands, or no
## such action).
func held(h: Node, action_id: StringName) -> bool:
	var i := _input_for(h, action_id)
	return i != "" and Input.is_action_pressed(i)


## The button of `h`'s action `action_id` was just pressed.
func pressed(h: Node, action_id: StringName) -> bool:
	var i := _input_for(h, action_id)
	return i != "" and Input.is_action_just_pressed(i)


## The weapon `h` works right now: the test launcher its own, everyone else what you hold.
func _def_of(h: Node) -> WeaponDef:
	if h is TestLauncher:
		return TestLauncher.DEF
	return player.arsenal.def_of(h as WeaponHandler) if player != null and player.arsenal != null else null


## The input (InputMap name) for `h`'s action, if `h` gets that button now; "" if not.
func _input_for(h: Node, action_id: StringName) -> String:
	if h == null or player == null or player.controls_locked:   # (hands locked: the 3-2-1)
		return ""
	var d := _def_of(h)
	var a: WeaponAction = d.action(action_id) if d != null else null
	if a == null:
		return ""
	if a.button == WeaponAction.UseButton.SECOND and player.dash.stops_all():   # (the guard, aiming, a second shot: once the dash is done)
		return ""
	if player.arsenal.paired() and not h is TestLauncher:
		return _with_two(h as WeaponHandler, a, d)
	var taker: Node = alt_taker() if a.button == WeaponAction.UseButton.SECOND else player.held_handler()
	if taker != h or not InputMap.has_action(a.input()):
		return ""
	if a.button == WeaponAction.UseButton.SECOND and not (h is TestLauncher) and d.second_now(player.arsenal.held_stats()) != a:   # (two on right mouse: only the one allowed now)
		return ""
	return a.input()


## Holding two: the button of the hand it's in, or the key of its second use. (The test launcher, while on, has right mouse.)
## None while that hand switches: a click then is an early one (pressed_early), for the hand the weapon comes up in.
func _with_two(h: WeaponHandler, a: WeaponAction, d: WeaponDef) -> String:
	if player.arsenal.changing(h):
		return ""
	var hand := player.arsenal.hand_of(h)
	var second := a.button == WeaponAction.UseButton.SECOND
	if hand == Arsenal.BOTH or (second and d.second_now(player.arsenal.stats_of(player.arsenal.slot_of(h))) != a):
		return ""
	if not second and hand == Arsenal.RIGHT and player.test_launcher != null and player.test_launcher.on:
		return ""
	return button_of(a, hand)


## The input `a` is on with its weapon in this hand (Arsenal.hand_of).
static func button_of(a: WeaponAction, hand: int) -> String:
	if hand == Arsenal.BOTH:
		return a.input()
	if a.button == WeaponAction.UseButton.SECOND:
		return GUARD if a.id == &"guard" else SECOND
	return "aim" if hand == Arsenal.RIGHT else "fire"


## The game has the mouse: clicks are for your weapons.
func live() -> bool:
	return always_read or Screens.has_mouse()


## (mid-switch) The button of `h`'s action `action_id` was just pressed while a weapon `h` works is
## on its way up: an early click, kept by `h` for the moment the switch ends.
func pressed_early(h: WeaponHandler, action_id: StringName) -> bool:
	if h == null or player == null or player.arsenal == null or not player.arsenal.changing(h) or not live():
		return false
	var d := Weapons.def(player.arsenal.coming_to(h))
	var a: WeaponAction = d.action(action_id) if d != null else null
	if a == null:
		return false
	var button := button_of(a, player.arsenal.hand_of(h, true))
	return InputMap.has_action(button) and Input.is_action_just_pressed(button)


func reload_pressed(h: Node) -> bool:
	return _mine(h) and not player.dash.stops_all() and Input.is_action_just_pressed("reload")


## Right mouse is aiming a gun down its sights right now (sprint stops for it).
func aiming() -> bool:
	if player == null or player.gun == null:
		return false
	var hs := player.arsenal.stats_of(player.arsenal.slot_of(player.gun))
	return hs != null and hs.can_aim() and held(player.gun, &"aim")
