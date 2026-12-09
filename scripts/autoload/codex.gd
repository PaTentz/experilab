extends CanvasLayer
## Codex (Tab, or from the pause menu): what every boss does and how to answer it,
## your moves, the rules. Text lives in CodexData. Opens on the boss you're fighting.
## It never freezes anything (offline or online): the game goes on and you keep moving
## (WASD, jump...); the mouse is free for the page, so looking and shooting wait until you close it. Esc / Tab closes (back to the pause menu if
## it came from there).
## Online, Tab opens on the SCOREBOARD first (Scoreboard: kills, deaths, assists this session);
## the CODEX tab next to it (a click, or Q / E) is the rest. Offline there's only the Codex.

signal opened
signal closed

var is_open := false

var _root: Control
var _tree: Tree
var _text: RichTextLabel
var _entries: Array[Dictionary] = []
var _items := {}          ## title -> TreeItem
var _hint: Label
var _title: Label
var _body: Control         ## the Codex pages (the list and the text)
var _board: Scoreboard     ## online: the scoreboard
var _tabs: HBoxContainer
var _tab_buttons: Array[Button] = []
var page := CODEX          ## which one shows

const SCOREBOARD := 0
const CODEX := 1


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	_entries = CodexData.entries()
	_build()
	_root.visible = false


func _input(event: InputEvent) -> void:   # _input: a focused Tree would eat Tab as focus-next
	var tab: bool = event is InputEventKey and event.pressed and not event.echo \
		and (event as InputEventKey).physical_keycode == KEY_TAB
	var k := event as InputEventKey
	if is_open and Net.online() and k != null and k.pressed and not k.echo and k.physical_keycode in [KEY_Q, KEY_E]:
		show_page(CODEX if page == SCOREBOARD else SCOREBOARD)
		get_viewport().set_input_as_handled()
	elif is_open and (tab or event.is_action_pressed("ui_cancel")):
		set_open(false)
		get_viewport().set_input_as_handled()
	elif not is_open and tab and not _lab_open():
		set_open(true)
		get_viewport().set_input_as_handled()


func _lab_open() -> bool:   # (or a conversation: Tab does nothing mid-talk)
	return Lab.is_open or Lab._console_open or Talk.is_open


func set_open(open: bool) -> void:
	if open == is_open:
		return
	is_open = open
	_root.visible = open
	if open:
		for en: Dictionary in _entries:   # the Controller page follows the layout you play with now
			if en.get("title", "") == "Controller":
				en["body"] = CodexData._controller_page()
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		show_entry(_current_boss() if _current_boss() != "" else _entries[0]["title"])
		_hint.text = ("Circle / B to close" if Pad.using_pad else "Tab / Esc to close") + ("  ·  Q / E switch" if Net.online() else "")
		show_page(SCOREBOARD if Net.online() else CODEX)
		opened.emit()
	else:
		if not Net.is_paused() and DisplayServer.get_name() != "headless":   # (the pause menu under us keeps the mouse)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		closed.emit()


## SCOREBOARD (online only) or CODEX.
func show_page(p: int) -> void:
	page = p if Net.online() else CODEX
	_board.visible = page == SCOREBOARD
	_body.visible = page == CODEX
	_tabs.visible = Net.online()
	_title.visible = not Net.online()
	for i in _tab_buttons.size():
		var b := _tab_buttons[i]
		b.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3) if i == page else Color(1, 1, 1, 0.5))
		b.add_theme_color_override("font_hover_color", Color(1.0, 0.85, 0.3) if i == page else Color(1, 1, 1, 0.85))
	if page == SCOREBOARD:
		_board.refresh()
	else:
		_tree.grab_focus()


## Show one page by title (e.g. "PIQUE", "Dash").
func show_entry(title: String) -> bool:
	if not _items.has(title):
		return false
	var it: TreeItem = _items[title]
	it.select(0)
	_tree.scroll_to_item(it)
	_show(title)
	return true


func entry_titles() -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in _entries:
		out.append(e["title"])
	return out


func current_text() -> String:
	return _text.get_parsed_text()


func _current_boss() -> String:
	var b := get_tree().get_first_node_in_group("boss") as BossBase if is_inside_tree() else null
	return b.boss_name if b != null else ""


func _show(title: String) -> void:
	for e: Dictionary in _entries:
		if e["title"] == title:
			_text.text = "[font_size=30][b]%s[/b][/font_size]\n%s" % [title, e["body"]]
			_text.scroll_to_line(0)
			return


func _on_selected() -> void:
	var it := _tree.get_selected()
	if it != null and it.get_metadata(0) != null:
		_show(String(it.get_metadata(0)))


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_root.theme = UiStyle.theme()
	var dim := UiStyle.backdrop()   # frosted, like the pause menu
	(dim.material as ShaderMaterial).set_shader_parameter("tint", Color(0.06, 0.03, 0.12, 0.82))
	_root.add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	_root.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Label.new()
	title.text = "CODEX"
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	title.add_theme_color_override("font_outline_color", Color(0.2, 0.05, 0.3))
	title.add_theme_constant_override("outline_size", 14)
	head.add_child(title)
	_title = title
	_tabs = HBoxContainer.new()   # (online: SCOREBOARD | CODEX, in the title's place)
	_tabs.add_theme_constant_override("separation", 28)
	for i in 2:
		var b := Button.new()
		b.text = ["SCOREBOARD", "CODEX"][i]
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 40)
		b.add_theme_color_override("font_outline_color", Color(0.2, 0.05, 0.3))
		b.add_theme_constant_override("outline_size", 12)
		b.pressed.connect(func() -> void: show_page(i))
		_tabs.add_child(b)
		_tab_buttons.append(b)
	head.add_child(_tabs)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var hint := Label.new()
	_hint = hint
	hint.text = "Tab / Esc to close"
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hint)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 24)
	col.add_child(row)
	_body = row
	_board = Scoreboard.new()
	_board.visible = false
	col.add_child(_board)
	_tree = Tree.new()
	_tree.hide_root = true
	_tree.custom_minimum_size = Vector2(280, 0)
	_tree.add_theme_font_size_override("font_size", 17)
	_tree.item_selected.connect(_on_selected)
	row.add_child(_tree)
	var root := _tree.create_item()
	var cats := {}
	for e: Dictionary in _entries:
		var cat: String = e["cat"]
		if not cats.has(cat):
			var c := _tree.create_item(root)
			c.set_text(0, cat.to_upper())
			c.set_selectable(0, false)
			c.set_custom_color(0, Color(1.0, 0.85, 0.3))
			cats[cat] = c
		var it := _tree.create_item(cats[cat])
		it.set_text(0, e["title"])
		it.set_metadata(0, e["title"])
		_items[e["title"]] = it
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(panel)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_active = true
	_text.add_theme_font_size_override("normal_font_size", 17)
	_text.add_theme_font_size_override("bold_font_size", 17)
	_text.add_theme_constant_override("table_v_separation", 6)
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pad := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 20)
	panel.add_child(pad)
	pad.add_child(_text)
