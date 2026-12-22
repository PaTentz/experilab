class_name LabFold
extends VBoxContainer
## A title in the Lab you click to fold away what's under it (a category, a group, a place the search found something in).
## Its look is in the Lab's theme (resources/ui/compact_theme.tres): the types LabGroup and LabCategory.

signal clicked

var box := VBoxContainer.new()   ## what's under the title: put things in here

var _title := Button.new()
var _under := MarginContainer.new()
var _text: String


func _init(text: String, look: StringName, inset := 0) -> void:
	_text = text
	_title.theme_type_variation = look
	_title.flat = true
	_title.focus_mode = Control.FOCUS_NONE
	_title.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS   # (a long title never widens the panel)
	_title.tooltip_text = "click to fold / unfold"
	_title.pressed.connect(clicked.emit)
	add_child(_title)
	_under.add_theme_constant_override("margin_left", inset)
	_under.add_child(box)
	add_child(_under)


func is_folded() -> bool:
	return not _under.visible


func show_folded(folded: bool) -> void:
	_under.visible = not folded
	_title.text = title_text(_text, folded)


## A title as it shows, with its arrow.
static func title_text(text: String, folded: bool) -> String:
	return ("▸  " if folded else "▾  ") + text
