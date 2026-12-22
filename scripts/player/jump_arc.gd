class_name JumpArc
## Jump arithmetic; nothing here moves anything: how fast a jump of a given height starts, how hard it pulls you down along
## the way, how high and how far a throw goes. The Player and the double jump jump with it; the jump pads, the levels' ruler
## and the Lab (jumps saved the old way) work out theirs with it.

## Every throw and lift in the levels was made for a jump this heavy, one even arc. With another jump, fit() makes up for it.
const BUILT_GRAVITY := 24.0

const LONGEST := 3000   ## no throw is followed longer than this many ticks


## The upward speed a jump of this height starts with, that long to its top. The height is what you really reach: the game
## moves in steps, the first one up before any gravity.
static func jump_speed(height: float, rise_time: float) -> float:
	return 2.0 * height / (rise_time + 1.0 / Engine.physics_ticks_per_second)


## A jump's gravity at this upward speed: `fall` times as much on the way down, `hang` times as much slower than `hang_at`
## (round the top).
static func pull_at(vy: float, g: float, fall: float, hang: float, hang_at: float) -> float:
	if vy < 0.0:
		g *= fall
	if hang < 1.0 and absf(vy) < hang_at:
		g *= hang
	return g


## A throw `v` as it was built (BUILT_GRAVITY), as it has to be for someone who falls like this: as high, and as far by the
## time they're back down. Heavier only makes it quicker. `most`: their fastest fall (0 = no limit).
static func fit(v: Vector3, g: float, fall: float, hang: float, hang_at: float, most: float) -> Vector3:
	if v.y <= 0.0 or is_equal_approx(g, BUILT_GRAVITY) and fall == 1.0 and hang >= 1.0 and most <= 0.0:
		return v
	var built := arc(v.y, BUILT_GRAVITY, 1.0, 1.0, 0.0, 0.0)
	var low := 0.0
	var high := v.y
	while high < 1000.0 and arc(high, g, fall, hang, hang_at, most).x < built.x:
		high *= 2.0
	for i in 16:   # (halving the gap: close enough after these)
		var mid := (low + high) * 0.5
		if arc(mid, g, fall, hang, hang_at, most).x < built.x:
			low = mid
		else:
			high = mid
	var along := built.y / maxf(arc(high, g, fall, hang, hang_at, most).y, 0.001)
	return Vector3(v.x * along, high, v.z * along)


## Thrown up at `up` m/s, falling like this (pull_at): how high it takes you, and the seconds until you're back.
static func arc(up: float, g: float, fall: float, hang: float, hang_at: float, most: float) -> Vector2:
	var dt := 1.0 / Engine.physics_ticks_per_second
	var vy := up
	var y := 0.0
	var top := 0.0
	var ticks := 0
	while ticks < LONGEST:
		ticks += 1
		vy -= pull_at(vy, g, fall, hang, hang_at) * dt
		if most > 0.0:
			vy = maxf(vy, -most)
		y += vy * dt
		top = maxf(top, y)
		if y <= 0.0:
			break
	return Vector2(top, ticks * dt)
