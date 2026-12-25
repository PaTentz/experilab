class_name BackbreakerMover
extends Mover
## How Backbreaker gets around: rolled up into a hoop it goes far off, to a place it sees you from, and stands up into a bow there. It shoots once and rolls on: never
## twice from the same place. Come too near and it rolls away. Its own bone, sent back, carries it to the wall behind it and nails it there.

@export_group("Rolling")
## How fast it rolls, metres per second. More = you only catch it with a dash, or as it curls up.
@export_range(1.0, 60.0, 0.5) var rolls := 20.0
## How fast it gets up to speed and stops, metres per second per second. Less = it starts slowly: easier to catch.
@export_range(1.0, 200.0, 1.0) var accel := 34.0
## How fast it can turn as it rolls, degrees per second. Less = wider curves.
@export_range(10.0, 1080.0, 10.0) var turns := 170.0
## Seconds it needs to curl up before it rolls. More = more time to get to it.
@export_range(0.05, 3.0, 0.01) var gathers := 0.34
## Seconds it wobbles and opens up into a bow again before it can shoot.
@export_range(0.05, 3.0, 0.01) var settles := 0.5

@export_group("Where it stands")
## It goes at least this far from you, metres.
@export_range(5.0, 80.0, 0.5) var near := 20.0
## ...and at most this far. More = its bone is longer on its way.
@export_range(5.0, 120.0, 0.5) var far := 30.0
## You this near, and it rolls away instead of shooting, metres. 0 = it never runs from you.
@export_range(0.0, 30.0, 0.5) var too_near := 8.0
## How far ahead of you it looks for its next place, in seconds of your running (less when it gets there sooner). 0 = round where you are now: run on, and you lose it.
@export_range(0.0, 6.0, 0.1) var ahead := 2.6
## Its next place is at least this far from the last one, metres (less when there's no room). More = it keeps you looking round for it.
@export_range(0.0, 60.0, 0.5) var other_place := 13.0
## Seconds it waits without seeing you before it looks for another place.
@export_range(0.1, 10.0, 0.1) var blind_for := 0.7

@export_group("Its ribs")
## How many bones it can shoot before it has to grow new ones. You can count them in its chest: there is room for 6.
@export_range(1, 6) var most_ribs := 6
## Seconds it stands still and grows them all back. More = a longer rest, and time to get to it.
@export_range(0.1, 20.0, 0.1) var grows_for := 2.8
## The sound of one coming out.
@export var grow_sound: SoundDef

@export_group("Nailed")
## A wall this near behind it, metres, and the bone you send back carries it there. None: it's nailed to the floor.
@export_range(0.0, 80.0, 1.0) var carries := 25.0
## How fast the bone carries it there, metres per second.
@export_range(5.0, 200.0, 1.0) var carry_speed := 58.0
## How high up the wall the bone goes in, metres over the floor (lower when the wall is). More = its legs kick in the air; less = its chest and head are easier to reach.
@export_range(1.0, 10.0, 0.1) var hangs_at := 8.4
## The sound of the bone going into the wall with it.
@export var nail_sound: SoundDef
## The sound of it tearing itself off.
@export var tear_sound: SoundDef

enum Is { STANDS, GATHERS, ROLLS, OPENS, GROWS, FLIES, NAILED }

const TRIES := 14          # places it looks at while it curls up
const FROM_WALLS := 1.25   # it stands this far from walls (metres, times its size)
const LIES := 1.06         # it lies this far across, to each side (metres, times its size)
const HOOP := 1.96         # rolled up it's this high (metres, times its size)
const STRING := 0.74       # its bone leaves its string this high (metres, times its size)
const AT_MOST := 5.0       # it never rolls longer than this (seconds)
const STAYS := 1.4         # nowhere to go: it stays where it is that long before it looks again (seconds)
const SLIDES := 5.0        # nailed to the floor it's thrown this far first (metres)

var state := Is.STANDS
var heading := 0.0             ## which way it rolls (radians, the world's)
var ribs := 6                  ## bones it has left to shoot
var left := 0.0                ## metres it still has to roll
var pin := Vector3.ZERO        ## where the bone holds it (the world's)
var pin_way := Vector3.BACK    ## the way that bone went
var on_wall := false           ## it's nailed to a wall (else to the floor)
var nav := NavPath.new()
var _in := 0.0                 # seconds left of what it does
var _moves_on := false         # it has shot from here: it goes somewhere else
var _blind := 0.0
var _stays := 0.0
var _last := Vector3.ZERO      # where it stood when it curled up
var _goal := Vector3.ZERO
var _best := -INF
var _tries := 0
var _still := 0.0
var _room := 0.0           # (how much room over it its paths are for)
var _fast := 0.0
var _from := Vector3.ZERO      # carried: from here to there
var _to := Vector3.ZERO
var _pin_from := Vector3.ZERO
var _pin_to := Vector3.ZERO
var _went := 0.0


func _ready() -> void:
	ribs = most_ribs
	var f := get_parent() as Fighter
	if f != null:
		f.shot_fired.connect(func(_v: VolleyDef) -> void:
			if f.strings == null:   # (online, a friend's: shows() says how many it has)
				ribs = maxi(ribs - 1, 0)
			_moves_on = true)
		f.hit_taken.connect(_sent_back.bind(f))


func lab_needs() -> Dictionary:
	return {"hangs_at": {"carries": [LabKnobs.SOME]}}


# Online, one a friend's game runs: it does as they say (shows), and works out the rest of that here.
func _physics_process(delta: float) -> void:
	var f := get_parent() as Fighter
	if f == null or f.strings == null or f.health.is_dead:
		return
	match state:
		Is.ROLLS:
			if Vector2(f.velocity.x, f.velocity.z).length() > 1.0:
				heading = atan2(-f.velocity.x, -f.velocity.z)
		Is.GROWS:
			_in = maxf(_in - delta, 0.0)
		Is.FLIES:
			_went += carry_speed * delta / maxf(_pin_from.distance_to(_pin_to), 1.0)
			pin = _pin_at(minf(_went, 1.0))


## (Online, for the friends' games: FighterStrings) What it does, how many ribs it has, which way it curls up, where the bone nails it, and the floor it comes down to there.
func tells() -> Array:
	return [state, ribs, snappedf(heading, 0.05) if state == Is.GATHERS else 0.0, on_wall, Transform3D(Basis.IDENTITY, _pin_from), Transform3D(Basis.looking_at(pin_way), _pin_to), Transform3D(Basis.IDENTITY, _to)]


func shows(what: Array) -> void:
	if not NetLink.fits(what, [TYPE_INT, TYPE_INT, NetLink.NUMBER, TYPE_BOOL, TYPE_TRANSFORM3D, TYPE_TRANSFORM3D, TYPE_TRANSFORM3D]) or not what.slice(4).all(func(at: Transform3D) -> bool: return at.is_finite()):
		return
	var was := state
	var had := ribs
	state = clampi(what[0], 0, Is.NAILED) as Is
	ribs = clampi(what[1], 0, 6)
	on_wall = what[3]
	_pin_from = (what[4] as Transform3D).origin
	_pin_to = (what[5] as Transform3D).origin
	pin_way = -(what[5] as Transform3D).basis.z
	_to = (what[6] as Transform3D).origin
	_from = _pin_from - Vector3.UP * _bone_up()   # (it can become yours as it flies)
	var over := (get_parent() as Node3D).global_position + Vector3.UP * 0.7
	match state:
		Is.GATHERS:
			heading = float(what[2])
		Is.GROWS:
			if was != state or ribs != had:
				_in = _one_rib()
			if was == state and ribs > had:
				Sfx.play_def(grow_sound, over, 1.0, 0.85 + 0.08 * ribs)
		Is.FLIES:
			if was != state:
				_went = 0.0
				pin = _pin_from
		Is.NAILED:
			if was != state:
				_is_nailed()
		Is.STANDS:
			if was == Is.NAILED:
				Sfx.play_def(tear_sound, pin)


func drive(f: Fighter, _goal_: Vector3, _speed: float, delta: float) -> void:
	_go(f, delta)


func hold(f: Fighter, delta: float) -> void:
	_go(f, delta)


## Can it shoot: standing, seeing you, with a bone left, and not from where it shot last?
func settled(_f: Fighter) -> bool:
	return state == Is.STANDS and not _moves_on and ribs > 0


# Does it see you from its string? (Its head is higher: over a low wall its bone would only hit that.)
func _has_you(f: Fighter, you: Node3D) -> bool:
	return f.sees(you) and not LevelRay.blocked(f, f.get_world_3d().direct_space_state, f.global_position + Vector3.UP * STRING * f.size, you.global_position + Vector3.UP * 1.2)


func allows(f: Fighter, m: MoveDef) -> bool:
	return super(f, m) and (m.volleys.is_empty() or f.target == null or not is_instance_valid(f.target) or _has_you(f, f.target))


func leave(_f: Fighter) -> void:
	_moves_on = true


func placed(_f: Fighter) -> void:
	state = Is.STANDS
	_moves_on = false
	_fast = 0.0
	nav.reset()


func picks_up() -> float:
	return accel


func airborne(f: Fighter) -> bool:
	return state != Is.FLIES and state != Is.NAILED and super(f)


## How far out its next rib is, growing back (0..1).
func next_rib() -> float:
	return 1.0 - clampf(_in / _one_rib(), 0.0, 1.0) if state == Is.GROWS else 0.0


func _one_rib() -> float:
	return grows_for / maxi(most_ribs, 1)


func _go(f: Fighter, delta: float) -> void:
	var room := snappedf(HOOP * f.size, 0.25)
	if not nav.own_map.is_valid() or (room != _room and state == Is.GATHERS):   # (asked for before it ever rolls: it takes a moment to make)
		_room = room
		nav.own_map = LevelNav.map_with_room(f, room)
	match state:
		Is.FLIES:
			_fly(f, delta)
			return
		Is.NAILED:
			_stay_nailed(f, delta)
			return
	if f.is_down() or f.health.is_dead or f.situation == &"held":
		state = Is.STANDS
		_stop(f, delta)
		return
	match state:
		Is.STANDS:
			_stop(f, delta)
			if ribs <= 0 and not _moves_on:   # (knocked over with none left: it grows them here)
				_grows()
			else:
				_look_around(f, delta)
		Is.GATHERS:
			_stop(f, delta)
			if _tries < TRIES:
				_tries += 1
				_try_a_place(f)
			_in -= delta
			if _in <= 0.0:
				_roll_off(f)
		Is.ROLLS:
			_roll(f, delta)
		Is.OPENS:
			_stop(f, delta)
			_in -= delta
			if _in <= 0.0:
				state = Is.STANDS
				if ribs <= 0:
					_grows()
		Is.GROWS:
			_stop(f, delta)
			_in -= delta
			if _in <= 0.0:
				ribs += 1
				_in = _one_rib()
				Sfx.play_def(grow_sound, f.global_position + Vector3.UP * 0.7, 1.0, 0.85 + 0.08 * ribs)
				if ribs >= most_ribs:
					ribs = most_ribs
					state = Is.STANDS


func _grows() -> void:
	state = Is.GROWS
	_in = _one_rib()


# It stops hard, and falls if there's nothing under it.
func _stop(f: Fighter, delta: float) -> void:
	_fast = move_toward(_fast, 0.0, accel * 1.6 * delta)
	f.velocity.x = -sin(heading) * _fast
	f.velocity.z = -cos(heading) * _fast
	fall(f, delta)


# ---------------------------------------------------------------- rolling

# Standing in a fight: does it have to go? You're too near, it shot from here, or it can't see you from here.
func _look_around(f: Fighter, delta: float) -> void:
	_stays = maxf(_stays - delta, 0.0)
	var you := f.target
	if f.situation != &"fight" or you == null or not is_instance_valid(you):
		_blind = 0.0
		return
	_blind = 0.0 if _has_you(f, you) else _blind + delta
	var gap := distance(f, you.global_position)
	if _stays > 0.0:
		return
	if _moves_on or gap < too_near or _blind > blind_for or gap > far + 14.0:
		state = Is.GATHERS
		_in = gathers
		_moves_on = false
		_blind = 0.0
		_best = -INF
		_tries = 0
		_goal = f.global_position
		_last = f.global_position
		heading = f.global_rotation.y + PI * 0.5 * (1.0 if f.rng.randf() < 0.5 else -1.0)


# One place somewhere round you: as far as it likes, seen from where you'll be, with a floor, away from here, and best with a straight way there.
func _try_a_place(f: Fighter) -> void:
	var you := f.target
	if you == null or not is_instance_valid(you):
		return
	var space := f.get_world_3d().direct_space_state
	var here := you.global_position + Vector3.UP * 1.2
	var eye := _where_you_get(f, you, here, space)
	var from := f.global_position - eye
	var now := atan2(from.x, from.z)
	var wide := deg_to_rad(70.0 if f.global_position.distance_to(here) < too_near + 2.0 else 125.0)
	var a := now + f.rng.randf_range(-wide, wide)
	var way := Vector3(sin(a), 0, cos(a))
	var want := f.rng.randf_range(near, maxf(far, near))
	var wall := LevelRay.hit(f, space, eye, eye + way * (want + FROM_WALLS * f.size))
	var gets := want if wall.is_empty() else eye.distance_to(wall["position"]) - FROM_WALLS * f.size
	if gets < 4.0:
		return
	var over := eye + way * gets
	var under := LevelRay.hit(f, space, over, over + Vector3.DOWN * 40.0)
	if under.is_empty() or (under["normal"] as Vector3).y < 0.8:
		return
	var at: Vector3 = under["position"]
	var up := Vector3.UP * 1.0
	if LevelRay.blocked(f, space, at + up, eye) or LevelRay.blocked(f, space, at + up, at + Vector3.UP * HOOP * f.size) or not nav.gets_to(at):   # (no sight of you, no room over it, or no way for one this big)
		return
	var good := f.rng.randf() * 2.0 - absf(gets - clampf(gets, near, far)) * 0.6
	var goes := f.global_position.distance_to(at)
	good -= maxf(goes - 34.0, 0.0) * 0.3   # (a long way: you'd be gone)
	if _last.distance_to(at) < other_place:
		good -= 6.0 + (other_place - _last.distance_to(at)) * 0.5
	if LevelRay.blocked(f, space, f.global_position + up, at + up):
		good -= 4.0
	var me := Vector2(here.x, here.z)
	var past := Geometry2D.get_closest_point_to_segment(me, Vector2(f.global_position.x, f.global_position.z), Vector2(at.x, at.z))
	if past.distance_to(me) < minf(too_near, distance(f, here) - 0.5):   # (never by you)
		good -= 8.0
	var beside := way.cross(Vector3.UP) * LIES * f.size
	for s: float in [1.0, -1.0]:   # (room to lie across)
		if LevelRay.blocked(f, space, at + up, at + up + beside * s):
			good -= 3.0
	if Fighters.any_near(at, f.def.spread, func(o: Fighter) -> bool: return o != f):   # (nor on top of another one)
		good -= 5.0
	if good > _best:
		_best = good
		_goal = at


# Where you'll be as it stands there (as high as `here`), running on as you do now; no further than the next wall.
func _where_you_get(f: Fighter, you: Node3D, here: Vector3, space: PhysicsDirectSpaceState3D) -> Vector3:
	var runs := (you as CharacterBody3D).velocity * Vector3(1, 0, 1) if you is CharacterBody3D else Vector3.ZERO
	var on := runs * minf(ahead, gathers + distance(f, here) / maxf(rolls, 1.0) * 0.7 + settles + 1.2)
	if on.length() < 1.0:
		return here
	var wall := LevelRay.hit(f, space, here, here + on)
	return here + on if wall.is_empty() else (wall["position"] as Vector3) - on.normalized() * minf(1.0, here.distance_to(wall["position"]))


func _roll_off(f: Fighter) -> void:
	var to := _goal - f.global_position
	if _best == -INF or Vector2(to.x, to.z).length() < 2.0:   # (nowhere to go: it stays, and shoots from here)
		state = Is.OPENS
		_in = settles
		_stays = STAYS
		return
	state = Is.ROLLS
	_in = AT_MOST
	_still = 0.0
	nav.reset()
	left = to.length()
	var straight := atan2(-to.x, -to.z)
	heading = straight + deg_to_rad(38.0) * (1.0 if f.rng.randf() < 0.5 else -1.0)   # (it sets off in a curve)
	if LevelRay.blocked(f, f.get_world_3d().direct_space_state, f.global_position + Vector3.UP, f.global_position + Vector3.UP + Vector3(-sin(heading), 0, -cos(heading)) * 5.0):
		heading = straight


# On its way, and you've gone somewhere else meanwhile: it looks for a better place, one each tick.
func _think_again(f: Fighter) -> void:
	var you := f.target
	if left < 6.0 or _in < 1.0 or you == null or not is_instance_valid(you):
		return
	var space := f.get_world_3d().direct_space_state
	var where := _where_you_get(f, you, you.global_position + Vector3.UP * 1.2, space)
	var gap := Vector2(_goal.x - where.x, _goal.z - where.z).length()
	if gap < far + 4.0 and gap > too_near and not LevelRay.blocked(f, space, _goal + Vector3.UP, where):   # (it's still a good one)
		return
	var was := _goal
	_best = -4.0
	_try_a_place(f)
	if _goal != was:
		nav.reset()
	elif _good_here(f, you, space):   # (you're too quick for its plans: here will do)
		_goal = f.global_position + Vector3(-sin(heading), 0, -cos(heading)) * minf(_fast * _fast / (2.0 * accel), 4.0)
		nav.reset()


# Could it shoot from right here: well away from where it was, seeing you, not too near, with room to lie across?
func _good_here(f: Fighter, you: Node3D, space: PhysicsDirectSpaceState3D) -> bool:
	var at := f.global_position
	var gap := distance(f, you.global_position)
	if at.distance_to(_last) < other_place or gap < near * 0.6 or gap > far + 8.0 or not _has_you(f, you):
		return false
	var beside := (you.global_position - at).cross(Vector3.UP).normalized() * LIES * f.size
	return not LevelRay.blocked(f, space, at + Vector3.UP, at + Vector3.UP * HOOP * f.size) and not LevelRay.blocked(f, space, at + Vector3.UP, at + Vector3.UP + beside) and not LevelRay.blocked(f, space, at + Vector3.UP, at + Vector3.UP - beside)


func _roll(f: Fighter, delta: float) -> void:
	_in -= delta
	_think_again(f)
	var step := nav.next(f, _goal, delta)
	if nav.leap:   # (the way goes over a jump it can't take)
		step = _goal
	elif not nav.detour:   # (its way may end before that: as near as it gets, never under what it doesn't fit under)
		_goal = step
	var to := step - f.global_position
	if nav.detour and Vector2(to.x, to.z).length() < 3.0 and Vector2(-sin(heading), -cos(heading)).dot(Vector2(to.x, to.z).normalized()) < 0.3:   # (or it goes round it for good)
		nav.went_by()
	var all := _goal - f.global_position
	left = Vector2(to.x, to.z).length() + Vector2(_goal.x - step.x, _goal.z - step.z).length()
	var want := atan2(-to.x, -to.z)
	var off := absf(angle_difference(heading, want))
	heading = rotate_toward(heading, want, deg_to_rad(turns) * delta * (1.0 if left > 6.0 else 2.5))
	var fast := minf(f.top_speed(rolls), sqrt(2.0 * accel * maxf(left - 0.4, 0.0)) + 1.0) * clampf(cos(off * 0.8), 0.3, 1.0) * Liquid.wade_mult(f.global_position, f)
	_fast = move_toward(_fast, fast, accel * delta * (1.0 if fast > _fast else 1.6))
	var really := Vector2(f.velocity.x, f.velocity.z).length()
	_still = _still + delta if really < 2.0 and _in < AT_MOST - 0.3 else 0.0
	f.velocity.x = -sin(heading) * _fast
	f.velocity.z = -cos(heading) * _fast
	fall(f, delta)
	var stops := Vector2(all.x, all.z).length() < 0.8 or _still > 0.25 or _in <= 0.0
	if not stops and f.is_on_floor():   # (never over an edge)
		var on := f.global_position + Vector3(-sin(heading), 0, -cos(heading)) * (0.8 + _fast * 0.09) + Vector3.UP * 0.8
		if not LevelRay.blocked(f, f.get_world_3d().direct_space_state, on, on + Vector3.DOWN * 3.5):
			stops = true
			_fast = 0.0
	if stops:
		left = 0.0
		state = Is.OPENS
		_in = settles


# ---------------------------------------------------------------- its own bone, sent back

func _sent_back(hit: HitInfo, _result: HitResult, f: Fighter) -> void:
	if not hit.has("sent well") or f.strings != null or f.health.is_dead or state == Is.FLIES or state == Is.NAILED:
		return
	var way := hit.from_dir * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.05 else -f.flat_to_target()
	pin_way = way
	_from = f.global_position
	_pin_from = _from + Vector3.UP * _bone_up()
	_went = 0.0
	_fast = 0.0
	state = Is.FLIES
	var space := f.get_world_3d().direct_space_state
	on_wall = _find_a_wall(f, space, way)
	if not on_wall:
		_find_a_floor(f, space, way)


# How high over its feet its own bone goes into it.
func _bone_up() -> float:
	return 1.1 * (get_parent() as Fighter).size


# The wall behind it, as the bone flies: as high up as it can hang there, with a floor under it.
func _find_a_wall(f: Fighter, space: PhysicsDirectSpaceState3D, way: Vector3) -> bool:
	for up: float in [hangs_at, hangs_at * 0.8, hangs_at * 0.6, minf(hangs_at, 1.3 * f.size)]:   # (lower, and its legs would be in the floor)
		var at := _from + Vector3.UP * up
		if LevelRay.blocked(f, space, _from + Vector3.UP * 0.8, at):   # (no room over it)
			continue
		var wall := LevelRay.hit(f, space, at, at + way * carries)
		if wall.is_empty() or absf((wall["normal"] as Vector3).y) > 0.35:
			continue
		_pin_to = wall["position"]
		if not _is_free(f, space, way):   # (something high before it: that, then)
			continue
		var out := (wall["normal"] as Vector3 * Vector3(1, 0, 1)).normalized()
		var before := (wall["position"] as Vector3) + out * 0.75 * f.size
		var under := LevelRay.hit(f, space, before, before + Vector3.DOWN * (up + 4.0))
		if under.is_empty() or (under["position"] as Vector3).y > _from.y + 1.0:   # (the top of a ledge: it would never get down from that)
			continue
		pin_way = -out
		_to = under["position"]
		return true
	return false


# Where the bone in it is, that far along (0 to 1): up first, then across, so it clears what stands low.
func _pin_at(t: float) -> Vector3:
	var at := _pin_from.lerp(_pin_to, t)
	at.y = lerpf(_pin_from.y, _pin_to.y, 1.0 - pow(1.0 - t, 3.0))
	return at


func _is_free(f: Fighter, space: PhysicsDirectSpaceState3D, way: Vector3) -> bool:
	var was := _pin_from
	for to: Vector3 in [_pin_at(0.2), _pin_at(0.45), _pin_at(0.7), _pin_to - way * 0.3]:
		if LevelRay.blocked(f, space, was, to):
			return false
		was = to
	return true


# No wall: it's thrown back a little and nailed down, if there's floor there; else right where it is.
func _find_a_floor(f: Fighter, space: PhysicsDirectSpaceState3D, way: Vector3) -> void:
	_to = _from
	for back: float in [SLIDES, SLIDES * 0.5]:
		var over := _from + Vector3.UP * 1.6
		if LevelRay.blocked(f, space, over, over + way * (back + 1.0)):
			continue
		var under := LevelRay.hit(f, space, over + way * back, over + way * back + Vector3.DOWN * 3.0)
		if not under.is_empty():
			_to = under["position"]
			break
	_pin_to = _to + Vector3.UP * 0.04


func _fly(f: Fighter, delta: float) -> void:
	f.velocity = Vector3.ZERO
	f.push.stop()
	_went += carry_speed * delta / maxf(_pin_from.distance_to(_pin_to), 1.0)
	var t := minf(_went, 1.0)
	f.global_position = _from.lerp(_to, t)
	pin = _pin_at(t)
	if t < 1.0:
		return
	state = Is.NAILED
	_in = 0.3
	_is_nailed()


func _is_nailed() -> void:
	pin = _pin_to
	Sfx.play_def(nail_sound, pin)
	Fx.impact(pin, Color(0.62, 0.55, 0.42), 1.8)


func _stay_nailed(f: Fighter, delta: float) -> void:
	_in -= delta
	f.velocity = Vector3.ZERO
	f.push.stop()
	if f.is_down() or _in > 0.0:
		return
	state = Is.STANDS   # (it tore itself off)
	_moves_on = true
	Sfx.play_def(tear_sound, pin)
