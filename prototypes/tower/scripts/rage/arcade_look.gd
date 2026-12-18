class_name ArcadeLook
extends CanvasLayer

# THE ARCADE LOOK (owner, 2026-12-18): the rage tower on an old arcade tube. Two parts, switched together:
#   - a full-screen pass over the tower and its HUD (arcade_look.gdshader); it never bends or moves the picture;
#   - painted rubber and crates: a pattern over the flat blocks, drawn on the block, so it scrolls with it.
# A child of scenes/rage.tscn. DEV SWITCH: F6 in the rage tower, remembered in user://tower_settings.cfg. It works only
# where the other test tools do (editor, or debug/show_test_buttons); a release build always has the look ON.
# Off costs nothing: the pass and the paint are hidden.

const TOGGLE_KEY := KEY_F6
const PAINT_GROUP := &"arcade_paint"
const PAINT_SIZE := 32      # the pattern's tile, in game pixels
const RIM_DARKEN := 0.45

static var _patterns: Dictionary = {}   # base colour -> ImageTexture

var _pass: ColorRect


static func dev_allowed() -> bool:
	return OS.has_feature("editor") or ProjectSettings.get_setting("debug/show_test_buttons", false)


static func is_on() -> bool:
	return not dev_allowed() or TowerSettings.load_arcade_look()


func _ready() -> void:
	layer = 50   # over the HUD (3) and the lab panel (4), under the scene fade (90)
	process_mode = Node.PROCESS_MODE_ALWAYS   # the switch works on the pause menu too
	_pass = ColorRect.new()
	_pass.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://prototypes/tower/scripts/rage/arcade_look.gdshader")
	_pass.material = mat
	add_child(_pass)
	get_viewport().size_changed.connect(_fit)
	_fit()
	_show.call_deferred(is_on())   # deferred: the tower's blocks are built in the parent's _ready, after this


func _input(event: InputEvent) -> void:
	if dev_allowed() and event is InputEventKey and event.pressed and not event.echo and event.keycode == TOGGLE_KEY:
		var on := not _pass.visible
		TowerSettings.save_arcade_look(on)
		_show(on)
		get_viewport().set_input_as_handled()


func _show(on: bool) -> void:
	_pass.visible = on
	get_tree().set_group(PAINT_GROUP, "visible", on)


func _fit() -> void:
	var mat := _pass.material as ShaderMaterial
	mat.set_shader_parameter("canvas", get_viewport().get_visible_rect().size)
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
