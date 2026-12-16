class_name FightEnd
extends Control
## The end of a fight on the Fight Kit (scenes/ui/fight_end.tscn): the death screen (the try,
## how far you got with its phase marks and your best, what killed you, your style, the keys)
## and the win line. Its parts, colours and fonts are the scene; FightUi fills it in.

## The phase marks on the "how far you got" bar, and your best so far (gold).
@export var mark_color := Color(1, 1, 1, 0.85)
@export var best_color := Color(1.0, 0.8, 0.3)

var _marks: PackedFloat32Array = []
var _best := -1.0


func _ready() -> void:
	(%BarMarks as Control).draw.connect(_draw_marks)


## Fade: `dim` for the darkening, `k` for the words (both 0..1).
func fade(dim: float, k: float) -> void:
	(%Dim as CanvasItem).modulate.a = dim
	(%Box as CanvasItem).modulate.a = k


## Fade all but the keys (0..1): you won, and there's something to see. After show_won.
func only_hint(k: float) -> void:
	(%Dim as CanvasItem).self_modulate.a = 1.0 - k
	for c in (%Box as Node).get_children():
		if c.name != &"Hint":
			(c as CanvasItem).modulate.a = 1.0 - k


## Won: the name beaten, tries and time, your best time if it was better, the style line, the leave key.
func show_won(title: String, sub: String, best_time: String, style_main: String, style_best: String, style_color: Color, hint: String) -> void:
	_only(["Title", "Sub", "BestTime", "StyleRow", "Hint"])
	(%Title as Label).text = title
	(%Title as Label).modulate = best_color.lightened(0.2)
	(%Sub as Label).text = sub
	_line("BestTime", best_time)
	_style(style_main, style_best, style_color)
	_line("Hint", hint)


## Lost: its death line, the try, how far you got (left = what it had left, marks, best), what
## killed you, the style line, the keys.
func show_lost(death_line: String, title: String, name_: String, left: float, marks: PackedFloat32Array, best: float,
		got: String, best_text: String, killed_by: String, style_main: String, style_best: String, style_color: Color, hint: String) -> void:
	_only(["DeathLine", "Title", "Progress", "KilledBy", "StyleRow", "Hint"])
	_line("DeathLine", death_line)
	(%Title as Label).text = title
	(%Title as Label).modulate = Color.WHITE
	(%BarName as Label).text = name_
	(%BarLeft as Control).anchor_right = clampf(left, 0.0, 1.0)
	_marks = marks
	_best = best
	(%BarMarks as Control).queue_redraw()
	(%Got as Label).text = got
	(%BestPct as Label).text = best_text
	_line("KilledBy", killed_by)
	_style(style_main, style_best, style_color)
	_line("Hint", hint)


func _only(names: Array) -> void:
	for c in (%Box as Node).get_children():
		(c as CanvasItem).visible = names.has(String(c.name))


func _line(part: String, text: String) -> void:
	var l := get_node("%" + part) as Label
	l.text = text
	l.visible = l.visible and text != ""


func _style(main: String, best: String, col: Color) -> void:
	(%StyleRow as CanvasItem).visible = main != ""
	(%StyleMain as Label).text = main
	(%StyleMain as Label).modulate = col
	(%StyleBest as Label).text = best
	(%StyleBest as Label).visible = best != ""


func _draw_marks() -> void:
	var m := %BarMarks as Control
	var h := m.size.y
	for x01 in _marks:
		m.draw_line(Vector2(m.size.x * x01, -3.0), Vector2(m.size.x * x01, h + 3.0), mark_color, 2.0)
	if _best >= 0.0:   # (your best: how far you took it, from the right)
		var bx := m.size.x * (1.0 - _best)
		m.draw_line(Vector2(bx, -5.0), Vector2(bx, h + 5.0), best_color, 2.0)
