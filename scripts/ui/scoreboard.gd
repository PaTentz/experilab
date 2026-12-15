class_name Scoreboard
extends VBoxContainer
## The scoreboard (online: the first page Tab opens, over the Codex). Everyone in the session,
## best first: kills, deaths, assists (NetScore keeps them; they start at zero each session).
## Your partners are in their colour, you in gold. Click a player to see their story under the
## list: whom they took out how many times, who took them out, with which weapons.

## The layout is a scene (scenes/ui/net/scoreboard.tscn), a row is scenes/ui/net/score_row.tscn:
## edit them there.
const ROW := preload("res://scenes/ui/net/score_row.tscn")
const MAX_LIST := 300.0      ## the list scrolls past this many pixels

var _rows: VBoxContainer
var _scroll: ScrollContainer   ## (as tall as its rows, up to MAX_LIST)
var _details: Label
var _refresh_left := 0.0
var _shown_key := ""
var picked := 0               ## whose story shows (0: yours)


func _ready() -> void:
	_rows = %Rows
	_scroll = %Scroll
	_details = %Details
	%Note.text = %Note.text % int(NetScore.KILL_WINDOW)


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
	var b := ROW.instantiate() as Button
	b.name = "Score%d" % id
	b.button_pressed = id == picked
	var me := id == Net.my_id()
	var colour := UiStyle.GOLD if me else (NetParty.MARK_COLOUR if Net.party.partner(id) else Color(1, 1, 1, 0.92))
	OnlinePlayers.fill_row(b, [String(Net.names[id]) + ("  (you)" if me else ""),
		str(Net.score.kills(id)), str(Net.score.deaths(id)), str(Net.score.assists(id))], colour)
	b.pressed.connect(func() -> void:
		picked = id
		refresh())
	return b
