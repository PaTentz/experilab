class_name RageWind
extends Node2D

# THE WIND SHAFT's wind, drawn in the world: the campaign's wavy streak ribbons (DisasterFX, the same
# visual language as the WIND disaster), blowing with the current level. Visual only — the push is
# RageManager's. Streak positions are randomised (looks only; the wind itself is a fixed cycle).

var _streaks: Array[Vector2] = DisasterFX.make_streaks()
var _ages: Array[float] = DisasterFX.make_streak_ages()
var _wind := 0.0        # px/s^2 shown (eases toward the level, so a change reads as a swing)
var _target := 0.0
var _seeded := false


# level = the WIND_CYCLE entry now (0 when the knight is not in a windy section); view = screen centre.
func show_wind(level: int, view: Vector2, dt: float) -> void:
	_target = level * RageTower.WIND_UNIT
	_wind = lerpf(_wind, _target, 1.0 - exp(-6.0 * dt))
	if absf(_wind) < 2.0 and _target == 0.0:
		if visible:
			visible = false
		return
	if not visible:
		visible = true
	if not _seeded:
		_seeded = true
		DisasterFX.seed_streaks(_streaks, _ages, view)
	DisasterFX.update_streaks(_streaks, _ages, _wind, dt, view)
	queue_redraw()


func _draw() -> void:
	DisasterFX.draw_streaks(self, _streaks, _ages, _wind, 2.0 * RageTower.WIND_UNIT)
