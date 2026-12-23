class_name SpeedCurves
extends RefCounted
## The two curves round the crosshair that open out, thicken and fill as your speed adds damage. Their settings are the
## sword's (BladeStats; Lab > HUD & screen > Rings round the crosshair), for every weapon: the sword's crosshair (SwordHud) and the
## guns' (Gun.draw_with_crosshair) both draw them from here.

var radius := 0.0   ## how far out (pixels)
var width := 0.0    ## how thick (pixels)
var span := 0.0     ## half of one curve's length (radians)
var turn := 0.0     ## which way round they stand (radians)
var full := 1.0     ## how full (0..1)
var _st: BladeStats


## Their shape for a weapon's damage `mult` from your speed. Most of the opening up comes by x2.
func _init(st: BladeStats, momentum: Momentum, mult: float) -> void:
	_st = st
	var heat := momentum.heat(mult)
	var top := momentum.top_heat(mult) if momentum.top() > 2.0 else heat
	radius = st.curves_distance + st.curves_spread * (heat * 7.0 + top * 4.0) / 11.0
	width = st.curves_thickness + st.curves_thicker * (heat * 1.5 + top) / 2.5
	span = deg_to_rad(st.curves_length * 0.5)
	turn = deg_to_rad(st.curves_turn)
	if st.curves_fill:
		full = momentum.share(mult)


## How visible they are now (0..1): always, or for a moment when your speed's damage goes up (as the number shows it, "x1.4").
static func seen(st: BladeStats, hud: Hud, mult: float) -> float:
	hud.note_rise("curves", snappedf(maxf(mult, 1.0), 0.1))
	return 1.0 if st.curves_always else hud.shown("curves", st.curves_fade_after, st.curves_fade_in, st.curves_fade_out)


## Draws them on `cv` round `c`, `see` (0..1) visible: in `col` (the speed's colour) or `white` with Curves Go Yellow off.
func draw(hud: Hud, cv: CanvasItem, c: Vector2, outline: Color, white: Color, col: Color, see: float) -> void:
	see *= _st.curves_opacity
	if see <= 0.0:
		return
	var line := col if _st.curves_yellow else white
	line.a *= see
	var empty := _st.curves_empty_color
	empty.a *= see * hud.crosshair.crosshair_opacity
	for side: float in [1.0, -1.0]:   # (the right one, the left one: each from its lower end up)
		var mid := turn + (0.0 if side > 0.0 else PI)
		var low := mid + span * side
		var high := mid - span * side
		if _st.curves_edge > 0.0:
			cv.draw_arc(c, radius, low, high, 32, Color(outline, outline.a * see), width + 2.0 * _st.curves_edge)
		if full < 1.0:
			cv.draw_arc(c, radius, low, high, 32, empty, width)
		if full > 0.0:
			cv.draw_arc(c, radius, low, lerpf(low, high, full), 32, line, width)
