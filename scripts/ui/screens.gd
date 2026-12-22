class_name Screens
extends RefCounted
## Who has the game and the mouse. Menus lie over each other (the Lab over the pause menu, an F9
## note over both, the Codex over the pause menu), so none of them decides alone: each calls
## settle() as it opens or closes, and what's still open says whether the game waits and whether
## the mouse is free.


## Does anything open hold the game?
static func holds_game() -> bool:
	return Pause.is_open or (Lab.is_open and Lab.pause_when_open) or Telemetry.note_open() or _at_machine()


## Does anything open need the mouse?
static func needs_mouse() -> bool:
	return Pause.is_open or Lab.is_open or Lab._console_open or Codex.is_open or Telemetry.note_open() \
		or Net.score.screen.is_open or _at_machine() or Pause.in_menu()


static func settle() -> void:
	if Net.is_paused() != holds_game():
		Net.set_paused(holds_game())
	if DisplayServer.get_name() != "headless":
		take_mouse(not needs_mouse())


## The game takes the mouse (or lets go of it). Run with  -- --no-mouse  (tools/quiet_run.ps1) it only plays along:
## Windows locks the mouse for the whole screen, also from a window nobody sees, while the user plays something else.
static func take_mouse(on: bool) -> void:
	if _hands_off:
		_pretend = on
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


## The game has the mouse: clicks and moves are yours in it, not a menu's.
static func has_mouse() -> bool:
	return _pretend if _hands_off else Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


## Your clicks and keys count in the game: it has the mouse, or there is none to have (a headless test run).
static func game_has_mouse() -> bool:
	return has_mouse() or DisplayServer.get_name() == "headless"


static var _hands_off := OS.get_cmdline_user_args().has("--no-mouse")
static var _pretend := false


static func _at_machine() -> bool:
	var p := Players.local()
	return p != null and p.at_machine
