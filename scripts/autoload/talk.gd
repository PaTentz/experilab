extends CanvasLayer
## Talking to NPCs, without stopping the game: their lines show in a bubble over their head (in
## their own colours), your answers come up just under the crosshair, and you
## keep moving and looking the whole time. Offline and online it works the same.
##   Talk.start(resource, cue, states, bubble)   states: what the dialogue can read and change
##                                               (e.g. [{"him": mind}]); bubble: the NPC's own
##                                               SpeechBubble (where its lines show, in its colours)
## Each line shows whole at once. E (the pad's use button) goes on. Answers: 1-9, or scroll / the
## D-pad to pick and E to say it. Esc, firing, or walking off (walk_away_range, for walk_away_time)
## leaves in the middle (ended(true)). If the NPC is off screen, its bubble hangs over the crosshair
## and its tail points to where it is: the line is always over your answers, never on them.
## Any NPC can use it; the words live in its .dialogue file. What people say as you pass is PassingLines.

signal started
signal ended(walked_off: bool)
signal line_shown(line: DialogueLine)

@export var walk_away_range := 6.0     ## be further than this (metres) from who you're talking to, for as long as Walk Away Time says, and the talk ends. More = you can wander further mid-talk
@export_range(0.0, 10.0, 0.1) var walk_away_time := 1.5   ## how long you can be further away than Walk Away Range before the talk ends, in seconds. More = you can run and dash about while you talk. 0 = it ends the moment you're too far
@export_range(0.0, 2.0, 0.05) var answer_delay := 0.35    ## when your answers come up, E says one only after this many seconds, so pressing E fast to get through the lines doesn't pick one for you. The number keys always work at once. 0 = no wait

@export_group("Lines over heads")
@export var line_min_time := 4.0     ## the shortest time an NPC's line stays over its head, in seconds
@export var line_base_time := 3.3    ## seconds every line gets... (more = everyone talks slower)
@export var line_per_letter := 0.068 ## ...plus this much per letter (0.068 = about 15 letters a second; more = slower readers keep up)

var is_open := false
var line: DialogueLine               ## the line on screen (tests)
var pick := 0                        ## the answer picked with scroll / D-pad (E says it)
var bubble: SpeechBubble             ## where the lines show (the NPC's own); null = over the crosshair

var _resource: DialogueResource
var _states: Array = []
var _busy := false                   ## fetching the next line
var _closed_frame := -10

var _too_far := 0.0                  ## how long you've been too far away
var _answers_up := 0.0               ## how long the answers have been there

var passing: PassingLines            ## everybody else's lines
var _root: Control
var _box: BubbleBox                  ## the line: over the NPC's head (or over the crosshair)
var _answers: VBoxContainer          ## under the crosshair
var _answer_hint: Label


func _ready() -> void:
	layer = UiLayers.MENU
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 81   # (after the camera: the line is over his head in this picture, not in the last one)
	_build()
	_root.visible = false


## Start a conversation at `cue`. `at`: the NPC's SpeechBubble (its lines show there, in its colours).
func start(resource: DialogueResource, cue: String, states: Array = [], at: SpeechBubble = null) -> void:
	if is_open or resource == null:
		return
	_resource = resource
	_states = states
	bubble = at
	_too_far = 0.0
	is_open = true
	if at != null and not at.tree_exiting.is_connected(_left):
		at.tree_exiting.connect(_left.bind(at), CONNECT_ONE_SHOT)
	_root.visible = true
	started.emit()
	await _go(cue)


## Who you talk to is gone (a door, the main menu, a restart): so is the talk.
func _left(who: Node3D) -> void:
	if is_open and bubble == who:
		stop(true)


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


## Where the line is drawn right now: true = over the NPC's head, false = over the crosshair (it's off screen).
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
	for c: Node in _answers.get_children():
		_answers.remove_child(c)   # (gone now, not at the end of the frame: the new answers count right)
		c.queue_free()
	_answers.visible = false
	_answer_hint.visible = false
	_box.fill(l.text, l.character, _key() if _allowed().is_empty() else "", bubble.words if bubble != null else Color.WHITE,
		bubble.edge if bubble != null else UiStyle.INK)
	line_shown.emit(l)
	_show_answers()
	_place()


## The answers under the crosshair, if there are any.
func _show_answers() -> void:
	var shown := _allowed()
	if shown.is_empty():
		return
	pick = 0
	_answers_up = 0.0
	for i in shown.size():
		var row := ANSWER.instantiate() as PanelContainer
		var t := row.get_child(0) as Label
		t.text = "%d   %s" % [i + 1, (shown[i] as DialogueResponse).text]
		t.add_theme_color_override("font_outline_color", UiStyle.INK)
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
		row.add_theme_stylebox_override("panel", _picked if on else QUIET)
		(row.get_child(0) as Label).add_theme_color_override("font_color", UiStyle.GOLD if on else Color(1, 1, 1, 0.75))


func _key() -> String:
	return Interactor.key_name("interact")


func _process(delta: float) -> void:
	if not is_open:
		return
	_root.visible = not get_tree().paused   # (a menu over it: out of the way)
	if bubble != null and not is_instance_valid(bubble):
		bubble = null
	var player := Players.local()
	if bubble != null and player != null and not get_tree().paused:
		_answers_up += delta
		var gap := player.global_position - bubble.global_position
		gap.y = 0.0
		_too_far = _too_far + delta if gap.length() > walk_away_range else 0.0
		if _too_far > walk_away_time:
			stop(true)
			return
	_place()


const ANSWERS_BELOW := 40.0   ## the answers start this far under the crosshair, in pixels
const LINE_ABOVE := 60.0      ## with nobody on screen to hang over, the line ends this far above it


## Puts the line over the NPC's head and the answers under the crosshair. What he says is always above what you can say: with his head low or
## off the screen the line hangs over the crosshair, its tail pointing to him.
func _place() -> void:
	var view := _root.size
	var at := _anchor_screen()
	var s := _box.size
	var spot := Vector2((view.x - s.x) * 0.5, view.y * 0.5 - LINE_ABOVE - s.y)
	if over_head():
		spot = Vector2(at.x - s.x * 0.5, at.y - s.y - _box.look.tail_length)
		_box.points_at = at
	else:
		_box.points_at = _way_to_him(spot + s * 0.5)
	if _answers.visible:
		spot.y = minf(spot.y, view.y * 0.5 + ANSWERS_BELOW - 10.0 - s.y)
	var room := PassingLines.inside(view)
	_box.position = spot.clamp(room.position, (room.end - s).max(room.position))
	_answers.reset_size()
	_answers.position = Vector2((view.x - _answers.size.x) * 0.5, view.y * 0.5 + ANSWERS_BELOW)
	_answer_hint.reset_size()
	_answer_hint.position = Vector2((view.x - _answer_hint.size.x) * 0.5, _answers.position.y + _answers.size.y + 6.0)


## He's off the screen: a spot just outside the bubble on his side of it (behind you: left or right, whichever way is shorter).
func _way_to_him(from: Vector2) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if bubble == null or cam == null:
		return BubbleBox.NOWHERE
	var to := cam.global_basis.inverse() * (bubble.global_position - cam.global_position)
	var way := Vector2(to.x, -to.y) if to.z < 0.0 and absf(to.y) > absf(to.x) else Vector2(signf(to.x), 0.0)
	return from + way.normalized() * (_box.size * 0.5 + Vector2.ONE * _box.look.tail_length * 1.5)


## What the talk covers on the screen now: other people's lines keep off it (PassingLines). The E too, while you don't talk.
func taken() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if is_open and _root.visible:
		out.append(_box.get_rect())
		if _answers.visible:
			out.append(_answers.get_rect().merge(_answer_hint.get_rect()))
	elif InteractPrompt.on_screen.has_area():
		out.append(InteractPrompt.on_screen)
	return out


## The NPC's line spot on screen, or far off (-1e6) when there's none or it's off screen.
func _anchor_screen() -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if bubble == null or not is_instance_valid(bubble) or cam == null or cam.is_position_behind(bubble.at()):
		return Vector2(-1e6, -1e6)
	var p := cam.unproject_position(bubble.at())
	var view := _root.size
	if p.x < 0.0 or p.y < 0.0 or p.x > view.x or p.y > view.y:
		return Vector2(-1e6, -1e6)
	return p


func _input(event: InputEvent) -> void:
	if not is_open or Screens.needs_mouse():   # (a menu over the talk: its keys aren't answers)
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
		if not _answers.visible or _answers_up >= answer_delay:
			advance()


## The layout is a scene (scenes/ui/talk.tscn), an answer is scenes/ui/talk_answer.tscn, and a
## picked or quiet answer's backing is a file (resources/ui/talk_answer_*.tres): edit them there.
## The outlines and the picked edge take the HUD look file's ink and gold.
const SCENE := preload("res://scenes/ui/talk.tscn")
const ANSWER := preload("res://scenes/ui/talk_answer.tscn")
const PICKED := preload("res://resources/ui/talk_answer_picked.tres")
const QUIET := preload("res://resources/ui/talk_answer_quiet.tres")
var _picked: StyleBoxFlat


func _build() -> void:
	_root = SCENE.instantiate()
	add_child(_root)
	_box = _root.get_node("%Line")
	_answers = _root.get_node("%Answers")
	_answer_hint = _root.get_node("%AnswerHint")
	_answer_hint.text = ""   # (the scene has example words in it)
	_answer_hint.add_theme_color_override("font_outline_color", UiStyle.INK)
	passing = PassingLines.new()
	add_child(passing)
	_picked = PICKED.duplicate() as StyleBoxFlat
	_picked.border_color = Color(UiStyle.GOLD, PICKED.border_color.a)


func _init() -> void:
	LabKnobs.join(self)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Talking"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
