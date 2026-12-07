extends CanvasLayer
## Talking to NPCs: plays a Dialogue Manager conversation in a panel at the bottom of the
## screen, in the menu look. Pauses the game while it's open.
##   Talk.start(resource, cue, states)   states: what the dialogue can read and change
##                                       (e.g. [{"him": mind}])
## Lines type out; E / Space / Enter / click shows the whole line, then goes on. Answers are
## buttons (mouse, 1-9, or the pad). Esc leaves in the middle (ended(true): walked off).
## Any NPC can use it; the words live in its .dialogue file.

signal started
signal ended(walked_off: bool)
signal line_shown(line: DialogueLine)
signal blipped                      ## a few letters typed (Sfx: the talk blip)

@export var chars_per_second := 55.0   ## how fast lines type out (letters a second)
@export var blip_every := 3            ## a blip sound every this many letters

var is_open := false
var line: DialogueLine               ## the line on screen (tests)

var _resource: DialogueResource
var _states: Array = []
var _was_paused := false
var _typing := false
var _shown := 0.0
var _busy := false                   ## fetching the next line

var _root: Control
var _panel: PanelContainer
var _speaker: Label
var _text: RichTextLabel
var _answers: VBoxContainer
var _hint: Label


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false


## Start a conversation at `cue`.
func start(resource: DialogueResource, cue: String, states: Array = []) -> void:
	if is_open or resource == null:
		return
	_resource = resource
	_states = states
	is_open = true
	_root.visible = true
	_was_paused = get_tree().paused
	get_tree().paused = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	started.emit()
	await _go(cue)


## Close it. walked_off: left in the middle (Esc), not at the end of the dialogue.
func stop(walked_off := false) -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	line = null
	_typing = false
	get_tree().paused = _was_paused
	if not _was_paused and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ended.emit(walked_off)


## Go on (the same as pressing E): finish typing, or the next line. No-op on answers.
func advance() -> void:
	if not is_open or _busy or line == null:
		return
	if _typing:
		_finish_typing()
	elif line.responses.is_empty():
		await _go(line.next_id)


## Pick an answer by its place in the list shown (tests, number keys).
func choose(i: int) -> void:
	if not is_open or _busy or line == null or _typing:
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
	_speaker.visible = l.character != ""
	_text.text = l.text
	_text.visible_characters = 0
	_shown = 0.0
	_typing = true
	for c: Node in _answers.get_children():
		c.queue_free()
	_answers.visible = false
	_hint.text = ""
	line_shown.emit(l)


func _finish_typing() -> void:
	_typing = false
	_text.visible_characters = -1
	var shown := _allowed()
	if shown.is_empty():
		_hint.text = "%s  continue" % _key()
		return
	_answers.visible = true
	var first: Button = null
	for i in shown.size():
		var b := Button.new()
		b.text = "%d.  %s" % [i + 1, (shown[i] as DialogueResponse).text]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(choose.bind(i))
		_answers.add_child(b)
		if first == null:
			first = b
	first.grab_focus()
	_hint.text = "Esc  leave"


func _key() -> String:
	return Interactor.key_name("interact")


func _process(delta: float) -> void:
	if not is_open or not _typing:
		return
	var before := int(_shown)
	_shown += chars_per_second * delta
	var total := _text.get_total_character_count()
	if int(_shown) / maxi(blip_every, 1) != before / maxi(blip_every, 1):
		blipped.emit()
	if _shown >= total:
		_finish_typing()
	else:
		_text.visible_characters = int(_shown)


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		stop(true)
		return
	if _answers.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var k := (event as InputEventKey).physical_keycode
			if k >= KEY_1 and k <= KEY_9:
				get_viewport().set_input_as_handled()
				choose(k - KEY_1)
		return   # the buttons take the rest (Enter / Cross on the focused one, clicks)
	var go: bool = event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") \
		or event.is_action_pressed("jump") \
		or (event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	if go:
		get_viewport().set_input_as_handled()
		advance()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiStyle.theme()
	add_child(_root)
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -470.0
	_panel.offset_right = 470.0
	_panel.offset_top = -40.0
	_panel.offset_bottom = -40.0
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.04, 0.13, 0.9)
	box.border_color = Color(UiStyle.GOLD, 0.5)
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	box.content_margin_left = 26
	box.content_margin_right = 26
	box.content_margin_top = 16
	box.content_margin_bottom = 16
	_panel.add_theme_stylebox_override("panel", box)
	_root.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_panel.add_child(col)
	_speaker = Label.new()
	_speaker.add_theme_font_size_override("font_size", 20)
	_speaker.add_theme_color_override("font_color", UiStyle.GOLD)
	_speaker.add_theme_color_override("font_outline_color", UiStyle.INK)
	_speaker.add_theme_constant_override("outline_size", 6)
	col.add_child(_speaker)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.custom_minimum_size = Vector2(0, 56)
	_text.add_theme_font_size_override("normal_font_size", 21)
	_text.add_theme_font_size_override("bold_font_size", 21)
	_text.add_theme_font_size_override("italics_font_size", 21)
	col.add_child(_text)
	_answers = VBoxContainer.new()
	_answers.add_theme_constant_override("separation", 6)
	col.add_child(_answers)
	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_font_size_override("font_size", 14)
	_hint.add_theme_color_override("font_color", UiStyle.DIM_TEXT)
	col.add_child(_hint)
