@tool
class_name AnswerBox
extends Control
## One answer you can give: a black strip with pale letters and its number; the picked one lights up and stands out to the right. The talk screen
## (scripts/autoload/talk.gd) makes one for each. Its look is resources/ui/bubble_look.tres.

const OUT := 8.0        ## the picked one stands this far out
const CAPITAL := 0.7    ## how high a capital is, against the size of the letters

@export var look: BubbleLook
@export var number := 1:
	set(v):
		number = v
		_measure()
@export var text := "What you can answer":
	set(v):
		text = v
		_measure()
@export var picked := false:
	set(v):
		picked = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_measure()


func _measure() -> void:
	if look != null and look.font != null:
		var words := look.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, look.words_size).x
		custom_minimum_size = Vector2(_words_from() + words + 14.0, maxf(look.words_size * 1.25, look.small_size + 7.0) + 4.0)
	queue_redraw()


## Where the words start: the number is before them.
func _words_from() -> float:
	return Ink.key_size(str(number), look.small_size, look).x + 13.0


func _draw() -> void:
	if look == null or look.font == null:
		return
	var box := Rect2(OUT if picked else 0.0, 0.0, size.x, custom_minimum_size.y - 4.0)   # (4: the room to the next one)
	var cap := Ink.key_size(str(number), look.small_size, look)
	var luck := number * 7 + 3
	Ink.slab(self, box, luck, look, picked)
	if picked:
		Ink.key(self, Rect2(box.position + Vector2(5.0, (box.size.y - cap.y) * 0.5), cap), luck, str(number), look.small_size, look)
	else:
		draw_string(look.loud, box.position + Vector2(5.0, (box.size.y + look.small_size * CAPITAL) * 0.5), str(number), HORIZONTAL_ALIGNMENT_CENTER, cap.x, look.small_size, look.pale.darkened(0.12))
	draw_string(look.font, box.position + Vector2(_words_from(), (box.size.y + look.words_size * CAPITAL) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, look.words_size, look.ink if picked else look.pale)
