class_name BloodLetter
extends Control
## The style meter's word as something that fills with the blood she takes (docs/style_meter.md, "The word"): StyleMeterHud makes it and says each
## frame what it shows. Only the letters' faces are drawn here; their dark edge is the meter's own, behind them.

const SHADER := preload("res://assets/shaders/ui/blood_letter.gdshader")
const CAPITAL := 0.714        ## how high a capital is, as a share of its size
const RISES := 9.0            ## how fast it goes up to where it should be (a share of the way, a second)...
const SINKS := 14.0           ## ...and down
const SPRING := 90.0          ## the surface swings back this hard...
const CALMS := 5.0            ## ...and comes to rest this fast
const GULP := 9.0             ## how much more blood at once makes it swing

var level := 0.0              ## how full it looks now, 0..1

var _paint := ShaderMaterial.new()
var _swing := 0.0
var _swing_speed := 0.0
var _side := 1.0
var _meant := 0.0
var _clock := 0.0
var _font: Font
var _pieces: Array = []       ## [[words, their size, where their line begins, how high that line is over the lowest one (0..1), how far along it they begin (0..1)]]
var _alpha := 1.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_paint.shader = SHADER
	material = _paint


## Another letter: it starts empty (one up) or full (one down).
func starts(at: float) -> void:
	level = at
	_meant = at


## A frame of it: this full.
func fills(to: float, delta: float) -> void:
	_clock += delta
	if to > _meant + 0.004:   # (more came in: it sloshes, now to this side, now to that)
		_side = -_side
		_swing_speed += _side * minf(to - _meant, 0.4) * GULP
	_meant = to
	level = lerpf(level, to, 1.0 - exp(-delta * (RISES if to > level else SINKS)))
	var step := minf(delta, 0.05)
	_swing_speed += (-_swing * SPRING - _swing_speed * CALMS) * step
	_swing = clampf(_swing + _swing_speed * step, -0.35, 0.35)
	_paint.set_shader_parameter(&"level", level)
	_paint.set_shader_parameter(&"swing", _swing)
	_paint.set_shader_parameter(&"clock", _clock)


## What it shows: `pieces` (as above). How high a big letter is, all of it, and how wide. No pieces: nothing.
func shows(pieces: Array, font: Font = null, tall := 1.0, whole := 1.0, wide := 1.0, alpha := 1.0) -> void:
	visible = not pieces.is_empty() and alpha > 0.0
	_pieces = pieces
	_font = font
	_alpha = alpha
	_paint.set_shader_parameter(&"tall", maxf(tall, 1.0))
	_paint.set_shader_parameter(&"whole", maxf(whole, 1.0))
	_paint.set_shader_parameter(&"wide", maxf(wide, 1.0))
	queue_redraw()


func _draw() -> void:
	for p: Array in _pieces:
		draw_set_transform_matrix(p[2])
		draw_string(_font, Vector2.ZERO, p[0], HORIZONTAL_ALIGNMENT_LEFT, -1, p[1], Color(p[3], p[4], 1, _alpha))
