extends Node

# PixelBackdrop — renders the backdrop through a low-resolution SubViewport.
#
# WHY: with stretch mode "canvas_items", every canvas shader is evaluated per
# SCREEN pixel, so on phones the full-screen game.gdshader layers run at
# ~2.5M pixels instead of the 180x320 design size — dozens of times the ALU
# for the identical picture, which is what crawls on mobile GPUs. Rendering
# the SAME materials into a small viewport and upscaling keeps the authored
# look (the editor's 100% zoom image — pixel-perfect at the game's integer
# scale) at a fraction of the cost.
#
# Toggle (project setting, applies to every scene that uses this script):
#   game/backdrop/pixel_scale = 0  -> off: backdrop renders at full screen res
#                              1  -> design resolution (the chunky pixel look)
#                              2  -> double resolution (finer detail, still cheap)
#
# HOW TO USE: attach to any node and list the backdrop Controls in
# `wrap_paths`, back to front. At ready they are re-parented into the
# SubViewport with full-rect anchors. Materials, unique names (%ColorRect /
# %CloudRect) and every runtime-driven shader parameter keep working — the
# disaster manager and the menu storm never know the difference.
#
# (A SubViewportContainer with stretch=true can NOT be used here: it forces
# the buffer to the container's own pixel size, defeating the whole point.)

@export var wrap_paths: Array[NodePath] = []

const SETTING := "game/backdrop/pixel_scale"

var _display: TextureRect
var _viewport: SubViewport
var _scale := 0


func _ready() -> void:
	_scale = int(ProjectSettings.get_setting(SETTING, 0))
	if _scale < 1 or wrap_paths.is_empty():
		return
	# Deferred: re-parenting during _ready hits "parent is busy adding or
	# removing children" (the tree is still being built), and every @onready
	# path lookup in sibling scripts has resolved by then.
	_build.call_deferred()


func _build() -> void:
	# The display fills whatever canvas it sits in — the game's
	# BackgroundLayer (behind the world) or the menu's host node (behind the
	# other children) — so the picture lands exactly where the rects used
	# to be.
	_display = TextureRect.new()
	_display.name = "PixelBackdrop"
	# Pin the display below everything in its canvas: the backdrop must stay
	# behind the UI even when it shares the default canvas with it (the game
	# keeps it in its own CanvasLayer, the menu does not).
	_display.z_index = -100
	_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_display.stretch_mode = TextureRect.STRETCH_SCALE

	_viewport = SubViewport.new()
	_viewport.name = "Backdrop"
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_display.add_child(_viewport)
	_display.texture = _viewport.get_texture()
	# Upscale through the pixel shader (nearest-pinned sampler): a plain
	# TextureRect samples ViewportTextures with the viewport's own filter, not
	# the item's — this is what keeps the upscale crisp.
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://prototypes/tower/scenes/pixel_upscale.gdshader")
	mat.set_shader_parameter("tex", _viewport.get_texture())
	_display.material = mat
	add_child(_display)

	# Re-parent the backdrop rects into the low-res viewport, back to front
	# (draw order inside the viewport follows the add order).
	for path in wrap_paths:
		var ctrl: Control = get_node(path) as Control
		if ctrl == null:
			push_warning("PixelBackdrop: no Control at %s" % path)
			continue
		var old_parent: Node = ctrl.get_parent()
		if old_parent != null:
			old_parent.remove_child(ctrl)
		_viewport.add_child(ctrl)
		ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Keep the buffer exactly pixel_scale x the visible design rect so the
	# backdrop always fills the screen without stretching (tall phones expand
	# the design rect downward — aspect "expand").
	_display.resized.connect(_sync_viewport_size)
	var vp := get_viewport()
	if vp != null:
		vp.size_changed.connect(_sync_viewport_size)
	_sync_viewport_size()


func _sync_viewport_size() -> void:
	if _display == null or _viewport == null:
		return
	var design: Vector2 = _display.size
	if design.x < 1.0 or design.y < 1.0:
		return   # layout not applied yet; the resized/size_changed signals re-run us
	_viewport.size = Vector2i((design * float(_scale)).round())
