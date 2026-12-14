class_name OnlinePlayers
extends VBoxContainer
## Esc > PLAYERS (online only): everyone in the session, one row each: name, party, ping.
## Right-click a row (or press it) for what you can do with that player: invite them to your
## party, or leave yours (NetParty). The list keeps itself up to date while it's open.

const WIDTHS := [230.0, 100.0, 80.0, 46.0]   ## name, party, ping, then K, D, A

var _rows: VBoxContainer
var _menu: PopupMenu
var _menu_for := 0            ## the player the menu is about
var _refresh_left := 0.0
var _shown_key := ""          ## (rows are rebuilt only when who / what changes)
var back: Button              ## (the pause menu wires it)
var details: Label            ## a player's story (kills, deaths, whom, with what), after Show stats
var _details_for := 0


func _init() -> void:
	add_theme_constant_override("separation", 8)
	custom_minimum_size = Vector2(620, 0)
	add_child(UiStyle.title("PLAYERS", 34))
	add_child(UiStyle.line("right-click a player for party options and stats  ·  your party can't hurt each other", 13, Color(UiStyle.GOLD, 0.85)))
	var head := row_labels(["NAME", "PARTY", "PING", "K", "D", "A"], Color(1, 1, 1, 0.45), 12)
	head.custom_minimum_size = Vector2(0, 22)
	var indent := MarginContainer.new()   # (in line with the names inside the rows)
	indent.add_theme_constant_override("margin_left", 12)
	indent.add_child(head)
	add_child(indent)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(620, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 4)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	details = UiStyle.line("", 14)
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.custom_minimum_size = Vector2(600, 0)
	details.visible = false
	add_child(details)
	back = Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(300, 40)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(back)
	_menu = PopupMenu.new()
	_menu.id_pressed.connect(_on_menu)
	add_child(_menu)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		refresh()


## Rebuild the rows from the session as it is now.
func refresh() -> void:
	_refresh_left = 0.5
	var ids: Array = Net.names.keys()
	var key := str(ids, Net.party.party_of, Net.party.ping_of, Net.score.table)
	if key == _shown_key:
		return
	_shown_key = key
	details.visible = Net.names.has(_details_for)
	if details.visible:
		details.text = Net.score.details(_details_for)
	for c: Node in _rows.get_children():   # (out at once: the new rows keep their names, row_count is right)
		_rows.remove_child(c)
		c.queue_free()
	if not Net.online():
		_rows.add_child(UiStyle.line("Not online: host or join a game from the main menu.", 14))
		return
	for id: int in ids:
		_rows.add_child(_make_row(id))


func row_count() -> int:
	return _rows.get_child_count()


func _make_row(id: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(600, 36)
	b.name = "Player%d" % id
	var me := id == Net.my_id()
	var mate := Net.party.partner(id)
	var party_text := "you" if me and not Net.party.in_party() else ("your party" if me or mate else ("in a party" if int(Net.party.party_of.get(id, 0)) != 0 else ""))
	var ping := int(Net.party.ping_of.get(id, -1))
	var colour := NetParty.MARK_COLOUR if mate or (me and Net.party.in_party()) else Color(1, 1, 1, 0.92)
	var labels := row_labels([String(Net.names[id]) + ("  (you)" if me else ""), party_text,
		"host" if id == NetLink.HOST else ("%d ms" % ping if ping >= 0 else ""),
		str(Net.score.kills(id)), str(Net.score.deaths(id)), str(Net.score.assists(id))], colour, 16)
	labels.set_anchors_preset(Control.PRESET_FULL_RECT)
	labels.offset_left = 12
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(labels)
	b.pressed.connect(func() -> void: open_menu(id, b.get_screen_position() + Vector2(40, b.size.y)))
	b.gui_input.connect(func(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			open_menu(id, mb.global_position)
			b.accept_event())
	return b


## A row of labels (one per column): widths[i] wide (the last width serves every later column).
static func row_labels(texts: Array, colour: Color, size: int, widths: Array = WIDTHS) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for i in texts.size():
		var l := Label.new()
		l.text = String(texts[i])
		l.custom_minimum_size = Vector2(float(widths[mini(i, widths.size() - 1)]), 0)
		l.clip_text = true
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_FILL
		l.add_theme_font_size_override("font_size", size)
		l.add_theme_color_override("font_color", colour)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(l)
	return row


## What you can do with this player, as a little menu at `at` (screen position).
func open_menu(id: int, at: Vector2) -> void:
	_menu_for = id
	_menu.clear()
	var me := id == Net.my_id()
	if not me and not Net.party.partner(id):
		_menu.add_item("Invite to party", 1)
	if (me or Net.party.partner(id)) and Net.party.in_party():
		_menu.add_item("Leave party", 2)
	_menu.add_item("Show stats", 3)
	_menu.reset_size()
	_menu.position = Vector2i(at)
	_menu.popup()


func _on_menu(choice: int) -> void:
	match choice:
		1:
			Net.party.invite(_menu_for)
		2:
			Net.party.leave()
		3:
			_details_for = _menu_for
	_shown_key = ""   # (show the change as soon as the host's list comes back)
	refresh()
