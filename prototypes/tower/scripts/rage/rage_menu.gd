extends Control

# THE CABINET'S MAIN MENU (owner, 2026-12-18): the home menu's title, storm and buttons (scenes/menu.tscn), for the
# arcade cabinet, where only the rage tower runs. No Play and no Shop: they open the campaign, which is not copied.
# No volume either: that would turn the host's own sound down; the cabinet has its sound setting.
# RageArcade shows it first, after the tower's "Main menu", and on a machine nobody plays.

signal play_pressed
signal leave_pressed

const BOLD := preload("res://prototypes/tower/assets/fonts/PixelOperator8-Bold.ttf")
const PLAIN := preload("res://prototypes/tower/assets/fonts/PixelOperator8.ttf")
const GOLD := Color(1.0, 0.85, 0.3)
const W := 180.0          # the home menu's width
const H := 270.0          # from the title to the last button
const PHONE := Vector2(180.0, 320.0)   # the screen the brick wall was drawn for
const STORM_W := 320.0    # DisasterFX fills this width around the middle (a phone's screen): repeated to fill ours

var _fx := MenuFX.new()
var _column: Control
var _best: Label
var _play: Button
var _dim: ColorRect
var _settings: PanelContainer
var _confirm: PanelContainer

@onready var _wall := %Background.material as ShaderMaterial   # kept: PixelBackdrop moves the node out of reach


func _ready() -> void:
	($MenuStorm as Node2D).call("set_storm", true)
	RenderingServer.canvas_set_item_repeat(($MenuStorm as Node2D).get_canvas_item(), Vector2(STORM_W, 0.0), 3)
	_column = Control.new()
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_column)
	var top := _text("A Totally Safe", 13, GOLD, BOLD, 0.0, 14.0)
	var big := _text("TOWER", 31, GOLD, BOLD, 17.0, 34.0)
	for l: Label in [top, big]:
		l.add_theme_constant_override("outline_size", 5)
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("shadow_offset_x", 3)
		l.add_theme_constant_override("shadow_offset_y", 6)
	_play = _button("", 10, GOLD, Rect2(20.0, 88.0, 140.0, 28.0), func(): play_pressed.emit())
	_best = _text("", 8, Color(1, 1, 1, 0.8), PLAIN, 124.0, 34.0)
	_button("Settings", 8, Color.WHITE, Rect2(45.0, 168.0, 90.0, 18.0), _open.bind(true))
	_button("Leave game", 8, Color.WHITE, Rect2(45.0, 190.0, 90.0, 18.0), func(): leave_pressed.emit())
	_build_panels()
	EdgeFrame.build(self, _dim)
	get_viewport().size_changed.connect(_center)
	_center()
	_refresh()
	_fx.setup(top, big, _play)


func _process(delta: float) -> void:
	_fx.tick(delta)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if _confirm.visible:
			_open(true)
		elif _settings.visible:
			_open(false)
		else:
			leave_pressed.emit()


func _center() -> void:
	_wall.set_shader_parameter("fill", get_viewport_rect().size / PHONE)
	_column.position = ((get_viewport_rect().size - Vector2(W, H)) * 0.5).round() + Vector2(0.0, 20.0)


func _refresh() -> void:
	_play.text = "Continue climb" if RageSave.has_run() else "Rage Tower"
	var r := RageSave.load_records()
	_best.text = "Best height: %d m\nBest time: %s" % [int(r.best_height),
		RageHud.format_time(r.best_time) if float(r.best_time) >= 0.0 else "N/A"]


# --- settings --------------------------------------------------------------------------------

func _open(settings: bool) -> void:
	_dim.visible = settings
	_settings.visible = settings
	_confirm.visible = false


func _delete() -> void:
	RageSave.wipe()
	_refresh()
	_open(false)


func _build_panels() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.5)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.visible = false
	_dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_open(false))
	add_child(_dim)
	_settings = _panel("SETTINGS")
	var aim := _panel_button(_settings, _aim_text(), Callable())
	aim.pressed.connect(func():
		PlayerVisuals.set_aim_style(1 - PlayerVisuals.get_aim_style())
		aim.text = _aim_text())
	_panel_button(_settings, "Delete climb", func():
		_settings.visible = false
		_confirm.visible = true)
	_panel_button(_settings, "Back", _open.bind(false))
	_confirm = _panel("DELETE CLIMB?", "Your climb and your\nbest height and time\nwill be gone.")
	_panel_button(_confirm, "Delete", _delete)
	_panel_button(_confirm, "Cancel", _open.bind(true))


func _aim_text() -> String:
	return "Aim: arrow" if PlayerVisuals.get_aim_style() == PlayerVisuals.AimStyle.ARROW else "Aim: classic"


# --- the home menu's look ----------------------------------------------------------------------

func _label(text: String, font_size: int, color: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 3)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _text(text: String, font_size: int, color: Color, font: Font, y: float, h: float) -> Label:
	var l := _label(text, font_size, color, font)
	_column.add_child(l)
	l.position = Vector2(0.0, y)
	l.size = Vector2(W, h)
	return l


func _styled(text: String, font_size: int, color: Color, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", BOLD)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.9, 0.5))
	b.add_theme_color_override("font_outline_color", Color.BLACK)
	b.add_theme_constant_override("outline_size", 3)
	for state: String in ["normal", "pressed", "hover"]:
		b.add_theme_stylebox_override(state, _box(Color(0.26, 0.26, 0.29) if state == "hover" else Color(0.16, 0.16, 0.18), 4.0))
	if pressed.is_valid():
		b.pressed.connect(pressed)
	return b


func _button(text: String, font_size: int, color: Color, at: Rect2, pressed: Callable) -> Button:
	var b := _styled(text, font_size, color, pressed)
	_column.add_child(b)
	b.position = at.position
	b.size = at.size
	return b


func _box(color: Color, margin: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = Color.BLACK
	s.set_border_width_all(1)
	s.set_content_margin_all(margin)
	return s


func _panel(title: String, text := "") -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(0.11, 0.11, 0.13), 10.0))
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.custom_minimum_size = Vector2(150.0, 0.0)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.grow_vertical = Control.GROW_DIRECTION_BOTH
	p.visible = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	p.add_child(box)
	box.add_child(_label(title, 9, GOLD, BOLD))
	if text != "":
		box.add_child(_label(text, 8, Color.WHITE, PLAIN))
	add_child(p)
	return p


func _panel_button(panel: PanelContainer, text: String, pressed: Callable) -> Button:
	var b := _styled(text, 8, Color.WHITE, pressed)
	panel.get_child(0).add_child(b)
	return b
