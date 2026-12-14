extends CanvasLayer
## Talking to NPCs, without stopping the game: their lines type out over their head (in the
## look of their own speech bubble), your answers come up just under the crosshair, and you
## keep moving and looking the whole time. Offline and online it works the same.
##   Talk.start(resource, cue, states, bubble)   states: what the dialogue can read and change
##                                               (e.g. [{"him": mind}]); bubble: the NPC's own
##                                               line label (where its lines show, in its colours)
## Each line shows whole at once. E (the pad's use button) goes on. Answers: 1-9, or scroll / the
## D-pad to pick and E to say it. Esc, firing, or walking off (walk_away_range) leaves in the
## middle (ended(true)). If the NPC is off screen, its lines show at the bottom with its name.
## Any NPC can use it; the words live in its .dialogue file.

signal started
signal ended(walked_off: bool)
signal line_shown(line: DialogueLine)

@export var walk_away_range := 6.0     ## walk this far (metres) from who you're talking to and the talk ends. More = you can wander further mid-talk

@export_group("Lines over heads")
@export var line_min_time := 4.0     ## the shortest time an NPC's line stays over its head, in seconds
@export var line_base_time := 3.3    ## seconds every line gets... (more = everyone talks slower)
@export var line_per_letter := 0.068 ## ...plus this much per letter (0.068 = about 15 letters a second; more = slower readers keep up)

var is_open := false
var line: DialogueLine               ## the line on screen (tests)
var pick := 0                        ## the answer picked with scroll / D-pad (E says it)
var bubble: Node3D                   ## where the lines show (the NPC's own line label); null = at the bottom

var _resource: DialogueResource
var _states: Array = []
var _busy := false                   ## fetching the next line
var _closed_frame := -10

var _root: Control
var _line_box: VBoxContainer         ## the line: over the NPC's head (or at the bottom)
var _speaker: Label                  ## its name: only at the bottom (over its head you can see who it is)
var _text: RichTextLabel
var _hint: Label
var _answers: VBoxContainer          ## under the crosshair
var _answer_hint: Label


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


## Start a conversation at `cue`. `at`: the NPC's line label (its lines show there, in its look).
func start(resource: DialogueResource, cue: String, states: Array = [], at: Node3D = null) -> void:
	if is_open or resource == null:
		return
	_resource = resource
	_states = states
	bubble = at
	_style_from(at)
	is_open = true
	_root.visible = true
	started.emit()
	await _go(cue)


## Close it. walked_off: left in the middle (Esc, fired, walked away), not at the end.
func stop(walked_off := false) -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	line = null
	bubble = null
	_closed_frame = Engine.get_process_frames()
	ended.emit(walked_off)


## A talk is up, or one just ended this frame (so the key that ended it doesn't start another).
func busy() -> bool:
	return is_open or Engine.get_process_frames() == _closed_frame


## Answers are up (number keys and the D-pad pick them, not weapons and items).
func choosing() -> bool:
	return is_open and _answers.visible


## Go on (the same as pressing E): the next line, or say the picked answer.
func advance() -> void:
	if not is_open or _busy or line == null:
		return
	if line.responses.is_empty():
		await _go(line.next_id)
	else:
		await choose(pick)


## Pick an answer by its place in the list shown (tests, number keys).
func choose(i: int) -> void:
	if not is_open or _busy or line == null:
		return
	var shown := _allowed()
	if i >= 0 and i < shown.size():
		await _go((shown[i] as DialogueResponse).next_id)


## The answers on screen, as text.
func answers() -> Array[String]:
	var out: Array[String] = []
	for r: DialogueResponse in _allowed():
		out.append(r.text)
	return out


## Where the line is drawn right now: true = over the NPC's head, false = at the bottom.
func over_head() -> bool:
	return _anchor_screen().x > -1e5


func _allowed() -> Array:
	return line.responses.filter(func(r: DialogueResponse) -> bool: return r.is_allowed) if line != null else []


func _go(id: String) -> void:
	_busy = true
	var next: DialogueLine = await DialogueManager.get_next_dialogue_line(_resource, id, _states)
	_busy = false
	if not is_open:
		return
	if next == null:
		stop(false)
		return
	_show(next)


func _show(l: DialogueLine) -> void:
	line = l
	_speaker.text = l.character
	_text.text = l.text
	for c: Node in _answers.get_children():
		_answers.remove_child(c)   # (gone now, not at the end of the frame: the new answers count right)
		c.queue_free()
	_answers.visible = false
	_answer_hint.visible = false
	_hint.visible = false
	line_shown.emit(l)
	_show_keys()


## The key that goes on, or the answers under the crosshair.
func _show_keys() -> void:
	var shown := _allowed()
	if shown.is_empty():
		_hint.text = _key()
		_hint.visible = true
		return
	pick = 0
	for i in shown.size():
		var row := PanelContainer.new()
		var t := Label.new()
		t.text = "%d   %s" % [i + 1, (shown[i] as DialogueResponse).text]
		t.add_theme_font_size_override("font_size", 15)
		t.add_theme_constant_override("line_spacing", -3)
		t.add_theme_color_override("font_outline_color", UiStyle.INK)
		t.add_theme_constant_override("outline_size", 5)
		row.add_child(t)
		_answers.add_child(row)
	_answers.visible = true
	_answer_hint.text = "%s  say it      esc  leave" % _key()
	_answer_hint.visible = true
	_paint_answers()


## The picked answer stands out (gold edge, brighter); the rest stay quiet.
func _paint_answers() -> void:
	for i in _answers.get_child_count():
		var row := _answers.get_child(i) as PanelContainer
		var on := i == pick
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0.05, 0.03, 0.1, 0.62 if on else 0.38)
		box.border_color = Color(UiStyle.GOLD, 0.85 if on else 0.0)
		box.set_border_width_all(1)
		box.set_corner_radius_all(7)
		box.content_margin_left = 10
		box.content_margin_right = 10
		box.content_margin_top = 0
		box.content_margin_bottom = 0
		row.add_theme_stylebox_override("panel", box)
		(row.get_child(0) as Label).add_theme_color_override("font_color", UiStyle.GOLD if on else Color(1, 1, 1, 0.75))


func _key() -> String:
	return Interactor.key_name("interact")


func _process(_delta: float) -> void:
	if not is_open:
		return
	_root.visible = not get_tree().paused   # (a menu over it: out of the way)
	if bubble != null and not is_instance_valid(bubble):
		bubble = null
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if bubble != null and player != null and not get_tree().paused:
		var gap := player.global_position - bubble.global_position
		gap.y = 0.0
		if gap.length() > walk_away_range:
			stop(true)
			return
	_place()


## Puts the line over the NPC's head (or at the bottom when it's off screen) and the answers
## under the crosshair.
func _place() -> void:
	var view := _root.size
	var at := _anchor_screen()
	var head := at.x > -1e5
	_speaker.visible = not head and _speaker.text != ""
	_line_box.reset_size()
	var s := _line_box.size
	if head:   # grows upward from over its head, kept on screen
		_line_box.position = Vector2(clampf(at.x - s.x * 0.5, 12.0, view.x - s.x - 12.0), clampf(at.y - s.y, 12.0, view.y - s.y - 12.0))
	else:
		_line_box.position = Vector2((view.x - s.x) * 0.5, view.y - s.y - 110.0)
	_answers.reset_size()
	_answers.position = Vector2((view.x - _answers.size.x) * 0.5, view.y * 0.5 + 40.0)
	_answer_hint.reset_size()
	_answer_hint.position = Vector2((view.x - _answer_hint.size.x) * 0.5, _answers.position.y + _answers.size.y + 6.0)


## The NPC's line spot on screen, or far off (-1e6) when there's none or it's off screen.
func _anchor_screen() -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if bubble == null or cam == null or cam.is_position_behind(bubble.global_position):
		return Vector2(-1e6, -1e6)
	var p := cam.unproject_position(bubble.global_position)
	var view := _root.size
	if p.x < 0.0 or p.y < 0.0 or p.x > view.x or p.y > view.y:
		return Vector2(-1e6, -1e6)
	return p


## The line takes the look of the NPC's own bubble: its colours, and the same size on screen.
func _style_from(at: Node3D) -> void:
	var color := Color(1, 1, 1)
	var edge := Color(UiStyle.INK, 0.9)
	var font := 22
	var outline := 7
	var width := 380.0
	var l := at as Label3D
	var cam := get_viewport().get_camera_3d()
	if l != null:
		color = l.modulate
		edge = l.outline_modulate
		if cam != null and l.fixed_size:   # (what one of its letters measures on screen)
			var px := l.pixel_size * _root.size.y / (2.0 * tan(deg_to_rad(cam.fov) * 0.5))
			font = maxi(roundi(l.font_size * px), 14)
			outline = maxi(roundi(l.outline_size * px), 3)
			width = l.width * px
	_text.add_theme_color_override("default_color", color)
	_text.add_theme_color_override("font_outline_color", edge)
	_text.add_theme_constant_override("outline_size", outline)
	for k: String in ["normal_font_size", "bold_font_size", "italics_font_size"]:
		_text.add_theme_font_size_override(k, font)
	_text.custom_minimum_size = Vector2(width, 0)
	_speaker.add_theme_color_override("font_color", color)
	_speaker.add_theme_color_override("font_outline_color", edge)
	_speaker.add_theme_constant_override("outline_size", outline)


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		stop(true)
		return
	if event.is_action_pressed("fire"):   # (you shoot, and the talk's over)
		stop(true)
		return
	var key := event as InputEventKey
	var mb := event as InputEventMouseButton
	if _answers.visible:
		var step := 0
		if key != null and key.pressed and not key.echo and key.physical_keycode >= KEY_1 and key.physical_keycode <= KEY_9:
			get_viewport().set_input_as_handled()
			choose(key.physical_keycode - KEY_1)
			return
		if mb != null and mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			step = 1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
		elif event.is_action_pressed("item_prev") or event.is_action_pressed("ui_up"):
			step = -1
		elif event.is_action_pressed("item_next") or event.is_action_pressed("ui_down"):
			step = 1
		if step != 0:
			get_viewport().set_input_as_handled()
			pick = posmod(pick + step, _answers.get_child_count())
			_paint_answers()
			return
	var enter: bool = key != null and key.pressed and not key.echo and key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]
	if event.is_action_pressed("interact") or event.is_action_pressed("pad_use") or enter:
		get_viewport().set_input_as_handled()
		advance()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiStyle.theme()
	add_child(_root)
	_line_box = VBoxContainer.new()
	_line_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_box.add_theme_constant_override("separation", 2)
	_root.add_child(_line_box)
	_speaker = Label.new()
	_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_speaker.add_theme_font_size_override("font_size", 15)
	_line_box.add_child(_speaker)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line_box.add_child(_text)
	_hint = Label.new()   # the key that goes on, small
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	_hint.add_theme_color_override("font_outline_color", UiStyle.INK)
	_hint.add_theme_constant_override("outline_size", 4)
	_line_box.add_child(_hint)
	_answers = VBoxContainer.new()
	_answers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_answers.add_theme_constant_override("separation", 2)
	_root.add_child(_answers)
	_answer_hint = Label.new()
	_answer_hint.add_theme_font_size_override("font_size", 13)
	_answer_hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	_answer_hint.add_theme_color_override("font_outline_color", UiStyle.INK)
	_answer_hint.add_theme_constant_override("outline_size", 4)
	_root.add_child(_answer_hint)


func _init() -> void:
	add_to_group(LabKnobs.GROUP)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Talking"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
