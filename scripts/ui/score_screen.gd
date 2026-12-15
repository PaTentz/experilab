class_name ScoreScreen
extends CanvasLayer
## Tab, online: the scoreboard (Scoreboard: kills, deaths, assists this session) on a see-through
## panel over the game. Nothing freezes: the game goes on and you keep moving; the mouse is free
## for it (click a player for their story), so looking and shooting wait until you close it
## (Tab again). Offline Tab does nothing. Opening the pause menu, the Lab or a conversation
## closes it. (NetScore builds it: Net.score.screen.)

var is_open := false
var board: Scoreboard
var _panel: PanelContainer


## The look is a scene (scenes/ui/net/score_screen.tscn, the scoreboard in it): edit it there.
func _ready() -> void:
	_panel = %Panel
	board = %Scoreboard
	%Hint.text = "%s to close" % Keys.name_of("scoreboard", false, false)


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("scoreboard"):   # (Tab: the project's input map)
		return
	if is_open:
		set_open(false)
		get_viewport().set_input_as_handled()
	elif Net.online() and not _busy():
		set_open(true)
		get_viewport().set_input_as_handled()


## Centred near the top (the window may change size).
func _place() -> void:
	_panel.reset_size()
	var view := _panel.get_viewport_rect().size
	_panel.position = Vector2(roundf((view.x - _panel.size.x) * 0.5), 70.0)


## Something else has the screen (Tab does nothing then).
func _busy() -> bool:
	return Lab.is_open or Lab._console_open or Talk.is_open or Pause.is_open or Codex.is_open


func set_open(open: bool) -> void:
	if open == is_open:
		return
	is_open = open
	_panel.visible = open
	if open:
		board.refresh()
		_place()
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not Net.is_paused() and not _busy() and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	if is_open:
		_place()
	if is_open and (_busy() or not Net.online()):   # (the pause menu, the Lab... took over; or you left)
		set_open(false)
