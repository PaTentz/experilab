class_name PixelHud
extends RefCounted
## The HUD in the pixel look: drawn small and shown big, so it's made of the same pixels as the world, with letters drawn for it
## (assets/fonts/pixel_*.ttf, tools/painted/letters.js). The crosshair and what's round it stay smooth, straight on the screen, as big as they always
## are. What writes with a size of its own asks here for it (text(), sign_of()): off, it gets back what it gave.

const LINES := 540.0      ## how many pixels high the screen is, about
const UNIT := 1.25        ## the HUD's units in one of them
const LEAST := 556.0      ## how many units high the screen is at least (the game's own: 648): on less, the pause menu has no room
const TEXT := 15          ## the pixel letters' own size (12 pixels, capitals 8 high), in the HUD's units: any other would bend them
const BIG_FROM := 22      ## words this big or bigger are the game's own letters, without soft edges
## The style letter, its word and the big number are finer: signs of their own in the font, from these on, and their sizes.
const RANK := 0xE100
const RANK_SIZE := 75
const WORD := 0xE200
const NUMBER := 0xE300
const WORD_SIZE := 30
const SMOOTH: Array[StringName] = [&"Crosshair", &"ParryRing", &"HitMarker", &"HealthRing", &"Gauges", &"ThreatRing"]
const STRONG := preload("res://assets/fonts/pixel_strong.ttf")   ## every line two pixels thick: over the game
const THIN := preload("res://assets/fonts/pixel_thin.ttf")       ## one: menus, and where there's much to read
const SIGNS := preload("res://assets/fonts/pixel_signs.ttf")     ## the finer signs
const DRAWN := 12         ## the letters are always drawn this big, and only then made bigger: every gap between two of them stays the same

static var on := false
static var bigger := 1.0  ## how much bigger the HUD's units are than the game's own: what's drawn smooth at a spot of the world goes by it

var small: SubViewport                # what the HUD is drawn on
var _front: CanvasLayer               # what shows it
var _over: CanvasLayer                # what the smooth ones are drawn on...
var _rings: Control
var _gauges: Control                  # (they grow by their own size: the hook's speck stays on its spot)
var _cross: Control                   # (it measures the screen for the real spread)
var _main: Node                       # the scene whose HUD it is
var _layers: Array[CanvasLayer] = []  # the HUD, the damage numbers
var _own_units := Vector2i.ZERO
var _own := []                        # [object, property, its own value]
static var _own_font: Font            # what the game writes with without the look
static var _big: Font


## A size in pixels, for what draws its own words: the nearest one that has whole pixels.
static func text(px: int, its := TEXT, usual := 16) -> int:
	return its * maxi(roundi(float(px) / usual), 1) if on else px


## The same words in the finer signs (RANK, WORD, NUMBER).
static func sign_of(words: String, from: int) -> String:
	if not on:
		return words
	var out := ""
	for c in words:
		out += String.chr(from + c.unicode_at(0)) if c.unicode_at(0) < 256 and SIGNS.has_char(from + c.unicode_at(0)) else c
	return out


## Titles: the game's own letters, without soft edges.
static func big() -> Font:
	if _big == null:
		var plain := (_own_font as FontFile).duplicate() as FontFile
		plain.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		plain.hinting = TextServer.HINTING_NORMAL
		plain.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		var heavy := FontVariation.new()
		heavy.base_font = plain
		heavy.variation_embolden = 0.35
		_big = heavy
	return _big


## This scene's HUD in pixels (null: as it always is).
func show_on(main: Node) -> void:
	if main == _main and on == (main != null):
		return
	if on:
		_put_back()
	_main = main
	on = main != null
	if on:
		if small == null:
			_build(main.get_tree().root)
		_change()
	_measure()
	for l: Variant in _layers:
		if is_instance_valid(l):
			_draw_again(l as Node)


## The smooth ones fade with the rest of the HUD.
func each_frame() -> void:
	var whole := _main.get_node_or_null("UI/Hud") as Control if on and is_instance_valid(_main) else null
	if whole == null:
		return
	var end := _main.get_node_or_null("UI/FightUI/FightEnd") as FightEnd
	var there := 1.0 - end.covers() if end != null else 1.0   # (they're drawn over it, so they'd shine through its words)
	for c: Control in [_rings, _gauges, _cross]:
		c.modulate = Color(whole.modulate, whole.modulate.a * there)
	var gauges := _main.get_node_or_null("UI/Hud/Gauges") as CrosshairGauges
	if gauges != null:
		gauges.scale = Vector2.ONE * bigger * gauges.gauge_size


## Words that just came on it: whole pixels.
func fit(c: Control) -> void:
	var l := c as Label
	if not on or l == null or l.get_parent() is KeyHints or not _is_mine(l):   # (the keys put themselves in place)
		return
	if l.label_settings != null:   # (a damage number: its look is made for it alone)
		var look := l.label_settings
		look.font = big() if look.font_size >= BIG_FROM else STRONG as Font
		if look.font_size < BIG_FROM:
			look.font_size = TEXT
		return
	var px := l.get_theme_font_size("font_size")
	if not l.get_parent() is Container:
		_own.append([l, &"offsets", [l.offset_left, l.offset_top, l.offset_right, l.offset_bottom]])   # (put back last)
	_own.append([l, &"font_size", px if l.has_theme_font_size_override("font_size") else -1])
	if px < BIG_FROM:
		l.add_theme_font_size_override("font_size", TEXT)
	elif not l.has_theme_font_override("font"):
		_own.append([l, &"font", null])
		l.add_theme_font_override("font", big())


func _build(root: Window) -> void:
	_own_font = ThemeDB.fallback_font
	for f: FontFile in [STRONG, THIN]:
		f.fallbacks = [SIGNS, _own_font]   # (signs they don't have)
		f.fixed_size = DRAWN
		f.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	small = SubViewport.new()
	small.name = "PixelHud"
	small.transparent_bg = true
	small.disable_3d = true
	small.snap_2d_transforms_to_pixel = true   # (letters sit on whole pixels, or they lose a column)
	small.snap_2d_vertices_to_pixel = true
	small.size_2d_override_stretch = true
	small.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	small.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(small)
	_front = CanvasLayer.new()
	_front.layer = 5
	var picture := TextureRect.new()
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.texture = small.get_texture()
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	picture.material = blend
	_front.add_child(picture)
	root.add_child(_front)
	_over = CanvasLayer.new()
	_over.layer = 6
	_rings = _on_top()
	_cross = _on_top()
	_gauges = _on_top()
	root.add_child(_over)
	root.size_changed.connect(_measure)


func _on_top() -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.add_child(c)
	return c


func _change() -> void:
	_own_units = _main.get_tree().root.content_scale_size
	_layers.clear()
	for l: Node in [_main.get_node_or_null("UI"), Fx.numbers]:
		if l is CanvasLayer:
			_layers.append(l as CanvasLayer)
	_give(ThemeDB, &"fallback_font", STRONG)
	UiStyle.in_pixels(true)
	for l in _layers:
		l.custom_viewport = small
		if not l.tree_exiting.is_connected(_home.bind(l)):
			l.tree_exiting.connect(_home.bind(l))
		for c: Node in l.get_children():
			if c is Control:   # (its pieces take it from there)
				_write_with(c as Control, STRONG)
		for c: Node in l.find_children("*", "Label", true, false):
			fit(c as Label)
	var end := _main.get_node_or_null("UI/FightUI/FightEnd")
	for c: Node in end.find_children("*", "Control", true, false) if end != null else []:   # (much to read, close together)
		if c is Label or c.name == &"PhaseCounts":
			_write_with(c as Control, THIN)
	for w in _smooth_ones():   # (only where it's drawn: the node itself stays where the game knows it)
		var to := _rings
		if w.name == &"Crosshair":
			to = _cross
			_give(w, &"offset_right", w.offset_right)   # (_measure gives it the screen in the game's own units)
			_give(w, &"offset_bottom", w.offset_bottom)
		elif w.name == &"Gauges":
			to = _gauges
		RenderingServer.canvas_item_set_parent(w.get_canvas_item(), to.get_canvas_item())
	_keys()


func _put_back() -> void:
	if is_instance_valid(_main):
		for w in _smooth_ones():
			RenderingServer.canvas_item_set_parent(w.get_canvas_item(), (w.get_parent() as Control).get_canvas_item())
			if w is CrosshairGauges:
				w.scale = Vector2.ONE * (w as CrosshairGauges).gauge_size
	for l: Variant in _layers:
		if is_instance_valid(l):
			_home(l as CanvasLayer)
	on = false
	UiStyle.in_pixels(false)
	_own.reverse()
	for e: Array in _own:
		if not is_instance_valid(e[0]):
			continue
		var l := e[0] as Label
		if l == null or not e[1] in [&"offsets", &"font", &"font_size"]:
			(e[0] as Object).set(e[1], e[2])
		elif e[1] == &"font":
			l.remove_theme_font_override("font")
		elif e[1] == &"offsets":
			_lay_again.call_deferred(l, e[2])   # (once its letters are back to their own size)
		elif e[2] == -1:
			l.remove_theme_font_size_override("font_size")
		else:
			l.add_theme_font_size_override("font_size", e[2])
	_own.clear()
	_keys()


static func _lay_again(l: Variant, offsets: Array) -> void:   # (Variant: it can be gone by then)
	if is_instance_valid(l):
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			(l as Label).set_offset(side, offsets[side])


# Back on the screen. (Also as it leaves, a fight started over: a layer has to leave from where it came in, or the engine says an error.)
func _home(l: CanvasLayer) -> void:
	l.custom_viewport = small.get_parent()


func _keys() -> void:
	var keys := _main.get_node_or_null("UI/Hud/KeyHints") as KeyHints if is_instance_valid(_main) else null
	if keys != null:
		keys.place()


func _write_with(c: Control, font: Font) -> void:
	var t: Theme = c.theme.duplicate() if c.theme != null else Theme.new()
	t.default_font = font
	_give(c, &"theme", t)


func _give(o: Object, p: StringName, v: Variant) -> void:
	_own.append([o, p, o.get(p)])
	o.set(p, v)


func _smooth_ones() -> Array[Control]:
	var out: Array[Control] = []
	for p in SMOOTH:
		var w := _main.get_node_or_null("UI/Hud/" + p) as Control
		if w != null:
			out.append(w)
	return out


func _is_mine(n: Node) -> bool:
	for l: Variant in _layers:   # (a layer can be gone: another place)
		if is_instance_valid(l) and (l as Node).is_ancestor_of(n):
			return true
	return false


# One pixel of the HUD is a whole number of the screen's own: 2 at 1080p, 3 at 1440p, 4 at 4K.
func _measure() -> void:
	if small == null:
		return
	_front.visible = on
	small.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	var root := small.get_parent() as Window
	if not on:
		bigger = 1.0
		_units(root, _own_units)
		return
	var window := Vector2(root.size)
	var dots := maxf(roundf(window.y / LINES), 1.0)
	if dots > 1.0 and window.y / dots * UNIT < LEAST:
		dots -= 1.0
	small.size = Vector2i((window / dots).ceil())
	small.size_2d_override = Vector2i(Vector2(small.size) * UNIT)
	small.oversampling_override = 1.0 / UNIT
	_units(root, small.size_2d_override)
	# the crosshair and its rings: exactly as big as they always are
	var units := Vector2(small.size_2d_override)
	var own := window / minf(window.x / _own_units.x, window.y / _own_units.y)
	bigger = units.y / own.y
	_rings.scale = Vector2.ONE * bigger
	_rings.position = units * 0.5 * (1.0 - bigger)
	_cross.scale = Vector2.ONE * bigger
	var cross := _main.get_node_or_null("UI/Hud/Crosshair") as Control
	if cross != null:
		cross.offset_right = own.x - units.x
		cross.offset_bottom = own.y - units.y


static func _units(root: Window, to: Vector2i) -> void:
	if root.content_scale_size != to:   # (it says size_changed itself)
		root.content_scale_size = to


func _draw_again(n: Node) -> void:
	if n is CanvasItem:
		(n as CanvasItem).queue_redraw()
	for c: Node in n.get_children():
		_draw_again(c)
