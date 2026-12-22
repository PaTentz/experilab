class_name PairStrings
extends RefCounted
## What the two of a Pair strike with: which of their strings (PairString) comes next, and each blow of it started so that it falls when it
## should, one after the other. The Pair asks it every tick they fight (goes_on).

const RUSHES_FROM := 125.0   ## they run past each other from this far apart...
const RUSH_ROOM := 3.5       ## ...with neither nearer to you than this (metres)
const RUSH_WAITS := 1.0      ## they wait this long for that, or it doesn't come (seconds)

var now: PairString          ## the string they're in (null: between two)
var rushed_at := -100.0      ## when they last ran past each other

var _pair: Pair
var _rest := 0.6             # (seconds until the next string)
var _unseen := 0             # (blows of this one so far from where you couldn't see)
var _beat := 0               # (the next blow of it)
var _waited := 0.0           # (seconds that blow has been held up)
var _cooling := {}           # string -> until when
var _before: PairString
var _rush_to := Vector3.ZERO   # (where they meet as they run past each other)


func _init(pair: Pair) -> void:
	_pair = pair


## One tick: the next string, when it's time, or the next blow of this one.
func goes_on(delta: float) -> void:
	if now == null:
		_rest -= delta
		if _rest > 0.0 or not _pair.may_begin():
			return
		now = _pick()
		if now == null:
			_rest = 0.2
			return
		_beat = 0
		_unseen = 0
		_waited = 0.0
		_pair.string_began.emit(now)
	if not _pair.answering():
		_next_beat(delta)


## This string is over, however far it got (they're open, or they go).
func drop() -> void:
	now = null


## The next one comes no sooner than this many seconds from now.
func rest_for(seconds: float) -> void:
	_rest = seconds


## A blow just began where you can't see it.
func struck_unseen() -> void:
	_unseen += 1


## The two of them ran past each other: a little further, and they stand.
func stop_rush() -> void:
	for f in _pair.both:
		if f.move != null and f.move.id == &"rush" and f.stage == Fighter.Stage.STRIKE and f.stepping.x > 0.0:
			rushed_at = _pair.clock
			var past := Pair.flat(f.global_position - _rush_to)
			if past.dot(-f.global_basis.z) > _pair.def.rush_past:
				f.stop()
				f.strike_off(&"Front")


# ---------------------------------------------------------------- the next string

func _pick() -> PairString:
	var all := 0.0
	var can := []
	for s in _pair.def.strings:
		var w := _weight(s)
		if w > 0.0:
			all += w
			can.append([w, s])
	if can.is_empty():
		return null
	var r := _pair.both[0].rng.randf() * all
	for c: Array in can:
		r -= c[0]
		if r <= 0.0:
			return c[1]
	return can[-1][1]


# How likely this one is now. 0 = it can't come.
func _weight(s: PairString) -> float:
	if s == null or s.beats.is_empty() or s.weight <= 0.0 or float(_cooling.get(s, -1.0)) > _pair.clock:
		return 0.0
	var both := _pair.both
	var b := s.beats[0]
	var who := who_does(b)
	var together := b.who == PairBeat.Who.BOTH
	if together and (_pair.apart() < Pair.BEHIND or both[0].situation != &"fight" or both[1].situation != &"fight"):
		return 0.0
	if who.any(func(f: Fighter) -> bool: return not Pair.can_strike(f)):
		return 0.0
	if not together and _pair.keeps_in_line(who[0]):   # (it stands in line behind the other: it stays there)
		return 0.0
	var w := s.weight * (0.25 if s == _before else 1.0)
	if not _pair.seen(who[0]):   # (rather one that begins with the one you look at, the other after it)
		w *= 0.3
	if who[0].situation != &"fight":   # (rather the one that's ready: the other one still gets back from its last blow)
		w *= 0.25
	if _before != null and _rushes(_before) and who[0] == _pair.near_one:   # (they stand in line for a moment: the near one goes on)
		w *= 5.0
	return w


static func _rushes(s: PairString) -> bool:
	return s.beats.any(func(b: PairBeat) -> bool: return b.who == PairBeat.Who.BOTH)


func _over() -> void:
	_cooling[now] = _pair.clock + now.cooldown
	var def := _pair.def
	_rest = 0.05 if _rushes(now) else _pair.both[0].rng.randf_range(def.rest_min, maxf(def.rest_max, def.rest_min))
	_before = now
	now = null


# ---------------------------------------------------------------- its blows

## Who does this blow.
func who_does(b: PairBeat) -> Array[Fighter]:
	match b.who:
		PairBeat.Who.FIRST:
			return [_pair.both[0]]
		PairBeat.Who.SECOND:
			return [_pair.both[1]]
		PairBeat.Who.NEAR:
			return [_pair.near_one]
	return [_pair.both[0], _pair.both[1]]


## Every move this blow can be.
func moves_of(b: PairBeat) -> Array[StringName]:
	if b.who == PairBeat.Who.BOTH:
		return [_together(b)]
	var out := b.moves.duplicate()
	if b.far_move != &"":
		out.append(b.far_move)
	return out


# What both do at once: they run past each other, unless it says another move.
static func _together(b: PairBeat) -> StringName:
	return b.moves[0] if not b.moves.is_empty() else &"rush"


# What it does for this blow: another move when you're far off or up high.
func _which(b: PairBeat, f: Fighter) -> StringName:
	if b.far_move != &"":
		var off := f.target.global_position - f.global_position
		var lands := Foresight.lands_in(f.target)
		if Pair.flat(off).length() > _pair.def.far_from or (off.y > _pair.def.high_from and not (lands > 0.0 and lands < 0.6)):
			return b.far_move
	return b.moves[f.rng.randi() % b.moves.size()] if not b.moves.is_empty() else &""


# The next blow of the string, when it's time for it.
func _next_beat(delta: float) -> void:
	_pair.keep_last()
	if _beat >= now.beats.size():
		if _pair.clock > _pair.last_falls and Pair.can_strike(_pair.both[0]) and Pair.can_strike(_pair.both[1]):   # (every blow of it has fallen)
			_over()
		return
	var b := now.beats[_beat]
	var who := who_does(b)
	for f in who:
		if f.situation == &"move" and f.move != null and f.move.id == &"knocked" or f.situation != &"move" and f.situation != &"fight":
			_on_to_next()   # (out of it: the string goes on without this blow)
			return
		if f.situation == &"move" and f.stage != Fighter.Stage.RECOVER:   # (still in its last one)
			return
	if b.who == PairBeat.Who.BOTH:
		_rush(b, delta)
	else:
		_blow(b, who[0], delta)


func _on_to_next() -> void:
	_beat += 1
	_waited = 0.0


# Both at once: they run past each other, through where you are.
func _rush(b: PairBeat, delta: float) -> void:
	_waited += delta
	if _pair.apart() < RUSHES_FROM or _pair.nearest() < RUSH_ROOM:
		if _waited > RUSH_WAITS:
			_on_to_next()
		return
	if _pair.clock < _pair.last_falls + b.after:
		return
	_on_to_next()
	_rush_to = _pair.you_for(_pair.both[0])
	_pair.strike_together(_together(b))


# One blow of one of them, started so that it falls when it should.
func _blow(b: PairBeat, f: Fighter, delta: float) -> void:
	var def := _pair.def
	var clock := _pair.clock
	if _pair.keeps_in_line(f):   # (it stands in line behind the other: it stays there)
		return
	var id := _which(b, f)
	var looks := _pair.seen(f)
	if not looks and _unseen >= def.unseen_blows:
		_waited += delta
		if _waited > def.waits_for_look:
			_on_to_next()
		return
	var more := 1.0 if looks else def.unseen_winds_up
	var needs := f.takes(id, more)
	var at := maxf(clock + needs, _pair.last_falls + maxf(b.after if _beat > 0 else 0.0, def.never_closer))
	if b.at_your_landing:
		at = maxf(at, clock + Foresight.lands_in(f.target))
	if clock + needs < at - delta * 0.5:
		return
	_on_to_next()
	_pair.strike(f, id, more, looks)
