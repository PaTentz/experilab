class_name EngineSettings
extends RefCounted
## The Lab's settings of the engine itself: frame rate, window, sharpness, contact shadows (its section "Engine"; where they sit:
## LabLayout). Each one goes straight to the running engine.

const CONTACT := "rendering/lights_and_shadows/contact_shadow/"

@export_group("Frame rate")
@export_range(0, 360) var max_fps := 240:              ## the highest frame rate allowed (0 = no limit). Higher = smoother aim on a fast screen; lower = a quieter, cooler computer
	set(v):
		max_fps = v
		Engine.max_fps = v
@export var vsync := true:   ## syncs frames to your monitor to stop tearing (can add a little input delay)
	set(v):
		vsync = v
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if v else DisplayServer.VSYNC_DISABLED)
@export_range(30, 240) var physics_ticks := 60:   ## how many times per second movement and collisions are calculated. More = steadier movement at high frame rates, costs more; fewer = cheaper, can feel steppy
	set(v):
		physics_ticks = v
		Engine.physics_ticks_per_second = v

@export_group("Window")
@export var fullscreen := false:   ## fill the whole screen (the Settings fullscreen box changes this)
	set(v):
		fullscreen = v
		Settings.apply_window()

@export_group("Rendering")
@export_range(0.25, 2.0) var render_scale := 1.0:     ## renders the 3D view at a lower resolution for speed (1 = full, 0.5 = half)
	set(v):
		render_scale = v
		_viewport().scaling_3d_scale = v
@export_range(0, 3) var msaa := 0:                      ## smooths jagged edges: 0 = off, 1 = 2x, 2 = 4x, 3 = 8x (higher = smoother, slower)
	set(v):
		msaa = v
		_viewport().msaa_3d = v as Viewport.MSAA
@export var fxaa := false:   ## a cheap edge-smoothing filter (slightly blurs the image)
	set(v):
		fxaa = v
		_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if v else Viewport.SCREEN_SPACE_AA_DISABLED

@export_group("Contact shadows")
@export var contact_shadows := false:   ## small shadows right where things meet the floor and each other, so they look like they stand there. Only from the sun or moon, so under a roof nothing changes; in the open, far walls that should be in shade get darker too (that is right: the normal shadows stop before them). Costs a little speed
	set(v):
		contact_shadows = v
		ProjectSettings.set_setting(CONTACT + "enabled", v)
@export_range(0, 2) var contact_shadow_length := 1:   ## how far those small shadows reach: 0 = short (fastest), 1 = medium, 2 = long (slowest)
	set(v):
		contact_shadow_length = v
		ProjectSettings.set_setting(CONTACT + "shadow_length", v)
@export_range(0.001, 0.1, 0.001) var contact_shadow_thickness := 0.01:   ## how thick the game takes things to be when it draws those shadows. More = stronger shadows, but they can show up where they don't belong
	set(v):
		contact_shadow_thickness = v
		ProjectSettings.set_setting(CONTACT + "surface_thickness", v)


func _init() -> void:
	# Start from what the engine is actually doing (setters re-apply the same values).
	max_fps = Engine.max_fps
	vsync = DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	physics_ticks = Engine.physics_ticks_per_second
	var vp := _viewport()
	render_scale = vp.scaling_3d_scale
	msaa = vp.msaa_3d
	contact_shadows = ProjectSettings.get_setting(CONTACT + "enabled")
	contact_shadow_length = ProjectSettings.get_setting(CONTACT + "shadow_length")
	contact_shadow_thickness = ProjectSettings.get_setting(CONTACT + "surface_thickness")
	fxaa = vp.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA


## The settings that only do something with a switch on: the Lab shows each only then.
func lab_needs() -> Dictionary:
	return {contact_shadow_length = {contact_shadows = [true]}, contact_shadow_thickness = {contact_shadows = [true]}}


func _viewport() -> Viewport:
	return (Engine.get_main_loop() as SceneTree).root
