extends Control
## Crosshair, hitmarker, dash charge pips, speed readout, kill counter.

var player

var _hit := 0.0
var _kill := false
var _crit := false
var _kills := 0
var _speed_label: Label
var _info_label: Label
var _help: Label
var _streaks: Array[Dictionary] = []
var _streak_intensity := 0.0


func _ready() -> void:
	add_to_group("hud")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speed_label = _make_label(34)
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_label = _make_label(26)
	_help = _make_label(18)
	_help.text = "WASD move   SPACE jump   CTRL/C slide   SHIFT dash   LMB shoot   (air) SPACE near wall = wall-kick   ESC free mouse"


func _make_label(font_size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.05, 0.22))
	l.add_theme_constant_override("outline_size", 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func on_hit(killed: bool, crit: bool = false) -> void:
	_hit = 1.0
	_kill = killed
	_crit = crit
	if killed:
		_kills += 1


func _process(delta: float) -> void:
	_hit = maxf(_hit - delta * 5.0, 0.0)
	if player != null:
		var spd: float = player.get_horizontal_speed()
		_speed_label.text = "%d" % int(spd)
		var t := clampf((spd - 9.5) / 15.0, 0.0, 1.0)
		_speed_label.add_theme_color_override("font_color", Color(1, 1, 1).lerp(Color(1.0, 0.45, 0.2), t))
	_speed_label.size = Vector2(300, 44)
	_speed_label.position = Vector2(size.x * 0.5 - 150.0, size.y - 100.0)
	_info_label.text = "POPPED: %d" % _kills
	_info_label.position = Vector2(24, 18)
	_help.position = Vector2(24, size.y - 40.0)
	_update_streaks(delta)
	queue_redraw()


## Speed-line streaks: each lives ~0.15 s, fades in/out and slides inward,
## so the effect flows instead of strobing every frame.
func _update_streaks(delta: float) -> void:
	var fxv: float = player.speed_fx() if player != null else 0.0
	_streak_intensity = lerpf(_streak_intensity, fxv, 1.0 - exp(-12.0 * delta))
	for i in range(_streaks.size() - 1, -1, -1):
		var s := _streaks[i]
		s["life"] -= delta
		s["r0"] -= delta * 0.6
		if s["life"] <= 0.0:
			_streaks.remove_at(i)
	var wanted := int(6.0 + 30.0 * _streak_intensity) if _streak_intensity > 0.02 else 0
	while _streaks.size() < wanted:
		var max_life := randf_range(0.1, 0.22)
		_streaks.append({
			"ang": randf() * TAU,
			"r0": randf_range(0.55, 0.85),
			"life": max_life,
			"max": max_life,
			"w": randf_range(1.5, 4.0),
		})


func _draw() -> void:
	var c := size * 0.5

	# Speed lines
	var edge := size.length() * 0.5
	for s: Dictionary in _streaks:
		var ang: float = s["ang"]
		var dirv := Vector2(cos(ang), sin(ang))
		var t: float = 1.0 - s["life"] / s["max"]
		var a := sin(t * PI) * 0.3 * _streak_intensity
		draw_line(c + dirv * edge * float(s["r0"]), c + dirv * edge, Color(1, 1, 1, a), s["w"])

	var outline := Color(0.1, 0.05, 0.2, 0.8)
	var white := Color(1, 1, 1, 0.95)
	for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + d * 5.0, c + d * 13.0, outline, 4.0)
		draw_line(c + d * 5.0, c + d * 13.0, white, 2.0)

	# Hitmarker: white = hit, orange = headshot, big red = kill
	if _hit > 0.0:
		var hc := Color(1, 1, 1, _hit)
		var mark_len := 9.0
		var width := 3.0
		if _crit:
			hc = Color(1.0, 0.55, 0.1, _hit)
			mark_len = 12.0
		if _kill:
			hc = Color(1.0, 0.15, 0.25, _hit)
			mark_len = 16.0
			width = 4.0
		var r := 10.0 + (1.0 - _hit) * 6.0
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n := d.normalized()
			draw_line(c + n * r, c + n * (r + mark_len), outline, width + 2.0)
			draw_line(c + n * r, c + n * (r + mark_len), hc, width)

	if player != null:
		var charges: float = player.dash_charges
		var mx: int = player.dash_charges_max
		var cyan := Color(0.3, 0.95, 1.0)
		for i in mx:
			var p := c + Vector2((float(i) - float(mx - 1) * 0.5) * 18.0, 34.0)
			var fill := clampf(charges - float(i), 0.0, 1.0)
			draw_circle(p, 7.0, Color(0, 0, 0, 0.45))
			if fill >= 1.0:
				draw_circle(p, 5.0, cyan)
			elif fill > 0.0:
				draw_arc(p, 5.0, -PI * 0.5, -PI * 0.5 + TAU * fill, 20, Color(cyan, 0.7), 2.0)
