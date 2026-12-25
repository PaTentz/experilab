@tool
class_name BubbleBox
extends Control
## One bubble with words on the screen, drawn as in a comic: the bubble, its words, a strip with a name, the key that goes on, and a tail that points
## at whoever says it. Words written in CAPITALS come out heavy; when half of a line is, its bubble has spikes: a yell. Whoever has one fills it
## (fill), puts it somewhere (position) and says where the tail points (points_at). scenes/ui/bubble.tscn shows an example of it in the editor; its
## look is resources/ui/bubble_look.tres.

const NOWHERE := Vector2(INF, INF)   ## points_at: nobody to point at, no tail
const NAME_UP := 0.62                ## how much of the strip with the name sticks out over the bubble (1 = the size of its letters)
const NAME_TURN := 0.035             ## how crooked that strip is stuck on

@export var look: BubbleLook
@export var paper := Color(1.0, 0.93, 0.8)      ## the colour of the bubble
@export var strip := Color(1.0, 0.78, 0.22)     ## the colour of the strip with the name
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
			_draw_tail()
var pop_time := 0.0           ## a new line jumps out of whoever says it, in this many seconds (Talk's: Line Pop Time); 0 = it's just there
var near := 1.0:              ## 1 = its whole size, 0 = gone back into whoever says it: you're too far to read it
	set(v):
		if v != near:
			near = v
			_set_scale()

var _para := TextParagraph.new()
var _body := Rect2()          ## the bubble itself: the name and the key stick out of it
var _shape := PackedVector2Array()
var _yells := false
var _luck := 0                ## the same words always get the same wobble
var _filling := false
var _since_new := 1000.0      ## seconds since these words came
# What is drawn where, so a bubble that follows a head costs nearly nothing: only its tail is drawn again.
var _page: Control            ## the bubble and its words; this one grows and shrinks (_set_scale)
var _under: Control           ## behind it: the black of the tail
var _over: Control            ## on it: the paper of the tail, the name, the key


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page = _sheet(self, _on_page)
	_under = _sheet(_page, _on_under)
	_under.show_behind_parent = true
	_over = _sheet(_page, _on_over)
	item_rect_changed.connect(_draw_tail)   # (it moved: the tail still points there)
	_measure()


func _sheet(on: Node, draws: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(draws)
	on.add_child(c, false, Node.INTERNAL_MODE_FRONT)
	return c


## New words in it, on someone's paper. Its size is right at once.
func fill(its_words: String, its_who := "", its_key := "", its_paper := Color.WHITE, its_strip := Color.WHITE) -> void:
	if its_words != words:
		_since_new = 0.0
	elif its_who == who and its_key == key and its_paper == paper and its_strip == strip:
		return
	_filling = true
	paper = its_paper
	strip = its_strip
	words = its_words
	who = its_who
	key = its_key
	_filling = false
	_measure()


## It jumps out again, though the words are the same.
func again() -> void:
	_since_new = 0.0
	_set_scale()


func _process(delta: float) -> void:
	if _since_new < pop_time:
		_since_new += delta
		_set_scale()


## Is this word written in capitals? (One letter by itself doesn't say: "I", "A".)
static func is_loud(word: String) -> bool:
	return _letters(word) >= 2 and word == word.to_upper()


## Which words of a line are heavy: the ones in capitals, and an "I" or a "-" between two of those.
static func loud_words(line: PackedStringArray) -> Array[bool]:
	var out: Array[bool] = []
	for w in line:
		out.append(is_loud(w))
	for i in range(1, line.size() - 1):
		out[i] = out[i] or (out[i - 1] and is_loud(line[i + 1]) and line[i] == line[i].to_upper())
	return out


static func _letters(word: String) -> int:
	var n := 0
	for c in word:
		n += int(c.to_upper() != c.to_lower())
	return n


## Is the line a yell: is at least half of it in capitals?
static func is_yell(line: String) -> bool:
	var all := 0
	var up := 0
	for w in line.split(" "):
		all += _letters(w)
		up += _letters(w) if is_loud(w) else 0
	return up > 0 and up * 2 >= all


## The words broken into lines of about the same length (no last line with one word in it), and the bubble round them.
func _measure() -> void:
	if _filling or look == null or look.font == null or _page == null:
		return
	_luck = absi(words.hash()) % 100000
	_yells = is_yell(words)
	_para.clear()
	_para.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_para.line_spacing = -1.0
	_para.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_TRIM_EDGE_SPACES
	var run := ""
	var was := false
	var list := words.split(" ")
	var heavy := loud_words(list)
	var longest := 0.0
	for i in list.size():
		longest = maxf(longest, _word_wide(list[i], heavy[i]))
		if heavy[i] != was:
			_add(run, was)
			run = ""
		was = heavy[i]
		run += list[i] + (" " if i < list.size() - 1 else "")
	_add(run, was)
	_para.width = -1.0
	var one := ceilf(_para.get_non_wrapped_size().x) + 2.0
	var wide := minf(one, maxf(look.most_width, longest))   # (a word is never broken: the bubble is at least as wide as its longest)
	_para.width = wide
	if one > wide:
		var high := _para.get_size().y
		var least := maxf(wide * 0.45, longest)
		for i in 7:   # (the narrowest one that is no taller)
			var half := (least + wide) * 0.5
			_para.width = half
			if _para.get_size().y > high + 0.5:
				least = half
			else:
				wide = half
		_para.width = ceilf(wide)
	var room := _room()
	var inside := Vector2(_para.width, _para.get_size().y)
	if who != "":
		inside.x = maxf(inside.x, _name_wide() - room.x)
		inside.y += 6.0
	_body = Rect2(Vector2(0.0, NAME_UP * look.small_size + NAME_TURN * _name_wide() if who != "" else 0.0), (inside + room * 2.0).ceil())
	_shape = Ink.yell(_body, _luck, look.spikes) if _yells else Ink.blob(_body, _luck)
	size = _body.end + Vector2(0.0, look.small_size * 0.7 if key != "" else 0.0)
	_page.queue_redraw()
	_draw_tail()


func _add(run: String, loud: bool) -> void:
	if run != "":
		_para.add_string(run, look.loud if loud else look.font, look.words_size + int(loud))


func _word_wide(word: String, loud: bool) -> float:
	return ceilf((look.loud if loud else look.font).get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, look.words_size + int(loud)).x) + 2.0


func _room() -> Vector2:
	return look.padding + Vector2.ONE * look.spikes * 0.55 if _yells else look.padding


func _name_wide() -> float:
	return look.loud.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, look.small_size).x + 16.0


func _draw_tail() -> void:
	if _page == null:
		return
	_set_scale()
	_under.queue_redraw()
	_over.queue_redraw()


## A new line comes out of whoever says it: small, a little too big, right. And it goes back there as you walk off (near).
func _set_scale() -> void:
	if look == null or _page == null:
		return
	var big := near
	if _since_new < pop_time:
		var t := _since_new / pop_time
		big *= lerpf(0.55, 1.0, t) + sin(t * PI) * 0.13
	var from := points_at - global_position if points_at.is_finite() else _body.get_center()
	from = from.clamp(_body.position - Vector2.ONE * look.tail_length, _body.end + Vector2.ONE * look.tail_length)
	_page.scale = Vector2.ONE * maxf(big, 0.01)
	_page.position = from * (1.0 - big)


func _on_page() -> void:
	if _shape.is_empty():
		return
	Ink.paint(_page, Ink.fatter(_shape, look.line_thin, look.line_thick), look.ink)
	Ink.paint(_page, _shape, paper.darkened(0.2))
	Ink.paint(_page, Ink.lit(_shape, _body, look.shade), paper)
	if not _yells:
		Ink.strokes(_page, _shape, _body.get_center(), look.ink, _luck)
	var text := Vector2(_para.width, _para.get_size().y)
	_para.draw(_page.get_canvas_item(), Vector2(_body.get_center().x - text.x * 0.5, _body.end.y - _room().y - text.y - 0.5), look.ink)


func _on_under() -> void:
	var t := _tail()
	if not t.is_empty():
		Ink.tail_line(_under, t[0], t[1], look.tail_width, t[2], look)


func _on_over() -> void:
	if _shape.is_empty():
		return
	var t := _tail()
	if not t.is_empty():
		Ink.tail(_over, t[0], t[1], look.tail_width, t[2], paper)
	if who != "":
		_draw_name()
	if key != "":
		_draw_key()


## The tail: from where inside the bubble, to where, and which way it bends. [] = none.
func _tail() -> Array:
	if not points_at.is_finite() or _shape.is_empty():
		return []
	var middle := _body.get_center()
	var to := points_at - global_position
	if Geometry2D.is_point_in_polygon(to, _shape):
		return []
	var out := Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([middle, to]), _shape)
	var root: Vector2 = out[0][-1] if not out.is_empty() else middle
	to = root + (to - root).limit_length(look.tail_most)
	return [root + (middle - root).limit_length(look.tail_width * 0.5), to, 0.16 if to.x < middle.x else -0.16]


func _draw_name() -> void:
	_over.draw_set_transform(Vector2(12.0, _body.position.y - NAME_UP * look.small_size), -NAME_TURN)
	var box := Rect2(Vector2.ZERO, Vector2(_name_wide(), look.small_size + 5.0))
	var cut := Ink.strip(box, _luck)
	Ink.paint(_over, Ink.fatter(cut, look.line_thin * 0.85, look.line_thick * 0.85), look.ink)
	Ink.paint(_over, cut, strip)
	_over.draw_string(look.loud, Vector2(8.0, look.small_size + 1.0), who, HORIZONTAL_ALIGNMENT_LEFT, -1, look.small_size, look.ink)
	_over.draw_set_transform(Vector2.ZERO)


func _draw_key() -> void:
	var cap := Ink.key_size(key, look.small_size, look)
	Ink.key(_over, Rect2(_body.end - Vector2(cap.x + 10.0, look.small_size * 0.55), cap), _luck, key, look.small_size, look)
