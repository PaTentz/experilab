class_name PixelMenus
extends RefCounted
## The menus, and the small numbers in the corner, in the pixel look: its letters, square corners. They stay where they are and full size: the
## letters' own size is a whole number of the screen's pixels already (PixelHud sets the units). The Lab and the console stay as they are.

const LEAVE: Array[String] = ["Lab", "UI", "DamageNumbers", "LimboConsole", "@DebugDrawManager"]
const FROM_LAYER := 4         ## a menu is drawn on this layer or over it
const NEEDS := 668.0          ## how high the tallest page is (the settings), in the HUD's units: on a screen with less, its list gives way
const FIRST_NEEDS := 645.0    ## how high the pause menu's first page is, with as much over it as the line under it needs: on a screen with less, its buttons give way, this many together:
const ITS_BUTTONS := 8.0
const LINE_GAP := 6           ## the letters are lower than the plain ones: the lines of a long text would touch
const FONTS: Array[StringName] = [&"font", &"normal_font", &"bold_font", &"italics_font", &"bold_italics_font", &"mono_font"]
const BOXES: Array[StringName] = [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed", &"panel", &"background", &"fill", &"slider",
	&"grabber_area", &"grabber_area_highlight", &"scroll", &"grabber", &"grabber_highlight", &"grabber_pressed", &"selected", &"selected_focus", &"cursor",
	&"cursor_unfocused"]
const ICONS: Array[StringName] = [&"grabber", &"grabber_highlight", &"grabber_disabled", &"checked", &"unchecked", &"arrow", &"up", &"down"]

var _on := false
var _own := {}       # what has the look (its id) -> [weakref, [what puts it back]]
var _give: Array[Array] = []   # what gives way on a low screen: [weakref, how high it is by itself, how high its page is, how many share it, how low it can get]
var _square := {}    # a menu's box or icon -> the same with square corners


func show_all(tree: SceneTree, want: bool) -> void:
	if want == _on:
		return
	_on = want
	if not want:
		for id: int in _own:
			var c := (_own[id][0] as WeakRef).get_ref() as Control
			if c != null:
				var back: Array = _own[id][1]
				back.reverse()
				for what: Callable in back:
					what.call(c)
				c.queue_redraw()
		_own.clear()
		_give.clear()
		return
	for l: Node in tree.root.find_children("*", "CanvasLayer", true, false):
		if _is_menu(l as CanvasLayer):
			for c: Node in l.find_children("*", "Control", true, false):
				fit(c as Control)
	fit(Lab.panel.corner_stats)


## The screen has this many units from top to bottom now: every page fits on it.
func make_room(high: float) -> void:
	for one in _give:
		var c := (one[0] as WeakRef).get_ref() as Control
		if c != null:
			c.custom_minimum_size.y = maxf(one[1] - ceilf(maxf(one[2] - high, 0.0) / one[3]), one[4])


## A piece of a menu, now or just come.
func fit(c: Control) -> void:
	if not _on or _own.has(c.get_instance_id()):
		return
	var l := _layer_of(c)
	if l == null or not (_is_menu(l) or c == Lab.panel.corner_stats):
		return
	if _own.size() > 3000:   # (pages long gone)
		for id: int in _own.keys():
			if (_own[id][0] as WeakRef).get_ref() == null:
				_own.erase(id)
	var back: Array[Callable] = []
	_own[c.get_instance_id()] = [weakref(c), back]
	var filter := c.texture_filter
	c.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	back.append(func(o: Control) -> void: o.texture_filter = filter)
	var tall := c.has_theme_font_size(&"font_size") and c.get_theme_font_size(&"font_size") >= PixelHud.BIG_FROM
	for f in FONTS:
		_write(c, f, tall, back)
	for b in BOXES:
		_box(c, b, back)
	for i in ICONS:
		if c.has_theme_icon(i) and not c.has_theme_icon_override(i):
			c.add_theme_icon_override(i, _knob(c.get_theme_icon(i), i))
			back.append(func(o: Control) -> void: o.remove_theme_icon_override(i))
	_room(c, back)
	if c.get_script() != null and c.theme == null:   # (it may write by itself)
		c.theme = Theme.new()
		c.theme.default_font = PixelHud.THIN
		back.append(func(o: Control) -> void: o.theme = null)
	c.queue_redraw()


static func _write(c: Control, f: StringName, tall: bool, back: Array[Callable]) -> void:
	if c.has_theme_font(f):
		var had: Font = c.get_theme_font(f) if c.has_theme_font_override(f) else null
		c.add_theme_font_override(f, PixelHud.big() if tall else PixelHud.THIN as Font)
		back.append(func(o: Control) -> void:
			if had != null:
				o.add_theme_font_override(f, had)
			else:
				o.remove_theme_font_override(f))
	var size := StringName(f + "_size")
	if c.has_theme_font_size(size):
		var was := c.get_theme_font_size(size) if c.has_theme_font_size_override(size) else -1
		c.add_theme_font_size_override(size, c.get_theme_font_size(size) if tall else PixelHud.TEXT)
		back.append(func(o: Control) -> void:
			if was > 0:
				o.add_theme_font_size_override(size, was)
			else:
				o.remove_theme_font_size_override(size))


func _box(c: Control, b: StringName, back: Array[Callable]) -> void:
	var box := c.get_theme_stylebox(b) as StyleBoxFlat if c.has_theme_stylebox(b) else null
	if box == null:
		return
	var mine := c.has_theme_stylebox_override(b)
	c.add_theme_stylebox_override(b, _with_corners(box))
	back.append(func(o: Control) -> void:
		if mine:
			o.add_theme_stylebox_override(b, box)
		else:
			o.remove_theme_stylebox_override(b))


# The list that opens under a choice is a window of its own: no part of the page.
static func _choices(c: OptionButton, back: Array[Callable]) -> void:
	var list := c.get_popup()
	var filter := list.canvas_item_default_texture_filter
	list.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	list.add_theme_font_override(&"font", PixelHud.THIN)
	list.add_theme_font_size_override(&"font_size", PixelHud.TEXT)
	back.append(func(o: Control) -> void:
		var its := (o as OptionButton).get_popup()
		its.canvas_item_default_texture_filter = filter
		its.remove_theme_font_override(&"font")
		its.remove_theme_font_size_override(&"font_size"))


# The words are wider and lower: room for them.
func _room(c: Control, back: Array[Callable]) -> void:
	if c is OptionButton:
		_choices(c as OptionButton, back)
	var list := c is ScrollContainer and c.custom_minimum_size.y > 0.0
	if list or (c is Button and c.get_parent() is VBoxContainer and c.custom_minimum_size.y >= 40.0):
		var high := c.custom_minimum_size.y
		_give.append([weakref(c), high, NEEDS if list else FIRST_NEEDS, 1.0 if list else ITS_BUTTONS, 120.0 if list else 32.0])
		make_room(float(c.get_tree().root.content_scale_size.y))
		back.append(func(o: Control) -> void: o.custom_minimum_size.y = high)
	if c is RichTextLabel:
		var gap := c.get_theme_constant(&"line_separation")
		var mine := c.has_theme_constant_override(&"line_separation")
		c.add_theme_constant_override(&"line_separation", gap + LINE_GAP)
		back.append(func(o: Control) -> void:
			if mine:
				o.add_theme_constant_override(&"line_separation", gap)
			else:
				o.remove_theme_constant_override(&"line_separation"))
	if c is Label and c.custom_minimum_size.x >= 200.0:   # (a column of names)
		var least := c.custom_minimum_size
		c.custom_minimum_size.x = least.x * 1.25
		back.append(func(o: Control) -> void: o.custom_minimum_size = least)
	elif c.name == &"Wheel":   # (it stays in the middle)
		var flags := c.size_flags_horizontal
		c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		back.append(func(o: Control) -> void: o.size_flags_horizontal = flags)


func _with_corners(box: StyleBoxFlat) -> StyleBoxFlat:
	if not _square.has(box):
		var b := box.duplicate() as StyleBoxFlat
		b.set_corner_radius_all(0)
		b.anti_aliasing = false
		b.shadow_size = 0
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			if b.get_border_width(side) > 0:
				b.set_border_width(side, 2)
		_square[box] = b
		_square[b] = b
	return _square[box]


# A round knob, a switch with one in it, or a little arrow: square.
func _knob(t: Texture2D, what: StringName) -> Texture2D:
	if not _square.has(t):
		var im := t.get_image() if t != null else null
		if im == null or im.is_empty():
			return t
		im = im.duplicate() as Image
		if im.is_compressed():
			im.decompress()
		im.convert(Image.FORMAT_RGBA8)
		var drawn := _square_knob(im) if what.begins_with("grabber") else _switch(im.get_size(), what == &"checked") if what.ends_with("checked") else _in_twos(im)
		_square[t] = ImageTexture.create_from_image(drawn)
		_square[_square[t]] = _square[t]
	return _square[t]


static func _square_knob(im: Image) -> Image:
	var size := im.get_size()
	var side := int(mini(size.x, size.y) * 0.75)
	var to := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	to.fill_rect(Rect2i(Vector2i((Vector2(size) - Vector2.ONE * side) * 0.5), Vector2i(side, side)), Color(im.get_pixelv(Vector2i(size * 0.5)), 1.0))
	return to


static func _switch(size: Vector2i, checked: bool) -> Image:
	var high := int(size.y * 0.5)
	var box := Rect2i(2, int((size.y - high) * 0.5), size.x - 4, high)
	var to := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	to.fill_rect(box, UiStyle.GOLD if checked else Color(1, 1, 1, 0.18))
	to.fill_rect(Rect2i(box.end.x - high if checked else box.position.x, box.position.y, high, high), Color.WHITE if checked else Color(0.7, 0.7, 0.7))
	return to


static func _in_twos(im: Image) -> Image:
	var size := im.get_size()
	im.resize(maxi(int(size.x * 0.5), 1), maxi(int(size.y * 0.5), 1), Image.INTERPOLATE_BILINEAR)
	for y in im.get_height():
		for x in im.get_width():
			var p := im.get_pixel(x, y)
			im.set_pixel(x, y, Color(p, roundf(p.a * 2.0) * 0.5))
	im.resize(size.x, size.y, Image.INTERPOLATE_NEAREST)
	return im


static func _layer_of(n: Node) -> CanvasLayer:
	while n != null and not n is CanvasLayer:
		n = n.get_parent()
	return n as CanvasLayer


static func _is_menu(l: CanvasLayer) -> bool:
	return l.layer >= FROM_LAYER and not LEAVE.any(func(s: String) -> bool: return l.name.begins_with(s))
