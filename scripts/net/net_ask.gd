class_name NetAsk
extends Node
## A yes / no question on screen with a timer (Net.ask): Y yes, N no, no answer = no.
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
	_queue.append({key = key, text = text, until = Time.get_ticks_msec() + int(seconds * 1000.0), answer = answer})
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
		var now := Time.get_ticks_msec()
		while not _queue.is_empty():
			var q: Dictionary = _queue.pop_front()
			if int(q.until) > now:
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


func _process(_delta: float) -> void:
	if _shown.is_empty():
		return
	var left := (int(_shown.until) - Time.get_ticks_msec()) / 1000.0
	if left <= 0.0:
		answer(false)
	else:
		_time.text = "%d" % ceili(left)


func _input(event: InputEvent) -> void:
	if _shown.is_empty() or not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	var k := (event as InputEventKey).physical_keycode
	if k == KEY_Y or k == KEY_N:
		get_viewport().set_input_as_handled()
		answer(k == KEY_Y)


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 80
	add_child(_ui)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_panel.position = Vector2(-260, 70)
	_panel.custom_minimum_size = Vector2(520, 0)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.06, 0.09, 0.88)
	box.border_color = Color(0.4, 0.95, 1.0, 0.8)
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 12
	box.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", box)
	_ui.add_child(_panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	_panel.add_child(rows)
	_text = Label.new()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 22)
	rows.add_child(_text)
	var keys := HBoxContainer.new()
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	keys.add_theme_constant_override("separation", 28)
	rows.add_child(keys)
	for t: Array in [["Y  yes", Color(0.55, 1.0, 0.6)], ["N  no", Color(1.0, 0.6, 0.6)]]:
		var l := Label.new()
		l.text = t[0]
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", t[1])
		keys.add_child(l)
	_time = Label.new()
	_time.add_theme_font_size_override("font_size", 20)
	_time.add_theme_color_override("font_color", Color(0.75, 0.8, 0.9))
	keys.add_child(_time)
	_panel.visible = false
