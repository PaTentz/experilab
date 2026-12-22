class_name BossBar
extends Control
## The fight's boss bar (scenes/ui/boss_bar.tscn): its parts, colours and fonts are the scene
## (edit them there). FightUi places it (bottom or top centre) and fills it in every frame.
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

const GLOW_TIME := 1.2   ## how long the notch it just passed glows, seconds

var _marks := PackedFloat32Array()   # where its phases begin, 0..1
var _glow_at := -1   # the notch it passed last, and how strong its glow still is
var _glow := 0.0


func _ready() -> void:
	(%Marks as Control).draw.connect(_draw_marks)


## Fill it in with `f` as it is now; `bar` = how its health stands, `from_phase` = the phase this fight began at (past 1: practice).
func fill(f: Fighter, bar: FightUi.Bar, from_phase: int, with_posture: bool) -> void:
	(%Title as Label).text = f.title.to_upper()
	(%Practice as Label).text = "practice: phase %d" % from_phase if from_phase > 1 else ""
	(%Chip as Control).anchor_right = bar.chip
	(%Fill as Control).anchor_right = bar.left
	var since_phase := Fx.now() - f.phase_at
	_marks = f.phase_marks()
	_glow = maxf(1.0 - since_phase / GLOW_TIME, 0.0)
	_glow_at = f.phase - 2
	(%Marks as Control).queue_redraw()
	_fill_posture(f.posture if with_posture else null)


## Short, growing from the middle; only there while it builds or is broken.
func _fill_posture(p: Posture) -> void:
	var back := %PostureBack as Control
	back.visible = p != null and (p.ratio() > 0.005 or p.is_broken)
	if not back.visible:
		return
	var r := 1.0 if p.is_broken else p.ratio()
	var fill_ := %Posture as Control
	fill_.anchor_left = 0.5 - 0.5 * r
	fill_.anchor_right = 0.5 + 0.5 * r
	var col := posture_low.lerp(posture_high, clampf((r - 0.5) * 2.0, 0.0, 1.0))
	if p.is_broken:
		col = Color(posture_broken, 0.55 + 0.45 * absf(sin(Fx.now() * TAU * 2.5)))
	elif r >= 0.8:   # (close to breaking: pulses)
		col.a = 0.7 + 0.3 * sin(Fx.now() * TAU * 3.0)
	fill_.modulate = col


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
