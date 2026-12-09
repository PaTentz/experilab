class_name Scoreboard
extends VBoxContainer
## The scoreboard (online: the first page Tab opens, over the Codex). Everyone in the session,
## best first: kills, deaths, assists (NetScore keeps them; they start at zero each session).
## Your partners are in their colour, you in gold. Click a player to see their story under the
## list: whom they took out how many times, who took them out, with which weapons.

const NAME_W := 300.0
const COL_W := 70.0
const MAX_LIST := 300.0      ## the list scrolls past this many pixels

var _rows: VBoxContainer
var _scroll: ScrollContainer   ## (as tall as its rows, up to MAX_LIST)
var _details: Label
var _refresh_left := 0.0
var _shown_key := ""
var picked := 0               ## whose story shows (0: yours)


func _init() -> void:
	add_theme_constant_override("separation", 8)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(640, 0)
	add_child(UiStyle.line("this session  ·  the last player to hit someone within %d s gets the kill  ·  click a player for their story" % int(NetScore.KILL_WINDOW), 13, Color(UiStyle.GOLD, 0.85)))
	var head := OnlinePlayers.row_labels(["NAME", "KILLS", "DEATHS", "ASSISTS"], Color(1, 1, 1, 0.45), 12, [NAME_W, COL_W])
	head.custom_minimum_size = Vector2(0, 22)
	add_child(_indented(head))
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(640, 40)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 4)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)
	var panel := PanelContainer.new()
	add_child(panel)
	var pad := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(pad)
	_details = UiStyle.line("", 15, Color(1, 1, 1, 0.9))
	_details.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pad.add_child(_details)


func _indented(c: Control) -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_child(c)
	return m


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_refresh_left -= delta
	if _refresh_left <= 0.0:
		refresh()


## Rebuild from the table as it is now (only when something changed).
func refresh() -> void:
	_refresh_left = 0.5
	if not Net.names.has(picked):
		picked = Net.my_id()
	var key := str(Net.names, Net.score.table, Net.party.party_of, picked)
	if key == _shown_key:
		return
	_shown_key = key
	for c: Node in _rows.get_children():
		c.free()
	if not Net.online():
		_rows.add_child(UiStyle.line("Not online: host or join a game from the main menu.", 14))
		_details.text = ""
		return
	for id: int in Net.score.ranked():
		_rows.add_child(_make_row(id))
	_scroll.custom_minimum_size.y = minf(_rows.get_child_count() * 38.0, MAX_LIST)
	_details.text = Net.score.details(picked)


func row_count() -> int:
	return _rows.get_child_count()


func _make_row(id: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(620, 34)
	b.name = "Score%d" % id
	b.toggle_mode = true
	b.button_pressed = id == picked
	var me := id == Net.my_id()
	var colour := UiStyle.GOLD if me else (NetParty.MARK_COLOUR if Net.party.partner(id) else Color(1, 1, 1, 0.92))
	var labels := OnlinePlayers.row_labels([String(Net.names[id]) + ("  (you)" if me else ""),
		str(Net.score.kills(id)), str(Net.score.deaths(id)), str(Net.score.assists(id))], colour, 16, [NAME_W, COL_W])
	labels.set_anchors_preset(Control.PRESET_FULL_RECT)
	labels.offset_left = 12
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(labels)
	b.pressed.connect(func() -> void:
		picked = id
		refresh())
	return b
