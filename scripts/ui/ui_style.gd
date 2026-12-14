class_name UiStyle
## One look for every menu (main menu, pause, settings, codex): rounded dark-glass buttons
## that light up gold when hovered or focused (mouse and controller look the same), and a
## frosted backdrop that blurs the game behind a menu instead of just dimming it.

const GOLD := Color(1.0, 0.85, 0.3)
const INK := Color(0.2, 0.05, 0.3)
const CYAN := Color(0.3, 0.95, 1.0)
const DIM_TEXT := Color(1, 1, 1, 0.55)

static var _theme: Theme


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.set_stylebox("normal", "Button", _box(Color(0.1, 0.06, 0.18, 0.82), Color(1, 1, 1, 0.08), 1))
	t.set_stylebox("hover", "Button", _box(Color(0.22, 0.14, 0.34, 0.92), Color(1, 1, 1, 0.25), 1))   # hover: lighter; focus: gold (the one Enter / Cross presses)
	t.set_stylebox("pressed", "Button", _box(Color(0.32, 0.2, 0.08, 0.95), GOLD, 2))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), GOLD, 2))
	t.set_stylebox("hover_pressed", "Button", _box(Color(0.32, 0.2, 0.08, 0.95), GOLD, 2))
	t.set_stylebox("disabled", "Button", _box(Color(0.1, 0.06, 0.18, 0.5), Color(1, 1, 1, 0.04), 1))
	t.set_color("font_color", "Button", Color(1, 1, 1, 0.88))
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", GOLD)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	t.set_font_size("font_size", "Button", 17)
	t.set_font_size("font_size", "Label", 16)
	# Check buttons and sliders keep their own looks, just a gold focus ring.
	t.set_stylebox("focus", "CheckButton", _box(Color(0, 0, 0, 0), GOLD, 2))
	t.set_stylebox("focus", "HSlider", _box(Color(0, 0, 0, 0), Color(GOLD, 0.8), 1))
	t.set_stylebox("slider", "HSlider", _box(Color(1, 1, 1, 0.14), Color(0, 0, 0, 0), 0, 3))
	t.set_stylebox("grabber_area", "HSlider", _box(Color(GOLD, 0.75), Color(0, 0, 0, 0), 0, 3))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(GOLD, Color(0, 0, 0, 0), 0, 3))
	_theme = t
	return t


static func _box(bg: Color, border: Color, bw: int, radius := 8) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 5
	s.content_margin_bottom = 5
	s.anti_aliasing = true
	return s


const BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen: hint_screen_texture, filter_linear_mipmap;
uniform vec4 tint: source_color = vec4(0.08, 0.04, 0.14, 0.62);
uniform float lod = 2.6;
void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, lod).rgb;
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), 0.35);   // a bit washed out: the menu is the star
	COLOR = vec4(mix(c, tint.rgb, tint.a), 1.0);
}
"""
static var _blur: Shader


## Full-screen frosted glass: the game behind, blurred and tinted.
static func backdrop() -> ColorRect:
	if _blur == null:
		_blur = Shader.new()
		_blur.code = BLUR_SHADER
	var r := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = _blur
	r.material = m
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r


## A big gold title with the ink outline.
static func title(text: String, size := 50) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", GOLD)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", maxi(size / 4, 8))
	return l


## A small line of text (hints, quips).
static func line(text: String, size := 14, color := DIM_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static var _compact: Theme

## The same look, smaller: for dense panels (the Lab), where every pixel holds a knob.
static func compact_theme() -> Theme:
	if _compact != null:
		return _compact
	var t := Theme.new()
	var pad := func(s: StyleBoxFlat) -> StyleBoxFlat:
		s.content_margin_left = 8
		s.content_margin_right = 8
		s.content_margin_top = 3
		s.content_margin_bottom = 3
		return s
	for type: String in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, pad.call(_box(Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.08), 1, 5)))
		t.set_stylebox("hover", type, pad.call(_box(Color(1, 1, 1, 0.13), Color(1, 1, 1, 0.22), 1, 5)))
		t.set_stylebox("pressed", type, pad.call(_box(Color(GOLD, 0.22), GOLD, 1, 5)))
		t.set_stylebox("hover_pressed", type, pad.call(_box(Color(GOLD, 0.3), GOLD, 1, 5)))
		t.set_stylebox("focus", type, pad.call(_box(Color(0, 0, 0, 0), Color(GOLD, 0.7), 1, 5)))
		t.set_stylebox("disabled", type, pad.call(_box(Color(1, 1, 1, 0.03), Color(0, 0, 0, 0), 0, 5)))
		t.set_color("font_color", type, Color(1, 1, 1, 0.85))
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, GOLD)
		t.set_color("font_hover_pressed_color", type, GOLD)
		t.set_color("font_focus_color", type, Color.WHITE)
		t.set_font_size("font_size", type, 13)
	var field := pad.call(_box(Color(0, 0, 0, 0.3), Color(1, 1, 1, 0.1), 1, 5)) as StyleBoxFlat
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", pad.call(_box(Color(0, 0, 0, 0.3), Color(GOLD, 0.7), 1, 5)))
	t.set_font_size("font_size", "LineEdit", 13)
	t.set_font_size("font_size", "Label", 13)
	t.set_font_size("font_size", "CheckButton", 13)
	t.set_stylebox("slider", "HSlider", _box(Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 0, 2))
	t.set_stylebox("grabber_area", "HSlider", _box(Color(CYAN, 0.55), Color(0, 0, 0, 0), 0, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(Color(CYAN, 0.8), Color(0, 0, 0, 0), 0, 2))
	t.set_stylebox("focus", "HSlider", _box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0))
	_compact = t
	return t


# ---------------------------------------------------------------- the HUD's one look
# Everything drawn over the game (the HUD, the fight UI) uses these: one font (the theme's),
# three sizes, one outline, and colours that each mean one thing.

const HUD_SMALL := 13    ## labels, hints, names
const HUD_MID := 16      ## numbers you read (health), the death screen's lines
const HUD_BIG := 28      ## the number you check most (ammo), titles
const HUD_OUTLINE := Color(0, 0, 0, 0.85)
const HUD_OUTLINE_PX := 4

const MOVE := Color(0.3, 0.95, 1.0)      ## movement: dash, grapple, perfect dodge
const USE := Color(1.0, 0.68, 0.22)      ## things you use up: the heal flask, explosives
const DANGER := Color(1.0, 0.27, 0.3)    ## danger and damage: low health, low ammo, hits on you
const REWARD := Color(1.0, 0.84, 0.32)   ## rewards: coins, the finisher, your best
const INFO := Color(1, 1, 1, 0.92)       ## plain information
const HUD_DIM := Color(1, 1, 1, 0.5)     ## secondary information
const HEALTH := Color(0.42, 1.0, 0.6)    ## your health while it's fine (it turns DANGER low)
const PANEL := Color(0.04, 0.03, 0.08, 0.42)   ## the light backing behind grouped HUD parts
const HUD_PANEL_W := 270.0   ## the bottom-left panel's width (it starts 16 px from the left)
const HUD_PANEL_RIGHT := 16.0 + HUD_PANEL_W   ## where it ends: bottom-centre things (the boss bar) keep clear of it


## Text over the game, outlined so it reads on bright and dark ground.
static func hud_text(ci: CanvasItem, at: Vector2, s: String, px: int, col: Color, font: Font = null) -> void:
	var f := font if font != null else ThemeDB.fallback_font
	ci.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, HUD_OUTLINE_PX, Color(HUD_OUTLINE, HUD_OUTLINE.a * col.a))
	ci.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


static func hud_text_w(s: String, px: int, font: Font = null) -> float:
	var f := font if font != null else ThemeDB.fallback_font
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


static var _disc: ImageTexture


## A filled dot (every HUD circle): a round picture made once, tinted. draw_circle cost ~20 us a
## call (50 times a rectangle; measured 2026-12-14); this costs about a rectangle, and its edge
## is smooth.
static func dot(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	if _disc == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var h := n * 0.5
		for y in n:
			for x in n:
				img.set_pixel(x, y, Color(1, 1, 1, clampf(h - Vector2(x + 0.5 - h, y + 0.5 - h).length(), 0.0, 1.0)))
		_disc = ImageTexture.create_from_image(img)
	ci.draw_texture_rect(_disc, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, col)


static var _panel_box: StyleBoxFlat


## The light rounded backing behind a group of HUD parts.
static func hud_panel(ci: CanvasItem, r: Rect2, alpha := 1.0) -> void:
	if _panel_box == null:
		_panel_box = StyleBoxFlat.new()
		_panel_box.set_corner_radius_all(6)
		_panel_box.anti_aliasing = true
	_panel_box.bg_color = Color(PANEL, PANEL.a * alpha)
	ci.draw_style_box(_panel_box, r)


## Your health's colour at this fraction (0..1): HEALTH while fine, toward DANGER when low.
static func health_color(frac: float) -> Color:
	return HEALTH if frac > 0.5 else DANGER.lerp(Color(1.0, 0.85, 0.25), clampf((frac - 0.15) / 0.35, 0.0, 1.0))
