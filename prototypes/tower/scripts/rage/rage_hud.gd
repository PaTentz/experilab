class_name RageHud
extends CanvasLayer

# The rage tower's whole UI, built in code: the stats, the tower progress bar, the section banner,
# the "-23 m" fall stamp, and the pause / restart / victory panels. Runs while the tree is paused
# (it IS the pause menu). Every label ignores the mouse, so a drag can start anywhere on screen —
# only the buttons take clicks.
#
# TWO LAYOUTS, picked from the visible screen shape every time it changes (_apply_layout):
#   * PORTRAIT (phones, 180x320): a compact two-line bar on top and a thin progress bar on the
#     right edge.
#   * WIDE (a 16:9 stream window): the tower sits in the middle with two side panels: time and
#     falls on the left; height, best and a tall progress bar on the right. Viewers read the
#     state of the climb at a glance — "how far up is he, how far did he fall" — which is the
#     whole show in this genre.

signal pause_requested
signal resume_pressed
signal restart_confirmed
signal menu_pressed
signal climb_again_pressed

const FONT := preload("res://prototypes/tower/assets/fonts/PixelOperator8-Bold.ttf")
const STONE := preload("res://prototypes/tower/scripts/rage/rage_stone.gd")   # the castle stone of the side panels
const GOLD := Color(1.0, 0.85, 0.3)
const RED := Color(1.0, 0.32, 0.28)
const DIM_TEXT := Color(0.85, 0.85, 0.9)
const WIDE_MIN_W := 300.0           # visible width from which the side panels are used
# Words over the tower are WRITING ON THE BACK WALL (owner, 2026-12-19): behind the steps and the knight, in front
# of the bricks (layer -10) and the chasm shade (RageBuilder.CHASM_LAYER). Only the menus cover the play.
const WRITING_LAYER := -1
const SHAFT_VIEW_W := 304.0         # shaft + both walls, the column the panels must not cover

var wide := false
var hosted := false   # on another game's arcade cabinet (RageArcade): Esc goes back to the main menu at once

var _pause_btn: Button
var _time_label: Label
var _height_label: Label
var _falls_label: Label
var _best_label: Label
var _section_label: Label           # wide only
var _biggest_label: Label           # wide only
var _left_panel: ColorRect
var _right_panel: ColorRect
var _sign: Panel                    # wide only: the dark plate under the left stats, so no lit window is behind them
var _progress: TowerProgress
var _writing: CanvasLayer           # holds every word shown over the tower
var _banner: Label
var _rule: Label   # narrow only: the section's rule, a smaller white line under the banner
var _help: Label                    # wide only: what must be readable (the hint, then the rule of this floor) on the
var _help_sign: Panel               # stone beside the tower, where no step can hide it
var _rule_now := ""
var _wind_meter: Control = null   # The Wind Shaft (set_wind)
var _lab_tag: Label = null    # THE PLAYABLE LAB (set_lab): what is being tested — never on a real climb
var _lab_keys: Label = null
var _hint: Label                    # the controls hint on a fresh climb
var _hint_on := false
var _stamp: Label
var _banner_t := 0.0
var _stamp_t := 0.0
var _stamp_y := 0.0

var _dim: ColorRect
var _pause_panel: PanelContainer
var _pause_stats: Label
var _confirm_panel: PanelContainer
var _victory_panel: PanelContainer
var _victory_stats: Label


func _ready() -> void:
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS
	_left_panel = _side_panel(true)
	_right_panel = _side_panel(false)
	_sign = _stats_sign()
	_help_sign = _stats_sign()
	_help = _label(8, Color.WHITE)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD
	add_child(_help)
	_pause_btn = _button("II", 8)
	_pause_btn.pressed.connect(func(): pause_requested.emit())
	add_child(_pause_btn)
	_time_label = _label(8, Color.WHITE)
	_height_label = _label(8, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_falls_label = _label(6, DIM_TEXT)
	_best_label = _label(6, DIM_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_section_label = _label(8, GOLD)
	_biggest_label = _label(6, DIM_TEXT)
	for l in [_time_label, _height_label, _falls_label, _best_label, _section_label, _biggest_label]:
		add_child(l)
	_progress = TowerProgress.new()
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_progress)
	_writing = CanvasLayer.new()
	_writing.name = "Writing"
	_writing.layer = WRITING_LAYER
	add_child(_writing)
	_banner = _label(9, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD
	_banner.modulate.a = 0.0
	_writing.add_child(_banner)
	_rule = _label(7, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_rule.autowrap_mode = TextServer.AUTOWRAP_WORD
	_rule.modulate.a = 0.0
	_writing.add_child(_rule)
	_hint = _label(7, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	_hint.visible = false
	_writing.add_child(_hint)
	_stamp = _label(14, RED, HORIZONTAL_ALIGNMENT_CENTER)
	_stamp.modulate.a = 0.0
	_writing.add_child(_stamp)
	_build_panels()
	get_viewport().size_changed.connect(_apply_layout)
	_apply_layout()


func _process(delta: float) -> void:
	if _banner_t > 0.0:
		_banner_t -= delta
		_banner.modulate.a = clampf(_banner_t / 0.8, 0.0, 1.0)
		_rule.modulate.a = _banner.modulate.a
	if _stamp_t > 0.0:
		_stamp_t -= delta
		_stamp.modulate.a = clampf(_stamp_t / 0.6, 0.0, 1.0)
		_stamp.position.y = _stamp_y - (1.6 - _stamp_t) * 6.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if _victory_panel.visible and not hosted:
			return
		if _confirm_panel.visible:
			_show_only(_pause_panel)
		elif _pause_panel.visible:
			resume_pressed.emit()
		elif hosted:
			menu_pressed.emit()
		else:
			pause_requested.emit()
		get_viewport().set_input_as_handled()


# --- layout --------------------------------------------------------------------------------

func _apply_layout() -> void:
	var view := get_viewport().get_visible_rect().size
	wide = view.x >= WIDE_MIN_W
	var w := view.x
	var h := view.y
	_left_panel.visible = wide
	_right_panel.visible = wide
	_sign.visible = wide
	_section_label.visible = wide
	_biggest_label.visible = wide
	if wide:
		var pw := floorf((w - SHAFT_VIEW_W) * 0.5)
		_left_panel.position = Vector2.ZERO
		_left_panel.size = Vector2(pw, h)
		_right_panel.position = Vector2(w - pw, 0.0)
		_right_panel.size = Vector2(pw, h)
		var lx := 10.0
		var rx := w - pw + 10.0
		var inner := pw - 20.0
		var windy := _wind_meter != null and _wind_meter.visible
		_sign.position = Vector2(4.0, 31.0)
		_sign.size = Vector2(pw - 8.0, 136.0 if windy else 98.0)
		_place(_pause_btn, Vector2(lx, 8.0), Vector2(18, 18), 10)
		_place(_section_label, Vector2(lx, 36.0), Vector2(inner, 24.0), 8)
		_section_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		_place(_time_label, Vector2(lx, 70.0), Vector2(inner, 20.0), 16)
		_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_place(_falls_label, Vector2(lx, 96.0), Vector2(inner, 14.0), 10)
		_place(_biggest_label, Vector2(lx, 112.0), Vector2(inner, 14.0), 8)
		_place(_height_label, Vector2(rx, 8.0), Vector2(inner, 20.0), 16)
		_height_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_place(_best_label, Vector2(rx, 30.0), Vector2(inner, 14.0), 8)
		_best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_progress.position = Vector2(rx + 4.0, 52.0)
		_progress.size = Vector2(minf(28.0, inner), h - 64.0)
		_progress.show_labels = true
	else:
		_place(_pause_btn, Vector2(2, 2), Vector2(14, 14), 8)
		_place(_time_label, Vector2(19, 3), Vector2(70, 10), 8)
		_place(_falls_label, Vector2(19, 13), Vector2(70, 10), 6)
		_place(_height_label, Vector2(w - 82, 3), Vector2(76, 10), 8)
		_height_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_place(_best_label, Vector2(w - 82, 13), Vector2(76, 10), 6)
		_best_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_progress.position = Vector2(w - 4.0, 28.0)
		_progress.size = Vector2(3.0, h - 40.0)
		_progress.show_labels = false
	if _lab_tag != null:
		var lab_w := minf(w - 8.0, 420.0)
		_place(_lab_tag, Vector2((w - lab_w) * 0.5, 2.0), Vector2(lab_w, 12.0), 7 if wide else 5)
		_place(_lab_keys, Vector2((w - lab_w) * 0.5, h - (26.0 if wide else 18.0)), Vector2(lab_w, 24.0), 7 if wide else 5)
	if _wind_meter != null:
		if wide:
			_wind_meter.position = Vector2(10.0, 146.0)
			_wind_meter.size = Vector2(minf(90.0, floorf((w - SHAFT_VIEW_W) * 0.5) - 20.0), 16.0)
		else:
			_wind_meter.position = Vector2(w * 0.5 - 30.0, 12.0)
			_wind_meter.size = Vector2(60.0, 10.0)
	_progress.queue_redraw()
	var center_w := minf(w, 180.0)
	_place(_banner, Vector2((w - center_w) * 0.5, 44.0), Vector2(center_w, 26.0), 9 if not wide else 10)
	_place(_rule, Vector2((w - center_w) * 0.5, 72.0), Vector2(center_w, 20.0), 6 if not wide else 7)
	var hint_w := minf(w - 16.0, 200.0)
	_place(_hint, Vector2((w - hint_w) * 0.5, h * 0.62), Vector2(hint_w, 30.0), 7 if not wide else 9)
	_rule.visible = not wide
	_fit_help()
	_stamp_y = h * 0.5 - 70.0
	_place(_stamp, Vector2((w - 160.0) * 0.5, _stamp_y), Vector2(160.0, 20.0), 14)


# The plate under the stats: the controls hint on a fresh climb, then the rule of the floor you are on.
func _fit_help() -> void:
	var text := _hint.text if _hint_on else _rule_now
	_help.visible = wide and text != ""
	_help_sign.visible = _help.visible
	_hint.visible = _hint_on and not wide
	if not _help.visible:
		return
	_help.text = text
	var y := _sign.position.y + _sign.size.y + 6.0
	_place(_help, Vector2(10.0, y + 6.0), Vector2(_sign.size.x - 12.0, 0.0), 8)
	_help_sign.position = Vector2(4.0, y)
	_help_sign.size = Vector2(_sign.size.x, _help.get_combined_minimum_size().y + 11.0)


func _place(c: Control, pos: Vector2, size: Vector2, font_size: int) -> void:
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.position = pos
	c.size = size
	c.add_theme_font_size_override("font_size", font_size)


func _side_panel(tower_on_right: bool) -> ColorRect:
	var r := STONE.new()
	r.setup(tower_on_right)
	add_child(r)
	return r


func _stats_sign() -> Panel:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.035, 0.055)
	sb.border_color = Color(0.24, 0.17, 0.18)
	sb.set_border_width_all(1)
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	return p


# --- stats ---------------------------------------------------------------------------------

func set_stats(time_s: float, height_m: int, falls: int, best_m: int, biggest_m: int, section_text: String) -> void:
	_set_text(_time_label, format_time(time_s))
	_set_text(_height_label, "%d m" % height_m)
	_set_text(_falls_label, "Falls %d" % falls)
	_set_text(_best_label, "Best %d m" % best_m)
	if wide:
		_set_text(_biggest_label, "Biggest fall %d m" % biggest_m)
		_set_text(_section_label, section_text)


# THE PLAYABLE LAB: an orange tag naming the test (sections, layout, overrides) and the dev keys.
func set_lab(text: String, keys: String) -> void:
	if _lab_tag == null:
		_lab_tag = _label(7, Color(1.0, 0.6, 0.2), HORIZONTAL_ALIGNMENT_CENTER)
		_lab_tag.autowrap_mode = TextServer.AUTOWRAP_WORD
		_writing.add_child(_lab_tag)
		_lab_keys = _label(7, Color(1.0, 1.0, 1.0, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
		_lab_keys.autowrap_mode = TextServer.AUTOWRAP_WORD
		_writing.add_child(_lab_keys)
	_lab_tag.text = text
	_lab_keys.text = keys
	_apply_layout()


func toggle_lab_keys() -> void:
	if _lab_keys != null:
		_lab_keys.visible = not _lab_keys.visible


# THE WIND SHAFT's meter (researched: aiming games show wind as a quantized direction + strength meter):
# five cells, strong-left .. strong-right; the lit ones show the wind now. Hidden outside windy sections.
func set_wind(level: int, show: bool) -> void:
	if _wind_meter == null:
		_wind_meter = WindMeter.new()
		_wind_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_wind_meter)
		_apply_layout()
	if _wind_meter.visible != show:
		_wind_meter.visible = show
		_apply_layout()   # the sign grows to hold it
	_wind_meter.set_level(level)


class WindMeter extends Control:
	var level := 0
	func set_level(v: int) -> void:
		if v != level:
			level = v
			queue_redraw()
	func _draw() -> void:
		var cw := size.x / 5.0
		draw_string(ThemeDB.fallback_font, Vector2(0.0, -2.0), "WIND", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.75, 0.85, 0.95))
		for k in 5:
			var v := k - 2
			var lit: bool = (v != 0 and signi(v) == signi(level) and absi(v) <= absi(level)) or (v == 0 and level == 0)
			var r := Rect2(k * cw + 1.0, 2.0, cw - 2.0, size.y - 4.0)
			draw_rect(r, Color(0.55, 0.85, 1.0) if lit else Color(1.0, 1.0, 1.0, 0.12))
			if v != 0:   # an arrow in each side cell: which way that wind blows
				var c := r.get_center()
				var d := float(signi(v)) * 3.0
				draw_colored_polygon(PackedVector2Array([c + Vector2(d, 0.0), c + Vector2(-d, -3.0), c + Vector2(-d, 3.0)]),
					Color(0.05, 0.08, 0.15) if lit else Color(1.0, 1.0, 1.0, 0.25))


func set_progress(height_m: float, best_m: float, top_m: float, section_rows: Array[int]) -> void:
	_progress.set_state(height_m, best_m, top_m, section_rows)


func _set_text(l: Label, t: String) -> void:
	if l.text != t:
		l.text = t


func show_hint(text: String) -> void:
	_hint.text = text
	_hint_on = true
	_fit_help()


func hide_hint() -> void:
	_hint_on = false
	_fit_help()


func set_rule(text: String) -> void:
	if text != _rule_now:
		_rule_now = text
		_fit_help()


func show_banner(text: String, rule := "") -> void:
	_banner.text = text
	_rule.text = rule
	_banner_t = 5.0   # long enough to read the section's rule line too
	_banner.modulate.a = 1.0
	_rule.modulate.a = 1.0


func stamp_fall(meters: int) -> void:
	_stamp.text = "-%d m" % meters
	_stamp.position.y = _stamp_y
	_stamp_t = 1.6
	_stamp.modulate.a = 1.0


@warning_ignore("integer_division")
static func format_time(seconds: float) -> String:
	var s := int(seconds)
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
	return "%02d:%02d" % [s / 60, s % 60]


# --- panels --------------------------------------------------------------------------------

func show_pause(stats_text: String) -> void:
	_pause_stats.text = stats_text
	_show_only(_pause_panel)


func show_victory(stats_text: String) -> void:
	_victory_stats.text = stats_text
	_show_only(_victory_panel)


func hide_panels() -> void:
	_show_only(null)


func any_panel_open() -> bool:
	return _dim.visible


func _show_only(panel: PanelContainer) -> void:
	for p in [_pause_panel, _confirm_panel, _victory_panel]:
		p.visible = p == panel
	_dim.visible = panel != null


func _build_panels() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.6)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.visible = false
	add_child(_dim)

	var pause := _panel("PAUSED")
	# (size 8 = the font's own pixels: smaller letters fall apart on the tube)
	_pause_stats = _label(8, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	pause.get_child(0).add_child(_pause_stats)
	_add_button(pause, "Resume", func(): resume_pressed.emit())
	_add_button(pause, "Restart climb", func(): _show_only(_confirm_panel))
	_add_button(pause, "Main menu", func(): menu_pressed.emit())
	# Aim visual switch (saved; the old band+wedge or the launch arrow)
	var aim := _button(_aim_text(), 8)
	aim.custom_minimum_size = Vector2(0, 16)
	aim.pressed.connect(func():
		PlayerVisuals.set_aim_style(1 - PlayerVisuals.get_aim_style())
		aim.text = _aim_text())
	pause.get_child(0).add_child(aim)
	_pause_panel = pause

	var confirm := _panel("RESTART?")
	var warn := _label(8, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	warn.text = "Back to the very bottom.\nYour time and falls reset."
	confirm.get_child(0).add_child(warn)
	_add_button(confirm, "Yes, restart", func(): restart_confirmed.emit())
	_add_button(confirm, "No", func(): _show_only(_pause_panel))
	_confirm_panel = confirm

	var victory := _panel("YOU MADE IT")
	_victory_stats = _label(8, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	victory.get_child(0).add_child(_victory_stats)
	_add_button(victory, "Climb again", func(): climb_again_pressed.emit())
	_add_button(victory, "Main menu", func(): menu_pressed.emit())
	_victory_panel = victory
	_show_only(null)


func _aim_text() -> String:
	return "Aim: arrow" if PlayerVisuals.get_aim_style() == PlayerVisuals.AimStyle.ARROW else "Aim: classic"


func _panel(title: String) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.06, 0.12, 0.95)
	style.border_color = GOLD
	style.set_border_width_all(1)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(140, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	var head := _label(10, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	head.text = title
	box.add_child(head)
	add_child(panel)
	return panel


func _add_button(panel: PanelContainer, text: String, action: Callable) -> void:
	var b := _button(text, 8)
	b.custom_minimum_size = Vector2(0, 16)
	b.pressed.connect(action)
	panel.get_child(0).add_child(b)


func _label(size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", FONT)
	b.add_theme_font_size_override("font_size", size)
	for state in ["normal", "hover", "pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.2, 0.16, 0.28) if state == "normal" else Color(0.34, 0.26, 0.44)
		s.border_color = Color(0.6, 0.5, 0.75)
		s.set_border_width_all(1)
		s.set_content_margin_all(2)
		b.add_theme_stylebox_override(state, s)
	return b


# The tower as one vertical bar: section ticks, your best (a gold line) and you (a white block).
# Redrawn only when a value actually changes — a few rects, no per-frame cost otherwise.
class TowerProgress:
	extends Control

	var show_labels := false
	var _height := 0.0
	var _best := 0.0
	var _top := 1.0
	var _ticks: Array[int] = []

	func set_state(height_m: float, best_m: float, top_m: float, section_rows: Array[int]) -> void:
		var h := roundf(height_m)
		if h == _height and best_m == _best and top_m == _top and section_rows.size() == _ticks.size():
			return
		_height = h
		_best = best_m
		_top = maxf(top_m, 1.0)
		_ticks = section_rows
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var bar_w := minf(w, 6.0) if show_labels else w
		draw_rect(Rect2(0, 0, bar_w, h), Color(0, 0, 0, 0.55))
		for r in _ticks:
			if r > 0:
				var ty := h - h * clampf(float(r) / _top, 0.0, 1.0)
				draw_rect(Rect2(0, ty, bar_w + (4.0 if show_labels else 0.0), 1), Color(1, 1, 1, 0.35))
		var by := h - h * clampf(_best / _top, 0.0, 1.0)
		draw_rect(Rect2(-1, by, bar_w + 2, 1), RageHud.GOLD)
		var cy := h - h * clampf(_height / _top, 0.0, 1.0)
		draw_rect(Rect2(0, cy, bar_w, h - cy), Color(1, 0.85, 0.3, 0.35))
		draw_rect(Rect2(-1, cy - 1, bar_w + 2, 3), Color.WHITE)
		if show_labels:
			for i in _ticks.size():
				var r: int = _ticks[i]
				var ty := h - h * clampf(float(r) / _top, 0.0, 1.0)
				draw_string(RageHud.FONT, Vector2(bar_w + 6.0, ty - 1.0), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(1, 1, 1, 0.6))
