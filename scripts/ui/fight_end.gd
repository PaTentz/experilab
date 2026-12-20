class_name FightEnd
extends Control
## The end of a fight on the Fight Kit (scenes/ui/fight_end.tscn): the death screen (the try,
## how far you got with its phase marks and your best, what killed you, your style, the keys)
## and the win line. Its parts, colours and fonts are the scene; FightUi fills it in.

## The phase marks on the "how far you got" bar, and your best so far (gold).
@export var mark_color := Color(1, 1, 1, 0.85)
@export var best_color := Color(1.0, 0.8, 0.3)

## Under each phase of that bar: how often you got past it and died in it, then its time this try and your best (the speedrun splits).
@export var count_color := Color(1, 1, 1, 0.6)
@export var died_color := Color(1.0, 0.45, 0.45, 0.75)
@export var split_color := Color(1, 1, 1, 0.9)
@export_range(8, 24) var count_size := 11

var _marks: PackedFloat32Array = []
var _best := -1.0
## The phases under the bar: [{name, lo, hi (the bar's 0..1, his health), counts, died, time, best, new_best, died_here}].
var _phases: Array = []


func _ready() -> void:
	(%BarMarks as Control).draw.connect(_draw_marks)
	(%PhaseCounts as Control).draw.connect(_draw_phases)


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
	(%PhaseCounts as CanvasItem).visible = not _phases.is_empty()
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


## Before show_lost: the phases under the bar (see _phases; [] = none, a fight without phases) and the time line ("" = none).
func set_record(phases: Array, times: String) -> void:
	_phases = phases
	(%PhaseCounts as Control).queue_redraw()
	(%Times as Label).text = times
	(%Times as Label).visible = times != ""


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


func _draw_phases() -> void:
	var c := %PhaseCounts as Control
	var font := c.get_theme_default_font()
	var line := float(count_size) + 3.0
	for p: Dictionary in _phases:
		var x0: float = c.size.x * float(p["lo"])
		var w: float = c.size.x * (float(p["hi"]) - float(p["lo"]))
		var y := float(count_size)
		var name_: String = p["name"]
		_text(c, font, Vector2(x0 + (w - font.get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, count_size).x) * 0.5, y), name_, Color(count_color, count_color.a * 0.75))
		y += line
		var counts: String = p["counts"]
		var died: String = p["died"]
		var wc := font.get_string_size(counts + died, HORIZONTAL_ALIGNMENT_LEFT, -1, count_size).x
		var x := x0 + (w - wc) * 0.5
		_text(c, font, Vector2(x, y), counts, count_color)
		_text(c, font, Vector2(x + font.get_string_size(counts, HORIZONTAL_ALIGNMENT_LEFT, -1, count_size).x, y), died, died_color)
		var t: String = p["time"]
		var b: String = p["best"]
		var wt := font.get_string_size(t + b, HORIZONTAL_ALIGNMENT_LEFT, -1, count_size).x
		x = x0 + (w - wt) * 0.5
		_text(c, font, Vector2(x, y + line), t, best_color if p["new_best"] else died_color if p["died_here"] else split_color)
		_text(c, font, Vector2(x + font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, count_size).x, y + line), b, best_color)


func _text(c: Control, font: Font, at: Vector2, s: String, col: Color) -> void:
	if s == "":
		return
	c.draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, count_size, 3, Color(0, 0, 0, 0.85 * col.a))
	c.draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, count_size, col)


func _draw_marks() -> void:
	var m := %BarMarks as Control
	var h := m.size.y
	for x01 in _marks:
		m.draw_line(Vector2(m.size.x * x01, -3.0), Vector2(m.size.x * x01, h + 3.0), mark_color, 2.0)
	if _best >= 0.0:   # (your best: how far you took it, from the right)
		var bx := m.size.x * (1.0 - _best)
		m.draw_line(Vector2(bx, -5.0), Vector2(bx, h + 5.0), best_color, 2.0)
