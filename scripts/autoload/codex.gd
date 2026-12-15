extends CanvasLayer
## Codex (pause menu > Codex): what every boss does and how to answer it, your moves, the
## rules. Text lives in CodexData. Opens on the boss you're fighting. Esc (a pad's back button)
## closes it, back to the pause menu. (Tab is the scoreboard online: NetScore.)

signal opened
signal closed

var is_open := false

var _root: Control
var _tree: Tree
var _text: RichTextLabel
var _entries: Array[Dictionary] = []
var _items := {}          ## title -> TreeItem
var _hint: Label


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	_entries = CodexData.entries()
	_build()
	_root.visible = false


func _input(event: InputEvent) -> void:   # (_input: before the pause menu, which is under us)
	if is_open and event.is_action_pressed("ui_cancel"):
		set_open(false)
		get_viewport().set_input_as_handled()


func set_open(open: bool) -> void:
	if open == is_open:
		return
	is_open = open
	_root.visible = open
	if open:
		for en: Dictionary in _entries:   # the Controller page follows the layout you play with now
			if en.get("title", "") == "Controller":
				en["body"] = CodexData._controller_page()
			elif en.get("title", "") == "Style book":   # (the moves you found since)
				en["body"] = CodexData.style_book_text()
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		show_entry(_current_boss() if _current_boss() != "" else _entries[0]["title"])
		_hint.text = "Circle / B to close" if Pad.using_pad else "%s to close" % Keys.name_of("ui_cancel", false, false)
		_tree.grab_focus()
		opened.emit()
	else:
		if not Net.is_paused() and DisplayServer.get_name() != "headless":   # (the pause menu under us keeps the mouse)
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		closed.emit()


## Show one page by title (e.g. "TEST DUMMY", "Dash").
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
	var run := get_tree().get_first_node_in_group("run") as Run if is_inside_tree() else null
	return run.boss_label() if run != null and run.fight != null else ""   # (a Fight Kit boss)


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


## The layout is a scene (scenes/ui/codex.tscn: sizes, colours, the backdrop's tint); here the
## page list is filled from CodexData.
const SCENE := preload("res://scenes/ui/codex.tscn")


func _build() -> void:
	_root = SCENE.instantiate()
	add_child(_root)
	_tree = _root.get_node("%Pages")
	_text = _root.get_node("%Text")
	_hint = _root.get_node("%Hint")
	_tree.item_selected.connect(_on_selected)
	var title := _root.get_node("%Title") as Label   # (gold on ink: the HUD look file's colours)
	title.add_theme_color_override("font_color", UiStyle.GOLD)
	title.add_theme_color_override("font_outline_color", UiStyle.INK)
	var root := _tree.create_item()
	var cats := {}
	for e: Dictionary in _entries:
		var cat: String = e["cat"]
		if not cats.has(cat):
			var c := _tree.create_item(root)
			c.set_text(0, cat.to_upper())
			c.set_selectable(0, false)
			c.set_custom_color(0, UiStyle.GOLD)
			cats[cat] = c
		var it := _tree.create_item(cats[cat])
		it.set_text(0, e["title"])
		it.set_metadata(0, e["title"])
		_items[e["title"]] = it
