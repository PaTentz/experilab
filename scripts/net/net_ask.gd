class_name NetAsk
extends Node
## A yes / no question on screen with a timer (Net.ask): Y yes, N no (ask_yes / ask_no in the input map), no answer = no.
## One at a time, at the top of the screen; another one waits its turn. Boss door invites
## (NetFights) and party invites (NetParty) ask through here: one look, one set of keys.

var _queue: Array[Dictionary] = []   ## waiting: {key, text, until, answer}
var _shown := {}                     ## on screen now (same shape), or {}
var _ui: CanvasLayer
var _panel: PanelContainer
var _text: Label
var _time: Label
var asked := 0                       ## (tests) questions shown here


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


## Ask: `text` on screen for `seconds`; `answer` gets true (Y) or false (N, or time ran out).
## A question with the same key replaces the old one (it isn't answered).
func ask(key: String, text: String, seconds: float, answer: Callable) -> void:
	drop(key)
	_queue.append({key = key, text = text, until = Fx.now() + seconds, answer = answer})
	_next()


## Take a question away unanswered (on screen or waiting).
func drop(key: String) -> void:
	_queue = _queue.filter(func(q: Dictionary) -> bool: return q.key != key)
	if not _shown.is_empty() and _shown.key == key:
		_shown = {}
		_next()


## Is this question on screen?
func showing(key: String) -> bool:
	return not _shown.is_empty() and _shown.key == key


## The key of the question on screen ("" = none).
func shown_key() -> String:
	return "" if _shown.is_empty() else String(_shown.key)


## Answer what's on screen (Y / N; tests).
func answer(yes: bool) -> void:
	if _shown.is_empty():
		return
	var cb: Callable = _shown.answer
	_shown = {}
	_next()
	if cb.is_valid():
		cb.call(yes)


func clear() -> void:
	_queue.clear()
	_shown = {}
	_next()


func _next() -> void:
	if _shown.is_empty():
		var now := Fx.now()   # (real seconds in the game, frame time in tests)
		while not _queue.is_empty():
			var q: Dictionary = _queue.pop_front()
			if float(q.until) > now:
				_shown = q
				asked += 1
				break
			if (q.answer as Callable).is_valid():   # (ran out while it waited: no)
				(q.answer as Callable).call(false)
	if _panel == null:
		return
	_panel.visible = not _shown.is_empty()
	if _panel.visible:
		_text.text = String(_shown.text)
		(_ui.get_node("%Yes") as Label).text = "%s  yes" % Keys.name_of("ask_yes", false, false)   # (rebound keys show)
		(_ui.get_node("%No") as Label).text = "%s  no" % Keys.name_of("ask_no", false, false)


func _process(_delta: float) -> void:
	if _shown.is_empty():
		return
	var left := float(_shown.until) - Fx.now()
	if left <= 0.0:
		answer(false)
	else:
		_time.text = "%d" % ceili(left)


func _input(event: InputEvent) -> void:
	if _shown.is_empty() or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed("ask_yes") or event.is_action_pressed("ask_no"):
		get_viewport().set_input_as_handled()
		answer(event.is_action_pressed("ask_yes"))


## The box is a scene (scenes/ui/net/ask_box.tscn): edit it there. Its keys read the input map.
const BOX := preload("res://scenes/ui/net/ask_box.tscn")


func _build_ui() -> void:
	_ui = BOX.instantiate()
	add_child(_ui)
	_panel = _ui.get_node("%Panel")
	_text = _ui.get_node("%Question")
	_time = _ui.get_node("%Time")
	_panel.visible = false
