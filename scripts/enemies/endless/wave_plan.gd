class_name WavePlan
extends Resource
## Who comes in the endless mode (resources/endless/waves.tres; docs/endless_mode.md). Each wave has points (EndlessRules) and each enemy a
## price: enemies are picked by chance till the points are spent. So a wave is about as hard every time, whoever comes.

## The enemies there are.
@export var enemies: Array[WaveEnemy] = []


## Who comes in wave `n` for this many points, in the order they come.
func pick(n: int, points: float, rng: RandomNumberGenerator) -> Array[WaveEnemy]:
	var out: Array[WaveEnemy] = []
	var here := enemies.filter(func(e: WaveEnemy) -> bool: return e != null and e.scene != null and e.from_wave <= n)
	var left := points
	for e: WaveEnemy in here:
		if e.from_wave == n and n > 1:   # (its first wave: you meet it)
			out.append(e)
			left -= maxf(e.price, 1.0)
	while true:
		var others := out.any(func(e: WaveEnemy) -> bool: return not e.needs_others)
		var can := here.filter(func(e: WaveEnemy) -> bool: return maxf(e.price, 1.0) <= left and (others or not e.needs_others))
		if can.is_empty():
			break
		var next: WaveEnemy = can[rng.randi() % can.size()]
		out.append(next)
		left -= maxf(next.price, 1.0)
	if out.is_empty() and not here.is_empty():   # (points for nobody: one comes all the same)
		here.sort_custom(func(a: WaveEnemy, b: WaveEnemy) -> bool: return a.price < b.price)
		out.append(here[0])
	for i in range(out.size() - 1, 0, -1):
		var k := rng.randi() % (i + 1)
		var e := out[i]
		out[i] = out[k]
		out[k] = e
	return out


## The same list, with all of each pack in it, one after the other.
static func each_of(picked: Array[WaveEnemy]) -> Array[WaveEnemy]:
	var out: Array[WaveEnemy] = []
	for e in picked:
		for i in maxi(e.how_many, 1):
			out.append(e)
	return out
