class_name MovePicker
extends RefCounted
## Which move next (docs/boss_kit.md, 4): of the moves allowed right now (range, angle,
## situation, phase, cooldown, not taken away by a broken part), one at random by weight.
## Never "always the best one": the best one would always win and the rest would never show.


## Can `m` be picked now? `dist`: metres to you; `angle`: degrees between where it faces and
## you; `cooling`: move id -> seconds before it may be used again; `blocked`: move id -> true
## for moves it can't do any more (a broken part took them); `spots`: the kinds of arena spot
## free for it now (ArenaSpot.Kind -> true).
static func allowed(m: MoveDef, situation: StringName, phase: int, dist: float, angle: float, cooling: Dictionary, blocked := {}, spots := {}) -> bool:
	return m != null and m.weight > 0.0 and fits(m, situation, phase, dist, angle, cooling, blocked, spots)


## The same, whatever its weight (a move that answers you is never picked by weight).
static func fits(m: MoveDef, situation: StringName, phase: int, dist: float, angle: float, cooling: Dictionary, blocked := {}, spots := {}) -> bool:
	if m == null or not m.situations.has(String(situation)) or blocked.has(m.id):
		return false
	if m.spot >= 0 and not spots.has(m.spot):   # (its arena has none of the spots it needs free)
		return false
	if not m.phases.is_empty() and not m.phases.has(phase):
		return false
	if dist < m.min_range or dist > m.max_range or angle > m.max_angle:
		return false
	return float(cooling.get(m.id, 0.0)) <= 0.0


## Its weight at that distance (the base weight times its range curve, if it has one), times
## its habit_mult when it answers one of `habits` (habit -> true; empty = not answering), and how often it comes in that phase.
static func weight_at(m: MoveDef, dist: float, habits := {}, phase := 1) -> float:
	var w := m.weight * m.often(phase)
	if m.weight_by_range != null:
		var span := maxf(m.max_range - m.min_range, 0.001)
		w *= maxf(m.weight_by_range.sample_baked(clampf((dist - m.min_range) / span, 0.0, 1.0)), 0.0)
	if m.habit != "" and habits.has(m.habit):
		w *= m.habit_mult
	return w


## One of `moves` allowed now, picked by weight; null if none is. `lands` (a move -> [metres, degrees]): where you'll be
## when an attack of it lands, instead of where you are.
static func pick(moves: Array[MoveDef], situation: StringName, phase: int, dist: float, angle: float, cooling: Dictionary, rng: RandomNumberGenerator, blocked := {}, habits := {}, spots := {}, lands := Callable()) -> MoveDef:
	var pool: Array[MoveDef] = []
	var weights := PackedFloat32Array()
	for m in moves:
		var d := dist
		var a := angle
		if lands.is_valid() and m != null and m.is_attack():
			var then: Array = lands.call(m)
			d = then[0]
			a = then[1]
		if allowed(m, situation, phase, d, a, cooling, blocked, spots):
			var w := weight_at(m, d, habits, phase)
			if w > 0.0:
				pool.append(m)
				weights.append(w)
	if pool.is_empty():
		return null
	return pool[rng.rand_weighted(weights)]


## A follow-up of `m`, by the follow-ups' weights (a weight of 0, "only as a follow-up",
## counts as 1 here), more often one that answers one of your `habits`; null if it has none that exist in `by_id` and aren't `blocked`.
static func pick_followup(m: MoveDef, by_id: Dictionary, rng: RandomNumberGenerator, blocked := {}, habits := {}, phase := 1) -> MoveDef:
	var pool: Array[MoveDef] = []
	var weights := PackedFloat32Array()
	for id: StringName in m.followups:
		var f := by_id.get(id) as MoveDef
		if f != null and not blocked.has(id):
			var w := (f.weight if f.weight > 0.0 else 1.0) * (f.habit_mult if f.habit != "" and habits.has(f.habit) else 1.0) * f.often(phase)
			if w > 0.0:
				pool.append(f)
				weights.append(w)
	if pool.is_empty():
		return null
	return pool[rng.rand_weighted(weights)]
