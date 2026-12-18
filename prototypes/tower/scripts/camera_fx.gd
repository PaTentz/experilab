class_name CameraFX

# The ONE typed entry point for camera juice (the audit's P2): hazards and
# disaster modules call CameraFX.shake()/zoom_punch() directly instead of
# poking the player's duck-typed methods — "camera" is no longer tangled
# with "player". The AMOUNTS live here AND (P4) update_camera() consumes +
# decays + applies them every frame; the camera NODE still lives on the
# player (it follows the body), which passes its authored base transform +
# decay knobs each frame. Pure statics — no autoload, no tree lookups (same
# pattern as DisasterFX and Groups). The player clears the amounts in
# _ready so nothing leaks across scene reloads; with no camera running
# (menu, headless tests) the calls just sit until the next clear.

static var _shake := 0.0
static var _zoom_punch := 0.0


static func shake(intensity: float) -> void:
	_shake = maxf(_shake, intensity)


static func zoom_punch(amount: float) -> void:
	_zoom_punch = maxf(_zoom_punch, amount)


static func shake_amount() -> float:
	return _shake


static func zoom_punch_amount() -> float:
	return _zoom_punch


static func decay_shake(rate: float, delta: float) -> void:
	_shake = move_toward(_shake, 0.0, rate * delta)


static func decay_zoom_punch(rate: float, delta: float) -> void:
	_zoom_punch = move_toward(_zoom_punch, 0.0, rate * delta)


# The player's _ready calls this: static amounts must not leak across scene
# reloads (a death reloads the scene, a fresh run starts a fresh player).
static func clear() -> void:
	_shake = 0.0
	_zoom_punch = 0.0


# The player's per-frame consumer (moved out of player.gd, P4 slice 1):
# decay both amounts, apply the zoom punch, shake the camera offset.
# base_zoom/base_offset = the camera's authored transform; the decay knobs
# stay on the player node (inspector-tunable) and are passed in each frame.
static func update_camera(camera: Camera2D, base_zoom: Vector2, base_offset: Vector2, zoom_decay: float, shake_decay: float, delta: float) -> void:
	decay_zoom_punch(zoom_decay, delta)
	camera.zoom = base_zoom * (1.0 + zoom_punch_amount())
	decay_shake(shake_decay, delta)
	var amt: float = shake_amount()
	if amt > 0.0:
		camera.offset = base_offset + Vector2(randf_range(-amt, amt), randf_range(-amt, amt))
	elif camera.offset != base_offset:
		camera.offset = base_offset
