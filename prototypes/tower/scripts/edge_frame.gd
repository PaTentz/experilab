class_name EdgeFrame
extends RefCounted

# =============================================================================
#  EDGE FRAME -- a lightweight rectangular vignette: four static gradient
#  strips hugging the screen edges. Built in code (no shader, no scene
#  resource) and added under the caller. Input-ignored so it never blocks
#  clicks. Zero per-frame cost. Extracted from menu.gd so it's reusable.
# =============================================================================

const ALPHA := 0.5     # opacity at the very edge (matches the game PostFX edge)
const PIXELS := 16.0   # strip thickness in px (matches the game edge_pixels)


# Build the vignette under `parent`, keeping it BELOW `insert_before` (e.g. a
# confirm dialog) if given. Reads the live viewport rect so it hugs every edge
# on any screen (including "aspect=expand" tall phones, where the viewport
# grows downward past the 320 design rect).
static func build(parent: Node, insert_before: Node = null) -> void:
	var frame := Control.new()
	frame.name = "EdgeFrame"
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Build the strips to the ACTUAL on-screen size, not a hardcoded 180x320.
	var d: Vector2 = parent.get_viewport_rect().size
	var w := maxf(d.x, 1.0)
	var h := maxf(d.y, 1.0)

	frame.add_child(_strip(Rect2(0, 0, w, PIXELS), Vector2(0.5, 0), Vector2(0.5, 1)))                         # top
	frame.add_child(_strip(Rect2(0, h - PIXELS, w, PIXELS), Vector2(0.5, 1), Vector2(0.5, 0)))               # bottom
	frame.add_child(_strip(Rect2(0, 0, PIXELS, h), Vector2(0, 0.5), Vector2(1, 0.5)))                       # left
	frame.add_child(_strip(Rect2(w - PIXELS, 0, PIXELS, h), Vector2(1, 0.5), Vector2(0, 0.5)))              # right

	parent.add_child(frame)
	if insert_before != null and insert_before.is_inside_tree():
		parent.move_child(frame, insert_before.get_index())  # keep the dialog on top
	else:
		frame.move_to_front()


# One edge bar: a TextureRect whose texture is a linear gradient fading from
# ALPHA (dark) at the screen edge to fully transparent at the inner edge of
# the strip. `from`/`to` are UV points on the strip defining the gradient
# direction. Static texture, created once — zero per-frame cost.
static func _strip(rect: Rect2, from: Vector2, to: Vector2) -> TextureRect:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	grad.colors = PackedColorArray([Color(0, 0, 0, ALPHA), Color(0, 0, 0, 0.0)])

	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = from
	tex.fill_to = to
	tex.width = int(rect.size.x)
	tex.height = int(rect.size.y)

	var strip := TextureRect.new()
	strip.texture = tex
	strip.position = rect.position
	strip.size = rect.size
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return strip
