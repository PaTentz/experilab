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
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if needs_mouse() else Input.MOUSE_MODE_CAPTURED


static func _at_machine() -> bool:
	var p := Players.local()
	return p != null and p.at_machine
