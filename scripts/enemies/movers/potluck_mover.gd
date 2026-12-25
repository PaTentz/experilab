class_name PotluckMover
extends WalkMover
## A fighter thrown about by what's inside it (Potluck): it shoots off to one side, comes to a stop, is thrown again, never quite the way it wants to go, but all in
## all it gets there, round the corners of its path as every walker. As fast as its FighterDef says (Walk Speed), the stops counted in: so that, the two times and the
## angle here say how fast one lurch is.

signal thrown(way: Vector3)   ## a lurch starts, this way (flat, as long as it is fast at its fastest)

@export_group("Lurching")
## Seconds one lurch lasts. More = long slides, less = it twitches about.
@export_range(0.1, 2.0, 0.01) var lurch_time := 0.55
## Seconds it stands still between two lurches. More = you get more time to see where it is, and each lurch gets faster to make up for it.
@export_range(0.0, 2.0, 0.01) var catch_time := 0.12
## How far off its way a lurch can go, in degrees, to either side. More = you never know where it goes next, 0 = straight at where it's going.
@export_range(0.0, 85.0, 1.0) var sideways := 52.0
## How much its lurches differ in how long they last: 0.35 = up to 35% more or less. 0 = like a clock.
@export_range(0.0, 0.9, 0.01) var uneven := 0.35
## They keep this far from each other if they can, metres. 0 = they end up in one heap.
@export_range(0.0, 6.0, 0.1) var apart := 2.1
## Is where it wants to go below it, it throws itself down there over an edge up to this high, metres. More = it comes down from anywhere, 0 = only as deep as it steps
## anyway (2.6 metres).
@export_range(0.0, 40.0, 0.5) var throws_itself_down := 12.0
## How much of its speed it keeps when it runs into a wall: it comes back off it. 0 = it stops there.
@export_range(0.0, 1.0, 0.05) var off_walls := 0.6

const ROOM := 1.1        # it stops this far from a wall (metres)
const CHEST := 0.9       # it looks for walls this high over the floor (metres)
const DROP := 2.6        # floor this much lower than where it is is still floor (metres)
const MOST := 1.85       # no lurch is faster than this many times its speed
const LEAST := 0.5       # a lurch shorter than this (metres) is none
const SHORTEST := 2.0    # the next corner nearer than this: it lurches on round it (metres)
const GOOD := 0.7        # a lurch that a wall cuts off sooner than this share of it isn't good: it looks for a better one...
const WIDER := 0.7       # ...this much to the side (radians)
const RISES := 0.12      # it's at its fastest from this share of a lurch...
const EASES := 0.58      # ...to this one
const SHARE := 0.73      # as fast as that it would go all the time to get as far

var way := Vector3.ZERO  ## how fast it goes at the fastest of this lurch (zero: it has stopped)
var _t := 0.0            # seconds it has been in this lurch
var _long := 0.5         # ...of this many
var _wait := 0.0         # seconds it still stands
var _step := Vector3.INF # where it goes: its goal, or the next corner on its way there
var _speed := 0.0
var _walled := 0         # so many lurches in a row a wall stood right where it had to go
var _deep := DROP        # floor that much lower than where it is will do now


func _ready() -> void:
	nav.corner_reached = ROOM   # (no nearer to a wall than that: it doesn't get right to a corner)
	_wait = randf() * (lurch_time + catch_time)   # (a crowd doesn't start in step)


func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	if not _layers_set:
		_layers_set = true
		_set_layers(f)
	_step = nav.next(f, goal, delta + _since)
	_since = 0.0
	_deep = clampf(f.global_position.y - goal.y + 1.0, DROP, maxf(throws_itself_down, DROP))
	if nav.leap:
		_step = goal
	_speed = speed * Liquid.wade_mult(f.global_position, f)
	_goes_on(f, delta)


## On as it was going. It works out its way again just before each lurch.
func keep_going(f: Fighter, delta: float) -> bool:
	if _step == Vector3.INF or (way == Vector3.ZERO and _wait <= delta):
		return false
	_since += delta
	_goes_on(f, delta)
	return true


func hold(f: Fighter, delta: float) -> void:
	_step = Vector3.INF
	way = Vector3.ZERO
	_goes_on(f, delta)


func placed(_f: Fighter) -> void:
	way = Vector3.ZERO
	nav.reset()


func _goes_on(f: Fighter, delta: float) -> void:
	if way != Vector3.ZERO:
		_t += delta
		if f.is_on_wall() and way.dot(f.get_wall_normal()) < 0.0 and not FighterFloors.step_up(f, way):   # (a low edge: up onto it; a wall: back off it)
			_ran_into(f, _step)
			way = way.bounce(f.get_wall_normal()) * off_walls
			way.y = 0.0
		if _t >= _long:
			way = Vector3.ZERO
			_wait = catch_time * randf_range(1.0 - uneven, 1.0 + uneven)
	var want := way * _now()
	var pull := accel * (4.0 if way != Vector3.ZERO else 1.0)
	f.velocity.x = move_toward(f.velocity.x, want.x, pull * delta)
	f.velocity.z = move_toward(f.velocity.z, want.z, pull * delta)
	if way == Vector3.ZERO and f.is_on_floor():
		_wait -= delta
		if _wait <= 0.0 and _step != Vector3.INF:
			_lurches(f)
	fall(f, delta)


# How fast it goes at this moment of its lurch, as a share of its fastest.
func _now() -> float:
	var k := _t / maxf(_long, 0.01)
	return minf(k / RISES, 1.0) * (1.0 - smoothstep(EASES, 1.0, k))


func _lurches(f: Fighter) -> void:
	_looks_ahead(f)
	_long = lurch_time * randf_range(1.0 - uneven, 1.0 + uneven)
	var from_others := Fighters.push_apart(f, apart) if apart > 0.0 else Vector3.ZERO
	var turn := deg_to_rad(sideways) * randf_range(-1.0, 1.0) * (0.35 if nav.detour else 1.0)
	var round_it := nav.further(f.global_position, SHORTEST) if nav.detour and not nav.leap else _step
	for to: Vector3 in [round_it, _step] if round_it != _step else [_step]:
		var cuts := to != _step   # (a corner so near that a whole lurch would go for half a metre: round it, if nothing's in the way)
		to = (to - f.global_position) * Vector3(1, 0, 1)
		var far := minf(_speed * (_long + catch_time) / maxf(cos(turn), 0.5), to.length())
		var go := to.normalized() * far if far > arrive else Vector3.ZERO
		var best := Vector3.ZERO
		for by: float in [turn, -turn, 0.0] if cuts else [turn, -turn, 0.0, WIDER, -WIDER, WIDER * 1.7, -WIDER * 1.7]:
			var wants := (go.rotated(Vector3.UP, by) + from_others).limit_length(_speed * MOST * _long * SHARE)
			var there := _as_far_as_it_can(f, wants)
			if there.length() > (wants.length() - 0.05 if cuts else maxf(wants.length() * GOOD, LEAST)):
				best = there
				break
			if not cuts and there.length() > LEAST and there.dot(go) > best.dot(go):   # (a wall cuts it short: maybe wider off it goes further)
				best = there
		if best != Vector3.ZERO:
			_t = 0.0
			way = best / (_long * SHARE)
			thrown.emit(way)
			return
	_wait = catch_time + 0.1


# A wall stands right where it has to go: it was thrown off its way, so it looks for it anew. The next time too: that wall is none it knew of, so round it.
func _looks_ahead(f: Fighter) -> void:
	var on := (_step - f.global_position) * Vector3(1, 0, 1)
	var chest := f.global_position + Vector3.UP * CHEST
	if on.length() < ROOM or not LevelRay.blocked(f, f.get_world_3d().direct_space_state, chest, chest + on.limit_length(ROOM + LEAST)):
		_walled = 0
		return
	_walled += 1
	if _walled < 2:
		nav.stuck()
	else:
		nav.stuck(f, on, true)
		_walled = 0


# That lurch, shorter if there's a wall on the way. Zero: no floor to stop on.
func _as_far_as_it_can(f: Fighter, go: Vector3) -> Vector3:
	var far := go.length()
	if far < LEAST:
		return Vector3.ZERO
	var space := f.get_world_3d().direct_space_state
	var from := f.global_position + Vector3.UP * CHEST
	var wall := LevelRay.hit(f, space, from, from + go / far * (far + ROOM))
	if not wall.is_empty():
		far = from.distance_to(wall["position"]) - ROOM
		if far < LEAST:
			return Vector3.ZERO
		go = go.normalized() * far
	return go if LevelRay.blocked(f, space, from + go, from + go + Vector3.DOWN * (CHEST + _deep)) else Vector3.ZERO
