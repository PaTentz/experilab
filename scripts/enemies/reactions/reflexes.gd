@icon("res://assets/editor_icons/enemy_part.svg")
class_name Reflexes
extends Node
## A fighter's reflexes (docs/boss_kit.md, "Answering you"): a child named "Reflexes". It watches what you
## do (the threat reader) and answers with a move (its ReflexDefs), between its own moves.
## Each threat has to be seen for the reflex's read time (its reaction time), its chance
## has to roll (once per time it sees it), and it can only react so often (the budget), so
## it reads as sharp, not psychic. No Reflexes node = it never reacts, only attacks.

## Its reflexes.
@export var reflexes: Array[ReflexDef] = []
## At most this many reflexes...
@export var budget := 2
## ...in this many seconds (more reflexes in less time = harder to get a hit in).
@export var budget_time := 6.0

var _seen := {}       ## threat bit -> seconds seen without a break
var _rolled := {}     ## reflex index -> true once its chance rolled for the current sighting
var _cool := {}       ## reflex index -> seconds left
var _used: Array[float] = []   ## times (its own clock) reflexes fired
var _clock := 0.0


## Watch for a tick; returns the reflex to answer with now, or null. `bits`: what the threat
## reader sees on its fighter right now; `dist`: metres to you.
func tick(bits: int, dist: float, delta: float, rng: RandomNumberGenerator) -> ReflexDef:
	for b: int in _seen.keys():
		if bits & b == 0:
			_seen.erase(b)
	var b := 1
	while b <= bits:
		if bits & b:
			_seen[b] = float(_seen.get(b, 0.0)) + delta
		b <<= 1
	# A reflex whose threats all went away can roll again next time.
	for i: int in _rolled.keys():
		if reflexes[i].threats & bits == 0:
			_rolled.erase(i)
	_used = _used.filter(func(t: float) -> bool: return _clock - t < budget_time)
	if _used.size() >= budget:
		return null
	for i in reflexes.size():
		var r := reflexes[i]
		if r == null or _rolled.has(i) or float(_cool.get(i, 0.0)) > 0.0:
			continue
		if r.max_range > 0.0 and dist > r.max_range:
			continue
		if _seen_for(r.threats) < r.read_time:
			continue
		_rolled[i] = true
		if rng.randf() >= r.chance:
			continue
		_cool[i] = r.cooldown
		_used.append(_clock)
		return r
	return null


## Its clock (the budget) and cooldowns run all the time, in moves too (its fighter calls this
## every tick), so "budget in budget_time seconds" and each cooldown are real seconds.
func advance(delta: float) -> void:
	_clock += delta
	for k: int in _cool.keys():
		_cool[k] = float(_cool[k]) - delta
		if _cool[k] <= 0.0:
			_cool.erase(k)


## The reflex it picked couldn't start (no free spot, a broken part): its slot and cooldown back.
func give_back(r: ReflexDef) -> void:
	var i := reflexes.find(r)
	if i >= 0:
		_cool.erase(i)
	if not _used.is_empty():
		_used.pop_back()


## The longest any of these threats has been seen without a break.
func _seen_for(threats: int) -> float:
	var best := -1.0
	for b: int in _seen:
		if threats & b:
			best = maxf(best, float(_seen[b]))
	return best
