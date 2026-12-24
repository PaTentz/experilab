class_name ThirdPersonMark
extends Control
## The crosshair is on something, but from where he stands there's a thing in between: a small cross on that thing says what gets hit instead
## (ThirdPersonCamera.stopped_at). Most of the time there is none.

const ARM := 5.0   ## pixels

var at: Variant = null:   ## where in the world (Vector3), or null: none
	set(v):
		if at != null or v != null:
			queue_redraw()
		at = v


func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if at == null or cam == null or not UiStyle.in_view(cam, at, size):
		return
	var c := cam.unproject_position(at)
	for way: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
		draw_line(c - way * ARM, c + way * ARM, UiStyle.HUD_OUTLINE, 4.0, true)
	for way: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
		draw_line(c - way * ARM, c + way * ARM, UiStyle.HUD_DIM, 1.8, true)
