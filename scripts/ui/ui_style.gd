class_name UiStyle
## One look for every menu (main menu, pause, settings, codex): rounded dark-glass buttons
## that light up gold when hovered or focused (mouse and controller look the same), and a
## frosted backdrop that blurs the game behind a menu instead of just dimming it.

## The colours, text sizes and outline: one file (HudLook), edit it in the Inspector. The names
## below read it.
static var LOOK: HudLook = preload("res://resources/ui/hud_look.tres")
static var GOLD: Color = LOOK.gold
static var INK: Color = LOOK.ink
static var CYAN: Color = LOOK.cyan
static var DIM_TEXT: Color = LOOK.dim_text

## The looks themselves are files: edit them in the Inspector.
const THEME := preload("res://resources/ui/theme.tres")   ## menus: buttons, labels, check buttons, sliders
const COMPACT_THEME := preload("res://resources/ui/compact_theme.tres")   ## the same look, smaller (the Lab)
const BLUR := preload("res://assets/shaders/backdrop_blur.gdshader")   ## the frosted backdrop's shader


## The menus' look (resources/ui/theme.tres).
static func theme() -> Theme:
	return THEME


## Full-screen frosted glass: the game behind, blurred and tinted.
static func backdrop() -> ColorRect:
	var r := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = BLUR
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


## The same look, smaller: for dense panels (the Lab), where every pixel holds a knob.
static func compact_theme() -> Theme:
	return COMPACT_THEME


# ---------------------------------------------------------------- the HUD's one look
# Everything drawn over the game (the HUD, the fight UI) uses these: one font (the theme's),
# three sizes, one outline, and colours that each mean one thing.

static var HUD_SMALL: int = LOOK.small     ## labels, hints, names
static var HUD_MID: int = LOOK.mid         ## numbers you read (health), the death screen's lines
static var HUD_BIG: int = LOOK.big         ## the number you check most (ammo), titles
static var HUD_OUTLINE: Color:
	get: return LOOK.outline
static var HUD_OUTLINE_PX: int = LOOK.outline_px

static var MOVE: Color:
	get: return LOOK.move       ## movement: dash, grapple, perfect dodge
static var USE: Color:
	get: return LOOK.use         ## things you use up: the heal flask, explosives
static var DANGER: Color:
	get: return LOOK.danger   ## danger and damage: low health, low ammo, hits on you
static var REWARD: Color:
	get: return LOOK.reward   ## rewards: coins, the finisher, your best
static var INFO: Color:
	get: return LOOK.info       ## plain information
static var HUD_DIM: Color:
	get: return LOOK.dim     ## secondary information
static var HEALTH: Color:
	get: return LOOK.health   ## your health while it's fine (it turns DANGER low)
static var PANEL: Color:
	get: return LOOK.panel     ## the light backing behind grouped HUD parts


## Text over the game, outlined so it reads on bright and dark ground.
static func hud_text(ci: CanvasItem, at: Vector2, s: String, px: int, col: Color, font: Font = null) -> void:
	var f := font if font != null else ThemeDB.fallback_font
	ci.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, HUD_OUTLINE_PX, Color(HUD_OUTLINE, HUD_OUTLINE.a * col.a))
	ci.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## One line with its middle over `at` (which is on its baseline), in `on`'s own font, with an edge of `edge_px`.
static func centred_text(on: Control, at: Vector2, s: String, px: int, col: Color, edge_px: int, edge: Color) -> void:
	var font := on.get_theme_default_font()
	at.x -= hud_text_w(s, px, font) * 0.5
	on.draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, edge_px, edge)
	on.draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


static func hud_text_w(s: String, px: int, font: Font = null) -> float:
	var f := font if font != null else ThemeDB.fallback_font
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x


static var _disc: ImageTexture


## A filled dot (every HUD circle): a round picture made once, tinted. draw_circle cost ~20 us a
## call (50 times a rectangle; measured 2026-12-14); this costs about a rectangle, and its edge
## is smooth.
static func dot(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	oval(ci, at, Vector2(r, r), col)


## The same, stretched: half its width and half its height.
static func oval(ci: CanvasItem, at: Vector2, radii: Vector2, col: Color) -> void:
	if _disc == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var h := n * 0.5
		for y in n:
			for x in n:
				img.set_pixel(x, y, Color(1, 1, 1, clampf(h - Vector2(x + 0.5 - h, y + 0.5 - h).length(), 0.0, 1.0)))
		_disc = ImageTexture.create_from_image(img)
	ci.draw_texture_rect(_disc, Rect2(at - radii, radii * 2.0), false, col)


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
	return HEALTH if frac > 0.5 else DANGER.lerp(LOOK.health_hurt, clampf((frac - 0.15) / 0.35, 0.0, 1.0))


## Is a world point in your view (inside the screen, `margin` px in)? What isn't, the ring round the crosshair shows (ThreatRing).
static func in_view(cam: Camera3D, world: Vector3, screen: Vector2, margin := 0.0) -> bool:
	var fwd := -cam.global_basis.z
	if (world - cam.global_position).dot(fwd) < 0.01:   # (behind the lens, or level with it: it can't be projected)
		return false
	return Rect2(Vector2.ZERO, screen).grow(-margin).has_point(cam.unproject_position(world))
