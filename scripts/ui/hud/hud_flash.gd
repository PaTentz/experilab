class_name HudFlash
extends RefCounted
## Something that comes up on the HUD and fades away again: the hit marker, the red flash, the parry ring, the dodge frame.

var left := 0.0   ## how much of it is left: 1 as it starts, 0 = over

var _up := 0.0    # how far it has come up, 0..1


func start() -> void:
	left = 1.0


## One frame on. It fades only once it's all there; one that's still up doesn't come up again (quick hits don't restart it).
func tick(delta: float, fade_in: float, fade_out: float) -> void:
	_up = 0.0 if left <= 0.0 else (1.0 if fade_in <= 0.0 else minf(_up + delta / fade_in, 1.0))
	if _up >= 1.0:
		left = maxf(left - delta / maxf(fade_out, 0.01), 0.0)


## How far it has come up, 0..1.
func risen(fade_in: float) -> float:
	return 1.0 if fade_in <= 0.0 else _up
