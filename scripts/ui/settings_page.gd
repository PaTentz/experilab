class_name SettingsPage
extends VBoxContainer
## The pause menu's SETTINGS page (Pause.settings; its layout: scenes/ui/pause_menu.tscn, SettingsPage): a row per setting,
## in the order of SettingDefs.LIST under their headings, what the one you're on does, and Defaults. The rows scroll: a
## focused one scrolls itself into view, so a controller never loses its place.

var rows := {}   ## setting id -> its SettingRow

@onready var back: Button = %SettingsBack   ## (the pause menu wires it)
@onready var _hint: Label = %SetHint
@onready var _list: VBoxContainer = %List
var _pad_map: ControllerMap   ## the picture of the controller layout in use, under its row


func _ready() -> void:
	var heading := ""
	for d in SettingDefs.LIST:
		if d.section != heading:
			heading = d.section
			_header(heading)
		var row := SettingRow.of(d)
		row.picked.connect(_explain.bind(d))
		row.changed.connect(_refresh_pad_map)
		_list.add_child(row)
		rows[d.id] = row
		if d.id == "controller_layout":
			_pad_map = ControllerMap.new()
			_list.add_child(_pad_map)
	(%Defaults as Button).pressed.connect(func() -> void:
		Settings.reset()
		refresh())


func _header(text: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	_list.add_child(gap)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(UiStyle.GOLD, 0.85))
	_list.add_child(l)


func _explain(d: SettingDef) -> void:
	_hint.text = d.hint


## The row a controller or the keyboard starts on.
func first() -> Control:
	var row: SettingRow = rows["stick_sensitivity" if Pad.using_pad else "mouse_sensitivity"]
	_explain(row.def)
	return row.control


func refresh() -> void:
	for row: SettingRow in rows.values():
		row.refresh()
	_refresh_pad_map()


func _refresh_pad_map() -> void:
	if _pad_map != null:
		_pad_map.which = Pad.layout
