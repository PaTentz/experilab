class_name UiStyle
## The colours, text sizes and small drawing helpers everything on screen shares: a colour here means the same thing everywhere. The menus'
## buttons and panels are a theme file (resources/ui/theme.tres; the Lab's is compact_theme.tres), the HUD's is hud_theme.tres.

## The colours, text sizes and outline: one file (HudLook), edit it in the Inspector. The names
## below read it.
static var LOOK: HudLook = preload("res://resources/ui/hud_look.tres")
static var GOLD: Color = LOOK.gold
static var INK: Color = LOOK.ink
static var CYAN: Color = LOOK.cyan
static var DIM_TEXT: Color = LOOK.dim_text


## A small line of text (hints, quips).
static func line(text: String, size := 14, color := DIM_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


# ---------------------------------------------------------------- the HUD's one look
# Everything drawn over the game (the HUD, the fight UI) uses these: one font (the theme's),
# three sizes, one outline, and colours that each mean one thing.

static var HUD_SMALL: int = LOOK.small     ## labels, hints, names
static var HUD_MID: int = LOOK.mid         ## numbers you read (health), the death screen's lines
static var HUD_BIG: int = LOOK.big         ## the number you check most (ammo), titles
static var HUD_OUTLINE: Color:
	get: return LOOK.outline
static var HUD_OUTLINE_PX: int = LOOK.outline_px


## The sizes the pixel letters have (PixelHud), or the usual ones.
static func in_pixels(on: bool) -> void:
	HUD_SMALL = PixelHud.TEXT if on else LOOK.small
	HUD_MID = PixelHud.TEXT if on else LOOK.mid
	HUD_BIG = PixelHud.WORD_SIZE if on else LOOK.big
	HUD_OUTLINE_PX = 2 if on else LOOK.outline_px

static var MOVE: Color:
	get: return LOOK.move       ## movement: dash, perfect dodge
static var USE: Color:
	get: return LOOK.use         ## the small low ammo number
static var DANGER: Color:
	get: return LOOK.danger   ## danger: low health, low ammo
static var REWARD: Color:
	get: return LOOK.reward   ## rewards: a perfect reload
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
	px = PixelHud.text(px)
	ci.draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, HUD_OUTLINE_PX, Color(HUD_OUTLINE, HUD_OUTLINE.a * col.a))
	ci.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


## One line with its middle over `at` (which is on its baseline), in `on`'s own font, with an edge of `edge_px`.
static func centred_text(on: Control, at: Vector2, s: String, px: int, col: Color, edge_px: int, edge: Color) -> void:
	var font := on.get_theme_default_font()
	at.x -= hud_text_w(s, px, font) * 0.5
	px = PixelHud.text(px)
	on.draw_string_outline(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, edge_px, edge)
	on.draw_string(font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


static func hud_text_w(s: String, px: int, font: Font = null) -> float:
	var f := font if font != null else ThemeDB.fallback_font
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, PixelHud.text(px)).x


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
