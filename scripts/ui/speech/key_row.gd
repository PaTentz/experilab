@tool
class_name KeyRow
extends Control
## Keys and what they do now, side by side ("e  say it", "esc  leave"), in the comic's look (resources/ui/bubble_look.tres).

const APART := 16.0

@export var look: BubbleLook
@export var keys := PackedStringArray():    ## the keys' names
	set(v):
		keys = v
		_measure()
@export var does := PackedStringArray():    ## what each one does
	set(v):
		does = v
		_measure()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_measure()


func _measure() -> void:
	if look != null and look.font != null:
		size = Vector2(_each(false), look.small_size + 9.0)
	queue_redraw()


func _draw() -> void:
	if look != null and look.font != null:
		_each(true)


## Goes along them, drawing them or not. Returns how wide they are together.
func _each(draws: bool) -> float:
	var x := 2.0
	for i in mini(keys.size(), does.size()):
		var cap := Ink.key_size(keys[i], look.small_size - 1, look)
		var at := Vector2(x + cap.x + 7.0, cap.y - 1.5)
		if draws:
			Ink.key(self, Rect2(Vector2(x, 1.0), cap), i + 5, keys[i], look.small_size - 1, look)
			draw_string_outline(look.font, at, does[i], HORIZONTAL_ALIGNMENT_LEFT, -1, look.small_size + 1, 6, look.ink)
			draw_string(look.font, at, does[i], HORIZONTAL_ALIGNMENT_LEFT, -1, look.small_size + 1, look.pale)
		x = at.x + look.font.get_string_size(does[i], HORIZONTAL_ALIGNMENT_LEFT, -1, look.small_size + 1).x + APART
	return maxf(x - APART + 2.0, 0.0)
