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


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = PanelContainer.new()
	_panel.theme = UiStyle.theme()
	var look := StyleBoxFlat.new()   # (see-through: you see the game around and behind it)
	look.bg_color = Color(0.05, 0.03, 0.1, 0.62)
	look.set_corner_radius_all(10)
	look.set_content_margin_all(22)
	_panel.add_theme_stylebox_override("panel", look)
	add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	head.add_child(UiStyle.title("SCOREBOARD", 30))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var hint := UiStyle.line("%s to close" % Keys.name_of("scoreboard", false, false), 13, Color(1, 1, 1, 0.6))
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hint)
	board = Scoreboard.new()
	col.add_child(board)
	_panel.visible = false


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
