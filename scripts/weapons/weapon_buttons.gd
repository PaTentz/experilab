class_name WeaponButtons
extends RefCounted
## Your weapon buttons, handed to whoever works what's in your hands (Player.buttons). A handler
## asks about one of its weapon's actions (held(self, &"fire"), pressed(self, &"guard")): the
## weapon's file says which button that action is on (WeaponAction.button), so moving an action
## to another button is data. One that doesn't work what you hold gets nothing, so two handlers
## never both answer the same click. The Lab's test launcher, while on, takes right mouse.
## Reload (R) goes to what you hold.
## Clicks only count while the game has the mouse (live()); each handler asks that for what it
## starts (aiming a gun doesn't need it).

var player: Player
var always_read := false   ## (tests: clicks count without a window, where the mouse can't be captured)


func _init(p: Player) -> void:
	player = p


## Who gets right mouse: the test launcher while it's on, else what you hold.
func alt_taker() -> Node:
	var l: Node = player.test_launcher if player != null else null
	if l != null and l.get("on"):
		return l
	return player.held_handler() if player != null else null


func _mine(h: Node) -> bool:
	return h != null and player != null and player.held_handler() == h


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
	return player.arsenal.def() if player != null and player.arsenal != null else null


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
	var taker: Node = alt_taker() if a.button == WeaponAction.UseButton.SECOND else player.held_handler()
	if taker != h or not InputMap.has_action(a.input()):
		return ""
	if a.button == WeaponAction.UseButton.SECOND and not (h is TestLauncher) and d.second_now(player.arsenal.held_stats()) != a:   # (two on right mouse: only the one allowed now)
		return ""
	return a.input()


## The game has the mouse: clicks are for your weapons.
func live() -> bool:
	return always_read or Screens.has_mouse()


## (mid-switch) The button of `h`'s action `action_id` was just pressed while a weapon `h` works is
## on its way up: an early click, kept by `h` for the moment the switch ends.
func pressed_early(h: WeaponHandler, action_id: StringName) -> bool:
	if h == null or player == null or player.arsenal == null or not player.arsenal.swapping or not live():
		return false
	var d := Weapons.def(player.arsenal.swap_to)
	var a: WeaponAction = d.action(action_id) if h.works(d) else null
	return a != null and InputMap.has_action(a.input()) and Input.is_action_just_pressed(a.input())


func reload_pressed(h: Node) -> bool:
	return _mine(h) and not player.dash.stops_all() and InputMap.has_action("reload") and Input.is_action_just_pressed("reload")


## Right mouse is aiming a gun down its sights right now (sprint stops for it).
func aiming() -> bool:
	if player == null or player.gun == null:
		return false
	var d := player.arsenal.def()
	var hs := player.arsenal.held_stats()
	return d != null and hs != null and hs.can_aim() and held(player.gun, &"aim")
