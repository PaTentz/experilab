class_name Pair
extends Node
## Two fighters that are one boss (docs/boss_kit.md 5t): a node called "Pair" in a FightArena takes its first two fighters. They keep you
## between them and share their strings (PairDef): one blow at a time, never two at the same moment. Parry one of them while the other
## stands behind it, seen from where you are, and your parry goes through into both: both are open. Out of line it only throws that one back.

enum Is { WAITS, TURNS, FIGHTS, LEAVES, GONE }

signal turned                                   ## they turned round: it begins
signal string_began(s: PairString)
signal passed(who: Fighter, times: int)         ## you got past this one, this many times in a row now
signal went_through(near: Fighter, far: Fighter)   ## your parry went through both
signal threw_back(who: Fighter)                 ## it wasn't in line: it only threw this one back
signal leaving                                  ## phase 1 is over: they go
signal gone

@export var def: PairDef
## The way they go when the phase ends: its Marker3D children, in order (they walk along them side by side, from the first to the last).
## One called "Beside" is where each of them passes the altar first, the first on that side, the second on the other.
@export var way_out: NodePath
## The arena's event as they get there (a grille that opens).
@export var way_out_event := ""

var state := Is.WAITS
var both: Array[Fighter] = []    ## the first (his bar is the upper one), the second
var arena: FightArena
var string_now: PairString       ## the string they're in (null: between two)
var learned: Fighter             ## the one that holds its blow back now, because you always go past it

var _clock := 0.0
var _t := 0.0
var _anchor: Fighter             # (the near one: it stays in front of you, the other goes behind you)
var _late := {}                  # fighter -> seconds it still stays in line
var _round := {}                 # fighter -> which way round you it runs (-1, 1)
var _want := {}                  # fighter -> [the bearing from you it goes to, when that was worked out]
var _opposite := true            # (they were on opposite sides of you a moment ago)
var _went: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]   # (where you and the two of them were in the last ticks)
var _health := -1.0              # (yours: a blow that throws you past one of them isn't you getting past it)
var _thrown_at := -100.0
var _answers: Fighter            # (you got past this one: it turns round and strikes)
var _answers_by := 0.0
var _passed_at := -100.0
var _dashed_at := -100.0
var _last_passed: Fighter
var _times := 0
var _rushed_at := -100.0
var _beat := 0
var _last := -100.0              # (when the last blow lands or landed)
var _striker: Fighter
var _unseen := 0
var _waited := 0.0
var _rest := 0.6
var _was_open := false
var _cooling := {}               # string -> until when
var _before: PairString
var _cuts := {}                  # fighter -> when you scratched it lately
var _held := 0.0
var _held_swing := -1
var _path: Array[Vector3] = []
var _leg := 0
var _past := [false, false]      # (each of them past the altar)
var _beside_at := Vector3.INF
var _steps_t := 0.0


## It takes these two. The arena calls it as they come in.
func begin(a: FightArena, two: Array[Fighter]) -> void:
	arena = a
	both = [two[0], two[1]]
	for i in 2:
		var f := both[i]
		f.pair = self
		f.brain_on = false
		f.add_collision_exception_with(both[1 - i])
		f.hit_taken.connect(_on_hit)
		_late[f] = 0.0
		_cuts[f] = []
	process_physics_priority = -1   # (before the two of them)
	_hold_hands(true)


func other(f: Fighter) -> Fighter:
	return both[1] if f == both[0] else both[0]


## What the two have lost together.
func lost() -> float:
	var out := 0.0
	for f in both:
		out += f.health.max_health - f.health.health
	return out


## The health no hit takes this one under: phase 1 ends there, however big the hit.
func stops_at(f: Fighter) -> float:
	return maxf(f.health.max_health - maxf(def.ends_after - (lost() - (f.health.max_health - f.health.health)), 0.0), 1.0)


## How far you are through phase 1 (0..1).
func progress() -> float:
	return clampf(lost() / maxf(def.ends_after, 0.1), 0.0, 1.0)


func _on_hit(_hit: HitInfo, _r: HitResult) -> void:
	if state == Is.WAITS:
		_turn()


func _physics_process(delta: float) -> void:
	if both.size() < 2 or def == null or not is_instance_valid(both[0]) or not is_instance_valid(both[1]):
		return
	_clock += delta
	match state:
		Is.WAITS:
			for f in both:
				f.brain_on = false
			var you := Players.nearest_target(both[0].global_position)
			if you != null and Run.current != null and Run.current.state == Run.State.WARMUP:
				return
			if you != null and (_flat(you.global_position - _middle()).length() < def.turn_when_near or (arena != null and arena.again and def.turned_after_a_death)):
				_turn()
		Is.TURNS:
			_t += delta
			for f in both:
				var to := _flat(_you(f) - f.global_position)
				f._turn_round(atan2(-to.x, -to.z), 230.0 / maxf(def.turn_time, 0.1), delta)
			if _t >= def.turn_time:
				_start()
		Is.FIGHTS:
			_fight(delta)
		Is.LEAVES:
			_go_out(delta)


func _middle() -> Vector3:
	return (both[0].global_position + both[1].global_position) * 0.5


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _you(f: Fighter) -> Vector3:
	return f.target.global_position if f.target != null and is_instance_valid(f.target) else f.global_position - f.global_basis.z * 5.0


# They let go of each other and turn round.
func _turn() -> void:
	state = Is.TURNS
	_t = 0.0
	_hold_hands(false)
	for f in both:
		f.notice()   # (their heads come first, their bars come up)
	turned.emit()


## At once, without the turning round (tests, practice).
func start_now() -> void:
	if state == Is.WAITS:
		_turn()
	if state == Is.TURNS:
		_start()


func _start() -> void:
	state = Is.FIGHTS
	_hold_hands(false)
	for f in both:
		f.brain_on = true
		f.notice()
	_anchor = both[0]
	_rest = 0.4
	_opposite = true


# Her hand with his still on it, back at the arm it was cut from (before it begins, and as they go).
func _hold_hands(on: bool) -> void:
	var his := _rig(both[0])
	var hers := _rig(both[1])
	if his != null and hers != null:
		hers.takes_arm = his.stump() if on else null


static func _rig(f: Fighter) -> VowRig:
	return f.get_node_or_null("Body/Rig") as VowRig


# ---------------------------------------------------------------- where they stand

## Degrees between the two of them, seen from where you are.
func apart() -> float:
	var you := _you(both[0])
	var a := _flat(both[0].global_position - you)
	var b := _flat(both[1].global_position - you)
	if a.length() < 0.2 or b.length() < 0.2:
		return 180.0
	return rad_to_deg(a.angle_to(b))


## Do they stand in line for you now?
func in_line() -> bool:
	var you := _you(both[0])
	return apart() <= def.line_width and both[0].global_position.distance_to(you) <= def.line_far and both[1].global_position.distance_to(you) <= def.line_far


## (Fighter) Between its attacks it goes where the two of them want it. True: it did.
func leads(f: Fighter, delta: float) -> bool:
	if state == Is.GONE:
		return false
	if state != Is.FIGHTS or not f._target_alive():
		f._hold(delta)
		return true
	var you := _you(f)
	if Foresight.speed(f.target) > 5.0 and _clock - _dashed_at > 0.12:   # (not where a dash would take you: it's over in a moment, and it would run along with you)
		you = Foresight.at(f.target, def.cuts_off)
	you.y = f.global_position.y
	var off := _flat(f.global_position - you)
	var far := off.length()
	var way := off / far if far > 0.1 else f.global_basis.z
	if f == _anchor or not _fit(other(f)):
		var lines := _fit(other(f)) and float(_late[other(f)]) > 0.0
		if lines:   # (you got past it: it steps in front of the other one, wherever you stopped)
			var on := _flat(other(f).global_position - you)
			way = on.normalized() if on.length() > def.near_at else way
		var goal := you + way * def.near_at
		if absf(far - def.near_at) > 0.5 or lines and _flat(goal - f.global_position).length() > 0.8:
			f._walk(goal, f.top_speed(f.def.walk_speed) * (1.0 if far > def.near_at or lines else 0.55), delta)
		else:
			f._hold(delta)
		return true
	if float(_late[f]) > 0.0:   # (you got past the other one: it's in line, for this long)
		if far > def.line_far * 0.6:
			f._walk(you + way * def.line_far * 0.5, f.top_speed(f.def.walk_speed), delta)
		else:
			f._hold(delta)
		return true
	var at := atan2(off.x, off.z)
	var to := _place_behind(f, you)
	var left := angle_difference(at, to)
	if absf(left) > 2.4:   # (right across from it: one way round, not one and then the other)
		if not _round.has(f):
			_round[f] = signf(left) if left != 0.0 else 1.0
		left = absf(left) * float(_round[f])
	else:
		_round.erase(f)
	if absf(left) < 0.2 and absf(far - def.behind_at) < 0.8:
		f._hold(delta)
		return true
	var r := clampf(far, 4.0, def.behind_at + 1.5)
	r = lerpf(def.behind_at, r, clampf(absf(left) / 1.2, 0.0, 1.0))
	var next := at + clampf(left, -0.85, 0.85)
	var base := (def.first_goes_round if f == both[0] else def.second_goes_round) if absf(left) > 0.4 else f.def.walk_speed
	f._walk(you + Vector3(sin(next), 0.0, cos(next)) * r, f.top_speed(base), delta)
	return true


# Can this one fight now (it isn't lying open, dead or out of it)?
func _fit(f: Fighter) -> bool:
	return not f.health.is_dead and not f.is_down()


# The bearing from you the far one goes to: right across from the near one, or as near to that as there's room (you with your back to a wall).
func _place_behind(f: Fighter, you: Vector3) -> float:
	var known: Array = _want.get(f, [0.0, -1.0])
	if _clock - float(known[1]) < 0.1:
		return known[0]
	var a := _flat(_anchor.global_position - you)
	var across := atan2(-a.x, -a.z)
	var best := across
	for k: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		if _room(you, across + k, def.behind_at * 0.75):
			best = across + k
			break
	_want[f] = [best, _clock]
	return best


func _room(you: Vector3, bearing: float, far: float) -> bool:
	var from := you + Vector3.UP * 1.2
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(sin(bearing), 0.0, cos(bearing)) * far, Layers.SOLID)
	var skip: Array[RID] = [both[0].get_rid(), both[1].get_rid()]
	for p in Players.all():
		skip.append(p.get_rid())
	q.exclude = skip
	return both[0].get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# ---------------------------------------------------------------- the fight

func _fight(delta: float) -> void:
	if lost() >= def.ends_after:
		_leave()
		return
	if not both[0]._target_alive() or not both[0].brain_on or not both[1].brain_on or (arena != null and (arena.lost or arena.won)):
		return
	_watch_you(delta)
	_answer_you()
	_hold_blows(delta)
	_stop_rush()
	var open := both[0].is_down() or both[1].is_down()
	if open:
		string_now = null
		_answers = null
		_was_open = true
		return
	if _was_open:
		_was_open = false
		_rest = def.rest_after_open
	if string_now == null:
		_rest -= delta
		if _rest > 0.0 or _answers != null or _striker != null and _striker.falls_in() >= 0.0 or not _near_enough():
			return
		string_now = _pick()
		if string_now == null:
			_rest = 0.2
			return
		_beat = 0
		_unseen = 0
		_waited = 0.0
		string_began.emit(string_now)
	if _answers == null:
		_next_beat(delta)


const ANSWERS_WITHIN := 0.8   ## seconds after you got past it, or it doesn't any more
const LINES_UP := 0.4         ## of those, how long it has to get into the line first

# The one you got past turns round and strikes, unless its blow is on its way already.
func _answer_you() -> void:
	if _answers == null:
		return
	var f := _answers
	if _clock > _answers_by or not _fit(f) or f.falls_in() >= 0.0:
		_answers = null
		return
	if not _free(f):
		return
	if float(_late[other(f)]) > 0.0 and not in_line() and _clock < _answers_by - ANSWERS_WITHIN + LINES_UP:   # (it steps into the line first)
		return
	var id := def.first_answers if f == both[0] else def.second_answers
	if id == &"" or _clock + f.takes(id) < _last + def.never_closer:
		return
	_answers = null
	_strike(f, id, 1.0, true)


# Not in the middle of a blow: standing, or getting back from its last one.
func _free(f: Fighter) -> bool:
	return f.situation == &"fight" or f.situation == &"move" and f.stage == Fighter.Stage.RECOVER and f.move != null and f.move.id != &"knocked"


func _near_enough() -> bool:
	var you := _you(both[0])
	return minf(_flat(both[0].global_position - you).length(), _flat(both[1].global_position - you).length()) <= def.begins_within


# Who's near, who you got past, and how long the far one stays in line behind it.
func _watch_you(delta: float) -> void:
	var you := _you(both[0])
	for i in 3:
		_went[i].append(you if i == 2 else both[i].global_position)
		if _went[i].size() > 50:
			_went[i].remove_at(0)
	var h := both[0].target as Player
	if h != null:
		if h.health < _health - 0.01:
			_thrown_at = _clock
		_health = h.health
		if h.is_dashing():
			_dashed_at = _clock
	if in_line() or _clock - _passed_at > LINES_UP + 0.3:   # (its time in line begins when they stand in line)
		for f in both:
			_late[f] = maxf(float(_late[f]) - delta, 0.0)
	var d0 := _flat(both[0].global_position - you).length()
	var d1 := _flat(both[1].global_position - you).length()
	if _anchor == null or not _fit(_anchor):
		_anchor = both[0] if _fit(both[0]) else both[1]
	elif _anchor == both[0] and d1 < d0 - 1.5 and _fit(both[1]):
		_anchor = both[1]
	elif _anchor == both[1] and d0 < d1 - 1.5 and _fit(both[0]):
		_anchor = both[0]
	var a := apart()
	if a > 110.0 and float(_late[both[0]]) <= 0.0 and float(_late[both[1]]) <= 0.0:   # (one that still steps into the line isn't behind you again)
		_opposite = true
	elif a < (95.0 if minf(d0, d1) < 3.0 else 70.0):   # (you stopped right beside it: past it as well)
		var past := 0 if d0 < d1 else 1
		var yours := _flat(you - _went[2][0]).length()
		if _opposite and yours > 2.5 and yours > _flat(both[past].global_position - _went[past][0]).length() and _clock - _rushed_at > 0.6 and _clock - _thrown_at > 0.6:   # (you did it, not they)
			_you_passed(both[past])
		_opposite = false
	if a > 80.0 and minf(d0, d1) > 3.5:   # (closer than that it only stands at your side: it steps into the line)
		for f in both:
			_late[f] = 0.0


func _you_passed(f: Fighter) -> void:
	_times = _times + 1 if _last_passed == f else 1
	_last_passed = f
	if learned != null and learned != f:
		learned = null
	_anchor = f
	_passed_at = _clock
	var o := other(f)
	_late[o] = 0.0 if learned == f else (def.first_stays if o == both[0] else def.second_stays)
	if def.strikes_when_passed:
		_answers = f
		_answers_by = _clock + ANSWERS_WITHIN
	passed.emit(f, _times)
	if def.learns_after > 0 and _times >= def.learns_after:
		learned = f


# The one you always go past: it stands there wound up until the other is behind you again.
func _hold_blows(delta: float) -> void:
	for f in both:
		if f.holds_back:
			_held += delta
			if apart() > 110.0 or _held >= def.holds_most or f != learned:
				f.holds_back = false
	if learned == null or learned.holds_back or learned.move == null or learned.move.parry_down <= 0.0 or learned._swing == _held_swing or _opposite or _times <= def.learns_after:
		return
	var soon := learned.falls_in()
	if soon > Fighter.parry_lead + 0.06 and soon < Fighter.parry_lead + 0.34:
		learned.holds_back = true
		_held = 0.0
		_held_swing = learned._swing


# The two of them ran past each other: a little further, and they stand.
func _stop_rush() -> void:
	for f in both:
		if f.move != null and f.move.id == &"rush" and f.stage == Fighter.Stage.STRIKE and f._step.x > 0.0:
			_rushed_at = _clock
			var past := _flat(f.global_position - _rush_to)
			if past.dot(-f.global_basis.z) > def.rush_past:
				f.stop()
				f.strike_off(&"Front")


var _rush_to := Vector3.ZERO   # (where they meet)


func _pick() -> PairString:
	var all := 0.0
	var can := []
	var after_rush := _before != null and _before.beats.any(func(b: PairBeat) -> bool: return b.who == PairBeat.Who.BOTH)
	for s in def.strings:
		if s == null or s.beats.is_empty() or s.weight <= 0.0 or float(_cooling.get(s, -1.0)) > _clock:
			continue
		var w := s.weight * (0.25 if s == _before else 1.0)
		var b := s.beats[0]
		if b.who == PairBeat.Who.BOTH and (apart() < 110.0 or both[0].situation != &"fight" or both[1].situation != &"fight"):
			continue
		if _who(b).any(func(f: Fighter) -> bool: return not _free(f)):
			continue
		if b.who != PairBeat.Who.BOTH and float(_late[_who(b)[0]]) > 0.0:   # (it stands in line behind the other: it stays there)
			continue
		if not seen(_who(b)[0]):   # (rather one that begins with the one you look at, the other after it)
			w *= 0.3
		if _who(b)[0].situation != &"fight":   # (rather the one that's ready: the other one still gets back from its last blow)
			w *= 0.25
		if after_rush and _who(b)[0] == _anchor:   # (they stand in line for a moment: the near one goes on)
			w *= 5.0
		all += w
		can.append([w, s])
	if can.is_empty():
		return null
	var r := both[0].rng.randf() * all
	for c: Array in can:
		r -= c[0]
		if r <= 0.0:
			return c[1]
	return can[-1][1]


func _who(b: PairBeat) -> Array[Fighter]:
	match b.who:
		PairBeat.Who.FIRST:
			return [both[0]]
		PairBeat.Who.SECOND:
			return [both[1]]
		PairBeat.Who.NEAR:
			return [_anchor]
	return [both[0], both[1]]


## Can you see this one (about where you look)?
func seen(f: Fighter) -> bool:
	var t := f.target
	if t == null:
		return true
	var look := _flat(-t.global_basis.z)
	var to := _flat(f.global_position - t.global_position)
	return to.length() < 0.5 or look.length() < 0.01 or rad_to_deg(look.angle_to(to)) < 62.0


# What it does for this beat: another move when you're far off or up high.
func _which(b: PairBeat, f: Fighter) -> StringName:
	if b.far_move != &"":
		var off := f.target.global_position - f.global_position
		var lands := Foresight.lands_in(f.target)
		if _flat(off).length() > def.far_from or (off.y > def.high_from and not (lands > 0.0 and lands < 0.6)):
			return b.far_move
	return b.moves[f.rng.randi() % b.moves.size()] if not b.moves.is_empty() else &""


# The next blow of the string, started so that it lands when it should.
func _next_beat(delta: float) -> void:
	if _striker != null and _striker.falls_in() >= 0.0:
		_last = _clock + _striker.falls_in()
	if _beat >= string_now.beats.size():
		if _clock > _last and _free(both[0]) and _free(both[1]):   # (every blow of it has fallen)
			_string_over()
		return
	var b := string_now.beats[_beat]
	var who := _who(b)
	for f in who:
		if f.situation == &"move" and f.move != null and f.move.id == &"knocked" or f.situation != &"move" and f.situation != &"fight":
			_skip()   # (out of it: the string goes on without this blow)
			return
		if f.situation == &"move" and f.stage != Fighter.Stage.RECOVER:   # (still in its last one)
			return
	if b.who == PairBeat.Who.BOTH:
		_waited += delta
		var near := minf(_flat(both[0].global_position - _you(both[0])).length(), _flat(both[1].global_position - _you(both[1])).length())
		if apart() < 125.0 or near < 3.5:
			if _waited > 1.0:
				_skip()
			return
		if _clock < _last + b.after:
			return
		_beat += 1
		_waited = 0.0
		_rush_to = _you(both[0])
		for f in both:
			f.force_move(b.moves[0] if not b.moves.is_empty() else &"rush")
		_striker = both[0]
		_last = _clock + both[0].falls_in()
		return
	var f := who[0]
	if float(_late[f]) > 0.0:   # (it stands in line behind the other: it stays there)
		return
	var id := _which(b, f)
	var looks := seen(f)
	if not looks and _unseen >= def.unseen_blows:
		_waited += delta
		if _waited > def.waits_for_look:
			_skip()
		return
	var more := 1.0 if looks else def.unseen_winds_up
	var needs := f.takes(id, more)
	var at := maxf(_clock + needs, _last + maxf(b.after if _beat > 0 else 0.0, def.never_closer))
	if b.at_your_landing:
		at = maxf(at, _clock + Foresight.lands_in(f.target))
	if _clock + needs < at - delta * 0.5:
		return
	_beat += 1
	_waited = 0.0
	_strike(f, id, more, looks)


func _strike(f: Fighter, id: StringName, more: float, looks: bool) -> void:
	if not f.force_move(id):
		return
	f.winds_more = more
	_striker = f
	_last = _clock + f.falls_in()
	if not looks:
		_unseen += 1


func _skip() -> void:
	_beat += 1
	_waited = 0.0


func _string_over() -> void:
	_cooling[string_now] = _clock + string_now.cooldown
	var rushed := string_now.beats.any(func(b: PairBeat) -> bool: return b.who == PairBeat.Who.BOTH)
	_before = string_now
	string_now = null
	_rest = 0.05 if rushed else both[0].rng.randf_range(def.rest_min, maxf(def.rest_max, def.rest_min))


# ---------------------------------------------------------------- your parry

## (Fighter) You parried this one, and it would lie open for `time` seconds. True: it doesn't, it's only thrown back.
func parried(f: Fighter, time: float) -> bool:
	var o := other(f)
	if state != Is.FIGHTS or o.health.is_dead:
		return false
	if in_line():
		var you := _you(f)
		var near := f if f.global_position.distance_to(you) <= o.global_position.distance_to(you) else o
		o.knock_down(time)
		if def.through_light and arena != null:
			var from := near.global_position + Vector3.UP * 2.0
			var to := other(near).global_position + Vector3.UP * 2.0
			ThroughLight.show_it(arena, [from, to, to + (to - from).normalized() * 4.0], def.through_time)
		string_now = null
		went_through.emit(near, other(near))
		return false
	var away := _flat(f.global_position - _you(f))
	f.force_move(&"knocked")
	f.drag(away, def.thrown_back)
	threw_back.emit(f)
	return true


## (Fighter) You cut this one without having opened it: the other one doesn't stand and watch.
func scratched(f: Fighter) -> void:
	if state != Is.FIGHTS or def.scratches <= 0:
		return
	var cuts: Array = _cuts[f]
	cuts.append(_clock)
	while not cuts.is_empty() and _clock - float(cuts[0]) > def.scratches_within:
		cuts.pop_front()
	if cuts.size() < def.scratches:
		return
	var o := other(f)
	var id := def.first_answers if o == both[0] else def.second_answers
	if id == &"" or not (o.situation == &"fight" or o.situation == &"move" and o.stage == Fighter.Stage.RECOVER) or _last > _clock:
		return
	cuts.clear()
	var looks := seen(o)
	_strike(o, id, 1.0 if looks else def.unseen_winds_up, looks)


# ---------------------------------------------------------------- the end of the phase

const FORMS := 0.62       ## he walks this far to the right of the way out, she this far to its left (metres)
const HURRIES := 17.0     ## how fast they get to it, metres a second...
const WITHIN := 2.4       ## ...or as fast as it takes to be there in this many seconds
const WALKS := 2.8        ## how fast they walk down it
const JOINS := 0.7        ## seconds before they go, her hand back at his arm

func _leave() -> void:
	state = Is.LEAVES
	string_now = null
	learned = null
	if arena != null:
		arena.last_act = true
	for f in both:
		f.cancel_move()
		f.break_off()
		f.steps_out()
		f._stand_pose()
	_path.clear()
	var w := get_node_or_null(way_out)
	if w != null:
		for m in w.get_children():
			if m is Node3D and m.name == &"Beside":
				_beside_at = (m as Node3D).position
				_beside_at = (w as Node3D).to_global(_beside_at)
			elif m is Node3D:
				_path.append((m as Node3D).global_position)
	_leg = 0
	_steps_t = 0.0
	leaving.emit()
	if _path.size() < 2:
		_be_gone()


# Where one of them walks: beside the way at `p`, going `way`.
func _beside(i: int, p: Vector3, way: Vector3) -> Vector3:
	return p + way.cross(Vector3.UP).normalized() * FORMS * (1.0 if i == 0 else -1.0)


func _go_out(delta: float) -> void:
	_steps_t += delta
	var way := _flat(_path[1] - _path[0]).normalized()
	if _leg == 0:   # (each of them there, down the middle of the hall)
		var there := true
		for i in 2:
			var f := both[i]
			var to := _beside(i, _path[0], way)
			var via := to
			if not _past[i] and _beside_at != Vector3.INF:
				var side := way.cross(Vector3.UP).normalized()
				var off := _beside_at - _path[0]
				via = _beside_at if i == 0 else _beside_at - side * 2.0 * off.dot(side)
				if (f.global_position - via).dot(way) > -0.1 and absf((f.global_position - _path[0]).dot(side)) > absf(off.dot(side)) - 0.8:   # (it's there, or stood behind it already)
					_past[i] = true
					via = to
			var long := _flat(via - f.global_position).length() + (_flat(to - via).length() if via != to else 0.0)
			var fast := maxf(HURRIES, long / maxf(WITHIN - _steps_t, 0.3))
			if (to - f.global_position).length() > 0.05:
				there = false
				_step_to(f, via, fast * delta)
				var on := _flat(via - f.global_position)
				_face(f, on if on.length() > 0.2 else way, delta * 9.0)
			else:
				_face(f, way, delta * 7.0)
		if there:
			_leg = 1
			_steps_t = 0.0
			_hold_hands(true)
			if arena != null and way_out_event != "":
				arena.fire(way_out_event)
			for f in both:   # (they don't look at you any more)
				var r := _rig(f)
				if r != null:
					r.look_turn = 0.0
		return
	if _steps_t < JOINS:
		for f in both:
			_face(f, way, delta * 7.0)
		return
	var end := true
	var walked := (_steps_t - JOINS) * WALKS
	var at := _along(walked)
	if walked < _long():
		end = false
	for i in 2:
		var dir := _flat(at[1])
		_face(both[i], dir, delta * 5.0)
		var to := _beside(i, at[0], dir.normalized())
		both[i].global_position = both[i].global_position.lerp(to, 1.0 - exp(-12.0 * delta))
	if end:
		_be_gone()


func _long() -> float:
	var l := 0.0
	for i in _path.size() - 1:
		l += _path[i].distance_to(_path[i + 1])
	return l


# Where the way is after `d` metres, and which way it goes there.
func _along(d: float) -> Array[Vector3]:
	for i in _path.size() - 1:
		var l := _path[i].distance_to(_path[i + 1])
		if d <= l or i == _path.size() - 2:
			return [_path[i].lerp(_path[i + 1], clampf(d / maxf(l, 0.01), 0.0, 1.0)), (_path[i + 1] - _path[i]).normalized()]
		d -= l
	return [_path[-1], Vector3.FORWARD]


static func _step_to(f: Fighter, to: Vector3, most: float) -> void:
	f.global_position = f.global_position.move_toward(to, most)


static func _face(f: Fighter, way: Vector3, k: float) -> void:
	if _flat(way).length() > 0.01:
		f.rotation.y = lerp_angle(f.rotation.y, atan2(-way.x, -way.z), clampf(k, 0.0, 1.0))


func _be_gone() -> void:
	state = Is.GONE
	for f in both:
		f.visible = false
	gone.emit()
	if arena != null:
		arena.phase_over()
