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

@export_group("Your answers")
@export_range(0.0, 2.0, 0.05) var answer_delay := 0.35    ## pressing E fast to get through the lines never does more than that: when your answers come up, E says one only after this many seconds. The same for the first line of a talk you pressed E for a moment early, and for a new talk with the same person after a goodbye. The number keys always work at once, and so does E once you picked an answer yourself. 0 = no wait

@export_group("Lines over heads")
@export var line_min_time := 4.0     ## the shortest time an NPC's line stays over its head, in seconds
@export var line_base_time := 3.3    ## seconds every line gets... (more = everyone talks slower)
@export var line_per_letter := 0.068 ## ...plus this much per letter (0.068 = about 15 letters a second; more = slower readers keep up)
@export_range(0.0, 1.0, 0.01) var line_pop_time := 0.14   ## a new line jumps out of whoever says it, in this many seconds. More = slower. 0 = it's just there

var is_open := false
var line: DialogueLine               ## the line on screen (tests)
var pick := 0                        ## the answer picked with scroll / D-pad (E says it)
var bubble: SpeechBubble             ## where the lines show (the NPC's own); null = over the crosshair

var _resource: DialogueResource
var _states: Array = []
var _busy := false                   ## fetching the next line
var _closed_frame := -10

var _too_far := 0.0                  ## how long you've been too far away
var _elsewhere := false              ## you ran off and something else you can use is in reach: E is for that now
var _answers_up := 0.0               ## how long the answers have been there
var _deaf := 0.0                     ## E does nothing for this long (hold_e)
var _had: SpeechBubble               ## who said goodbye last...
var _since_bye := 1000.0             ## ...and how long ago
var _aside := Vector2.ZERO           ## how far the line stands from its place over the head...
var _goes := Vector2.ZERO            ## ...and how far it will, once it's there
var _on_him := false                 ## the line is with him: it stays there until his head is well off the screen

var passing: PassingLines            ## everybody else's lines
var _root: Control
var _box: BubbleBox                  ## the line: over the NPC's head (or over the crosshair)
var _answers: VBoxContainer          ## under the crosshair
var _hints: KeyRow                 ## the keys, under them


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
	_elsewhere = false
	_on_him = false
	_goes = Vector2.ZERO
	is_open = true
	var player := Players.local()
	if player != null and not player.respawned.is_connected(_moved_off):
		player.respawned.connect(_moved_off)
	if at != null and not at.tree_exiting.is_connected(_left):
		at.tree_exiting.connect(_left.bind(at), CONNECT_ONE_SHOT)
	_root.visible = true
	started.emit()
	await _go(cue)


## Who you talk to is gone (a door, the main menu, a restart): so is the talk.
func _left(who: Node3D) -> void:
	if is_open and bubble == who:
		stop(true)


## You died and are back at the start: that's not running about.
func _moved_off() -> void:
	stop(true)


## Close it. walked_off: left in the middle (Esc, fired, walked away), not at the end.
func stop(walked_off := false) -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	line = null
	if not walked_off:
		_had = bubble
		_since_bye = 0.0
	bubble = null
	_closed_frame = Engine.get_process_frames()
	ended.emit(walked_off)


## A talk is up, or one just ended this frame (so the key that ended it doesn't start another).
func busy() -> bool:
	return is_open or Engine.get_process_frames() == _closed_frame


## Answers are up (number keys and the D-pad pick them, not weapons and items).
func choosing() -> bool:
	return is_open and _answers.visible and not _elsewhere


## You ran off in the middle of it, and something else you can use is in reach: the talk is out of sight, E is for that (it ends the talk).
func elsewhere() -> bool:
	return is_open and _elsewhere


## The talk that comes now was asked for a moment early: one more E right after isn't meant for its first line.
func hold_e() -> void:
	_deaf = answer_delay


## Did the talk with this one end just now? (An E too many at the end of it doesn't start another.)
func just_had(who: Node) -> bool:
	return _since_bye < answer_delay and is_instance_valid(_had) and who.is_ancestor_of(_had)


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
	_hints.visible = false
	_box.fill(l.text, l.character, _key() if _allowed().is_empty() else "", bubble.paper if bubble != null else _box.paper,
		bubble.strip if bubble != null else _box.strip)
	_box.pop_time = line_pop_time
	_box.again()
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
		var row := ANSWER.instantiate() as AnswerBox
		row.number = i + 1
		row.text = (shown[i] as DialogueResponse).text
		_answers.add_child(row)
	_answers.visible = true
	_hints.keys = PackedStringArray([_key(), "esc"])
	_hints.does = PackedStringArray(["say it", "leave"])
	_hints.visible = true
	_paint_answers()


## The picked answer lights up; the rest stay black.
func _paint_answers() -> void:
	for i in _answers.get_child_count():
		(_answers.get_child(i) as AnswerBox).picked = i == pick


func _key() -> String:
	return Interactor.key_name("interact")


func _process(delta: float) -> void:
	if not get_tree().paused:
		_since_bye += delta
		_deaf -= delta
		_answers_up += delta
	if not is_open:
		return
	if bubble != null and not is_instance_valid(bubble):
		bubble = null
	if bubble != null and not get_tree().paused and _is_over(delta):
		stop(true)
		return
	_root.visible = not get_tree().paused and not _elsewhere   # (a menu over it: out of the way)
	_place(delta)


## Too far off for too long, or who you talk to is gone from sight (a leprechaun that got popped).
func _is_over(delta: float) -> bool:
	var body := bubble.get_parent_node_3d()
	if body != null and not body.is_visible_in_tree():
		return true
	var player := Players.local()
	if player == null:
		return false
	var gap := player.global_position - bubble.global_position
	gap.y = 0.0
	_too_far = _too_far + delta if gap.length() > walk_away_range else 0.0
	var other: Node3D = player.interactor.current
	_elsewhere = _too_far > 0.0 and is_instance_valid(other) and not other.is_ancestor_of(bubble)
	return _too_far > walk_away_time


const ANSWERS_BELOW := 40.0   ## the answers start this far under the crosshair, in pixels
const LINE_ABOVE := 60.0      ## with nobody on screen to hang over, the line ends this far above it


## Puts the line over the NPC's head and the answers under the crosshair. What he says is always above what you can say, and never on his face:
## with no room over his head it goes beside it. With him off the screen it hangs over the crosshair, its tail pointing to him.
func _place(delta := 1.0) -> void:
	var view := _root.size
	var s := _box.size
	var room := PassingLines.inside(view)
	if _answers.visible:
		room.end.y = minf(room.end.y, view.y * 0.5 + ANSWERS_BELOW - 10.0)
	var spot := Vector2((view.x - s.x) * 0.5, view.y * 0.5 - LINE_ABOVE - s.y)
	_on_him = over_head()
	if _on_him:
		var at := _anchor_screen()
		var over := Vector2(at.x - s.x * 0.5, at.y - s.y - _box.look.tail_length)
		var face: Array[Rect2] = [PassingLines.face_of(bubble, get_viewport().get_camera_3d())]
		var free := PassingLines.room_for(Rect2(over, s), face, room, _goes, INF)
		if free.is_finite():
			_goes = free - over
			_aside = _aside.lerp(_goes, 1.0 - exp(-16.0 * delta))
			if not PassingLines.is_free(Rect2(over + _aside, s), face):   # (it glides there, but not over his face)
				_aside = _goes
		spot = over + _aside
		_box.points_at = at
	else:
		_aside = Vector2.ZERO
		_goes = Vector2.ZERO
		_box.points_at = _way_to_him(spot + s * 0.5)
	_box.position = spot.clamp(room.position, (room.end - s).max(room.position))
	_answers.reset_size()
	_answers.position = Vector2((view.x - _answers.size.x) * 0.5, view.y * 0.5 + ANSWERS_BELOW)
	_hints.position = Vector2(_answers.position.x, _answers.position.y + _answers.size.y + 4.0)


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
			out.append(_answers.get_rect().merge(_hints.get_rect()))
	if InteractPrompt.on_screen.has_area():
		out.append(InteractPrompt.on_screen)
	return out


const AWAY := 45.0   ## his head has to be this far off the screen before his line leaves him, in pixels (he breathes: it would go there and back every time)


## The NPC's line spot on screen, or far off (-1e6) when there's none or it's off screen.
func _anchor_screen() -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if bubble == null or not is_instance_valid(bubble) or cam == null or cam.is_position_behind(bubble.at()):
		return Vector2(-1e6, -1e6)
	var p := cam.unproject_position(bubble.at())
	return p if Rect2(Vector2.ZERO, _root.size).grow(AWAY if _on_him else 0.0).has_point(p) else Vector2(-1e6, -1e6)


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
	var enter: bool = key != null and key.pressed and not key.echo and key.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]
	var goes_on: bool = event.is_action_pressed("interact") or event.is_action_pressed("pad_use") or enter
	if _elsewhere:
		if goes_on and not enter:
			get_viewport().set_input_as_handled()
			stop(true)
			Players.local().interactor.use_soon()
		return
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
			_answers_up = maxf(_answers_up, answer_delay)   # (you picked it yourself)
			_deaf = 0.0
			_paint_answers()
			return
	if goes_on:
		get_viewport().set_input_as_handled()
		if _deaf <= 0.0 and (not _answers.visible or _answers_up >= answer_delay):
			advance()


## The layout is a scene (scenes/ui/talk.tscn), an answer is scenes/ui/talk_answer.tscn, and how all of it
## looks is a file (resources/ui/bubble_look.tres): edit them there.
const SCENE := preload("res://scenes/ui/talk.tscn")
const ANSWER := preload("res://scenes/ui/talk_answer.tscn")


func _build() -> void:
	_root = SCENE.instantiate()
	add_child(_root)
	_box = _root.get_node("%Line")
	_answers = _root.get_node("%Answers")
	_hints = _root.get_node("%Hints")
	_hints.visible = false   # (the scene has example words in it)
	passing = PassingLines.new()
	add_child(passing)


func _init() -> void:
	LabKnobs.join(self)   # (its knobs in the Lab: lab_section below)


# ---------------------------------------------------------------- in the Lab (LabKnobs)

var lab_section := "Talking"   ## its section in the Lab (F1)
var lab_tab := "World"   ## the Lab tab that section sits in
