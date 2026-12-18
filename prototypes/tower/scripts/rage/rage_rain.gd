class_name RageRain
extends Node2D

# THE LEAK's rain, drawn in the world: the campaign's rain drops (DisasterFX, the same visual language as
# the RAIN disaster) while the knight is in a wet section — it tells you, before you land, that steps here
# can be wet. Visual only; the slipperiness is each wet step's own (RageBuilder). Drop positions are
# random (looks only).

var _drops: Array[Vector2] = DisasterFX.make_rain()
var _speeds: Array[float] = DisasterFX.make_rain_speeds()
var _amount := 0.0
var _seeded := false


func show_rain(on: bool, view: Vector2, dt: float) -> void:
	_amount = move_toward(_amount, 1.0 if on else 0.0, dt * 1.5)
	if _amount <= 0.0:
		if visible:
			visible = false
		return
	if not visible:
		visible = true
	if not _seeded:
		_seeded = true
		DisasterFX.seed_rain(_drops, _speeds, view)
	DisasterFX.update_rain(_drops, _speeds, 0.0, dt, view)
	queue_redraw()


func _draw() -> void:
	DisasterFX.draw_rain(self, _drops, _amount, 0.0)
