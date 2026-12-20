class_name BossBar
extends Control
## The fight's boss bar (scenes/ui/boss_bar.tscn): its parts, colours and fonts are the scene
## (edit them there). FightUi places it (bottom or top centre) and gives it the numbers every frame.
## Root = the bar itself; the name sits above it, the posture bar under it.

## The notch where a phase begins: its colour, and the dark edge round it.
@export var mark_color := Color(1, 1, 1, 0.85)
@export var mark_edge := Color(0, 0, 0, 0.7)
## The glow round the notch it just passed.
@export var mark_glow := Color(1.0, 0.85, 0.6, 0.18)
## Posture: its colour building up, near breaking, and broken (your finisher window, flashing).
@export var posture_low := Color(1.0, 0.9, 0.7)
@export var posture_high := Color(1.0, 0.55, 0.15)
@export var posture_broken := Color(1.0, 0.82, 0.25)

var _marks: PackedFloat32Array = []
var _glow_at := -1
var _glow := 0.0


func _ready() -> void:
	(%Marks as Control).draw.connect(_draw_marks)


## Fill it in: `chip` = what it had a moment ago, `frac` = what it has (0..1); `marks` = where
## its phases begin; `glow_at` = the notch it just passed (-1: none), `glow` 1 -> 0 as it fades;
## `posture` 0..1 (below 0: no posture bar), `broken` = its posture is broken; t = seconds.
func show_numbers(title: String, practice: String, chip: float, frac: float, marks: PackedFloat32Array,
		glow_at: int, glow: float, posture: float, broken: bool, t: float) -> void:
	(%Title as Label).text = title
	(%Practice as Label).text = practice
	(%Chip as Control).anchor_right = clampf(chip, 0.0, 1.0)
	(%Fill as Control).anchor_right = clampf(frac, 0.0, 1.0)
	_marks = marks
	_glow_at = glow_at
	_glow = glow
	(%Marks as Control).queue_redraw()
	var pb := %PostureBack as Control
	pb.visible = posture > 0.005 or broken
	if pb.visible:
		var r := 1.0 if broken else posture
		var fill := %Posture as Control
		fill.anchor_left = 0.5 - 0.5 * r
		fill.anchor_right = 0.5 + 0.5 * r
		var col := posture_low.lerp(posture_high, clampf((r - 0.5) * 2.0, 0.0, 1.0))
		if broken:
			col = Color(posture_broken, 0.55 + 0.45 * absf(sin(t * TAU * 2.5)))
		elif r >= 0.8:   # close to breaking: pulses
			col.a = 0.7 + 0.3 * sin(t * TAU * 3.0)
		fill.modulate = col


func _draw_marks() -> void:
	var m := %Marks as Control
	var h := m.size.y
	for i in _marks.size():
		var x := m.size.x * _marks[i]
		m.draw_line(Vector2(x, -3.0), Vector2(x, h + 3.0), mark_edge, 4.0)
		m.draw_line(Vector2(x, -3.0), Vector2(x, h + 3.0), mark_color, 2.0)
		if i == _glow_at and _glow > 0.0:
			for r in 4:
				UiStyle.dot(m, Vector2(x, h * 0.5), 6.0 + r * 5.0, Color(mark_glow, mark_glow.a * _glow))
