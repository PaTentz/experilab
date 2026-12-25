@tool
class_name BubbleBox
extends Control
## One bubble with words on the screen: its shape, its words, and its tail, which points at whoever says them. Whoever has one fills it
## (fill), puts it somewhere (position) and says where the tail points (points_at). scenes/ui/bubble.tscn shows an example of it in the editor;
## its look is resources/ui/bubble_look.tres.

const NOWHERE := Vector2(INF, INF)   ## points_at: nobody to point at, no tail
const ROUND := 5                     ## a corner is made of this many short lines

@export var look: BubbleLook
@export var words_color := Color.WHITE
@export var edge_color := Color(0.1, 0.05, 0.15)   ## the colour behind the words, and a lighter one of it round them
@export_multiline var words := "What they say to you.":
	set(v):
		words = v
		_measure()
@export var who := "":        ## the name over the words ("" = none)
	set(v):
		who = v
		_measure()
@export var key := "":        ## the key that goes on, in the corner ("" = none)
	set(v):
		key = v
		_measure()

var points_at := NOWHERE:     ## where the tail points, on the screen
	set(v):
		if v != points_at:
			points_at = v
			queue_redraw()

var _para := TextParagraph.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_measure()


## New words in it, in someone's colours. Its size is right at once.
func fill(its_words: String, its_who := "", its_key := "", color := Color.WHITE, edge := Color.BLACK) -> void:
	if its_words == words and its_who == who and its_key == key and color == words_color and edge == edge_color:
		return
	words_color = color
	edge_color = edge
	words = its_words
	who = its_who
	key = its_key


func _font() -> Font:
	return look.font if look.font != null else get_theme_default_font()


## The words broken into lines of about the same length (no last line with one word in it), and the box round them.
func _measure() -> void:
	if look == null or not is_inside_tree():
		return
	var font := _font()
	var one := ceilf(font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, look.words_size).x) + 1.0
	_para.clear()
	_para.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	_para.add_string(words, font, look.words_size)
	var wide := minf(one, look.most_width)
	_para.width = wide
	if one > look.most_width:
		var high := _para.get_size().y
		var least := wide * 0.45
		for i in 7:   # (the narrowest one that is no taller)
			var half := (least + wide) * 0.5
			_para.width = half
			if _para.get_size().y > high + 0.5:
				least = half
			else:
				wide = half
		_para.width = ceilf(wide)
	var inside := Vector2(_para.width, _para.get_size().y)
	for small: String in [who, key]:
		if small != "":
			inside.x = maxf(inside.x, _small(small))
	if who != "":
		inside.y += _small_high()
	if key != "":
		inside.y += _small_high() * 0.8
	size = (inside + look.padding * 2.0).ceil()
	queue_redraw()


func _small(text: String) -> float:
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, look.small_size).x


func _small_high() -> float:
	return _font().get_height(look.small_size)


func _draw() -> void:
	if look == null:
		return
	var shape := _outline()
	draw_colored_polygon(shape, Color(edge_color.darkened(0.55), look.solid))
	if look.edge_width > 0.0:
		shape.append(shape[0])
		draw_polyline(shape, Color(words_color, 0.75), look.edge_width, true)
	var font := _font()
	var y := look.padding.y
	if who != "":
		draw_string(font, Vector2(0.0, y + font.get_ascent(look.small_size)), who, HORIZONTAL_ALIGNMENT_CENTER, size.x, look.small_size, Color(words_color, 0.7))
		y += _small_high()
	_para.draw(get_canvas_item(), Vector2((size.x - _para.width) * 0.5, y), words_color)
	if key != "":
		draw_string(font, Vector2(0.0, size.y - look.padding.y * 0.8), key, HORIZONTAL_ALIGNMENT_RIGHT, size.x - look.padding.x, look.small_size, Color(1, 1, 1, 0.8))


## Its edge, all the way round: a box with round corners, and the tail on the side that's nearest to what it points at.
func _outline() -> PackedVector2Array:
	var r := minf(look.corner, minf(size.x, size.y) * 0.5)
	var half := look.tail_width * 0.5
	var to := points_at - global_position if points_at.is_finite() else NOWHERE
	var side := -1   # 0 top, 1 right, 2 bottom, 3 left
	if to.is_finite() and not Rect2(Vector2.ZERO, size).has_point(to):
		var out := [-to.y, to.x - size.x, to.y - size.y, -to.x]   # (how far outside each side it is)
		side = out.find(out.max())
	var out_line := PackedVector2Array()
	var middles := [Vector2(size.x - r, r), Vector2(size.x - r, size.y - r), Vector2(r, size.y - r), Vector2(r, r)]   # (the corner each side ends in)
	for s in 4:
		if s == side:
			var along := Vector2.RIGHT.rotated(s * PI * 0.5)
			var from: Vector2 = [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)][s]
			var long := size.x if s % 2 == 0 else size.y
			var at := clampf((to - from).dot(along), minf(r + half, long * 0.5), maxf(long - r - half, long * 0.5))
			var root := from + along * at
			out_line.append(root - along * half)
			out_line.append(root + (to - root).limit_length(look.tail_most))
			out_line.append(root + along * half)
		for i in ROUND + 1:
			out_line.append(middles[s] + Vector2.UP.rotated((s + float(i) / ROUND) * PI * 0.5) * r)
	return out_line
