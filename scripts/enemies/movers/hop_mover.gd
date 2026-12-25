class_name HopMover
extends WalkMover
## A fighter that only gets around in hops, never a step (Jack): a moment on the floor, then a real jump the way it wants to go, a little to the left
## or to the right of it, and round the corners of its path as every walker. It starts its attacks from the floor.
## It goes as fast as its FighterDef says (Walk Speed, the stops on the floor counted in), so that and the two times here say how far one hop goes.

@export_group("Hopping")
## Seconds it's in the air in one hop. More = longer, floatier hops; less = quick little ones.
@export_range(0.1, 2.0, 0.01) var hop_time := 0.43
## How high a hop goes, metres. More = it bounces like a ball, less = it skims over the floor.
@export_range(0.1, 8.0, 0.1) var hop_height := 1.5
## Seconds it stands on the floor between two hops. More = it goes by fits and starts, less = it's hardly ever down.
@export_range(0.0, 2.0, 0.01) var floor_time := 0.11
## How far to the left or the right of its way a hop goes, in degrees, one side and then the other. More = a wilder mess when there are many,
## 0 = straight at where it's going.
@export_range(0.0, 80.0, 1.0) var sideways := 26.0
## How much its hops differ in height, and its stops in time: 0.3 = up to 30% more or less. 0 = like a clock, and a crowd of them in step.
@export_range(0.0, 0.9, 0.01) var uneven := 0.3
## They land this far from each other if they can, metres. 0 = they land on top of each other.
@export_range(0.0, 6.0, 0.1) var apart := 1.9
## How much of its speed it keeps when it hops into a wall: it comes back off it. 0 = it drops down along the wall.
@export_range(0.0, 1.0, 0.05) var off_walls := 0.5

const ROOM := 0.7           # it lands this far from a wall (metres)
const CHEST := 0.9          # it looks for walls this high over the floor (metres)
const DROP := 2.6           # floor this much lower than where it hops from is still floor to land on (metres)
const LEAST := 0.4          # a hop shorter than this (metres) is one on the spot
const LANDS_AFTER := 0.05   # seconds a hop lasts at least: it's still on the floor as it starts

var hopping := false        ## it's in the air, in a hop
var _t := 0.0               # seconds it has been in this hop
var _wait := 0.0            # seconds it still stands on the floor
var _waits := 0.1           # ...of this many
var _way := Vector3.ZERO    # (in a hop) how fast it goes over the floor
var _step := Vector3.INF    # where it goes: its goal, or the next corner on its way there
var _speed := 0.0
var _side := 1.0


func _ready() -> void:
	_side = 1.0 if randf() < 0.5 else -1.0
	_wait = randf() * (hop_time + floor_time)   # (a crowd doesn't start in step)


## How soon it goes up again: 0 = it has just come down or doesn't want to go anywhere, 1 = now. For its rig: it gathers itself.
func gathers() -> float:
	return 0.0 if hopping or _step == Vector3.INF else clampf(1.0 - _wait / maxf(_waits, 0.01), 0.0, 1.0)


func drive(f: Fighter, goal: Vector3, speed: float, delta: float) -> void:
	if not _layers_set:
		_layers_set = true
		_set_layers(f)
	_step = nav.next(f, goal, delta + _since)
	_since = 0.0
	if nav.leap:
		_step = goal
	_speed = speed * Liquid.wade_mult(f.global_position, f)
	_goes_on(f, delta)


## On as it was going. It works out its way again just before each hop.
func keep_going(f: Fighter, delta: float) -> bool:
	if _step == Vector3.INF or (not hopping and _wait <= delta):
		return false
	_since += delta
	_goes_on(f, delta)
	return true


## A hop it's in it still ends. Down, or dead, it falls and slides on.
func hold(f: Fighter, delta: float) -> void:
	_step = Vector3.INF
	if f.is_down() or f.health.is_dead:
		hopping = false
	_goes_on(f, delta)


func fall(f: Fighter, delta: float) -> void:
	if hopping:
		f.velocity.y -= pull() * delta
	else:
		super(f, delta)


func allows(f: Fighter, m: MoveDef) -> bool:
	return super(f, m) and (not m.is_attack() or (not hopping and f.is_on_floor()))


func placed(_f: Fighter) -> void:
	hopping = false
	nav.reset()


func _goes_on(f: Fighter, delta: float) -> void:
	if hopping:
		_t += delta
		if _t > LANDS_AFTER and f.is_on_floor():
			_comes_down(f)
		elif _t > hop_time * 2.0:   # (off an edge: from here on it just falls)
			hopping = false
		else:
			if f.is_on_wall() and _way.dot(f.get_wall_normal()) < 0.0:
				_ran_into(f, _step)
				_way = _way.bounce(f.get_wall_normal()) * off_walls
				_way.y = 0.0
			f.velocity.x = _way.x
			f.velocity.z = _way.z
	if not hopping:
		f.velocity.x = move_toward(f.velocity.x, 0.0, accel * delta)
		f.velocity.z = move_toward(f.velocity.z, 0.0, accel * delta)
		if f.is_on_floor():
			_wait -= delta
			if _wait <= 0.0 and _step != Vector3.INF:
				_goes_up(f)
				return
	fall(f, delta)


func _comes_down(f: Fighter) -> void:
	hopping = false
	_way = Vector3.ZERO
	f.velocity.x = 0.0
	f.velocity.z = 0.0
	_waits = floor_time * randf_range(1.0 - uneven, 1.0 + uneven)
	_wait = _waits


func _goes_up(f: Fighter) -> void:
	var high := _under_the_roof(f, hop_height * randf_range(1.0 - uneven, 1.0 + uneven))
	var secs := 2.0 * sqrt(2.0 * high / pull())
	_way = _hop_to(f) / maxf(secs, 0.05)
	_way = _way.limit_length(_speed * 2.0)
	hopping = true
	_t = 0.0
	f.velocity = Vector3(_way.x, sqrt(2.0 * high * pull()), _way.z)


## How hard a hop is pulled down again (m/s a second): it's as high as it goes, in the time it takes.
func pull() -> float:
	return 8.0 * hop_height / (hop_time * hop_time)


# How far from where it stands this hop goes, and which way.
func _hop_to(f: Fighter) -> Vector3:
	var to := _step - f.global_position
	to.y = 0.0
	var far := minf(_speed * (hop_time + floor_time), to.length())
	var from_others := Fighters.push_apart(f, apart) if apart > 0.0 else Vector3.ZERO
	var go := to.normalized() * far if far > arrive else Vector3.ZERO
	var turn := deg_to_rad(sideways) * randf_range(0.35, 1.0) * (0.25 if nav.detour else 1.0)
	_side = -_side
	for side: float in [_side, -_side, 0.0]:
		var there := _as_far_as_it_can(f, go.rotated(Vector3.UP, turn * side) + from_others)
		if there.length() > LEAST:
			return there
	return Vector3.ZERO


# That hop, shorter if there's a wall on the way. Zero: no floor to land on.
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
	return go if LevelRay.blocked(f, space, from + go, from + go + Vector3.DOWN * (CHEST + DROP)) else Vector3.ZERO


# As high as it wants, or as the ceiling lets it.
func _under_the_roof(f: Fighter, high: float) -> float:
	var top := Vector3(f.global_position.x, f.body.top_y(), f.global_position.z)
	var roof := LevelRay.hit(f, f.get_world_3d().direct_space_state, top, top + Vector3.UP * (high + 0.2))
	return high if roof.is_empty() else clampf(top.distance_to(roof["position"]) - 0.2, 0.15, high)
