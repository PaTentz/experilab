class_name Screens
extends RefCounted
## Who has the game and the mouse, and the one place the game is paused. Menus lie over each other (the Lab over the
## pause menu, an F9 note over both, the Codex over the pause menu), so none of them decides alone: each calls settle()
## as it opens or closes, and what's still open says whether the game waits and whether the mouse is free.
## What stops the game: the pause menu, the Lab (its own switch), an F9 note, an arcade machine. Talking to someone doesn't.

static var _hands_off := OS.get_cmdline_user_args().has("--no-mouse")
static var _pretend := false   ## --no-mouse: the game would have the mouse now


## Does anything open hold the game?
static func holds_game() -> bool:
	return Pause.is_open or (Lab.is_open and Lab.pause_when_open) or Telemetry.note_open() or _at_machine()


## Does anything open need the mouse?
static func needs_mouse() -> bool:
	return menu_up() or Lab.is_open or Net.score.screen.is_open or Pause.in_menu()


## A menu other than the Lab lies over the game, so the game's own keys don't count. (The Lab does let them through: you
## restart with it open to try what you just changed.)
static func menu_up() -> bool:
	return Pause.is_open or Codex.is_open or Telemetry.note_open() or Lab.console_open or _at_machine()


## The Lab or its console is open: they lie over every other menu and take the keys first.
static func lab_up() -> bool:
	return Lab.is_open or Lab.console_open


static func settle() -> void:
	if is_waiting() != holds_game():
		set_waiting(holds_game())
	if DisplayServer.get_name() != "headless":
		take_mouse(not needs_mouse())


## Stop the game, or let it go on. Online the world is everyone's and goes on: only your player waits.
static func set_waiting(on: bool) -> void:
	(Engine.get_main_loop() as SceneTree).paused = on and not Net.online()
	if Net.online():
		Net.hold_player(on)


## A menu holds the game (online: holds you). What only wants to know whether time stands still reads get_tree().paused.
static func is_waiting() -> bool:
	return Net.holding() if Net.online() else (Engine.get_main_loop() as SceneTree).paused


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


static func _at_machine() -> bool:
	var p := Players.local()
	return p != null and p.at_machine
