class_name FighterLegs
extends RefCounted
## What a fighter's legs (or wings) do while it attacks (Fighter.legs, MoveDef.legs): it goes on as between its attacks, circles you, or runs
## past your side with its blow falling as it comes by. Off for a move, its animation's own steps are all it does (Fighter._move_update).
## Past you: it runs at you first, as if nothing was on. Its wind-up (its sound, its light, its pose) only begins once it's just long enough
## for the blow to fall as it gets to you: it takes as long as ever, from wherever it came. Then its line is fixed, past you and on.

const TOO_LONG := 2.5    ## it doesn't start to run past you from where it would take longer than this (seconds)...
const GIVES_UP := 4.0    ## ...and drops it when its wind-up still can't begin after this
const LOOKS_AHEAD := 1.5 ## where you'll be is worked out this far ahead at most (seconds)
const LOOKS_OVER := 0.2  ## where it looks as it runs at you is evened out over this long (seconds): where you'll be changes at every dash and turn of yours, and its body would whip to and fro
const NEAR := 1.0        ## this close to the place it passes you at, its line is fixed, if its blow hasn't fallen by then (metres)
const HURRY_LEAST := 0.6 ## you get away from it as it winds up: the rest of that goes at this share of its speed at least, for the blow to fall right. Never faster than its own
const SLOWEST := 0.35    ## you come at it, or it was close to begin with: it slows its run down to this share of its pace at most
const ROOM := 1.0        ## it wants this much more room beside you than it passes you at (metres)
const SKIMS := 0.6       ## in the air it passes this far over the floor beside you (metres)
const FAR_OUT := 1.5     ## round you: this many times as far off as it circles, it runs up instead

var f: Fighter
var waits := false       ## it runs at you with its wind-up still to come (it isn't attacking yet: Fighter.tell, holds_ticket)
var hurry := 1.0         ## its wind-up goes this many times as fast now (1 or less)
var line := Vector3.INF  ## past you: where it runs to, now that it strikes (INF: it still aims)
var _does := 0           # what they do in this move (MoveDef.legs as it started: the Lab may change it meanwhile)
var _asks := false       # it came on a ticket: it asks for one again as its wind-up begins
var _since := 0.0        # seconds it has been at it
var _side := 0.0         # it comes by on this side of the way it goes: 1 = right, -1 = left, 0 = not chosen yet
var _passes := Vector3.ZERO   # where it comes by you
var _along := Vector3.ZERO    # which way it goes there (flat)
var _looks := Vector3.ZERO    # which way it looks until its line is fixed (flat): _along, evened out
var _done := false       # it ran its line
var _brakes := true      # it stops at the end of it (Stops After, or a wall there)


func _init(of: Fighter) -> void:
	f = of


## It starts this move (Fighter._begin_move).
func begin(m: MoveDef) -> void:
	_does = m.legs
	waits = _does == MoveDef.Legs.PAST_YOU
	_asks = waits and (Fighters.has_ticket(f) or f.asked_turn == Engine.get_physics_frames())
	hurry = 1.0
	line = Vector3.INF
	_since = 0.0
	_side = 0.0
	_along = Vector3.ZERO
	_looks = Vector3.ZERO
	_done = false


## This tick of its move: did its legs do it? (No: its animation's steps, or it stands.)
func go(delta: float) -> bool:
	var m := f.move
	if _does == MoveDef.Legs.STAND or f.flight != null:
		return false
	if _does == MoveDef.Legs.PAST_YOU:
		if waits and not f.target_alive():
			f.break_off()
		elif not _done:
			_run_past(m, delta)
		elif f.stage == Fighter.Stage.RECOVER and not m.stops_after:
			f.goes_on(m.legs_speed, delta)
		else:
			f.hold(delta)
		return true
	if not f.target_alive() or (f.stage == Fighter.Stage.RECOVER and m.stops_after) or f.stepping != Vector2.ZERO:
		return false
	if _does == MoveDef.Legs.ROUND_YOU:
		f.goes_round(f.comes_to(m), m.legs_speed, delta)
	else:
		f.goes_on(m.legs_speed, delta)
	return true


## From here on its animation does it all (Fighter.plant: it strikes one spot, wherever you go).
func stop() -> void:
	_done = true
	hurry = 1.0


## Where it looks while it does that: along its way past you. INF: at you.
func faces() -> Vector3:
	if f.move == null or _does != MoveDef.Legs.PAST_YOU or _along == Vector3.ZERO:
		return Vector3.INF
	return f.global_position + (_along if line != Vector3.INF else _looks) * 10.0


## Is it still on its way past you? Then its move isn't over, however short its animation is.
func runs_on() -> bool:
	return line != Vector3.INF and not _done


# ---------------------------------------------------------------- past you

## Seconds until it's at you, if it started to run past you with `m` now.
func arrives_in(m: MoveDef) -> float:
	return maxf(float(_meets(m)[1]) - _reach(m) / _pace(m), 0.0)


## Seconds its wind-up still waits (Fighter.acts_in).
func waits_for() -> float:
	return maxf(_arrives() - f.time_to_blow(), 0.0) if waits and f.move != null and f.target_alive() else 0.0


func _run_past(m: MoveDef, delta: float) -> void:
	_since += delta
	if line != Vector3.INF:
		_run_on(m, delta)
		return
	if f.target_alive():
		_aim(m)
		_looks = _along if _looks == Vector3.ZERO else _looks.lerp(_along, 1.0 - exp(-delta / LOOKS_OVER))
	var pace := _pace(m)
	var left := f.time_to_blow() * hurry   # (as fast as it winds up anyway)
	var takes := _arrives()
	if waits and takes <= left:   # (now it's just long enough)
		if not _asks or Fighters.take_ticket(f, m):
			waits = false
			f.tell()
		elif takes <= 0.0:   # (it's there, and others are attacking you)
			_since = GIVES_UP
	if waits and _since >= GIVES_UP:
		f.cooling[m.id] = m.cooldown
		f.break_off()
		return
	if not waits and (_blow_fell(m) or f.mover.distance(f, _passes) < NEAR):
		hurry = 1.0
		_fix_line(m)
		_run_on(m, delta)
		return
	if not waits and left > 0.03:
		hurry = clampf(left / maxf(takes, 0.01), HURRY_LEAST, 1.0)
		pace *= clampf(takes / (left / hurry), SLOWEST, 1.0)
	f.goes_to(_passes, pace, delta)


# It strikes; or its shot, or its floor stab, is out.
func _blow_fell(m: MoveDef) -> bool:
	var when := f.timeline(m.id)
	return f.stage == Fighter.Stage.STRIKE or f.time_to(when.acts_at) <= 0.0 or (not when.calls.has(&"strike_on") and f.time_to(when.winds_until) <= 0.0)


# Where it comes by you, and which way it goes there.
func _aim(m: MoveDef) -> void:
	var at: Vector3 = _meets(m)[0]
	var to := at - f.global_position
	to.y = 0.0
	if to.length() > 0.3:
		_along = to.normalized()
	elif _along == Vector3.ZERO:
		_along = f.flat_to_target()
	if _side == 0.0:
		_side = _best_side(m, at)
	_passes = at + _along.cross(Vector3.UP) * _side * m.passes_at
	if f.flies_at() > 0.0:   # (over the floor there: a ramp or a step beside you is higher than where you stand)
		var under := LevelRay.hit(f, f.get_world_3d().direct_space_state, _passes + Vector3.UP * 2.0, _passes + Vector3.DOWN * 0.5)
		_passes.y = maxf(_passes.y, float(under["position"].y) + SKIMS if not under.is_empty() else -INF)


# [where it meets you, in how many seconds]: with you going on as you do now (as far as it aims ahead: FighterDef.aims_ahead).
func _meets(m: MoveDef) -> Array:
	var at := f.target.global_position
	var time := _time_for(m, at, 0.0)
	for i in 4:
		at = f.target.global_position.lerp(Foresight.at(f.target, minf(time, LOOKS_AHEAD)), f.def.aims_ahead)
		time = minf(_time_for(m, at, 0.0), 60.0)
	if f.flies_at() > 0.0:
		at = Foresight.over_floor(f.target, at)
	return [at, time]


# Seconds until what it hits with gets to you.
func _arrives() -> float:
	return _time_for(f.move, _passes, _reach(f.move))


# Seconds it takes to within `short` metres of there (along the ground, or through the air), from the speed it has now.
func _time_for(m: MoveDef, at: Vector3, short: float) -> float:
	var pace := _pace(m)
	var to := at - f.global_position
	var far := f.mover.distance(f, at) - short
	if far <= 0.0:
		return 0.0
	var slower := maxf(pace - maxf(f.velocity.dot(to.normalized()), 0.0), 0.0)
	return far / pace + minf(slower * slower / (2.0 * f.mover.picks_up() * pace), 1.0)


func _pace(m: MoveDef) -> float:
	return maxf(f.top_speed(f.def.walk_speed) * m.legs_speed, 0.5)


# Its first blow: what it hits with (null: it only shoots).
func _blade(m: MoveDef) -> HitShape:
	return f.hit_shape(m.hits[0].shape) if not m.hits.is_empty() and m.hits[0] != null else null


# Where that is, seen from it.
func _blade_at(hs: HitShape) -> Vector3:
	return f.global_basis.inverse() * (hs.global_position - f.global_position)


# How far ahead of it its first blow reaches, metres.
func _reach(m: MoveDef) -> float:
	var hs := _blade(m)
	return clampf(-_blade_at(hs).z + hs.reach() * 0.5, 0.0, 6.0) if hs != null else 0.0


# What it hits with is to one side of it: you have to be on that side. Else the side with room; both have it: either.
func _best_side(m: MoveDef, at: Vector3) -> float:
	var hs := _blade(m)
	var off := _blade_at(hs).x if hs != null else 0.0
	var side := -signf(off) if absf(off) > 0.5 else (1.0 if f.rng.randf() < 0.5 else -1.0)
	return side if _has_room(m, at, side) or not _has_room(m, at, -side) else -side


func _has_room(m: MoveDef, at: Vector3, side: float) -> bool:
	var chest := at + Vector3.UP * 0.9
	return not LevelRay.blocked(f, f.get_world_3d().direct_space_state, chest, chest + _along.cross(Vector3.UP) * side * (m.passes_at + ROOM))


# It strikes: from here on it only goes straight, past you and on, up to a wall.
func _fix_line(m: MoveDef) -> void:
	var to := _passes - f.global_position
	to.y = 0.0
	if to.length() > NEAR:
		_along = to.normalized()
	var up := Vector3.UP * 0.9
	var on := _along * m.runs_on
	var wall := LevelRay.hit(f, f.get_world_3d().direct_space_state, _passes + up, _passes + up + on)
	if not wall.is_empty():
		on = _along * maxf((wall["position"] as Vector3).distance_to(_passes + up) - 1.0, 0.0)
	_brakes = m.stops_after or not wall.is_empty()
	line = _passes + on + Vector3.UP * minf(f.flies_at(), on.length() * 0.5)   # (a flyer goes up again)
	_since = 0.0


func _run_on(m: MoveDef, delta: float) -> void:
	var left := ((line - f.global_position) * Vector3(1, 0, 1)).dot(_along)
	var pace := _pace(m)
	if left < 0.5 or _since > (line.distance_to(_passes) + 10.0) / pace + 1.0:   # (there, or something keeps it)
		_done = true
		f.hold(delta)
		return
	if _brakes:
		pace = minf(pace, sqrt(2.0 * f.mover.picks_up() * left))   # (slower as it gets there: not over it)
	var by := (_passes - f.global_position) * Vector3(1, 0, 1)
	f.goes_to(line if by.dot(_along) < 0.5 else _passes + _along * 2.0, pace, delta)
