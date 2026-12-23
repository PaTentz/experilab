class_name FighterAim
extends RefCounted
## Where a fighter looks and aims (Fighter.aim): it turns to you with its weight (FighterDef.turn_ease), and aims an attack at where you'll
## be as its blow falls (FighterDef.aims_ahead; Foresight says where that is).

const CLOSES := 18.0            ## turning with weight: of what it's still off, it closes this many times that in a second
const GOES_ROUND_OVER := 0.12   ## ...and how you go round it is evened out over this long (seconds)
const LOOKS_AHEAD := 1.5        ## an attack is aimed no further ahead than this (seconds)
const MEETS_WITHIN := 2.5       ## a charge looks this far ahead at most (seconds)
const AHEAD_MOVES := 9.0        ## the point it turns to moves over you no faster than this, m/s for every metre you're off: keep running and it's exact, a dash hardly turns it

var f: Fighter
var _wanted := 0.0       # where it wanted to face, the tick it last turned
var _goes_round := 0.0   # how fast you go round it, evened out (radians a second)
var _turning := 0.0      # how fast it turns now (radians a second)
var _turned_at := -10    # the tick it last turned
var _ahead_of_you := Vector3.ZERO   # how far ahead of you the point is it turns to
var _ahead_tick := -10


func _init(of: Fighter) -> void:
	f = of


# ---------------------------------------------------------------- turning

## It turns to you, or to `there`.
func turn_to(deg_per_s: float, delta: float, there := Vector3.INF) -> void:
	if f.target == null or deg_per_s <= 0.0:
		return
	var d := f.flat_to_target()
	if there != Vector3.INF:
		var to := there - f.global_position
		to.y = 0.0
		if to.length() > 0.5:
			d = to.normalized()
	turn_round(atan2(-d.x, -d.z), deg_per_s, delta)


## Its body round to `want` (radians), at most this fast, with its weight (FighterDef.turn_ease).
func turn_round(want: float, deg_per_s: float, delta: float) -> void:
	var most := deg_to_rad(deg_per_s * f.pace())
	var weight := f.def.turn_ease
	var faces := f.rotation.y
	if weight <= 0.0 or delta <= 0.0:
		f.rotation.y = rotate_toward(faces, want, most * delta)
		return
	# With weight: it goes along with you (how fast you go round it, evened out), and closes what's left as fast as it can
	# still stop from. It doesn't answer every little change of where you're heading: that's a shiver.
	var off := angle_difference(faces, want)
	var gain := most / weight
	var tick := Engine.get_physics_frames()
	if tick - _turned_at > 1:
		_turning = 0.0
		_goes_round = 0.0
	else:
		_goes_round = lerpf(_goes_round, clampf(angle_difference(_wanted, want) / delta, -most, most), 1.0 - exp(-delta / GOES_ROUND_OVER))
	_wanted = want
	var go := clampf(_goes_round + signf(off) * minf(sqrt(gain * absf(off)), absf(off) * CLOSES), -most, most)
	_turning = move_toward(_turning, go, gain * delta)
	_turned_at = tick
	f.rotation.y = wrapf(faces + _turning * delta, -PI, PI)


## Did it turn with its weight this tick already?
func has_turned() -> bool:
	return _turned_at == Engine.get_physics_frames()


# ---------------------------------------------------------------- aiming

## Where the move it's doing is aimed: at you, or where you'll be as it gets to you.
func point() -> Vector3:
	if f.target == null or not is_instance_valid(f.target):   # (nobody there any more)
		return f.global_position - f.global_basis.z
	return point_of(f.move, f.acts_in()) if f.def.aims_ahead > 0.0 and f.move != null else f.target.global_position


## The same, for its body to turn to: how far ahead of you that is, without its jumps. A dash looks as if you'd go on like that
## for half a second: the point jumps right round it and back, and it would turn after it.
func point_to_face(delta: float) -> Vector3:
	var at := point()
	if f.def.turn_ease <= 0.0 or f.target == null or not is_instance_valid(f.target) \
			or (f.move != null and (f.move.times_to_landing or charges_at(f.move) > 0.0)):   # (a charge, a cut at your landing: they have to be exact)
		return at
	var ahead := at - f.target.global_position
	_ahead_of_you = ahead if Engine.get_physics_frames() - _ahead_tick > 1 else _ahead_of_you.move_toward(ahead, maxf(f.distance(), 1.0) * AHEAD_MOVES * delta)
	_ahead_tick = Engine.get_physics_frames()
	return f.target.global_position + _ahead_of_you


## Where `m` is aimed if its blow falls in `soon` seconds.
func point_of(m: MoveDef, soon: float) -> Vector3:
	var fast := charges_at(m)
	var to := Vector3.INF
	if fast > 0.0:
		to = Foresight.meet(f, f.target, f.top_speed(fast), 0.1, MEETS_WITHIN, soon)
	if to == Vector3.INF:
		to = Foresight.at(f.target, minf(soon, LOOKS_AHEAD))
	return f.target.global_position.lerp(to, f.def.aims_ahead)


## How far off, and how far round, you'll be when `m` strikes ([metres, degrees]: MovePicker).
func when_it_lands(m: MoveDef) -> Array:
	var when := f.timeline(m.id)
	var soon := f.seconds_of(m, 0.0, when.acts_at)
	var at := point_of(m, soon)
	var flat := Vector3(at.x - f.global_position.x, 0.0, at.z - f.global_position.z)
	var fwd := -f.global_basis.z
	fwd.y = 0.0
	var off := f.mover.distance(f, at)
	var runs_for := soon - when.leap_time / maxf(f.attack_pace(), 0.05)   # (what it makes up on the run, not quite all of it)
	off = maxf(off - f.top_speed(f.def.walk_speed) * m.keeps_coming * runs_for * 0.85, minf(off, f.comes_to(m) if m.keeps_coming > 0.0 else 0.0))
	return [off, rad_to_deg(fwd.normalized().angle_to(flat)) if flat.length() > 0.01 else 0.0]


## How fast `m` runs at you while it strikes; 0 = it's no charge (no long run in it, or one no faster than it walks).
func charges_at(m: MoveDef) -> float:
	var fast := f.timeline(m.id).runs_at
	return fast if fast > f.def.walk_speed else 0.0
