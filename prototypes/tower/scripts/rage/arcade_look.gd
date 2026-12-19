class_name ArcadeLook
extends CanvasLayer

# THE ARCADE LOOK (owner, 2026-12-18): the rage tower on an old arcade tube. Two parts, switched together:
#   - a full-screen pass over the tower and its HUD. TUBE (owner, 2026-12-19): RITUAL LOOP's curved arcade screen
#     (arcade_tube.gdshader). DOTS: the first look, flat rows of tiny lights (arcade_look.gdshader);
#   - painted rubber and crates: a pattern over the flat blocks, drawn on the block, so it scrolls with it.
# The tube bends the picture, so the pointer is bent the same way for the buttons: a click lands where you see it. The
# FLING keeps the hand's own movement (hand_pos): the same drag is the same fling anywhere on the glass.
# A child of scenes/rage.tscn and rage_menu.tscn. DEV SWITCH: F6 goes tube, dots, off; remembered in user://tower_settings.cfg.
# Only where the other test tools work (editor, or debug/show_test_buttons); a release build always has the tube.
# Off costs nothing: the pass and the paint are hidden.

enum ScreenLook { OFF, DOTS, TUBE }
const SHADERS := {ScreenLook.DOTS: preload("res://prototypes/tower/scripts/rage/arcade_look.gdshader"), ScreenLook.TUBE: preload("res://prototypes/tower/scripts/rage/arcade_tube.gdshader")}
const CURVE := Vector2(0.034, 0.055)   # how bent sideways, up and down
const INSET := 1.035                   # how much smaller than the window the tube is
const HAND := &"hand_pos"
const TOGGLE_KEY := KEY_F6
const PAINT_GROUP := &"arcade_paint"
const PAINT_SIZE := 32      # the pattern's tile, in game pixels
const RIM_DARKEN := 0.45

static var _patterns: Dictionary = {}   # base colour -> ImageTexture

var _pass: ColorRect
var _look := ScreenLook.OFF


static func dev_allowed() -> bool:
	return OS.has_feature("editor") or ProjectSettings.get_setting("debug/show_test_buttons", false)


static func chosen() -> int:
	return TowerSettings.load_arcade_look() if dev_allowed() else ScreenLook.TUBE


# A point of the window as a point of the picture: the same sum as bend() in arcade_tube.gdshader.
static func to_picture(p: Vector2, view: Vector2) -> Vector2:
	var q := (p / view * 2.0 - Vector2.ONE) * INSET
	q *= Vector2(1.0 + CURVE.x * q.y * q.y, 1.0 + CURVE.y * q.x * q.x)
	return (q * 0.5 + Vector2(0.5, 0.5)) * view


# Where the hand really is, whatever the glass does to the pointer.
static func hand_pos(event: InputEventMouse) -> Vector2:
	return event.get_meta(HAND) if event.has_meta(HAND) else event.position


func _ready() -> void:
	layer = 50   # over the HUD (3) and the lab panel (4), under the scene fade (90)
	process_mode = Node.PROCESS_MODE_ALWAYS   # the switch works on the pause menu too
	_pass = ColorRect.new()
	_pass.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	_pass.material = mat
	add_child(_pass)
	get_viewport().size_changed.connect(_fit)
	_show.call_deferred(chosen())   # deferred: the tower's blocks are built in the parent's _ready, after this


func _input(event: InputEvent) -> void:
	if dev_allowed() and event is InputEventKey and event.pressed and not event.echo and event.keycode == TOGGLE_KEY:
		var next := posmod(_look - 1, ScreenLook.size())   # tube, dots, off
		TowerSettings.save_arcade_look(next)
		_show(next)
		get_viewport().set_input_as_handled()
	elif _look == ScreenLook.TUBE and event is InputEventMouse and not event.has_meta(HAND):
		# Sent again, bent, in place of this one (changing this one would leave the button glow at the old place).
		var screen := get_viewport()
		var bent := event.duplicate() as InputEventMouse
		bent.set_meta(HAND, event.position)
		bent.position = to_picture(event.position, screen.get_visible_rect().size)
		bent.global_position = bent.position
		screen.push_input(bent, true)
		screen.set_input_as_handled()   # after it: push_input starts by clearing this


func _show(look: int) -> void:
	_look = look as ScreenLook
	_pass.visible = look != ScreenLook.OFF
	if _pass.visible:
		var mat := _pass.material as ShaderMaterial
		mat.shader = SHADERS[look]
		if look == ScreenLook.TUBE:
			mat.set_shader_parameter("curve", CURVE)
			mat.set_shader_parameter("inset", INSET)
		_fit()
	get_tree().set_group(PAINT_GROUP, "visible", _pass.visible)


func _fit() -> void:
	var mat := _pass.material as ShaderMaterial
	mat.set_shader_parameter("game" if _look == ScreenLook.TUBE else "canvas", get_viewport().get_visible_rect().size)
	mat.set_shader_parameter("k", get_viewport().get_final_transform().get_scale().x)


# The paint for one flat block: the pattern plus a darker rim down both sides and along the foot.
static func paint(pts: PackedVector2Array, color: Color) -> Node2D:
	var holder := Node2D.new()
	holder.add_to_group(PAINT_GROUP)
	var fill := Polygon2D.new()
	fill.polygon = pts
	fill.texture = _pattern(color)   # no UVs: Polygon2D maps the texture by position
	fill.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	holder.add_child(fill)
	var r := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		r = r.expand(q)
	for side: Rect2 in [Rect2(r.position, Vector2(1.0, r.size.y)), Rect2(r.end.x - 1.0, r.position.y, 1.0, r.size.y),
			Rect2(r.position.x, r.end.y - 1.0, r.size.x, 1.0)]:
		var rim := Polygon2D.new()
		rim.polygon = PackedVector2Array([side.position, Vector2(side.end.x, side.position.y), side.end,
			Vector2(side.position.x, side.end.y)])
		rim.color = color.darkened(RIM_DARKEN)
		holder.add_child(rim)
	return holder


# Light and dark specks with soft diagonal shading. A fixed seed: the same pattern every time.
static func _pattern(base: Color) -> ImageTexture:
	if _patterns.has(base):
		return _patterns[base]
	var img := Image.create(PAINT_SIZE, PAINT_SIZE, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for y in PAINT_SIZE:
		for x in PAINT_SIZE:
			var n := rng.randf()
			var c := base.lightened(0.32) if n > 0.86 else (base.darkened(0.18) if n < 0.16 else base)
			img.set_pixel(x, y, c.darkened(0.16) if (x + y) % 8 < 2 else c)
	_patterns[base] = ImageTexture.create_from_image(img)
	return _patterns[base]
