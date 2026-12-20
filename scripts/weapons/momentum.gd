class_name Momentum
## Speed into damage, the same way for every weapon. Each weapon keeps its own numbers (the sword
## its Momentum group, each gun the Momentum group of its own file); this is how they're read.
## Running speed is normal damage; slower is less (or the same), faster is more, up to top speed.

const GOLD := Color(1.0, 0.8, 0.18)   ## a gun's colour at top-speed damage, like the sword's gold (on the speed lines, its number)


## Damage multiplier at `speed` m/s: `still` standing, 1 at running speed `run`, `dash_m` at
## `dash_v`, then climbing more slowly to `top_m` at `top_v`, no further.
static func mult(speed: float, run: float, still: float, dash_m: float, dash_v: float, top_m: float, top_v: float) -> float:
	run = maxf(run, 0.1)
	if speed <= run:
		return lerpf(still, 1.0, speed / run)
	if speed <= dash_v:
		return lerpf(1.0, dash_m, clampf((speed - run) / maxf(dash_v - run, 0.1), 0.0, 1.0))
	return lerpf(dash_m, maxf(top_m, dash_m), clampf((speed - dash_v) / maxf(top_v - dash_v, 0.1), 0.0, 1.0))


## 0..1 of the way from running damage (1) to top-speed damage, for multiplier `m`.
static func share(m: float, dash_m: float, top_m: float) -> float:
	return clampf((m - 1.0) / maxf(maxf(top_m, dash_m) - 1.0, 0.01), 0.0, 1.0)


## Your fastest recent speed, one frame on: Vector2(peak, seconds since it was set). It holds for
## `keep` seconds after you slow down (dash, then hit), then sinks to your speed now.
static func remember(peak: Vector2, speed: float, delta: float, keep: float) -> Vector2:
	if speed >= peak.x:
		return Vector2(speed, 0.0)
	peak.y += delta
	if peak.y > keep:
		peak.x = move_toward(peak.x, speed, 60.0 * delta)
	return peak
