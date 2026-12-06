extends RefCounted
## Engine / rendering knobs exposed in the Dev Lab "Engine" tab.
## Each setter applies straight to the running engine.

@export_group("Frame rate")
@export_range(0, 360) var max_fps := 240:              ## 0 = uncapped
	set(v):
		max_fps = v
		Engine.max_fps = v
@export var vsync := true:
	set(v):
		vsync = v
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v else DisplayServer.VSYNC_DISABLED)
@export_range(30, 240) var physics_ticks := 60:
	set(v):
		physics_ticks = v
		Engine.physics_ticks_per_second = v

@export_group("Window")
@export var fullscreen := false:   ## the Settings "fullscreen" box flips this
	set(v):
		fullscreen = v
		var s := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Settings")
		if s != null:
			s.call("apply_window")

@export_group("Rendering")
@export_range(0.25, 2.0) var render_scale := 1.0:     ## 3D resolution scale (lower = faster)
	set(v):
		render_scale = v
		_viewport().scaling_3d_scale = v
@export_range(0, 3) var msaa := 0:                      ## 0 off, 1 = 2x, 2 = 4x, 3 = 8x
	set(v):
		msaa = v
		_viewport().msaa_3d = v as Viewport.MSAA
@export var fxaa := false:
	set(v):
		fxaa = v
		_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if v else Viewport.SCREEN_SPACE_AA_DISABLED


func _init() -> void:
	# Start from what the engine is actually doing (setters re-apply the same values).
	max_fps = Engine.max_fps
	vsync = DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	physics_ticks = Engine.physics_ticks_per_second
	var vp := _viewport()
	render_scale = vp.scaling_3d_scale
	msaa = vp.msaa_3d
	fxaa = vp.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA


func _viewport() -> Viewport:
	return (Engine.get_main_loop() as SceneTree).root
